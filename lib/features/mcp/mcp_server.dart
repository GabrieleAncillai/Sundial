import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../../app_version.dart';
import '../../models/app_settings.dart';
import '../../models/local_identity.dart';
import '../../services/planner_repository.dart';
import '../sync/pairing_crypto.dart';
import 'mcp_errors.dart';
import 'mcp_protocol.dart';
import 'mcp_tool_service.dart';

/// A local, authenticated MCP endpoint over loopback HTTP.
///
/// The server speaks MCP 2025-06-18 Streamable HTTP with one JSON response per
/// request. It is loopback-only, off unless enabled, and every call is delegated
/// to [McpToolService] and then to the same [PlannerRepository] as the UI.
class McpServer {
  McpServer({
    required this._repository,
    required this._deviceTimeZone,
    required this._settings,
    DateTime Function()? clock,
    Future<void> Function()? afterWrite,
    this.rateLimitCapacity = 120,
    this.rateLimitRefill = const Duration(milliseconds: 500),
    this.maxConcurrentRequests = 8,
    this.readTimeout = const Duration(seconds: 30),
  }) : _clock = clock ?? DateTime.now,
       _afterWrite = afterWrite ?? (() async {}) {
    _sessions = McpSessionStore(clock: _clock, lifetime: sessionLifetime);
    _rateLimiter = McpRateLimiter(
      capacity: rateLimitCapacity,
      refillInterval: rateLimitRefill,
      clock: _clock,
    );
    _idempotency = McpIdempotencyStore(clock: _clock);
    _toolService = McpToolService(
      repository: _repository,
      deviceTimeZone: _deviceTimeZone,
      settings: _settings,
      clock: _clock,
      writesEnabled: () => _writesEnabled,
      afterWrite: _afterWrite,
    );
  }

  static const protocolVersion = McpProtocol.protocolVersion;
  static const path = '/mcp';
  static const sessionHeader = 'mcp-session-id';
  static const sessionLifetime = Duration(hours: 1);

  final PlannerRepository _repository;
  final String Function() _deviceTimeZone;
  final AppSettings Function() _settings;
  final DateTime Function() _clock;
  final Future<void> Function() _afterWrite;
  final int rateLimitCapacity;
  final Duration rateLimitRefill;
  final int maxConcurrentRequests;
  final Duration readTimeout;

  late final McpSessionStore _sessions;
  late final McpRateLimiter _rateLimiter;
  late final McpIdempotencyStore _idempotency;
  late final McpToolService _toolService;

  HttpServer? _server;
  LocalIdentity? _identity;
  bool _writesEnabled = false;
  int _generation = 0;
  int _activeRequests = 0;
  int _requestCounter = 0;
  Future<void> _lifecycleTail = Future<void>.value();
  Future<void> _writeTail = Future<void>.value();
  final Map<String, Completer<void>> _cancellations = {};
  final ListQueue<Map<String, Object?>> _audit = ListQueue();

  /// Last bind failure, cleared by a successful start or stop.
  String? lastError;

  int get boundPort => _server?.port ?? 0;

  List<String> get toolNames => _toolService.toolNames;

  List<String> get allToolNames => _toolService.allToolNames;

  List<Map<String, Object?>> get auditSnapshot => List.unmodifiable(_audit);

  Future<int> start({
    required LocalIdentity identity,
    required bool writesEnabled,
    int port = 0,
    InternetAddress? address,
  }) => _serializeLifecycle(
    () => _startInternal(identity: identity, writesEnabled: writesEnabled, port: port, address: address),
  );

  Future<int> _startInternal({
    required LocalIdentity identity,
    required bool writesEnabled,
    required int port,
    required InternetAddress? address,
  }) async {
    lastError = null;
    if (identity.mcpToken.trim().isEmpty) {
      throw ArgumentError.value(identity.mcpToken, 'mcpToken', 'must not be empty');
    }
    final bindAddress = address ?? InternetAddress.loopbackIPv4;
    if (!bindAddress.isLoopback) {
      throw ArgumentError.value(address, 'address', 'MCP must bind to a loopback address');
    }

    if (_server != null) {
      final identityChanged =
          _identity?.mcpToken != identity.mcpToken ||
          _identity?.privateKeyPem != identity.privateKeyPem ||
          _identity?.certificatePem != identity.certificatePem;
      final portChanged = port != 0 && port != _server!.port;
      if (!identityChanged && !portChanged) {
        if (_writesEnabled != writesEnabled) {
          // Tools/list is session-scoped. Invalidate sessions so a client that
          // cached the read-only catalog reinitializes and sees writes.
          _sessions.clear();
          _idempotency.clear();
          _writesEnabled = writesEnabled;
        }
        return _server!.port;
      }
      await _stopInternal(clearError: false);
    }

    try {
      final server = await HttpServer.bind(bindAddress, port, shared: false);
      _server = server;
      _identity = identity;
      _writesEnabled = writesEnabled;
      _generation++;
      server.listen(
        (request) => unawaited(_handle(request)),
        onError: (Object error, StackTrace stackTrace) {
          _recordAudit({...baseAudit(), 'ok': false, 'error': 'transport'});
        },
      );
      return server.port;
    } on Object catch (error) {
      lastError = '$error';
      _identity = null;
      _writesEnabled = false;
      rethrow;
    }
  }

  Future<void> stop() => _serializeLifecycle(() => _stopInternal(clearError: true));

  Future<void> _stopInternal({required bool clearError}) async {
    _generation++;
    _sessions.clear();
    _idempotency.clear();
    _cancellations.clear();
    await _writeTail;
    final server = _server;
    _server = null;
    _identity = null;
    _writesEnabled = false;
    await server?.close(force: true);
    if (clearError) lastError = null;
  }

  Future<T> _serializeLifecycle<T>(Future<T> Function() action) {
    final previous = _lifecycleTail;
    final gate = Completer<void>();
    _lifecycleTail = gate.future;
    return () async {
      try {
        await previous;
      } on Object {
        // A failed lifecycle action must not poison the queue.
      }
      try {
        return await action();
      } finally {
        if (!gate.isCompleted) gate.complete();
      }
    }();
  }

  Future<T> _serializeWrite<T>(Future<T> Function() action) {
    final previous = _writeTail;
    final gate = Completer<void>();
    _writeTail = gate.future;
    return () async {
      try {
        await previous;
      } on Object {
        // A failed write must not poison later writes.
      }
      try {
        return await action();
      } finally {
        if (!gate.isCompleted) gate.complete();
      }
    }();
  }

  Future<void> _handle(HttpRequest request) async {
    try {
      if (request.uri.path != path) {
        await _json(request.response, HttpStatus.notFound, {'error': 'not_found'});
        return;
      }
      if (request.method == 'GET') {
        request.response.headers.set(HttpHeaders.allowHeader, 'POST, DELETE');
        await _json(request.response, HttpStatus.methodNotAllowed, {'error': 'stream_not_supported'});
        return;
      }
      if (request.method != 'POST' && request.method != 'DELETE') {
        request.response.headers.set(HttpHeaders.allowHeader, 'POST, DELETE');
        await _json(request.response, HttpStatus.methodNotAllowed, {'error': 'method_not_allowed'});
        return;
      }
      if (_activeRequests >= maxConcurrentRequests) {
        request.response.headers.set(HttpHeaders.retryAfterHeader, '1');
        await _json(request.response, HttpStatus.tooManyRequests, {'error': 'busy'});
        return;
      }
      if (!_rateLimiter.tryAcquire()) {
        request.response.headers.set(HttpHeaders.retryAfterHeader, '1');
        await _json(request.response, HttpStatus.tooManyRequests, {'error': 'rate_limited'});
        return;
      }
      _activeRequests++;
      try {
        if (request.method == 'DELETE') {
          await _handleDelete(request);
        } else {
          await _handlePost(request);
        }
      } finally {
        _activeRequests--;
      }
    } on Object {
      _recordAudit({...baseAudit(), 'ok': false, 'error': 'unhandled'});
      await _safeJson(request.response, HttpStatus.internalServerError, {'error': 'internal_error'});
    }
  }

  Future<void> _handlePost(HttpRequest request) async {
    final port = _server?.port;
    if (port == null) {
      await _json(request.response, HttpStatus.serviceUnavailable, {'error': 'not_ready'});
      return;
    }
    try {
      McpHttpSecurity.validateHost(request.headers.value('host'), boundPort: port);
      McpHttpSecurity.validateOrigin(request.headers.value('Origin'), boundPort: port);
    } on McpException {
      await _json(request.response, HttpStatus.forbidden, {'error': 'forbidden_origin_or_host'});
      return;
    }
    try {
      McpHttpSecurity.validateContentType(request.headers.contentType?.mimeType);
    } on McpException catch (error) {
      await _json(request.response, HttpStatus.unsupportedMediaType, {'error': error.message});
      return;
    }
    try {
      McpHttpSecurity.validateAccept(request.headers.value(HttpHeaders.acceptHeader));
    } on McpException catch (error) {
      await _json(request.response, HttpStatus.notAcceptable, {'error': error.message});
      return;
    }
    final identity = _identity;
    if (identity == null) {
      await _json(request.response, HttpStatus.serviceUnavailable, {'error': 'not_ready'});
      return;
    }
    if (!_authorized(request, identity)) {
      request.response.headers.set(HttpHeaders.wwwAuthenticateHeader, 'Bearer');
      await _json(request.response, HttpStatus.unauthorized, {'error': 'unauthorized'});
      return;
    }

    final int? contentLength = request.contentLength >= 0 ? request.contentLength : null;
    if (contentLength != null && contentLength > 1024 * 1024) {
      await _json(request.response, HttpStatus.requestEntityTooLarge, {'error': 'too_large'});
      return;
    }
    final String body;
    try {
      body = await _readBody(request);
    } on _BodyTooLarge {
      await _json(request.response, HttpStatus.requestEntityTooLarge, {'error': 'too_large'});
      return;
    } on FormatException {
      await _json(
        request.response,
        HttpStatus.badRequest,
        _error(null, -32700, 'Request body is not valid UTF-8'),
      );
      return;
    } on IOException {
      return;
    }

    final McpRpcRequest rpc;
    try {
      rpc = McpRpcRequest.fromJsonString(body);
    } on McpException catch (error) {
      await _json(request.response, HttpStatus.badRequest, _error(null, error.code, error.message));
      return;
    }

    if (rpc.method == 'initialize') {
      await _handleInitialize(request, rpc);
      return;
    }

    final sessionId = request.headers.value(sessionHeader);
    if (sessionId == null || sessionId.isEmpty) {
      await _json(request.response, HttpStatus.badRequest, _error(rpc.id, -32600, 'MCP session is required'));
      return;
    }
    final protocolHeader = request.headers.value('MCP-Protocol-Version');
    if (protocolHeader == null || protocolHeader.isEmpty) {
      await _json(
        request.response,
        HttpStatus.badRequest,
        _error(rpc.id, -32600, 'MCP-Protocol-Version is required'),
      );
      return;
    }
    final McpSession? session;
    try {
      session = _sessions.lookup(sessionId, protocolVersion: protocolHeader);
    } on McpException catch (error) {
      await _json(request.response, HttpStatus.badRequest, _error(rpc.id, error.code, error.message));
      return;
    }
    if (session == null) {
      await _json(
        request.response,
        HttpStatus.notFound,
        _error(rpc.id, -32600, 'Unknown or expired MCP session'),
      );
      return;
    }

    if (rpc.isNotification) {
      await _handleNotification(request, rpc, session);
      return;
    }
    if (!session.initialized && rpc.method != 'ping') {
      await _json(
        request.response,
        HttpStatus.ok,
        _error(rpc.id, -32600, 'Client has not completed MCP initialization'),
      );
      return;
    }

    try {
      final result = await _dispatch(rpc, session, identity);
      await _json(request.response, HttpStatus.ok, {'jsonrpc': '2.0', 'id': rpc.id, 'result': result});
    } on McpException catch (error) {
      await _json(request.response, HttpStatus.ok, _error(rpc.id, error.code, error.message));
    } on Object {
      final correlation = _nextCorrelation();
      _recordAudit({...baseAudit(), 'ok': false, 'error': 'internal', 'correlation': correlation});
      await _json(
        request.response,
        HttpStatus.ok,
        _error(rpc.id, -32603, 'Internal MCP error ($correlation)'),
      );
    }
  }

  Future<void> _handleInitialize(HttpRequest request, McpRpcRequest rpc) async {
    if (request.headers.value(sessionHeader) != null) {
      await _json(
        request.response,
        HttpStatus.badRequest,
        _error(rpc.id, -32600, 'initialize must not reuse an MCP session'),
      );
      return;
    }
    if (rpc.isNotification) {
      await _accepted(request.response);
      return;
    }
    final params = rpc.params;
    if (params == null || params['protocolVersion'] is! String) {
      await _json(
        request.response,
        HttpStatus.ok,
        _error(rpc.id, -32602, 'initialize.params.protocolVersion is required'),
      );
      return;
    }
    if (params.containsKey('capabilities') && params['capabilities'] is! Map) {
      await _json(request.response, HttpStatus.ok, _error(rpc.id, -32602, 'capabilities must be an object'));
      return;
    }
    if (params.containsKey('clientInfo') && params['clientInfo'] is! Map) {
      await _json(request.response, HttpStatus.ok, _error(rpc.id, -32602, 'clientInfo must be an object'));
      return;
    }
    final requested = params['protocolVersion'] as String;
    if (requested.isEmpty || requested.length > 64) {
      await _json(request.response, HttpStatus.ok, _error(rpc.id, -32602, 'Invalid protocol version'));
      return;
    }
    // This server supports one version. The lifecycle specification allows the
    // server to answer with its latest supported version instead of echoing an
    // older request.
    final session = _sessions.create(protocolVersion: protocolVersion);
    request.response.headers.set(sessionHeader, session.id);
    await _json(request.response, HttpStatus.ok, {
      'jsonrpc': '2.0',
      'id': rpc.id,
      'result': {
        'protocolVersion': protocolVersion,
        'capabilities': {
          'tools': {'listChanged': false},
        },
        'serverInfo': {'name': 'sundial', 'version': appVersion},
        'instructions':
            'Local Sundial planner tools. Use plan.today for the agenda, plan.open for overdue work, '
            'and plan.update with scope=occurrence for recurring edits. Writes require the user setting.',
      },
    });
  }

  Future<void> _handleNotification(HttpRequest request, McpRpcRequest rpc, McpSession session) async {
    switch (rpc.method) {
      case 'notifications/initialized':
        try {
          _sessions.markInitialized(
            session.id,
            protocolVersion: request.headers.value('MCP-Protocol-Version'),
          );
        } on McpException catch (error) {
          await _json(request.response, HttpStatus.badRequest, _error(null, error.code, error.message));
          return;
        }
      case 'notifications/cancelled':
        final params = rpc.params;
        final requestId = params?['requestId'];
        if (requestId is String || requestId is int || (requestId is double && requestId.isFinite)) {
          _cancellations[_cancellationKey(session.id, requestId)]?.complete();
        }
    }
    await _accepted(request.response);
  }

  Future<Object?> _dispatch(McpRpcRequest rpc, McpSession session, LocalIdentity identity) async {
    switch (rpc.method) {
      case 'ping':
        return <String, Object?>{};
      case 'tools/list':
        return {'tools': _toolService.tools()};
      case 'tools/call':
        return _handleToolCall(rpc, session, identity);
      default:
        throw McpException.methodNotFound('Unknown MCP method: ${rpc.method}');
    }
  }

  Future<Map<String, Object?>> _handleToolCall(
    McpRpcRequest rpc,
    McpSession session,
    LocalIdentity identity,
  ) async {
    final params = rpc.params ?? const <String, Object?>{};
    final name = params['name'];
    if (name is! String || name.trim().isEmpty) {
      throw const McpException.invalidParams('Tool name is required');
    }
    final rawArguments = params['arguments'];
    if (rawArguments != null && rawArguments is! Map) {
      throw const McpException.invalidParams('Tool arguments must be an object');
    }
    final arguments = rawArguments is Map ? Map<String, Object?>.from(rawArguments) : <String, Object?>{};
    final definition = _toolService.definition(name);
    final write = _toolService.isWrite(name);
    if (write && !_writesEnabled) {
      throw const McpException.invalidParams('Write tools are disabled in Sundial settings');
    }
    final idempotencyKey = arguments['idempotencyKey'];
    if (idempotencyKey != null &&
        (idempotencyKey is! String || idempotencyKey.isEmpty || idempotencyKey.length > 128)) {
      throw const McpException.invalidParams(
        'idempotencyKey must be a non-empty string of at most 128 characters',
      );
    }

    final cancellationKey = _cancellationKey(session.id, rpc.id);
    final cancellation = rpc.hasId ? Completer<void>() : null;
    if (cancellation != null) _cancellations[cancellationKey] = cancellation;
    final generation = _generation;
    final started = _clock();
    var auditError = '';
    try {
      Future<Map<String, Object?>> execute() async {
        if (write) {
          return _serializeWrite(() async {
            if (generation != _generation || identity.mcpToken != _identity?.mcpToken || !_writesEnabled) {
              throw const McpException.invalidParams('MCP server was stopped or reconfigured');
            }
            if (cancellation?.isCompleted == true) {
              throw const McpException(-32800, 'Request cancelled');
            }
            return _toolService.call(name, arguments);
          });
        }
        final future = _toolService
            .call(name, arguments)
            .timeout(readTimeout, onTimeout: () => throw const McpException(-32603, 'Tool read timed out'));
        if (cancellation == null) return future;
        return Future.any<Map<String, Object?>>([
          future,
          cancellation.future.then((_) => throw const McpException(-32800, 'Request cancelled')),
        ]);
      }

      final Map<String, Object?> result;
      if (write && idempotencyKey is String) {
        result = await _idempotency.run(
          sessionId: session.id,
          key: idempotencyKey,
          tool: name,
          arguments: arguments,
          action: execute,
        );
      } else {
        result = await execute();
      }
      return {
        'content': [
          {'type': 'text', 'text': jsonEncode(result)},
        ],
        'structuredContent': result,
        'isError': false,
      };
    } on McpException catch (error) {
      auditError = 'rpc:${error.code}';
      rethrow;
    } on Object {
      auditError = 'internal';
      throw const McpException(-32603, 'Tool execution failed');
    } finally {
      if (cancellation != null) _cancellations.remove(cancellationKey);
      _recordAudit({
        ...baseAudit(),
        'tool': name,
        if (definition['annotations'] case final Map<Object?, Object?> annotations)
          'readOnly': annotations['readOnlyHint'] == true,
        'write': write,
        'ok': auditError.isEmpty,
        if (auditError.isNotEmpty) 'error': auditError,
        'durationMs': _clock().difference(started).inMilliseconds,
      });
    }
  }

  Future<void> _handleDelete(HttpRequest request) async {
    final port = _server?.port;
    if (port == null) {
      await _json(request.response, HttpStatus.serviceUnavailable, {'error': 'not_ready'});
      return;
    }
    try {
      McpHttpSecurity.validateHost(request.headers.value('host'), boundPort: port);
      McpHttpSecurity.validateOrigin(request.headers.value('Origin'), boundPort: port);
    } on McpException {
      await _json(request.response, HttpStatus.forbidden, {'error': 'forbidden_origin_or_host'});
      return;
    }
    final identity = _identity;
    if (identity == null) {
      await _json(request.response, HttpStatus.serviceUnavailable, {'error': 'not_ready'});
      return;
    }
    if (!_authorized(request, identity)) {
      request.response.headers.set(HttpHeaders.wwwAuthenticateHeader, 'Bearer');
      await _json(request.response, HttpStatus.unauthorized, {'error': 'unauthorized'});
      return;
    }
    final sessionId = request.headers.value(sessionHeader);
    if (sessionId == null || sessionId.isEmpty) {
      await _json(request.response, HttpStatus.badRequest, {'error': 'session_required'});
      return;
    }
    final protocolHeader = request.headers.value('MCP-Protocol-Version');
    if (protocolHeader == null || protocolHeader.isEmpty) {
      await _json(request.response, HttpStatus.badRequest, {'error': 'protocol_version_required'});
      return;
    }
    try {
      if (_sessions.lookup(sessionId, protocolVersion: protocolHeader) == null) {
        await _json(request.response, HttpStatus.notFound, {'error': 'unknown_session'});
        return;
      }
    } on McpException catch (error) {
      await _json(request.response, HttpStatus.badRequest, {'error': error.message});
      return;
    }
    _sessions.remove(sessionId);
    _idempotency.removeSession(sessionId);
    request.response.statusCode = HttpStatus.noContent;
    await request.response.close();
  }

  bool _authorized(HttpRequest request, LocalIdentity identity) {
    final token = _bearerToken(request);
    return token.isNotEmpty &&
        PairingCrypto.constantTimeEquals(utf8.encode(token), utf8.encode(identity.mcpToken));
  }

  String _bearerToken(HttpRequest request) {
    final header = request.headers.value(HttpHeaders.authorizationHeader);
    if (header == null) return '';
    if (!header.toLowerCase().startsWith('bearer ')) return '';
    return header.substring(7).trim();
  }

  Future<String> _readBody(HttpRequest request) async {
    final builder = BytesBuilder(copy: false);
    await for (final chunk in request) {
      builder.add(chunk);
      if (builder.length > 1024 * 1024) throw const _BodyTooLarge();
    }
    return utf8.decode(builder.takeBytes());
  }

  Future<void> _json(HttpResponse response, int status, Object body) async {
    // dart:io already reports a default `text/plain` content type before any
    // header is written, so `??=` never assigns and every JSON-RPC reply would
    // ship as text/plain -- which MCP streamable-HTTP clients reject.
    response.headers.contentType = ContentType.json;
    response.statusCode = status;
    response.headers.set(HttpHeaders.cacheControlHeader, 'no-store');
    response.write(jsonEncode(body));
    await response.close();
  }

  Future<void> _safeJson(HttpResponse response, int status, Object body) async {
    try {
      await _json(response, status, body);
    } on Object {
      // The client may have disconnected while the request was in flight.
    }
  }

  Future<void> _accepted(HttpResponse response) async {
    response.statusCode = HttpStatus.accepted;
    response.headers.set(HttpHeaders.cacheControlHeader, 'no-store');
    await response.close();
  }

  Map<String, Object?> _error(Object? id, int code, String message) => {
    'jsonrpc': '2.0',
    'id': id,
    'error': {'code': code, 'message': message},
  };

  String _cancellationKey(String sessionId, Object? requestId) => '$sessionId:${jsonEncode(requestId)}';

  String _nextCorrelation() {
    _requestCounter++;
    return '${_clock().toUtc().millisecondsSinceEpoch}-$_requestCounter';
  }

  Map<String, Object?> baseAudit() => {'at': _clock().toUtc().toIso8601String()};

  void _recordAudit(Map<String, Object?> entry) {
    _audit.add(entry);
    while (_audit.length > 200) {
      _audit.removeFirst();
    }
  }
}

class _BodyTooLarge implements Exception {
  const _BodyTooLarge();
}

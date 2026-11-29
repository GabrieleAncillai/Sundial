import 'dart:convert';
import 'dart:math' as math;

import 'mcp_errors.dart';

/// Protocol constants and version checks for MCP 2025-06-18.
abstract final class McpProtocol {
  static const jsonRpcVersion = '2.0';
  static const protocolVersion = '2025-06-18';

  /// Rejects a version this endpoint cannot negotiate.
  static void validateProtocolVersion(String version) {
    if (version != protocolVersion) {
      throw const McpException.invalidRequest('Unsupported MCP protocol version');
    }
  }
}

/// A validated, single JSON-RPC request or notification.
///
/// An absent [id] is a notification and [expectsResponse] is false. An explicit
/// `id: null` is a request and expects a response whose id is null.
class McpRpcRequest {
  McpRpcRequest._({required this.method, required this.params, required this.id, required this.hasId});

  /// Parses an already decoded JSON value without accepting batch envelopes.
  factory McpRpcRequest.fromJson(Object? json) {
    if (json is! Map) {
      throw const McpException.invalidRequest('A JSON-RPC message must be an object');
    }

    final envelope = <String, Object?>{};
    for (final entry in json.entries) {
      if (entry.key is! String) {
        throw const McpException.invalidRequest('JSON-RPC object keys must be strings');
      }
      envelope[entry.key as String] = entry.value;
    }

    if (envelope['jsonrpc'] != McpProtocol.jsonRpcVersion) {
      throw const McpException.invalidRequest('jsonrpc must be 2.0');
    }
    final method = envelope['method'];
    if (method is! String) {
      throw const McpException.invalidRequest('method must be a string');
    }

    Map<String, Object?>? params;
    if (envelope.containsKey('params')) {
      final rawParams = envelope['params'];
      if (rawParams is! Map) {
        throw const McpException.invalidRequest('params must be an object when present');
      }
      try {
        params = Map<String, Object?>.from(rawParams);
      } on TypeError {
        throw const McpException.invalidRequest('params must be an object when present');
      }
    }

    final hasId = envelope.containsKey('id');
    final id = hasId ? envelope['id'] : null;
    if (hasId && !_isValidId(id)) {
      throw const McpException.invalidRequest('id must be a string, finite number or null');
    }

    return McpRpcRequest._(method: method, params: params, id: id, hasId: hasId);
  }

  /// Decodes JSON text, reporting malformed JSON as JSON-RPC error -32700.
  factory McpRpcRequest.fromJsonString(String source) {
    try {
      return McpRpcRequest.fromJson(jsonDecode(source));
    } on McpException {
      rethrow;
    } on FormatException {
      throw const McpException(-32700, 'Parse error');
    }
  }

  final String method;
  final Map<String, Object?>? params;

  /// The request id, or null for a notification or an explicit null id.
  final Object? id;

  /// Whether the envelope contained an id member, including an explicit null.
  final bool hasId;

  /// Notifications must not receive a JSON-RPC response.
  bool get isNotification => !hasId;

  /// Whether the transport must return a result or error for this message.
  bool get expectsResponse => hasId;

  /// Reconstructs the envelope, preserving absent versus explicit null ids.
  Map<String, Object?> toJson() => <String, Object?>{
    'jsonrpc': McpProtocol.jsonRpcVersion,
    if (hasId) 'id': id,
    'method': method,
    if (params != null) 'params': params,
  };

  static bool _isValidId(Object? id) =>
      id == null || id is String || id is int || (id is double && id.isFinite);
}

/// Transport-independent validation of the HTTP metadata surrounding MCP.
///
/// These checks defend the local endpoint against DNS rebinding and accidental
/// cross-origin browser calls. The transport remains responsible for HTTP
/// status codes and for applying every check before dispatch.
abstract final class McpHttpSecurity {
  /// Allows native clients with no Origin and exact loopback browser origins.
  static void validateOrigin(String? origin, {required int boundPort}) {
    _validatePort(boundPort);
    if (origin == null) return;
    if (origin != 'http://127.0.0.1:$boundPort' && origin != 'http://localhost:$boundPort') {
      throw const McpException.invalidRequest('Origin is not allowed');
    }
  }

  /// Requires the HTTP Host to name the exact loopback interface and port.
  static void validateHost(String? host, {required int boundPort}) {
    _validatePort(boundPort);
    if (host != '127.0.0.1:$boundPort' && host != 'localhost:$boundPort') {
      throw const McpException.invalidRequest('Host is not allowed');
    }
  }

  /// Accepts the JSON media type, including an optional charset parameter.
  static void validateContentType(String? contentType) {
    if (contentType == null || contentType.split(';').first.trim().toLowerCase() != 'application/json') {
      throw const McpException.invalidRequest('Content-Type must be application/json');
    }
  }

  /// Returns media ranges whose quality is greater than zero.
  ///
  /// Parameters are case-insensitive, q defaults to 1, and malformed or
  /// out-of-range q values are rejected rather than guessed.
  static Set<String> parseAccept(String? header) {
    if (header == null) return const <String>{};

    final accepted = <String>{};
    for (final rawRange in header.split(',')) {
      final range = rawRange.trim();
      if (range.isEmpty) {
        throw const McpException.invalidRequest('Accept contains an empty media range');
      }
      final segments = range.split(';');
      final mediaType = segments.first.trim().toLowerCase();
      if (mediaType.isEmpty) {
        throw const McpException.invalidRequest('Accept contains an empty media type');
      }

      var quality = 1.0;
      var sawQuality = false;
      for (final rawParameter in segments.skip(1)) {
        final parameter = rawParameter.trim();
        final separator = parameter.indexOf('=');
        final name = (separator < 0 ? parameter : parameter.substring(0, separator)).trim().toLowerCase();
        if (name != 'q') continue;
        if (sawQuality || separator < 0) {
          throw const McpException.invalidRequest('Accept contains an invalid q value');
        }
        final parsed = double.tryParse(parameter.substring(separator + 1).trim());
        if (parsed == null || !parsed.isFinite || parsed < 0 || parsed > 1) {
          throw const McpException.invalidRequest('Accept contains an invalid q value');
        }
        quality = parsed;
        sawQuality = true;
      }
      if (quality > 0) accepted.add(mediaType);
    }
    return accepted;
  }

  /// Requires both MCP response media types when an Accept header is present.
  static void validateAccept(String? header) {
    if (header == null) return;
    final accepted = parseAccept(header);
    if (!accepted.contains('application/json') || !accepted.contains('text/event-stream')) {
      throw const McpException.invalidRequest(
        'Accept must include application/json and text/event-stream with non-zero quality',
      );
    }
  }

  static void _validatePort(int port) {
    if (port < 1 || port > 65535) {
      throw ArgumentError.value(port, 'boundPort', 'must be between 1 and 65535');
    }
  }
}

/// An established MCP session and its negotiated protocol state.
class McpSession {
  const McpSession._({
    required this.id,
    required this.protocolVersion,
    required this.initialized,
    required this.createdAt,
    required this.lastTouchedAt,
    required this.expiresAt,
  });

  final String id;
  final String protocolVersion;
  final bool initialized;
  final DateTime createdAt;
  final DateTime lastTouchedAt;
  final DateTime expiresAt;
}

/// A bounded, in-memory store of MCP sessions with sliding expiration.
///
/// Unknown and expired ids return null from [lookup]. At capacity the least
/// recently touched session is evicted. Session ids use 256 bits of secure
/// randomness by default; tests may inject an id generator.
class McpSessionStore {
  McpSessionStore({
    DateTime Function()? clock,
    this.lifetime = const Duration(hours: 1),
    this.maxSessions = hardMaxSessions,
    String Function()? idGenerator,
  }) : _clock = clock ?? DateTime.now,
       _idGenerator = idGenerator ?? _secureSessionId {
    if (lifetime <= Duration.zero) {
      throw ArgumentError.value(lifetime, 'lifetime', 'must be positive');
    }
    if (maxSessions < 1 || maxSessions > hardMaxSessions) {
      throw ArgumentError.value(maxSessions, 'maxSessions', 'must be between 1 and $hardMaxSessions');
    }
  }

  static const hardMaxSessions = 64;
  static final _random = math.Random.secure();

  final Duration lifetime;
  final int maxSessions;
  final DateTime Function() _clock;
  final String Function() _idGenerator;
  final _sessions = <String, McpSession>{};

  /// Creates an uninitialized session after validating the negotiated version.
  McpSession create({String protocolVersion = McpProtocol.protocolVersion}) {
    McpProtocol.validateProtocolVersion(protocolVersion);
    final now = _now();
    _purgeExpired(now);
    if (_sessions.length >= maxSessions) _evictOldest();

    var id = '';
    for (var attempt = 0; attempt < 16; attempt++) {
      final candidate = _idGenerator();
      if (candidate.isNotEmpty && candidate.length <= 256 && !_sessions.containsKey(candidate)) {
        id = candidate;
        break;
      }
    }
    if (id.isEmpty) throw StateError('Unable to generate a unique MCP session id');

    final session = McpSession._(
      id: id,
      protocolVersion: protocolVersion,
      initialized: false,
      createdAt: now,
      lastTouchedAt: now,
      expiresAt: now.add(lifetime),
    );
    _sessions[id] = session;
    return session;
  }

  /// Finds and touches a session, optionally checking a subsequent version
  /// header. An absent header remains compatible with older native clients.
  McpSession? lookup(String id, {String? protocolVersion}) {
    if (protocolVersion != null) McpProtocol.validateProtocolVersion(protocolVersion);
    final now = _now();
    final session = _sessions[id];
    if (session == null) return null;
    if (!now.isBefore(session.expiresAt)) {
      _sessions.remove(id);
      return null;
    }
    if (protocolVersion != null && protocolVersion != session.protocolVersion) {
      throw const McpException.invalidRequest('MCP-Protocol-Version does not match the session');
    }

    final touched = McpSession._(
      id: session.id,
      protocolVersion: session.protocolVersion,
      initialized: session.initialized,
      createdAt: session.createdAt,
      lastTouchedAt: now,
      expiresAt: now.add(lifetime),
    );
    _sessions[id] = touched;
    return touched;
  }

  /// Marks the initialized notification as observed for a live session.
  McpSession markInitialized(String id, {String? protocolVersion}) {
    final session = lookup(id, protocolVersion: protocolVersion);
    if (session == null) {
      throw const McpException.invalidRequest('Unknown or expired MCP session');
    }
    if (session.initialized) return session;

    final initialized = McpSession._(
      id: session.id,
      protocolVersion: session.protocolVersion,
      initialized: true,
      createdAt: session.createdAt,
      lastTouchedAt: session.lastTouchedAt,
      expiresAt: session.expiresAt,
    );
    _sessions[id] = initialized;
    return initialized;
  }

  /// Removes a session, returning false when it was unknown or expired.
  bool remove(String id) {
    _purgeExpired(_now());
    return _sessions.remove(id) != null;
  }

  /// The number of live sessions; expired entries are removed first.
  int get size {
    _purgeExpired(_now());
    return _sessions.length;
  }

  void clear() => _sessions.clear();

  DateTime _now() => _clock().toUtc();

  void _purgeExpired(DateTime now) {
    _sessions.removeWhere((_, session) => !now.isBefore(session.expiresAt));
  }

  void _evictOldest() {
    final oldest = _sessions.values.reduce(
      (current, candidate) => candidate.lastTouchedAt.isBefore(current.lastTouchedAt) ? candidate : current,
    );
    _sessions.remove(oldest.id);
  }

  static String _secureSessionId() {
    final bytes = List<int>.generate(32, (_) => _random.nextInt(256));
    return base64Url.encode(bytes).replaceAll('=', '');
  }
}

/// A lazy token bucket for one authenticated client or session.
///
/// The bucket starts full and refills one token per [refillInterval]. No timer
/// is needed; elapsed time is accounted for on each acquisition.
class McpRateLimiter {
  McpRateLimiter({required this.capacity, required this.refillInterval, DateTime Function()? clock})
    : _clock = clock ?? DateTime.now {
    if (capacity < 1) throw ArgumentError.value(capacity, 'capacity', 'must be positive');
    if (refillInterval <= Duration.zero) {
      throw ArgumentError.value(refillInterval, 'refillInterval', 'must be positive');
    }
    _tokens = capacity.toDouble();
    _updatedAt = _now();
  }

  final int capacity;
  final Duration refillInterval;
  final DateTime Function() _clock;
  late double _tokens;
  late DateTime _updatedAt;

  /// Consumes [tokens] when available, otherwise returns false.
  bool tryAcquire({int tokens = 1}) {
    if (tokens < 1) throw ArgumentError.value(tokens, 'tokens', 'must be positive');
    final now = _now();
    _refill(now);
    if (tokens > _tokens) return false;
    _tokens -= tokens;
    return true;
  }

  /// The currently available tokens, including lazily accrued refill.
  double get availableTokens {
    _refill(_now());
    return _tokens;
  }

  void reset() {
    _tokens = capacity.toDouble();
    _updatedAt = _now();
  }

  void _refill(DateTime now) {
    if (now.isBefore(_updatedAt)) {
      _updatedAt = now;
      return;
    }
    final elapsedMicros = now.difference(_updatedAt).inMicroseconds;
    if (elapsedMicros == 0) return;
    _tokens = math.min(capacity.toDouble(), _tokens + elapsedMicros / refillInterval.inMicroseconds);
    _updatedAt = now;
  }

  DateTime _now() => _clock().toUtc();
}

/// A bounded TTL cache for idempotent MCP tool calls.
///
/// Records are keyed by session and client key. Replaying the same canonical
/// tool/argument fingerprint returns the first successful result without
/// running the action again. Reusing a key for different input is a conflict.
/// Failed actions are removed so the client can retry them.
class McpIdempotencyStore {
  McpIdempotencyStore({
    DateTime Function()? clock,
    this.ttl = const Duration(minutes: 10),
    this.maxEntries = 256,
  }) : _clock = clock ?? DateTime.now {
    if (ttl <= Duration.zero) throw ArgumentError.value(ttl, 'ttl', 'must be positive');
    if (maxEntries < 1) throw ArgumentError.value(maxEntries, 'maxEntries', 'must be positive');
  }

  final Duration ttl;
  final int maxEntries;
  final DateTime Function() _clock;
  final _records = <({String sessionId, String key}), _IdempotencyEntry>{};

  /// Produces an order-independent JSON fingerprint, including nested maps.
  static String fingerprint(String tool, Map<String, Object?> arguments) {
    if (tool.trim().isEmpty || tool.length > 128) {
      throw const McpException.invalidParams('Tool name must be non-empty and at most 128 characters');
    }
    return _canonicalJson([tool, arguments], <Object>{});
  }

  /// Runs or replays a tool action for a session-scoped idempotency key.
  Future<T> run<T>({
    required String sessionId,
    required String key,
    required String tool,
    required Map<String, Object?> arguments,
    required Future<T> Function() action,
  }) async {
    _validateIdentifier(sessionId, 'sessionId');
    _validateIdentifier(key, 'key');
    final now = _now();
    _purgeExpired(now);
    final recordKey = (sessionId: sessionId, key: key);
    final fingerprint = McpIdempotencyStore.fingerprint(tool, arguments);
    final existing = _records[recordKey];
    if (existing != null) {
      if (existing.fingerprint != fingerprint) {
        throw const McpException.invalidParams('Idempotency key was already used for different input');
      }
      if (existing.completed) return existing.result as T;
      throw const McpException.invalidParams('Idempotency key is already in progress');
    }

    if (_records.length >= maxEntries) _evictOldest();
    final pending = _IdempotencyEntry(fingerprint: fingerprint, expiresAt: now.add(ttl), completed: false);
    _records[recordKey] = pending;

    try {
      final result = await action();
      if (identical(_records[recordKey], pending)) {
        _records[recordKey] = _IdempotencyEntry(
          fingerprint: fingerprint,
          expiresAt: pending.expiresAt,
          completed: true,
          result: result,
        );
      }
      return result;
    } on Object {
      if (identical(_records[recordKey], pending)) _records.remove(recordKey);
      rethrow;
    }
  }

  /// Drops cached calls belonging to a removed session.
  void removeSession(String sessionId) {
    _records.removeWhere((recordKey, _) => recordKey.sessionId == sessionId);
  }

  int get size {
    _purgeExpired(_now());
    return _records.length;
  }

  void clear() => _records.clear();

  static void _validateIdentifier(String value, String name) {
    if (value.isEmpty || value.length > 256) {
      throw McpException.invalidParams('$name must be non-empty and at most 256 characters');
    }
  }

  DateTime _now() => _clock().toUtc();

  void _purgeExpired(DateTime now) {
    _records.removeWhere((_, entry) => !now.isBefore(entry.expiresAt));
  }

  void _evictOldest() {
    final oldestKey = _records.keys.reduce(
      (current, candidate) =>
          _records[candidate]!.expiresAt.isBefore(_records[current]!.expiresAt) ? candidate : current,
    );
    _records.remove(oldestKey);
  }

  static String _canonicalJson(Object? value, Set<Object> stack) {
    if (value == null) return 'null';
    if (value is bool) return value ? 'true' : 'false';
    if (value is String) return jsonEncode(value);
    if (value is num) {
      if (!value.toDouble().isFinite) {
        throw const McpException.invalidParams('Tool arguments must contain finite JSON numbers');
      }
      return jsonEncode(value);
    }

    if (value is List) {
      if (!stack.add(value)) {
        throw const McpException.invalidParams('Tool arguments must not contain cycles');
      }
      try {
        return '[${value.map((item) => _canonicalJson(item, stack)).join(',')}]';
      } finally {
        stack.remove(value);
      }
    }
    if (value is Map) {
      if (!stack.add(value)) {
        throw const McpException.invalidParams('Tool arguments must not contain cycles');
      }
      try {
        final keys = <String>[];
        for (final key in value.keys) {
          if (key is! String) {
            throw const McpException.invalidParams('Tool argument object keys must be strings');
          }
          keys.add(key);
        }
        keys.sort();
        return '{${keys.map((key) => '${jsonEncode(key)}:${_canonicalJson(value[key], stack)}').join(',')}}';
      } finally {
        stack.remove(value);
      }
    }
    throw const McpException.invalidParams('Tool arguments must contain only JSON values');
  }
}

class _IdempotencyEntry {
  const _IdempotencyEntry({
    required this.fingerprint,
    required this.expiresAt,
    required this.completed,
    this.result,
  });

  final String fingerprint;
  final DateTime expiresAt;
  final bool completed;
  final Object? result;
}

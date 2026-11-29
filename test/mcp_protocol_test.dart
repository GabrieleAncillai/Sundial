import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/features/mcp/mcp_errors.dart';
import 'package:sundial/features/mcp/mcp_protocol.dart';

Matcher _mcpError(int code) => isA<McpException>().having((error) => error.code, 'code', code);

void main() {
  group('McpRpcRequest', () {
    test('accepts allowed id types and distinguishes notifications from null ids', () {
      for (final id in <Object?>['abc', 7, 1.5, null]) {
        final request = McpRpcRequest.fromJson({'jsonrpc': '2.0', 'id': id, 'method': 'ping'});
        expect(request.hasId, isTrue);
        expect(request.id, id);
        expect(request.isNotification, isFalse);
        expect(request.expectsResponse, isTrue);
        expect(request.toJson().containsKey('id'), isTrue);
      }

      final notification = McpRpcRequest.fromJson({
        'jsonrpc': '2.0',
        'method': 'notifications/initialized',
        'params': <String, Object?>{},
      });
      expect(notification.hasId, isFalse);
      expect(notification.isNotification, isTrue);
      expect(notification.expectsResponse, isFalse);
      expect(notification.toJson().containsKey('id'), isFalse);
      expect(notification.params, isEmpty);

      final explicitNull = McpRpcRequest.fromJson({'jsonrpc': '2.0', 'id': null, 'method': 'ping'});
      expect(explicitNull.hasId, isTrue);
      expect(explicitNull.isNotification, isFalse);
      expect(explicitNull.toJson()['id'], isNull);
    });

    test('rejects ids that are not strings, finite numbers or null', () {
      for (final id in <Object?>[
        true,
        <Object?>[],
        <Object?>{},
        double.nan,
        double.infinity,
        -double.infinity,
      ]) {
        expect(
          () => McpRpcRequest.fromJson({'jsonrpc': '2.0', 'id': id, 'method': 'ping'}),
          throwsA(_mcpError(-32600)),
          reason: 'id: $id',
        );
      }
    });

    test('rejects invalid envelopes', () {
      final invalid = <Object?>[
        <Object?>[],
        'not an object',
        <String, Object?>{'id': 1, 'method': 'ping'},
        <String, Object?>{'jsonrpc': '1.0', 'id': 1, 'method': 'ping'},
        <String, Object?>{'jsonrpc': '2.0', 'id': 1},
        <String, Object?>{'jsonrpc': '2.0', 'id': 1, 'method': 2},
        <String, Object?>{'jsonrpc': '2.0', 'id': 1, 'method': 'ping', 'params': null},
        <String, Object?>{'jsonrpc': '2.0', 'id': 1, 'method': 'ping', 'params': <Object?>[]},
        <String, Object?>{'jsonrpc': '2.0', 'id': 1, 'method': 'ping', 'params': 'bad'},
      ];
      for (final envelope in invalid) {
        expect(
          () => McpRpcRequest.fromJson(envelope),
          throwsA(_mcpError(-32600)),
          reason: 'envelope: $envelope',
        );
      }
    });

    test('reports malformed JSON as a parse error', () {
      expect(() => McpRpcRequest.fromJsonString('{'), throwsA(_mcpError(-32700)));
      expect(
        () => McpRpcRequest.fromJsonString('{"jsonrpc":"2.0","id":1,"method":"ping"} trailing'),
        throwsA(_mcpError(-32700)),
      );
    });
  });

  group('McpHttpSecurity', () {
    test('allows absent and exact loopback origins only', () {
      expect(() => McpHttpSecurity.validateOrigin(null, boundPort: 8765), returnsNormally);
      expect(() => McpHttpSecurity.validateOrigin('http://127.0.0.1:8765', boundPort: 8765), returnsNormally);
      expect(() => McpHttpSecurity.validateOrigin('http://localhost:8765', boundPort: 8765), returnsNormally);

      for (final origin in [
        'https://127.0.0.1:8765',
        'http://127.0.0.1:8766',
        'http://127.0.0.1:8765/',
        'http://127.0.0.1.evil:8765',
        'http://localhost.evil:8765',
        'http://localhost:8765, http://evil.example',
        'null',
        '',
      ]) {
        expect(
          () => McpHttpSecurity.validateOrigin(origin, boundPort: 8765),
          throwsA(_mcpError(-32600)),
          reason: 'origin: $origin',
        );
      }
    });

    test('requires the Host to match the bound loopback port', () {
      expect(() => McpHttpSecurity.validateHost('127.0.0.1:8765', boundPort: 8765), returnsNormally);
      expect(() => McpHttpSecurity.validateHost('localhost:8765', boundPort: 8765), returnsNormally);

      for (final host in [
        null,
        '127.0.0.1',
        'localhost',
        '127.0.0.1:8766',
        'localhost:80',
        '127.0.0.1.evil:8765',
      ]) {
        expect(
          () => McpHttpSecurity.validateHost(host, boundPort: 8765),
          throwsA(_mcpError(-32600)),
          reason: 'host: $host',
        );
      }
    });

    test('requires application/json Content-Type', () {
      expect(() => McpHttpSecurity.validateContentType('application/json'), returnsNormally);
      expect(() => McpHttpSecurity.validateContentType('Application/JSON; charset=utf-8'), returnsNormally);

      for (final contentType in [
        null,
        '',
        'text/plain',
        'application/json-patch+json',
        'text/event-stream',
      ]) {
        expect(
          () => McpHttpSecurity.validateContentType(contentType),
          throwsA(_mcpError(-32600)),
          reason: 'content type: $contentType',
        );
      }
    });

    test('parses Accept quality and requires both MCP media types', () {
      expect(McpHttpSecurity.parseAccept('application/json;q=0.5, text/event-stream; Q=1.0'), {
        'application/json',
        'text/event-stream',
      });
      expect(McpHttpSecurity.parseAccept('application/json;q=0, text/event-stream;q=0'), isEmpty);
      expect(McpHttpSecurity.parseAccept(null), isEmpty);
      expect(() => McpHttpSecurity.validateAccept(null), returnsNormally);
      expect(() => McpHttpSecurity.validateAccept('application/json, text/event-stream'), returnsNormally);

      for (final accept in [
        'application/json',
        'text/event-stream',
        'application/json;q=0, text/event-stream',
        'application/json, text/event-stream;q=0',
        '*/*',
        'application/json;q=2, text/event-stream',
        'application/json;q=bogus, text/event-stream',
      ]) {
        expect(
          () => McpHttpSecurity.validateAccept(accept),
          throwsA(_mcpError(-32600)),
          reason: 'accept: $accept',
        );
      }
    });

    test('validates the protocol version constant', () {
      expect(McpProtocol.protocolVersion, '2025-06-18');
      expect(() => McpProtocol.validateProtocolVersion(McpProtocol.protocolVersion), returnsNormally);
      expect(() => McpProtocol.validateProtocolVersion('2025-03-26'), throwsA(_mcpError(-32600)));
    });
  });

  group('McpSessionStore', () {
    late DateTime now;
    late int nextId;
    late McpSessionStore store;

    setUp(() {
      now = DateTime.utc(2026, 1, 1, 12);
      nextId = 0;
      store = McpSessionStore(
        clock: () => now,
        lifetime: const Duration(minutes: 10),
        maxSessions: 2,
        idGenerator: () => 'session-${nextId++}',
      );
    });

    test('creates uninitialized sessions with a negotiated version', () {
      final session = store.create();
      expect(session.id, 'session-0');
      expect(session.protocolVersion, McpProtocol.protocolVersion);
      expect(session.initialized, isFalse);
      expect(session.expiresAt, now.add(const Duration(minutes: 10)));
      expect(store.size, 1);

      final initialized = store.markInitialized(session.id);
      expect(initialized.initialized, isTrue);
      expect(store.lookup(session.id)!.initialized, isTrue);
      expect(() => store.create(protocolVersion: '2025-03-26'), throwsA(_mcpError(-32600)));
    });

    test('rejects unknown, expired and version-mismatched sessions', () {
      final session = store.create();
      expect(store.lookup('missing'), isNull);
      expect(() => store.markInitialized('missing'), throwsA(_mcpError(-32600)));
      expect(() => store.lookup(session.id, protocolVersion: '2025-03-26'), throwsA(_mcpError(-32600)));
      expect(store.lookup(session.id, protocolVersion: McpProtocol.protocolVersion), isNotNull);

      now = now.add(const Duration(minutes: 10));
      expect(store.lookup(session.id), isNull);
      expect(store.size, 0);
    });

    test('slides expiry on each successful lookup', () {
      final session = store.create();
      now = now.add(const Duration(minutes: 5));
      expect(store.lookup(session.id), isNotNull);

      now = now.add(const Duration(minutes: 9));
      expect(store.lookup(session.id), isNotNull);

      now = now.add(const Duration(minutes: 10));
      expect(store.lookup(session.id), isNull);
    });

    test('caps sessions by evicting the least recently used', () {
      final first = store.create();
      final second = store.create();
      now = now.add(const Duration(seconds: 1));
      store.lookup(first.id);

      final third = store.create();
      expect(store.size, 2);
      expect(store.lookup(first.id), isNotNull);
      expect(store.lookup(second.id), isNull);
      expect(store.lookup(third.id), isNotNull);
      expect(() => McpSessionStore(maxSessions: McpSessionStore.hardMaxSessions + 1), throwsArgumentError);
    });
  });

  group('McpRateLimiter', () {
    test('enforces a burst then refills lazily', () {
      var now = DateTime.utc(2026, 1, 1, 12);
      final limiter = McpRateLimiter(
        capacity: 2,
        refillInterval: const Duration(seconds: 10),
        clock: () => now,
      );

      expect(limiter.tryAcquire(), isTrue);
      expect(limiter.tryAcquire(), isTrue);
      expect(limiter.tryAcquire(), isFalse);

      now = now.add(const Duration(seconds: 5));
      expect(limiter.availableTokens, closeTo(0.5, 1e-9));
      expect(limiter.tryAcquire(), isFalse);

      now = now.add(const Duration(seconds: 5));
      expect(limiter.tryAcquire(), isTrue);
      expect(limiter.tryAcquire(), isFalse);

      now = now.add(const Duration(seconds: 20));
      expect(limiter.tryAcquire(), isTrue);
      expect(limiter.tryAcquire(), isTrue);
      expect(limiter.tryAcquire(), isFalse);

      limiter.reset();
      expect(limiter.tryAcquire(), isTrue);
      expect(() => limiter.tryAcquire(tokens: 0), throwsArgumentError);
    });
  });

  group('McpIdempotencyStore', () {
    late DateTime now;
    late McpIdempotencyStore store;

    setUp(() {
      now = DateTime.utc(2026, 1, 1, 12);
      store = McpIdempotencyStore(clock: () => now, ttl: const Duration(minutes: 1), maxEntries: 2);
    });

    test('replays a successful result for the same fingerprint', () async {
      var calls = 0;
      Future<Map<String, Object?>> action() async {
        calls++;
        return {'call': calls};
      }

      final first = await store.run<Map<String, Object?>>(
        sessionId: 's1',
        key: 'k1',
        tool: 'plan.create',
        arguments: {
          'title': 'Taxes',
          'nested': {'a': 1, 'b': 2},
        },
        action: action,
      );
      final replay = await store.run<Map<String, Object?>>(
        sessionId: 's1',
        key: 'k1',
        tool: 'plan.create',
        arguments: {
          'nested': {'b': 2, 'a': 1},
          'title': 'Taxes',
        },
        action: action,
      );

      expect(first, {'call': 1});
      expect(replay, {'call': 1});
      expect(calls, 1);
    });

    test('rejects a key reused for different input', () async {
      var calls = 0;
      Future<int> action() async {
        calls++;
        return calls;
      }

      await store.run<int>(
        sessionId: 's1',
        key: 'k1',
        tool: 'plan.create',
        arguments: {'title': 'Taxes'},
        action: action,
      );

      await expectLater(
        store.run<int>(
          sessionId: 's1',
          key: 'k1',
          tool: 'plan.create',
          arguments: {'title': 'Other'},
          action: action,
        ),
        throwsA(_mcpError(-32602)),
      );
      await expectLater(
        store.run<int>(
          sessionId: 's1',
          key: 'k1',
          tool: 'plan.update',
          arguments: {'title': 'Taxes'},
          action: action,
        ),
        throwsA(_mcpError(-32602)),
      );
      expect(calls, 1);
    });

    test('keeps sessions independent and expires completed entries', () async {
      var calls = 0;
      Future<int> action() async => ++calls;

      await store.run<int>(sessionId: 's1', key: 'k1', tool: 'ping', arguments: const {}, action: action);
      await store.run<int>(sessionId: 's2', key: 'k1', tool: 'ping', arguments: const {}, action: action);
      expect(calls, 2);

      now = now.add(const Duration(minutes: 1));
      await store.run<int>(sessionId: 's1', key: 'k1', tool: 'ping', arguments: const {}, action: action);
      expect(calls, 3);
      expect(store.size, 1);
    });

    test('does not cache failed actions', () async {
      var attempts = 0;
      Future<int> flaky() async {
        attempts++;
        if (attempts == 1) throw StateError('boom');
        return 7;
      }

      await expectLater(
        store.run<int>(sessionId: 's1', key: 'k1', tool: 'ping', arguments: const {}, action: flaky),
        throwsStateError,
      );
      expect(
        await store.run<int>(sessionId: 's1', key: 'k1', tool: 'ping', arguments: const {}, action: flaky),
        7,
      );
      expect(attempts, 2);
    });

    test('rejects concurrent work for the same key and stays bounded', () async {
      final completer = Completer<Map<String, Object?>>();
      final pending = store.run<Map<String, Object?>>(
        sessionId: 's1',
        key: 'k1',
        tool: 'ping',
        arguments: const {},
        action: () => completer.future,
      );

      await expectLater(
        store.run<Map<String, Object?>>(
          sessionId: 's1',
          key: 'k1',
          tool: 'ping',
          arguments: const {},
          action: () async => const {'unexpected': true},
        ),
        throwsA(_mcpError(-32602)),
      );

      completer.complete(const {'ok': true});
      expect(await pending, {'ok': true});

      await store.run<int>(
        sessionId: 's1',
        key: 'k2',
        tool: 'ping',
        arguments: const {},
        action: () async => 2,
      );
      await store.run<int>(
        sessionId: 's1',
        key: 'k3',
        tool: 'ping',
        arguments: const {},
        action: () async => 3,
      );
      expect(store.size, 2);
    });

    test('fingerprints include pagination and nested values, and reject cycles', () {
      expect(
        McpIdempotencyStore.fingerprint('tool', {'limit': 1}),
        isNot(McpIdempotencyStore.fingerprint('tool', {'limit': 2})),
      );
      expect(
        McpIdempotencyStore.fingerprint('tool', {
          'nested': {'a': 1, 'b': 2},
        }),
        McpIdempotencyStore.fingerprint('tool', {
          'nested': {'b': 2, 'a': 1},
        }),
      );

      final cyclic = <String, Object?>{};
      cyclic['self'] = cyclic;
      expect(() => McpIdempotencyStore.fingerprint('tool', cyclic), throwsA(_mcpError(-32602)));
      expect(
        () => McpIdempotencyStore.fingerprint('tool', {'value': double.infinity}),
        throwsA(_mcpError(-32602)),
      );
    });
  });
}

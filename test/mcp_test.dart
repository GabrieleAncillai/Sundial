import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/features/mcp/mcp_server.dart';
import 'package:sundial/models/app_settings.dart';
import 'package:sundial/models/home_item.dart';
import 'package:sundial/models/local_identity.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial/services/planner_repository.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:sqlite3/open.dart';

void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
    initializeTimeZones();
  });

  final now = DateTime.utc(2026, 11, 9, 12);
  final identity = LocalIdentity(
    deviceId: 'self',
    deviceName: 'Linux',
    username: 'tester',
    pinSalt: 'c2FsdA==',
    pinHash: 'aGFzaA==',
    certificatePem: 'cert',
    privateKeyPem: 'key',
    mcpToken: 'secret-token',
    createdAt: now,
    updatedAt: now,
  );
  late AppDatabase database;
  late McpServer server;
  late AppSettings settings;
  late int afterWriteCount;
  final clients = <_McpClient>[];

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    await database.seedDefaults();
    await database.saveIdentity(identity);
    settings = const AppSettings();
    afterWriteCount = 0;
    server = McpServer(
      repository: PlannerRepository(database),
      deviceTimeZone: () => 'Europe/Madrid',
      settings: () => settings,
      clock: () => now,
      afterWrite: () async {
        afterWriteCount++;
      },
    );
    await server.start(identity: identity, writesEnabled: false);
  });

  tearDown(() async {
    for (final client in clients) {
      client.close();
    }
    clients.clear();
    await server.stop();
    await database.close();
  });

  Future<_McpClient> newClient({bool initialized = true, String token = 'secret-token'}) async {
    final client = _McpClient(server, token: token);
    clients.add(client);
    if (initialized) await client.initializeSync();
    return client;
  }

  Future<void> restartWrites(bool enabled, {LocalIdentity? nextIdentity}) async {
    await server.start(identity: nextIdentity ?? identity, writesEnabled: enabled, port: server.boundPort);
  }

  test('initializes a session, requires initialized state and lists modules', () async {
    final client = await newClient();
    final tools = await client.listTools();
    final names = tools.map((tool) => tool['name']).whereType<String>().toList();
    expect(
      names,
      containsAll(['plan.today', 'plan.range', 'home.inventory', 'work.next_shifts', 'stats.summary']),
    );
    expect(names, isNot(contains('plan.create')));
    expect(names.length, greaterThan(20));
    expect(server.allToolNames.length, greaterThan(50));
  });

  test('answers JSON-RPC replies as application/json', () async {
    // dart:io defaults an unset content type to text/plain, and MCP clients
    // reject anything but application/json or text/event-stream.
    final client = await newClient(initialized: false);
    final initialize = await client.initializeOnly();
    expect(initialize.status, HttpStatus.ok);
    expect(initialize.headers.contentType?.mimeType, ContentType.json.mimeType);

    final tools = await client.listToolsRaw();
    expect(tools.status, HttpStatus.ok);
    expect(tools.headers.contentType?.mimeType, ContentType.json.mimeType);
  });

  test('exports read-only CSV and calendar text without touching disk', () async {
    final client = await newClient();
    final csv = await client.call('data.export', {
      'format': 'entries_csv',
      'start': '2026-11-09',
      'end': '2026-11-09',
    });
    expect(csv['filename'], 'sundial-entries-2026-11-09-2026-11-09.csv');
    expect(csv['mimeType'], 'text/csv');
    expect(csv['content'], contains('title,space,kind'));

    final ics = await client.call('data.export', {
      'format': 'calendar_ics',
      'start': '2026-11-09',
      'end': '2026-11-09',
    });
    expect(ics['filename'], endsWith('.ics'));
    expect(ics['content'], contains('BEGIN:VCALENDAR'));
  });

  test('requires initialize, a session and a matching protocol version', () async {
    final anonymous = await newClient(initialized: false);
    final missingSession = await anonymous.rawPost({
      'jsonrpc': '2.0',
      'id': 1,
      'method': 'tools/list',
    }, useSession: false);
    expect(missingSession.status, HttpStatus.badRequest);

    final initialized = await newClient();
    expect((await initialized.initializeOnly()).statusCode, HttpStatus.ok);
    expect((await initialized.listToolsRaw()).statusCode, HttpStatus.ok);

    final badProtocol = await initialized.rawPost({
      'jsonrpc': '2.0',
      'id': 2,
      'method': 'tools/list',
    }, protocolVersion: 'garbage');
    expect(badProtocol.status, HttpStatus.badRequest);

    final unknown = await initialized.rawPost({
      'jsonrpc': '2.0',
      'id': 3,
      'method': 'tools/list',
    }, sessionOverride: 'unknown');
    expect(unknown.status, HttpStatus.notFound);
  });

  test('rejects hostile origin and host metadata before dispatch', () async {
    final client = await newClient(initialized: false);
    final response = await client.rawPost(
      {'jsonrpc': '2.0', 'id': 1, 'method': 'initialize', 'params': {}},
      origin: 'https://evil.example',
      useSession: false,
      protocolVersion: null,
    );
    expect(response.status, HttpStatus.forbidden);
  });

  test('returns no body for notifications and accepts cancellation', () async {
    final client = await newClient();
    final initialized = await client.notify('notifications/initialized');
    expect(initialized.status, HttpStatus.accepted);
    expect(initialized.body, isEmpty);
    final cancelled = await client.notify('notifications/cancelled', {'requestId': 99});
    expect(cancelled.status, HttpStatus.accepted);
    expect(cancelled.body, isEmpty);
  });

  test('rejects malformed JSON-RPC ids', () async {
    final client = await newClient();
    final response = await client.rawPost({
      'jsonrpc': '2.0',
      'id': <String, Object?>{},
      'method': 'ping',
    }, useSession: true);
    expect(response.status, HttpStatus.badRequest);
    expect(response.json['error']['code'], -32600);
  });

  test('DELETE requires and terminates a live session', () async {
    final client = await newClient();
    final missing = await client.delete(useSession: false);
    expect(missing.status, HttpStatus.badRequest);
    final deleted = await client.delete();
    expect(deleted.status, HttpStatus.noContent);
    final after = await client.rawPost({'jsonrpc': '2.0', 'id': 1, 'method': 'tools/list'}, useSession: true);
    expect(after.status, HttpStatus.notFound);
  });

  test('write tools are gated and rich creation honors defaults and afterWrite', () async {
    final blocked = await newClient();
    final blockedCreate = await blocked.callRaw('plan.create', {
      'spaceId': 'personal',
      'title': 'Blocked',
      'date': '2026-11-10',
    });
    expect(blockedCreate.json['error'], isNotNull);

    await restartWrites(true);
    settings = const AppSettings(timezoneOverride: 'America/New_York', defaultReminderOffsets: [10, 60]);
    final client = await newClient();
    final tools = await client.listTools();
    expect(tools.map((tool) => tool['name']), contains('plan.create'));

    final created = await client.call('plan.create', {
      'spaceId': 'personal',
      'title': 'Created by agent',
      'date': '2026-11-10',
      'startMinute': 600,
      'endMinute': 660,
    });
    final entryId = created['id'] as String;
    final entry = await database.readEntry(entryId);
    expect(entry!.timeZone, 'America/New_York');
    final reminders = await database.readRemindersForEntry(entryId);
    expect(reminders, hasLength(2));
    expect(afterWriteCount, 1);
    expect(created['entry'], isA<Map<Object?, Object?>>());
    expect(created['reminders'], isA<List<Object?>>());
    expect(
      server.auditSnapshot.any((entry) => entry['tool'] == 'plan.create' && entry['ok'] == true),
      isTrue,
    );
  });

  test('stop is idempotent and the endpoint can start again', () async {
    await server.stop();
    await server.stop();
    expect(server.boundPort, 0);
    await server.start(identity: identity, writesEnabled: false);
    final client = await newClient();
    expect((await client.listToolsRaw()).statusCode, HttpStatus.ok);
  });

  test('rejects empty tokens and non-loopback binds', () async {
    final empty = identity.copyWith(mcpToken: '');
    await expectLater(server.start(identity: empty, writesEnabled: false), throwsA(anything));
    expect(server.boundPort, greaterThan(0), reason: 'the running endpoint must survive a rejected start');
    await expectLater(
      server.start(identity: identity, writesEnabled: false, address: InternetAddress.anyIPv4),
      throwsA(anything),
    );
  });

  test('recurring occurrence completion never moves the series anchor', () async {
    await database.saveEntry(
      Entry(
        id: 'counted',
        spaceId: 'personal',
        title: 'Counted',
        date: LocalDate.parse('2026-11-01'),
        allDay: true,
        recurrence: const RecurrenceRule(frequency: RecurrenceFrequency.daily, count: 10),
        createdAt: now,
        updatedAt: now,
      ),
    );
    await restartWrites(true);
    final client = await newClient();
    final result = await client.call('plan.update', {
      'entryId': 'counted',
      'scope': 'occurrence',
      'occurrenceDate': '2026-11-08',
      'status': 'done',
    });
    expect(result['updated'], isTrue);
    final entry = await database.readEntry('counted');
    expect(entry!.date, LocalDate.parse('2026-11-01'));
    final completions = await database.watchEntryCompletions().first;
    expect(completions['counted'], contains(LocalDate.parse('2026-11-08')));
    final past = await database
        .watchEntriesBetween(LocalDate.parse('2026-11-01'), LocalDate.parse('2026-11-07'), 'Europe/Madrid')
        .first;
    expect(past, isNotEmpty);
  });

  test('failed series update does not commit a partial title', () async {
    await database.saveEntry(
      Entry(
        id: 'series',
        spaceId: 'personal',
        title: 'Series',
        date: LocalDate.parse('2026-11-01'),
        allDay: true,
        recurrence: const RecurrenceRule(frequency: RecurrenceFrequency.daily),
        createdAt: now,
        updatedAt: now,
      ),
    );
    await restartWrites(true);
    final client = await newClient();
    final response = await client.callRaw('plan.update', {
      'entryId': 'series',
      'title': 'Changed',
      'status': 'done',
    });
    expect(response.json['error'], isNotNull);
    expect((await database.readEntry('series'))!.title, 'Series');
  });

  test('plan.create and plan.update accept notes and title through the schema validator', () async {
    await restartWrites(true);
    final client = await newClient();
    final created = await client.call('plan.create', {
      'title': 'Example entry',
      'spaceId': 'home',
      'date': '2026-12-01',
      'allDay': true,
      'notes': 'Example notes',
      'reminders': <Object?>[],
    });
    expect(created['created'], isTrue);
    expect((created['entry'] as Map)['notes'], 'Example notes');

    final updated = await client.call('plan.update', {
      'entryId': created['id'],
      'title': 'Updated example entry',
      'notes': 'Updated example notes',
    });
    expect(updated['updated'], isTrue);
    final entry = await database.readEntry(created['id'] as String);
    expect(entry!.title, 'Updated example entry');
    expect(entry.notes, 'Updated example notes');
  });

  test('invalid occurrence dates are rejected', () async {
    await database.saveEntry(
      Entry(
        id: 'one-day',
        spaceId: 'personal',
        title: 'One day',
        date: LocalDate.parse('2026-11-01'),
        allDay: true,
        recurrence: const RecurrenceRule(frequency: RecurrenceFrequency.daily, count: 1),
        createdAt: now,
        updatedAt: now,
      ),
    );
    await restartWrites(true);
    final client = await newClient();
    final response = await client.callRaw('plan.complete', {'entryId': 'one-day', 'date': '2026-11-02'});
    expect(response.json['error'], isNotNull);
  });

  test('idempotency replays one write and rejects a conflicting reuse', () async {
    await restartWrites(true);
    final client = await newClient();
    final arguments = {
      'spaceId': 'personal',
      'title': 'Idempotent',
      'date': '2026-11-10',
      'allDay': true,
      'idempotencyKey': 'create-1',
    };
    final first = await client.call('plan.create', arguments);
    final second = await client.call('plan.create', arguments);
    expect(second['id'], first['id']);
    final conflict = await client.callRaw('plan.create', {...arguments, 'title': 'Different'});
    expect(conflict.json['error'], isNotNull);
    expect(await database.readEntry(first['id'] as String), isNotNull);
  });

  test('shopping tools reject unknown ids and update linked stock', () async {
    await restartWrites(true);
    await database.saveContext(
      const PlannerContext(id: 'home1', spaceId: 'home', name: 'Home', colorValue: 0xFF5B7F6B),
    );
    await database.saveHomeItem(const HomeItem(id: 'rice', name: 'Rice', quantity: 1, unit: 'kg'));
    final client = await newClient();
    final missing = await client.callRaw('home.shopping_check', {
      'shoppingItemId': 'missing',
      'checked': true,
    });
    expect(missing.json['error'], isNotNull);

    final added = await client.call('home.shopping_add', {
      'name': 'Rice',
      'quantity': 2,
      'homeItemId': 'rice',
      'contextId': 'home1',
    });
    final checked = await client.call('home.shopping_check', {
      'shoppingItemId': added['id'],
      'checked': true,
    });
    expect(checked['checked'], isTrue);
    final home = (await database.watchHomeItems().first).singleWhere((item) => item.id == 'rice');
    expect(home.quantity, 3);
  });

  test('token rotation invalidates old credentials and sessions', () async {
    final rotated = identity.copyWith(mcpToken: 'rotated-token');
    await restartWrites(false, nextIdentity: rotated);
    final staleClient = _McpClient(server, token: 'secret-token');
    clients.add(staleClient);
    final oldResponse = await staleClient.initializeOnly();
    expect(oldResponse.status, HttpStatus.unauthorized);

    final newClientInstance = await newClient(token: 'rotated-token');
    expect((await newClientInstance.listToolsRaw()).statusCode, HttpStatus.ok);
  });

  test('rate limiting rejects requests beyond the configured bucket', () async {
    final database2 = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    await database2.seedDefaults();
    await database2.saveIdentity(identity);
    final limitedServer = McpServer(
      repository: PlannerRepository(database2),
      deviceTimeZone: () => 'Europe/Madrid',
      settings: () => const AppSettings(),
      clock: () => now,
      rateLimitCapacity: 2,
      rateLimitRefill: const Duration(hours: 1),
    );
    addTearDown(() async {
      await limitedServer.stop();
      await database2.close();
    });
    await limitedServer.start(identity: identity, writesEnabled: false);
    final client = _McpClient(limitedServer, token: 'secret-token');
    clients.add(client);
    await client.initializeSync();
    final response = await client.rawPost({'jsonrpc': '2.0', 'id': 10, 'method': 'tools/list'});
    expect(response.status, HttpStatus.tooManyRequests);
  });
}

class _McpClient {
  _McpClient(this.server, {required this.token}) : _client = HttpClient();

  final McpServer server;
  final String token;
  final HttpClient _client;
  String? sessionId;
  int _nextId = 1;

  void close() => _client.close(force: true);

  Future<_RawResponse> initializeOnly() async {
    final response = await rawPost(
      {
        'jsonrpc': '2.0',
        'id': _nextId++,
        'method': 'initialize',
        'params': {
          'protocolVersion': McpServer.protocolVersion,
          'capabilities': <String, Object?>{},
          'clientInfo': {'name': 'sundial-test', 'version': '1'},
        },
      },
      useSession: false,
      protocolVersion: null,
    );
    sessionId = response.headers.value(McpServer.sessionHeader);
    return response;
  }

  Future<_RawResponse> initializeSync() async {
    final response = await initializeOnly();
    if (response.statusCode != HttpStatus.ok) {
      throw StateError('initialize failed: ${response.statusCode} ${response.body}');
    }
    await notify('notifications/initialized');
    return response;
  }

  Future<_RawResponse> rawPost(
    Map<String, Object?> body, {
    bool useSession = true,
    String? protocolVersion = McpServer.protocolVersion,
    String? sessionOverride,
    String? origin,
  }) async {
    final request = await _client.postUrl(
      Uri(scheme: 'http', host: '127.0.0.1', port: server.boundPort, path: McpServer.path),
    );
    request.headers.contentType = ContentType.json;
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    request.headers.set(HttpHeaders.acceptHeader, 'application/json, text/event-stream');
    if (origin != null) request.headers.set('Origin', origin);
    final selectedSession = sessionOverride ?? sessionId;
    if (useSession && selectedSession != null) {
      request.headers.set(McpServer.sessionHeader, selectedSession);
    }
    if (protocolVersion != null) request.headers.set('MCP-Protocol-Version', protocolVersion);
    request.write(jsonEncode(body));
    final response = await request.close();
    final text = await utf8.decoder.bind(response).join();
    final decoded = text.isEmpty ? <String, dynamic>{} : jsonDecode(text) as Map<String, dynamic>;
    return _RawResponse(response.statusCode, response.headers, text, decoded);
  }

  Future<_RawResponse> notify(String method, [Map<String, Object?>? params]) =>
      rawPost({'jsonrpc': '2.0', 'method': method, 'params': ?params});

  Future<_RawResponse> listToolsRaw() => rawPost({'jsonrpc': '2.0', 'id': _nextId++, 'method': 'tools/list'});

  Future<List<Map<String, dynamic>>> listTools() async {
    final response = await listToolsRaw();
    final result = response.json['result'] as Map<String, dynamic>?;
    final tools = result?['tools'] as List<Object?>?;
    return (tools ?? const <Object?>[])
        .cast<Map<Object?, Object?>>()
        .map((tool) => Map<String, dynamic>.from(tool))
        .toList();
  }

  Future<Map<String, dynamic>> call(String name, Map<String, Object?> arguments) async {
    final response = await callRaw(name, arguments);
    final result = response.json['result'];
    if (result is! Map<Object?, Object?>) {
      throw StateError('Tool call failed: ${response.body}');
    }
    final structured = result['structuredContent'];
    if (structured is Map<Object?, Object?>) return Map<String, dynamic>.from(structured);
    final content = result['content'] as List?;
    if (content == null || content.isEmpty) return <String, dynamic>{};
    return jsonDecode((content.single as Map<Object?, Object?>)['text'] as String) as Map<String, dynamic>;
  }

  Future<_RawResponse> callRaw(String name, Map<String, Object?> arguments) => rawPost({
    'jsonrpc': '2.0',
    'id': _nextId++,
    'method': 'tools/call',
    'params': {'name': name, 'arguments': arguments},
  });

  Future<_RawResponse> delete({bool useSession = true}) async {
    final request = await _client.deleteUrl(
      Uri(scheme: 'http', host: '127.0.0.1', port: server.boundPort, path: McpServer.path),
    );
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    request.headers.set(HttpHeaders.acceptHeader, 'application/json, text/event-stream');
    if (useSession && sessionId != null) request.headers.set(McpServer.sessionHeader, sessionId!);
    request.headers.set('MCP-Protocol-Version', McpServer.protocolVersion);
    final response = await request.close();
    final text = await utf8.decoder.bind(response).join();
    return _RawResponse(
      response.statusCode,
      response.headers,
      text,
      text.isEmpty ? <String, dynamic>{} : jsonDecode(text) as Map<String, dynamic>,
    );
  }
}

class _RawResponse {
  const _RawResponse(this.status, this.headers, this.body, this.json);

  final int status;
  final HttpHeaders headers;
  final String body;
  final Map<String, dynamic> json;

  int get statusCode => status;
}

import 'dart:ffi';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/features/mcp/mcp_server.dart';
import 'package:sundial/features/sync/sync_service.dart';
import 'package:sundial/models/app_settings.dart';
import 'package:sundial/models/local_identity.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial/services/background_sync.dart';
import 'package:sundial/features/media/media_store.dart';
import 'package:sundial/services/planner_repository.dart';
import 'package:sundial/state/providers.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:sqlite3/open.dart';

class _FakeBackground implements BackgroundSync {
  int starts = 0;
  int stops = 0;

  @override
  Future<void> start() async => starts++;

  @override
  Future<void> stop() async => stops++;
}

class _FakeSync implements SyncService {
  _FakeSync({required bool running}) : state = ValueNotifier(SyncState(running: running));

  @override
  final ValueNotifier<SyncState> state;

  int starts = 0;
  int stops = 0;

  @override
  Future<void> start() async => starts++;

  @override
  Future<void> stop() async => stops++;

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

class _FakeMcp implements McpServer {
  int stops = 0;

  @override
  Future<int> start({
    required LocalIdentity identity,
    required bool writesEnabled,
    int port = 0,
    InternetAddress? address,
  }) async => port;

  @override
  Future<void> stop() async => stops++;

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
    initializeTimeZones();
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late AppDatabase database;
  late Directory media;

  setUp(() async {
    media = await Directory.systemTemp.createTemp('sundial-coordinator-media');
    database = AppDatabase(
      NativeDatabase.memory(),
      defaultTimeZone: 'Europe/Madrid',
      mediaStore: MediaStore(directory: media),
    );
    await database.seedDefaults();
  });

  tearDown(() async {
    await database.close();
    if (media.existsSync()) await media.delete(recursive: true);
  });

  ServiceCoordinator coordinator({
    required bool running,
    required _FakeBackground background,
    _FakeSync? sync,
    _FakeMcp? mcp,
  }) => ServiceCoordinator(
    repository: PlannerRepository(database),
    sync: sync ?? _FakeSync(running: running),
    mcp: mcp ?? _FakeMcp(),
    background: background,
  );

  test('starts the background service once the endpoint is up', () async {
    final background = _FakeBackground();
    await coordinator(
      running: true,
      background: background,
    ).apply(const AppSettings(onlineEnabled: true, syncEnabled: true));

    expect(background.starts, 1);
    expect(background.stops, 0);
  });

  test('does not start LAN sync until its own switch is enabled', () async {
    final background = _FakeBackground();
    final sync = _FakeSync(running: true);
    await coordinator(
      running: true,
      background: background,
      sync: sync,
    ).apply(const AppSettings(onlineEnabled: true));

    expect(sync.starts, 0);
    expect(background.starts, 0);
  });

  test('does not announce a service when the endpoint did not start', () async {
    final background = _FakeBackground();
    await coordinator(
      running: false,
      background: background,
    ).apply(const AppSettings(onlineEnabled: true, syncEnabled: true));

    expect(background.starts, 0);
    expect(background.stops, 1);
  });

  test('stops the background service when online features are turned off', () async {
    final background = _FakeBackground();
    final sync = _FakeSync(running: true);
    await coordinator(running: true, background: background, sync: sync).apply(const AppSettings());

    expect(sync.stops, 1);
    expect(background.stops, 1);
  });
}

import 'dart:ffi';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/features/media/media_store.dart';
import 'package:sundial/features/sync/device_certificate.dart';
import 'package:sundial/features/sync/lan_server.dart';
import 'package:sundial/features/sync/sync_store.dart';
import 'package:sundial/models/local_identity.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial/services/planner_repository.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:sqlite3/open.dart';

/// The rebind check must prove the listening socket is still there, not just
/// that the address is still assigned. Android closes the sockets of a
/// backgrounded app while the Dart objects survive, which is how a device ends
/// up "online" on the devices page and unreachable on the wire.
void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
    initializeTimeZones();
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late AppDatabase database;
  late Directory media;
  late LocalIdentity identity;
  late DateTime now;

  setUp(() async {
    now = DateTime.utc(2026, 12, 14, 9);
    media = await Directory.systemTemp.createTemp('sundial-liveness-media');
    database = AppDatabase(
      NativeDatabase.memory(),
      defaultTimeZone: 'Europe/Madrid',
      mediaStore: MediaStore(directory: media),
    );
    await database.seedDefaults();
    final certificate = await generateDeviceCertificate(deviceId: 'liveness');
    identity = LocalIdentity(
      deviceId: 'liveness',
      deviceName: 'Liveness',
      username: 'tester',
      pinSalt: 'c2FsdA==',
      pinHash: 'aGFzaA==',
      certificatePem: certificate.certificatePem,
      privateKeyPem: certificate.privateKeyPem,
      mcpToken: 'token',
      createdAt: DateTime.utc(2026, 12, 14, 8),
      updatedAt: DateTime.utc(2026, 12, 14, 8),
    );
  });

  tearDown(() async {
    await database.close();
    if (media.existsSync()) await media.delete(recursive: true);
  });

  LanServer buildServer({required Future<List<NetworkCandidate>> Function() candidates}) => LanServer(
    repository: PlannerRepository(database),
    syncStore: SyncStore(database),
    deviceTimeZone: () => 'Europe/Madrid',
    clock: () => now,
    networkCandidates: candidates,
  );

  test('a live endpoint on the preferred address needs no rebind', () async {
    final server = buildServer(candidates: () async => const []);
    addTearDown(server.dispose);
    await server.start(identity: identity, address: InternetAddress.loopbackIPv4);

    // Skip the start-up grace window so the check really opens a socket: the
    // self-connect has to reach the real listener, because a false negative
    // here would tear the endpoint down every fifteen seconds.
    now = now.add(const Duration(seconds: 10));
    expect(await server.needsRebind(), isFalse);
  });

  test('a LAN address that appeared while bound to loopback forces a rebind', () async {
    final server = buildServer(
      candidates: () async => const [(interfaceName: 'wlp3s0', address: '192.168.1.50')],
    );
    addTearDown(server.dispose);
    await server.start(identity: identity, address: InternetAddress.loopbackIPv4);

    expect(await server.needsRebind(), isTrue);
  });

  test('a stopped endpoint always needs a rebind', () async {
    final server = buildServer(candidates: () async => const []);
    addTearDown(server.dispose);
    await server.start(identity: identity, address: InternetAddress.loopbackIPv4);
    await server.stop();

    expect(await server.needsRebind(), isTrue);
  });
}

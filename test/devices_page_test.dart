import 'dart:ffi';

import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/features/sync/identity_service.dart';
import 'package:sundial/features/sync/lan_client.dart';
import 'package:sundial/features/sync/lan_server.dart';
import 'package:sundial/features/sync/pages/devices_page.dart';
import 'package:sundial/features/sync/peer_discovery.dart';
import 'package:sundial/features/sync/sync_engine.dart';
import 'package:sundial/features/sync/sync_service.dart';
import 'package:sundial/features/sync/sync_store.dart';
import 'package:sundial/models/paired_device.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial/services/planner_repository.dart';
import 'package:sundial/state/providers.dart';
import 'package:sundial/theme/app_theme.dart';
import 'package:sqlite3/open.dart';

void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
  });

  testWidgets('creates the local pairing identity from the devices page', (tester) async {
    final database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    addTearDown(database.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(database),
          deviceTimeZoneProvider.overrideWith(() => DeviceTimeZoneController(initial: 'Europe/Madrid')),
          identityServiceProvider.overrideWithValue(
            IdentityService(PlannerRepository(database), certificateKeySize: 1024),
          ),
        ],
        child: MaterialApp(
          theme: SundialTheme.light,
          locale: const Locale('en'),
          localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
          supportedLocales: AppLocalizations.supportedLocales,
          home: const DevicesPage(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Pairing identity'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), 'tester');
    await tester.enterText(find.byType(TextField).at(1), 'Test device');
    await tester.enterText(find.byType(TextField).at(2), '482106');
    await tester.tap(find.text('Create identity'));
    await tester.pump();

    for (var index = 0; index < 100; index++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
      if (await database.readIdentity() != null) break;
    }

    final identity = await database.readIdentity();
    expect(identity, isNotNull);
    expect(identity!.username, 'tester');
    expect(identity.deviceName, 'Test device');
    expect(identity.pinHash, isNot('482106'));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('shows the peer online state and opens its connection details', (tester) async {
    final database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    addTearDown(database.close);
    await database.seedDefaults();
    final repository = PlannerRepository(database);
    final identityService = IdentityService(repository, certificateKeySize: 1024);
    await tester.runAsync(
      () => identityService.create(username: 'tester', deviceName: 'Phone', pin: '482106'),
    );
    final now = DateTime.utc(2026, 12, 7, 10, 42);
    final device = PairedDevice(
      id: 'peer',
      name: 'Studio',
      username: 'tester',
      certificateFingerprint: 'fingerprint',
      sharedKey: 'key',
      host: '192.168.1.44',
      port: 45071,
      lastSeenAt: now,
      createdAt: now,
      updatedAt: now,
    );
    await database.savePairedDevice(device);
    final service = SyncService(
      repository: repository,
      identityService: identityService,
      client: LanClient(repository),
      server: LanServer(
        repository: repository,
        syncStore: SyncStore(database),
        deviceTimeZone: () => 'Europe/Madrid',
      ),
      discovery: BonsoirPeerDiscovery(),
      store: SyncStore(database),
      engine: SyncEngine(store: SyncStore(database), transport: LanClient(repository)),
    );
    addTearDown(service.close);
    service.state.value = SyncState(
      running: true,
      discoveryAvailable: true,
      port: 45071,
      address: '192.168.1.10',
      lanBound: true,
      peers: {
        device.id: const PeerSyncState(
          presence: PeerPresence.online,
          lastContactAt: null,
          lastProbeSucceeded: true,
          nearby: true,
        ),
      },
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(database),
          deviceTimeZoneProvider.overrideWith(() => DeviceTimeZoneController(initial: 'Europe/Madrid')),
          syncServiceProvider.overrideWithValue(service),
        ],
        child: MaterialApp(
          theme: SundialTheme.light,
          locale: const Locale('en'),
          localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
          supportedLocales: AppLocalizations.supportedLocales,
          home: const DevicesPage(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Studio'), findsOneWidget);
    expect(find.text('Online'), findsWidgets);
    expect(find.text('Online · 192.168.1.10:45071'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.info_outline));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Connection details'), findsOneWidget);
    expect(find.text('192.168.1.44:45071'), findsWidgets);
    expect(find.text('Last successful contact'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}

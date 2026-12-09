import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/features/sync/sync_service.dart';
import 'package:sundial/features/sync/widgets/connection_details_sheet.dart';
import 'package:sundial/features/sync/widgets/sync_presence_pill.dart';
import 'package:sundial/models/paired_device.dart';
import 'package:sundial/theme/app_theme.dart';

void main() {
  Widget harness(Widget child) => MaterialApp(
    theme: SundialTheme.light,
    locale: const Locale('en'),
    localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: Center(child: child)),
  );

  testWidgets('the presence pill names every connection state', (tester) async {
    Future<void> pump(PeerPresence presence, {bool checking = false}) =>
        tester.pumpWidget(harness(SyncPresencePill(presence: presence, checking: checking)));

    await pump(PeerPresence.online);
    expect(find.text('Online'), findsOneWidget);

    await pump(PeerPresence.offline);
    expect(find.text('Offline'), findsOneWidget);

    await pump(PeerPresence.unknown);
    expect(find.text('Not detected'), findsOneWidget);

    await pump(PeerPresence.online, checking: true);
    expect(find.text('Checking…'), findsOneWidget);
  });

  testWidgets('connection details show the address, probes and sync state', (tester) async {
    var checked = false;
    final device = PairedDevice(
      id: 'peer',
      name: 'Studio',
      username: 'tester',
      certificateFingerprint: 'fingerprint',
      sharedKey: 'key',
      host: '192.168.1.44',
      port: 45071,
      lastSeenAt: DateTime.utc(2026, 12, 7, 10, 42),
      createdAt: DateTime.utc(2026, 12, 1),
      updatedAt: DateTime.utc(2026, 12, 7, 10, 42),
    );
    final peer = PeerSyncState(
      presence: PeerPresence.online,
      lastContactAt: DateTime.utc(2026, 12, 7, 10, 42),
      lastProbeAt: DateTime.utc(2026, 12, 7, 10, 42),
      lastProbeSucceeded: true,
      lastPullAt: DateTime.utc(2026, 12, 7, 10, 41),
      lastDiscoveredAt: DateTime.utc(2026, 12, 7, 10, 40),
      nearby: true,
    );

    await tester.pumpWidget(
      harness(
        SyncConnectionDetailsSheet(
          device: device,
          peer: peer,
          discoveryAvailable: true,
          onCheckNow: () => checked = true,
        ),
      ),
    );

    expect(find.text('Studio'), findsOneWidget);
    expect(find.text('Online'), findsWidgets);
    expect(find.text('192.168.1.44:45071'), findsWidgets);
    expect(find.text('Last successful contact'), findsOneWidget);
    expect(find.text('Last connection check'), findsOneWidget);
    expect(find.text('Available'), findsOneWidget);
    expect(find.text('None'), findsOneWidget);

    await tester.tap(find.text('Check now'));
    expect(checked, isTrue);
  });
}

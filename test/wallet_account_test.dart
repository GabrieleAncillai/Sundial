import 'dart:ffi' show DynamicLibrary;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/features/finance/pages/finance_account_page.dart';
import 'package:sundial/models/app_settings.dart';
import 'package:sundial/models/finance.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial/services/finance_repository.dart';
import 'package:sundial/state/providers.dart';
import 'package:sundial/state/settings_controller.dart';
import 'package:sundial/theme/app_theme.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:sqlite3/open.dart';

void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
    initializeTimeZones();
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late AppDatabase database;
  late FinanceRepository repository;
  final now = DateTime.utc(2026, 12, 14, 12);

  setUp(() {
    database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'America/Bogota');
    repository = FinanceRepository(database);
  });

  tearDown(() => database.close());

  Widget host(Widget child) => ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(database),
      deviceTimeZoneProvider.overrideWith(() => DeviceTimeZoneController(initial: 'America/Bogota')),
      nowProvider.overrideWithValue(now),
      initialSettingsProvider.overrideWithValue(const AppSettings()),
    ],
    child: MaterialApp(
      theme: SundialTheme.light,
      locale: const Locale('en'),
      localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  );

  Future<void> settleAndDispose(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('a crypto wallet shows its network and public address on the account page', (tester) async {
    final created = DateTime.utc(2026, 12, 1, 8);
    await repository.saveAccount(
      FinanceAccount(
        id: 'btc-wallet',
        name: 'Ledger BTC',
        kind: FinanceAccountKind.crypto,
        currency: 'BTC',
        openingBalanceMinor: 1250000,
        openingDate: LocalDate.parse('2026-12-01'),
        walletNetwork: 'Bitcoin',
        walletAddress: 'bc1qexampleaddress000000000000000000',
        createdAt: created,
        updatedAt: created,
      ),
    );

    await tester.pumpWidget(host(const FinanceAccountPage(accountId: 'btc-wallet')));
    await tester.pumpAndSettle();

    expect(find.text('Ledger BTC'), findsOneWidget);
    expect(find.text('Crypto wallet · BTC'), findsOneWidget);
    expect(find.text('Bitcoin'), findsOneWidget);
    expect(find.text('Public address'), findsOneWidget);
    expect(find.text('bc1qexampleaddress000000000000000000'), findsOneWidget);
    expect(find.text('BTC 0.01250000'), findsWidgets);

    MethodCall? clipboardCall;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') clipboardCall = call;
        return null;
      },
    );
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.tap(find.byKey(const ValueKey('walletAddressCopy')));
    await tester.pumpAndSettle();
    expect(clipboardCall?.arguments, {'text': 'bc1qexampleaddress000000000000000000'});
    expect(find.text('Copied.'), findsOneWidget);

    await settleAndDispose(tester);
  });

  testWidgets('a wallet without metadata omits the details block', (tester) async {
    final created = DateTime.utc(2026, 12, 1, 8);
    await repository.saveAccount(
      FinanceAccount(
        id: 'plain-eth',
        name: 'Hot ETH',
        kind: FinanceAccountKind.crypto,
        currency: 'ETH',
        openingBalanceMinor: 100000000,
        openingDate: LocalDate.parse('2026-12-01'),
        createdAt: created,
        updatedAt: created,
      ),
    );

    await tester.pumpWidget(host(const FinanceAccountPage(accountId: 'plain-eth')));
    await tester.pumpAndSettle();

    expect(find.text('Hot ETH'), findsOneWidget);
    expect(find.byKey(const ValueKey('walletAddress')), findsNothing);
    expect(find.text('Public address'), findsNothing);

    await settleAndDispose(tester);
  });
}

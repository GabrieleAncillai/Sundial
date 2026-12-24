import 'dart:ffi' show DynamicLibrary;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/features/finance/pages/finance_hub_page.dart';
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

  Future<void> addAccount({
    required String id,
    required String name,
    required FinanceAccountKind kind,
    required String currency,
    int opening = 0,
    int? creditLimitMinor,
    int? statementDay,
    int? paymentDays,
  }) => repository.saveAccount(
    FinanceAccount(
      id: id,
      name: name,
      kind: kind,
      currency: currency,
      openingBalanceMinor: opening,
      openingDate: LocalDate(2026, 12, 1),
      creditLimitMinor: creditLimitMinor,
      statementDay: statementDay,
      paymentDays: paymentDays,
      createdAt: now,
      updatedAt: now,
    ),
  );

  Widget host(Widget child, {AppSettings settings = const AppSettings()}) => ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(database),
      deviceTimeZoneProvider.overrideWith(() => DeviceTimeZoneController(initial: 'America/Bogota')),
      nowProvider.overrideWithValue(now),
      initialSettingsProvider.overrideWithValue(settings),
    ],
    child: MaterialApp(
      theme: SundialTheme.light,
      locale: const Locale('en'),
      localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  );

  Future<void> pumpTall(WidgetTester tester, Widget widget) async {
    tester.view.physicalSize = const Size(900, 1700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(widget);
  }

  Future<void> settleAndDispose(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> settleDb(WidgetTester tester) async {
    await tester.runAsync(() async {
      for (var i = 0; i < 10; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pumpAndSettle();
  }

  Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
    await tester.runAsync(() async {
      await tester.tap(finder);
      for (var i = 0; i < 10; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pumpAndSettle();
  }

  Future<void> pumpHub(WidgetTester tester, {AppSettings settings = const AppSettings()}) async {
    await pumpTall(tester, host(const FinanceHubPage(), settings: settings));
    await settleDb(tester);
  }

  Future<void> openAddMenu(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('financeAddMenu')));
    await tester.pumpAndSettle();
  }

  testWidgets('plus menu offers new account, new invoice and new recurring payment', (tester) async {
    await repository.ensureDefaults();
    await addAccount(id: 'bank', name: 'Banco', kind: FinanceAccountKind.bank, currency: 'COP');

    await pumpHub(tester);

    expect(find.byKey(const ValueKey('financeAddMenu')), findsOneWidget);
    expect(find.byIcon(Icons.camera_alt_outlined), findsNothing);
    expect(find.byIcon(Icons.add), findsOneWidget);

    await openAddMenu(tester);

    expect(find.text('Add'), findsOneWidget);
    expect(find.text('New account'), findsOneWidget);
    expect(find.text('New invoice'), findsOneWidget);
    expect(find.text('New recurring payment'), findsOneWidget);
    expect(find.byKey(const ValueKey('hubAddAccount')), findsOneWidget);
    expect(find.byKey(const ValueKey('hubAddInvoice')), findsOneWidget);
    expect(find.byKey(const ValueKey('hubAddRecurring')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await settleAndDispose(tester);
  });

  testWidgets('new account opens the account editor', (tester) async {
    await repository.ensureDefaults();
    await addAccount(id: 'bank', name: 'Banco', kind: FinanceAccountKind.bank, currency: 'COP');

    await pumpHub(tester);
    await openAddMenu(tester);
    await tapAndSettle(tester, find.byKey(const ValueKey('hubAddAccount')));

    expect(find.text('New account'), findsOneWidget);
    expect(find.text('New invoice'), findsNothing);
    expect(tester.takeException(), isNull);

    await settleAndDispose(tester);
  });

  testWidgets('new invoice opens the capture page', (tester) async {
    await repository.ensureDefaults();
    await addAccount(id: 'bank', name: 'Banco', kind: FinanceAccountKind.bank, currency: 'COP');

    await pumpHub(tester);
    await openAddMenu(tester);
    await tapAndSettle(tester, find.byKey(const ValueKey('hubAddInvoice')));

    expect(find.text('Capture invoice'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await settleAndDispose(tester);
  });

  testWidgets('new recurring payment opens the recurring editor', (tester) async {
    await repository.ensureDefaults();
    await addAccount(id: 'bank', name: 'Banco', kind: FinanceAccountKind.bank, currency: 'COP');

    await pumpHub(tester);
    await openAddMenu(tester);
    await tapAndSettle(tester, find.byKey(const ValueKey('hubAddRecurring')));

    expect(find.text('New recurring payment'), findsOneWidget);
    expect(find.byKey(const ValueKey('financeRecurringName')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await settleAndDispose(tester);
  });

  testWidgets('card account shows its due date and available credit', (tester) async {
    await repository.ensureDefaults();
    await addAccount(
      id: 'card',
      name: 'Visa',
      kind: FinanceAccountKind.card,
      currency: 'USD',
      opening: -50000,
      creditLimitMinor: 200000,
      statementDay: 10,
      paymentDays: 10,
    );

    await pumpHub(tester);

    expect(find.text('Card · USD · owed · due Dec 20'), findsOneWidget);
    expect(find.text('Available credit · USD 1,500.00'), findsOneWidget);
    expect(find.text('-USD 500.00'), findsWidgets);
    expect(tester.takeException(), isNull);

    await settleAndDispose(tester);
  });

  testWidgets('card due date moves to the next cycle once the due date has passed', (tester) async {
    await repository.ensureDefaults();
    await addAccount(
      id: 'card',
      name: 'Old card',
      kind: FinanceAccountKind.card,
      currency: 'USD',
      opening: -10000,
      statementDay: 1,
      paymentDays: 5,
    );

    await pumpHub(tester);

    expect(find.text('Card · USD · owed · due Jan 6'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await settleAndDispose(tester);
  });

  testWidgets('crypto account renders BTC with eight-decimal ledger formatting', (tester) async {
    await repository.ensureDefaults();
    await addAccount(
      id: 'btc',
      name: 'Cold wallet',
      kind: FinanceAccountKind.crypto,
      currency: 'BTC',
      opening: 123456789,
    );

    await pumpHub(tester);

    expect(find.text('Crypto wallet · BTC'), findsOneWidget);
    expect(find.byIcon(Icons.currency_bitcoin), findsOneWidget);
    expect(find.text('BTC 1.23456789'), findsWidgets);
    expect(tester.takeException(), isNull);

    await settleAndDispose(tester);
  });

  testWidgets('hide balances blurs the available credit line', (tester) async {
    await repository.ensureDefaults();
    await addAccount(
      id: 'card',
      name: 'Visa',
      kind: FinanceAccountKind.card,
      currency: 'USD',
      opening: -50000,
      creditLimitMinor: 200000,
      statementDay: 10,
      paymentDays: 10,
    );

    await pumpHub(tester, settings: const AppSettings(financeHideBalances: true));

    final line = find.text('Available credit · USD 1,500.00');
    expect(line, findsOneWidget);
    expect(find.ancestor(of: line, matching: find.byType(ImageFiltered)), findsOneWidget);
    expect(tester.takeException(), isNull);

    await settleAndDispose(tester);
  });

  testWidgets('converted total replaces the duplicate native display-currency row', (tester) async {
    await repository.ensureDefaults();
    await addAccount(
      id: 'cop',
      name: 'Banco',
      kind: FinanceAccountKind.bank,
      currency: 'COP',
      opening: 4000000,
    );
    await addAccount(
      id: 'usd',
      name: 'Wise',
      kind: FinanceAccountKind.savings,
      currency: 'USD',
      opening: 100000,
    );
    await database.writeFxRate(
      FxRateEntry(
        base: 'COP',
        quote: 'USD',
        date: LocalDate(2026, 12, 14),
        rateText: '0.00025',
        source: 'frankfurter',
        provider: 'frankfurter',
        fetchedAt: now,
      ),
    );

    await pumpHub(
      tester,
      settings: const AppSettings(onlineEnabled: true, financeFxEnabled: true, financeDisplayCurrency: 'USD'),
    );

    expect(find.text('Total · USD'), findsOneWidget);
    expect(find.text('Total · COP'), findsOneWidget);
    expect(find.text('USD 2,000.00'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await settleAndDispose(tester);
  });
}

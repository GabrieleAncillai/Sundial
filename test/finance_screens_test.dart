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

  testWidgets('empty hub shows the empty state and its CTA opens the account editor', (tester) async {
    await tester.pumpWidget(host(const FinanceHubPage()));
    await tester.pumpAndSettle();

    expect(find.text('Finance'), findsOneWidget);
    expect(find.text('No accounts yet.'), findsOneWidget);
    expect(find.byTooltip('Add'), findsOneWidget);
    expect(find.text('Add account'), findsOneWidget);

    await tester.tap(find.text('Add account'));
    await tester.pumpAndSettle();

    expect(find.text('New account'), findsOneWidget);
    expect(find.text('Create account'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await settleAndDispose(tester);
  });

  testWidgets('saving an account from the editor lists it with its balance', (tester) async {
    await tester.pumpWidget(host(const FinanceHubPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add account'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const ValueKey('financeAccountName')), 'Banco Atlántida');
    await tester.enterText(find.byKey(const ValueKey('financeOpeningBalance')), '1,250.50');
    await tester.pump();
    await tester.ensureVisible(find.text('Create account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();

    expect(find.text('Banco Atlántida'), findsOneWidget);
    expect(find.text('USD 1,250.50'), findsNWidgets(2));
    expect(find.text('Bank · USD'), findsOneWidget);

    final saved = await repository.readAccounts();
    expect(saved, hasLength(1));
    expect(saved.single.name, 'Banco Atlántida');
    expect(saved.single.openingBalanceMinor, 125050);
    expect(tester.takeException(), isNull);

    await settleAndDispose(tester);
  });

  testWidgets('a malformed opening balance shows an inline error and does not save', (tester) async {
    await tester.pumpWidget(host(const FinanceHubPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add account'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const ValueKey('financeAccountName')), 'Cash');
    await tester.enterText(find.byKey(const ValueKey('financeOpeningBalance')), '-');
    await tester.pump();
    await tester.ensureVisible(find.text('Create account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();

    expect(find.text('Enter a valid amount.'), findsOneWidget);
    expect(find.text('New account'), findsOneWidget);
    expect(await repository.readAccounts(), isEmpty);
    expect(tester.takeException(), isNull);

    await settleAndDispose(tester);
  });

  testWidgets('tapping an account opens its ledger with a saved transaction', (tester) async {
    await repository.ensureDefaults();
    await repository.saveAccount(
      FinanceAccount(
        id: 'acc',
        name: 'Banco Atlántida',
        kind: FinanceAccountKind.bank,
        currency: 'COP',
        openingBalanceMinor: 842000000,
        openingDate: LocalDate.parse('2026-12-01'),
        createdAt: now,
        updatedAt: now,
      ),
    );
    await repository.saveTransaction(
      FinanceTransaction(
        id: 'txn',
        accountId: 'acc',
        date: LocalDate.parse('2026-12-12'),
        direction: FinanceDirection.expense,
        amountMinor: 32000000,
        currency: 'COP',
        categoryId: 'finance-cat-food',
        payee: 'Supermercado Éxito',
        createdAt: now,
        updatedAt: now,
      ),
    );

    await tester.pumpWidget(host(const FinanceHubPage()));
    await tester.pumpAndSettle();

    expect(find.text('Banco Atlántida'), findsOneWidget);
    // One figure in the currency total card, one on the account card.
    expect(find.text('COP 810,000,000'), findsNWidgets(2));

    await tester.tap(find.text('Banco Atlántida'));
    await tester.pumpAndSettle();

    expect(find.text('MOVEMENTS'), findsOneWidget);
    expect(find.text('Supermercado Éxito'), findsOneWidget);
    expect(find.textContaining('Food'), findsOneWidget);
    expect(find.text('-32,000,000'), findsOneWidget);
    expect(find.text('COP 810,000,000'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await settleAndDispose(tester);
  });

  testWidgets('adding a transaction from the account sheet refreshes the ledger', (tester) async {
    await repository.ensureDefaults();
    await repository.saveAccount(
      FinanceAccount(
        id: 'acc',
        name: 'Wise',
        kind: FinanceAccountKind.bank,
        currency: 'USD',
        openingBalanceMinor: 100000,
        openingDate: LocalDate.parse('2026-12-01'),
        createdAt: now,
        updatedAt: now,
      ),
    );

    await tester.pumpWidget(host(const FinanceHubPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Wise'));
    await tester.pumpAndSettle();
    expect(find.text('No movements yet.'), findsOneWidget);

    await tester.tap(find.text('Add transaction'));
    await tester.pumpAndSettle();
    expect(find.text('Save transaction'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('financeTransactionAmount')), '12.50');
    await tester.enterText(find.byKey(const ValueKey('financeTransactionPayee')), 'Coffee');
    await tester.ensureVisible(find.text('Save transaction'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save transaction'));
    await tester.pumpAndSettle();

    expect(find.text('Coffee'), findsOneWidget);
    expect(find.text('-12.50'), findsOneWidget);
    expect(find.text('USD 987.50'), findsOneWidget);

    final rows = await repository.readTransactions(accountId: 'acc');
    expect(rows, hasLength(1));
    expect(rows.single.amountMinor, 1250);
    expect(rows.single.direction, FinanceDirection.expense);
    expect(rows.single.date, LocalDate.parse('2026-12-14'));
    expect(tester.takeException(), isNull);

    await settleAndDispose(tester);
  });
}

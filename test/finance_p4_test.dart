import 'dart:ffi' show DynamicLibrary;
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/features/export/csv_interchange.dart';
import 'package:sundial/features/finance/capture/receipt_store.dart';
import 'package:sundial/features/finance/finance_csv.dart';
import 'package:sundial/features/finance/pages/finance_hub_page.dart';
import 'package:sundial/features/finance/widgets/month_summary_sheet.dart';
import 'package:sundial/features/settings/pages/settings_detail_page.dart';
import 'package:sundial/models/app_settings.dart';
import 'package:sundial/models/finance.dart';
import 'package:sundial/models/finance_recurring.dart';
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
  final monthStart = LocalDate(2026, 12, 1);
  final monthEnd = LocalDate(2026, 12, 31);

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
  }) => repository.saveAccount(
    FinanceAccount(
      id: id,
      name: name,
      kind: kind,
      currency: currency,
      openingBalanceMinor: opening,
      openingDate: LocalDate(2026, 12, 1),
      createdAt: now,
      updatedAt: now,
    ),
  );

  Future<void> addTransaction({
    required String id,
    required String accountId,
    required LocalDate date,
    required FinanceDirection direction,
    required int amountMinor,
    required String currency,
    String? categoryId,
    String payee = '',
    String notes = '',
    FxSnapshot? fx,
  }) => repository.saveTransaction(
    FinanceTransaction(
      id: id,
      accountId: accountId,
      date: date,
      direction: direction,
      amountMinor: amountMinor,
      currency: currency,
      categoryId: categoryId,
      payee: payee,
      notes: notes,
      fx: fx,
      createdAt: now,
      updatedAt: now,
    ),
  );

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

  group('FinanceCsvService', () {
    test('emits the documented header and resolves names with RFC 4180 escaping', () async {
      await repository.ensureDefaults();
      await addAccount(id: 'acc', name: 'Banco Atlántida', kind: FinanceAccountKind.bank, currency: 'COP');
      await repository.saveCategory(
        FinanceCategory(
          id: 'cat-custom',
          name: 'Food, "Home"',
          direction: FinanceDirection.expense,
          createdAt: now,
          updatedAt: now,
        ),
      );
      await addTransaction(
        id: 'tx-1',
        accountId: 'acc',
        date: LocalDate(2026, 12, 12),
        direction: FinanceDirection.expense,
        amountMinor: 1250,
        currency: 'COP',
        categoryId: 'cat-custom',
        payee: 'Super, "Éxito"\nLine 2',
        notes: 'note, "quoted"\nnext',
        fx: FxSnapshot(
          rateText: '0.0002851',
          rateDate: LocalDate(2026, 12, 12),
          source: 'frankfurter',
          convertedMinor: 356,
          displayCurrency: 'USD',
        ),
      );
      await addTransaction(
        id: 'gone',
        accountId: 'acc',
        date: LocalDate(2026, 12, 13),
        direction: FinanceDirection.expense,
        amountMinor: 999,
        currency: 'COP',
      );
      await repository.deleteTransaction('gone');

      final saved = (await repository.readTransactions()).single;
      final service = FinanceCsvService(repository, clock: () => DateTime(2026, 12, 14));
      final csv = await service.exportCsv();
      final table = CsvInterchangeService.decodeCsv(csv);
      expect(table, hasLength(2));
      expect(table.first, FinanceCsvService.columns);
      expect(FinanceCsvService.columns, contains('amountMinor'));
      expect(FinanceCsvService.columns, contains('fxConvertedMinor'));
      final row = {for (var i = 0; i < table.first.length; i++) table.first[i]: table[1][i]};

      expect(row['id'], 'tx-1');
      expect(row['date'], '2026-12-12');
      expect(row['account'], 'Banco Atlántida');
      expect(row['accountKind'], 'bank');
      expect(row['accountCurrency'], 'COP');
      expect(row['direction'], 'out');
      expect(row['amountMinor'], '1250');
      expect(row['currency'], 'COP');
      expect(row['category'], 'Food, "Home"');
      expect(row['payee'], 'Super, "Éxito"\nLine 2');
      expect(row['notes'], 'note, "quoted"\nnext');
      expect(row['fxRate'], '0.0002851');
      expect(row['fxRateDate'], '2026-12-12');
      expect(row['fxSource'], 'frankfurter');
      expect(row['fxConvertedMinor'], '356');
      expect(row['fxDisplayCurrency'], 'USD');
      expect(row['createdAt'], saved.createdAt.toUtc().toIso8601String());
      expect(row['updatedAt'], saved.updatedAt.toUtc().toIso8601String());
      expect(service.fileName(), 'sundial-finance-2026-12-14.csv');
    });

    test('zero transactions still emits the header row', () async {
      final service = FinanceCsvService(repository, clock: () => DateTime(2026, 1, 2));
      final csv = await service.exportCsv();
      expect(csv, '${FinanceCsvService.columns.join(',')}\n');
      expect(service.fileName(), 'sundial-finance-2026-01-02.csv');
    });
  });

  group('month totals', () {
    test('splits currencies and excludes transfers, soft-deleted and out-of-range rows', () async {
      await repository.ensureDefaults();
      await addAccount(id: 'cop1', name: 'Banco', kind: FinanceAccountKind.bank, currency: 'COP');
      await addAccount(id: 'cop2', name: 'Efectivo', kind: FinanceAccountKind.cash, currency: 'COP');
      await addAccount(id: 'usd', name: 'Wise', kind: FinanceAccountKind.bank, currency: 'USD');
      await addTransaction(
        id: 'in-cop',
        accountId: 'cop1',
        date: LocalDate(2026, 12, 2),
        direction: FinanceDirection.income,
        amountMinor: 100000,
        currency: 'COP',
        categoryId: 'finance-cat-salary',
      );
      await addTransaction(
        id: 'out-cop',
        accountId: 'cop1',
        date: LocalDate(2026, 12, 3),
        direction: FinanceDirection.expense,
        amountMinor: 30000,
        currency: 'COP',
        categoryId: 'finance-cat-food',
      );
      await addTransaction(
        id: 'in-usd',
        accountId: 'usd',
        date: LocalDate(2026, 12, 4),
        direction: FinanceDirection.income,
        amountMinor: 5000,
        currency: 'USD',
        categoryId: 'finance-cat-salary',
      );
      await addTransaction(
        id: 'out-usd',
        accountId: 'usd',
        date: LocalDate(2026, 12, 5),
        direction: FinanceDirection.expense,
        amountMinor: 1500,
        currency: 'USD',
        categoryId: 'finance-cat-food',
      );
      await addTransaction(
        id: 'deleted',
        accountId: 'cop1',
        date: LocalDate(2026, 12, 6),
        direction: FinanceDirection.expense,
        amountMinor: 99999,
        currency: 'COP',
      );
      await repository.deleteTransaction('deleted');
      await addTransaction(
        id: 'nov',
        accountId: 'cop1',
        date: LocalDate(2026, 11, 30),
        direction: FinanceDirection.income,
        amountMinor: 500000,
        currency: 'COP',
      );
      await addTransaction(
        id: 'jan',
        accountId: 'cop1',
        date: LocalDate(2027, 1, 1),
        direction: FinanceDirection.expense,
        amountMinor: 400000,
        currency: 'COP',
      );
      await repository.saveTransfer(
        transferGroupId: 'tr1',
        fromAccountId: 'cop1',
        toAccountId: 'cop2',
        date: LocalDate(2026, 12, 7),
        fromAmountMinor: 20000,
        toAmountMinor: 20000,
      );

      final totals = await repository.readMonthTotals(start: monthStart, end: monthEnd);
      expect(totals.monthStart, monthStart);
      expect(totals.monthEnd, monthEnd);
      expect(totals.transactionCount, 4);
      expect(totals.isEmpty, isFalse);
      expect(totals.currencies.keys.toList()..sort(), ['COP', 'USD']);
      expect(totals.currencies['COP']!.inMinor, 100000);
      expect(totals.currencies['COP']!.outMinor, 30000);
      expect(totals.currencies['COP']!.netMinor, 70000);
      expect(totals.currencies['USD']!.inMinor, 5000);
      expect(totals.currencies['USD']!.outMinor, 1500);
      expect(totals.currencies['USD']!.netMinor, 3500);

      final streamed = await repository.watchMonthTotals(start: monthStart, end: monthEnd).first;
      expect(streamed.currencies['COP']!.netMinor, 70000);
      expect(streamed.currencies['USD']!.netMinor, 3500);
    });
  });

  test('deleteAllFinanceData clears finance tables and fx rates but leaves planner entries', () async {
    await database.seedDefaults();
    await repository.ensureDefaults();
    await addAccount(id: 'acc', name: 'Banco', kind: FinanceAccountKind.bank, currency: 'COP');
    await addTransaction(
      id: 'tx',
      accountId: 'acc',
      date: LocalDate(2026, 12, 2),
      direction: FinanceDirection.expense,
      amountMinor: 1000,
      currency: 'COP',
      categoryId: 'finance-cat-food',
    );
    final recurring = FinanceRecurring(
      id: 'rec',
      name: 'Rent',
      direction: FinanceDirection.expense,
      accountId: 'acc',
      currency: 'COP',
      amountMode: FinanceAmountMode.fixed,
      fixedAmountMinor: 5000,
      schedule: FinanceSchedule(
        recurrence: const RecurrenceRule(frequency: RecurrenceFrequency.monthly, monthDay: 1),
        anchor: LocalDate(2026, 12, 1),
        window: const FinanceWindow.none(),
      ),
      startDate: LocalDate(2026, 12, 1),
      createdAt: now,
      updatedAt: now,
    );
    await repository.saveRecurring(recurring);
    await repository.generateOccurrences(from: LocalDate(2026, 12, 1), to: LocalDate(2026, 12, 31));
    await database.writeFxRate(
      FxRateEntry(
        base: 'USD',
        quote: 'COP',
        date: LocalDate(2026, 12, 14),
        rateText: '4000',
        source: 'frankfurter',
        provider: 'frankfurter',
        fetchedAt: now,
      ),
    );
    await database.saveEntry(
      Entry(
        id: 'entry-1',
        spaceId: 'personal',
        title: 'Keep me',
        date: LocalDate(2026, 12, 14),
        allDay: true,
        createdAt: now,
        updatedAt: now,
      ),
    );

    expect(await repository.readOccurrences(), hasLength(1));
    await repository.deleteAllFinanceData();

    expect(await repository.readAccounts(includeArchived: true), isEmpty);
    expect(await repository.readCategories(includeArchived: true), isEmpty);
    expect(await repository.readTransactions(), isEmpty);
    expect(await repository.readRecurring(includeInactive: true), isEmpty);
    expect(await repository.readOccurrences(), isEmpty);
    expect(await database.readFxRate('USD', 'COP', LocalDate(2026, 12, 14)), isNull);
    final entries = await database.select(database.entryRecords).get();
    expect(entries, hasLength(1));
    expect(entries.single.title, 'Keep me');
  });

  group('ReceiptStore usage', () {
    test('reports count and bytes and tolerates a missing folder', () async {
      final temp = await Directory.systemTemp.createTemp('sundial-p4-receipts');
      addTearDown(() => temp.delete(recursive: true));
      final missing = ReceiptStore(root: () async => Directory('${temp.path}/nested/missing'));
      expect((await missing.usage()).count, 0);
      await missing.deleteAll();

      final store = ReceiptStore(root: () async => temp);
      final png = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1, 2, 3]);
      final jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 9, 8, 7]);
      await store.save(png);
      await store.save(jpeg);

      final usage = await store.usage();
      expect(usage.count, 2);
      expect(usage.totalBytes, png.length + jpeg.length);
      expect(usage.isEmpty, isFalse);

      await store.deleteAll();
      final after = await store.usage();
      expect(after.count, 0);
      expect(after.totalBytes, 0);
      expect(await store.fileFor(await store.save(png)), isNotNull);
    });
  });

  group('finance P4 widgets', () {
    testWidgets('hub shows the month card and opens the summary sheet with category rows', (tester) async {
      await repository.ensureDefaults();
      await addAccount(
        id: 'usd',
        name: 'Wise',
        kind: FinanceAccountKind.bank,
        currency: 'USD',
        opening: 100000,
      );
      await addTransaction(
        id: 'salary',
        accountId: 'usd',
        date: LocalDate(2026, 12, 2),
        direction: FinanceDirection.income,
        amountMinor: 500000,
        currency: 'USD',
        categoryId: 'finance-cat-salary',
        payee: 'Employer',
      );
      await addTransaction(
        id: 'food',
        accountId: 'usd',
        date: LocalDate(2026, 12, 12),
        direction: FinanceDirection.expense,
        amountMinor: 1250,
        currency: 'USD',
        categoryId: 'finance-cat-food',
        payee: 'Coffee',
      );
      await addTransaction(
        id: 'other',
        accountId: 'usd',
        date: LocalDate(2026, 12, 14),
        direction: FinanceDirection.expense,
        amountMinor: 500,
        currency: 'USD',
        payee: 'Kiosk',
      );

      await pumpTall(tester, host(const FinanceHubPage()));
      await tester.pumpAndSettle();

      expect(find.text('This month'), findsOneWidget);
      expect(find.text('USD 5,000.00'), findsOneWidget);
      expect(find.text('USD 17.50'), findsOneWidget);
      expect(find.text('USD 4,982.50'), findsOneWidget);
      expect(find.text('In'), findsOneWidget);
      expect(find.text('Out'), findsOneWidget);
      expect(find.text('Net'), findsOneWidget);

      await tester.runAsync(() async {
        await tester.tap(find.text('This month'));
        for (var i = 0; i < 20; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 25));
        }
      });
      await tester.pumpAndSettle();

      expect(find.text('Month summary'), findsOneWidget);
      expect(find.text('Income and spending by category'), findsOneWidget);
      expect(find.text('Food'), findsOneWidget);
      expect(find.text('Salary'), findsOneWidget);
      expect(find.text('Uncategorized'), findsOneWidget);
      expect(find.text('USD 17.50'), findsWidgets);
      expect(tester.takeException(), isNull);

      await settleAndDispose(tester);
    });

    testWidgets('month summary sheet shows its empty state when the month has no rows', (tester) async {
      await pumpTall(tester, host(MonthSummarySheet(monthStart: monthStart, monthEnd: monthEnd)));
      await settleDb(tester);

      expect(find.text('Month summary'), findsOneWidget);
      expect(find.text('Nothing recorded this month yet'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await settleAndDispose(tester);
    });

    testWidgets('settings shows finance data rows and the hide balances switch', (tester) async {
      Future<void> pumpSection(WidgetTester tester, SettingsDetailSection section) async {
        tester.view.physicalSize = const Size(900, 1700);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              databaseProvider.overrideWithValue(database),
              deviceTimeZoneProvider.overrideWith(() => DeviceTimeZoneController(initial: 'America/Bogota')),
              nowProvider.overrideWithValue(now),
              initialSettingsProvider.overrideWithValue(const AppSettings()),
              receiptUsageProvider.overrideWith(
                (ref) async => const ReceiptUsage(count: 2, totalBytes: 2048),
              ),
            ],
            child: MaterialApp(
              theme: SundialTheme.light,
              locale: const Locale('en'),
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
              home: SettingsDetailPage(section: section),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await pumpSection(tester, SettingsDetailSection.data);
      expect(find.text('Export finance CSV'), findsOneWidget);
      expect(find.text('Receipt photos'), findsOneWidget);
      expect(find.text('2 receipts · 2.0 KB'), findsOneWidget);
      expect(find.text('Delete all finance data'), findsOneWidget);
      expect(find.text('Delete all data'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();

      await pumpSection(tester, SettingsDetailSection.preferences);
      expect(find.text('Hide balances'), findsOneWidget);
      expect(find.text('Blur amounts until you tap them; resets each launch'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await settleAndDispose(tester);
    });
  });
}

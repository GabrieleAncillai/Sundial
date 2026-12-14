import 'dart:ffi' show DynamicLibrary;
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/features/finance/capture/receipt_store.dart';
import 'package:sundial/features/finance/pages/finance_account_page.dart';
import 'package:sundial/features/finance/pages/transaction_detail_page.dart';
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
import 'package:timezone/data/latest.dart' as tzdata;

Uint8List _png() {
  final image = img.Image(width: 60, height: 90, numChannels: 3);
  img.fill(image, color: img.ColorRgb8(250, 250, 245));
  return Uint8List.fromList(img.encodePng(image));
}

void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
    tzdata.initializeTimeZones();
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late AppDatabase database;
  late FinanceRepository repository;
  late Directory receiptsDir;
  late ReceiptStore store;
  final now = DateTime.utc(2026, 12, 14, 12);
  final today = LocalDate.parse('2026-12-14');

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'America/Bogota');
    repository = FinanceRepository(database);
    await repository.ensureDefaults();
    await repository.saveAccount(
      FinanceAccount(
        id: 'acc',
        name: 'Banco Atlántida',
        kind: FinanceAccountKind.bank,
        currency: 'COP',
        openingBalanceMinor: 0,
        openingDate: LocalDate.parse('2026-12-01'),
        createdAt: now,
        updatedAt: now,
      ),
    );
    receiptsDir = await Directory.systemTemp.createTemp('sundial-txn-test');
    store = ReceiptStore(root: () async => receiptsDir);
  });

  tearDown(() async {
    await database.close();
    if (receiptsDir.existsSync()) await receiptsDir.delete(recursive: true);
  });

  Widget host(
    Widget child, {
    AppSettings settings = const AppSettings(),
    Future<FxResolution?> Function(Ref, FxPairQuery)? fxResolver,
  }) => ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(database),
      deviceTimeZoneProvider.overrideWith(() => DeviceTimeZoneController(initial: 'America/Bogota')),
      nowProvider.overrideWithValue(now),
      initialSettingsProvider.overrideWithValue(settings),
      if (fxResolver != null) fxResolutionProvider.overrideWith(fxResolver),
    ],
    child: MaterialApp(
      theme: SundialTheme.light,
      locale: const Locale('en'),
      localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  );

  Widget launcher(Widget page) => Builder(
    builder: (context) => Center(
      child: TextButton(
        onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page)),
        child: const Text('open'),
      ),
    ),
  );

  Future<void> pumpTall(WidgetTester tester, Widget widget) async {
    tester.view.physicalSize = const Size(900, 1700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(widget);
  }

  Future<void> allowAsync(WidgetTester tester) async {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pumpAndSettle();
  }

  Future<void> openPage(WidgetTester tester) async {
    await tester.tap(find.text('open'));
    await tester.pump();
    await allowAsync(tester);
  }

  Future<void> tapAndWrite(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await allowAsync(tester);
  }

  Future<void> settleAndDispose(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> seedTransaction(FinanceTransaction transaction) => repository.saveTransaction(transaction);

  FinanceTransaction baseTransaction({
    String id = 'txn',
    String payee = 'Ferretería El Tornillo',
    LocalDate? date,
    FinanceDirection direction = FinanceDirection.expense,
    int amountMinor = 25000000,
    String? categoryId = 'finance-cat-food',
    String notes = '',
    String? recurringId,
    String? attachmentMediaId,
    FxSnapshot? fx,
  }) => FinanceTransaction(
    id: id,
    accountId: 'acc',
    date: date ?? LocalDate.parse('2025-01-02'),
    direction: direction,
    amountMinor: amountMinor,
    currency: 'COP',
    categoryId: categoryId,
    payee: payee,
    notes: notes,
    recurringId: recurringId,
    attachmentMediaId: attachmentMediaId,
    fx: fx,
    createdAt: now,
    updatedAt: now,
  );

  testWidgets('F-09 shows the immutable snapshot line, receipt, recurring link and edit action', (
    tester,
  ) async {
    await repository.saveRecurring(
      FinanceRecurring(
        id: 'rec',
        name: 'Condominio Oasis 6-III',
        direction: FinanceDirection.expense,
        accountId: 'acc',
        currency: 'COP',
        amountMode: FinanceAmountMode.fixed,
        fixedAmountMinor: 30000000,
        schedule: FinanceSchedule(
          recurrence: RecurrenceRule(frequency: RecurrenceFrequency.monthly, monthDay: 1),
          anchor: LocalDate.parse('2026-12-01'),
          window: const FinanceWindow.dayOfMonth(11),
        ),
        startDate: LocalDate.parse('2026-12-01'),
        createdAt: now,
        updatedAt: now,
      ),
    );
    final receiptId = (await tester.runAsync(() => store.save(_png())))!;
    await seedTransaction(
      baseTransaction(
        notes: 'Wire crimper for the kitchen',
        recurringId: 'rec',
        attachmentMediaId: receiptId,
        fx: FxSnapshot(
          rateText: '4414.16',
          rateDate: LocalDate.parse('2025-01-02'),
          source: 'manual',
          convertedMinor: 5664,
          displayCurrency: 'USD',
        ),
      ),
    );

    await pumpTall(
      tester,
      host(
        launcher(TransactionDetailPage(transactionId: 'txn', receiptStore: store)),
        settings: const AppSettings(onlineEnabled: true, financeFxEnabled: true),
      ),
    );
    await openPage(tester);

    expect(find.text('Transaction'), findsOneWidget);
    expect(find.text('Ferretería El Tornillo'), findsOneWidget);
    expect(find.text('-COP 250,000.00'), findsOneWidget);
    expect(find.text('≈ -USD 56.64'), findsOneWidget);
    expect(find.textContaining('4414.16'), findsOneWidget);
    expect(find.textContaining('saved with the entry'), findsOneWidget);
    expect(find.textContaining('looked up'), findsNothing);
    expect(find.text('Recurring payment'), findsOneWidget);
    expect(find.text('Condominio Oasis 6-III'), findsOneWidget);
    expect(find.text('Receipt'), findsOneWidget);
    expect(find.text('Wire crimper for the kitchen'), findsOneWidget);
    expect(find.byTooltip('Edit transaction'), findsOneWidget);
    expect(find.text('Delete movement'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await settleAndDispose(tester);
  });

  testWidgets('F-09 lookup state uses the cached rate for that date and says looked up later', (
    tester,
  ) async {
    await database.writeFxRate(
      FxRateEntry(
        base: 'COP',
        quote: 'USD',
        date: LocalDate.parse('2026-12-12'),
        rateText: '0.0002851',
        source: 'frankfurter',
        provider: 'frankfurter',
        fetchedAt: now,
      ),
    );
    await seedTransaction(
      baseTransaction(
        id: 'lookup',
        payee: 'Supermercado Éxito',
        date: LocalDate.parse('2026-12-12'),
        amountMinor: 25000000,
      ),
    );

    await pumpTall(
      tester,
      host(
        launcher(TransactionDetailPage(transactionId: 'lookup')),
        settings: const AppSettings(onlineEnabled: true, financeFxEnabled: true),
      ),
    );
    await openPage(tester);

    expect(find.text('Supermercado Éxito'), findsOneWidget);
    expect(find.text('-COP 250,000.00'), findsOneWidget);
    expect(find.text('≈ -USD 71.28'), findsOneWidget);
    expect(find.textContaining('0.0002851'), findsOneWidget);
    expect(find.textContaining('looked up later'), findsOneWidget);
    expect(find.textContaining('saved with the entry'), findsNothing);
    expect(tester.takeException(), isNull);

    await settleAndDispose(tester);
  });

  testWidgets('F-09 unavailable state shows an em dash and the reason', (tester) async {
    await seedTransaction(baseTransaction(id: 'missing', date: LocalDate.parse('2026-12-12')));

    await pumpTall(
      tester,
      host(
        launcher(TransactionDetailPage(transactionId: 'missing')),
        settings: const AppSettings(onlineEnabled: true, financeFxEnabled: true),
        fxResolver: (ref, query) async => null,
      ),
    );
    await openPage(tester);

    expect(find.text('≈ —'), findsOneWidget);
    expect(find.text('No rate for that date'), findsOneWidget);
    expect(find.textContaining('looked up'), findsNothing);
    expect(tester.takeException(), isNull);

    await settleAndDispose(tester);
  });

  testWidgets('F-09 hides secondary FX lines when exchange rates are off', (tester) async {
    await seedTransaction(
      baseTransaction(
        id: 'off',
        fx: FxSnapshot(
          rateText: '4414.16',
          rateDate: LocalDate.parse('2025-01-02'),
          source: 'manual',
          convertedMinor: 5664,
          displayCurrency: 'USD',
        ),
      ),
    );

    await pumpTall(tester, host(launcher(TransactionDetailPage(transactionId: 'off'))));
    await openPage(tester);

    expect(find.textContaining('USD 56.64'), findsNothing);
    expect(find.textContaining('saved with the entry'), findsNothing);
    expect(tester.takeException(), isNull);

    await settleAndDispose(tester);
  });

  testWidgets('editing from the detail sheet upserts the same row and keeps its links', (tester) async {
    final created = DateTime.utc(2026, 1, 1, 9);
    await repository.saveTransaction(
      FinanceTransaction(
        id: 'editme',
        accountId: 'acc',
        date: LocalDate.parse('2026-12-12'),
        direction: FinanceDirection.expense,
        amountMinor: 1250,
        currency: 'COP',
        categoryId: 'finance-cat-food',
        payee: 'Coffee',
        notes: 'Original note',
        createdAt: created,
        updatedAt: created,
      ),
    );

    await pumpTall(tester, host(launcher(TransactionDetailPage(transactionId: 'editme'))));
    await openPage(tester);

    await tester.tap(find.byTooltip('Edit transaction'));
    await tester.pumpAndSettle();
    expect(find.text('Edit transaction'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('financeTransactionAmount')), '99.50');
    await tester.enterText(find.byKey(const ValueKey('financeTransactionPayee')), 'Coffee Shop');
    await tester.pump();
    await tapAndWrite(tester, find.text('Save transaction'));

    expect(find.text('Transaction saved'), findsOneWidget);

    final rows = await tester.runAsync(() => repository.readTransactions(accountId: 'acc'));
    expect(rows, hasLength(1));
    final row = rows!.single;
    expect(row.id, 'editme');
    expect(row.amountMinor, 9950);
    expect(row.payee, 'Coffee Shop');
    expect(row.notes, 'Original note');
    expect(row.categoryId, 'finance-cat-food');
    expect(row.createdAt.toUtc(), created);
    expect(find.text('-COP 99.50'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await settleAndDispose(tester);
  });

  testWidgets('a transfer opens in detail without an edit action and can be deleted', (tester) async {
    await repository.saveAccount(
      FinanceAccount(
        id: 'savings',
        name: 'Savings',
        kind: FinanceAccountKind.savings,
        currency: 'COP',
        openingBalanceMinor: 0,
        openingDate: LocalDate.parse('2026-12-01'),
        createdAt: now,
        updatedAt: now,
      ),
    );
    await repository.saveTransfer(
      transferGroupId: 'tg',
      fromAccountId: 'acc',
      toAccountId: 'savings',
      date: LocalDate.parse('2026-12-13'),
      fromAmountMinor: 100000,
      toAmountMinor: 100000,
    );

    await pumpTall(tester, host(launcher(const TransactionDetailPage(transactionId: 'tg-out'))));
    await openPage(tester);

    expect(find.text('Transfer'), findsOneWidget);
    expect(find.byTooltip('Edit transaction'), findsNothing);
    expect(find.text('Delete movement'), findsOneWidget);

    await tester.tap(find.text('Delete movement'));
    await tester.pumpAndSettle();
    expect(find.text('Delete this movement?'), findsOneWidget);
    await tapAndWrite(tester, find.text('Delete'));

    final rows = await tester.runAsync(() => repository.readTransactions(accountId: 'acc'));
    expect(rows, isEmpty);
    final otherLeg = await tester.runAsync(() => repository.readTransactions(accountId: 'savings'));
    expect(otherLeg, isEmpty);
    expect(find.text('Transaction deleted'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await settleAndDispose(tester);
  });

  testWidgets('ledger rows show snapshot and looked-up converted amounts, and open detail on tap', (
    tester,
  ) async {
    await database.writeFxRate(
      FxRateEntry(
        base: 'COP',
        quote: 'USD',
        date: today,
        rateText: '0.0002851',
        source: 'frankfurter',
        provider: 'frankfurter',
        fetchedAt: DateTime.now().toUtc(),
      ),
    );
    await database.writeFxRate(
      FxRateEntry(
        base: 'COP',
        quote: 'USD',
        date: LocalDate.parse('2026-12-11'),
        rateText: '0.0002851',
        source: 'frankfurter',
        provider: 'frankfurter',
        fetchedAt: now,
      ),
    );
    await seedTransaction(
      baseTransaction(
        id: 'snap',
        payee: 'Snapshot Pay',
        date: LocalDate.parse('2026-12-10'),
        amountMinor: 25000000,
        fx: FxSnapshot(
          rateText: '0.00022656',
          rateDate: LocalDate.parse('2026-12-10'),
          source: 'frankfurter',
          convertedMinor: 5664,
          displayCurrency: 'USD',
        ),
      ),
    );
    await seedTransaction(
      baseTransaction(
        id: 'lookup',
        payee: 'Lookup Pay',
        date: LocalDate.parse('2026-12-11'),
        amountMinor: 10000000,
      ),
    );

    await pumpTall(
      tester,
      host(
        launcher(const FinanceAccountPage(accountId: 'acc')),
        settings: const AppSettings(onlineEnabled: true, financeFxEnabled: true),
      ),
    );
    await openPage(tester);

    expect(find.text('≈ -USD 56.64'), findsOneWidget);
    expect(find.text('≈ -USD 28.51 · looked up'), findsOneWidget);
    expect(find.textContaining('looked up'), findsOneWidget);

    await tester.tap(find.text('Snapshot Pay'));
    await tester.pump();
    await allowAsync(tester);

    expect(find.text('Transaction'), findsOneWidget);
    expect(find.text('Snapshot Pay'), findsOneWidget);
    expect(find.textContaining('saved with the entry'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await settleAndDispose(tester);
  });

  testWidgets('ledger rows drop the converted line when exchange rates are off', (tester) async {
    await seedTransaction(
      baseTransaction(
        id: 'snap',
        payee: 'Snapshot Pay',
        date: LocalDate.parse('2026-12-10'),
        fx: FxSnapshot(
          rateText: '0.00022656',
          rateDate: LocalDate.parse('2026-12-10'),
          source: 'frankfurter',
          convertedMinor: 5664,
          displayCurrency: 'USD',
        ),
      ),
    );

    await pumpTall(tester, host(launcher(const FinanceAccountPage(accountId: 'acc'))));
    await openPage(tester);

    expect(find.textContaining('≈'), findsNothing);
    expect(find.text('Snapshot Pay'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await settleAndDispose(tester);
  });
}

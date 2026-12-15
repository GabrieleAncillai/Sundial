import 'dart:ffi' show DynamicLibrary;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/features/finance/pages/finance_account_page.dart';
import 'package:sundial/features/finance/widgets/transfer_sheet.dart';
import 'package:sundial/models/app_settings.dart';
import 'package:sundial/models/finance.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial/services/finance_repository.dart';
import 'package:sundial/state/providers.dart';
import 'package:sundial/state/settings_controller.dart';
import 'package:sundial/theme/app_colors.dart';
import 'package:sundial/theme/app_theme.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:sqlite3/open.dart';
import 'package:timezone/data/latest.dart' as tzdata;

/// Records the transfer arguments while delegating the actual write, so the
/// tests can assert the normalized rate text the sheet hands to the repository.
class _RecordingRepository extends FinanceRepository {
  _RecordingRepository(super.database);

  final List<String> transferRateTexts = [];
  final List<int> toAmounts = [];

  @override
  Future<String> saveTransfer({
    required String transferGroupId,
    required String fromAccountId,
    required String toAccountId,
    required LocalDate date,
    required int fromAmountMinor,
    required int toAmountMinor,
    String rateText = '',
    String note = '',
  }) {
    transferRateTexts.add(rateText);
    toAmounts.add(toAmountMinor);
    return super.saveTransfer(
      transferGroupId: transferGroupId,
      fromAccountId: fromAccountId,
      toAccountId: toAccountId,
      date: date,
      fromAmountMinor: fromAmountMinor,
      toAmountMinor: toAmountMinor,
      rateText: rateText,
      note: note,
    );
  }
}

void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
    tzdata.initializeTimeZones();
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late AppDatabase database;
  late FinanceRepository repository;
  final defaultNow = DateTime.utc(2026, 12, 20, 12);

  setUp(() {
    database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'America/Bogota');
    repository = FinanceRepository(database);
  });

  tearDown(() => database.close());

  Widget host(
    Widget child, {
    DateTime? clock,
    AppSettings settings = const AppSettings(),
    Future<FxResolution?> Function(Ref, FxPairQuery)? fxResolver,
    FinanceRepository? financeRepository,
  }) => ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(database),
      deviceTimeZoneProvider.overrideWith(() => DeviceTimeZoneController(initial: 'America/Bogota')),
      nowProvider.overrideWithValue(clock ?? defaultNow),
      initialSettingsProvider.overrideWithValue(settings),
      if (fxResolver != null) fxResolutionProvider.overrideWith(fxResolver),
      if (financeRepository != null) financeRepositoryProvider.overrideWithValue(financeRepository),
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

  Future<void> allowAsync(WidgetTester tester) async {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pumpAndSettle();
  }

  Future<void> openAccount(
    WidgetTester tester,
    String accountId, {
    DateTime? clock,
    AppSettings settings = const AppSettings(),
    Future<FxResolution?> Function(Ref, FxPairQuery)? fxResolver,
    FinanceRepository? financeRepository,
  }) async {
    await pumpTall(
      tester,
      host(
        FinanceAccountPage(accountId: accountId),
        clock: clock,
        settings: settings,
        fxResolver: fxResolver,
        financeRepository: financeRepository,
      ),
    );
    await tester.pump();
    await allowAsync(tester);
  }

  Future<void> openTransfer(
    WidgetTester tester,
    String accountId, {
    DateTime? clock,
    AppSettings settings = const AppSettings(),
    Future<FxResolution?> Function(Ref, FxPairQuery)? fxResolver,
    FinanceRepository? financeRepository,
  }) async {
    await openAccount(
      tester,
      accountId,
      clock: clock,
      settings: settings,
      fxResolver: fxResolver,
      financeRepository: financeRepository,
    );
    await tester.tap(find.byKey(const ValueKey('financeAccountTransfer')));
    await tester.pump();
    await allowAsync(tester);
  }

  Future<void> openPayCard(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('financePayCard')));
    await tester.pump();
    await allowAsync(tester);
  }

  Future<void> enterField(WidgetTester tester, String key, String text) async {
    final finder = find.byKey(ValueKey(key));
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.enterText(finder, text);
    await tester.pump();
  }

  Future<void> tapAndWrite(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await allowAsync(tester);
  }

  Future<void> settleAndDispose(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  }

  Widget directSheetHost({String? fromAccountId, String? toAccountId, String? title}) => Builder(
    builder: (context) => Center(
      child: TextButton(
        onPressed: () =>
            showTransferSheet(context, fromAccountId: fromAccountId, toAccountId: toAccountId, title: title),
        child: const Text('open transfer'),
      ),
    ),
  );

  FinanceAccount bank({
    required String id,
    required String name,
    String currency = 'USD',
    required int openingBalanceMinor,
    int position = 0,
  }) => FinanceAccount(
    id: id,
    name: name,
    kind: FinanceAccountKind.bank,
    currency: currency,
    openingBalanceMinor: openingBalanceMinor,
    openingDate: LocalDate.parse('2026-11-01'),
    position: position,
    createdAt: defaultNow,
    updatedAt: defaultNow,
  );

  FinanceAccount card({
    required String id,
    required String name,
    String currency = 'USD',
    required int openingBalanceMinor,
    int? creditLimitMinor,
    int? statementDay = 15,
    int? paymentDays = 21,
    int position = 0,
  }) => FinanceAccount(
    id: id,
    name: name,
    kind: FinanceAccountKind.card,
    currency: currency,
    openingBalanceMinor: openingBalanceMinor,
    openingDate: LocalDate.parse('2026-11-01'),
    creditLimitMinor: creditLimitMinor,
    statementDay: statementDay,
    paymentDays: paymentDays,
    position: position,
    createdAt: defaultNow,
    updatedAt: defaultNow,
  );

  Future<void> seedTxn({
    required String id,
    required String accountId,
    required String currency,
    required String date,
    required FinanceDirection direction,
    required int amountMinor,
  }) => repository.saveTransaction(
    FinanceTransaction(
      id: id,
      accountId: accountId,
      date: LocalDate.parse(date),
      direction: direction,
      amountMinor: amountMinor,
      currency: currency,
      createdAt: defaultNow,
      updatedAt: defaultNow,
    ),
  );

  testWidgets('card summary shows statement balance, payment due, unbilled and available credit', (
    tester,
  ) async {
    await repository.ensureDefaults();
    await repository.saveAccount(
      card(id: 'card', name: 'Visa', openingBalanceMinor: -100000, creditLimitMinor: 500000),
    );
    // Opening balance 1,000.00 plus 200.00 before the 15 Dec cut.
    await seedTxn(
      id: 'before-cut',
      accountId: 'card',
      currency: 'USD',
      date: '2026-12-10',
      direction: FinanceDirection.expense,
      amountMinor: 20000,
    );
    // A 100.00 payment and 50.00 of new spending after the cut.
    await seedTxn(
      id: 'payment',
      accountId: 'card',
      currency: 'USD',
      date: '2026-12-16',
      direction: FinanceDirection.income,
      amountMinor: 10000,
    );
    await seedTxn(
      id: 'after-cut',
      accountId: 'card',
      currency: 'USD',
      date: '2026-12-18',
      direction: FinanceDirection.expense,
      amountMinor: 5000,
    );

    await openAccount(tester, 'card');

    expect(find.byKey(const ValueKey('cardSummary')), findsOneWidget);
    expect(find.text('Statement'), findsOneWidget);
    expect(find.text('Closes Jan 15'), findsOneWidget);
    expect(find.text('Statement balance'), findsOneWidget);
    expect(find.text('USD 1,200.00'), findsOneWidget);
    expect(find.text('Payment due'), findsOneWidget);
    expect(find.text('USD 1,100.00'), findsOneWidget);
    expect(find.text('Due Jan 5'), findsOneWidget);
    expect(find.text('Unbilled'), findsOneWidget);
    expect(find.text('USD 50.00'), findsOneWidget);
    expect(find.text('Available credit'), findsOneWidget);
    expect(find.text('USD 3,850.00'), findsOneWidget);
    expect(find.text('Limit USD 5,000.00'), findsOneWidget);
    // The original header balance stays visible above the summary.
    expect(find.text('-USD 1,150.00'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await settleAndDispose(tester);
  });

  testWidgets('a settled statement reads statement paid', (tester) async {
    await repository.saveAccount(card(id: 'card', name: 'Visa', openingBalanceMinor: -100000));
    await seedTxn(
      id: 'before-cut',
      accountId: 'card',
      currency: 'USD',
      date: '2026-12-10',
      direction: FinanceDirection.expense,
      amountMinor: 20000,
    );
    await seedTxn(
      id: 'payment-in-full',
      accountId: 'card',
      currency: 'USD',
      date: '2026-12-16',
      direction: FinanceDirection.income,
      amountMinor: 120000,
    );

    await openAccount(tester, 'card');

    expect(find.text('Statement balance'), findsOneWidget);
    expect(find.text('USD 1,200.00'), findsOneWidget);
    expect(find.text('Statement paid'), findsOneWidget);
    expect(find.textContaining('Overdue'), findsNothing);
    expect(find.textContaining('Due '), findsNothing);
    expect(tester.takeException(), isNull);

    await settleAndDispose(tester);
  });

  testWidgets('an unpaid statement past its due date shows overdue in the danger colour', (tester) async {
    await repository.saveAccount(card(id: 'card', name: 'Visa', openingBalanceMinor: -100000));
    await seedTxn(
      id: 'before-cut',
      accountId: 'card',
      currency: 'USD',
      date: '2026-12-10',
      direction: FinanceDirection.expense,
      amountMinor: 20000,
    );

    // 10 Jan 2027 is after the 5 Jan due date for the 15 Dec cut with 21 days.
    await openAccount(tester, 'card', clock: DateTime.utc(2027, 1, 10, 12));

    final overdue = find.text('Overdue since Jan 5');
    expect(overdue, findsOneWidget);
    expect(tester.widget<Text>(overdue).style?.color, SundialColors.light.danger);
    expect(find.text('Statement paid'), findsNothing);
    expect(tester.takeException(), isNull);

    await settleAndDispose(tester);
  });

  testWidgets('pay card opens the transfer sheet with the card as To and reduces what is owed', (
    tester,
  ) async {
    await repository.saveAccount(bank(id: 'bank', name: 'Checking', openingBalanceMinor: 500000));
    await repository.saveAccount(card(id: 'card', name: 'Visa', openingBalanceMinor: -100000, position: 1));

    await openAccount(tester, 'card');
    expect(find.byKey(const ValueKey('financePayCard')), findsOneWidget);
    await openPayCard(tester);

    expect(find.text('Pay card'), findsNWidgets(2));
    expect(find.text('Checking · USD'), findsOneWidget);
    expect(find.text('Visa · USD'), findsOneWidget);
    expect(find.byKey(const ValueKey('financeTransferRate')), findsNothing);

    await enterField(tester, 'financeTransferAmount', '250.00');
    expect(find.text('USD 250.00'), findsOneWidget);

    await tapAndWrite(tester, find.byKey(const ValueKey('financeTransferSave')));
    expect(find.text('Transfer saved'), findsOneWidget);
    await allowAsync(tester);

    final cardRows = await tester.runAsync(() => repository.readTransactions(accountId: 'card'));
    expect(cardRows, hasLength(1));
    expect(cardRows!.single.direction, FinanceDirection.income);
    expect(cardRows.single.amountMinor, 25000);
    expect(cardRows.single.transferGroupId, isNotNull);
    final bankRows = await tester.runAsync(() => repository.readTransactions(accountId: 'bank'));
    expect(bankRows, hasLength(1));
    expect(bankRows!.single.direction, FinanceDirection.expense);
    expect(bankRows.single.amountMinor, 25000);
    expect(bankRows.single.transferGroupId, cardRows.single.transferGroupId);
    expect(await tester.runAsync(() => repository.accountBalance('card')), -75000);
    expect(await tester.runAsync(() => repository.accountBalance('bank')), 475000);
    expect(find.text('-USD 750.00'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await settleAndDispose(tester);
  });

  testWidgets('account transfer action moves the same amount between same-currency banks', (tester) async {
    final recording = _RecordingRepository(database);
    await repository.ensureDefaults();
    await repository.saveAccount(bank(id: 'a', name: 'Checking', openingBalanceMinor: 100000));
    await repository.saveAccount(bank(id: 'b', name: 'Savings', openingBalanceMinor: 50000, position: 1));

    await openTransfer(tester, 'a', financeRepository: recording);

    expect(find.text('Checking · USD'), findsOneWidget);
    expect(find.text('Savings · USD'), findsOneWidget);
    expect(find.byKey(const ValueKey('financeTransferRate')), findsNothing);

    await enterField(tester, 'financeTransferAmount', '100.00');
    expect(find.text('USD 100.00'), findsOneWidget);

    await tapAndWrite(tester, find.byKey(const ValueKey('financeTransferSave')));
    expect(find.text('Transfer saved'), findsOneWidget);

    final aRows = await tester.runAsync(() => repository.readTransactions(accountId: 'a'));
    final bRows = await tester.runAsync(() => repository.readTransactions(accountId: 'b'));
    expect(aRows, hasLength(1));
    expect(bRows, hasLength(1));
    expect(aRows!.single.direction, FinanceDirection.expense);
    expect(aRows.single.amountMinor, 10000);
    expect(aRows.single.currency, 'USD');
    expect(bRows!.single.direction, FinanceDirection.income);
    expect(bRows.single.amountMinor, 10000);
    expect(bRows.single.currency, 'USD');
    expect(aRows.single.transferGroupId, isNotNull);
    expect(aRows.single.transferGroupId, bRows.single.transferGroupId);
    expect(await tester.runAsync(() => repository.accountBalance('a')), 90000);
    expect(await tester.runAsync(() => repository.accountBalance('b')), 60000);
    expect(recording.transferRateTexts, ['']);
    expect(recording.toAmounts, [10000]);
    expect(tester.takeException(), isNull);

    await settleAndDispose(tester);
  });

  testWidgets('cross-currency transfer computes the received amount and hands the rate to save', (
    tester,
  ) async {
    final recording = _RecordingRepository(database);
    await repository.saveAccount(bank(id: 'usd', name: 'Wise', openingBalanceMinor: 100000));
    await repository.saveAccount(
      bank(id: 'cop', name: 'Banco', currency: 'COP', openingBalanceMinor: 0, position: 1),
    );

    await openTransfer(tester, 'usd', financeRepository: recording);

    expect(find.text('Wise · USD'), findsOneWidget);
    expect(find.text('Banco · COP'), findsOneWidget);
    expect(find.byKey(const ValueKey('financeTransferRate')), findsOneWidget);

    await enterField(tester, 'financeTransferAmount', '100.00');
    expect(find.text('—'), findsOneWidget);
    await enterField(tester, 'financeTransferRate', '3507.56');
    expect(find.text('COP 350,756'), findsOneWidget);

    await tapAndWrite(tester, find.byKey(const ValueKey('financeTransferSave')));
    expect(find.text('Transfer saved'), findsOneWidget);

    final usdRows = await tester.runAsync(() => repository.readTransactions(accountId: 'usd'));
    final copRows = await tester.runAsync(() => repository.readTransactions(accountId: 'cop'));
    expect(usdRows, hasLength(1));
    expect(copRows, hasLength(1));
    expect(usdRows!.single.direction, FinanceDirection.expense);
    expect(usdRows.single.amountMinor, 10000);
    expect(usdRows.single.currency, 'USD');
    expect(copRows!.single.direction, FinanceDirection.income);
    expect(copRows.single.amountMinor, 350756);
    expect(copRows.single.currency, 'COP');
    expect(usdRows.single.transferGroupId, copRows.single.transferGroupId);
    expect(recording.transferRateTexts, ['3507.56']);
    expect(recording.toAmounts, [350756]);
    expect(tester.takeException(), isNull);

    await settleAndDispose(tester);
  });

  testWidgets('cross-currency rate prefills from the FX service when rates are enabled', (tester) async {
    final recording = _RecordingRepository(database);
    await repository.saveAccount(bank(id: 'usd', name: 'Wise', openingBalanceMinor: 100000));
    await repository.saveAccount(
      bank(id: 'cop', name: 'Banco', currency: 'COP', openingBalanceMinor: 0, position: 1),
    );
    final resolution = FxResolution(
      base: 'USD',
      quote: 'COP',
      rateText: '4000.00',
      actualDate: LocalDate.parse('2026-12-20'),
      requestedDate: LocalDate.parse('2026-12-20'),
      source: 'frankfurter',
      fetchDate: defaultNow,
      freshness: FxFreshness.fresh,
    );
    Future<FxResolution?> fakeResolve(Ref ref, FxPairQuery query) async {
      if (query.base == 'USD' && query.quote == 'COP') return resolution;
      return null;
    }

    await openTransfer(
      tester,
      'usd',
      settings: const AppSettings(onlineEnabled: true, financeFxEnabled: true),
      fxResolver: fakeResolve,
      financeRepository: recording,
    );
    await allowAsync(tester);

    final rateField = find.byKey(const ValueKey('financeTransferRate'));
    expect(rateField, findsOneWidget);
    final editable = tester.widget<EditableText>(
      find.descendant(of: rateField, matching: find.byType(EditableText)),
    );
    expect(editable.controller.text, '4000.00');

    await enterField(tester, 'financeTransferAmount', '100.00');
    expect(find.text('COP 400,000'), findsOneWidget);

    await tapAndWrite(tester, find.byKey(const ValueKey('financeTransferSave')));
    expect(find.text('Transfer saved'), findsOneWidget);
    expect(recording.transferRateTexts, ['4000.00']);
    final copRows = await tester.runAsync(() => repository.readTransactions(accountId: 'cop'));
    expect(copRows, hasLength(1));
    expect(copRows!.single.amountMinor, 400000);
    expect(tester.takeException(), isNull);

    await settleAndDispose(tester);
  });

  testWidgets('transfer validation rejects bad amounts and a missing or malformed rate', (tester) async {
    await repository.saveAccount(bank(id: 'usd', name: 'Wise', openingBalanceMinor: 100000));
    await repository.saveAccount(
      bank(id: 'cop', name: 'Banco', currency: 'COP', openingBalanceMinor: 0, position: 1),
    );

    await openTransfer(tester, 'usd');
    expect(find.byKey(const ValueKey('financeTransferRate')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const ValueKey('financeTransferSave')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('financeTransferSave')));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid amount.'), findsOneWidget);
    expect(find.text('Enter a rate to convert between these currencies.'), findsOneWidget);

    await enterField(tester, 'financeTransferAmount', '0');
    await enterField(tester, 'financeTransferRate', 'abc');
    await tester.ensureVisible(find.byKey(const ValueKey('financeTransferSave')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('financeTransferSave')));
    await tester.pumpAndSettle();
    expect(find.text('Enter an amount greater than zero.'), findsOneWidget);
    expect(find.text('Enter a rate to convert between these currencies.'), findsOneWidget);

    final rows = await tester.runAsync(() => repository.readTransactions());
    expect(rows, isEmpty);
    expect(tester.takeException(), isNull);

    await settleAndDispose(tester);
  });

  testWidgets('transfer pickers exclude the account selected on the other side', (tester) async {
    await repository.saveAccount(bank(id: 'a', name: 'Checking', openingBalanceMinor: 100000));
    await repository.saveAccount(bank(id: 'b', name: 'Savings', openingBalanceMinor: 50000, position: 1));

    await openTransfer(tester, 'a');
    expect(find.text('Checking · USD'), findsOneWidget);
    expect(find.text('Savings · USD'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('financeTransferFrom')));
    await tester.pump();
    await allowAsync(tester);
    final fromSheet = find.byKey(const ValueKey('sundial-select-sheet'));
    expect(find.descendant(of: fromSheet, matching: find.text('Checking')), findsOneWidget);
    expect(find.descendant(of: fromSheet, matching: find.text('Savings')), findsNothing);
    await tester.tap(find.descendant(of: fromSheet, matching: find.text('Checking')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('financeTransferTo')));
    await tester.pump();
    await allowAsync(tester);
    final toSheet = find.byKey(const ValueKey('sundial-select-sheet'));
    expect(find.descendant(of: toSheet, matching: find.text('Savings')), findsOneWidget);
    expect(find.descendant(of: toSheet, matching: find.text('Checking')), findsNothing);
    await tester.tap(find.descendant(of: toSheet, matching: find.text('Savings')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await settleAndDispose(tester);
  });

  testWidgets('identical preset accounts show the same-account error and disable save', (tester) async {
    await repository.saveAccount(bank(id: 'a', name: 'Checking', openingBalanceMinor: 100000));
    await repository.saveAccount(bank(id: 'b', name: 'Savings', openingBalanceMinor: 50000, position: 1));

    await pumpTall(tester, host(directSheetHost(fromAccountId: 'a', toAccountId: 'a')));
    await tester.tap(find.text('open transfer'));
    await tester.pump();
    await allowAsync(tester);

    expect(find.text('Choose two different accounts'), findsOneWidget);
    final save = tester.widget<FilledButton>(find.byKey(const ValueKey('financeTransferSave')));
    expect(save.onPressed, isNull);
    expect(tester.takeException(), isNull);

    await settleAndDispose(tester);
  });

  testWidgets('fewer than two accounts show the no-target message and disable save', (tester) async {
    await repository.saveAccount(bank(id: 'only', name: 'Checking', openingBalanceMinor: 100000));

    await openTransfer(tester, 'only');

    expect(find.text('Add another account to transfer between.'), findsOneWidget);
    final save = tester.widget<FilledButton>(find.byKey(const ValueKey('financeTransferSave')));
    expect(save.onPressed, isNull);
    expect(tester.takeException(), isNull);

    await settleAndDispose(tester);
  });
}

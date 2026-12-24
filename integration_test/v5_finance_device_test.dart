// On-device QA for the Finance module (new in Sundial 5).
//
// Runs the real widgets on a device engine against a throwaway in-memory
// database. The phone pass uses this file; the Linux run covers the desktop
// layout with a 1280x800 surface.
//
//   flutter test integration_test/v5_finance_device_test.dart -d <device-id>
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/features/finance/capture/receipt_ocr_service.dart';
import 'package:sundial/features/finance/capture/receipt_store.dart';
import 'package:sundial/features/finance/pages/capture_spending_page.dart';
import 'package:sundial/features/finance/pages/finance_account_page.dart';
import 'package:sundial/features/finance/pages/finance_hub_page.dart';
import 'package:sundial/features/finance/pages/finance_recurring_page.dart';
import 'package:sundial/features/finance/pages/transaction_detail_page.dart';
import 'package:sundial/models/app_settings.dart';
import 'package:sundial/models/finance.dart';
import 'package:sundial/models/finance_recurring.dart';
import 'package:sundial/screens/today_screen.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial/services/finance_repository.dart';
import 'package:sundial/services/fx_rate_service.dart';
import 'package:sundial/services/notification_service.dart';
import 'package:sundial/state/providers.dart';
import 'package:sundial/state/settings_controller.dart';
import 'package:sundial/theme/app_theme.dart';
import 'package:image/image.dart' as img;
import 'package:sundial_core/sundial_core.dart';

class _NoopNotifications extends NotificationService {
  _NoopNotifications() : super();

  @override
  Future<bool> ensurePermissions() async => true;
}

/// Never touches the network: cached rates still resolve, missing rates read
/// as "no rate" instead of hitting Frankfurter during a test run.
class _NullFxClient implements FxRateClient {
  @override
  Future<FxQuote?> latest(String base, String quote, {LocalDate? date}) async => null;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  initializeTimeZones();

  const zone = 'America/Bogota';
  // 15:00 in Bogota on 14 Dec 2026.
  final now = DateTime.utc(2026, 12, 14, 20);
  final today = LocalDate(2026, 12, 14);

  late AppDatabase database;
  late FinanceRepository repository;
  late Directory tempDir;

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: zone);
    await database.seedDefaults();
    repository = FinanceRepository(database);
    await repository.ensureDefaults();
    tempDir = await Directory.systemTemp.createTemp('sundial-finance-qa-');
  });

  tearDown(() async {
    await database.close().timeout(const Duration(seconds: 5), onTimeout: () {});
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {}
  });

  Widget host(Widget child, {AppSettings settings = const AppSettings(), ReceiptStore? receiptStore}) =>
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(database),
          deviceTimeZoneProvider.overrideWith(() => DeviceTimeZoneController(initial: zone)),
          notificationServiceProvider.overrideWithValue(_NoopNotifications()),
          fxRateClientProvider.overrideWithValue(_NullFxClient()),
          if (receiptStore != null) receiptStoreProvider.overrideWithValue(receiptStore),
          nowProvider.overrideWithValue(now),
          clockProvider.overrideWithValue(() => now),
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

  Future<void> view(WidgetTester tester, Size size) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pumpAndSettle();
  }

  Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await settle(tester);
  }

  Finder verticalScroll() =>
      find.byWidgetPredicate((widget) => widget is Scrollable && widget.axisDirection == AxisDirection.down);

  Future<void> reveal(WidgetTester tester, Finder finder) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    for (var attempt = 0; attempt < 16; attempt++) {
      if (finder.evaluate().isEmpty) {
        await tester.drag(verticalScroll().last, const Offset(0, -160));
        await tester.pumpAndSettle();
        continue;
      }
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      final rect = tester.getRect(finder);
      final size = tester.view.physicalSize / tester.view.devicePixelRatio;
      if (rect.top >= 4 && rect.bottom <= size.height - 100) return;
      final dy = rect.bottom > size.height - 100
          ? -(rect.bottom - (size.height - 100) + 24)
          : (16 - rect.top);
      await tester.drag(verticalScroll().last, Offset(0, dy));
      await tester.pumpAndSettle();
    }
  }

  Future<void> toTop(WidgetTester tester) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    if (verticalScroll().evaluate().isEmpty) return;
    await tester.drag(verticalScroll().last, const Offset(0, 4000));
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, Finder finder, String text) async {
    await reveal(tester, finder);
    await tester.tap(finder);
    await tester.pump();
    await tester.enterText(finder, text);
    await tester.pump();
  }

  Future<void> pickCurrency(WidgetTester tester, String code) async {
    await tapAndSettle(tester, find.byKey(const ValueKey('financeCurrencySelect')));
    await tester.enterText(find.byKey(const ValueKey('financeCurrencyManualCode')), code);
    await tester.pump();
    await tapAndSettle(tester, find.byKey(const ValueKey('financeCurrencyUse')));
  }

  Future<FinanceAccount> seedAccount({
    required String id,
    required String name,
    FinanceAccountKind kind = FinanceAccountKind.bank,
    String currency = 'COP',
    int opening = 0,
    LocalDate? openingDate,
    int? creditLimitMinor,
    int? statementDay,
    int? paymentDays,
    String? walletNetwork,
    String? walletAddress,
  }) async {
    final account = FinanceAccount(
      id: id,
      name: name,
      kind: kind,
      currency: currency,
      openingBalanceMinor: opening,
      openingDate: openingDate ?? LocalDate(2026, 11, 1),
      creditLimitMinor: creditLimitMinor,
      statementDay: statementDay,
      paymentDays: paymentDays,
      walletNetwork: walletNetwork,
      walletAddress: walletAddress,
      createdAt: now,
      updatedAt: now,
    );
    await repository.saveAccount(account);
    return account;
  }

  Future<void> seedRate(
    String base,
    String quote,
    LocalDate date,
    String rate, {
    String source = 'frankfurter',
  }) => database.writeFxRate(
    FxRateEntry(
      base: base,
      quote: quote,
      date: date,
      rateText: rate,
      source: source,
      provider: source,
      fetchedAt: DateTime.now(),
    ),
  );

  testWidgets('hub add-menu, account editor validation, COP/USD input formatting', (tester) async {
    await view(tester, const Size(360, 800));
    await tester.pumpWidget(host(const FinanceHubPage()));
    await settle(tester);

    expect(find.text('Finance'), findsOneWidget);
    expect(find.text('No accounts yet.'), findsOneWidget);

    await tapAndSettle(tester, find.byKey(const ValueKey('financeAddMenu')));
    expect(find.text('New account'), findsOneWidget);
    expect(find.text('New invoice'), findsOneWidget);
    expect(find.text('New recurring payment'), findsOneWidget);

    await tapAndSettle(tester, find.byKey(const ValueKey('hubAddAccount')));
    expect(find.text('New account'), findsOneWidget);

    // Empty name is rejected inline.
    await reveal(tester, find.text('Create account'));
    await tapAndSettle(tester, find.text('Create account'));
    expect(find.text('Give the account a name.'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('financeAccountName')), 'Banco Prueba');
    await tapAndSettle(tester, find.text('Card'));
    expect(find.byKey(const ValueKey('financeCreditLimit')), findsOneWidget);
    expect(find.byKey(const ValueKey('financeStatementDay')), findsOneWidget);
    expect(find.byKey(const ValueKey('financePaymentDays')), findsOneWidget);

    // Card terms must be valid (or completely absent).
    await tester.enterText(find.byKey(const ValueKey('financeStatementDay')), '32');
    await reveal(tester, find.text('Create account'));
    await tapAndSettle(tester, find.text('Create account'));
    expect(find.text('Enter a closing day 1–31 and a payment period 1–60.'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('financeStatementDay')), '15');
    await tester.enterText(find.byKey(const ValueKey('financePaymentDays')), '21');
    await tapAndSettle(tester, find.text('Bank'));

    await pickCurrency(tester, 'COP');
    await tester.enterText(find.byKey(const ValueKey('financeOpeningBalance')), '184.300,00');
    await tester.pump();
    expect(find.text('184,300'), findsOneWidget, reason: 'pasted es-CO COP rounds to whole pesos');

    await reveal(tester, find.text('Create account'));
    await tapAndSettle(tester, find.text('Create account'));

    expect(find.text('Banco Prueba'), findsOneWidget);
    expect(find.text('COP 184,300'), findsWidgets);
    expect((await repository.readAccounts()).single.currency, 'COP');
    expect((await repository.readAccounts()).single.openingBalanceMinor, 184300);

    // Second account in USD keeps cents and groups thousands.
    await tapAndSettle(tester, find.byKey(const ValueKey('financeAddMenu')));
    await tapAndSettle(tester, find.byKey(const ValueKey('hubAddAccount')));
    await tester.enterText(find.byKey(const ValueKey('financeAccountName')), 'Wise USD');
    await tester.enterText(find.byKey(const ValueKey('financeOpeningBalance')), '1.250,50');
    await tester.pump();
    expect(find.text('1,250.50'), findsOneWidget, reason: 'pasted es-CO USD keeps cents');
    await reveal(tester, find.text('Create account'));
    await tapAndSettle(tester, find.text('Create account'));

    expect(find.text('Wise USD'), findsOneWidget);
    expect(find.text('USD 1,250.50'), findsWidgets);
    final saved = await repository.readAccounts();
    expect(saved, hasLength(2));
    expect(saved.firstWhere((account) => account.name == 'Wise USD').openingBalanceMinor, 125050);
    expect(tester.takeException(), isNull);
  });

  testWidgets('hub cards render card terms, crypto wallet metadata and desktop layout', (tester) async {
    await seedAccount(
      id: 'card',
      name: 'Visa',
      kind: FinanceAccountKind.card,
      currency: 'USD',
      opening: -150050,
      creditLimitMinor: 500000,
      statementDay: 15,
      paymentDays: 21,
    );
    await seedAccount(
      id: 'btc',
      name: 'Ledger BTC',
      kind: FinanceAccountKind.crypto,
      currency: 'BTC',
      opening: 1250000,
      walletNetwork: 'Bitcoin',
      walletAddress: 'bc1qtestdeviceaddress123456',
    );

    await view(tester, const Size(360, 800));
    await tester.pumpWidget(host(const FinanceHubPage()));
    await settle(tester);

    expect(find.text('Visa'), findsOneWidget);
    expect(find.text('-USD 1,500.50'), findsWidgets);
    expect(find.textContaining('Card · USD · owed · due'), findsOneWidget);
    expect(find.textContaining('Available credit · USD 3,499.50'), findsOneWidget);
    expect(find.text('Ledger BTC'), findsOneWidget);
    expect(find.text('BTC 0.01250000'), findsWidgets);
    expect(find.text('Crypto wallet · BTC'), findsOneWidget);

    // Open the crypto account: network, address and eight-decimal quantity.
    await tapAndSettle(tester, find.text('Ledger BTC'));
    expect(find.text('Bitcoin'), findsOneWidget);
    expect(find.byKey(const ValueKey('walletAddress')), findsOneWidget);
    expect(find.text('bc1qtestdeviceaddress123456'), findsOneWidget);

    // Desktop render of the same hub has no overflow at 1280x800.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await view(tester, const Size(1280, 800));
    await tester.pumpWidget(host(const FinanceHubPage()));
    await settle(tester);
    expect(find.text('Visa'), findsOneWidget);
    expect(find.text('Ledger BTC'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ledger add, edit, delete, running balance and month summary', (tester) async {
    await seedAccount(id: 'bank', name: 'Banco Prueba', currency: 'COP', opening: 100000);
    await view(tester, const Size(360, 800));
    await tester.pumpWidget(host(const FinanceAccountPage(accountId: 'bank')));
    await settle(tester);
    expect(find.text('COP 100,000'), findsOneWidget);
    expect(find.text('No movements yet.'), findsOneWidget);

    // Add an expense with validation checks.
    await tapAndSettle(tester, find.text('Add transaction'));
    await reveal(tester, find.text('Save transaction'));
    await tapAndSettle(tester, find.text('Save transaction'));
    expect(find.text('Enter a valid amount.'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('financeTransactionAmount')), '0');
    await reveal(tester, find.text('Save transaction'));
    await tapAndSettle(tester, find.text('Save transaction'));
    expect(find.text('Enter an amount greater than zero.'), findsOneWidget);

    await type(tester, find.byKey(const ValueKey('financeTransactionAmount')), '85.000');
    await type(tester, find.byKey(const ValueKey('financeTransactionPayee')), 'Supermercado');
    // Pick the Food category from the seeded list.
    final categoryField = find.text('No category').last;
    await reveal(tester, categoryField);
    await tapAndSettle(tester, categoryField);
    await tapAndSettle(tester, find.text('Food').last);
    await reveal(tester, find.text('Save transaction'));
    await tapAndSettle(tester, find.text('Save transaction'));

    expect(find.text('Supermercado'), findsOneWidget);
    expect(find.text('-85,000'), findsOneWidget);
    expect(find.text('COP 15,000'), findsOneWidget, reason: 'balance derives from the ledger');
    expect(find.text('Dec 14 · Food'), findsOneWidget);

    // Income updates the balance and month totals.
    await tapAndSettle(tester, find.text('Add transaction'));
    await tapAndSettle(tester, find.text('Income'));
    await type(tester, find.byKey(const ValueKey('financeTransactionAmount')), '500.000');
    await type(tester, find.byKey(const ValueKey('financeTransactionPayee')), 'Salary');
    await reveal(tester, find.text('Save transaction'));
    await tapAndSettle(tester, find.text('Save transaction'));
    expect(find.text('COP 515,000'), findsOneWidget);
    expect(find.text('+500,000'), findsOneWidget);

    // Edit the expense from its detail page.
    await tapAndSettle(tester, find.text('Supermercado'));
    expect(find.byType(TransactionDetailPage), findsOneWidget);
    expect(find.text('Food'), findsOneWidget);
    await tapAndSettle(tester, find.byKey(const ValueKey('financeTransactionEdit')));
    await type(tester, find.byKey(const ValueKey('financeTransactionAmount')), '90.000');
    await type(tester, find.byKey(const ValueKey('financeTransactionPayee')), 'Supermercado del barrio');
    await reveal(tester, find.text('Save transaction'));
    await tapAndSettle(tester, find.text('Save transaction'));
    expect(find.text('Supermercado del barrio'), findsOneWidget);

    // Delete the edited expense through the confirmation dialog.
    await reveal(tester, find.byKey(const ValueKey('financeTransactionDelete')));
    await tapAndSettle(tester, find.byKey(const ValueKey('financeTransactionDelete')));
    expect(find.text('Delete this movement?'), findsOneWidget);
    await tapAndSettle(tester, find.text('Delete').last);
    await settle(tester);

    expect(find.text('Supermercado del barrio'), findsNothing);
    expect(find.text('COP 600,000'), findsOneWidget, reason: '100k opening + 500k income');

    // Month summary on the hub reflects the remaining income and no spend.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pumpWidget(host(const FinanceHubPage()));
    await settle(tester);
    expect(find.text('This month'), findsOneWidget);
    expect(find.text('COP 500,000'), findsWidgets);
    await tapAndSettle(tester, find.text('This month'));
    expect(find.text('Month summary'), findsOneWidget);
    expect(find.text('Nothing recorded this month yet'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('transfers: same-currency, cross-currency rate, pay card, delete both legs', (tester) async {
    await seedAccount(id: 'cop', name: 'Banco COP', currency: 'COP', opening: 500000);
    await seedAccount(
      id: 'cash',
      name: 'Efectivo',
      kind: FinanceAccountKind.cash,
      currency: 'COP',
      opening: 100000,
    );
    await seedAccount(id: 'usd', name: 'Wise USD', currency: 'USD', opening: 100000);
    await seedAccount(
      id: 'card',
      name: 'Visa',
      kind: FinanceAccountKind.card,
      currency: 'USD',
      opening: -20000,
      creditLimitMinor: 100000,
      statementDay: 10,
      paymentDays: 20,
    );

    await view(tester, const Size(360, 800));
    await tester.pumpWidget(host(const FinanceAccountPage(accountId: 'cop')));
    await settle(tester);

    // Same-currency transfer to cash.
    await tapAndSettle(tester, find.byKey(const ValueKey('financeAccountTransfer')));
    expect(find.byKey(const ValueKey('financeTransferFrom')), findsOneWidget);
    await tapAndSettle(tester, find.byKey(const ValueKey('financeTransferTo')));
    await tapAndSettle(tester, find.text('Efectivo').last);
    await tester.enterText(find.byKey(const ValueKey('financeTransferAmount')), '100.000');
    await reveal(tester, find.byKey(const ValueKey('financeTransferSave')));
    await tapAndSettle(tester, find.byKey(const ValueKey('financeTransferSave')));
    await settle(tester);

    expect(await repository.accountBalance('cop'), 400000);
    expect(await repository.accountBalance('cash'), 200000);

    // Cross-currency transfer: rate is required and drives the received amount.
    await tapAndSettle(tester, find.byKey(const ValueKey('financeAccountTransfer')));
    await tapAndSettle(tester, find.byKey(const ValueKey('financeTransferFrom')));
    await tapAndSettle(tester, find.text('Wise USD').last);
    await tapAndSettle(tester, find.byKey(const ValueKey('financeTransferTo')));
    await tapAndSettle(tester, find.text('Banco COP').last);
    expect(find.byKey(const ValueKey('financeTransferRate')), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('financeTransferAmount')), '100.00');
    await reveal(tester, find.byKey(const ValueKey('financeTransferSave')));
    await tapAndSettle(tester, find.byKey(const ValueKey('financeTransferSave')));
    expect(find.text('Enter a rate to convert between these currencies.'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('financeTransferRate')), '4000');
    await tester.pumpAndSettle();
    expect(find.text('COP 400,000'), findsWidgets, reason: 'received preview uses the typed rate');
    await reveal(tester, find.byKey(const ValueKey('financeTransferSave')));
    await tapAndSettle(tester, find.byKey(const ValueKey('financeTransferSave')));
    await settle(tester);

    expect(await repository.accountBalance('usd'), 90000);
    expect(await repository.accountBalance('cop'), 800000);

    // Pay the card from the USD account.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pumpWidget(host(const FinanceAccountPage(accountId: 'card')));
    await settle(tester);
    expect(find.byKey(const ValueKey('cardSummary')), findsOneWidget);
    await tapAndSettle(tester, find.byKey(const ValueKey('financePayCard')));
    expect(find.text('Pay card'), findsWidgets);
    await tapAndSettle(tester, find.byKey(const ValueKey('financeTransferFrom')));
    await tapAndSettle(tester, find.text('Wise USD').last);
    await tester.enterText(find.byKey(const ValueKey('financeTransferAmount')), '150.00');
    await reveal(tester, find.byKey(const ValueKey('financeTransferSave')));
    await tapAndSettle(tester, find.byKey(const ValueKey('financeTransferSave')));
    await settle(tester);

    expect(await repository.accountBalance('card'), -5000);
    expect(await repository.accountBalance('usd'), 75000);

    // Delete the cross-currency transfer from its detail page: both legs go.
    final rows = await repository.readTransactions();
    final copLeg = rows.firstWhere(
      (row) =>
          row.accountId == 'cop' &&
          row.transferGroupId != null &&
          row.currency == 'COP' &&
          row.amountMinor == 400000,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pumpWidget(host(TransactionDetailPage(transactionId: copLeg.id)));
    await settle(tester);
    expect(find.text('Transfer'), findsWidgets);
    expect(find.byKey(const ValueKey('financeTransactionEdit')), findsNothing);
    await reveal(tester, find.byKey(const ValueKey('financeTransactionDelete')));
    await tapAndSettle(tester, find.byKey(const ValueKey('financeTransactionDelete')));
    await tapAndSettle(tester, find.text('Delete').last);
    await settle(tester);
    expect(await repository.accountBalance('cop'), 400000);
    expect(await repository.accountBalance('usd'), 100000 - 15000);
    expect(tester.takeException(), isNull);
  });

  testWidgets('credit card statement summary shows statement, due, overdue, unbilled and available', (
    tester,
  ) async {
    await seedAccount(
      id: 'card',
      name: 'Visa',
      kind: FinanceAccountKind.card,
      currency: 'USD',
      opening: -100000,
      openingDate: LocalDate(2026, 11, 1),
      creditLimitMinor: 200000,
      statementDay: 15,
      paymentDays: 21,
    );
    Future<void> add(LocalDate date, FinanceDirection dir, int minor, String payee) =>
        repository.saveTransaction(
          FinanceTransaction(
            id: 'tx-$date-${dir.storage}-$minor',
            accountId: 'card',
            date: date,
            direction: dir,
            amountMinor: minor,
            currency: 'USD',
            payee: payee,
            createdAt: now,
            updatedAt: now,
          ),
        );
    await add(LocalDate(2026, 12, 2), FinanceDirection.expense, 20000, 'Lunch');
    await add(LocalDate(2026, 12, 12), FinanceDirection.income, 15000, 'Payment');
    await add(LocalDate(2026, 12, 16), FinanceDirection.expense, 30000, 'Flights');

    final summary = await repository.readCardSummary((await repository.readAccount('card'))!, today: today);
    expect(summary, isNotNull);
    expect(summary!.statementBalanceMinor, 100000);
    expect(summary.remainingStatementMinor, 85000);
    expect(summary.unbilledMinor, 50000);
    expect(summary.owedMinor, 135000);
    expect(summary.isOverdue, isTrue);

    await view(tester, const Size(360, 800));
    await tester.pumpWidget(host(const FinanceAccountPage(accountId: 'card')));
    await settle(tester);

    expect(find.text('Owed'), findsOneWidget);
    expect(find.text('-USD 1,350.00'), findsOneWidget);
    expect(find.byKey(const ValueKey('cardSummary')), findsOneWidget);
    expect(find.text('Closes Dec 15'), findsOneWidget);
    expect(find.textContaining('Statement balance'), findsOneWidget);
    expect(find.text('USD 1,000.00'), findsWidgets);
    expect(find.text('USD 850.00'), findsOneWidget);
    expect(find.text('Overdue since Dec 6'), findsOneWidget);
    expect(find.text('USD 500.00'), findsOneWidget);
    expect(find.textContaining('Available credit'), findsOneWidget);
    expect(find.text('USD 650.00'), findsOneWidget, reason: 'limit 2000 - owed 1350');
    expect(find.byKey(const ValueKey('financePayCard')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('recurring editor previews clamped dates and saves windowed templates', (tester) async {
    await seedAccount(id: 'bank', name: 'Banco Prueba', currency: 'COP', opening: 500000);
    await view(tester, const Size(360, 800));
    await tester.pumpWidget(host(const FinanceRecurringPage()));
    await settle(tester);
    expect(find.text('No recurring payments yet.'), findsOneWidget);

    await tapAndSettle(tester, find.byTooltip('Add recurring payment'));
    await tester.enterText(find.byKey(const ValueKey('financeRecurringName')), 'Internet Datalink');
    await reveal(tester, find.text('Variable'));
    await tapAndSettle(tester, find.text('Variable'));
    expect(find.text('Auto needs a fixed amount; this template asks you for the number.'), findsOneWidget);

    await reveal(tester, find.text('Fixed'));
    await tapAndSettle(tester, find.text('Fixed'));
    await reveal(tester, find.byKey(const ValueKey('financeRecurringFixedAmount')));
    await tester.enterText(find.byKey(const ValueKey('financeRecurringFixedAmount')), '189.900');
    await reveal(tester, find.byKey(const ValueKey('financeMonthDayField')));
    await tester.enterText(find.byKey(const ValueKey('financeMonthDayField')), '1');
    await reveal(tester, find.text('By day of month'));
    await tapAndSettle(tester, find.text('By day of month'));
    await reveal(tester, find.byKey(const ValueKey('financePayByDayField')));
    await tester.enterText(find.byKey(const ValueKey('financePayByDayField')), '11');
    await settle(tester);
    expect(find.textContaining('Next:'), findsOneWidget);

    await reveal(tester, find.byKey(const ValueKey('financeSaveRecurringButton')));
    await tapAndSettle(tester, find.byKey(const ValueKey('financeSaveRecurringButton')));
    await settle(tester);

    expect(find.text('Internet Datalink'), findsOneWidget);
    expect(find.textContaining('Monthly · day 1 · window 1 → 11'), findsOneWidget);
    expect(find.text('COP 189,900'), findsOneWidget);
    expect(find.text('Manual'), findsOneWidget);
    final saved = (await repository.readRecurring()).single;
    expect(saved.fixedAmountMinor, 189900);
    expect(saved.schedule.window.mode, FinanceWindowMode.dayOfMonth);

    // Day-31 template clamps to the last day of each month in its preview.
    await tapAndSettle(tester, find.byTooltip('Add recurring payment'));
    await tester.enterText(find.byKey(const ValueKey('financeRecurringName')), 'Rent');
    await reveal(tester, find.byKey(const ValueKey('financeRecurringFixedAmount')));
    await tester.enterText(find.byKey(const ValueKey('financeRecurringFixedAmount')), '50.000');
    await reveal(tester, find.byKey(const ValueKey('financeMonthDayField')));
    await tester.enterText(find.byKey(const ValueKey('financeMonthDayField')), '31');
    await settle(tester);
    // Dec 31 -> Jan 31 -> Feb 28 2027 in the preview (today is Dec 14).
    expect(find.textContaining('Feb 28'), findsWidgets);
    await reveal(tester, find.byKey(const ValueKey('financeSaveRecurringButton')));
    await tapAndSettle(tester, find.byKey(const ValueKey('financeSaveRecurringButton')));
    await settle(tester);
    final rent = (await repository.readRecurring()).singleWhere((item) => item.name == 'Rent');
    expect(rent.schedule.recurrence.monthDay, 31);
    // Saving a template materialises its horizon immediately.
    await database.generateFinanceOccurrences(
      from: LocalDate(2026, 12, 1),
      to: LocalDate(2027, 3, 1),
      now: now,
    );
    final dates = (await repository.readOccurrences(recurringId: rent.id)).map((o) => o.dueDate).toList();
    expect(dates, containsAll([LocalDate(2026, 12, 31), LocalDate(2027, 1, 31), LocalDate(2027, 2, 28)]));
    expect(tester.takeException(), isNull);
  });

  testWidgets('obligations: mark paid, outside-window warning, skip, auto-post catch-up once', (
    tester,
  ) async {
    await seedAccount(id: 'bank', name: 'Banco Prueba', currency: 'COP', opening: 1000000);
    final manual = FinanceRecurring(
      id: 'rent-rec',
      name: 'Arriendo',
      direction: FinanceDirection.expense,
      accountId: 'bank',
      currency: 'COP',
      amountMode: FinanceAmountMode.fixed,
      fixedAmountMinor: 1200000,
      schedule: FinanceSchedule(
        recurrence: const RecurrenceRule(frequency: RecurrenceFrequency.weekly, weekdays: {1}),
        anchor: LocalDate(2026, 11, 16),
        window: const FinanceWindow.none(),
      ),
      posting: FinancePosting.manual,
      startDate: LocalDate(2026, 11, 16),
      createdAt: now,
      updatedAt: now,
    );
    await repository.saveRecurring(manual);
    await database.generateFinanceOccurrences(
      from: LocalDate(2026, 11, 1),
      to: LocalDate(2026, 12, 31),
      now: now,
    );

    final seeded = await repository.readOccurrences(recurringId: 'rent-rec');
    final decOcc = seeded.firstWhere((o) => o.dueDate == LocalDate(2026, 12, 7));
    final novOcc = seeded.firstWhere((o) => o.dueDate == LocalDate(2026, 11, 30));
    final decKey = ValueKey('financeMarkPaid-${decOcc.id}');
    final novKey = ValueKey('financeMarkPaid-${novOcc.id}');

    await view(tester, const Size(360, 800));
    await tester.pumpWidget(host(const TodayScreen()));
    await settle(tester);

    await reveal(tester, find.byKey(decKey));
    expect(find.text('Arriendo'), findsWidgets);
    expect(find.text('Overdue'), findsWidgets);
    expect(find.byKey(decKey), findsOneWidget);

    // Mark paid opens the record-payment sheet; today is past Dec 10, warning shows.
    await tapAndSettle(tester, find.byKey(decKey));
    expect(find.text('Record payment'), findsWidgets);
    expect(find.text('Outside the window; you can still record it.'), findsOneWidget);
    expect(find.text('COP 1,200,000'), findsWidgets);
    await reveal(tester, find.byKey(const ValueKey('financeRecordPaymentConfirm')));
    await tapAndSettle(tester, find.byKey(const ValueKey('financeRecordPaymentConfirm')));
    await settle(tester);

    final paid = (await repository.readOccurrences()).singleWhere((o) => o.dueDate == LocalDate(2026, 12, 7));
    expect(paid.status, FinanceOccurrenceStatus.paid);
    expect(await repository.accountBalance('bank'), 1000000 - 1200000);
    expect(find.byKey(decKey), findsNothing);

    // A second click path cannot pay twice (data-level guard).
    await expectLater(
      repository.payOccurrence(occurrenceId: paid.id, amountMinor: 1200000, paidOn: today),
      throwsStateError,
    );

    // Let the payment snackbar clear the bottom of the screen.
    await tester.pump(const Duration(seconds: 5));
    await settle(tester);

    // Skip the November occurrence: it disappears from Today without touching the ledger.
    await toTop(tester);
    await reveal(tester, find.byKey(novKey));
    await tapAndSettle(tester, find.byKey(novKey));
    await reveal(tester, find.text('Skip this month'));
    await tapAndSettle(tester, find.text('Skip this month'));
    await settle(tester);
    expect(
      (await repository.readOccurrences()).firstWhere((o) => o.id == paid.id).status,
      FinanceOccurrenceStatus.paid,
    );
    expect(await repository.accountBalance('bank'), 1000000 - 1200000);

    // Auto template: catch-up posts only the newest due occurrence, once, late.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await seedAccount(id: 'bank2', name: 'Banco Auto', currency: 'COP', opening: 500000);
    final auto = FinanceRecurring(
      id: 'auto-rec',
      name: 'Gym',
      direction: FinanceDirection.expense,
      accountId: 'bank2',
      currency: 'COP',
      amountMode: FinanceAmountMode.fixed,
      fixedAmountMinor: 100000,
      schedule: FinanceSchedule(
        recurrence: const RecurrenceRule(frequency: RecurrenceFrequency.monthly, monthDay: 1),
        anchor: LocalDate(2026, 10, 1),
        window: const FinanceWindow.none(),
      ),
      posting: FinancePosting.auto,
      startDate: LocalDate(2026, 10, 1),
      createdAt: now,
      updatedAt: now,
    );
    await repository.saveRecurring(auto);
    await database.generateFinanceOccurrences(
      from: LocalDate(2026, 10, 1),
      to: LocalDate(2026, 12, 31),
      now: now,
    );
    await repository.autoPostDue(today: today, now: now);
    await repository.autoPostDue(today: today, now: now);

    final autoTxs = (await repository.readTransactions(accountId: 'bank2'))
        .where((t) => t.recurringId == 'auto-rec')
        .toList();
    expect(autoTxs, hasLength(1), reason: 'catch-up posts at most one row, idempotently');
    expect(autoTxs.single.postedLate, isTrue);
    expect(autoTxs.single.occurrenceDate, LocalDate(2026, 12, 1));
    expect(await repository.accountBalance('bank2'), 400000);
    final autoOccs = await repository.readOccurrences(recurringId: 'auto-rec');
    expect(
      autoOccs.singleWhere((o) => o.dueDate == LocalDate(2026, 12, 1)).status,
      FinanceOccurrenceStatus.autoPosted,
    );
    expect(
      autoOccs.singleWhere((o) => o.dueDate == LocalDate(2026, 11, 1)).status,
      FinanceOccurrenceStatus.upcoming,
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('FX: converted lines, display total, gating, missing rate, snapshot detail', (tester) async {
    await seedAccount(id: 'cop', name: 'Banco COP', currency: 'COP', opening: 184300);
    await seedRate('COP', 'USD', today, '0.0002851');
    final expected = ExchangeRate.parse('0.0002851').convert(184300, fromCurrency: 'COP', toCurrency: 'USD');
    final expectedLabel = Money(expected, 'USD').format();

    final fxOn = const AppSettings().copyWith(
      onlineEnabled: true,
      financeFxEnabled: true,
      financeDisplayCurrency: 'USD',
    );

    await view(tester, const Size(360, 800));
    await tester.pumpWidget(host(const FinanceHubPage(), settings: fxOn));
    await settle(tester);

    expect(find.textContaining('≈ $expectedLabel'), findsWidgets);
    expect(find.textContaining('rate 0.0002851'), findsWidgets);
    expect(find.textContaining('Total · USD'), findsOneWidget);

    // Gating: the online master switch off hides every converted line.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pumpWidget(host(const FinanceHubPage(), settings: fxOn.copyWith(onlineEnabled: false)));
    await settle(tester);
    expect(find.textContaining('≈ '), findsNothing);
    expect(find.textContaining('Total · USD'), findsNothing);
    expect(find.text('COP 184,300'), findsWidgets);

    // A cached rate that is missing renders an em dash, never a guess.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pumpWidget(
      host(const FinanceHubPage(), settings: fxOn.copyWith(financeDisplayCurrency: 'EUR')),
    );
    await settle(tester);
    expect(find.textContaining('≈ —'), findsWidgets);

    // A saved snapshot stays immutable and detailed on the transaction page.
    final snapshot = FxSnapshot(
      rateText: '4414.16',
      rateDate: LocalDate(2025, 1, 2),
      source: 'frankfurter',
      convertedMinor: 5664,
      displayCurrency: 'USD',
    );
    await repository.saveTransaction(
      FinanceTransaction(
        id: 'old',
        accountId: 'cop',
        date: LocalDate(2025, 1, 2),
        direction: FinanceDirection.expense,
        amountMinor: 25000000,
        currency: 'COP',
        payee: 'Laptop',
        fx: snapshot,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pumpWidget(host(const TransactionDetailPage(transactionId: 'old'), settings: fxOn));
    await settle(tester);
    expect(find.textContaining('≈ -USD 56.64'), findsOneWidget);
    expect(find.textContaining('rate 4414.16 on Jan 2, saved with the entry'), findsOneWidget);
    expect(find.textContaining('looked up later'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('capture: OCR prefill, failed read recovery, manual entry, receipt file', (tester) async {
    await repository.ensureDefaults();
    await seedAccount(id: 'cop', name: 'Banco Prueba', currency: 'COP', opening: 0);
    final store = ReceiptStore(root: () async => tempDir);
    final png = _png();

    Future<void> openCapture(
      WidgetTester tester, {
      required ReceiptTextReader reader,
      required ReceiptPhotoPicker picker,
    }) async {
      await tester.pumpWidget(
        host(
          CaptureSpendingPage(photoPicker: picker, textReader: reader, receiptStore: store),
          receiptStore: store,
        ),
      );
      await settle(tester);
    }

    // Happy path: OCR prefills amount, merchant, date and save stores the receipt id.
    await view(tester, const Size(360, 800));
    await openCapture(
      tester,
      reader: _FakeReader(
        'SUPERMERCADO ÉXITO\nNIT 900.123.456-7\nTotal a pagar: 184.300,00\n12 dic 2026\nCOP',
      ),
      picker: ({required bool camera}) async => png,
    );
    await tapAndSettle(tester, find.byKey(const ValueKey('financeCaptureChooseImage')));
    expect(find.text('184,300'), findsOneWidget);
    expect(find.text('SUPERMERCADO ÉXITO'), findsOneWidget);
    expect(find.text('December 12, 2026'), findsOneWidget);
    await reveal(tester, find.byKey(const ValueKey('financeCaptureSave')));
    await tapAndSettle(tester, find.byKey(const ValueKey('financeCaptureSave')));
    await settle(tester);
    final saved = (await repository.readTransactions()).single;
    expect(saved.amountMinor, 184300);
    expect(saved.currency, 'COP');
    expect(saved.payee, 'SUPERMERCADO ÉXITO');
    expect(saved.date, LocalDate(2026, 12, 12));
    expect(saved.attachmentMediaId, isNotNull);
    expect(ReceiptStore.isReceiptId(saved.attachmentMediaId!), isTrue);
    expect(await store.fileFor(saved.attachmentMediaId!), isNotNull);

    // Sad path: unreadable receipt keeps the photo, blocks save until typed, and saves manually.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await openCapture(
      tester,
      reader: _FakeReader('Tienda\nSin importes'),
      picker: ({required bool camera}) async => png,
    );
    await tapAndSettle(tester, find.byKey(const ValueKey('financeCaptureChooseImage')));
    expect(find.text("Couldn't read a total. Type it below."), findsOneWidget);
    await reveal(tester, find.byKey(const ValueKey('financeCaptureSave')));
    await tapAndSettle(tester, find.byKey(const ValueKey('financeCaptureSave')));
    expect(find.text('Enter a valid amount.'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('financeCaptureAmount')), '12.500');
    await reveal(tester, find.byKey(const ValueKey('financeCaptureSave')));
    await tapAndSettle(tester, find.byKey(const ValueKey('financeCaptureSave')));
    await settle(tester);
    expect((await repository.readTransactions()), hasLength(2));

    // Manual entry without an image.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await openCapture(tester, reader: _FakeReader(''), picker: ({required bool camera}) async => null);
    await tapAndSettle(tester, find.byKey(const ValueKey('financeCaptureManual')));
    await tester.enterText(find.byKey(const ValueKey('financeCaptureAmount')), '12.500');
    await tester.enterText(find.byKey(const ValueKey('financeCaptureMerchant')), 'Panadería');
    await reveal(tester, find.byKey(const ValueKey('financeCaptureSave')));
    await tapAndSettle(tester, find.byKey(const ValueKey('financeCaptureSave')));
    await settle(tester);
    final all = await repository.readTransactions();
    expect(all, hasLength(3));
    expect(all.where((t) => t.attachmentMediaId != null).length, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('hide balances blurs amounts until tapped and resets per container', (tester) async {
    await seedAccount(id: 'bank', name: 'Banco Prueba', currency: 'COP', opening: 500000);
    final hidden = const AppSettings().copyWith(financeHideBalances: true);
    await view(tester, const Size(360, 800));
    await tester.pumpWidget(host(const FinanceHubPage(), settings: hidden));
    await settle(tester);

    final blurred = find.byWidgetPredicate(
      (widget) => widget is ImageFiltered && widget.imageFilter.toString().contains('blur('),
    );
    expect(find.text('COP 500,000'), findsWidgets); // still in tree under blur
    expect(blurred, findsWidgets);
    expect(
      find.byWidgetPredicate((widget) => widget is Semantics && widget.properties.label == 'Tap to reveal'),
      findsWidgets,
    );

    await tester.tap(blurred.first);
    await tester.pumpAndSettle();
    expect(blurred, findsNothing);

    // A fresh container starts hidden again.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pumpWidget(host(const FinanceHubPage(), settings: hidden));
    await settle(tester);
    expect(blurred, findsWidgets);
    expect(tester.takeException(), isNull);
  });
}

Uint8List _png() {
  final image = img.Image(width: 60, height: 90, numChannels: 3);
  img.fill(image, color: img.ColorRgb8(250, 250, 245));
  return Uint8List.fromList(img.encodePng(image));
}

class _FakeReader implements ReceiptTextReader {
  _FakeReader(this.text);

  final String text;

  @override
  Future<ReceiptOcrResult?> read(File image) async => ReceiptOcrResult(text: text, confidence: 0.9);
}

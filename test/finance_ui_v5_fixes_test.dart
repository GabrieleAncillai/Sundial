import 'dart:ffi' show DynamicLibrary;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/features/finance/widgets/record_payment_sheet.dart';
import 'package:sundial/features/finance/widgets/transaction_editor_sheet.dart';
import 'package:sundial/models/app_settings.dart';
import 'package:sundial/models/finance.dart';
import 'package:sundial/models/finance_recurring.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial/services/finance_repository.dart';
import 'package:sundial/services/fx_rate_service.dart';
import 'package:sundial/state/providers.dart';
import 'package:sundial/state/settings_controller.dart';
import 'package:sundial/theme/app_theme.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:sqlite3/open.dart';

class _FakeFxClient implements FxRateClient {
  final Map<String, FxQuote> quotes = {};
  final List<String> requests = [];
  Object? failWith;

  @override
  Future<FxQuote?> latest(String base, String quote, {LocalDate? date}) async {
    requests.add('$base/$quote@${date?.iso ?? 'latest'}');
    if (failWith != null) throw failWith!;
    return quotes['$base/$quote@${date?.iso ?? 'latest'}'] ?? quotes['$base/$quote'];
  }
}

void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
    initializeTimeZones();
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late AppDatabase database;
  late FinanceRepository repository;
  late _FakeFxClient client;
  final now = DateTime.utc(2026, 12, 14, 12);
  final today = LocalDate(2026, 12, 14);

  const fxSettings = AppSettings(onlineEnabled: true, financeFxEnabled: true, financeDisplayCurrency: 'COP');

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'America/Bogota');
    repository = FinanceRepository(database);
    client = _FakeFxClient();
    await repository.ensureDefaults();
  });

  tearDown(() => database.close());

  Widget host(Widget child, {AppSettings settings = fxSettings}) => ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(database),
      deviceTimeZoneProvider.overrideWith(() => DeviceTimeZoneController(initial: 'America/Bogota')),
      nowProvider.overrideWithValue(now),
      initialSettingsProvider.overrideWithValue(settings),
      fxRateClientProvider.overrideWithValue(client),
    ],
    child: MaterialApp(
      theme: SundialTheme.light,
      locale: const Locale('en'),
      localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  );

  Widget sheetLauncher(Future<void> Function(BuildContext context) open) => Builder(
    builder: (context) => Center(
      child: TextButton(onPressed: () => open(context), child: const Text('open')),
    ),
  );

  Future<void> pumpTall(WidgetTester tester, Widget widget) async {
    tester.view.physicalSize = const Size(600, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(widget);
  }

  Future<void> tapAndWait(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(finder);
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
      }
    });
    await tester.pumpAndSettle();
  }

  Future<void> disposeTree(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  }

  Future<FinanceAccount> addAccount() async {
    final account = FinanceAccount(
      id: 'usd',
      name: 'USD wallet',
      kind: FinanceAccountKind.bank,
      currency: 'USD',
      openingBalanceMinor: 0,
      openingDate: LocalDate(2026, 12, 1),
      createdAt: now,
      updatedAt: now,
    );
    await repository.saveAccount(account);
    return account;
  }

  Future<({FinanceAccount account, FinanceRecurring template, FinanceOccurrence occurrence})>
  seedPayable() async {
    final account = await addAccount();
    final template = FinanceRecurring(
      id: 'rec',
      name: 'Internet Datalink',
      direction: FinanceDirection.expense,
      accountId: account.id,
      currency: account.currency,
      amountMode: FinanceAmountMode.fixed,
      fixedAmountMinor: 1000,
      schedule: FinanceSchedule(
        recurrence: RecurrenceRule(frequency: RecurrenceFrequency.monthly, monthDay: 14),
        anchor: today,
        window: const FinanceWindow.daysAfter(5),
      ),
      posting: FinancePosting.manual,
      startDate: today,
      createdAt: now,
      updatedAt: now,
    );
    await repository.saveRecurring(template);
    await repository.generateOccurrences(from: today, to: today);
    final occurrence = (await repository.readOccurrences()).singleWhere(
      (item) => item.status == FinanceOccurrenceStatus.upcoming,
    );
    return (account: account, template: template, occurrence: occurrence);
  }

  testWidgets('a new manual transaction saves the resolved FX snapshot', (tester) async {
    final account = await addAccount();
    client.quotes['USD/COP'] = FxQuote(base: 'USD', quote: 'COP', date: today, rateText: '3507.56');

    await pumpTall(
      tester,
      host(
        sheetLauncher((context) async {
          await showTransactionEditor(context, account: account);
        }),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const ValueKey('financeTransactionAmount')), '1');
    await tester.pump();
    await tapAndWait(tester, find.text('Save transaction'));

    final saved = (await repository.readTransactions()).single;
    expect(saved.amountMinor, 100);
    final fx = saved.fx;
    expect(fx, isNotNull);
    expect(fx!.rateText, '3507.56');
    expect(fx.rateDate, today);
    expect(fx.source, 'frankfurter');
    expect(fx.displayCurrency, 'COP');
    expect(fx.convertedMinor, 3508);
    expect(client.requests, isNotEmpty);
    expect(tester.takeException(), isNull);

    await disposeTree(tester);
  });

  testWidgets('editing the amount recomputes from the saved rate, not the rounded ratio', (tester) async {
    final account = await addAccount();
    await repository.saveTransaction(
      FinanceTransaction(
        id: 'tx',
        accountId: account.id,
        date: today,
        direction: FinanceDirection.expense,
        amountMinor: 100,
        currency: 'USD',
        fx: FxSnapshot(
          rateText: '3507.56',
          rateDate: today,
          source: 'frankfurter',
          convertedMinor: 3508,
          displayCurrency: 'COP',
        ),
        createdAt: now,
        updatedAt: now,
      ),
    );
    final existing = (await repository.readTransactions()).single;

    await pumpTall(
      tester,
      host(
        sheetLauncher((context) async {
          await showTransactionEditor(context, account: account, transaction: existing);
        }),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const ValueKey('financeTransactionAmount')), '2');
    await tester.pump();
    await tapAndWait(tester, find.text('Save transaction'));

    final saved = (await repository.readTransactions()).single;
    expect(saved.amountMinor, 200);
    expect(saved.fx, isNotNull);
    expect(saved.fx!.rateText, '3507.56');
    expect(saved.fx!.rateDate, today);
    expect(saved.fx!.source, 'frankfurter');
    expect(saved.fx!.displayCurrency, 'COP');
    expect(saved.fx!.convertedMinor, 7015);
    expect(client.requests, isEmpty);
    expect(tester.takeException(), isNull);

    await disposeTree(tester);
  });

  testWidgets('a failed rate lookup never blocks saving a manual transaction', (tester) async {
    final account = await addAccount();
    client.failWith = const FxNetworkException('offline');

    await pumpTall(
      tester,
      host(
        sheetLauncher((context) async {
          await showTransactionEditor(context, account: account);
        }),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const ValueKey('financeTransactionAmount')), '5');
    await tester.pump();
    await tapAndWait(tester, find.text('Save transaction'));

    final saved = (await repository.readTransactions()).single;
    expect(saved.amountMinor, 500);
    expect(saved.fx, isNull);
    expect(client.requests, isNotEmpty);
    expect(tester.takeException(), isNull);

    await disposeTree(tester);
  });

  testWidgets('recording a payment snapshots the FX rate when rates are on', (tester) async {
    final seeded = await seedPayable();
    client.quotes['USD/COP'] = FxQuote(base: 'USD', quote: 'COP', date: today, rateText: '3507.56');

    await pumpTall(
      tester,
      host(
        sheetLauncher((context) async {
          await showRecordPaymentSheet(context, occurrence: seeded.occurrence, template: seeded.template);
        }),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tapAndWait(tester, find.byKey(const ValueKey('financeRecordPaymentConfirm')));

    final saved = (await repository.readTransactions()).single;
    expect(saved.amountMinor, 1000);
    final fx = saved.fx;
    expect(fx, isNotNull);
    expect(fx!.rateText, '3507.56');
    expect(fx.rateDate, today);
    expect(fx.source, 'frankfurter');
    expect(fx.displayCurrency, 'COP');
    expect(fx.convertedMinor, 35076);
    expect(client.requests, isNotEmpty);
    expect(tester.takeException(), isNull);

    await disposeTree(tester);
  });

  testWidgets('recording a payment records no snapshot when exchange rates are off', (tester) async {
    final seeded = await seedPayable();

    await pumpTall(
      tester,
      host(
        sheetLauncher((context) async {
          await showRecordPaymentSheet(context, occurrence: seeded.occurrence, template: seeded.template);
        }),
        settings: const AppSettings(
          onlineEnabled: true,
          financeFxEnabled: false,
          financeDisplayCurrency: 'COP',
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tapAndWait(tester, find.byKey(const ValueKey('financeRecordPaymentConfirm')));

    final saved = (await repository.readTransactions()).single;
    expect(saved.amountMinor, 1000);
    expect(saved.fx, isNull);
    expect(client.requests, isEmpty);
    expect(tester.takeException(), isNull);

    await disposeTree(tester);
  });

  testWidgets('a failed rate lookup still records the payment without a snapshot', (tester) async {
    final seeded = await seedPayable();
    client.failWith = const FxNetworkException('offline');

    await pumpTall(
      tester,
      host(
        sheetLauncher((context) async {
          await showRecordPaymentSheet(context, occurrence: seeded.occurrence, template: seeded.template);
        }),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tapAndWait(tester, find.byKey(const ValueKey('financeRecordPaymentConfirm')));

    final saved = (await repository.readTransactions()).single;
    expect(saved.amountMinor, 1000);
    expect(saved.fx, isNull);
    expect(client.requests, isNotEmpty);
    final occurrence = (await repository.readOccurrences()).single;
    expect(occurrence.status, FinanceOccurrenceStatus.paid);
    expect(tester.takeException(), isNull);

    await disposeTree(tester);
  });
}

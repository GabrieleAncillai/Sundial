import 'dart:ffi' show DynamicLibrary;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/features/finance/pages/finance_hub_page.dart';
import 'package:sundial/features/finance/pages/finance_recurring_page.dart';
import 'package:sundial/models/app_settings.dart';
import 'package:sundial/models/finance.dart';
import 'package:sundial/models/finance_recurring.dart';
import 'package:sundial/screens/today_screen.dart';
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
  final today = LocalDate(2026, 12, 14);

  setUp(() {
    database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'America/Bogota');
    repository = FinanceRepository(database);
  });

  tearDown(() => database.close());

  Future<void> seedAccount() async {
    await repository.ensureDefaults();
    await repository.saveAccount(
      FinanceAccount(
        id: 'acc',
        name: 'Banco Atlántida',
        kind: FinanceAccountKind.bank,
        currency: 'COP',
        openingBalanceMinor: 100000000,
        openingDate: LocalDate(2026, 12, 1),
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  FinanceRecurring recurring({
    String id = 'rec',
    String name = 'Condominio Oasis 6-III',
    FinanceAmountMode amountMode = FinanceAmountMode.fixed,
    int? fixedAmountMinor = 30000000,
    FinancePosting posting = FinancePosting.manual,
    LocalDate? anchor,
    int monthDay = 1,
    FinanceWindow window = const FinanceWindow.dayOfMonth(11),
    bool active = true,
  }) {
    final start = anchor ?? LocalDate(2026, 12, 1);
    return FinanceRecurring(
      id: id,
      name: name,
      direction: FinanceDirection.expense,
      accountId: 'acc',
      currency: 'COP',
      amountMode: amountMode,
      fixedAmountMinor: fixedAmountMinor,
      payee: 'Administración',
      schedule: FinanceSchedule(
        recurrence: RecurrenceRule(frequency: RecurrenceFrequency.monthly, monthDay: monthDay),
        anchor: start,
        window: window,
      ),
      posting: posting,
      startDate: start,
      active: active,
      createdAt: now,
      updatedAt: now,
    );
  }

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

  testWidgets('recurring page shows a template with its window and posting chip', (tester) async {
    await seedAccount();
    await repository.saveRecurring(recurring());

    await tester.pumpWidget(host(const FinanceRecurringPage()));
    await tester.pumpAndSettle();

    expect(find.text('Recurring'), findsOneWidget);
    expect(find.text('Condominio Oasis 6-III'), findsOneWidget);
    expect(find.text('Monthly · day 1 · window 1 → 11'), findsOneWidget);
    expect(find.text('COP 30,000,000'), findsOneWidget);
    expect(find.text('Manual'), findsOneWidget);
    expect(find.textContaining('Next:'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await settleAndDispose(tester);
  });

  testWidgets('editor disables Auto for a variable amount and saves a fixed monthly template', (
    tester,
  ) async {
    await seedAccount();
    await tester.pumpWidget(host(const FinanceRecurringPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Add recurring payment'));
    await tester.pumpAndSettle();
    expect(find.text('New recurring payment'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('financeRecurringName')), 'Internet Datalink');
    await tester.ensureVisible(find.text('Variable'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Variable'));
    await tester.pumpAndSettle();
    expect(find.text('Auto needs a fixed amount; this template asks you for the number.'), findsOneWidget);

    // Tapping the disabled Auto option must not change the posting mode.
    await tester.ensureVisible(find.text('Auto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Auto'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Fixed'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fixed'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('financeRecurringFixedAmount')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('financeRecurringFixedAmount')), '189900');
    await tester.ensureVisible(find.byKey(const ValueKey('financeMonthDayField')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('financeMonthDayField')), '1');
    await tester.ensureVisible(find.text('By day of month'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('By day of month'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('financePayByDayField')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('financePayByDayField')), '11');
    await tester.pumpAndSettle();

    expect(find.textContaining('Next:'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const ValueKey('financeSaveRecurringButton')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('financeSaveRecurringButton')));
    await tester.pumpAndSettle();

    final saved = await repository.readRecurring();
    expect(saved, hasLength(1));
    expect(saved.single.name, 'Internet Datalink');
    expect(saved.single.amountMode, FinanceAmountMode.fixed);
    expect(saved.single.fixedAmountMinor, 189900);
    expect(saved.single.posting, FinancePosting.manual);
    expect(saved.single.schedule.recurrence.frequency, RecurrenceFrequency.monthly);
    expect(saved.single.schedule.recurrence.monthDay, 1);
    expect(saved.single.schedule.window.mode, FinanceWindowMode.dayOfMonth);
    expect(saved.single.schedule.window.payByDay, 11);
    expect(tester.takeException(), isNull);

    await settleAndDispose(tester);
  });

  testWidgets('recording a payment from Coming up posts the transaction and marks the occurrence paid', (
    tester,
  ) async {
    await seedAccount();
    await repository.saveRecurring(
      recurring(
        name: 'Internet Datalink',
        anchor: today,
        monthDay: 14,
        window: const FinanceWindow.daysAfter(5),
      ),
    );
    await repository.generateOccurrences(from: today, to: today);

    await tester.pumpWidget(host(const FinanceHubPage()));
    await tester.pumpAndSettle();

    expect(find.text('COMING UP'), findsOneWidget);
    expect(find.text('Internet Datalink'), findsWidgets);
    expect(find.text('Dec 14 → Dec 18'), findsOneWidget);
    expect(find.text('COP 30,000,000'), findsWidgets);
    expect(find.text('Manual'), findsWidgets);

    await tester.ensureVisible(find.text('Internet Datalink').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Internet Datalink').first);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('financeRecordPaymentConfirm')), findsOneWidget);
    expect(find.text('Due Dec 14 · closes Dec 18'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('financePaymentAmount')), '1,284,000');
    await tester.ensureVisible(find.byKey(const ValueKey('financeRecordPaymentConfirm')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('financeRecordPaymentConfirm')));
    await tester.pumpAndSettle();

    final paidOccurrence = (await repository.readOccurrences()).singleWhere(
      (item) => item.dueDate == today && item.status == FinanceOccurrenceStatus.paid,
    );
    expect(paidOccurrence.amountMinor, 1284000);
    final transactions = await repository.readTransactions();
    expect(transactions, hasLength(1));
    expect(transactions.single.amountMinor, 1284000);
    expect(transactions.single.date, today);
    expect(transactions.single.recurringId, 'rec');
    expect(tester.takeException(), isNull);

    await settleAndDispose(tester);
  });

  testWidgets('Today lists a due obligation and Mark paid completes it', (tester) async {
    await seedAccount();
    await database.seedDefaults();
    await repository.saveRecurring(
      recurring(
        name: 'Condominio Oasis 6-III',
        anchor: today,
        monthDay: 14,
        window: const FinanceWindow.daysAfter(5),
      ),
    );
    await repository.generateOccurrences(from: today, to: today);

    await tester.pumpWidget(host(const TodayScreen()));
    await tester.pumpAndSettle();

    expect(find.text('FINANCE'), findsOneWidget);
    expect(find.text('Condominio Oasis 6-III'), findsOneWidget);
    expect(find.text('closes Dec 18'), findsOneWidget);
    expect(find.text('COP 30,000,000'), findsOneWidget);
    expect(find.text('Mark paid'), findsOneWidget);

    await tester.ensureVisible(find.text('Mark paid'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark paid'));
    await tester.pumpAndSettle();
    expect(find.text('Due Dec 14 · closes Dec 18'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('financeRecordPaymentConfirm')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('financeRecordPaymentConfirm')));
    await tester.pumpAndSettle();

    final paidOccurrence = (await repository.readOccurrences()).singleWhere(
      (item) => item.dueDate == today && item.status == FinanceOccurrenceStatus.paid,
    );
    expect(paidOccurrence.amountMinor, 30000000);
    expect((await repository.readTransactions()).single.amountMinor, 30000000);
    expect(find.text('Mark paid'), findsNothing);
    expect(tester.takeException(), isNull);

    await settleAndDispose(tester);
  });

  testWidgets('editing only the name preserves a weekly Mon+Fri rule', (tester) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await seedAccount();
    final anchor = LocalDate(2026, 12, 7);
    final base = recurring(anchor: anchor).copyWith(
      schedule: FinanceSchedule(
        recurrence: const RecurrenceRule(frequency: RecurrenceFrequency.weekly, weekdays: {1, 5}),
        anchor: anchor,
        window: const FinanceWindow.dayOfMonth(11),
      ),
      startDate: anchor,
    );
    await repository.saveRecurring(base);

    await tester.pumpWidget(host(const FinanceRecurringPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Condominio Oasis 6-III'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('financeRecurringName')), 'Condominio Renombrado');
    final save = find.byKey(const ValueKey('financeSaveRecurringButton'));
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();

    final saved = (await repository.readRecurring()).single;
    expect(saved.name, 'Condominio Renombrado');
    expect(saved.schedule.recurrence.frequency, RecurrenceFrequency.weekly);
    expect(saved.schedule.recurrence.weekdays, {1, 5});
    expect(tester.takeException(), isNull);

    await settleAndDispose(tester);
  });

  testWidgets('editing only the name preserves daily and yearly rules', (tester) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await seedAccount();
    final anchor = LocalDate(2026, 12, 1);
    await repository.saveRecurring(
      recurring(id: 'daily', name: 'Daily bill', anchor: anchor).copyWith(
        schedule: FinanceSchedule(
          recurrence: const RecurrenceRule(frequency: RecurrenceFrequency.daily, interval: 2),
          anchor: anchor,
          window: const FinanceWindow.none(),
        ),
        startDate: anchor,
      ),
    );
    await repository.saveRecurring(
      recurring(id: 'yearly', name: 'Yearly bill', anchor: anchor).copyWith(
        schedule: FinanceSchedule(
          recurrence: RecurrenceRule(
            frequency: RecurrenceFrequency.yearly,
            monthDay: -1,
            skipDates: {LocalDate(2027, 12, 31)},
          ),
          anchor: anchor,
          window: const FinanceWindow.none(),
        ),
        startDate: anchor,
      ),
    );

    await tester.pumpWidget(host(const FinanceRecurringPage()));
    await tester.pumpAndSettle();

    Future<void> rename(String oldName, String newName) async {
      await tester.tap(find.text(oldName));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('financeRecurringName')), newName);
      final save = find.byKey(const ValueKey('financeSaveRecurringButton'));
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pumpAndSettle();
    }

    await rename('Daily bill', 'Daily bill renamed');
    await rename('Yearly bill', 'Yearly bill renamed');

    final templates = await repository.readRecurring();
    final daily = templates.singleWhere((template) => template.id == 'daily');
    expect(daily.name, 'Daily bill renamed');
    expect(daily.schedule.recurrence.frequency, RecurrenceFrequency.daily);
    expect(daily.schedule.recurrence.interval, 2);
    final yearly = templates.singleWhere((template) => template.id == 'yearly');
    expect(yearly.name, 'Yearly bill renamed');
    expect(yearly.schedule.recurrence.frequency, RecurrenceFrequency.yearly);
    expect(yearly.schedule.recurrence.monthDay, -1);
    expect(yearly.schedule.recurrence.skipDates, {LocalDate(2027, 12, 31)});
    expect(tester.takeException(), isNull);

    await settleAndDispose(tester);
  });

  testWidgets('pausing and deleting a template updates the list and removes upcoming occurrences', (
    tester,
  ) async {
    await seedAccount();
    await repository.saveRecurring(recurring());
    await repository.generateOccurrences(from: LocalDate(2026, 12, 1), to: LocalDate(2027, 1, 31));
    expect(await repository.readOccurrences(), hasLength(2));

    await tester.pumpWidget(host(const FinanceRecurringPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('More actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pause'));
    await tester.pumpAndSettle();
    expect((await repository.readRecurring(includeInactive: true)).single.active, isFalse);
    expect(find.text('Paused'), findsOneWidget);

    await tester.tap(find.byTooltip('More actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Resume'));
    await tester.pumpAndSettle();
    expect((await repository.readRecurring(includeInactive: true)).single.active, isTrue);

    await tester.tap(find.byTooltip('More actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete template'));
    await tester.pumpAndSettle();
    expect(find.text('Delete Condominio Oasis 6-III?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(await repository.readRecurring(includeInactive: true), isEmpty);
    final remaining = await database
        .customSelect('SELECT COUNT(*) AS c FROM finance_occurrence_records')
        .getSingle();
    expect(remaining.read<int>('c'), 0);
    expect(find.text('No recurring payments yet.'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await settleAndDispose(tester);
  });
}

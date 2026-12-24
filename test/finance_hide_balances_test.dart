import 'dart:ffi' show DynamicLibrary;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/features/finance/pages/finance_hub_page.dart';
import 'package:sundial/features/finance/widgets/sensitive_amount.dart';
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

  Widget host(Widget child, {bool hide = false}) => ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(database),
      deviceTimeZoneProvider.overrideWith(() => DeviceTimeZoneController(initial: 'America/Bogota')),
      nowProvider.overrideWithValue(now),
      initialSettingsProvider.overrideWithValue(AppSettings(financeHideBalances: hide)),
    ],
    child: MaterialApp(
      theme: SundialTheme.light,
      locale: const Locale('en'),
      localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: Center(child: child)),
    ),
  );

  Future<void> seedAccount({int openingBalanceMinor = 0}) async {
    await repository.ensureDefaults();
    await repository.saveAccount(
      FinanceAccount(
        id: 'acc',
        name: 'Banco Atlántida',
        kind: FinanceAccountKind.bank,
        currency: 'COP',
        openingBalanceMinor: openingBalanceMinor,
        openingDate: LocalDate(2026, 12, 1),
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  FinanceRecurring recurring({
    String name = 'Condominio Oasis 6-III',
    FinanceAmountMode amountMode = FinanceAmountMode.fixed,
    int? fixedAmountMinor = 30000000,
    LocalDate? anchor,
  }) {
    final start = anchor ?? today;
    return FinanceRecurring(
      id: 'rec',
      name: name,
      direction: FinanceDirection.expense,
      accountId: 'acc',
      currency: 'COP',
      amountMode: amountMode,
      fixedAmountMinor: fixedAmountMinor,
      schedule: FinanceSchedule(
        recurrence: RecurrenceRule(frequency: RecurrenceFrequency.monthly, monthDay: start.day),
        anchor: start,
        window: const FinanceWindow.daysAfter(5),
      ),
      posting: FinancePosting.manual,
      startDate: start,
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(() async {
      for (var i = 0; i < 10; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pumpAndSettle();
  }

  Future<void> pumpTall(WidgetTester tester, Widget widget) async {
    tester.view.physicalSize = const Size(600, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(widget);
    await settle(tester);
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

  Future<void> disposeTree(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('amounts stay plain text while hide balances is off', (tester) async {
    await tester.pumpWidget(host(const FinanceAmountText('USD 2,400.53')));
    expect(find.text('USD 2,400.53'), findsOneWidget);
    expect(find.byType(ImageFiltered), findsNothing);
  });

  testWidgets('hide balances blurs the amount until it is tapped', (tester) async {
    await tester.pumpWidget(host(const FinanceAmountText('USD 2,400.53'), hide: true));
    await tester.pumpAndSettle();

    expect(find.byType(ImageFiltered), findsOneWidget);
    expect(find.bySemanticsLabel('Tap to reveal'), findsOneWidget);

    await tester.tap(find.byType(FinanceAmountText));
    await tester.pumpAndSettle();

    expect(find.byType(ImageFiltered), findsNothing);
    expect(find.text('USD 2,400.53'), findsOneWidget);
  });

  testWidgets('a revealed session does not persist across containers', (tester) async {
    await tester.pumpWidget(host(const FinanceAmountText('USD 10.00'), hide: true));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FinanceAmountText));
    await tester.pumpAndSettle();
    expect(find.byType(ImageFiltered), findsNothing);

    // A fresh provider container (a relaunch) starts hidden again.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(host(const FinanceAmountText('USD 10.00'), hide: true));
    await tester.pumpAndSettle();
    expect(find.byType(ImageFiltered), findsOneWidget);
  });

  testWidgets('hide balances blurs the Coming up occurrence amount', (tester) async {
    await seedAccount(openingBalanceMinor: 100000000);
    await repository.saveRecurring(recurring());
    await repository.generateOccurrences(from: today, to: today);

    await pumpTall(tester, host(const FinanceHubPage(), hide: true));

    final amount = find.text('COP 30,000,000');
    expect(amount, findsWidgets);
    expect(find.ancestor(of: amount.first, matching: find.byType(ImageFiltered)), findsOneWidget);
    expect(tester.takeException(), isNull);

    await disposeTree(tester);
  });

  testWidgets('hide balances blurs the Today obligation amount', (tester) async {
    await seedAccount(openingBalanceMinor: 100000000);
    await database.seedDefaults();
    await repository.saveRecurring(recurring());
    await repository.generateOccurrences(from: today, to: today);

    await pumpTall(tester, host(const TodayScreen(), hide: true));

    final amount = find.text('COP 30,000,000');
    expect(amount, findsOneWidget);
    expect(find.ancestor(of: amount, matching: find.byType(ImageFiltered)), findsOneWidget);
    expect(tester.takeException(), isNull);

    await disposeTree(tester);
  });

  testWidgets('hide balances omits the Last paid hint in the record payment sheet', (tester) async {
    await seedAccount(openingBalanceMinor: 100000000);
    final anchor = LocalDate(2026, 11, 1);
    await repository.saveRecurring(
      recurring(
        name: 'Internet Datalink',
        amountMode: FinanceAmountMode.variable,
        fixedAmountMinor: null,
        anchor: anchor,
      ),
    );
    await repository.generateOccurrences(from: anchor, to: today);
    final previous = (await repository.readOccurrences()).firstWhere((item) => item.dueDate == anchor);
    await repository.payOccurrence(
      occurrenceId: previous.id,
      amountMinor: 123400,
      paidOn: LocalDate(2026, 11, 2),
    );

    await pumpTall(tester, host(const FinanceHubPage(), hide: true));
    await tapAndSettle(tester, find.text('Internet Datalink').first);

    expect(find.text('Record payment'), findsWidgets);
    expect(find.textContaining('Last paid'), findsNothing);
    expect(find.textContaining('123,400'), findsNothing);
    expect(tester.takeException(), isNull);

    await disposeTree(tester);
  });

  testWidgets('Last paid hint stays visible when hide balances is off', (tester) async {
    await seedAccount(openingBalanceMinor: 100000000);
    final anchor = LocalDate(2026, 11, 1);
    await repository.saveRecurring(
      recurring(
        name: 'Internet Datalink',
        amountMode: FinanceAmountMode.variable,
        fixedAmountMinor: null,
        anchor: anchor,
      ),
    );
    await repository.generateOccurrences(from: anchor, to: today);
    final previous = (await repository.readOccurrences()).firstWhere((item) => item.dueDate == anchor);
    await repository.payOccurrence(
      occurrenceId: previous.id,
      amountMinor: 123400,
      paidOn: LocalDate(2026, 11, 2),
    );

    await pumpTall(tester, host(const FinanceHubPage()));
    await tapAndSettle(tester, find.text('Internet Datalink').first);

    expect(find.textContaining('Last paid: COP 123,400'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await disposeTree(tester);
  });
}

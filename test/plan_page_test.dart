import 'dart:ffi' show DynamicLibrary;

import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/features/plan/pages/plan_page.dart';
import 'package:sundial/models/app_settings.dart';
import 'package:sundial/screens/entry_editor.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial/state/providers.dart';
import 'package:sundial/state/settings_controller.dart';
import 'package:sundial/theme/app_theme.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:sqlite3/open.dart';

void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
    initializeTimeZones();
  });

  Future<AppDatabase> seededDatabase() async {
    final database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    await database.seedDefaults();
    return database;
  }

  Widget planHost(AppDatabase database, DateTime Function() clock) => ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(database),
      deviceTimeZoneProvider.overrideWith(() => DeviceTimeZoneController(initial: 'Europe/Madrid')),
      nowProvider.overrideWith((ref) => clock()),
      initialSettingsProvider.overrideWithValue(const AppSettings()),
    ],
    child: MaterialApp(
      theme: SundialTheme.light,
      locale: const Locale('en'),
      localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
      supportedLocales: AppLocalizations.supportedLocales,
      home: const Scaffold(body: PlanPage()),
    ),
  );

  test('moving a recurring occurrence keeps its override duration', () {
    final entry = Entry(
      id: 'series',
      spaceId: 'personal',
      title: 'Series',
      date: LocalDate.parse('2026-11-09'),
      startMinute: 9 * 60,
      endMinute: 10 * 60,
      timeZone: 'Europe/Madrid',
      recurrence: const RecurrenceRule(frequency: RecurrenceFrequency.daily),
      createdAt: DateTime.utc(2026, 11, 1),
      updatedAt: DateTime.utc(2026, 11, 1),
    );
    const previous = RecurrenceOverride(
      date: LocalDate(2026, 11, 10),
      startMinute: 11 * 60,
      endMinute: 13 * 60,
    );

    expect(
      movedEndMinute(series: entry, previous: previous, start: 12 * 60, end: 14 * 60),
      14 * 60,
      reason: 'the custom two-hour occurrence must keep two hours',
    );
    expect(
      movedEndMinute(series: entry, start: 12 * 60, end: 13 * 60),
      13 * 60,
      reason: 'a series without an override keeps its template duration',
    );
    const clockIn = RecurrenceOverride(date: LocalDate(2026, 11, 11), startMinute: 11 * 60);
    expect(movedEndMinute(series: entry, previous: clockIn, start: 12 * 60, end: 13 * 60), isNull);
  });

  test('an all-day task dated today is in both open and range queries', () async {
    final db = await seededDatabase();
    addTearDown(db.close);
    final today = LocalDate.parse('2026-11-15');
    final now = DateTime.utc(2026, 11, 15, 10);

    await db.saveEntry(
      Entry(
        id: 'anytime',
        spaceId: 'home',
        title: 'Anytime home task',
        date: today,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await db.saveEntry(
      Entry(
        id: 'timed',
        spaceId: 'home',
        title: 'Timed home task',
        date: today,
        startMinute: 9 * 60,
        endMinute: 10 * 60,
        timeZone: 'Europe/Madrid',
        createdAt: now,
        updatedAt: now,
      ),
    );
    await db.saveEntry(
      Entry(
        id: 'overdue',
        spaceId: 'home',
        title: 'Overdue home task',
        date: today.addDays(-3),
        createdAt: now,
        updatedAt: now,
      ),
    );

    final open = await db.watchOpenEntries(today).first;
    final range = await db.loadEntriesBetween(today, today, 'Europe/Madrid');

    expect(open.map((entry) => entry.id), containsAll(['anytime', 'timed', 'overdue']));
    expect(range.map((occurrence) => occurrence.entry.id), containsAll(['anytime', 'timed']));
    expect(range.map((occurrence) => occurrence.entry.id), isNot(contains('overdue')));
  });

  testWidgets('the plan shows an all-day home task dated today', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final database = await seededDatabase();
    addTearDown(database.close);
    final now = DateTime.utc(2026, 11, 15, 12);
    await database.saveEntry(
      Entry(
        id: 'home-task',
        spaceId: 'home',
        title: 'Sort the garage',
        date: LocalDate.parse('2026-11-15'),
        createdAt: now,
        updatedAt: now,
      ),
    );
    await database.saveEntry(
      Entry(
        id: 'home-recurring',
        spaceId: 'home',
        title: 'Water the plants',
        date: LocalDate.parse('2026-11-09'),
        recurrence: const RecurrenceRule(frequency: RecurrenceFrequency.weekly),
        createdAt: now,
        updatedAt: now,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(database),
          deviceTimeZoneProvider.overrideWith(() => DeviceTimeZoneController(initial: 'Europe/Madrid')),
          nowProvider.overrideWithValue(now),
          initialSettingsProvider.overrideWithValue(const AppSettings()),
        ],
        child: MaterialApp(
          theme: SundialTheme.light,
          locale: const Locale('en'),
          localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: PlanPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final todayCell = find.byKey(const ValueKey('month-day-2026-11-15'));
    expect(todayCell, findsOneWidget);
    expect(find.descendant(of: todayCell, matching: find.text('Sort the garage')), findsOneWidget);
    // A weekly series anchored on Mon Nov 9 does not occur on Sun Nov 15.
    expect(find.descendant(of: todayCell, matching: find.text('Water the plants')), findsNothing);

    // The expanded month folds into the selected-day timeline on a phone.
    await tester.tap(find.text('Day'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('plan-month')), findsNothing);
    expect(find.byKey(const ValueKey('plan-day')), findsOneWidget);
    expect(find.text('Sort the garage'), findsOneWidget);

    // The collapsed phone keeps the selected week above the day lane.
    expect(find.byKey(const ValueKey('plan-week-day-2026-11-09')), findsOneWidget);
    expect(find.byKey(const ValueKey('plan-week-day-2026-11-15')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('plan-week-day-2026-11-11')));
    await tester.pumpAndSettle();
    expect(find.text('Wednesday · Nov 11'), findsOneWidget);

    // Stepping past the end of the week rolls the strip forward.
    await tester.tap(find.byKey(const ValueKey('plan-week-day-2026-11-15')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Next day'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('plan-week-day-2026-11-16')), findsOneWidget);
    expect(find.byKey(const ValueKey('plan-week-day-2026-11-09')), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a busy all-day day keeps the timeline and sinks a completed task', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final database = await seededDatabase();
    addTearDown(database.close);
    final now = DateTime.utc(2026, 11, 15, 12);
    for (var index = 0; index < 7; index++) {
      await database.saveEntry(
        Entry(
          id: 'busy-$index',
          spaceId: 'home',
          title: 'Long household task number $index for the selected day',
          date: LocalDate.parse('2026-11-15'),
          allDay: true,
          createdAt: now,
          updatedAt: now,
        ),
      );
    }
    await database.saveEntry(
      Entry(
        id: 'condo',
        spaceId: 'home',
        title: 'Pago de condominio',
        date: LocalDate.parse('2026-11-15'),
        allDay: true,
        recurrence: const RecurrenceRule(frequency: RecurrenceFrequency.monthly, monthDay: 15),
        createdAt: now,
        updatedAt: now,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(database),
          deviceTimeZoneProvider.overrideWith(() => DeviceTimeZoneController(initial: 'Europe/Madrid')),
          nowProvider.overrideWithValue(now),
          initialSettingsProvider.overrideWithValue(const AppSettings()),
        ],
        child: MaterialApp(
          theme: SundialTheme.light,
          locale: const Locale('en'),
          localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: PlanPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Day'));
    await tester.pumpAndSettle();

    // Several all-day items live in one compact row and must not squeeze the
    // hour lane.
    expect(find.byKey(const ValueKey('all-day-rail')), findsOneWidget);
    expect(find.byKey(const ValueKey('all-day-wheel')), findsNothing);
    expect(find.text('01 / 08'), findsNothing);
    expect(tester.getSize(find.byKey(const ValueKey('all-day-rail'))).height, lessThan(50));
    final timeline = tester.getRect(find.byKey(const ValueKey('day-timeline-scroll')));
    expect(timeline.height, greaterThan(200));

    await database.setOccurrenceCompleted('condo', LocalDate.parse('2026-11-15'), completed: true);
    await tester.pumpAndSettle();

    // The done chip sinks to the end of the row and keeps the check and strike.
    final lastOpen = tester.getRect(find.byKey(const ValueKey('day-all-day-busy-6@2026-11-15')));
    final doneChip = tester.getRect(find.byKey(const ValueKey('day-all-day-condo@2026-11-15')));
    expect(doneChip.left, greaterThan(lastOpen.left));
    final done = tester.widget<Text>(find.text('Pago de condominio'));
    expect(done.style?.decoration, TextDecoration.lineThrough);
    expect(find.byIcon(Icons.check), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the plan day rail opens the selected all-day entry', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final database = await seededDatabase();
    addTearDown(database.close);
    final now = DateTime.utc(2026, 11, 15, 12);
    await database.saveEntry(
      Entry(
        id: 'garage',
        spaceId: 'home',
        title: 'Sort the garage',
        date: LocalDate.parse('2026-11-15'),
        allDay: true,
        createdAt: now,
        updatedAt: now,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(database),
          deviceTimeZoneProvider.overrideWith(() => DeviceTimeZoneController(initial: 'Europe/Madrid')),
          nowProvider.overrideWithValue(now),
          initialSettingsProvider.overrideWithValue(const AppSettings()),
        ],
        child: MaterialApp(
          theme: SundialTheme.light,
          locale: const Locale('en'),
          localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: PlanPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Day'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sort the garage'));
    await tester.pumpAndSettle();
    expect(find.byType(EntryEditorSheet), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a wide plan fills the month surface and folds into the week grid', (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final database = await seededDatabase();
    addTearDown(database.close);
    final now = DateTime.utc(2026, 11, 15, 12);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(database),
          deviceTimeZoneProvider.overrideWith(() => DeviceTimeZoneController(initial: 'Europe/Madrid')),
          nowProvider.overrideWithValue(now),
          initialSettingsProvider.overrideWithValue(const AppSettings()),
        ],
        child: MaterialApp(
          theme: SundialTheme.light,
          locale: const Locale('en'),
          localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: PlanPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('plan-month')), findsOneWidget);
    // The month owns the content height instead of sitting in a small column.
    expect(tester.getSize(find.byKey(const ValueKey('month-day-2026-11-16'))).height, greaterThan(90));

    final fullHeight = tester.getSize(find.byKey(const ValueKey('plan-fold'))).height;
    await tester.tap(find.byKey(const ValueKey('month-day-2026-11-19')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Week'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 140));
    final foldedHeight = tester.getSize(find.byKey(const ValueKey('plan-fold'))).height;
    expect(foldedHeight, greaterThan(0));
    expect(foldedHeight, lessThan(fullHeight));

    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('plan-month')), findsNothing);
    expect(find.byKey(const ValueKey('plan-week')), findsOneWidget);
    expect(find.text('Nov 16 – Nov 22'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the plan opens the week view on the current week after midnight', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final database = await seededDatabase();
    addTearDown(database.close);
    // Sunday 13 December 2026, 23:30 in Madrid (UTC+1 in winter).
    var clock = DateTime.utc(2026, 12, 13, 22, 30);

    Future<void> advance(DateTime instant) async {
      clock = instant;
      ProviderScope.containerOf(tester.element(find.byType(PlanPage)), listen: false).invalidate(nowProvider);
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(planHost(database, () => clock));
    await tester.pumpAndSettle();
    expect(find.text('December 2026'), findsOneWidget);

    // Monday 14 December, 00:30 in Madrid. The Plan tab has been mounted since
    // yesterday, as it is inside the shell's IndexedStack.
    await advance(DateTime.utc(2026, 12, 13, 23, 30));

    await tester.tap(find.text('Week'));
    await tester.pumpAndSettle();
    expect(
      find.text('Dec 14 – Dec 20'),
      findsOneWidget,
      reason: 'Week must open on the week that contains today',
    );

    await tester.tap(find.text('Day'));
    await tester.pumpAndSettle();
    expect(find.text('Monday · Dec 14'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('an open week rolls over to the new week at midnight', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final database = await seededDatabase();
    addTearDown(database.close);
    var clock = DateTime.utc(2026, 12, 13, 22, 30);

    Future<void> advance(DateTime instant) async {
      clock = instant;
      ProviderScope.containerOf(tester.element(find.byType(PlanPage)), listen: false).invalidate(nowProvider);
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(planHost(database, () => clock));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Week'));
    await tester.pumpAndSettle();
    expect(find.text('Dec 7 – Dec 13'), findsOneWidget);

    await advance(DateTime.utc(2026, 12, 13, 23, 30));
    expect(find.text('Dec 14 – Dec 20'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a navigated week stays put across midnight and Today re-anchors it', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final database = await seededDatabase();
    addTearDown(database.close);
    var clock = DateTime.utc(2026, 12, 13, 22, 30);

    Future<void> advance(DateTime instant) async {
      clock = instant;
      ProviderScope.containerOf(tester.element(find.byType(PlanPage)), listen: false).invalidate(nowProvider);
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(planHost(database, () => clock));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Week'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Previous week'));
    await tester.pumpAndSettle();
    expect(find.text('Nov 30 – Dec 6'), findsOneWidget);

    await advance(DateTime.utc(2026, 12, 13, 23, 30));
    expect(find.text('Nov 30 – Dec 6'), findsOneWidget, reason: 'a week the user navigated to must not jump');

    await tester.tap(find.byTooltip('Jump to today'));
    await tester.pumpAndSettle();
    expect(find.text('Dec 14 – Dec 20'), findsOneWidget);

    // Today re-anchors the plan, so the next week boundary is followed again.
    await advance(DateTime.utc(2026, 12, 20, 23, 30));
    expect(find.text('Dec 21 – Dec 27'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the month view follows the new month at midnight', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final database = await seededDatabase();
    addTearDown(database.close);
    // Thursday 31 December 2026, 23:30 in Madrid.
    var clock = DateTime.utc(2026, 12, 31, 22, 30);

    Future<void> advance(DateTime instant) async {
      clock = instant;
      ProviderScope.containerOf(tester.element(find.byType(PlanPage)), listen: false).invalidate(nowProvider);
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(planHost(database, () => clock));
    await tester.pumpAndSettle();
    expect(find.text('December 2026'), findsOneWidget);

    // Friday 1 January 2027, 00:30 in Madrid.
    await advance(DateTime.utc(2026, 12, 31, 23, 30));
    expect(find.text('January 2027'), findsOneWidget);

    await tester.tap(find.text('Day'));
    await tester.pumpAndSettle();
    expect(find.text('Friday · Jan 1'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('picking today again resumes following the current day', (tester) async {
    tester.view.physicalSize = const Size(700, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final database = await seededDatabase();
    addTearDown(database.close);
    var clock = DateTime.utc(2026, 12, 13, 22, 30);

    Future<void> advance(DateTime instant) async {
      clock = instant;
      ProviderScope.containerOf(tester.element(find.byType(PlanPage)), listen: false).invalidate(nowProvider);
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(planHost(database, () => clock));
    await tester.pumpAndSettle();

    // Picking another day pins the plan to it.
    await tester.tap(find.byKey(const ValueKey('month-day-2026-12-10')));
    await tester.pumpAndSettle();
    await advance(DateTime.utc(2026, 12, 13, 23, 30));
    await tester.tap(find.text('Day'));
    await tester.pumpAndSettle();
    expect(find.text('Thursday · Dec 10'), findsOneWidget);

    // Picking the new today on the grid re-anchors it to the rollover.
    await tester.tap(find.text('Month'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('month-day-2026-12-14')));
    await tester.pumpAndSettle();
    await advance(DateTime.utc(2026, 12, 14, 23, 30));
    await tester.tap(find.text('Day'));
    await tester.pumpAndSettle();
    expect(find.text('Tuesday · Dec 15'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}

import 'dart:ffi' show DynamicLibrary;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/features/plan/pages/plan_page.dart';
import 'package:sundial/features/plan/widgets/week_agenda.dart';
import 'package:sundial/features/spaces/pages/space_overview_page.dart';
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
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late AppDatabase database;
  final now = DateTime.utc(2026, 11, 15, 12);

  setUp(() {
    database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
  });

  tearDown(() => database.close());

  Widget host(Widget child) => ProviderScope(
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
      home: Scaffold(body: child),
    ),
  );

  testWidgets('the phone plan offers a scrollable week agenda', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await database.seedDefaults();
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

    await tester.pumpWidget(host(const PlanPage()));
    await tester.pumpAndSettle();

    expect(find.text('Month'), findsOneWidget);
    expect(find.text('Week'), findsOneWidget);
    expect(find.text('Day'), findsOneWidget);

    await tester.tap(find.text('Week'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('plan-month')), findsNothing);
    expect(find.byKey(const ValueKey('plan-week')), findsOneWidget);
    expect(find.byType(WeekAgenda), findsOneWidget);
    expect(find.text('Nov 9 – Nov 15'), findsOneWidget);
    expect(find.text('Sort the garage'), findsOneWidget);

    // The agenda opens on today (Sunday Nov 15) instead of the top of the week.
    final viewport = tester.getRect(
      find.descendant(of: find.byType(WeekAgenda), matching: find.byType(Scrollable)).first,
    );
    final todayCard = find.byKey(const ValueKey('week-agenda-2026-11-15'));
    expect(tester.getRect(todayCard).top, greaterThanOrEqualTo(viewport.top));
    expect(tester.getRect(todayCard).bottom, lessThanOrEqualTo(viewport.bottom + 0.5));

    // Leaving Week for Month and coming back reveals today again.
    await tester.drag(
      find.descendant(of: find.byType(WeekAgenda), matching: find.byType(Scrollable)),
      const Offset(0, 600),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Month'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Week'));
    await tester.pumpAndSettle();
    expect(tester.getRect(todayCard).top, greaterThanOrEqualTo(viewport.top));
    expect(tester.getRect(todayCard).bottom, lessThanOrEqualTo(viewport.bottom + 0.5));

    await tester.tap(find.byTooltip('Next week'));
    await tester.pumpAndSettle();
    expect(find.text('Nov 16 – Nov 22'), findsOneWidget);

    await tester.tap(find.text('Day'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('plan-day')), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the week agenda re-aligns after the week entries arrive', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final weekStart = LocalDate.parse('2026-11-09');
    final today = LocalDate.parse('2026-11-15');
    final entries = ValueNotifier<List<EntryOccurrence>>(const []);
    addTearDown(entries.dispose);

    EntryOccurrence allDay(String id, LocalDate date, String title) {
      final entry = Entry(
        id: id,
        spaceId: 'home',
        title: title,
        date: date,
        allDay: true,
        createdAt: now,
        updatedAt: now,
      );
      return EntryOccurrence(date: date, displayDate: date, entry: entry);
    }

    await tester.pumpWidget(
      host(
        ValueListenableBuilder<List<EntryOccurrence>>(
          valueListenable: entries,
          builder: (context, value, child) => WeekAgenda(
            start: weekStart,
            today: today,
            entries: value,
            shifts: const [],
            spaces: const [],
            contexts: const [],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // The first frame has no stream data, so every card is short. When the
    // week loads, Monday grows and used to push today out of view for good.
    entries.value = [
      for (var index = 0; index < 8; index++) allDay('monday-$index', weekStart, 'Monday task $index'),
      allDay('sunday', today, 'Sunday task'),
    ];
    await tester.pumpAndSettle();

    final viewport = tester.getRect(
      find.descendant(of: find.byType(WeekAgenda), matching: find.byType(Scrollable)).first,
    );
    final todayCard = find.byKey(const ValueKey('week-agenda-2026-11-15'));
    expect(tester.getRect(todayCard).top, greaterThanOrEqualTo(viewport.top - 0.5));
    expect(tester.getRect(todayCard).top, lessThan(viewport.top + 1.5));
  });

  testWidgets('a space page offers a task before its first context', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await database.seedDefaults();

    await tester.pumpWidget(host(const SpaceOverviewPage(spaceId: 'home')));
    await tester.pumpAndSettle();

    expect(find.text('No homes yet.'), findsOneWidget);
    expect(find.text('Add a task'), findsOneWidget);
    expect(find.text('Create the first one'), findsOneWidget);
    expect(
      find.text('Homes group house projects and tasks. Inventory and shopping work without one.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Add a task'));
    await tester.pumpAndSettle();
    expect(find.byType(EntryEditorSheet), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}

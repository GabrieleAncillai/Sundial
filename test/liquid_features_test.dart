import 'dart:ffi' show DynamicLibrary;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/core/glass/glass_spec.dart';
import 'package:sundial/core/glass/glass_surface.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/features/calendar/widgets/all_day_chip.dart';
import 'package:sundial/features/calendar/widgets/month_grid.dart';
import 'package:sundial/features/calendar/widgets/open_end_entry_block.dart';
import 'package:sundial/features/calendar/widgets/week_strip.dart';
import 'package:sundial/features/entries/widgets/task_card.dart';
import 'package:sundial/features/home_inventory/widgets/home_art.dart';
import 'package:sundial/features/journal/widgets/journal_entry_tile.dart';
import 'package:sundial/features/stats/pages/stats_page.dart';
import 'package:sundial/features/sync/sync_service.dart';
import 'package:sundial/features/sync/widgets/sync_presence_pill.dart';
import 'package:sundial/features/tags/widgets/tag_chip.dart';
import 'package:sundial/models/app_settings.dart';
import 'package:sundial/models/journal_entry.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial/state/providers.dart';
import 'package:sundial/state/settings_controller.dart';
import 'package:sundial/theme/app_colors.dart';
import 'package:sundial/theme/app_theme.dart';
import 'package:sundial/theme/sundial_style.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:sqlite3/open.dart';

void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
    initializeTimeZones();
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late AppDatabase database;
  final now = DateTime.utc(2026, 11, 9, 12);
  final today = LocalDate.parse('2026-11-09');

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    await database.seedDefaults();
  });

  tearDown(() => database.close());

  SundialColors palette(Brightness brightness) =>
      brightness == Brightness.dark ? SundialColors.liquidDark : SundialColors.liquidLight;

  SundialGlassSpec glassSpec(Brightness brightness) =>
      SundialGlassSpec.resolve(SundialGlassPreset.clear, brightness);

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Widget host(Widget child, Brightness brightness) => ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(database),
      deviceTimeZoneProvider.overrideWith(() => DeviceTimeZoneController(initial: 'Europe/Madrid')),
      nowProvider.overrideWithValue(now),
      initialSettingsProvider.overrideWithValue(const AppSettings()),
    ],
    child: MaterialApp(
      theme: SundialTheme.forStyle(SundialVisualStyle.liquid, brightness),
      locale: const Locale('en'),
      localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  );

  BoxDecoration decorationOf(WidgetTester tester, Finder finder) =>
      tester.widget<Container>(finder).decoration! as BoxDecoration;

  Color borderColor(BoxDecoration decoration) => ((decoration.border! as Border).top).color;

  EntryOccurrence occurrence(String spaceId, String title) {
    final entry = Entry(
      id: 'entry-$spaceId',
      spaceId: spaceId,
      title: title,
      date: today,
      allDay: true,
      createdAt: now,
      updatedAt: now,
    );
    return EntryOccurrence(date: today, displayDate: today, entry: entry);
  }

  for (final brightness in Brightness.values) {
    final name = brightness.name;
    final c = palette(brightness);

    testWidgets('calendar day cells and chips use liquid candy tints ($name)', (tester) async {
      phone(tester);
      final selected = LocalDate.parse('2026-11-15');
      final chip = occurrence('work', 'Dentist');
      await tester.pumpWidget(
        host(
          SingleChildScrollView(
            child: Column(
              children: [
                SizedBox(
                  width: 340,
                  child: MonthGrid(
                    month: LocalDate(2026, 11, 1),
                    selected: selected,
                    today: today,
                    weekStart: 1,
                    markers: const <int, Set<int>>{},
                    shiftColors: const <int, Set<int>>{},
                    onSelected: (_) {},
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: 340,
                  child: WeekStrip(
                    selected: selected,
                    today: today,
                    weekStart: 1,
                    markers: const <int, Set<int>>{},
                    shiftColors: const <int, Set<int>>{},
                    onSelected: (_) {},
                  ),
                ),
                const SizedBox(height: 8),
                AllDayChip(occurrence: chip, maxLines: null),
                const SizedBox(height: 8),
                OpenEndEntryBlock(title: 'Open block', color: c.forSpace('work')),
              ],
            ),
          ),
          brightness,
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      // Selected month day: solid accent fill with onAccent ink.
      final selectedDay = find.byKey(const ValueKey('calendar-day-2026-11-15'));
      final selectedDayContainer = tester
          .widgetList<Container>(find.descendant(of: selectedDay, matching: find.byType(Container)))
          .firstWhere(
            (container) =>
                container.decoration is BoxDecoration &&
                (container.decoration! as BoxDecoration).color != null,
          );
      final selectedDayDecoration = selectedDayContainer.decoration! as BoxDecoration;
      expect(selectedDayDecoration.color, c.accent);
      expect(selectedDayDecoration.gradient, isNull);
      final selectedLabel = tester.widget<Text>(find.descendant(of: selectedDay, matching: find.text('15')));
      expect(selectedLabel.style?.color, c.onAccent);

      // Today ring and day number are accent.
      final todayCell = find.byKey(const ValueKey('calendar-day-2026-11-09'));
      final todayLabel = tester.widget<Text>(find.descendant(of: todayCell, matching: find.text('9')));
      expect(todayLabel.style?.color, c.accent);
      final todayContainer = tester
          .widgetList<Container>(find.descendant(of: todayCell, matching: find.byType(Container)))
          .firstWhere(
            (container) =>
                container.decoration is BoxDecoration &&
                (container.decoration! as BoxDecoration).border != null,
          );
      expect(
        borderColor(todayContainer.decoration! as BoxDecoration).toARGB32(),
        c.accent.withValues(alpha: 0.85).toARGB32(),
      );

      // Week strip: selected day is accent fill with onAccent ink; today is a
      // ring on a glass pill.
      final selectedWeekDay = find.byKey(const ValueKey('week-day-2026-11-15'));
      final selectedWeekDecoration = decorationOf(
        tester,
        find.descendant(of: selectedWeekDay, matching: find.byType(Container)).first,
      );
      expect(selectedWeekDecoration.color, c.accent);
      expect(borderColor(selectedWeekDecoration), c.accent);
      final selectedWeekLabel = tester.widget<Text>(
        find.descendant(of: selectedWeekDay, matching: find.text('15')),
      );
      expect(selectedWeekLabel.style?.color, c.onAccent);

      final todayWeekDay = find.byKey(const ValueKey('week-day-2026-11-09'));
      final todayWeekDecoration = decorationOf(
        tester,
        find.descendant(of: todayWeekDay, matching: find.byType(Container)).first,
      );
      expect(todayWeekDecoration.color!.toARGB32(), glassSpec(brightness).wash.toARGB32());
      expect(borderColor(todayWeekDecoration).toARGB32(), c.accent.withValues(alpha: 0.85).toARGB32());

      // All-day chip and open-end block: 0.16 candy fill with a 1px tinted edge.
      final chipContainer = find
          .descendant(of: find.byType(AllDayChip), matching: find.byType(Container))
          .first;
      final chipDecoration = decorationOf(tester, chipContainer);
      expect(chipDecoration.color!.toARGB32(), c.work.withValues(alpha: 0.16).toARGB32());
      expect(borderColor(chipDecoration).toARGB32(), c.work.withValues(alpha: 0.42).toARGB32());

      final blockContainer = find
          .descendant(of: find.byType(OpenEndEntryBlock), matching: find.byType(Container))
          .first;
      final blockDecoration = decorationOf(tester, blockContainer);
      expect(blockDecoration.color!.toARGB32(), c.work.withValues(alpha: 0.16).toARGB32());
      expect(borderColor(blockDecoration).toARGB32(), c.work.withValues(alpha: 0.42).toARGB32());
      expect(blockDecoration.boxShadow, isNull);
    });

    testWidgets('TaskCard uses a glass panel and space candy tint ($name)', (tester) async {
      phone(tester);
      final entry = Entry(
        id: 'task',
        spaceId: 'personal',
        title: 'Call the dentist',
        date: today,
        allDay: true,
        createdAt: now,
        updatedAt: now,
      );
      await database.saveEntry(entry);
      await tester.pumpWidget(
        host(
          Padding(
            padding: const EdgeInsets.all(12),
            child: Align(
              alignment: Alignment.topCenter,
              child: TaskCard(entry: entry),
            ),
          ),
          brightness,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Call the dentist'), findsOneWidget);
      expect(find.byType(GlassSurface), findsOneWidget);

      final tinted = find.descendant(
        of: find.byType(TaskCard),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Container &&
              widget.decoration is BoxDecoration &&
              (widget.decoration! as BoxDecoration).borderRadius != null &&
              (widget.decoration! as BoxDecoration).border != null &&
              (widget.decoration! as BoxDecoration).color?.toARGB32() ==
                  c.forSpace('personal').withValues(alpha: 0.16).toARGB32(),
        ),
      );
      expect(tinted, findsOneWidget);
      final decoration = decorationOf(tester, tinted);
      expect(decoration.color!.toARGB32(), c.forSpace('personal').withValues(alpha: 0.16).toARGB32());
      expect(borderColor(decoration).toARGB32(), c.forSpace('personal').withValues(alpha: 0.42).toARGB32());

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('TagChip and journal tile use liquid glass tokens ($name)', (tester) async {
      phone(tester);
      const tag = Tag(id: 'health', name: 'Health', colorValue: 0xFF4A6FA5);
      final entry = JournalEntry(
        id: 'memory',
        date: today,
        text: 'Walked by the river',
        tagIds: const {'health'},
        createdAt: now,
        updatedAt: now,
      );
      await tester.pumpWidget(
        host(
          SingleChildScrollView(
            child: Column(
              children: [
                Wrap(
                  spacing: 8,
                  children: [
                    TagChip(tag: tag, selected: false, onTap: () {}),
                    TagChip(tag: tag, selected: true, onTap: () {}),
                  ],
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: JournalEntryTile(entry: entry, tags: const [tag]),
                ),
              ],
            ),
          ),
          brightness,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final chips = find.byType(TagChip);
      final plainChip = animatedDecoration(tester, chips.at(0));
      final selectedChip = animatedDecoration(tester, chips.at(1));
      expect(plainChip.color!.toARGB32(), glassSpec(brightness).wash.toARGB32());
      expect(borderColor(plainChip).toARGB32(), glassSpec(brightness).edge.toARGB32());
      expect(selectedChip.color!.toARGB32(), const Color(0xFF4A6FA5).withValues(alpha: 0.16).toARGB32());
      expect(
        borderColor(selectedChip).toARGB32(),
        const Color(0xFF4A6FA5).withValues(alpha: 0.85).toARGB32(),
      );

      expect(find.text('Walked by the river'), findsOneWidget);
      expect(find.byType(GlassSurface), findsOneWidget);
    });

    testWidgets('stats cards and home/sync pills use liquid tokens ($name)', (tester) async {
      phone(tester);
      await database.saveEntry(
        Entry(
          id: 'stats-task',
          spaceId: 'work',
          title: 'Ship the release',
          date: today,
          allDay: true,
          createdAt: now,
          updatedAt: now,
        ),
      );
      await tester.pumpWidget(host(const StatsPage(), brightness));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(GlassSurface), findsWidgets);

      await tester.pumpWidget(
        host(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: const [
              HomeArt(icon: 'inventory', size: 48),
              SizedBox(height: 8),
              SyncPresencePill(presence: PeerPresence.online),
            ],
          ),
          brightness,
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      final artDecoration = decorationOf(
        tester,
        find.descendant(of: find.byType(HomeArt), matching: find.byType(Container)).first,
      );
      expect(artDecoration.color!.toARGB32(), c.home.withValues(alpha: 0.16).toARGB32());
      expect(borderColor(artDecoration).toARGB32(), c.home.withValues(alpha: 0.42).toARGB32());
      expect(artDecoration.gradient, isNull);

      final pillDecoration = decorationOf(
        tester,
        find.descendant(of: find.byType(SyncPresencePill), matching: find.byType(Container)).first,
      );
      expect(pillDecoration.color!.toARGB32(), c.success.withValues(alpha: 0.16).toARGB32());
      expect(borderColor(pillDecoration).toARGB32(), c.success.withValues(alpha: 0.42).toARGB32());

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    });
  }
}

BoxDecoration animatedDecoration(WidgetTester tester, Finder chip) {
  final container = tester.widget<AnimatedContainer>(
    find.descendant(of: chip, matching: find.byType(AnimatedContainer)),
  );
  return container.decoration! as BoxDecoration;
}

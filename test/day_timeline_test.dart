import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/features/calendar/widgets/day_timeline.dart';
import 'package:sundial/models/app_settings.dart';
import 'package:sundial/state/providers.dart';
import 'package:sundial/state/settings_controller.dart';
import 'package:sundial/theme/app_theme.dart';
import 'package:sundial_core/sundial_core.dart';

void main() {
  setUpAll(initializeTimeZones);

  final day = LocalDate(2026, 11, 15);

  EntryOccurrence allDay(
    String id,
    String title, {
    bool completed = false,
    LocalDate? anchor,
    LocalDate? dueDate,
  }) {
    final entry = Entry(
      id: id,
      spaceId: 'home',
      title: title,
      date: day,
      dueDate: dueDate,
      allDay: true,
      status: completed ? EntryStatus.done : EntryStatus.open,
      createdAt: DateTime.utc(2026, 11, 1),
      updatedAt: DateTime.utc(2026, 11, 1),
    );
    return EntryOccurrence(date: anchor ?? day, displayDate: day, entry: entry, completed: completed);
  }

  ValueKey<String> chipKey(String id, {LocalDate? anchor}) =>
      ValueKey('day-all-day-$id@${(anchor ?? day).iso}');

  Widget host({
    required double height,
    required List<EntryOccurrence> entries,
    bool fill = true,
    ValueChanged<EntryOccurrence>? onOpen,
  }) {
    final timeline = DayTimeline(
      fill: fill,
      day: day,
      entries: entries,
      shifts: const [],
      spaces: const [],
      contexts: const [],
      onAdd: () {},
      onOpenEntry: onOpen,
    );
    return ProviderScope(
      overrides: [
        deviceTimeZoneProvider.overrideWith(() => DeviceTimeZoneController(initial: 'Europe/Madrid')),
        nowProvider.overrideWithValue(DateTime.utc(2026, 11, 15, 12)),
        initialSettingsProvider.overrideWithValue(const AppSettings()),
      ],
      child: MaterialApp(
        theme: SundialTheme.light,
        locale: const Locale('en'),
        localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: fill ? SizedBox(height: height, child: timeline) : SingleChildScrollView(child: timeline),
        ),
      ),
    );
  }

  testWidgets('a due all-day chip carries a flag', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      host(
        height: 560,
        entries: [
          allDay('due', "Mother's Day", dueDate: day),
          allDay('later', 'Groceries'),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.flag_rounded), findsOneWidget);
  });

  testWidgets('a busy all-day rail keeps the timeline usable', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final entries = [
      for (var index = 0; index < 8; index++)
        allDay('task-$index', 'Household task number $index with a title that wraps onto two lines'),
    ];

    await tester.pumpWidget(host(height: 560, entries: entries));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('all-day-rail')), findsOneWidget);
    expect(find.byKey(const ValueKey('all-day-wheel')), findsNothing);
    expect(find.text('01 / 08'), findsNothing);
    for (var index = 0; index < 8; index++) {
      expect(find.byKey(chipKey('task-$index')), findsOneWidget);
    }

    // One compact chip row, not a fixed stage competing with the hour lane.
    final rail = tester.getRect(find.byKey(const ValueKey('all-day-rail')));
    expect(rail.height, lessThan(50));
    expect(rail.height, greaterThan(24));
    final timeline = tester.getRect(find.byKey(const ValueKey('day-timeline-scroll')));
    expect(timeline.height, greaterThan(400));

    // Overflow is visible before the first drag, not a hard cut.
    expect(find.byKey(const ValueKey('all-day-rail-fade')), findsOneWidget);

    final firstBefore = tester.getRect(find.byKey(chipKey('task-0')));
    await tester.fling(find.byKey(const ValueKey('all-day-rail')), const Offset(-220, 0), 1200);
    await tester.pumpAndSettle();
    final firstAfter = tester.getRect(find.byKey(chipKey('task-0')));
    expect(firstAfter.left, lessThan(firstBefore.left - 40));
  });

  testWidgets('a short-chip drag settles on a chip boundary', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final entries = [for (var index = 0; index < 12; index++) allDay('chip-$index', 'Chip $index')];
    await tester.pumpWidget(host(height: 560, entries: entries));
    await tester.pumpAndSettle();

    final rail = tester.getRect(find.byKey(const ValueKey('all-day-rail')));
    final secondBefore = tester.getRect(find.byKey(chipKey('chip-1')));
    final boundary = secondBefore.left - rail.left;
    expect(boundary, greaterThan(60));

    // End the drag near the second chip's leading edge. The touch slop may
    // consume part of the movement; either way the nearest edge wins and the
    // shelf finishes with that edge flush.
    await tester.drag(find.byKey(const ValueKey('all-day-rail')), Offset(-(boundary + 4), 0));
    await tester.pumpAndSettle();

    final secondAfter = tester.getRect(find.byKey(chipKey('chip-1')));
    expect(secondAfter.left, closeTo(rail.left, 0.8));
  });

  testWidgets('a wheel moves the rail without magnetic settling', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final entries = [for (var index = 0; index < 12; index++) allDay('wheel-$index', 'Chip $index')];
    await tester.pumpWidget(host(height: 560, entries: entries));
    await tester.pumpAndSettle();

    final rail = tester.getRect(find.byKey(const ValueKey('all-day-rail')));
    final second = tester.getRect(find.byKey(chipKey('wheel-1')));
    final boundary = second.left - rail.left;
    final delta = boundary - 10;
    expect(delta, greaterThan(30));

    final center = tester.getCenter(find.byKey(const ValueKey('all-day-rail')));
    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    pointer.hover(center);
    await tester.sendEventToBinding(PointerScrollEvent(position: center, scrollDelta: Offset(0, delta)));
    await tester.pumpAndSettle();

    // A wheel stop only 10 dp from a chip edge must stay where the wheel left
    // it; only direct manipulation settles.
    final secondAfter = tester.getRect(find.byKey(chipKey('wheel-1')));
    expect(secondAfter.left, closeTo(rail.left + 10, 0.8));
  });

  testWidgets('open chips stay first and a completed chip reads done', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      host(
        height: 560,
        entries: [
          allDay('condo', 'Pago de condominio', completed: true),
          allDay('internet', 'Pago de Internet'),
          allDay('pizza', 'Buscar la pizza'),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('01 / 03'), findsNothing);
    final internet = tester.getRect(find.byKey(chipKey('internet')));
    final pizza = tester.getRect(find.byKey(chipKey('pizza')));
    final condo = tester.getRect(find.byKey(chipKey('condo')));
    expect(internet.left, lessThan(pizza.left));
    expect(pizza.left, lessThan(condo.left));
    expect(internet.top, closeTo(condo.top, 0.5));

    final done = tester.widget<Text>(find.text('Pago de condominio'));
    expect(done.style?.decoration, TextDecoration.lineThrough);
    expect(find.byIcon(Icons.check), findsOneWidget);
  });

  testWidgets('two occurrences of one entry keep distinct chips', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final firstAnchor = LocalDate(2026, 11, 14);
    final secondAnchor = LocalDate(2026, 11, 15);
    await tester.pumpWidget(
      host(
        height: 560,
        entries: [
          allDay('span', 'Two-day span', anchor: firstAnchor),
          allDay('span', 'Two-day span', anchor: secondAnchor),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(chipKey('span', anchor: firstAnchor)), findsOneWidget);
    expect(find.byKey(chipKey('span', anchor: secondAnchor)), findsOneWidget);
    expect(find.text('Two-day span'), findsNWidgets(2));
  });

  testWidgets('tapping a chip opens it', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final opened = <EntryOccurrence>[];
    await tester.pumpWidget(host(height: 560, entries: [allDay('one', 'Open chip')], onOpen: opened.add));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open chip'));
    await tester.pumpAndSettle();
    expect(opened.map((entry) => entry.entry.id), ['one']);
  });

  testWidgets('the non-fill day keeps the compact chip wrap', (tester) async {
    tester.view.physicalSize = const Size(500, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(host(height: 1200, fill: false, entries: [allDay('chip', 'A quiet chip')]));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('all-day-rail')), findsNothing);
    expect(find.byKey(chipKey('chip')), findsOneWidget);
    expect(find.text('A quiet chip'), findsOneWidget);
  });
}

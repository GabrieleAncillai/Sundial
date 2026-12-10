// On-device certification for the Sundial 4 surface.
//
// Run against a physical Android device:
//   flutter test integration_test/v4_device_test.dart -d <device-id>
//
// These are real Flutter widget flows rendered by the device engine. They use
// an in-memory database so the installed plan is never touched; the live app
// pass in docs/device-run-2026-12-09.md covers the real sqlite file, schema
// migration, MCP and LAN sync.
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/features/backup/backup_service.dart';
import 'package:sundial/features/calendar/widgets/day_timeline.dart';
import 'package:sundial/features/entries/widgets/task_card.dart';
import 'package:sundial/features/journal/pages/journal_page.dart';
import 'package:sundial/features/plan/pages/plan_page.dart';
import 'package:sundial/models/app_settings.dart';
import 'package:sundial/models/journal_entry.dart';
import 'package:sundial/screens/today_screen.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial/services/notification_service.dart';
import 'package:sundial/state/providers.dart';
import 'package:sundial/state/settings_controller.dart';
import 'package:sundial/theme/app_theme.dart';
import 'package:sundial_core/sundial_core.dart';

/// The app's notification provider throws unless overridden. An uninitialised
/// [NotificationService] no-ops every schedule call, which is exactly what an
/// in-memory test plan needs; only the permission request has to be stubbed so
/// a device run never raises a real dialog.
class _NoopNotifications extends NotificationService {
  _NoopNotifications() : super();

  @override
  Future<bool> ensurePermissions() async => true;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  initializeTimeZones();

  const zone = 'America/Caracas';
  final now = DateTime.utc(2026, 12, 9, 20);
  final today = LocalDate(2026, 12, 9);

  late AppDatabase database;

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: zone);
    await database.seedDefaults();
  });

  tearDown(() async {
    await database.close();
  });

  Widget host(Widget child) => ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(database),
      deviceTimeZoneProvider.overrideWith(() => DeviceTimeZoneController(initial: zone)),
      notificationServiceProvider.overrideWithValue(_NoopNotifications()),
      nowProvider.overrideWithValue(now),
      clockProvider.overrideWithValue(() => now),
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

  Finder textField({String? label, String? hint}) => find.byWidgetPredicate((widget) {
    if (widget is! TextField) return false;
    return (label != null && widget.decoration?.labelText == label) ||
        (hint != null && widget.decoration?.hintText == hint);
  });

  Future<void> tallSurface(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
  }

  /// `ensureVisible` is a no-op for a tooltip's layout surrogate, so scroll the
  /// open sheet until [finder] is actually inside the on-screen viewport.
  Future<void> reveal(WidgetTester tester, Finder finder) async {
    final viewport = tester.view.physicalSize / tester.view.devicePixelRatio;
    // Leave room for the sheet's clipped edge and a possibly open IME.
    final bottom = viewport.height - 140;
    for (var attempt = 0; attempt < 12; attempt++) {
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      final rect = tester.getRect(finder);
      if (rect.top >= 8 && rect.bottom <= bottom) return;
      final delta = rect.bottom > bottom ? -(rect.bottom - bottom + 48) : (8 - rect.top);
      await tester.drag(find.byType(Scrollable).last, Offset(0, delta));
      await tester.pumpAndSettle();
    }
    await tester.pumpAndSettle();
  }

  testWidgets('journal quick capture, on this day, insights and month navigation', (tester) async {
    await tallSurface(tester);
    await database.saveTag(const Tag(id: 'health', name: 'Health', colorValue: 0xFF4A6FA5));
    await database.saveJournalEntry(
      JournalEntry(
        id: 'old',
        date: LocalDate(2025, 12, 9),
        title: 'Watched a car crash',
        createdAt: now,
        updatedAt: now,
      ),
    );
    await database.saveJournalEntry(
      JournalEntry(
        id: 'dec-other',
        date: LocalDate(2026, 12, 5),
        title: 'December admin',
        createdAt: now,
        updatedAt: now,
      ),
    );
    await database.saveJournalEntry(
      JournalEntry(
        id: 'today',
        date: today,
        spaceId: 'personal',
        title: 'Shaved my beard',
        body: 'Used the new razor',
        place: 'Bathroom',
        amount: 12.5,
        currency: '€',
        tagIds: const {'health'},
        createdAt: now,
        updatedAt: now,
      ),
    );
    await database.saveJournalEntry(
      JournalEntry(
        id: 'nov',
        date: LocalDate(2026, 11, 20),
        title: 'November memory',
        createdAt: now,
        updatedAt: now,
      ),
    );

    await tester.pumpWidget(host(const JournalPage()));
    await tester.pumpAndSettle();

    expect(find.text('Memories'), findsOneWidget);
    expect(find.text('ON THIS DAY'), findsOneWidget);
    expect(find.text('Watched a car crash'), findsOneWidget);
    expect(find.text('Shaved my beard'), findsOneWidget);

    final quick = textField(hint: 'What happened today?');
    expect(quick, findsOneWidget);
    await tester.enterText(quick, 'Got promoted');
    await tester.tap(find.byTooltip('Save memory'));
    await tester.pumpAndSettle();

    expect(find.text('Got promoted'), findsOneWidget);
    final rows = await tester.runAsync(() => database.readJournalEntries());
    expect(rows!.any((entry) => entry.title == 'Got promoted'), isTrue);

    // Space and tag filters narrow the month.
    await tester.tap(find.widgetWithText(FilterChip, 'Personal'));
    await tester.pumpAndSettle();
    expect(find.text('Shaved my beard'), findsOneWidget);
    expect(find.text('December admin'), findsNothing);

    await tester.tap(find.widgetWithText(FilterChip, 'Health'));
    await tester.pumpAndSettle();
    expect(find.text('Shaved my beard'), findsOneWidget);
    expect(find.text('Got promoted'), findsNothing);

    await tester.tap(find.widgetWithText(FilterChip, 'Health'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();

    // One month back shows November; one more shows October and the jump back.
    await tester.tap(find.byTooltip('Previous month'));
    await tester.pumpAndSettle();
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('November memory'), findsOneWidget);

    await tester.tap(find.byTooltip('Previous month'));
    await tester.pumpAndSettle();
    expect(find.text('October 2026'), findsOneWidget);
    expect(find.text('Jump to today'), findsOneWidget);
    await tester.tap(find.text('Jump to today'));
    await tester.pumpAndSettle();
    expect(find.text('December 2026'), findsOneWidget);

    // Insights aggregate the year, including the 12.50 EUR memory.
    await tester.tap(find.text('Insights'));
    await tester.pumpAndSettle();
    expect(find.text('Active days'), findsOneWidget);
    expect(find.text('Memories'), findsWidgets);
    if (find.text('Recorded').evaluate().isEmpty) {
      await tester.scrollUntilVisible(find.text('Recorded'), 200);
    }
    expect(find.textContaining('12.50'), findsWidgets);

    // Surprise me opens one memory in the editor.
    await tester.tap(find.text('Timeline'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Surprise me'));
    await tester.pumpAndSettle();
    expect(find.text('Edit memory'), findsOneWidget);
    Navigator.of(tester.element(find.text('Edit memory'))).pop();
    await tester.pumpAndSettle();

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('journal editor stores date, place, amount, space and tags', (tester) async {
    await tallSurface(tester);
    await database.saveTag(const Tag(id: 'health', name: 'Health', colorValue: 0xFF4A6FA5));

    await tester.pumpWidget(host(const JournalPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Add a memory'));
    await tester.pumpAndSettle();

    final title = textField(hint: 'What happened?');
    expect(title, findsOneWidget);
    await tester.enterText(title, 'Bought a lamp');
    await tester.tap(find.text('Yesterday'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('No space'));
    await tester.tap(find.text('No space'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Personal').last);
    await tester.pumpAndSettle();

    await tester.ensureVisible(textField(label: 'Amount (optional)'));
    await tester.enterText(textField(label: 'Amount (optional)'), '12.50');
    await tester.enterText(textField(label: 'Currency'), '€');
    await tester.enterText(textField(hint: 'Under the pillow'), 'Market');
    await tester.enterText(textField(label: 'More details (optional)'), 'Two warm bulbs');
    await tester.ensureVisible(find.widgetWithText(FilterChip, 'Health').last);
    await tester.tap(find.widgetWithText(FilterChip, 'Health').last);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Save memory'));
    await tester.tap(find.text('Save memory'));
    await tester.pumpAndSettle();

    final saved = (await tester.runAsync(() => database.readJournalEntries()))!
        .firstWhere((entry) => entry.title == 'Bought a lamp');
    expect(saved.date, today.addDays(-1));
    expect(saved.place, 'Market');
    expect(saved.body, 'Two warm bulbs');
    expect(saved.amount, 12.5);
    expect(saved.currency, '€');
    expect(saved.spaceId, 'personal');
    expect(saved.tagIds, contains('health'));
    expect(saved.tagIds, hasLength(1));

    await tester.tap(find.text('Bought a lamp'));
    await tester.pumpAndSettle();
    expect(find.text('Edit memory'), findsOneWidget);
    await tester.ensureVisible(find.text('Delete'));
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();

    final remaining = await tester.runAsync(() => database.readJournalEntries());
    expect(remaining!.any((entry) => entry.title == 'Bought a lamp'), isFalse);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('due dates surface, count and clear from Today', (tester) async {
    await database.saveEntry(
      Entry(
        id: 'due-today',
        spaceId: 'home',
        title: 'Pay the water bill',
        date: today,
        dueDate: today,
        priority: EntryPriority.high,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await database.saveEntry(
      Entry(
        id: 'overdue',
        spaceId: 'home',
        title: 'Renew the passport',
        date: today,
        dueDate: today.addDays(-1),
        createdAt: now,
        updatedAt: now,
      ),
    );
    await database.saveEntry(
      Entry(
        id: 'tomorrow',
        spaceId: 'home',
        title: 'Submit the report',
        date: today,
        dueDate: today.addDays(1),
        createdAt: now,
        updatedAt: now,
      ),
    );

    await tester.pumpWidget(host(const TodayScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Due today'), findsOneWidget);
    expect(find.textContaining('Due today: 1'), findsOneWidget);
    expect(find.text('Overdue'), findsOneWidget);
    expect(find.text('Due tomorrow'), findsOneWidget);

    await tester.tap(find.text('Pay the water bill'));
    await tester.pumpAndSettle();
    expect(find.text('Due date'), findsOneWidget);
    final dueClear = find.ancestor(of: find.byTooltip('No due date'), matching: find.byType(IconButton));
    await reveal(tester, dueClear);
    await tester.tap(dueClear);
    await tester.pumpAndSettle();
    expect(find.text('No due date'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Save changes'), 200, scrollable: find.byType(Scrollable).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    final cleared = await tester.runAsync(() => database.readEntry('due-today'));
    expect(cleared!.dueDate, isNull);

    // The editor has closed and Today has refreshed from its streams.
    await tester.pumpAndSettle();
    expect(find.text('Save changes'), findsNothing);
    expect(find.textContaining('Due today: 1'), findsNothing);

    // A date can be added to an entry that had none.
    await database.saveEntry(
      Entry(
        id: 'no-due',
        spaceId: 'home',
        title: 'Call the plumber',
        date: today,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await tester.pumpAndSettle();
    await reveal(tester, find.text('Call the plumber'));
    await tester.tap(find.text('Call the plumber'));
    await tester.pumpAndSettle();
    await reveal(tester, find.text('No due date'));
    await tester.tap(find.text('No due date'));
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);
    await tester.tap(find.descendant(of: find.byType(DatePickerDialog), matching: find.text('20')).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Save changes'), 200, scrollable: find.byType(Scrollable).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    final dated = await tester.runAsync(() => database.readEntry('no-due'));
    expect(dated!.dueDate, LocalDate(2026, 12, 20));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('Today orders priorities and sinks completed tasks', (tester) async {
    await tallSurface(tester);
    await database.saveEntry(
      Entry(
        id: 'medium',
        spaceId: 'work',
        title: 'Medium dated task',
        date: today,
        priority: EntryPriority.medium,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await database.saveEntry(
      Entry(
        id: 'high',
        spaceId: 'work',
        title: 'High undated task',
        priority: EntryPriority.high,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await database.saveEntry(
      Entry(
        id: 'low',
        spaceId: 'work',
        title: 'Open low task',
        date: today,
        priority: EntryPriority.low,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await database.saveEntry(
      Entry(
        id: 'done',
        spaceId: 'work',
        title: 'Done high task',
        date: today,
        priority: EntryPriority.high,
        status: EntryStatus.done,
        completedAt: now,
        createdAt: now,
        updatedAt: now,
      ),
    );

    await tester.pumpWidget(host(const TodayScreen()));
    await tester.pumpAndSettle();

    final high = tester.getTopLeft(find.text('High undated task'));
    final medium = tester.getTopLeft(find.text('Medium dated task'));
    final low = tester.getTopLeft(find.text('Open low task'));
    final done = tester.getTopLeft(find.text('Done high task'));
    expect(high.dy, lessThan(medium.dy));
    expect(medium.dy, lessThan(low.dy));
    expect(low.dy, lessThan(done.dy));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('tracked sessions correct a note and delete', (tester) async {
    await tallSurface(tester);
    final entry = Entry(
      id: 'clock',
      spaceId: 'work',
      title: 'Run the pump',
      date: today,
      startMinute: 9 * 60,
      timeZone: zone,
      createdAt: now,
      updatedAt: now,
    );
    await database.saveEntry(entry);
    await database.startTimeEntry(entryId: 'clock', at: now.subtract(const Duration(hours: 1)));
    await database.stopTimeEntry('clock', at: now);

    await tester.pumpWidget(host(TaskCard(entry: entry)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('01:00:00'), findsOneWidget);

    await tester.tap(find.text('01:00:00'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Tracked sessions'), findsOneWidget);
    expect(find.textContaining('01:00:00'), findsWidgets);

    await tester.tap(find.bySemanticsLabel('Edit session'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Edit session'), findsOneWidget);

    await tester.enterText(textField(label: 'Note'), 'Corrected note');
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpAndSettle();

    final edited = await tester.runAsync(
      () => database.readTimeEntriesBetween(now.subtract(const Duration(hours: 2)), now),
    );
    expect(edited, hasLength(1));
    expect(edited!.single.note, 'Corrected note');
    expect(edited.single.editedAt, isNotNull);
    expect(find.textContaining('Edited'), findsWidgets);

    await tester.tap(find.bySemanticsLabel('Edit session'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.ensureVisible(find.text('Delete session'));
    await tester.tap(find.text('Delete session'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('No tracked sessions yet.'), findsOneWidget);
    final remaining = await tester.runAsync(
      () => database.readTimeEntriesBetween(now.subtract(const Duration(hours: 2)), now),
    );
    expect(remaining, isEmpty);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the Plan day all-day rail stays one row and opens chips', (tester) async {
    EntryOccurrence allDay(String id, String title, {bool completed = false}) {
      final entry = Entry(
        id: id,
        spaceId: 'home',
        title: title,
        date: today,
        allDay: true,
        status: completed ? EntryStatus.done : EntryStatus.open,
        createdAt: now,
        updatedAt: now,
      );
      return EntryOccurrence(date: today, displayDate: today, entry: entry, completed: completed);
    }

    ValueKey<String> chipKey(String id) => ValueKey('day-all-day-$id@${today.iso}');
    final opened = <EntryOccurrence>[];
    final entries = [
      for (var index = 0; index < 6; index++)
        allDay('open-$index', 'Household task $index with a long title that should ellipsize on one line'),
      allDay('done', 'Finished task', completed: true),
    ];

    await tester.pumpWidget(
      host(
        SizedBox(
          height: 560,
          child: DayTimeline(
            fill: true,
            day: today,
            entries: entries,
            shifts: const [],
            spaces: const [],
            contexts: const [],
            onAdd: () {},
            onOpenEntry: opened.add,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('all-day-wheel')), findsNothing);
    expect(find.byKey(const ValueKey('all-day-rail')), findsOneWidget);
    final rail = tester.getRect(find.byKey(const ValueKey('all-day-rail')));
    expect(rail.height, lessThan(50));
    expect(rail.height, greaterThan(24));
    for (var index = 0; index < 6; index++) {
      expect(find.byKey(chipKey('open-$index')), findsOneWidget);
    }
    expect(find.byKey(chipKey('done')), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(chipKey('done'))).dx,
      greaterThan(tester.getTopLeft(find.byKey(chipKey('open-0'))).dx),
    );

    await tester.tap(find.byKey(chipKey('open-0')));
    await tester.pumpAndSettle();
    expect(opened, isNotEmpty);

    await tester.fling(find.byKey(const ValueKey('all-day-rail')), const Offset(-280, 0), 1200);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('completed entries stay visible in Week and Day', (tester) async {
    await database.saveEntry(
      Entry(
        id: 'done-day',
        spaceId: 'home',
        title: 'Completed today',
        date: today,
        allDay: true,
        status: EntryStatus.done,
        completedAt: now,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await database.saveEntry(
      Entry(
        id: 'done-timed',
        spaceId: 'home',
        title: 'Completed timed',
        date: today,
        startMinute: 10 * 60,
        endMinute: 10 * 60 + 30,
        timeZone: zone,
        status: EntryStatus.done,
        completedAt: now,
        createdAt: now,
        updatedAt: now,
      ),
    );

    await tester.pumpWidget(host(const PlanPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Week'));
    await tester.pumpAndSettle();
    expect(find.text('Completed today'), findsWidgets);
    expect(find.text('Completed timed'), findsWidgets);

    await tester.tap(find.text('Day'));
    await tester.pumpAndSettle();
    expect(find.text('Completed today'), findsWidgets);
    expect(find.text('Completed timed'), findsWidgets);
    final struck = tester
        .widgetList<Text>(find.text('Completed timed'))
        .where((text) => text.style?.decoration == TextDecoration.lineThrough)
        .length;
    expect(struck, greaterThan(0));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('Done today lists an undated completion with its time', (tester) async {
    await database.saveEntry(
      Entry(
        id: 'done-undated',
        spaceId: 'personal',
        title: 'Actualizar Aegis',
        status: EntryStatus.done,
        completedAt: now.subtract(const Duration(minutes: 20)),
        createdAt: now,
        updatedAt: now,
      ),
    );
    await tester.pumpWidget(host(const TodayScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Done today'), findsOneWidget);
    expect(find.text('Actualizar Aegis'), findsOneWidget);
    expect(find.textContaining('15:40'), findsOneWidget);
  });

  testWidgets('finishing a running task asks, completes and keeps the session', (tester) async {
    final entry = Entry(
      id: 'finish-me',
      spaceId: 'personal',
      title: 'Finish me',
      createdAt: now,
      updatedAt: now,
    );
    await database.saveEntry(entry);
    await database.startTimeEntry(entryId: 'finish-me', at: now.subtract(const Duration(minutes: 30)));

    await tester.pumpWidget(host(TaskCard(entry: entry)));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Finish'));
    await tester.pumpAndSettle();
    expect(find.text('Complete "Finish me"?'), findsOneWidget);

    await tester.tap(find.text('Finish and complete'));
    await tester.pumpAndSettle();

    final row = await database.readEntry('finish-me');
    expect(row!.status, EntryStatus.done);
    expect(row.completedAt, isNotNull);
    expect(await database.readOpenTimeEntry('finish-me'), isNull);
    final sessions = await database.watchTimeEntriesForEntry('finish-me').first;
    expect(sessions, hasLength(1));
    expect(sessions.single.durationAt(now), const Duration(minutes: 30));
  });

  testWidgets('backup round-trips journal, due dates and corrected sessions', (tester) async {
    await database.saveTag(const Tag(id: 'health', name: 'Health', colorValue: 0xFF4A6FA5));
    await database.saveJournalEntry(
      JournalEntry(
        id: 'backup-memory',
        date: today,
        spaceId: 'personal',
        title: 'Backed up memory',
        body: 'Details',
        place: 'Home',
        amount: 7.5,
        currency: '€',
        tagIds: const {'health'},
        createdAt: now,
        updatedAt: now,
      ),
    );
    await database.saveEntry(
      Entry(
        id: 'backup-due',
        spaceId: 'home',
        title: 'Backed up due date',
        date: today,
        dueDate: today.addDays(2),
        createdAt: now,
        updatedAt: now,
      ),
    );
    await database.startTimeEntry(entryId: 'backup-due', at: now.subtract(const Duration(minutes: 30)));
    await database.stopTimeEntry('backup-due', at: now);
    final sessions = await database.readTimeEntriesBetween(now.subtract(const Duration(hours: 1)), now);
    await database.updateTimeEntry(
      sessions.single.id,
      startedAt: now.subtract(const Duration(minutes: 25)),
      endedAt: now,
      note: 'Corrected for backup',
    );

    final json = await BackupService(database).exportJson();
    expect(json, contains('journalEntries'));
    expect(json, contains('dueDate'));

    final target = AppDatabase(NativeDatabase.memory(), defaultTimeZone: zone);
    try {
      await BackupService(target).importJson(json);
      final memories = await target.readJournalEntries();
      expect(memories.single.title, 'Backed up memory');
      expect(memories.single.place, 'Home');
      expect(memories.single.amount, 7.5);
      expect(memories.single.tagIds, contains('health'));
      expect(memories.single.tagIds, hasLength(1));
      final due = await target.readEntry('backup-due');
      expect(due!.dueDate, today.addDays(2));
      final restoredSessions = await target.readTimeEntriesBetween(
        now.subtract(const Duration(hours: 1)),
        now,
      );
      expect(restoredSessions.single.note, 'Corrected for backup');
      expect(restoredSessions.single.editedAt, isNotNull);
    } finally {
      await target.close();
    }

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}

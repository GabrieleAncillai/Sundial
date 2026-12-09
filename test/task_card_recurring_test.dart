import 'dart:ffi';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/features/entries/widgets/task_card.dart';
import 'package:sundial/features/search/pages/search_page.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial/services/notification_service.dart';
import 'package:sundial/state/providers.dart';
import 'package:sundial/theme/app_theme.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:sqlite3/open.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class _FakeNotificationsPlatform extends FlutterLocalNotificationsPlatform {
  @override
  Future<void> cancel({required int id}) async {}

  @override
  Future<void> cancelAllPendingNotifications() async {}

  @override
  Future<void> zonedSchedule({
    required int id,
    String? title,
    String? body,
    required tz.TZDateTime scheduledDate,
    String? payload,
    DateTimeComponents? matchDateTimeComponents,
  }) async {}
}

void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
    tzdata.initializeTimeZones();
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late AppDatabase database;
  late NotificationService notifications;
  final now = DateTime.utc(2026, 11, 9, 12);
  final monday = LocalDate.parse('2026-11-09');

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    await database.seedDefaults();
    FlutterLocalNotificationsPlatform.instance = _FakeNotificationsPlatform();
    notifications = NotificationService.withPlugin(FlutterLocalNotificationsPlugin());
  });

  tearDown(() => database.close());

  Widget host(Widget child) => ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(database),
      deviceTimeZoneProvider.overrideWith(() => DeviceTimeZoneController(initial: 'Europe/Madrid')),
      nowProvider.overrideWithValue(now),
      notificationServiceProvider.overrideWithValue(notifications),
    ],
    child: MaterialApp(
      theme: SundialTheme.light,
      locale: const Locale('en'),
      localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  );

  testWidgets('a recurring list card completes its next real occurrence', (tester) async {
    final series = Entry(
      id: 'weekly',
      spaceId: 'personal',
      title: 'Weekly review',
      date: monday,
      allDay: true,
      recurrence: const RecurrenceRule(frequency: RecurrenceFrequency.weekly, weekdays: {2}),
      createdAt: now,
      updatedAt: now,
    );
    await database.saveEntry(series);

    await tester.pumpWidget(host(TaskCard(entry: series)));
    await tester.pumpAndSettle();
    expect(find.text('Weekly review'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Complete task'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    final completions = (await tester.runAsync(() => database.watchEntryCompletions().first))!;
    // Monday is not an occurrence of the Tuesday rule. The card must complete
    // the next real day instead of writing an invisible Monday completion.
    expect(completions['weekly'], {monday.addDays(1)});
    expect(find.text('Weekly review'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a dated all-day task without a due date stays neutral', (tester) async {
    final entry = Entry(
      id: 'shopping',
      spaceId: 'home',
      title: 'Buy groceries',
      date: monday,
      allDay: true,
      createdAt: now,
      updatedAt: now,
    );
    await database.saveEntry(entry);

    await tester.pumpWidget(host(TaskCard(entry: entry)));
    await tester.pumpAndSettle();

    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Due today'), findsNothing);
    expect(find.text('High'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a due date today marks the card as urgent', (tester) async {
    final entry = Entry(
      id: 'mothers-day',
      spaceId: 'personal',
      title: "Mother's Day",
      date: monday,
      dueDate: monday,
      allDay: true,
      createdAt: now,
      updatedAt: now,
    );
    await database.saveEntry(entry);

    await tester.pumpWidget(host(TaskCard(entry: entry)));
    await tester.pumpAndSettle();

    expect(find.text('Due today'), findsOneWidget);
    expect(find.byIcon(Icons.flag_rounded), findsOneWidget);
    expect(find.text('High'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a past due date marks the card as overdue', (tester) async {
    final entry = Entry(
      id: 'overdue',
      spaceId: 'personal',
      title: 'Return the form',
      date: monday.addDays(-2),
      dueDate: monday.addDays(-1),
      allDay: true,
      createdAt: now,
      updatedAt: now,
    );
    await database.saveEntry(entry);

    await tester.pumpWidget(host(TaskCard(entry: entry)));
    await tester.pumpAndSettle();

    expect(find.text('Overdue'), findsOneWidget);
    expect(find.byIcon(Icons.flag_rounded), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a search result checks the next occurrence of a recurring task', (tester) async {
    final series = Entry(
      id: 'weekly',
      spaceId: 'personal',
      title: 'Weekly review',
      date: monday,
      allDay: true,
      recurrence: const RecurrenceRule(frequency: RecurrenceFrequency.weekly, weekdays: {2}),
      createdAt: now,
      updatedAt: now,
    );
    await database.saveEntry(series);

    await tester.pumpWidget(host(const SearchPage(initialQuery: 'Weekly')));
    await tester.pumpAndSettle();
    expect(find.text('Weekly review'), findsOneWidget);

    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    final completions = (await tester.runAsync(() => database.watchEntryCompletions().first))!;
    expect(completions['weekly'], {monday.addDays(1)});
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}

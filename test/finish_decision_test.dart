import 'dart:ffi' show DynamicLibrary;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/features/entries/widgets/finish_decision_sheet.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial/services/planner_repository.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:sqlite3/open.dart';
import 'package:timezone/data/latest.dart' as tz;

void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
    tz.initializeTimeZones();
  });
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  const zone = 'Europe/Madrid';
  final now = DateTime.utc(2026, 11, 9, 8);
  final day = LocalDate(2026, 11, 9);
  late AppDatabase database;
  late PlannerRepository repository;

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: zone);
    await database.seedDefaults();
    repository = PlannerRepository(database);
  });

  tearDown(() => database.close());

  Future<EntryOccurrence> runningTask() async {
    final entry = Entry(
      id: 'clock',
      spaceId: 'work',
      title: 'Run the pump',
      date: day,
      startMinute: 9 * 60,
      timeZone: zone,
      createdAt: now,
      updatedAt: now,
    );
    await database.saveEntry(entry);
    await database.startTimeEntry(entryId: 'clock', at: now.subtract(const Duration(minutes: 30)));
    return EntryOccurrence(
      date: day,
      displayDate: day,
      entry: entry,
      startAt: entry.startAt,
      endAt: entry.endAt,
    );
  }

  test('finish with complete closes the session and completes the entry at that instant', () async {
    final occurrence = await runningTask();
    final endedAt = now;
    await repository.finishTracked(occurrence, at: endedAt, complete: true);

    final entry = await database.readEntry('clock');
    expect(entry!.status, EntryStatus.done);
    expect(entry.completedAt, endedAt);
    expect(await database.readOpenTimeEntry('clock'), isNull);
    final sessions = await database.watchTimeEntriesForEntry('clock').first;
    expect(sessions, hasLength(1));
    expect(sessions.single.durationAt(now), const Duration(minutes: 30));
  });

  test('finish without complete keeps the entry open', () async {
    final occurrence = await runningTask();
    await repository.finishTracked(occurrence, at: now);

    final entry = await database.readEntry('clock');
    expect(entry!.status, EntryStatus.open);
    expect(await database.readOpenTimeEntry('clock'), isNull);
  });

  test('undo reopens the finished task and keeps the tracked session', () async {
    final occurrence = await runningTask();
    await repository.finishTracked(occurrence, at: now, complete: true);
    var entry = await database.readEntry('clock');
    expect(entry!.status, EntryStatus.done);

    await repository.setCompletion(
      EntryOccurrence(
        date: day,
        displayDate: day,
        entry: entry,
        completed: true,
        startAt: entry.startAt,
        endAt: entry.endAt,
      ),
      completed: false,
    );
    entry = await database.readEntry('clock');
    expect(entry!.status, EntryStatus.open);
    expect(entry.completedAt, isNull);
    expect(await database.watchTimeEntriesForEntry('clock').first, hasLength(1));
  });

  testWidgets('the decision sheet returns the answer and the remember flag', (tester) async {
    FinishDecision? decision;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () async {
                  decision = await showFinishDecisionSheet(context, title: 'Run the pump');
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Complete "Run the pump"?'), findsOneWidget);

    await tester.tap(find.text('Remember my choice'));
    await tester.pump();
    await tester.tap(find.text('Finish and complete'));
    await tester.pumpAndSettle();

    expect(decision, isNotNull);
    expect(decision!.complete, isTrue);
    expect(decision!.remember, isTrue);
  });
}

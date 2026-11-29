import 'dart:ffi';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/models/reminder.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial/services/planner_repository.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:sqlite3/open.dart';

void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
    initializeTimeZones();
  });

  late AppDatabase database;
  late PlannerRepository repository;

  final anchor = LocalDate.parse('2026-11-09');
  final createdAt = DateTime.utc(2026, 11, 1, 8);

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory());
    repository = PlannerRepository(database);
    await database.seedDefaults();
    await database.saveTag(const Tag(id: 'old-tag', name: 'Old', colorValue: 0xFF111111));
    await database.saveTag(const Tag(id: 'new-tag', name: 'New', colorValue: 0xFF222222));
  });

  tearDown(() => database.close());

  Future<Entry> saveRecurringEntry() async {
    final entry = Entry(
      id: 'bins',
      spaceId: 'home',
      title: 'Original title',
      date: anchor,
      allDay: true,
      recurrence: const RecurrenceRule(frequency: RecurrenceFrequency.weekly, weekdays: {1}),
      tagIds: const {'old-tag'},
      createdAt: createdAt,
      updatedAt: createdAt,
    );
    await repository.saveEntry(entry);
    await repository.saveRemindersForEntry(entry.id, const [
      Reminder(id: 'old-reminder', entryId: 'bins', offsetMinutes: 60),
    ]);
    return entry;
  }

  test('missing recurring occurrence date rolls back entry, tags, reminders and timer', () async {
    final entry = await saveRecurringEntry();
    await database.startTimeEntry(
      entryId: entry.id,
      occurrenceDateKey: anchor.key,
      at: DateTime.utc(2026, 11, 9, 9),
    );

    await expectLater(
      repository.saveEntryChanges(
        entry.copyWith(title: 'Changed title', tagIds: const {'new-tag'}),
        status: EntryStatus.done,
        reminders: const [Reminder(id: 'new-reminder', entryId: 'bins', offsetMinutes: 10)],
        removedReminderIds: const {'old-reminder'},
      ),
      throwsArgumentError,
    );

    final stored = await repository.readEntry(entry.id);
    expect(stored!.title, 'Original title');
    expect(stored.tagIds, {'old-tag'});
    expect(stored.status, EntryStatus.open);
    expect((await repository.readRemindersForEntry(entry.id)).single.id, 'old-reminder');
    expect(await database.readOpenTimeEntry(entry.id), isNotNull);
  });

  test('invalid recurring occurrence date rolls back an uncomplete and title edit', () async {
    final entry = await saveRecurringEntry();
    await database.setOccurrenceCompleted(entry.id, anchor, completed: true);

    await expectLater(
      repository.saveEntryChanges(
        entry.copyWith(title: 'Changed title'),
        status: EntryStatus.open,
        occurrenceDate: anchor.addDays(1),
      ),
      throwsArgumentError,
    );

    final stored = await repository.readEntry(entry.id);
    expect(stored!.title, 'Original title');
    final completions = await repository.watchEntryCompletions().first;
    expect(completions[entry.id], {anchor});
  });

  test('title, one-off status, tags, reminders and timer stop commit together', () async {
    final entry = Entry(
      id: 'one-off',
      spaceId: 'personal',
      title: 'Original title',
      date: anchor,
      allDay: true,
      tagIds: const {'old-tag'},
      createdAt: createdAt,
      updatedAt: createdAt,
    );
    await repository.saveEntry(entry);
    await repository.saveRemindersForEntry(entry.id, const [
      Reminder(id: 'old-reminder', entryId: 'one-off', offsetMinutes: 60),
    ]);
    await database.startTimeEntry(entryId: entry.id, at: DateTime.utc(2026, 11, 9, 9));

    await repository.saveEntryChanges(
      entry.copyWith(title: 'Changed title', tagIds: const {'new-tag'}),
      status: EntryStatus.done,
      reminders: const [Reminder(id: 'new-reminder', entryId: 'one-off', offsetMinutes: 10)],
      removedReminderIds: const {'old-reminder'},
      removedTagIds: const {'old-tag'},
    );

    final stored = await repository.readEntry(entry.id);
    expect(stored!.title, 'Changed title');
    expect(stored.status, EntryStatus.done);
    expect(stored.completedAt, isNotNull);
    expect(stored.tagIds, {'new-tag'});
    expect((await repository.readRemindersForEntry(entry.id)).single.id, 'new-reminder');
    expect(await database.readOpenTimeEntry(entry.id), isNull);
    expect((await database.watchTimeEntriesForEntry(entry.id).first).single.endedAt, isNotNull);
  });

  test('recurring done and open change only the validated occurrence', () async {
    final entry = await saveRecurringEntry();
    await database.startTimeEntry(
      entryId: entry.id,
      occurrenceDateKey: anchor.key,
      at: DateTime.utc(2026, 11, 9, 9),
    );

    await repository.saveEntryChanges(
      entry.copyWith(title: 'Changed title'),
      status: EntryStatus.done,
      occurrenceDate: anchor,
      reminders: const [Reminder(id: 'new-reminder', entryId: 'bins', offsetMinutes: 10)],
    );

    var stored = await repository.readEntry(entry.id);
    expect(stored!.title, 'Changed title');
    expect(stored.status, EntryStatus.open);
    expect((await repository.readRemindersForEntry(entry.id)).single.id, 'new-reminder');
    expect(await database.readOpenTimeEntry(entry.id), isNull);
    var occurrences = await repository.loadEntries(anchor, anchor.addDays(7), 'UTC');
    expect(occurrences.first.completed, isTrue);
    expect(occurrences.last.completed, isFalse);

    await repository.saveEntryChanges(stored, status: EntryStatus.open, occurrenceDate: anchor);

    stored = await repository.readEntry(entry.id);
    expect(stored!.status, EntryStatus.open);
    occurrences = await repository.loadEntries(anchor, anchor.addDays(7), 'UTC');
    expect(occurrences.every((occurrence) => !occurrence.completed), isTrue);
  });

  test('recurring cancelled adds a skip date without cancelling the series', () async {
    final entry = await saveRecurringEntry();

    await repository.saveEntryChanges(
      entry.copyWith(title: 'Changed title'),
      status: EntryStatus.cancelled,
      occurrenceDate: anchor,
    );

    final stored = await repository.readEntry(entry.id);
    expect(stored!.title, 'Changed title');
    expect(stored.status, EntryStatus.open);
    expect(stored.recurrence!.skipDates, {anchor});
    final occurrences = await repository.loadEntries(anchor, anchor.addDays(7), 'UTC');
    expect(occurrences.single.date, anchor.addDays(7));
  });

  test('maintenance done uses the actual service date and commits related edits', () async {
    final entry = Entry(
      id: 'filter',
      spaceId: 'home',
      title: 'Original title',
      date: anchor,
      allDay: true,
      repeatAfterCompletionDays: 7,
      createdAt: createdAt,
      updatedAt: createdAt,
    );
    await repository.saveEntry(entry);
    await repository.saveRemindersForEntry(entry.id, const [
      Reminder(id: 'old-reminder', entryId: 'filter', offsetMinutes: 60),
    ]);
    await database.startTimeEntry(entryId: entry.id, at: DateTime.utc(2026, 11, 10, 9));
    final performedOn = LocalDate.parse('2026-11-10');

    await repository.saveEntryChanges(
      entry.copyWith(title: 'Changed title'),
      status: EntryStatus.done,
      performedOn: performedOn,
      reminders: const [Reminder(id: 'new-reminder', entryId: 'filter', offsetMinutes: 10)],
    );

    final stored = await repository.readEntry(entry.id);
    expect(stored!.title, 'Changed title');
    expect(stored.date, performedOn.addDays(7));
    expect(stored.status, EntryStatus.open);
    expect(stored.lastCompletedAt, isNotNull);
    expect((await repository.readRemindersForEntry(entry.id)).single.id, 'new-reminder');
    expect(await database.readOpenTimeEntry(entry.id), isNull);
    final logs = await repository.watchMaintenanceLogs(entry.id).first;
    expect(logs.single.performedOn, performedOn);
    expect(logs.single.nextDue, performedOn.addDays(7));
  });

  test('read-only and deleted entries reject atomic writes', () async {
    final readOnly = Entry(
      id: 'imported',
      spaceId: 'work',
      title: 'Imported',
      date: anchor,
      allDay: true,
      readOnly: true,
      createdAt: createdAt,
      updatedAt: createdAt,
    );
    await database.saveEntry(readOnly, allowReadOnly: true);
    await expectLater(repository.saveEntryChanges(readOnly.copyWith(title: 'Changed')), throwsStateError);
    expect((await repository.readEntry(readOnly.id))!.title, 'Imported');

    final deleted = Entry(
      id: 'deleted',
      spaceId: 'personal',
      title: 'Deleted',
      date: anchor,
      allDay: true,
      createdAt: createdAt,
      updatedAt: createdAt,
    );
    await repository.saveEntry(deleted);
    await repository.deleteEntry(deleted.id);
    await expectLater(repository.saveEntryChanges(deleted.copyWith(title: 'Changed')), throwsStateError);
    expect((await repository.readEntry(deleted.id))!.title, 'Deleted');
  });
}

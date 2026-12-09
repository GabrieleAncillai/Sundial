import 'dart:ffi';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/features/journal/journal_stats.dart';
import 'package:sundial/models/journal_entry.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:sqlite3/open.dart';

void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
    initializeTimeZones();
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late AppDatabase database;
  final now = DateTime.utc(2026, 11, 9, 8);

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    await database.seedDefaults();
    await database.saveTag(const Tag(id: 'shaved', name: 'Shaved', colorValue: 0xFF4A6FA5));
    await database.saveTag(const Tag(id: 'money', name: 'Money', colorValue: 0xFF5B7F6B));
  });

  tearDown(() => database.close());

  Future<JournalEntry> seed({
    String id = 'shave',
    LocalDate? date,
    String title = 'Shaved my beard',
    String body = '',
    String place = '',
    double? amount,
    String currency = '',
    Set<String> tagIds = const {'shaved'},
  }) async {
    final entry = JournalEntry(
      id: id,
      date: date ?? LocalDate.parse('2026-11-09'),
      title: title,
      body: body,
      place: place,
      amount: amount,
      currency: currency,
      tagIds: tagIds,
      createdAt: now,
      updatedAt: now,
    );
    await database.saveJournalEntry(entry);
    return entry;
  }

  test('saves a dated memory with tags, place and amount', () async {
    await seed(
      id: 'groceries',
      title: 'Went to do groceries',
      body: 'Bought rice and coffee',
      place: 'Corner shop',
      amount: 42.50,
      currency: '€',
      tagIds: const {'money'},
    );

    final saved = (await database.readJournalEntries()).single;
    expect(saved.id, 'groceries');
    expect(saved.date, LocalDate.parse('2026-11-09'));
    expect(saved.title, 'Went to do groceries');
    expect(saved.body, 'Bought rice and coffee');
    expect(saved.place, 'Corner shop');
    expect(saved.amount, 42.50);
    expect(saved.currency, '€');
    expect(saved.tagIds, {'money'});
  });

  test('rejects an empty title and a negative amount', () async {
    await expectLater(
      database.saveJournalEntry(
        JournalEntry(
          id: 'empty',
          date: LocalDate.parse('2026-11-09'),
          title: '   ',
          createdAt: now,
          updatedAt: now,
        ),
      ),
      throwsArgumentError,
    );
    await expectLater(
      database.saveJournalEntry(
        JournalEntry(
          id: 'negative',
          date: LocalDate.parse('2026-11-09'),
          title: 'Refund?',
          amount: -1,
          createdAt: now,
          updatedAt: now,
        ),
      ),
      throwsArgumentError,
    );
  });

  test('range filters, search and tag links reach a memory', () async {
    await seed(id: 'shave', title: 'Shaved my beard');
    await seed(
      id: 'money',
      date: LocalDate.parse('2026-10-02'),
      title: 'Left the money somewhere',
      body: 'I think it is under the pillow',
      tagIds: const {'money'},
    );

    final october = await database.readJournalEntries(
      start: LocalDate.parse('2026-10-01'),
      end: LocalDate.parse('2026-10-31'),
    );
    expect(october.single.id, 'money');

    final byBody = await database.readJournalEntries(query: 'pillow');
    expect(byBody.single.id, 'money');

    final byTag = await database.readJournalEntries(tagIds: const {'shaved'});
    expect(byTag.single.id, 'shave');

    final bySpace = await database.readJournalEntries(spaceId: 'personal');
    expect(bySpace, isEmpty);

    final global = await database.search('money');
    expect(global.journalEntries.map((entry) => entry.id), containsAll(['money']));
    final tagSearch = await database.search('shaved');
    expect(tagSearch.journalEntries.map((entry) => entry.id), contains('shave'));
  });

  test('on this day returns earlier years and excludes the current day', () async {
    await seed(id: 'old', date: LocalDate.parse('2024-11-09'), title: 'Old memory');
    await seed(id: 'newer', date: LocalDate.parse('2025-11-09'), title: 'Newer memory');
    await seed(id: 'today', date: LocalDate.parse('2026-11-09'), title: 'Today memory');
    await seed(id: 'other-day', date: LocalDate.parse('2025-11-10'), title: 'Other day');

    final matches = await database.readJournalOnThisDay(LocalDate.parse('2026-11-09'));
    expect(matches.map((entry) => entry.id), ['newer', 'old']);
  });

  test('soft delete removes a memory from lists and search', () async {
    await seed();
    await database.softDeleteJournalEntry('shave');

    expect(await database.readJournalEntries(), isEmpty);
    expect((await database.search('shaved')).journalEntries, isEmpty);
  });

  test('stats count active days, weekdays, tags and currencies', () async {
    final entries = [
      JournalEntry(
        id: 'a',
        date: LocalDate.parse('2026-11-09'),
        title: 'Shaved',
        amount: 10,
        currency: '€',
        tagIds: const {'shaved'},
        createdAt: now,
        updatedAt: now,
      ),
      JournalEntry(
        id: 'b',
        date: LocalDate.parse('2026-11-09'),
        title: 'Groceries',
        amount: 40,
        currency: '€',
        tagIds: const {'money'},
        createdAt: now,
        updatedAt: now,
      ),
      JournalEntry(
        id: 'c',
        date: LocalDate.parse('2026-11-10'),
        title: 'Shaved again',
        tagIds: const {'shaved'},
        createdAt: now,
        updatedAt: now,
      ),
    ];

    final stats = computeJournalStats(entries);
    expect(stats.entryCount, 3);
    expect(stats.activeDays, 2);
    expect(stats.amountEntries, 2);
    expect(stats.weekdayCounts[0], 2); // Monday
    expect(stats.weekdayCounts[1], 1); // Tuesday
    expect(stats.monthCounts[10], 3); // November
    expect(stats.tags.first.tagId, 'shaved');
    expect(stats.tags.first.count, 2);
    expect(stats.currencies.single.currency, '€');
    expect(stats.currencies.single.total, 50);
    expect(stats.currencies.single.entries, 2);
  });
}

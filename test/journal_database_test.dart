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
    String text = 'Shaved my beard',
    Set<String> tagIds = const {'shaved'},
    List<String> imagePaths = const <String>[],
  }) async {
    final entry = JournalEntry(
      id: id,
      date: date ?? LocalDate.parse('2026-11-09'),
      text: text,
      tagIds: tagIds,
      imagePaths: imagePaths,
      createdAt: now,
      updatedAt: now,
    );
    await database.saveJournalEntry(entry);
    return entry;
  }

  test('saves a dated memory with its text and tags', () async {
    await seed(
      id: 'groceries',
      text: 'Went to do groceries\n\nBought rice and coffee\n\nCorner shop',
      tagIds: const {'money'},
    );

    final saved = (await database.readJournalEntries()).single;
    expect(saved.id, 'groceries');
    expect(saved.date, LocalDate.parse('2026-11-09'));
    expect(saved.text, 'Went to do groceries\n\nBought rice and coffee\n\nCorner shop');
    expect(saved.tagIds, {'money'});
    expect(saved.imagePaths, isEmpty);
  });

  test('saves ordered photos and drops removed ones', () async {
    await seed(id: 'trip', imagePaths: const ['/media/a.png', '/media/b.png', '/media/a.png']);
    final saved = (await database.readJournalEntries()).single;
    expect(saved.imagePaths, ['/media/a.png', '/media/b.png']);

    await database.saveJournalEntry(saved.copyWith(imagePaths: const ['/media/b.png', '/media/c.png']));
    final updated = await database.readJournalEntry('trip');
    expect(updated!.imagePaths, ['/media/b.png', '/media/c.png']);
  });

  test('rejects an empty memory', () async {
    await expectLater(
      database.saveJournalEntry(
        JournalEntry(
          id: 'empty',
          date: LocalDate.parse('2026-11-09'),
          text: '   ',
          createdAt: now,
          updatedAt: now,
        ),
      ),
      throwsArgumentError,
    );
  });

  test('range filters, search and tag links reach a memory', () async {
    await seed(id: 'shave', text: 'Shaved my beard');
    await seed(
      id: 'money',
      date: LocalDate.parse('2026-10-02'),
      text: 'Left the money somewhere\n\nI think it is under the pillow',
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

    final global = await database.search('money');
    expect(global.journalEntries.map((entry) => entry.id), containsAll(['money']));
    final tagSearch = await database.search('shaved');
    expect(tagSearch.journalEntries.map((entry) => entry.id), contains('shave'));
  });

  test('on this day returns earlier years and excludes the current day', () async {
    await seed(id: 'old', date: LocalDate.parse('2024-11-09'), text: 'Old memory');
    await seed(id: 'newer', date: LocalDate.parse('2025-11-09'), text: 'Newer memory');
    await seed(id: 'today', date: LocalDate.parse('2026-11-09'), text: 'Today memory');
    await seed(id: 'other-day', date: LocalDate.parse('2025-11-10'), text: 'Other day');

    final matches = await database.readJournalOnThisDay(LocalDate.parse('2026-11-09'));
    expect(matches.map((entry) => entry.id), ['newer', 'old']);
  });

  test('soft delete removes a memory and its photo rows from lists and search', () async {
    await seed(imagePaths: const ['/media/a.png', '/media/b.png']);
    await database.softDeleteJournalEntry('shave');

    expect(await database.readJournalEntries(), isEmpty);
    expect((await database.search('shaved')).journalEntries, isEmpty);
    expect(await database.readJournalImagePaths('shave'), isEmpty);
    expect(await database.select(database.journalImageRecords).get(), isEmpty);
  });

  test('stats count active days, weekdays, tags and photos', () async {
    final entries = [
      JournalEntry(
        id: 'a',
        date: LocalDate.parse('2026-11-09'),
        text: 'Shaved',
        tagIds: const {'shaved'},
        imagePaths: const ['/media/a.png', '/media/b.png'],
        createdAt: now,
        updatedAt: now,
      ),
      JournalEntry(
        id: 'b',
        date: LocalDate.parse('2026-11-09'),
        text: 'Groceries',
        tagIds: const {'money'},
        createdAt: now,
        updatedAt: now,
      ),
      JournalEntry(
        id: 'c',
        date: LocalDate.parse('2026-11-10'),
        text: 'Shaved again',
        tagIds: const {'shaved'},
        imagePaths: const ['/media/c.png'],
        createdAt: now,
        updatedAt: now,
      ),
    ];

    final stats = computeJournalStats(entries);
    expect(stats.entryCount, 3);
    expect(stats.activeDays, 2);
    expect(stats.photoCount, 3);
    expect(stats.weekdayCounts[0], 2); // Monday
    expect(stats.weekdayCounts[1], 1); // Tuesday
    expect(stats.monthCounts[10], 3); // November
    expect(stats.tags.first.tagId, 'shaved');
    expect(stats.tags.first.count, 2);
    expect(stats.tags.first.photoEntries, 2);
  });
}

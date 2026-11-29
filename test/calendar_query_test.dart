import 'dart:ffi';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:sqlite3/open.dart';

/// Guards the SQL window that feeds [AppDatabase.loadEntriesBetween]. The
/// expander pads both ends of the range, so the query must keep entries whose
/// stored anchor sits just outside it and entries whose occurrence was moved.
void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
    initializeTimeZones();
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late AppDatabase database;

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory());
    await database.seedDefaults();
  });

  tearDown(() => database.close());

  final start = LocalDate(2026, 6, 1);
  final end = LocalDate(2026, 6, 7);
  final createdAt = DateTime.utc(2026, 1, 1);

  Future<List<EntryOccurrence>> load() => database.loadEntriesBetween(start, end, 'UTC');

  Iterable<LocalDate> datesFor(List<EntryOccurrence> occurrences, String id) => occurrences
      .where((occurrence) => occurrence.entry.id == id)
      .map((occurrence) => occurrence.displayDate);

  test('keeps a moved occurrence whose series starts after the window', () async {
    await database.saveEntry(
      Entry(
        id: 'moved',
        spaceId: 'personal',
        title: 'Moved',
        date: LocalDate(2026, 12, 1),
        allDay: true,
        recurrence: RecurrenceRule(
          frequency: RecurrenceFrequency.weekly,
          overrides: [RecurrenceOverride(date: LocalDate(2026, 12, 1), dateOverride: LocalDate(2026, 6, 3))],
        ),
        createdAt: createdAt,
        updatedAt: createdAt,
      ),
    );

    expect(datesFor(await load(), 'moved'), contains(LocalDate(2026, 6, 3)));
  });

  test('keeps a timed entry whose stored date follows the window', () async {
    // 00:30 on June 8 in Auckland is 12:30 on June 7 in UTC.
    await database.saveEntry(
      Entry(
        id: 'shifted',
        spaceId: 'work',
        title: 'Shifted',
        date: LocalDate(2026, 6, 8),
        startMinute: 30,
        endMinute: 90,
        timeZone: 'Pacific/Auckland',
        createdAt: createdAt,
        updatedAt: createdAt,
      ),
    );

    expect(datesFor(await load(), 'shifted'), contains(LocalDate(2026, 6, 7)));
  });

  test('keeps the tail of an overnight entry that starts before the window', () async {
    await database.saveEntry(
      Entry(
        id: 'overnight',
        spaceId: 'work',
        title: 'Overnight',
        date: LocalDate(2026, 5, 31),
        startMinute: 22 * 60,
        endMinute: 26 * 60,
        timeZone: 'UTC',
        createdAt: createdAt,
        updatedAt: createdAt,
      ),
    );

    expect(datesFor(await load(), 'overnight'), contains(LocalDate(2026, 6, 1)));
  });

  test('keeps a multi-day entry that starts before the window', () async {
    await database.saveEntry(
      Entry(
        id: 'span',
        spaceId: 'personal',
        title: 'Span',
        date: LocalDate(2026, 5, 30),
        endDate: LocalDate(2026, 6, 2),
        allDay: true,
        createdAt: createdAt,
        updatedAt: createdAt,
      ),
    );

    expect(datesFor(await load(), 'span'), contains(LocalDate(2026, 6, 1)));
  });
}

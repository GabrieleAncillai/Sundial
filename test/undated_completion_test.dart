import 'dart:ffi' show DynamicLibrary;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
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
  final now = DateTime.utc(2026, 11, 9, 12);
  final today = LocalDate(2026, 11, 9);
  late AppDatabase database;

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: zone);
    await database.seedDefaults();
  });

  tearDown(() => database.close());

  test('completing an undated entry notifies the open and day streams', () async {
    await database.saveEntry(
      Entry(
        id: 'undated',
        spaceId: 'personal',
        title: 'Actualizar Aegis',
        priority: EntryPriority.high,
        createdAt: now,
        updatedAt: now,
      ),
    );
    final repository = PlannerRepository(database);
    final openBefore = await database.watchOpenEntries(today).first;
    expect(openBefore.map((entry) => entry.id), contains('undated'));

    final nextOpen = database
        .watchOpenEntries(today)
        .firstWhere((items) => !items.any((entry) => entry.id == 'undated'));
    final nextDay = database
        .watchEntriesBetween(today, today, zone)
        .firstWhere((items) => !items.any((occurrence) => occurrence.entry.id == 'undated'));

    await repository.setEntryStatus('undated', EntryStatus.done);
    await nextOpen.timeout(const Duration(seconds: 5));
    await nextDay.timeout(const Duration(seconds: 5));

    final row = await database.readEntry('undated');
    expect(row!.status, EntryStatus.done);
    expect(row.completedAt, isNotNull);
  });

  test('the completed stream returns only undated completions in the window', () async {
    final start = DateTime.utc(2026, 11, 9, 0);
    final end = DateTime.utc(2026, 11, 10, 0);
    await database.saveEntry(
      Entry(
        id: 'undated-old',
        spaceId: 'personal',
        title: 'Old undated',
        status: EntryStatus.done,
        completedAt: DateTime.utc(2026, 11, 8, 23, 30),
        createdAt: now,
        updatedAt: now,
      ),
    );
    await database.saveEntry(
      Entry(
        id: 'undated-new',
        spaceId: 'personal',
        title: 'New undated',
        status: EntryStatus.done,
        completedAt: DateTime.utc(2026, 11, 9, 9),
        createdAt: now,
        updatedAt: now,
      ),
    );
    await database.saveEntry(
      Entry(
        id: 'dated',
        spaceId: 'personal',
        title: 'Dated task',
        date: today,
        status: EntryStatus.done,
        completedAt: DateTime.utc(2026, 11, 9, 10),
        createdAt: now,
        updatedAt: now,
      ),
    );

    final rows = await database.watchUndatedCompletedBetween(start, end).first;
    expect(rows.map((entry) => entry.id), ['undated-new']);
    expect(rows.single.completedAt, DateTime.utc(2026, 11, 9, 9));
  });

  test('completion accepts an explicit instant', () async {
    await database.saveEntry(
      Entry(
        id: 'explicit',
        spaceId: 'personal',
        title: 'Finish at a known time',
        createdAt: now,
        updatedAt: now,
      ),
    );
    final at = DateTime.utc(2026, 11, 9, 10, 15);
    await database.setEntryStatus('explicit', EntryStatus.done, at: at);
    expect((await database.readEntry('explicit'))!.completedAt, at);
  });
}

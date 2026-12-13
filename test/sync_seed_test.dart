import 'dart:ffi';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/features/media/media_store.dart';
import 'package:sundial/features/sync/sync_clock.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:sqlite3/open.dart';

/// Seeding runs after every migration and every backup import. It must not
/// invent a fresh deletion time for a row that was deleted long ago, or a later
/// edit on another device can never win and the two replicas never converge.
void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
    initializeTimeZones();
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late AppDatabase database;
  late Directory media;

  setUp(() async {
    media = await Directory.systemTemp.createTemp('sundial-seed-media');
    database = AppDatabase(
      NativeDatabase.memory(),
      defaultTimeZone: 'Europe/Madrid',
      mediaStore: MediaStore(directory: media),
    );
    await database.seedDefaults();
  });

  tearDown(() async {
    await database.close();
    if (media.existsSync()) await media.delete(recursive: true);
  });

  final day = LocalDate.parse('2026-12-14');
  final now = DateTime.utc(2026, 12, 14, 9);

  Future<void> seedEntry(String id) => database.saveEntry(
    Entry(
      id: id,
      spaceId: 'personal',
      title: 'Legacy row',
      notes: '',
      date: day,
      allDay: true,
      tagIds: const {},
      createdAt: now,
      updatedAt: now,
    ),
  );

  test('a legacy deleted row is seeded at its deletion time, not at now', () async {
    await seedEntry('legacy-deleted');
    await database.softDeleteEntry('legacy-deleted');
    final deletedAt = (await (database.select(
      database.entryRecords,
    )..where((row) => row.id.equals('legacy-deleted'))).getSingle()).deletedAt!;

    // A database that predates sync has the deleted row but no bookkeeping.
    await database.customStatement('DELETE FROM sync_field_version_records');
    await database.customStatement('DELETE FROM sync_tombstone_records');
    await database.seedSyncFieldVersionsForAll();

    final tombstone = await database.select(database.syncTombstoneRecords).getSingle();
    expect(SyncHlc.parse(tombstone.version).millis, deletedAt.millisecondsSinceEpoch);
    expect(tombstone.updatedAt, deletedAt);
  });

  test('a re-seed never makes an old tombstone newer than a later edit', () async {
    await seedEntry('edited-after-delete');
    await database.softDeleteEntry('edited-after-delete');

    // Pin the tombstone to an old instant, as a database from before the sync
    // feature would carry it.
    const oldMillis = 1000;
    await database.customStatement('UPDATE sync_tombstone_records SET version = ?', [
      SyncHlc(millis: oldMillis, counter: 0, nodeId: 'old-node').encode(),
    ]);

    await database.seedSyncFieldVersionsForAll();

    final tombstone = await database.select(database.syncTombstoneRecords).getSingle();
    expect(SyncHlc.parse(tombstone.version).millis, oldMillis);
  });
}

import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/features/media/media_store.dart';
import 'package:sundial/features/sync/sync_store.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:sqlite3/open.dart';

/// A peer that has not updated yet still holds change rows recorded before a
/// nullable column existed. Those rows omit the column instead of sending null,
/// so the receiver must fill the gap instead of rejecting the whole page.
void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
    initializeTimeZones();
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late AppDatabase source;
  late AppDatabase target;
  late Directory sourceMedia;
  late Directory targetMedia;

  setUp(() async {
    sourceMedia = await Directory.systemTemp.createTemp('sundial-legacy-source');
    targetMedia = await Directory.systemTemp.createTemp('sundial-legacy-target');
    source = AppDatabase(
      NativeDatabase.memory(),
      defaultTimeZone: 'Europe/Madrid',
      mediaStore: MediaStore(directory: sourceMedia),
    );
    target = AppDatabase(
      NativeDatabase.memory(),
      defaultTimeZone: 'Europe/Madrid',
      mediaStore: MediaStore(directory: targetMedia),
    );
    await source.seedDefaults();
    await target.seedDefaults();
    final state = await source.syncDeviceState();
    await target.customStatement("UPDATE sync_device_state_records SET dataset_id = ? WHERE id = 'local'", [
      state.datasetId,
    ]);
  });

  tearDown(() async {
    await source.close();
    await target.close();
    if (sourceMedia.existsSync()) await sourceMedia.delete(recursive: true);
    if (targetMedia.existsSync()) await targetMedia.delete(recursive: true);
  });

  test('a change row recorded before a nullable column existed still applies', () async {
    final day = LocalDate.parse('2026-12-14');
    final now = DateTime.utc(2026, 12, 14, 9);
    await source.saveEntry(
      Entry(
        id: 'legacy',
        spaceId: 'personal',
        title: 'Recorded by an older build',
        notes: 'No due date',
        date: day,
        allDay: true,
        tagIds: const {},
        createdAt: now,
        updatedAt: now,
      ),
    );

    // Simulate the pre-v4 payload: the column did not exist, so it is absent
    // rather than null.
    final row = await source
        .customSelect(
          'SELECT seq, row_json FROM sync_change_records WHERE entity = \'entry\' ORDER BY seq DESC LIMIT 1',
        )
        .getSingle();
    final decoded = Map<String, Object?>.from(jsonDecode(row.read<String>('row_json')) as Map);
    expect(decoded.containsKey('due_date_key'), isTrue, reason: 'the current build always writes the column');
    decoded.remove('due_date_key');
    await source.customStatement('UPDATE sync_change_records SET row_json = ? WHERE seq = ?', [
      jsonEncode(decoded),
      row.read<int>('seq'),
    ]);

    final store = SyncStore(source);
    final page = await store.changesPage(since: 0, limit: 200);
    expect(page.changes, isNotEmpty);

    final result = await SyncStore(target).applyChangesPage(page, peerDeviceId: 'peer-1');
    expect(result.applied, 1);

    final stored = await (target.select(
      target.entryRecords,
    )..where((row) => row.id.equals('legacy'))).getSingle();
    expect(stored.title, 'Recorded by an older build');
    expect(stored.dueDateKey, isNull);
  });

  test('a payload missing a non-nullable column skips that row instead of the page', () async {
    final day = LocalDate.parse('2026-12-14');
    final now = DateTime.utc(2026, 12, 14, 9);
    await source.saveEntry(
      Entry(
        id: 'broken',
        spaceId: 'personal',
        title: 'Broken',
        notes: 'Missing title',
        date: day,
        allDay: true,
        tagIds: const {},
        createdAt: now,
        updatedAt: now,
      ),
    );
    await source.saveEntry(
      Entry(
        id: 'healthy',
        spaceId: 'personal',
        title: 'Healthy',
        notes: 'Complete row',
        date: day,
        allDay: true,
        tagIds: const {},
        createdAt: now,
        updatedAt: now,
      ),
    );
    final row = await source
        .customSelect(
          'SELECT seq, row_json FROM sync_change_records WHERE entity = \'entry\' AND row_key = \'broken\' ORDER BY seq DESC LIMIT 1',
        )
        .getSingle();
    final decoded = Map<String, Object?>.from(jsonDecode(row.read<String>('row_json')) as Map)
      ..remove('title');
    await source.customStatement('UPDATE sync_change_records SET row_json = ? WHERE seq = ?', [
      jsonEncode(decoded),
      row.read<int>('seq'),
    ]);

    final page = await SyncStore(source).changesPage(since: 0, limit: 200);
    final result = await SyncStore(target).applyChangesPage(page, peerDeviceId: 'peer-1');
    expect(result.skipped, 1);
    expect(result.applied, greaterThanOrEqualTo(1));
    final stored = await target.select(target.entryRecords).get();
    expect(stored.map((row) => row.id), contains('healthy'));
    expect(stored.map((row) => row.id), isNot(contains('broken')));
  });
}

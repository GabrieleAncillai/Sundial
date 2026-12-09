import 'dart:ffi';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/features/sync/sync_store.dart';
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

  late AppDatabase first;
  late AppDatabase second;
  final day = LocalDate.parse('2026-11-09');
  final now = DateTime.utc(2026, 11, 9, 8);

  setUp(() async {
    first = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    second = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    await first.seedDefaults();
    await second.seedDefaults();
    await first.saveTag(const Tag(id: 'shaved', name: 'Shaved', colorValue: 0xFF4A6FA5));
  });

  tearDown(() async {
    await first.close();
    await second.close();
  });

  Future<void> adoptDataset(AppDatabase target, AppDatabase source) async {
    final state = await source.syncDeviceState();
    await target.customStatement("UPDATE sync_device_state_records SET dataset_id = ? WHERE id = 'local'", [
      state.datasetId,
    ]);
  }

  Future<void> pull({required AppDatabase from, required AppDatabase to, required String peerId}) async {
    final source = SyncStore(from);
    final target = SyncStore(to);
    final state = await from.syncDeviceState();
    final peer = await target.readPeerState(peerId);
    if (peer != null && peer.datasetId == state.datasetId && peer.peerEpoch == state.epoch) {
      var since = peer.lastPulledSeq;
      while (true) {
        final page = await source.changesPage(since: since, limit: 20);
        await target.applyChangesPage(page, peerDeviceId: peerId);
        if (!page.hasMore) break;
        since = page.nextSince;
      }
      return;
    }
    String? cursor;
    do {
      final page = await source.snapshotPage(cursor: cursor, limit: 20);
      await target.applySnapshotPage(page, peerDeviceId: peerId);
      cursor = page.cursor;
    } while (cursor != null);
  }

  test('journal entries and their tags replicate, edit and delete', () async {
    await first.saveJournalEntry(
      JournalEntry(
        id: 'shave',
        date: day,
        title: 'Shaved my beard',
        body: 'Fresh start',
        place: 'Bathroom',
        amount: 0,
        currency: '€',
        tagIds: const {'shaved'},
        createdAt: now,
        updatedAt: now,
      ),
    );
    await adoptDataset(second, first);

    final snapshot = await SyncStore(first).snapshotPage(limit: 200);
    expect(snapshot.rows.map((row) => row.entity), containsAll(['journalEntry', 'journalEntryTag']));

    await pull(from: first, to: second, peerId: 'device-a');
    final onSecond = (await second.readJournalEntries()).single;
    expect(onSecond.title, 'Shaved my beard');
    expect(onSecond.body, 'Fresh start');
    expect(onSecond.place, 'Bathroom');
    expect(onSecond.currency, '€');
    expect(onSecond.tagIds, {'shaved'});

    await Future<void>.delayed(const Duration(milliseconds: 2));
    await second.saveJournalEntry(
      onSecond.copyWith(title: 'Shaved again', updatedAt: DateTime.utc(2026, 11, 9, 9)),
    );
    await pull(from: second, to: first, peerId: 'device-b');
    expect((await first.readJournalEntries()).single.title, 'Shaved again');

    await Future<void>.delayed(const Duration(milliseconds: 2));
    await first.softDeleteJournalEntry('shave');
    await pull(from: first, to: second, peerId: 'device-a');
    expect(await second.readJournalEntries(), isEmpty);
    final tombstone = await second
        .customSelect("SELECT entity FROM sync_tombstone_records WHERE entity = 'journalEntry'")
        .getSingleOrNull();
    expect(tombstone, isNotNull);
  });
}

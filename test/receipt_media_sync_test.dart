import 'dart:convert';
import 'dart:ffi' show DynamicLibrary;
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/features/backup/backup_service.dart';
import 'package:sundial/features/finance/capture/receipt_store.dart';
import 'package:sundial/features/media/media_store.dart';
import 'package:sundial/features/sync/sync_store.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:sqlite3/open.dart';

/// Receipt photos share the content-addressed media store with stickers, so
/// the LAN media path, backup and restore have to carry JPEG bytes too
/// (docs/finance §7 and §11).
void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
    initializeTimeZones();
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  final jpeg = Uint8List.fromList([
    0xff,
    0xd8,
    0xff,
    0xe0,
    0x00,
    0x10,
    0x4a,
    0x46,
    0x49,
    0x46,
    0x00,
    0x01,
    ...List.filled(64, 7),
    0xff,
    0xd9,
  ]);
  final now = DateTime.utc(2026, 12, 14, 9);

  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('sundial-receipt-media');
  });

  tearDown(() async {
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  Future<void> seedTransaction(AppDatabase database, String attachmentId) async {
    await database
        .into(database.financeAccountRecords)
        .insert(
          FinanceAccountRecordsCompanion.insert(
            id: 'acc',
            name: 'Banco',
            currency: 'COP',
            openingDateKey: LocalDate.parse('2026-01-01').key,
            createdAt: now,
            updatedAt: now,
          ),
        );
    await database
        .into(database.financeTransactionRecords)
        .insert(
          FinanceTransactionRecordsCompanion.insert(
            id: 'tx',
            accountId: 'acc',
            dateKey: LocalDate.parse('2026-12-14').key,
            direction: 'out',
            amountMinor: 18430000,
            currency: 'COP',
            attachmentMediaId: Value(attachmentId),
            createdAt: now,
            updatedAt: now,
          ),
        );
  }

  test('the media store accepts JPEG receipts and keeps the right extension', () async {
    final store = MediaStore(directory: dir);
    final entry = await store.cacheBytes(jpeg);
    expect(entry, isNotNull);
    expect(entry!.mime, mediaJpegMime);
    expect(entry.path, endsWith('${entry.id}.jpg'));
    expect(MediaStore.isCachePath(entry.path), isTrue);
    expect(MediaStore.mimeOf(Uint8List.fromList([1, 2, 3, 4])), isNull);
    expect(await store.cacheBytes(Uint8List.fromList([1, 2, 3, 4])), isNull);

    final blob = await store.readCached(entry.id);
    expect(blob, isNotNull);
    expect(blob!.mime, mediaJpegMime);
    expect(blob.bytes, jpeg);
    expect(await store.displayPath(entry.id), entry.path);

    // A verified receive goes through the same path.
    final other = MediaStore(directory: Directory('${dir.path}/other'));
    final installed = await other.storeVerified(entry.id, jpeg);
    expect(installed, isNotNull);
    expect(installed!.mime, mediaJpegMime);
    expect(File(installed.path).existsSync(), isTrue);
  });

  test('a registered receipt is cached, served and pending for peers', () async {
    final media = MediaStore(directory: dir);
    final db = AppDatabase(NativeDatabase.memory(), mediaStore: media);
    addTearDown(db.close);

    final id = await db.cacheMediaBytes(jpeg);
    expect(id, MediaStore.hashBytes(jpeg));
    expect(await db.hasCachedMedia(id!), isTrue);
    final blob = await db.readMedia(id);
    expect(blob, isNotNull);
    expect(blob!.mime, mediaJpegMime);
    expect(blob.bytes, jpeg);

    await seedTransaction(db, id);
    expect(await db.pendingMediaIds(), isEmpty);

    // A peer that has the row but not the bytes reports the receipt as pending
    // until the media step installs them.
    final otherDir = await Directory('${dir.path}/peer').create();
    final peer = AppDatabase(NativeDatabase.memory(), mediaStore: MediaStore(directory: otherDir));
    addTearDown(peer.close);
    await seedTransaction(peer, id);
    expect(await peer.pendingMediaIds(), {id});
    expect(await peer.hasCachedMedia(id), isFalse);
    expect(await peer.installMedia(id, jpeg), isTrue);
    expect(await peer.hasCachedMedia(id), isTrue);
    expect(await peer.pendingMediaIds(), isEmpty);
    expect(await peer.installMedia(id, Uint8List.fromList([0xff, 0xd8, 0xff, 1])), isFalse);
  });

  test('a synced transaction reports its missing receipt bytes', () async {
    final source = AppDatabase(NativeDatabase.memory(), mediaStore: MediaStore(directory: dir));
    final targetDir = await Directory('${dir.path}/target').create();
    final target = AppDatabase(NativeDatabase.memory(), mediaStore: MediaStore(directory: targetDir));
    addTearDown(source.close);
    addTearDown(target.close);
    await source.seedDefaults();
    await target.seedDefaults();

    final id = MediaStore.hashBytes(jpeg);
    await seedTransaction(source, id);
    for (final name in const ['financeAccount', 'financeTransaction']) {
      final spec = source.syncEntity(name);
      for (final row in await source.readSyncRows(spec)) {
        await source.recordSyncAfter(spec, spec.rowKey(row));
      }
    }
    final state = await source.syncDeviceState();
    await target.customStatement("UPDATE sync_device_state_records SET dataset_id = ? WHERE id = 'local'", [
      state.datasetId,
    ]);

    final missing = <String>{};
    var since = 0;
    while (true) {
      final page = await SyncStore(source).changesPage(since: since, limit: 50);
      final result = await SyncStore(target).applyChangesPage(page, peerDeviceId: 'device-a');
      missing.addAll(result.missingMediaIds);
      if (!page.hasMore) break;
      since = page.nextSince;
    }
    expect(missing, contains(id));
    expect(await target.pendingMediaIds(), contains(id));
  });

  test('backup carries a JPEG receipt and restores its cache entry', () async {
    final sourceMedia = await Directory('${dir.path}/source').create();
    final restoreMedia = await Directory('${dir.path}/restore').create();
    final source = AppDatabase(NativeDatabase.memory(), mediaStore: MediaStore(directory: sourceMedia));
    addTearDown(source.close);
    await source.seedDefaults();

    final id = await source.cacheMediaBytes(jpeg);
    await seedTransaction(source, id!);

    final exported = await BackupService(source, mediaDirectory: sourceMedia).exportJson();
    final media = (jsonDecode(exported) as Map<String, Object?>)['media']! as Map<String, Object?>;
    expect(media.keys, contains('${sourceMedia.path}/cache/$id.jpg'));

    final target = AppDatabase(NativeDatabase.memory(), mediaStore: MediaStore(directory: restoreMedia));
    addTearDown(target.close);
    await BackupService(target, mediaDirectory: restoreMedia).importJson(exported);

    expect(File('${restoreMedia.path}/cache/$id.jpg').existsSync(), isTrue);
    expect(await target.hasCachedMedia(id), isTrue);
    final tx = (await target.select(target.financeTransactionRecords).get()).single;
    expect(tx.attachmentMediaId, id);
  });

  test('delete-all finance drops the receipt cache entry and its file', () async {
    final media = MediaStore(directory: dir);
    final db = AppDatabase(NativeDatabase.memory(), mediaStore: media);
    addTearDown(db.close);
    final id = await db.cacheMediaBytes(jpeg);
    await seedTransaction(db, id!);
    expect(await db.hasCachedMedia(id), isTrue);

    await db.deleteAllFinanceData();

    expect(await db.select(db.financeTransactionRecords).get(), isEmpty);
    expect(await db.select(db.financeAccountRecords).get(), isEmpty);
    expect(await db.select(db.mediaCacheRecords).get(), isEmpty);
    expect(await db.hasCachedMedia(id), isFalse);
    expect(File('${dir.path}/cache/$id.jpg').existsSync(), isFalse);
  });

  test('the receipt store finds a synced photo in the media cache', () async {
    final cacheDir = await Directory('${dir.path}/cache-root').create();
    final media = MediaStore(directory: cacheDir);
    final id = (await media.cacheBytes(jpeg))!.id;
    final receipts = await Directory('${dir.path}/receipts').create();
    final store = ReceiptStore(root: () async => receipts, mediaStore: media);

    final file = await store.fileFor(id);
    expect(file, isNotNull);
    expect(file!.path, endsWith('$id.jpg'));
    expect(await store.fileFor('a' * 64), isNull);
  });
}

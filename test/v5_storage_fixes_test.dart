import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/features/backup/backup_files.dart';
import 'package:sundial/features/backup/backup_service.dart';
import 'package:sundial/features/media/journal_images.dart';
import 'package:sundial/models/journal_entry.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial/services/planner_repository.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:sqlite3/open.dart';

import 'support/media_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
    initializeTimeZones();
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late Directory root;
  late Directory mediaDir;
  late Directory journalDir;
  late AppDatabase database;
  final at = DateTime.utc(2026, 11, 9, 8);

  setUp(() async {
    root = await Directory.systemTemp.createTemp('sundial-v5-storage');
    mediaDir = Directory('${root.path}/media')..createSync(recursive: true);
    journalDir = Directory('${mediaDir.path}/journal')..createSync(recursive: true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => root.path,
    );
    database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    await database.seedDefaults();
  });

  tearDown(() async {
    await database.close();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      null,
    );
    if (root.existsSync()) await root.delete(recursive: true);
  });

  Future<File> seedMemoryWithPhoto({String id = 'beach', String name = 'beach.png'}) async {
    final photo = File('${journalDir.path}/$name')..writeAsBytesSync(tinyPng);
    await database.saveJournalEntry(
      JournalEntry(
        id: id,
        date: LocalDate.parse('2026-11-09'),
        text: 'Beach weekend',
        imagePaths: [photo.path],
        createdAt: at,
        updatedAt: at,
      ),
    );
    return photo;
  }

  test('a plan-only backup keeps local journal photo files and rows', () async {
    final photo = await seedMemoryWithPhoto();
    final service = BackupService(database, mediaDirectory: mediaDir);

    final exported = await service.exportJson(includeMedia: false);
    final before = jsonDecode(exported) as Map<String, Object?>;
    expect(before['media'], isEmpty);
    expect(before['journalImages'], [
      {'entryId': 'beach', 'path': photo.path, 'position': 0},
    ]);

    await service.importJson(exported);

    expect(photo.existsSync(), isTrue);
    final memory = (await database.readJournalEntries()).single;
    expect(memory.imagePaths, [photo.path]);
    expect(await database.readJournalImagePaths('beach'), [photo.path]);
    expect(await database.select(database.journalImageRecords).get(), hasLength(1));
  });

  test('deleting a memory removes its photo rows, file and backup entry', () async {
    final photo = await seedMemoryWithPhoto();
    final service = BackupService(database, mediaDirectory: mediaDir);
    final before = jsonDecode(await service.exportJson()) as Map<String, Object?>;
    expect((before['media'] as Map).keys, contains(photo.path));
    expect(before['journalImages'], [
      {'entryId': 'beach', 'path': photo.path, 'position': 0},
    ]);

    await PlannerRepository(database).deleteJournalEntry('beach');

    expect(await database.readJournalImagePaths('beach'), isEmpty);
    expect(await database.select(database.journalImageRecords).get(), isEmpty);
    expect(photo.existsSync(), isFalse);

    final exported = await service.exportJson();
    final after = jsonDecode(exported) as Map<String, Object?>;
    expect(after['journalImages'], isEmpty);
    expect(after['media'], isEmpty);
    expect(exported, isNot(contains(photo.path)));
  });

  test('backup text limit covers the largest export and photo cap fits media cap', () {
    const expectedEncoded = ((BackupService.maxBackupMediaBytes + 2) ~/ 3) * 4;
    expect(BackupService.maxBackupMediaEncodedBytes, expectedEncoded);
    expect(maxBackupTextBytes, greaterThanOrEqualTo(expectedEncoded + 1024 * 1024));
    expect(maxJournalImageBytes, lessThan(BackupService.maxBackupMediaEntryBytes));
  });
}

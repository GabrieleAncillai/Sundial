import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/features/backup/backup_service.dart';
import 'package:sundial/features/media/media_store.dart';
import 'package:sundial/models/app_icon_style.dart';
import 'package:sundial/models/app_settings.dart';
import 'package:sundial/models/home_item.dart';
import 'package:sundial/models/home_reference.dart';
import 'package:sundial/models/journal_entry.dart';
import 'package:sundial/models/local_identity.dart';
import 'package:sundial/models/paired_device.dart';
import 'package:sundial/models/reminder.dart';
import 'package:sundial/models/shopping_item.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:sqlite3/open.dart';

import 'support/media_fixture.dart';

void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
    initializeTimeZones();
    // The round-trip test deliberately keeps a source and target database.
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late AppDatabase source;

  setUp(() async {
    source = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    await source.seedDefaults();
  });

  tearDown(() => source.close());

  Future<void> seedRealData(AppDatabase database) async {
    final now = DateTime.utc(2026, 11, 1, 8);
    await database.saveTag(const Tag(id: 'job-a', spaceId: 'work', name: 'Job A', colorValue: 0xFF4A6FA5));
    await database.saveTag(const Tag(id: 'old-tag', name: 'Old', colorValue: 0xFF8A5A5A));
    await database.saveJournalEntry(
      JournalEntry(
        id: 'shave',
        date: LocalDate.parse('2026-11-09'),
        text: 'Shaved my beard\n\nFresh start\n\nBathroom',
        tagIds: const {'job-a'},
        createdAt: now,
        updatedAt: now,
      ),
    );
    await database.saveContext(
      const PlannerContext(
        id: 'cafe',
        spaceId: 'work',
        name: 'Cafe',
        colorValue: 0xFF2F7ED8,
        icon: 'local_cafe',
      ),
    );
    await database.saveProject(
      const Project(
        id: 'reno',
        spaceId: 'work',
        contextId: 'cafe',
        name: 'Renovation',
        colorValue: 0xFF2FA98F,
        icon: 'build',
      ),
    );
    await database.saveHabit(
      const Habit(
        id: 'walk',
        spaceId: 'personal',
        name: 'Walk',
        colorValue: 0xFF00AA00,
        targetCount: 3,
        targetPeriod: HabitTargetPeriod.month,
        weekdays: {1, 3, 5},
      ),
    );
    await database.setHabitCompletionCount('walk', LocalDate.parse('2026-11-09'), 2);
    await database.saveEntry(
      Entry(
        id: 'bins',
        spaceId: 'home',
        title: 'Bins',
        notes: 'Tuesday night',
        date: LocalDate.parse('2026-11-09'),
        dueDate: LocalDate.parse('2026-11-12'),
        allDay: true,
        tagIds: const {'old-tag'},
        recurrence: const RecurrenceRule(frequency: RecurrenceFrequency.weekly, weekdays: {1}),
        createdAt: now,
        updatedAt: now,
      ),
    );
    await database.saveEntry(
      Entry(
        id: 'shift',
        spaceId: 'work',
        title: 'Late shift',
        date: LocalDate.parse('2026-11-09'),
        startMinute: 23 * 60,
        endMinute: 24 * 60,
        timeZone: 'America/New_York',
        contextId: 'cafe',
        projectId: 'reno',
        icon: 'water_damage',
        priority: EntryPriority.medium,
        tagIds: const {'job-a'},
        status: EntryStatus.done,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await database.startTimeEntry(entryId: 'shift', at: now);
    final stopped = await database.stopTimeEntry('shift', at: now.add(const Duration(minutes: 60)));
    await database.updateTimeEntry(
      stopped!.id,
      endedAt: now.add(const Duration(minutes: 30)),
      note: 'Corrected after the fact',
    );
    await database.saveEntry(
      Entry(
        id: 'old-entry',
        spaceId: 'personal',
        title: 'Old note',
        date: LocalDate.parse('2026-11-08'),
        allDay: true,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await database.softDeleteEntry('old-entry');
    await database.softDeleteTag('old-tag');
    await database.setOccurrenceCompleted('bins', LocalDate.parse('2026-11-09'), completed: true);
    await database.saveRemindersForEntry('shift', const [
      Reminder(id: 'shift:15', entryId: 'shift', offsetMinutes: 15),
      Reminder(id: 'shift:60', entryId: 'shift', offsetMinutes: 60),
      Reminder(id: 'shift:at:1200', entryId: 'shift', offsetMinutes: 0, timeMinute: 20 * 60),
    ]);
    await database.saveShiftPattern(
      ShiftPattern(
        id: 'rotation',
        spaceId: 'work',
        name: 'Rotation',
        timeZone: 'Europe/Madrid',
        cycleDays: 14,
        anchorDate: LocalDate.parse('2026-11-09'),
        slots: const [
          ShiftSlot(dayIndex: 0, label: 'Open', startMinute: 540, endMinute: 900),
          ShiftSlot(dayIndex: 5, label: 'Long', startMinute: 600, endMinute: 1380),
        ],
        exceptions: [
          ShiftException(
            date: LocalDate.parse('2026-11-14'),
            type: ShiftExceptionType.override,
            startMinute: 480,
            endMinute: 720,
            note: 'Training',
          ),
        ],
      ),
    );
    await database.writeSetting('themeMode', 'dark');
    await database.writeSetting('locale', 'es');
    await database.writeSetting('weekStart', '7');
    await database.saveHomeItem(
      const HomeItem(
        id: 'rice',
        groupId: 'rice',
        name: 'Rice',
        description: 'Long-grain rice',
        icon: 'rice',
        colorValue: 0xFFB07D5C,
        catalogId: 'catalog-long-grain-rice',
        category: 'Food & pantry',
        categoryId: 'home-food',
        location: 'Kitchen',
        locationIds: ['home-loc-kitchen'],
        quantity: 2,
        unit: 'kg',
        unitId: 'home-unit-kg',
        packSize: '1 kg bag',
        minQuantity: 1,
        expiresAt: LocalDate(2027, 1, 1),
        reorderLevel: 1,
      ),
    );
    await database.saveShoppingItem(
      const ShoppingItem(
        id: 'rice-buy',
        name: 'Rice',
        quantity: 3,
        unit: 'kg',
        homeItemId: 'rice',
        position: 2,
      ),
    );
    await database.adjustHomeQuantity('rice', 2, note: 'Weekend shop');
    await database.saveEntry(
      Entry(
        id: 'boiler',
        spaceId: 'home',
        title: 'Boiler service',
        date: LocalDate.parse('2026-11-09'),
        allDay: true,
        repeatAfterCompletionDays: 30,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await database.completeMaintenanceEntry(
      'boiler',
      LocalDate.parse('2026-11-10'),
      note: 'Replaced the filter',
      durationMinutes: 60,
    );
  }

  test('backups exclude the pairing identity, certificates and shared keys', () async {
    final now = DateTime.utc(2026, 11, 1, 8);
    await source.saveIdentity(
      LocalIdentity(
        deviceId: 'self',
        deviceName: 'Linux',
        username: 'tester',
        pinSalt: 'c2FsdA==',
        pinHash: 'cGluaGFzaA==',
        certificatePem: '-----BEGIN CERTIFICATE-----\nsecret\n-----END CERTIFICATE-----',
        privateKeyPem: '-----BEGIN PRIVATE KEY-----\nsecret\n-----END PRIVATE KEY-----',
        mcpToken: 'mcp-secret',
        createdAt: now,
        updatedAt: now,
      ),
    );
    await source.savePairedDevice(
      PairedDevice(
        id: 'phone',
        name: 'Phone',
        username: 'tester',
        certificateFingerprint: 'a' * 64,
        sharedKey: 'c2hhcmVkLXNlY3JldA==',
        host: '192.0.2.20',
        port: 8766,
        createdAt: now,
        updatedAt: now,
      ),
    );

    final exported = await BackupService(source).exportJson();
    final payload = jsonDecode(exported) as Map<String, dynamic>;
    expect(payload['schemaVersion'], 23);
    expect(payload.containsKey('identity'), isFalse);
    expect(payload.containsKey('pairedDevices'), isFalse);
    expect(exported, isNot(contains('cGluaGFzaA==')));
    expect(exported, isNot(contains('c2hhcmVkLXNlY3JldA==')));
    expect(exported, isNot(contains('BEGIN PRIVATE KEY')));

    final target = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    addTearDown(target.close);
    await BackupService(target).importJson(exported);
    expect(await target.readIdentity(), isNull);
    expect(await target.readPairedDevices(), isEmpty);
  });

  test('export, clear and import round-trips every table', () async {
    await seedRealData(source);
    final exported = await BackupService(source).exportJson();

    final target = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    addTearDown(target.close);
    await BackupService(target).importJson(exported);

    final before = Map<String, Object?>.from(jsonDecode(exported) as Map);
    final after = Map<String, Object?>.from(jsonDecode(await BackupService(target).exportJson()) as Map);
    before.remove('exportedAt');
    after.remove('exportedAt');

    expect(after, before);
    final habit = (await target.watchHabits().first).single;
    expect(habit.weekdays, {1, 3, 5});
    expect(habit.targetPeriod, HabitTargetPeriod.month);
    expect(habit.targetCount, 3);
    expect((await target.watchHabitCompletions().first)['walk']?[LocalDate.parse('2026-11-09')], 2);
    expect((await target.readEntry('bins'))?.dueDate, LocalDate.parse('2026-11-12'));
    final journal = (await target.readJournalEntries()).single;
    expect(journal.text, 'Shaved my beard\n\nFresh start\n\nBathroom');
    expect(journal.tagIds, {'job-a'});
    final trackedAt = DateTime.utc(2026, 11, 1, 8);
    final sessions = await target.readTimeEntriesBetween(trackedAt, trackedAt.add(const Duration(hours: 2)));
    expect(sessions.single.durationAt(trackedAt), const Duration(minutes: 30));
    expect(sessions.single.editedAt, isNotNull);
    expect(sessions.single.note, 'Corrected after the fact');
  });

  test('imports a pre-v21 memory by folding its title, body, place and amount', () async {
    final payload = <String, Object?>{
      'app': 'sundial',
      'schemaVersion': 20,
      'spaces': <Object?>[],
      'entries': <Object?>[],
      'journalEntries': [
        {
          'id': 'legacy',
          'date': '2026-11-09',
          'title': 'Shaved my beard',
          'body': 'Fresh start',
          'place': 'Bathroom',
          'amount': 12.5,
          'currency': '€',
          'createdAt': '2026-11-09T08:00:00.000Z',
          'updatedAt': '2026-11-09T08:00:00.000Z',
        },
      ],
    };
    final target = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    addTearDown(target.close);
    await target.seedDefaults();

    await BackupService(target).importJson(jsonEncode(payload));

    final memory = (await target.readJournalEntries()).single;
    expect(memory.text, 'Shaved my beard\n\nFresh start\n\nBathroom\n\n€12.50');
  });

  test('accepts a schema v19 session without the correction marker', () async {
    await seedRealData(source);
    final payload = jsonDecode(await BackupService(source).exportJson()) as Map<String, Object?>;
    payload['schemaVersion'] = 19;
    for (final row in (payload['timeEntries'] as List).cast<Map<String, Object?>>()) {
      row.remove('editedAt');
    }

    final target = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    addTearDown(target.close);
    await BackupService(target).importJson(jsonEncode(payload));

    final trackedAt = DateTime.utc(2026, 11, 1, 8);
    final sessions = await target.readTimeEntriesBetween(trackedAt, trackedAt.add(const Duration(hours: 2)));
    expect(sessions.single.durationAt(trackedAt), const Duration(minutes: 30));
    expect(sessions.single.editedAt, isNull);
  });

  test('finish and guard preferences survive a backup round-trip', () async {
    await source.writeSetting(SettingsKeys.finishBehavior, TimeFinishBehavior.complete.name);
    await source.writeSetting(SettingsKeys.runawayWarnHours, '4');
    await source.writeSetting(SettingsKeys.autoPauseAtMidnight, 'true');

    final target = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    addTearDown(target.close);
    await BackupService(target).importJson(await BackupService(source).exportJson());

    final values = await target.readSettings();
    expect(values[SettingsKeys.finishBehavior], 'complete');
    expect(values[SettingsKeys.runawayWarnHours], '4');
    expect(values[SettingsKeys.autoPauseAtMidnight], 'true');
    final settings = AppSettings.fromMap(values);
    expect(settings.finishBehavior, TimeFinishBehavior.complete);
    expect(settings.runawayWarnHours, 4);
    expect(settings.autoPauseAtMidnight, isTrue);
  });

  test('a UTC-timed entry survives a backup round-trip', () async {
    final now = DateTime.utc(2026, 11, 1, 8);
    final date = LocalDate.parse('2026-11-10');
    await source.saveEntry(
      Entry(
        id: 'utc',
        spaceId: 'personal',
        title: 'UTC meeting',
        date: date,
        startMinute: 15 * 60,
        endMinute: 16 * 60,
        timeZone: 'UTC',
        createdAt: now,
        updatedAt: now,
      ),
    );

    final exported = await BackupService(source).exportJson();
    final target = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    addTearDown(target.close);
    await BackupService(target).importJson(exported);

    final occurrences = await target.watchEntriesBetween(date, date, 'UTC').first;
    expect(occurrences.single.entry.timeZone, 'UTC');
  });

  test('backups embed and restore sticker media', () async {
    final mediaDir = await Directory.systemTemp.createTemp('sundial-media');
    addTearDown(() => mediaDir.delete(recursive: true));
    final sticker = File('${mediaDir.path}/cafe.png')..writeAsBytesSync([1, 2, 3, 4]);
    await source.saveContext(
      PlannerContext(
        id: 'cafe',
        spaceId: 'work',
        name: 'Cafe',
        colorValue: 0xFF2F7ED8,
        imagePath: sticker.path,
      ),
    );

    final exported = await BackupService(source, mediaDirectory: mediaDir).exportJson();
    final payload = jsonDecode(exported) as Map<String, Object?>;
    expect((payload['media'] as Map).keys, contains(sticker.path));

    final restoreDir = await Directory.systemTemp.createTemp('sundial-media-restore');
    addTearDown(() => restoreDir.delete(recursive: true));
    // Media from the plan being replaced must not survive the import.
    final stale = File('${restoreDir.path}/old-sticker.png')..writeAsBytesSync([9, 9]);
    // A file the plan never referenced is not ours to delete.
    final orphan = File('${restoreDir.path}/orphan.png')..writeAsBytesSync([8, 8]);
    final target = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    addTearDown(target.close);
    await target.seedDefaults();
    await target.saveContext(
      PlannerContext(id: 'old', spaceId: 'work', name: 'Old', colorValue: 0xFF000000, imagePath: stale.path),
    );
    await BackupService(target, mediaDirectory: restoreDir).importJson(exported);

    final restored = (await target.watchContexts().first).single;
    expect(restored.imagePath, isNotNull);
    expect(restored.imagePath, startsWith(restoreDir.path));
    expect(File(restored.imagePath!).readAsBytesSync(), [1, 2, 3, 4]);
    expect(stale.existsSync(), isFalse);
    expect(orphan.existsSync(), isTrue);
  });

  test('a memory photo survives export and restore', () async {
    final sourceMedia = await Directory.systemTemp.createTemp('sundial-journal-media');
    final restoreMedia = await Directory.systemTemp.createTemp('sundial-journal-restore');
    final pictures = await Directory.systemTemp.createTemp('sundial-journal-pictures');
    addTearDown(() async {
      for (final directory in [sourceMedia, restoreMedia, pictures]) {
        if (directory.existsSync()) await directory.delete(recursive: true);
      }
    });
    final source = AppDatabase(
      NativeDatabase.memory(),
      defaultTimeZone: 'Europe/Madrid',
      mediaStore: MediaStore(directory: sourceMedia),
    );
    addTearDown(source.close);
    await source.seedDefaults();
    final photo = await writePng(pictures, 'beach.png', tinyPng);
    final capturedAt = DateTime.utc(2026, 11, 9, 8);
    await source.saveJournalEntry(
      JournalEntry(
        id: 'beach',
        date: LocalDate.parse('2026-11-09'),
        text: 'Beach weekend',
        imagePaths: [photo.path],
        createdAt: capturedAt,
        updatedAt: capturedAt,
      ),
    );

    final exported = await BackupService(source, mediaDirectory: sourceMedia).exportJson();
    final payload = jsonDecode(exported) as Map<String, Object?>;
    expect((payload['media'] as Map).keys, contains(photo.path));
    expect(payload['journalImages'], [
      {'entryId': 'beach', 'path': photo.path, 'position': 0},
    ]);

    final target = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    addTearDown(target.close);
    await target.seedDefaults();
    await BackupService(target, mediaDirectory: restoreMedia).importJson(exported);

    final memory = (await target.readJournalEntries()).single;
    expect(memory.text, 'Beach weekend');
    expect(memory.imagePaths, hasLength(1));
    expect(memory.imagePaths.single, startsWith(restoreMedia.path));
    expect(File(memory.imagePaths.single).readAsBytesSync(), tinyPng);
  });

  test('v15 backups carry image ids and rebuild the local media index', () async {
    final sourceMedia = await Directory.systemTemp.createTemp('sundial-backup-source');
    final restoreMedia = await Directory.systemTemp.createTemp('sundial-backup-restore');
    final pictures = await Directory.systemTemp.createTemp('sundial-backup-pictures');
    addTearDown(() async {
      for (final directory in [sourceMedia, restoreMedia, pictures]) {
        if (directory.existsSync()) await directory.delete(recursive: true);
      }
    });
    final sourceDb = AppDatabase(
      NativeDatabase.memory(),
      defaultTimeZone: 'Europe/Madrid',
      mediaStore: MediaStore(directory: sourceMedia),
    );
    addTearDown(sourceDb.close);
    await sourceDb.seedDefaults();
    final contextFile = await writePng(pictures, 'cafe.png', tinyPng);
    final projectFile = await writePng(pictures, 'reno.png', secondPng);
    await sourceDb.saveContext(
      PlannerContext(
        id: 'cafe',
        spaceId: 'work',
        name: 'Cafe',
        colorValue: 0xFF2F7ED8,
        imagePath: contextFile.path,
      ),
    );
    await sourceDb.saveProject(
      Project(
        id: 'reno',
        spaceId: 'work',
        contextId: 'cafe',
        name: 'Renovation',
        colorValue: 0xFF2FA98F,
        imagePath: projectFile.path,
      ),
    );

    final exported = await BackupService(sourceDb, mediaDirectory: sourceMedia).exportJson();
    final payload = jsonDecode(exported) as Map<String, Object?>;
    expect(payload['schemaVersion'], 23);
    expect(jsonEncode(payload), isNot(contains('media_cache_records')));
    final contexts = (payload['contexts'] as List).cast<Map<String, Object?>>();
    expect(contexts.single['imageMediaId'], MediaStore.hashBytes(tinyPng));
    final projects = (payload['projects'] as List).cast<Map<String, Object?>>();
    expect(projects.single['imageMediaId'], MediaStore.hashBytes(secondPng));
    expect((payload['media'] as Map).keys, containsAll([contextFile.path, projectFile.path]));

    final targetDb = AppDatabase(
      NativeDatabase.memory(),
      defaultTimeZone: 'Europe/Madrid',
      mediaStore: MediaStore(directory: restoreMedia),
    );
    addTearDown(targetDb.close);
    await BackupService(targetDb, mediaDirectory: restoreMedia).importJson(exported);

    final restoredContext = (await targetDb.watchContexts().first).single;
    expect(restoredContext.imagePath, startsWith(restoreMedia.path));
    expect(File(restoredContext.imagePath!).readAsBytesSync(), tinyPng);
    final restoredProject = (await targetDb.watchProjects().first).single;
    expect(File(restoredProject.imagePath!).readAsBytesSync(), secondPng);
    final rawContext = (await targetDb.select(targetDb.contextRecords).get()).single;
    expect(rawContext.imageMediaId, MediaStore.hashBytes(tinyPng));

    final cache = await targetDb.select(targetDb.mediaCacheRecords).get();
    expect(cache.map((row) => row.mediaId).toSet(), {
      MediaStore.hashBytes(tinyPng),
      MediaStore.hashBytes(secondPng),
    });
    for (final row in cache) {
      expect(File(row.path).existsSync(), isTrue);
    }
  });

  test('a backup includes the cache when the display copy is gone', () async {
    final sourceMedia = await Directory.systemTemp.createTemp('sundial-backup-source');
    final pictures = await Directory.systemTemp.createTemp('sundial-backup-pictures');
    final restoreMedia = await Directory.systemTemp.createTemp('sundial-backup-restore');
    addTearDown(() async {
      for (final directory in [sourceMedia, pictures, restoreMedia]) {
        if (directory.existsSync()) await directory.delete(recursive: true);
      }
    });
    final sourceDb = AppDatabase(
      NativeDatabase.memory(),
      defaultTimeZone: 'Europe/Madrid',
      mediaStore: MediaStore(directory: sourceMedia),
    );
    addTearDown(sourceDb.close);
    await sourceDb.seedDefaults();
    final image = await writePng(pictures, 'cafe.png', tinyPng);
    await sourceDb.saveContext(
      PlannerContext(
        id: 'cafe',
        spaceId: 'work',
        name: 'Cafe',
        colorValue: 0xFF2F7ED8,
        imagePath: image.path,
      ),
    );
    final mediaId = MediaStore.hashBytes(tinyPng);
    await image.delete();

    final exported = await BackupService(sourceDb, mediaDirectory: sourceMedia).exportJson();
    final payload = jsonDecode(exported) as Map<String, Object?>;
    final cachePath = '${sourceMedia.path}/cache/$mediaId.png';
    expect((payload['media'] as Map).keys, contains(cachePath));

    final targetDb = AppDatabase(
      NativeDatabase.memory(),
      defaultTimeZone: 'Europe/Madrid',
      mediaStore: MediaStore(directory: restoreMedia),
    );
    addTearDown(targetDb.close);
    await BackupService(targetDb, mediaDirectory: restoreMedia).importJson(exported);

    final restored = (await targetDb.watchContexts().first).single;
    expect(restored.imagePath, isNotNull);
    expect(File(restored.imagePath!).readAsBytesSync(), tinyPng);
  });

  test('a v14 backup computes media ids from the restored bytes', () async {
    final sourceMedia = await Directory.systemTemp.createTemp('sundial-backup-source');
    final pictures = await Directory.systemTemp.createTemp('sundial-backup-pictures');
    final restoreMedia = await Directory.systemTemp.createTemp('sundial-backup-restore');
    addTearDown(() async {
      for (final directory in [sourceMedia, pictures, restoreMedia]) {
        if (directory.existsSync()) await directory.delete(recursive: true);
      }
    });
    final sourceDb = AppDatabase(
      NativeDatabase.memory(),
      defaultTimeZone: 'Europe/Madrid',
      mediaStore: MediaStore(directory: sourceMedia),
    );
    addTearDown(sourceDb.close);
    await sourceDb.seedDefaults();
    final image = await writePng(pictures, 'cafe.png', tinyPng);
    await sourceDb.saveContext(
      PlannerContext(
        id: 'cafe',
        spaceId: 'work',
        name: 'Cafe',
        colorValue: 0xFF2F7ED8,
        imagePath: image.path,
      ),
    );

    final payload = jsonDecode(
      await BackupService(sourceDb, mediaDirectory: sourceMedia).exportJson(),
    ) as Map<String, Object?>;
    payload['schemaVersion'] = 14;
    for (final row in (payload['contexts'] as List).cast<Map<String, Object?>>()) {
      row.remove('imageMediaId');
    }
    for (final row in (payload['projects'] as List).cast<Map<String, Object?>>()) {
      row.remove('imageMediaId');
    }

    final targetDb = AppDatabase(
      NativeDatabase.memory(),
      defaultTimeZone: 'Europe/Madrid',
      mediaStore: MediaStore(directory: restoreMedia),
    );
    addTearDown(targetDb.close);
    await BackupService(targetDb, mediaDirectory: restoreMedia).importJson(jsonEncode(payload));

    final raw = (await targetDb.select(targetDb.contextRecords).get()).single;
    expect(raw.imageMediaId, MediaStore.hashBytes(tinyPng));
    expect((await targetDb.watchContexts().first).single.imagePath, isNotNull);
    final cache = await targetDb.select(targetDb.mediaCacheRecords).get();
    expect(cache.single.mediaId, MediaStore.hashBytes(tinyPng));
  });

  test('restores over a populated database', () async {
    await seedRealData(source);
    final exported = await BackupService(source).exportJson();

    final target = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    addTearDown(target.close);
    await target.seedDefaults();
    await target.saveEntry(
      Entry(
        id: 'stale',
        spaceId: 'personal',
        title: 'Stale row',
        date: LocalDate.parse('2026-11-01'),
        allDay: true,
        createdAt: DateTime.utc(2026, 11, 1),
        updatedAt: DateTime.utc(2026, 11, 1),
      ),
    );

    await BackupService(target).importJson(exported);

    expect(await target.readEntry('stale'), isNull);
    final before = Map<String, Object?>.from(jsonDecode(exported) as Map);
    final after = Map<String, Object?>.from(jsonDecode(await BackupService(target).exportJson()) as Map);
    before.remove('exportedAt');
    after.remove('exportedAt');
    expect(after, before);
  });

  test('a restored unit with an unknown kind falls back to other', () async {
    final exported = await BackupService(source).exportJson();
    final payload = jsonDecode(exported) as Map<String, Object?>;
    final units = (payload['homeUnits']! as List<Object?>).cast<Map<String, Object?>>();
    final modifiedId = units.first['id']! as String;
    units.first['kind'] = 'not-a-kind';

    final target = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    addTearDown(target.close);
    await BackupService(target).importJson(jsonEncode(payload));

    final restored = await target.watchHomeUnits().first;
    expect(restored, isNotEmpty);
    expect(restored.firstWhere((unit) => unit.id == modifiedId).kind, HomeUnitKind.other);
  });

  test('accepts a schema v9 backup', () async {
    await seedRealData(source);
    final payload = jsonDecode(await BackupService(source).exportJson()) as Map<String, Object?>;
    payload['schemaVersion'] = 9;

    final target = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    addTearDown(target.close);
    await BackupService(target).importJson(jsonEncode(payload));

    expect((await target.watchContexts().first).single.id, 'cafe');
    expect(
      (await target
          .watchEntriesBetween(LocalDate.parse('2026-11-09'), LocalDate.parse('2026-11-09'), 'Europe/Madrid')
          .first),
      isNotEmpty,
    );
  });

  test('accepts a schema v15 habit without the new fields', () async {
    await source.saveHabit(
      const Habit(
        id: 'walk',
        spaceId: 'personal',
        name: 'Walk',
        colorValue: 0xFF00AA00,
        targetCount: 3,
        weekdays: {1, 3, 5},
      ),
    );
    await source.setHabitCompleted('walk', LocalDate.parse('2026-11-09'), completed: true);
    final payload = jsonDecode(await BackupService(source).exportJson()) as Map<String, Object?>;
    payload['schemaVersion'] = 15;
    for (final row in (payload['habits'] as List).cast<Map<String, Object?>>()) {
      row.remove('targetPeriod');
      row['targetPerWeek'] = row.remove('targetCount');
    }
    for (final row in (payload['habitCompletions'] as List).cast<Map<String, Object?>>()) {
      row.remove('checkInCount');
    }

    final target = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    addTearDown(target.close);
    await BackupService(target).importJson(jsonEncode(payload));

    final habit = (await target.watchHabits().first).single;
    expect(habit.targetPeriod, HabitTargetPeriod.week);
    expect(habit.targetCount, 3);
    expect((await target.watchHabitCompletions().first)['walk']?[LocalDate.parse('2026-11-09')], 1);
  });

  test('rejects a corrupt file without touching existing data', () async {
    await source.saveEntry(
      Entry(
        id: 'keep',
        spaceId: 'home',
        title: 'Keep me',
        date: LocalDate.parse('2026-11-09'),
        allDay: true,
        createdAt: DateTime.utc(2026, 11, 1),
        updatedAt: DateTime.utc(2026, 11, 1),
      ),
    );

    await expectLater(BackupService(source).importJson('{not json'), throwsA(isA<BackupFormatException>()));

    final entries = await source
        .watchEntriesBetween(LocalDate.parse('2026-11-09'), LocalDate.parse('2026-11-09'), 'Europe/Madrid')
        .first;
    expect(entries.single.entry.id, 'keep');
  });

  test('rejects a backup missing its required lists without touching existing data', () async {
    await source.saveEntry(
      Entry(
        id: 'keep',
        spaceId: 'home',
        title: 'Keep me',
        date: LocalDate.parse('2026-11-09'),
        allDay: true,
        createdAt: DateTime.utc(2026, 11, 1),
        updatedAt: DateTime.utc(2026, 11, 1),
      ),
    );
    final payload = jsonDecode(await BackupService(source).exportJson()) as Map<String, Object?>;
    payload.remove('entries');

    await expectLater(
      BackupService(source).importJson(jsonEncode(payload)),
      throwsA(isA<BackupFormatException>()),
    );

    final entries = await source
        .watchEntriesBetween(LocalDate.parse('2026-11-09'), LocalDate.parse('2026-11-09'), 'Europe/Madrid')
        .first;
    expect(entries.single.entry.id, 'keep');
  });

  test('rejects a future schema version without touching existing data', () async {
    await source.saveEntry(
      Entry(
        id: 'keep',
        spaceId: 'home',
        title: 'Keep me',
        date: LocalDate.parse('2026-11-09'),
        allDay: true,
        createdAt: DateTime.utc(2026, 11, 1),
        updatedAt: DateTime.utc(2026, 11, 1),
      ),
    );
    final payload = jsonDecode(await BackupService(source).exportJson()) as Map<String, Object?>;
    payload['schemaVersion'] = 999;

    await expectLater(
      BackupService(source).importJson(jsonEncode(payload)),
      throwsA(isA<BackupVersionException>()),
    );

    final entries = await source
        .watchEntriesBetween(LocalDate.parse('2026-11-09'), LocalDate.parse('2026-11-09'), 'Europe/Madrid')
        .first;
    expect(entries.single.entry.id, 'keep');
  });

  test('rolls back when a row is malformed mid-import', () async {
    await source.saveEntry(
      Entry(
        id: 'keep',
        spaceId: 'home',
        title: 'Keep me',
        date: LocalDate.parse('2026-11-09'),
        allDay: true,
        createdAt: DateTime.utc(2026, 11, 1),
        updatedAt: DateTime.utc(2026, 11, 1),
      ),
    );
    final payload = jsonDecode(await BackupService(source).exportJson()) as Map<String, Object?>;
    final entries = payload['entries']! as List<Object?>;
    (entries.single! as Map<String, Object?>)['title'] = 42;

    await expectLater(
      BackupService(source).importJson(jsonEncode(payload)),
      throwsA(isA<BackupFormatException>()),
    );

    final loaded = await source
        .watchEntriesBetween(LocalDate.parse('2026-11-09'), LocalDate.parse('2026-11-09'), 'Europe/Madrid')
        .first;
    expect(loaded.single.entry.id, 'keep');
  });

  test('rejects unknown enum names and recurrence JSON before writing', () async {
    await source.saveEntry(
      Entry(
        id: 'keep',
        spaceId: 'home',
        title: 'Keep me',
        date: LocalDate.parse('2026-11-09'),
        allDay: true,
        createdAt: DateTime.utc(2026, 11, 1),
        updatedAt: DateTime.utc(2026, 11, 1),
      ),
    );

    for (final mutate in <void Function(Map<String, Object?>)>[
      (row) => row['priority'] = 'urgent',
      (row) => row['kind'] = 'chore',
      (row) => row['status'] = 'pending',
      (row) => row['timeZone'] = 'Mars/Olympus',
      (row) => row['recurrenceJson'] = '{"frequency":"hourly"}',
      // Shapes that pass the field-by-field checks but cannot become an Entry.
      (row) => row['startMinute'] = 9 * 60,
      (row) => row['dateKey'] = 20261340,
      (row) => row['repeatAfterCompletionDays'] = 0,
    ]) {
      final payload = jsonDecode(await BackupService(source).exportJson()) as Map<String, Object?>;
      final entries = payload['entries']! as List<Object?>;
      mutate(entries.single! as Map<String, Object?>);

      await expectLater(
        BackupService(source).importJson(jsonEncode(payload)),
        throwsA(isA<BackupFormatException>()),
      );
      final loaded = await source
          .watchEntriesBetween(LocalDate.parse('2026-11-09'), LocalDate.parse('2026-11-09'), 'Europe/Madrid')
          .first;
      expect(loaded.single.entry.id, 'keep');
      expect(loaded.single.entry.priority, EntryPriority.none);
    }
  });

  test('upgrades a v3 payload and leaves device-local settings behind', () async {
    await source.writeSetting('appLockEnabled', 'true');
    await source.writeSetting('appLockPinSalt', 'c2FsdA==');
    await source.writeSetting('appLockPinHash', 'cGluaGFzaA==');
    final exported = jsonDecode(await BackupService(source).exportJson()) as Map<String, Object?>;
    expect(exported.containsKey('homePurchases'), isTrue);
    expect(jsonEncode(exported), isNot(contains('cGluaGFzaA==')));

    final legacy = <String, Object?>{
      'app': 'sundial',
      'schemaVersion': 3,
      'exportedAt': DateTime.utc(2026, 11, 1).toIso8601String(),
      'spaces': [
        {
          'id': 'personal',
          'name': 'Personal',
          'color': 0xFFB07D5C,
          'position': 0,
          'createdAt': DateTime.utc(2026, 11, 1).toIso8601String(),
          'updatedAt': DateTime.utc(2026, 11, 1).toIso8601String(),
        },
      ],
      'tags': <Object?>[],
      'entries': [
        {
          'id': 'old-v3',
          'spaceId': 'personal',
          'title': 'Imported from v3',
          'notes': '',
          'kind': 'task',
          'dateKey': 20261109,
          'endDateKey': null,
          'startMinute': null,
          'endMinute': null,
          'timeZone': null,
          'startAt': null,
          'endAt': null,
          'allDay': true,
          'status': 'open',
          'recurrenceJson': null,
          'createdAt': DateTime.utc(2026, 11, 1).toIso8601String(),
          'updatedAt': DateTime.utc(2026, 11, 1).toIso8601String(),
          'deletedAt': null,
        },
      ],
      'entryTags': <Object?>[],
      'completions': <Object?>[],
      'reminders': <Object?>[],
      'shiftPatterns': <Object?>[],
      'shiftSlots': <Object?>[],
      'shiftExceptions': <Object?>[],
      'settings': {
        'themeMode': 'dark',
        'appLockEnabled': 'true',
        'appLockPinSalt': 'c2FsdA==',
        'appLockPinHash': 'cGluaGFzaA==',
      },
    };

    final target = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    addTearDown(target.close);
    await BackupService(target).importJson(jsonEncode(legacy));

    final entry = await target.readEntry('old-v3');
    expect(entry?.readOnly, isFalse);
    expect(entry?.allDay, isTrue);
    final settings = await target.readSettings();
    expect(settings['themeMode'], 'dark');
    expect(settings.containsKey('appLockPinHash'), isFalse);
    expect(settings.containsKey('appLockEnabled'), isFalse);
  });

  test('excludes the sync dataset id from backups', () async {
    await source.writeSetting('syncDatasetId', 'source-dataset');
    final exported = await BackupService(source).exportJson();
    expect(exported, isNot(contains('source-dataset')));

    final target = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    addTearDown(target.close);
    await BackupService(target).importJson(exported);
    expect((await target.readSettings()).containsKey('syncDatasetId'), isFalse);
    expect(await target.ensureSyncDatasetId(), isNot('source-dataset'));
  });

  test('excludes the device-local sync port from backups', () async {
    await source.writeSetting('syncServerPort', '45678');
    final exported = await BackupService(source).exportJson();
    expect(exported, isNot(contains('syncServerPort')));

    final target = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    addTearDown(target.close);
    await BackupService(target).importJson(exported);
    expect((await target.readSettings()).containsKey('syncServerPort'), isFalse);
  });

  test('excludes the launcher icon choice from backups', () async {
    await source.writeSetting(SettingsKeys.appIconStyle, AppIconStyle.midnightMeridian.name);
    final exported = await BackupService(source).exportJson();
    expect(exported, isNot(contains(SettingsKeys.appIconStyle)));

    final target = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    addTearDown(target.close);
    await BackupService(target).importJson(exported);
    expect((await target.readSettings()).containsKey(SettingsKeys.appIconStyle), isFalse);
  });

  test('an import keeps the target device-local settings', () async {
    final target = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    addTearDown(target.close);
    await target.writeSetting('syncServerPort', '41234');
    await target.writeSetting(SettingsKeys.appIconStyle, AppIconStyle.midnightMeridian.name);
    await target.writeSetting('syncDatasetId', 'dataset-target');

    await BackupService(target).importJson(await BackupService(source).exportJson());

    final settings = await target.readSettings();
    expect(settings['syncServerPort'], '41234');
    expect(settings[SettingsKeys.appIconStyle], AppIconStyle.midnightMeridian.name);
    expect(settings['syncDatasetId'], 'dataset-target');
  });

  test('upgrades a v4 payload with home items and shopping', () async {
    final legacy = <String, Object?>{
      'app': 'sundial',
      'schemaVersion': 4,
      'exportedAt': DateTime.utc(2026, 11, 1).toIso8601String(),
      'spaces': [
        {
          'id': 'home',
          'name': 'Home',
          'color': 0xFF5B7F6B,
          'position': 0,
          'createdAt': DateTime.utc(2026, 11, 1).toIso8601String(),
          'updatedAt': DateTime.utc(2026, 11, 1).toIso8601String(),
        },
      ],
      'entries': <Object?>[],
      'homeItems': [
        {
          'id': 'soap',
          'name': 'Soap',
          'category': 'Bathroom',
          'location': 'Cabinet',
          'quantity': 4,
          'reorderLevel': 1,
          'unit': 'bars',
          'notes': '',
          'lastPurchasedAt': null,
          'createdAt': DateTime.utc(2026, 11, 1).toIso8601String(),
          'updatedAt': DateTime.utc(2026, 11, 1).toIso8601String(),
          'deletedAt': null,
        },
      ],
      'shoppingItems': [
        {
          'id': 'soap-buy',
          'name': 'Soap',
          'quantity': 2,
          'unit': 'bars',
          'checked': false,
          'note': '',
          'homeItemId': 'soap',
          'createdAt': DateTime.utc(2026, 11, 1).toIso8601String(),
          'updatedAt': DateTime.utc(2026, 11, 1).toIso8601String(),
          'deletedAt': null,
        },
      ],
    };

    final target = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    addTearDown(target.close);
    await BackupService(target).importJson(jsonEncode(legacy));

    final shopping = (await target.watchShoppingItems().first).single;
    expect(shopping.position, 0);
    expect(shopping.homeItemId, 'soap');
    expect(await target.readPurchaseHistory('soap'), isEmpty);
  });

  test('rejects payloads older than the supported upgrade window', () async {
    final legacy = <String, Object?>{'app': 'sundial', 'schemaVersion': 2, 'spaces': <Object?>[]};
    await expectLater(
      BackupService(source).importJson(jsonEncode(legacy)),
      throwsA(isA<BackupFormatException>()),
    );
  });

  test('rejects a malformed reminder or shift before clearing the old plan', () async {
    await source.saveEntry(
      Entry(
        id: 'shift',
        spaceId: 'work',
        title: 'Shift',
        date: LocalDate.parse('2026-11-09'),
        allDay: true,
        createdAt: DateTime.utc(2026, 11, 1),
        updatedAt: DateTime.utc(2026, 11, 1),
      ),
    );
    await source.saveRemindersForEntry('shift', const [
      Reminder(id: 'shift:15', entryId: 'shift', offsetMinutes: 15),
    ]);
    final payload = jsonDecode(await BackupService(source).exportJson()) as Map<String, Object?>;
    (payload['reminders']! as List<Object?>).cast<Map<String, Object?>>().single['timeMinute'] = -5;

    await expectLater(
      BackupService(source).importJson(jsonEncode(payload)),
      throwsA(isA<BackupFormatException>()),
    );
    final loaded = await source.readEntry('shift');
    expect(loaded, isNotNull);
    final reminders = await source.readRemindersForEntry('shift');
    expect(reminders.single.offsetMinutes, 15);
  });

  test('rejects a backup with too many embedded media files', () async {
    final payload = jsonDecode(await BackupService(source).exportJson()) as Map<String, Object?>;
    payload['media'] = {
      for (var index = 0; index <= BackupService.maxBackupMediaFiles; index++) 'k$index': 'AQ==',
    };
    await expectLater(
      BackupService(source).importJson(jsonEncode(payload)),
      throwsA(isA<BackupFormatException>()),
    );
  });

  test('strips network and automation switches from backup payloads', () async {
    await source.writeSetting(SettingsKeys.onlineEnabled, 'true');
    await source.writeSetting(SettingsKeys.syncEnabled, 'true');
    await source.writeSetting(SettingsKeys.mcpEnabled, 'true');
    await source.writeSetting(SettingsKeys.mcpWritesEnabled, 'true');
    await source.writeSetting(SettingsKeys.financeFxEnabled, 'true');
    await source.writeSetting(SettingsKeys.mcpPort, '9999');
    await source.writeSetting(SettingsKeys.developerOptions, 'true');

    final exported = await BackupService(source).exportJson();
    final payload = jsonDecode(exported) as Map<String, Object?>;
    final keys = (payload['settings']! as Map).keys.cast<String>().toSet();
    expect(keys, isNot(contains(SettingsKeys.onlineEnabled)));
    expect(keys, isNot(contains(SettingsKeys.syncEnabled)));
    expect(keys, isNot(contains(SettingsKeys.mcpEnabled)));
    expect(keys, isNot(contains(SettingsKeys.mcpWritesEnabled)));
    expect(keys, isNot(contains(SettingsKeys.financeFxEnabled)));
    expect(keys, isNot(contains(SettingsKeys.mcpPort)));
    expect(keys, isNot(contains(SettingsKeys.developerOptions)));
  });
}

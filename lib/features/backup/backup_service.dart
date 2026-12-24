import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../../models/finance.dart';
import '../../services/app_database.dart';
import '../media/media_store.dart';
import 'backup_files.dart';

class BackupFormatException implements Exception {
  const BackupFormatException(this.message);

  final String message;

  @override
  String toString() => 'BackupFormatException: $message';
}

/// Export exceeded a media cap. Manual backups report it; automatic backups
/// retry without media so a large photo library cannot silently stop backups.
class BackupMediaLimitException extends BackupFormatException {
  const BackupMediaLimitException(super.message);

  @override
  String toString() => 'BackupMediaLimitException: $message';
}

class BackupVersionException implements Exception {
  const BackupVersionException(this.version);

  final int version;

  @override
  String toString() => 'BackupVersionException: $version';
}

/// Versioned JSON export and a transactional, validated import.
///
/// The export is a readable document rather than a database copy: identifiers,
/// timestamps, IANA zones, recurrence rules and soft deletes are preserved so
/// a round trip is lossless.
class BackupService {
  BackupService(this._database, {this._mediaDirectory});

  static const appTag = 'sundial';
  static const currentSchemaVersion = 24;

  /// The oldest payload this build still upgrades. v1 and v2 are excluded on
  /// purpose: they predate timezone-aware entries and cannot be mapped safely.
  static const minimumSchemaVersion = 3;

  /// Bounds for media embedded in a backup. Without these a crafted payload
  /// could decode an unbounded number or size of files into memory and disk.
  static const maxBackupMediaFiles = 300;
  static const maxBackupMediaEntryBytes = 12 * 1024 * 1024;
  static const maxBackupMediaBytes = 64 * 1024 * 1024;

  /// Base64 expansion of [maxBackupMediaBytes]. The import and picker text
  /// limit in backup_files must stay above this plus JSON metadata so every
  /// backup this service can export can also be imported again.
  static const maxBackupMediaEncodedBytes = ((maxBackupMediaBytes + 2) ~/ 3) * 4;

  /// Secrets belong to this device. A backup must never carry pairing
  /// material to another install. The app-lock keys are legacy: the feature is
  /// gone, but older databases may still hold its hash, so keep stripping it.
  static const deviceLocalSettingKeys = {
    'appLockEnabled',
    'appLockPinSalt',
    'appLockPinHash',
    'appLockMisses',
    'appLockBlockedUntil',
    'syncDatasetId',
    'appIconStyle',
    'syncServerPort',
    // Network and automation switches must be chosen on this device. Restoring
    // a crafted backup must not start the LAN server, MCP endpoint or FX calls.
    'onlineEnabled',
    'syncEnabled',
    'mcpEnabled',
    'mcpWritesEnabled',
    'financeFxEnabled',
    'mcpPort',
    'developerOptions',
  };

  /// The stored literals for the finance string columns. They mirror the
  /// domain enums: `FinanceAmountMode.storage`, `FinanceWindowMode.name`,
  /// `FinancePosting.storage`, `FinanceOccurrenceStatus.storage` and the
  /// `fx_source` values in docs/finance §4.5.
  static const _amountModes = {'fixed', 'variable'};
  static const _windowModes = {'none', 'dayOfMonth', 'daysAfter'};
  static const _postingModes = {'auto', 'manual'};
  static const _occurrenceStatuses = {'upcoming', 'paid', 'skipped', 'auto_posted'};
  static const _fxSources = {'frankfurter', 'manual'};

  final AppDatabase _database;
  final Directory? _mediaDirectory;

  Future<Directory> _mediaDir() async {
    final override = _mediaDirectory;
    if (override != null) return override;
    final support = await getApplicationSupportDirectory();
    return Directory(p.join(support.path, 'media'));
  }

  Future<String> exportJson({bool includeMedia = true}) async {
    final spaces = await _database.select(_database.spaceRecords).get();
    final contexts = await _database.select(_database.contextRecords).get();
    final projects = await _database.select(_database.projectRecords).get();
    final habits = await _database.select(_database.habitRecords).get();
    final habitCompletions = await _database.select(_database.habitCompletionRecords).get();
    final timeEntries = await _database.select(_database.timeEntryRecords).get();
    final tags = await _database.select(_database.tagRecords).get();
    final entries = await _database.select(_database.entryRecords).get();
    final entryTags = await _database.select(_database.entryTagRecords).get();
    final journalEntries = await _database.select(_database.journalEntryRecords).get();
    final journalEntryTags = await _database.select(_database.journalEntryTagRecords).get();
    final completions = await _database.select(_database.completionRecords).get();
    final reminders = await _database.select(_database.reminderRecords).get();
    final patterns = await _database.select(_database.shiftPatternRecords).get();
    final slots = await _database.select(_database.shiftSlotRecords).get();
    final exceptions = await _database.select(_database.shiftExceptionRecords).get();
    final patternTags = await _database.select(_database.shiftPatternTagRecords).get();
    final checklistItems = await _database.select(_database.shiftChecklistItemRecords).get();
    final checklistCompletions = await _database.select(_database.shiftChecklistCompletionRecords).get();
    final homeCategories = await _database.select(_database.homeCategoryRecords).get();
    final homeLocations = await _database.select(_database.homeLocationRecords).get();
    final homeUnits = await _database.select(_database.homeUnitRecords).get();
    final homeItems = await _database.select(_database.homeItemRecords).get();
    final homeItemLocations = await _database.select(_database.homeItemLocationRecords).get();
    final shoppingItems = await _database.select(_database.shoppingItemRecords).get();
    final homePurchases = await _database.select(_database.homePurchaseRecords).get();
    final maintenanceLogs = await _database.select(_database.maintenanceLogRecords).get();
    final financeAccounts = await _database.select(_database.financeAccountRecords).get();
    final financeCategories = await _database.select(_database.financeCategoryRecords).get();
    final financeRecurring = await _database.select(_database.financeRecurringRecords).get();
    final financeOccurrences = await _database.select(_database.financeOccurrenceRecords).get();
    final financeTransactions = await _database.select(_database.financeTransactionRecords).get();
    // fx_rate_records is a reproducible, device-local cache (docs/finance §6.2).
    // Every transaction keeps the snapshot that matters, so a restored rate
    // would only masquerade as current data.
    final settings = await _database.select(_database.settingRecords).get();

    spaces.sort((a, b) {
      final byPosition = a.position.compareTo(b.position);
      return byPosition != 0 ? byPosition : a.id.compareTo(b.id);
    });
    contexts.sort((a, b) => a.id.compareTo(b.id));
    projects.sort((a, b) => a.id.compareTo(b.id));
    habits.sort((a, b) => a.id.compareTo(b.id));
    habitCompletions.sort((a, b) {
      final byHabit = a.habitId.compareTo(b.habitId);
      return byHabit != 0 ? byHabit : a.dateKey.compareTo(b.dateKey);
    });
    timeEntries.sort((a, b) => a.id.compareTo(b.id));
    tags.sort((a, b) => a.id.compareTo(b.id));
    entries.sort((a, b) => a.id.compareTo(b.id));
    entryTags.sort((a, b) {
      final byEntry = a.entryId.compareTo(b.entryId);
      return byEntry != 0 ? byEntry : a.tagId.compareTo(b.tagId);
    });
    journalEntries.sort((a, b) => a.id.compareTo(b.id));
    journalEntryTags.sort((a, b) {
      final byEntry = a.entryId.compareTo(b.entryId);
      return byEntry != 0 ? byEntry : a.tagId.compareTo(b.tagId);
    });
    completions.sort((a, b) {
      final byEntry = a.entryId.compareTo(b.entryId);
      return byEntry != 0 ? byEntry : a.dateKey.compareTo(b.dateKey);
    });
    reminders.sort((a, b) => a.id.compareTo(b.id));
    patterns.sort((a, b) => a.id.compareTo(b.id));
    slots.sort((a, b) => a.id.compareTo(b.id));
    exceptions.sort((a, b) => a.id.compareTo(b.id));
    patternTags.sort((a, b) {
      final byPattern = a.patternId.compareTo(b.patternId);
      return byPattern != 0 ? byPattern : a.tagId.compareTo(b.tagId);
    });
    checklistItems.sort((a, b) {
      final byPattern = a.patternId.compareTo(b.patternId);
      return byPattern != 0 ? byPattern : a.position.compareTo(b.position);
    });
    checklistCompletions.sort((a, b) {
      final byItem = a.itemId.compareTo(b.itemId);
      return byItem != 0 ? byItem : a.dateKey.compareTo(b.dateKey);
    });
    homeItems.sort((a, b) => a.id.compareTo(b.id));
    homeItemLocations.sort((a, b) {
      final byItem = a.homeItemId.compareTo(b.homeItemId);
      return byItem != 0 ? byItem : a.locationId.compareTo(b.locationId);
    });
    homeCategories.sort((a, b) => a.id.compareTo(b.id));
    homeLocations.sort((a, b) => a.id.compareTo(b.id));
    homeUnits.sort((a, b) => a.id.compareTo(b.id));
    shoppingItems.sort((a, b) => a.id.compareTo(b.id));
    homePurchases.sort((a, b) => a.id.compareTo(b.id));
    maintenanceLogs.sort((a, b) => a.id.compareTo(b.id));
    financeAccounts.sort((a, b) => a.id.compareTo(b.id));
    financeCategories.sort((a, b) => a.id.compareTo(b.id));
    financeRecurring.sort((a, b) => a.id.compareTo(b.id));
    financeOccurrences.sort((a, b) {
      final byTemplate = a.recurringId.compareTo(b.recurringId);
      return byTemplate != 0 ? byTemplate : a.occurrenceDateKey.compareTo(b.occurrenceDateKey);
    });
    financeTransactions.sort((a, b) => a.id.compareTo(b.id));
    settings.sort((a, b) => a.key.compareTo(b.key));

    final media = <String, String>{};
    var mediaBytesTotal = 0;
    Future<Uint8List?> addMediaFile(String path) async {
      if (!includeMedia) return null;
      if (media.containsKey(path)) return null;
      final file = File(path);
      if (!await file.exists()) return null;
      if (media.length >= maxBackupMediaFiles) {
        throw const BackupMediaLimitException('Backup contains too many media files');
      }
      final size = await file.length();
      if (size > maxBackupMediaEntryBytes) {
        throw const BackupMediaLimitException('A media file is too large for a backup');
      }
      if (mediaBytesTotal + size > maxBackupMediaBytes) {
        throw const BackupMediaLimitException('Backup media is too large');
      }
      final bytes = await file.readAsBytes();
      if (bytes.length > maxBackupMediaEntryBytes || mediaBytesTotal + bytes.length > maxBackupMediaBytes) {
        throw const BackupMediaLimitException('Backup media is too large');
      }
      mediaBytesTotal += bytes.length;
      media[path] = base64Encode(bytes);
      return bytes;
    }

    Directory? mediaDirectory;
    final journalImages = await _database.select(_database.journalImageRecords).get();
    final mediaIds = <String>{};
    final mediaIdByPath = <String, String>{};
    final coveredIds = <String>{};
    for (final row in contexts) {
      final mediaId = row.imageMediaId;
      if (mediaId != null) mediaIds.add(mediaId);
      final path = row.imagePath;
      if (mediaId == null || path == null || path.isEmpty) continue;
      if (isMediaId(mediaId)) mediaIdByPath.putIfAbsent(path, () => mediaId);
    }
    for (final row in projects) {
      final mediaId = row.imageMediaId;
      if (mediaId != null) mediaIds.add(mediaId);
      final path = row.imagePath;
      if (mediaId == null || path == null || path.isEmpty) continue;
      if (isMediaId(mediaId)) mediaIdByPath.putIfAbsent(path, () => mediaId);
    }
    // A receipt is content-addressed media with no display path of its own:
    // the transaction keeps only the id, so the cache copy is what a restore
    // needs.
    for (final row in financeTransactions) {
      final mediaId = row.attachmentMediaId;
      if (mediaId != null) mediaIds.add(mediaId);
    }
    for (final path in [
      for (final row in contexts) row.imagePath,
      for (final row in projects) row.imagePath,
      for (final row in journalImages) row.path,
    ]) {
      if (path == null || path.isEmpty || media.containsKey(path)) continue;
      final bytes = await addMediaFile(path);
      if (bytes != null && mediaIdByPath[path] == MediaStore.hashBytes(bytes)) {
        coveredIds.add(mediaIdByPath[path]!);
      }
    }
    // A row whose display copy is gone still needs its cache bytes in the
    // backup. The content-addressed cache is included under its own path; the
    // import computes the id from the bytes, so the key itself never syncs.
    for (final mediaId in mediaIds) {
      if (!isMediaId(mediaId) || coveredIds.contains(mediaId)) continue;
      final indexed = await (_database.select(
        _database.mediaCacheRecords,
      )..where((row) => row.mediaId.equals(mediaId))).getSingleOrNull();
      if (indexed != null && await File(indexed.path).exists()) {
        await addMediaFile(indexed.path);
        continue;
      }
      mediaDirectory ??= await _mediaDir();
      // The cache file may be PNG (stickers) or JPEG (receipts). Local
      // receipts captured before they were registered in the media cache live
      // under the receipts folder; pick those up too.
      final receiptDirectory = p.join(p.dirname(mediaDirectory.path), 'receipts');
      final candidates = <String>[
        for (final extension in const ['png', 'jpg'])
          p.join(mediaDirectory.path, 'cache', '$mediaId.$extension'),
        for (final extension in const ['png', 'jpg']) p.join(receiptDirectory, '$mediaId.$extension'),
      ];
      for (final path in candidates) {
        if (media.containsKey(path)) continue;
        if (await addMediaFile(path) != null) break;
      }
    }

    final payload = <String, Object?>{
      'app': appTag,
      'schemaVersion': currentSchemaVersion,
      'media': media,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'spaces': [
        for (final row in spaces)
          {
            'id': row.id,
            'name': row.name,
            'color': row.color,
            'position': row.position,
            'createdAt': _date(row.createdAt),
            'updatedAt': _date(row.updatedAt),
            'deletedAt': _nullableDate(row.deletedAt),
          },
      ],
      'tags': [
        for (final row in tags)
          {
            'id': row.id,
            'spaceId': row.spaceId,
            'name': row.name,
            'color': row.color,
            'icon': row.icon,
            'position': row.position,
            'createdAt': _date(row.createdAt),
            'updatedAt': _date(row.updatedAt),
            'deletedAt': _nullableDate(row.deletedAt),
          },
      ],
      'contexts': [
        for (final row in contexts)
          {
            'id': row.id,
            'spaceId': row.spaceId,
            'name': row.name,
            'description': row.description,
            'color': row.color,
            'icon': row.icon,
            'imagePath': row.imagePath,
            'imageMediaId': row.imageMediaId,
            'position': row.position,
            'createdAt': _date(row.createdAt),
            'updatedAt': _date(row.updatedAt),
            'deletedAt': _nullableDate(row.deletedAt),
          },
      ],
      'projects': [
        for (final row in projects)
          {
            'id': row.id,
            'spaceId': row.spaceId,
            'contextId': row.contextId,
            'name': row.name,
            'description': row.description,
            'color': row.color,
            'icon': row.icon,
            'imagePath': row.imagePath,
            'imageMediaId': row.imageMediaId,
            'position': row.position,
            'createdAt': _date(row.createdAt),
            'updatedAt': _date(row.updatedAt),
            'deletedAt': _nullableDate(row.deletedAt),
          },
      ],
      'habits': [
        for (final row in habits)
          {
            'id': row.id,
            'spaceId': row.spaceId,
            'contextId': row.contextId,
            'name': row.name,
            'description': row.description,
            'color': row.color,
            'icon': row.icon,
            'targetCount': row.targetPerWeek,
            'targetPeriod': row.targetPeriod,
            'weekdays': row.weekdays,
            'position': row.position,
            'archived': row.archived,
            'createdAt': _date(row.createdAt),
            'updatedAt': _date(row.updatedAt),
            'deletedAt': _nullableDate(row.deletedAt),
          },
      ],
      'habitCompletions': [
        for (final row in habitCompletions)
          {
            'habitId': row.habitId,
            'dateKey': row.dateKey,
            'checkInCount': row.checkInCount,
            'createdAt': _date(row.createdAt),
          },
      ],
      'timeEntries': [
        for (final row in timeEntries)
          {
            'id': row.id,
            'entryId': row.entryId,
            'occurrenceDateKey': row.occurrenceDateKey,
            'startedAt': _date(row.startedAt),
            'endedAt': _nullableDate(row.endedAt),
            'note': row.note,
            'createdAt': _date(row.createdAt),
            'editedAt': _nullableDate(row.editedAt),
          },
      ],
      'entries': [
        for (final row in entries)
          {
            'id': row.id,
            'spaceId': row.spaceId,
            'title': row.title,
            'notes': row.notes,
            'kind': row.kind,
            'dateKey': row.dateKey,
            'endDateKey': row.endDateKey,
            'dueDateKey': row.dueDateKey,
            'startMinute': row.startMinute,
            'endMinute': row.endMinute,
            'timeZone': row.timeZone,
            'contextId': row.contextId,
            'projectId': row.projectId,
            'icon': row.icon,
            'priority': row.priority,
            'startAt': _nullableDate(row.startAt),
            'endAt': _nullableDate(row.endAt),
            'allDay': row.allDay,
            'status': row.status,
            'recurrenceJson': row.recurrenceJson,
            'source': row.source,
            'externalId': row.externalId,
            'readOnly': row.readOnly,
            'lastCompletedAt': _nullableDate(row.lastCompletedAt),
            'repeatAfterCompletionDays': row.repeatAfterCompletionDays,
            'completedAt': _nullableDate(row.completedAt),
            'createdAt': _date(row.createdAt),
            'updatedAt': _date(row.updatedAt),
            'deletedAt': _nullableDate(row.deletedAt),
          },
      ],
      'entryTags': [
        for (final row in entryTags) {'entryId': row.entryId, 'tagId': row.tagId},
      ],
      'journalEntries': [
        for (final row in journalEntries)
          {
            'id': row.id,
            'date': LocalDate.fromKey(row.dateKey).iso,
            'text': row.memoryText,
            'createdAt': _date(row.createdAt),
            'updatedAt': _date(row.updatedAt),
            'deletedAt': _nullableDate(row.deletedAt),
          },
      ],
      'journalImages': [
        for (final row in journalImages) {'entryId': row.entryId, 'path': row.path, 'position': row.position},
      ],
      'journalEntryTags': [
        for (final row in journalEntryTags) {'entryId': row.entryId, 'tagId': row.tagId},
      ],
      'completions': [
        for (final row in completions)
          {'entryId': row.entryId, 'dateKey': row.dateKey, 'createdAt': _date(row.createdAt)},
      ],
      'reminders': [
        for (final row in reminders)
          {
            'id': row.id,
            'entryId': row.entryId,
            'offsetMinutes': row.offsetMinutes,
            'timeMinute': row.timeMinute,
            'enabled': row.enabled,
          },
      ],
      'shiftPatterns': [
        for (final row in patterns)
          {
            'id': row.id,
            'spaceId': row.spaceId,
            'name': row.name,
            'contextId': row.contextId,
            'timeZone': row.timeZone,
            'cycleDays': row.cycleDays,
            'anchorDateKey': row.anchorDateKey,
            'commuteMinutes': row.commuteMinutes,
            'windDownMinutes': row.windDownMinutes,
            'enabled': row.enabled,
            'createdAt': _date(row.createdAt),
            'updatedAt': _date(row.updatedAt),
            'deletedAt': _nullableDate(row.deletedAt),
          },
      ],
      'shiftSlots': [
        for (final row in slots)
          {
            'id': row.id,
            'syncId': row.syncId.isEmpty ? const Uuid().v4() : row.syncId,
            'patternId': row.patternId,
            'dayIndex': row.dayIndex,
            'label': row.label,
            'startMinute': row.startMinute,
            'endMinute': row.endMinute,
          },
      ],
      'shiftExceptions': [
        for (final row in exceptions)
          {
            'id': row.id,
            'syncId': row.syncId.isEmpty ? const Uuid().v4() : row.syncId,
            'patternId': row.patternId,
            'dateKey': row.dateKey,
            'type': row.type,
            'startMinute': row.startMinute,
            'endMinute': row.endMinute,
            'note': row.note,
          },
      ],
      'shiftPatternTags': [
        for (final row in patternTags) {'patternId': row.patternId, 'tagId': row.tagId},
      ],
      'shiftChecklistItems': [
        for (final row in checklistItems)
          {
            'id': row.id,
            'patternId': row.patternId,
            'label': row.label,
            'dayIndex': row.dayIndex,
            'position': row.position,
          },
      ],
      'shiftChecklistCompletions': [
        for (final row in checklistCompletions)
          {
            'itemId': row.itemId,
            'dateKey': row.dateKey,
            'slotKey': row.slotKey,
            'createdAt': _date(row.createdAt),
          },
      ],
      'homeCategories': [
        for (final row in homeCategories)
          {
            'id': row.id,
            'name': row.name,
            'icon': row.icon,
            'color': row.color,
            'position': row.position,
            'createdAt': _date(row.createdAt),
            'updatedAt': _date(row.updatedAt),
            'deletedAt': _nullableDate(row.deletedAt),
          },
      ],
      'homeLocations': [
        for (final row in homeLocations)
          {
            'id': row.id,
            'name': row.name,
            'icon': row.icon,
            'color': row.color,
            'position': row.position,
            'createdAt': _date(row.createdAt),
            'updatedAt': _date(row.updatedAt),
            'deletedAt': _nullableDate(row.deletedAt),
          },
      ],
      'homeUnits': [
        for (final row in homeUnits)
          {
            'id': row.id,
            'name': row.name,
            'symbol': row.symbol,
            'kind': row.kind,
            'position': row.position,
            'createdAt': _date(row.createdAt),
            'updatedAt': _date(row.updatedAt),
            'deletedAt': _nullableDate(row.deletedAt),
          },
      ],
      'homeItems': [
        for (final row in homeItems)
          {
            'id': row.id,
            'contextId': row.contextId,
            'groupId': row.groupId,
            'name': row.name,
            'description': row.description,
            'icon': row.icon,
            'color': row.color,
            'catalogId': row.catalogId,
            'category': row.category,
            'categoryId': row.categoryId,
            'location': row.location,
            'quantity': row.quantity,
            'minQuantity': row.minQuantity,
            'reorderLevel': row.reorderLevel,
            'unit': row.unit,
            'unitId': row.unitId,
            'packSize': row.packSize,
            'expiresAt': row.expiresDateKey == null ? null : LocalDate.fromKey(row.expiresDateKey!).iso,
            'notes': row.notes,
            'lastPurchasedAt': _nullableDate(row.lastPurchasedAt),
            'createdAt': _date(row.createdAt),
            'updatedAt': _date(row.updatedAt),
            'deletedAt': _nullableDate(row.deletedAt),
          },
      ],
      'homeItemLocations': [
        for (final row in homeItemLocations) {'homeItemId': row.homeItemId, 'locationId': row.locationId},
      ],
      'shoppingItems': [
        for (final row in shoppingItems)
          {
            'id': row.id,
            'contextId': row.contextId,
            'name': row.name,
            'quantity': row.quantity,
            'unit': row.unit,
            'packSize': row.packSize,
            'checked': row.checked,
            'note': row.note,
            'homeItemId': row.homeItemId,
            'catalogId': row.catalogId,
            'category': row.category,
            'categoryId': row.categoryId,
            'icon': row.icon,
            'color': row.color,
            'position': row.position,
            'createdAt': _date(row.createdAt),
            'updatedAt': _date(row.updatedAt),
            'deletedAt': _nullableDate(row.deletedAt),
          },
      ],
      'homePurchases': [
        for (final row in homePurchases)
          {
            'id': row.id,
            'homeItemId': row.homeItemId,
            'shoppingItemId': row.shoppingItemId,
            'quantity': row.quantity,
            'note': row.note,
            'purchasedAt': _date(row.purchasedAt),
          },
      ],
      'maintenanceLogs': [
        for (final row in maintenanceLogs)
          {
            'id': row.id,
            'entryId': row.entryId,
            'performedOn': LocalDate.fromKey(row.performedDateKey).iso,
            'nextDue': LocalDate.fromKey(row.nextDueDateKey).iso,
            'note': row.note,
            'durationMinutes': row.durationMinutes,
            'createdAt': _date(row.createdAt),
          },
      ],
      // Parents first: categories and accounts, then templates, then the dated
      // children, so a reader can insert in file order without violating a
      // foreign key.
      'financeAccounts': [
        for (final row in financeAccounts)
          {
            'id': row.id,
            'name': row.name,
            'kind': row.kind,
            'currency': row.currency,
            'openingBalanceMinor': row.openingBalanceMinor,
            'openingDateKey': row.openingDateKey,
            'institution': row.institution,
            'icon': row.icon,
            'color': row.color,
            'position': row.position,
            'notes': row.notes,
            'creditLimitMinor': row.creditLimitMinor,
            'statementDay': row.statementDay,
            'paymentDays': row.paymentDays,
            'walletAddress': row.walletAddress,
            'walletNetwork': row.walletNetwork,
            'archivedAt': _nullableDate(row.archivedAt),
            'createdAt': _date(row.createdAt),
            'updatedAt': _date(row.updatedAt),
            'deletedAt': _nullableDate(row.deletedAt),
          },
      ],
      'financeCategories': [
        for (final row in financeCategories)
          {
            'id': row.id,
            'name': row.name,
            'direction': row.direction,
            'icon': row.icon,
            'color': row.color,
            'position': row.position,
            'archivedAt': _nullableDate(row.archivedAt),
            'createdAt': _date(row.createdAt),
            'updatedAt': _date(row.updatedAt),
            'deletedAt': _nullableDate(row.deletedAt),
          },
      ],
      'financeRecurring': [
        for (final row in financeRecurring)
          {
            'id': row.id,
            'name': row.name,
            'direction': row.direction,
            'accountId': row.accountId,
            'currency': row.currency,
            'amountMode': row.amountMode,
            'fixedAmountMinor': row.fixedAmountMinor,
            'categoryId': row.categoryId,
            'payee': row.payee,
            'recurrenceJson': row.recurrenceJson,
            'windowMode': row.windowMode,
            'payByDay': row.payByDay,
            'windowDays': row.windowDays,
            'posting': row.posting,
            'reminderOffsetsJson': row.reminderOffsetsJson,
            'startDateKey': row.startDateKey,
            'active': row.active,
            'notes': row.notes,
            'createdAt': _date(row.createdAt),
            'updatedAt': _date(row.updatedAt),
            'deletedAt': _nullableDate(row.deletedAt),
          },
      ],
      'financeOccurrences': [
        for (final row in financeOccurrences)
          {
            'id': row.id,
            'recurringId': row.recurringId,
            'occurrenceDateKey': row.occurrenceDateKey,
            'dueDateKey': row.dueDateKey,
            'windowEndKey': row.windowEndKey,
            'status': row.status,
            'amountMinor': row.amountMinor,
            'paidAt': _nullableDate(row.paidAt),
            'transactionId': row.transactionId,
            'note': row.note,
            'createdAt': _date(row.createdAt),
            'updatedAt': _date(row.updatedAt),
          },
      ],
      'financeTransactions': [
        for (final row in financeTransactions)
          {
            'id': row.id,
            'accountId': row.accountId,
            'dateKey': row.dateKey,
            'direction': row.direction,
            'amountMinor': row.amountMinor,
            'currency': row.currency,
            'categoryId': row.categoryId,
            'payee': row.payee,
            'notes': row.notes,
            'recurringId': row.recurringId,
            'occurrenceDateKey': row.occurrenceDateKey,
            'transferGroupId': row.transferGroupId,
            'attachmentMediaId': row.attachmentMediaId,
            'fxRate': row.fxRate,
            'fxRateDateKey': row.fxRateDateKey,
            'fxSource': row.fxSource,
            'fxConvertedMinor': row.fxConvertedMinor,
            'fxDisplayCurrency': row.fxDisplayCurrency,
            'postedLate': row.postedLate,
            'createdAt': _date(row.createdAt),
            'updatedAt': _date(row.updatedAt),
            'deletedAt': _nullableDate(row.deletedAt),
          },
      ],
      'settings': {
        for (final row in settings)
          if (!deviceLocalSettingKeys.contains(row.key)) row.key: row.value,
      },
    };

    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  Future<void> importJson(String source) async {
    if (source.length > maxBackupTextBytes) {
      throw const BackupFormatException('Backup file is too large');
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException {
      throw const BackupFormatException('Not valid JSON');
    }
    if (decoded is! Map) throw const BackupFormatException('Root is not an object');
    final payload = Map<String, Object?>.from(decoded);

    if (payload['app'] != appTag) throw const BackupFormatException('Not a Sundial backup');
    final version = payload['schemaVersion'];
    if (version is! int) throw const BackupFormatException('Missing schema version');
    if (version > currentSchemaVersion) throw BackupVersionException(version);
    if (version < minimumSchemaVersion) {
      throw BackupFormatException('Unsupported schema version $version');
    }

    final spaces = _requiredMaps(payload, 'spaces');
    final contexts = _maps(payload, 'contexts');
    final projects = _maps(payload, 'projects');
    final habits = _maps(payload, 'habits');
    final habitCompletions = _maps(payload, 'habitCompletions');
    final timeEntries = _maps(payload, 'timeEntries');
    final tags = _maps(payload, 'tags');
    final entries = _requiredMaps(payload, 'entries');
    final entryTags = _maps(payload, 'entryTags');
    final journalEntries = _maps(payload, 'journalEntries');
    final journalImages = _maps(payload, 'journalImages');
    final journalEntryTags = _maps(payload, 'journalEntryTags');
    final completions = _maps(payload, 'completions');
    final reminders = _maps(payload, 'reminders');
    final patterns = _maps(payload, 'shiftPatterns');
    final slots = _maps(payload, 'shiftSlots');
    final exceptions = _maps(payload, 'shiftExceptions');
    final patternTags = _maps(payload, 'shiftPatternTags');
    final checklistItems = _maps(payload, 'shiftChecklistItems');
    final checklistCompletions = _maps(payload, 'shiftChecklistCompletions');
    final homeCategories = _maps(payload, 'homeCategories');
    final homeLocations = _maps(payload, 'homeLocations');
    final homeUnits = _maps(payload, 'homeUnits');
    final homeItems = _maps(payload, 'homeItems');
    final homeItemLocations = _maps(payload, 'homeItemLocations');
    final shoppingItems = _maps(payload, 'shoppingItems');
    final homePurchases = _maps(payload, 'homePurchases');
    final maintenanceLogs = _maps(payload, 'maintenanceLogs');
    final financeAccounts = _maps(payload, 'financeAccounts');
    final financeCategories = _maps(payload, 'financeCategories');
    final financeRecurring = _maps(payload, 'financeRecurring');
    final financeOccurrences = _maps(payload, 'financeOccurrences');
    final financeTransactions = _maps(payload, 'financeTransactions');
    final settings = _map(payload, 'settings');
    final media = _map(payload, 'media');

    // Semantic validation runs before any write. Enum names and recurrence
    // JSON are read with `byName`/`fromJson` later, so a crafted or stale value
    // must be rejected here instead of corrupting a readable database.
    _validateEntries(entries);
    _validateJournalEntries(journalEntries);
    _validateJournalImages(journalImages, journalEntries);
    _validateFinance(
      accounts: financeAccounts,
      categories: financeCategories,
      recurring: financeRecurring,
      occurrences: financeOccurrences,
      transactions: financeTransactions,
    );
    _validatePlan(
      spaces: spaces,
      contexts: contexts,
      projects: projects,
      tags: tags,
      habits: habits,
      habitCompletions: habitCompletions,
      timeEntries: timeEntries,
      entries: entries,
      entryTags: entryTags,
      journalEntries: journalEntries,
      journalEntryTags: journalEntryTags,
      completions: completions,
      reminders: reminders,
      shiftPatterns: patterns,
      shiftSlots: slots,
      shiftExceptions: exceptions,
      shiftPatternTags: patternTags,
      shiftChecklistItems: checklistItems,
      shiftChecklistCompletions: checklistCompletions,
      homeCategories: homeCategories,
      homeLocations: homeLocations,
      homeUnits: homeUnits,
      homeItems: homeItems,
      homeItemLocations: homeItemLocations,
      shoppingItems: shoppingItems,
      homePurchases: homePurchases,
      maintenanceLogs: maintenanceLogs,
    );
    if (media.length > maxBackupMediaFiles) {
      throw const BackupFormatException('Backup contains too many media files');
    }
    Directory? mediaDirectory;
    MediaStore? mediaStore;
    final mediaTargets = <String, String>{};
    final mediaBytes = <String, Uint8List>{};
    final mediaHashes = <String, String>{};
    final cachedMedia = <String, MediaCacheEntry>{};
    final mediaStamp = DateTime.now().toUtc().microsecondsSinceEpoch;
    var mediaIndex = 0;
    var mediaBytesTotal = 0;
    final journalMediaKeys = {
      for (final row in journalImages)
        if (_optionalString(row, 'path') case final path? when path.isNotEmpty) path,
    };
    for (final entry in media.entries) {
      final encoded = entry.value;
      if (encoded is! String || encoded.isEmpty) continue;
      final maxEncodedLength = (maxBackupMediaEntryBytes * 4 ~/ 3) + 8;
      if (encoded.length > maxEncodedLength) {
        throw const BackupFormatException('A media file is too large for a backup');
      }
      final Uint8List bytes;
      try {
        bytes = base64Decode(encoded);
      } on FormatException {
        throw BackupFormatException('media contains invalid base64');
      }
      if (bytes.length > maxBackupMediaEntryBytes) {
        throw const BackupFormatException('A media file is too large for a backup');
      }
      mediaBytesTotal += bytes.length;
      if (mediaBytesTotal > maxBackupMediaBytes) {
        throw const BackupFormatException('Backup media is too large');
      }
      final stem = p.basename(entry.key);
      final name = stem.isEmpty
          ? 'sticker-$mediaStamp-${mediaIndex++}.png'
          : 'backup-$mediaStamp-${mediaIndex++}-$stem';
      mediaDirectory ??= await _mediaDir();
      mediaStore ??= MediaStore(directory: mediaDirectory);
      // Journal photos live in media/journal so deleting a memory can still
      // recognise and remove its photo after a restore.
      final targetDirectory = journalMediaKeys.contains(entry.key)
          ? Directory(p.join(mediaDirectory.path, 'journal'))
          : mediaDirectory;
      final target = p.join(targetDirectory.path, name);
      mediaTargets[entry.key] = target;
      mediaBytes[target] = bytes;
      mediaHashes[target] = MediaStore.hashBytes(bytes);
      // PNG stickers and JPEG receipts are content-addressed; legacy payloads
      // with other bytes keep their display file but travel without a media id.
      if (bytes.length <= MediaStore.maxBytes && MediaStore.mimeOf(bytes) != null) {
        final cached = await mediaStore.cacheBytes(bytes);
        if (cached != null) cachedMedia[cached.id] = cached;
      }
    }

    // Media the outgoing plan referenced is the only set the restore may
    // remove. A backup without media must never wipe unrelated local files.
    final previousMedia = await _referencedMediaPaths();
    final previousJournalImages = {
      for (final row in await _database.select(_database.journalImageRecords).get())
        (row.entryId, row.path): row,
    };
    // Local photos whose journal row is kept because the backup omitted their
    // bytes must not be pruned even when the backup carried other media.
    final preservedMediaPaths = <String>{};
    // Device-local settings describe this install, not the plan being
    // restored: the LAN port, dataset id and launcher icon must survive an
    // import even though they are excluded from the payload itself.
    final localSettings = <String, String>{
      for (final row in await _database.select(_database.settingRecords).get())
        if (deviceLocalSettingKeys.contains(row.key)) row.key: row.value,
    };

    // New media uses timestamped names so a failed restore can never overwrite
    // a file the outgoing plan still references. On any failure below the new
    // display files are removed again before the error is rethrown.
    var mediaWritten = false;
    try {
      if (mediaBytes.isNotEmpty) {
        mediaDirectory ??= await _mediaDir();
        if (!mediaDirectory.existsSync()) await mediaDirectory.create(recursive: true);
        mediaWritten = true;
        for (final entry in mediaBytes.entries) {
          final parent = File(entry.key).parent;
          if (!parent.existsSync()) await parent.create(recursive: true);
          await File(entry.key).writeAsBytes(entry.value, flush: true);
        }
      }

      await _database.transaction(() async {
        // Children first. fx_rate_records is deliberately untouched: it is a
        // device-local, reproducible cache (docs/finance §6.2), and restoring a
        // plan must not wipe this device's offline rates.
        await _database.delete(_database.financeTransactionRecords).go();
        await _database.delete(_database.financeOccurrenceRecords).go();
        await _database.delete(_database.financeRecurringRecords).go();
        await _database.delete(_database.financeCategoryRecords).go();
        await _database.delete(_database.financeAccountRecords).go();
        await _database.delete(_database.habitCompletionRecords).go();
        await _database.delete(_database.timeEntryRecords).go();
        await _database.delete(_database.shiftChecklistCompletionRecords).go();
        await _database.delete(_database.shiftChecklistItemRecords).go();
        await _database.delete(_database.maintenanceLogRecords).go();
        await _database.delete(_database.homePurchaseRecords).go();
        await _database.delete(_database.homeItemLocationRecords).go();
        await _database.delete(_database.shoppingItemRecords).go();
        await _database.delete(_database.homeItemRecords).go();
        await _database.delete(_database.homeCategoryRecords).go();
        await _database.delete(_database.homeLocationRecords).go();
        await _database.delete(_database.homeUnitRecords).go();
        await _database.delete(_database.entryTagRecords).go();
        await _database.delete(_database.journalEntryTagRecords).go();
        await _database.delete(_database.journalImageRecords).go();
        await _database.delete(_database.journalEntryRecords).go();
        await _database.delete(_database.completionRecords).go();
        await _database.delete(_database.reminderRecords).go();
        await _database.delete(_database.shiftSlotRecords).go();
        await _database.delete(_database.shiftPatternTagRecords).go();
        await _database.delete(_database.shiftExceptionRecords).go();
        await _database.delete(_database.entryRecords).go();
        await _database.delete(_database.shiftPatternRecords).go();
        await _database.delete(_database.habitRecords).go();
        await _database.delete(_database.projectRecords).go();
        await _database.delete(_database.contextRecords).go();
        await _database.delete(_database.tagRecords).go();
        await _database.delete(_database.spaceRecords).go();
        await _database.delete(_database.settingRecords).go();
        await _database.delete(_database.mediaCacheRecords).go();

        for (final cached in cachedMedia.values) {
          await _database
              .into(_database.mediaCacheRecords)
              .insertOnConflictUpdate(
                MediaCacheRecordsCompanion(
                  mediaId: Value(cached.id),
                  path: Value(cached.path),
                  mime: Value(cached.mime),
                  byteSize: Value(cached.byteSize),
                  createdAt: Value(DateTime.now().toUtc()),
                ),
              );
        }

        for (final row in spaces) {
          await _database
              .into(_database.spaceRecords)
              .insert(
                SpaceRecordsCompanion(
                  id: Value(_string(row, 'id')),
                  name: Value(_string(row, 'name')),
                  color: Value(_integer(row, 'color')),
                  position: Value(_integer(row, 'position')),
                  createdAt: Value(_dateTime(row, 'createdAt')),
                  updatedAt: Value(_dateTime(row, 'updatedAt')),
                  deletedAt: Value(_optionalDateTime(row, 'deletedAt')),
                ),
              );
        }

        // Finance rows go in dependency order: categories and accounts, then
        // templates, then occurrences and transactions. Nothing here references a
        // space, an entry or a journal row.
        for (final row in financeCategories) {
          await _database
              .into(_database.financeCategoryRecords)
              .insert(
                FinanceCategoryRecordsCompanion(
                  id: Value(_string(row, 'id')),
                  name: Value(_string(row, 'name')),
                  direction: Value(_financeDirection(row)),
                  icon: Value(_optionalString(row, 'icon') ?? 'category'),
                  color: Value(_optionalInteger(row, 'color')),
                  position: Value(_optionalInteger(row, 'position') ?? 0),
                  archivedAt: Value(_optionalDateTime(row, 'archivedAt')),
                  createdAt: Value(_dateTime(row, 'createdAt')),
                  updatedAt: Value(_dateTime(row, 'updatedAt')),
                  deletedAt: Value(_optionalDateTime(row, 'deletedAt')),
                ),
              );
        }

        for (final row in financeAccounts) {
          await _database
              .into(_database.financeAccountRecords)
              .insert(
                FinanceAccountRecordsCompanion(
                  id: Value(_string(row, 'id')),
                  name: Value(_string(row, 'name')),
                  kind: Value(_financeAccountKind(row)),
                  currency: Value(_string(row, 'currency')),
                  openingBalanceMinor: Value(_optionalInteger(row, 'openingBalanceMinor') ?? 0),
                  openingDateKey: Value(_dateKey(row, 'openingDateKey')),
                  institution: Value(_optionalString(row, 'institution') ?? ''),
                  icon: Value(_optionalString(row, 'icon') ?? 'bank'),
                  color: Value(_optionalInteger(row, 'color')),
                  position: Value(_optionalInteger(row, 'position') ?? 0),
                  notes: Value(_optionalString(row, 'notes') ?? ''),
                  creditLimitMinor: Value(_optionalInteger(row, 'creditLimitMinor')),
                  statementDay: Value(_optionalInteger(row, 'statementDay')),
                  paymentDays: Value(_optionalInteger(row, 'paymentDays')),
                  walletAddress: Value(_optionalString(row, 'walletAddress')),
                  walletNetwork: Value(_optionalString(row, 'walletNetwork')),
                  archivedAt: Value(_optionalDateTime(row, 'archivedAt')),
                  createdAt: Value(_dateTime(row, 'createdAt')),
                  updatedAt: Value(_dateTime(row, 'updatedAt')),
                  deletedAt: Value(_optionalDateTime(row, 'deletedAt')),
                ),
              );
        }

        for (final row in financeRecurring) {
          await _database
              .into(_database.financeRecurringRecords)
              .insert(
                FinanceRecurringRecordsCompanion(
                  id: Value(_string(row, 'id')),
                  name: Value(_string(row, 'name')),
                  direction: Value(_financeDirection(row)),
                  accountId: Value(_string(row, 'accountId')),
                  currency: Value(_string(row, 'currency')),
                  amountMode: Value(_financeEnum(row, 'amountMode', _amountModes, 'finance template')),
                  fixedAmountMinor: Value(_optionalInteger(row, 'fixedAmountMinor')),
                  categoryId: Value(_optionalString(row, 'categoryId')),
                  payee: Value(_optionalString(row, 'payee') ?? ''),
                  recurrenceJson: Value(_string(row, 'recurrenceJson')),
                  windowMode: Value(_financeEnum(row, 'windowMode', _windowModes, 'finance template')),
                  payByDay: Value(_optionalInteger(row, 'payByDay')),
                  windowDays: Value(_optionalInteger(row, 'windowDays')),
                  posting: Value(_financeEnum(row, 'posting', _postingModes, 'finance template')),
                  reminderOffsetsJson: Value(_optionalString(row, 'reminderOffsetsJson') ?? '[]'),
                  startDateKey: Value(_dateKey(row, 'startDateKey')),
                  active: Value(_optionalBoolean(row, 'active') ?? true),
                  notes: Value(_optionalString(row, 'notes') ?? ''),
                  createdAt: Value(_dateTime(row, 'createdAt')),
                  updatedAt: Value(_dateTime(row, 'updatedAt')),
                  deletedAt: Value(_optionalDateTime(row, 'deletedAt')),
                ),
              );
        }

        for (final row in financeOccurrences) {
          await _database
              .into(_database.financeOccurrenceRecords)
              .insert(
                FinanceOccurrenceRecordsCompanion(
                  id: Value(_string(row, 'id')),
                  recurringId: Value(_string(row, 'recurringId')),
                  occurrenceDateKey: Value(_dateKey(row, 'occurrenceDateKey')),
                  dueDateKey: Value(_dateKey(row, 'dueDateKey')),
                  windowEndKey: Value(_dateKey(row, 'windowEndKey')),
                  status: Value(_financeEnum(row, 'status', _occurrenceStatuses, 'finance occurrence')),
                  amountMinor: Value(_optionalInteger(row, 'amountMinor')),
                  paidAt: Value(_optionalDateTime(row, 'paidAt')),
                  transactionId: Value(_optionalString(row, 'transactionId')),
                  note: Value(_optionalString(row, 'note') ?? ''),
                  createdAt: Value(_dateTime(row, 'createdAt')),
                  updatedAt: Value(_dateTime(row, 'updatedAt')),
                ),
              );
        }

        for (final row in financeTransactions) {
          await _database
              .into(_database.financeTransactionRecords)
              .insert(
                FinanceTransactionRecordsCompanion(
                  id: Value(_string(row, 'id')),
                  accountId: Value(_string(row, 'accountId')),
                  dateKey: Value(_dateKey(row, 'dateKey')),
                  direction: Value(_financeDirection(row)),
                  amountMinor: Value(_integer(row, 'amountMinor')),
                  currency: Value(_string(row, 'currency')),
                  categoryId: Value(_optionalString(row, 'categoryId')),
                  payee: Value(_optionalString(row, 'payee') ?? ''),
                  notes: Value(_optionalString(row, 'notes') ?? ''),
                  recurringId: Value(_optionalString(row, 'recurringId')),
                  occurrenceDateKey: Value(_optionalDateKey(row, 'occurrenceDateKey')),
                  transferGroupId: Value(_optionalString(row, 'transferGroupId')),
                  attachmentMediaId: Value(_optionalString(row, 'attachmentMediaId')),
                  fxRate: Value(_optionalString(row, 'fxRate')),
                  fxRateDateKey: Value(_optionalDateKey(row, 'fxRateDateKey')),
                  fxSource: Value(_optionalString(row, 'fxSource')),
                  fxConvertedMinor: Value(_optionalInteger(row, 'fxConvertedMinor')),
                  fxDisplayCurrency: Value(_optionalString(row, 'fxDisplayCurrency')),
                  postedLate: Value(_optionalBoolean(row, 'postedLate') ?? false),
                  createdAt: Value(_dateTime(row, 'createdAt')),
                  updatedAt: Value(_dateTime(row, 'updatedAt')),
                  deletedAt: Value(_optionalDateTime(row, 'deletedAt')),
                ),
              );
        }

        for (final row in contexts) {
          final image = _importImage(row, mediaTargets, mediaHashes, cachedMedia);
          await _database
              .into(_database.contextRecords)
              .insert(
                ContextRecordsCompanion(
                  id: Value(_string(row, 'id')),
                  spaceId: Value(_string(row, 'spaceId')),
                  name: Value(_string(row, 'name')),
                  description: Value(_optionalString(row, 'description') ?? ''),
                  color: Value(_integer(row, 'color')),
                  icon: Value(_optionalString(row, 'icon') ?? 'folder'),
                  imagePath: Value(image.path),
                  imageMediaId: Value(image.id),
                  position: Value(_optionalInteger(row, 'position') ?? 0),
                  createdAt: Value(_dateTime(row, 'createdAt')),
                  updatedAt: Value(_dateTime(row, 'updatedAt')),
                  deletedAt: Value(_optionalDateTime(row, 'deletedAt')),
                ),
              );
        }

        for (final row in projects) {
          final image = _importImage(row, mediaTargets, mediaHashes, cachedMedia);
          await _database
              .into(_database.projectRecords)
              .insert(
                ProjectRecordsCompanion(
                  id: Value(_string(row, 'id')),
                  spaceId: Value(_string(row, 'spaceId')),
                  contextId: Value(_optionalString(row, 'contextId')),
                  name: Value(_string(row, 'name')),
                  description: Value(_optionalString(row, 'description') ?? ''),
                  color: Value(_integer(row, 'color')),
                  icon: Value(_optionalString(row, 'icon') ?? 'folder'),
                  imagePath: Value(image.path),
                  imageMediaId: Value(image.id),
                  position: Value(_optionalInteger(row, 'position') ?? 0),
                  createdAt: Value(_dateTime(row, 'createdAt')),
                  updatedAt: Value(_dateTime(row, 'updatedAt')),
                  deletedAt: Value(_optionalDateTime(row, 'deletedAt')),
                ),
              );
        }

        for (final row in habits) {
          final targetPeriod = _habitTargetPeriod(row);
          final rawTarget =
              _optionalInteger(row, 'targetCount') ?? _optionalInteger(row, 'targetPerWeek') ?? 7;
          final target = targetPeriod == HabitTargetPeriod.week
              ? rawTarget.clamp(1, 7)
              : rawTarget.clamp(1, 31);
          await _database
              .into(_database.habitRecords)
              .insert(
                HabitRecordsCompanion(
                  id: Value(_string(row, 'id')),
                  spaceId: Value(_string(row, 'spaceId')),
                  contextId: Value(_optionalString(row, 'contextId')),
                  name: Value(_string(row, 'name')),
                  description: Value(_optionalString(row, 'description') ?? ''),
                  color: Value(_integer(row, 'color')),
                  icon: Value(_optionalString(row, 'icon') ?? 'star'),
                  targetPerWeek: Value(target),
                  targetPeriod: Value(targetPeriod.name),
                  weekdays: Value(_optionalString(row, 'weekdays') ?? '1,2,3,4,5,6,7'),
                  position: Value(_optionalInteger(row, 'position') ?? 0),
                  archived: Value(_optionalBoolean(row, 'archived') ?? false),
                  createdAt: Value(_dateTime(row, 'createdAt')),
                  updatedAt: Value(_dateTime(row, 'updatedAt')),
                  deletedAt: Value(_optionalDateTime(row, 'deletedAt')),
                ),
              );
        }

        for (final row in tags) {
          await _database
              .into(_database.tagRecords)
              .insert(
                TagRecordsCompanion(
                  id: Value(_string(row, 'id')),
                  spaceId: Value(_optionalString(row, 'spaceId')),
                  name: Value(_string(row, 'name')),
                  color: Value(_integer(row, 'color')),
                  icon: Value(_optionalString(row, 'icon') ?? 'folder'),
                  position: Value(_integer(row, 'position')),
                  createdAt: Value(_dateTime(row, 'createdAt')),
                  updatedAt: Value(_dateTime(row, 'updatedAt')),
                  deletedAt: Value(_optionalDateTime(row, 'deletedAt')),
                ),
              );
        }

        for (final row in homeCategories) {
          await _database
              .into(_database.homeCategoryRecords)
              .insert(
                HomeCategoryRecordsCompanion(
                  id: Value(_string(row, 'id')),
                  name: Value(_string(row, 'name')),
                  icon: Value(_optionalString(row, 'icon') ?? 'category'),
                  color: Value(_integer(row, 'color')),
                  position: Value(_optionalInteger(row, 'position') ?? 0),
                  createdAt: Value(_dateTime(row, 'createdAt')),
                  updatedAt: Value(_dateTime(row, 'updatedAt')),
                  deletedAt: Value(_optionalDateTime(row, 'deletedAt')),
                ),
              );
        }

        for (final row in homeLocations) {
          await _database
              .into(_database.homeLocationRecords)
              .insert(
                HomeLocationRecordsCompanion(
                  id: Value(_string(row, 'id')),
                  name: Value(_string(row, 'name')),
                  icon: Value(_optionalString(row, 'icon') ?? 'place'),
                  color: Value(_integer(row, 'color')),
                  position: Value(_optionalInteger(row, 'position') ?? 0),
                  createdAt: Value(_dateTime(row, 'createdAt')),
                  updatedAt: Value(_dateTime(row, 'updatedAt')),
                  deletedAt: Value(_optionalDateTime(row, 'deletedAt')),
                ),
              );
        }

        for (final row in homeUnits) {
          await _database
              .into(_database.homeUnitRecords)
              .insert(
                HomeUnitRecordsCompanion(
                  id: Value(_string(row, 'id')),
                  name: Value(_string(row, 'name')),
                  symbol: Value(_optionalString(row, 'symbol') ?? ''),
                  kind: Value(_optionalString(row, 'kind') ?? 'count'),
                  position: Value(_optionalInteger(row, 'position') ?? 0),
                  createdAt: Value(_dateTime(row, 'createdAt')),
                  updatedAt: Value(_dateTime(row, 'updatedAt')),
                  deletedAt: Value(_optionalDateTime(row, 'deletedAt')),
                ),
              );
        }

        for (final row in homeItems) {
          await _database
              .into(_database.homeItemRecords)
              .insert(
                HomeItemRecordsCompanion(
                  id: Value(_string(row, 'id')),
                  contextId: Value(_optionalString(row, 'contextId')),
                  groupId: Value(_optionalString(row, 'groupId')),
                  name: Value(_string(row, 'name')),
                  description: Value(_optionalString(row, 'description') ?? ''),
                  icon: Value(_optionalString(row, 'icon') ?? 'inventory'),
                  color: Value(_optionalInteger(row, 'color')),
                  catalogId: Value(_optionalString(row, 'catalogId')),
                  category: Value(_optionalString(row, 'category') ?? ''),
                  categoryId: Value(_optionalString(row, 'categoryId')),
                  location: Value(_optionalString(row, 'location') ?? ''),
                  quantity: Value(_number(row, 'quantity')),
                  minQuantity: Value(_optionalNumber(row, 'minQuantity')),
                  reorderLevel: Value(_optionalNumber(row, 'reorderLevel')),
                  unit: Value(_optionalString(row, 'unit') ?? ''),
                  unitId: Value(_optionalString(row, 'unitId')),
                  packSize: Value(_optionalString(row, 'packSize') ?? ''),
                  expiresDateKey: Value(_optionalDateKey(row, 'expiresAt')),
                  notes: Value(_optionalString(row, 'notes') ?? ''),
                  lastPurchasedAt: Value(_optionalDateTime(row, 'lastPurchasedAt')),
                  createdAt: Value(_dateTime(row, 'createdAt')),
                  updatedAt: Value(_dateTime(row, 'updatedAt')),
                  deletedAt: Value(_optionalDateTime(row, 'deletedAt')),
                ),
              );
        }

        for (final row in homeItemLocations) {
          await _database
              .into(_database.homeItemLocationRecords)
              .insert(
                HomeItemLocationRecordsCompanion.insert(
                  homeItemId: _string(row, 'homeItemId'),
                  locationId: _string(row, 'locationId'),
                ),
                mode: InsertMode.insertOrIgnore,
              );
        }

        for (final row in shoppingItems) {
          await _database
              .into(_database.shoppingItemRecords)
              .insert(
                ShoppingItemRecordsCompanion(
                  id: Value(_string(row, 'id')),
                  contextId: Value(_optionalString(row, 'contextId')),
                  name: Value(_string(row, 'name')),
                  quantity: Value(_number(row, 'quantity')),
                  unit: Value(_optionalString(row, 'unit') ?? ''),
                  packSize: Value(_optionalString(row, 'packSize') ?? ''),
                  checked: Value(_boolean(row, 'checked')),
                  note: Value(_optionalString(row, 'note') ?? ''),
                  homeItemId: Value(_optionalString(row, 'homeItemId')),
                  catalogId: Value(_optionalString(row, 'catalogId')),
                  category: Value(_optionalString(row, 'category') ?? ''),
                  categoryId: Value(_optionalString(row, 'categoryId')),
                  icon: Value(_optionalString(row, 'icon') ?? 'shopping_basket'),
                  color: Value(_optionalInteger(row, 'color')),
                  position: Value(_optionalInteger(row, 'position') ?? 0),
                  createdAt: Value(_dateTime(row, 'createdAt')),
                  updatedAt: Value(_dateTime(row, 'updatedAt')),
                  deletedAt: Value(_optionalDateTime(row, 'deletedAt')),
                ),
              );
        }

        for (final row in homePurchases) {
          await _database
              .into(_database.homePurchaseRecords)
              .insert(
                HomePurchaseRecordsCompanion.insert(
                  id: _string(row, 'id'),
                  homeItemId: _string(row, 'homeItemId'),
                  shoppingItemId: Value(_optionalString(row, 'shoppingItemId')),
                  quantity: _number(row, 'quantity'),
                  note: Value(_optionalString(row, 'note') ?? ''),
                  purchasedAt: _dateTime(row, 'purchasedAt'),
                ),
              );
        }

        for (final row in entries) {
          await _database
              .into(_database.entryRecords)
              .insert(
                EntryRecordsCompanion(
                  id: Value(_string(row, 'id')),
                  spaceId: Value(_string(row, 'spaceId')),
                  title: Value(_string(row, 'title')),
                  notes: Value(_string(row, 'notes')),
                  kind: Value(_string(row, 'kind')),
                  dateKey: Value(_optionalInteger(row, 'dateKey')),
                  endDateKey: Value(_optionalInteger(row, 'endDateKey')),
                  dueDateKey: Value(_optionalInteger(row, 'dueDateKey')),
                  startMinute: Value(_optionalInteger(row, 'startMinute')),
                  endMinute: Value(_optionalInteger(row, 'endMinute')),
                  timeZone: Value(_optionalString(row, 'timeZone')),
                  contextId: Value(_optionalString(row, 'contextId')),
                  projectId: Value(_optionalString(row, 'projectId')),
                  icon: Value(_optionalString(row, 'icon') ?? ''),
                  priority: Value(_optionalString(row, 'priority') ?? 'none'),
                  startAt: Value(_optionalDateTime(row, 'startAt')),
                  endAt: Value(_optionalDateTime(row, 'endAt')),
                  allDay: Value(_boolean(row, 'allDay')),
                  status: Value(_string(row, 'status')),
                  recurrenceJson: Value(_optionalString(row, 'recurrenceJson')),
                  source: Value(_optionalString(row, 'source')),
                  externalId: Value(_optionalString(row, 'externalId')),
                  readOnly: Value(_optionalBoolean(row, 'readOnly') ?? false),
                  lastCompletedAt: Value(_optionalDateTime(row, 'lastCompletedAt')),
                  repeatAfterCompletionDays: Value(_optionalInteger(row, 'repeatAfterCompletionDays')),
                  completedAt: Value(_optionalDateTime(row, 'completedAt')),
                  createdAt: Value(_dateTime(row, 'createdAt')),
                  updatedAt: Value(_dateTime(row, 'updatedAt')),
                  deletedAt: Value(_optionalDateTime(row, 'deletedAt')),
                ),
              );
        }

        for (final row in maintenanceLogs) {
          await _database
              .into(_database.maintenanceLogRecords)
              .insert(
                MaintenanceLogRecordsCompanion.insert(
                  id: _string(row, 'id'),
                  entryId: _string(row, 'entryId'),
                  performedDateKey: _dateKey(row, 'performedOn'),
                  nextDueDateKey: _dateKey(row, 'nextDue'),
                  note: Value(_optionalString(row, 'note') ?? ''),
                  durationMinutes: Value(_optionalInteger(row, 'durationMinutes')),
                  createdAt: _dateTime(row, 'createdAt'),
                ),
              );
        }

        for (final row in entryTags) {
          await _database
              .into(_database.entryTagRecords)
              .insert(
                EntryTagRecordsCompanion.insert(
                  entryId: _string(row, 'entryId'),
                  tagId: _string(row, 'tagId'),
                ),
                mode: InsertMode.insertOrIgnore,
              );
        }

        for (final row in journalEntries) {
          await _database
              .into(_database.journalEntryRecords)
              .insert(
                JournalEntryRecordsCompanion(
                  id: Value(_string(row, 'id')),
                  dateKey: Value(_dateKey(row, 'date')),
                  memoryText: Value(_journalText(row)),
                  createdAt: Value(_dateTime(row, 'createdAt')),
                  updatedAt: Value(_dateTime(row, 'updatedAt')),
                  deletedAt: Value(_optionalDateTime(row, 'deletedAt')),
                ),
              );
        }

        for (final row in journalImages) {
          final entryId = _string(row, 'entryId');
          final rawPath = _optionalString(row, 'path');
          final restoredPath = _backupMediaPath(rawPath, mediaTargets);
          // A plan-only backup carries the stored path but no bytes. Keep the
          // existing local row when it matches the outgoing plan's row, so a
          // device restoring its own backup keeps its photos attached.
          final preservedPath =
              restoredPath == null && rawPath != null && previousJournalImages.containsKey((entryId, rawPath))
              ? rawPath
              : null;
          final path = restoredPath ?? preservedPath;
          if (path == null) continue;
          if (preservedPath != null) preservedMediaPaths.add(preservedPath);
          await _database
              .into(_database.journalImageRecords)
              .insert(
                JournalImageRecordsCompanion.insert(
                  entryId: entryId,
                  path: path,
                  position: Value(_optionalInteger(row, 'position') ?? 0),
                ),
                mode: InsertMode.insertOrIgnore,
              );
        }

        for (final row in journalEntryTags) {
          await _database
              .into(_database.journalEntryTagRecords)
              .insert(
                JournalEntryTagRecordsCompanion.insert(
                  entryId: _string(row, 'entryId'),
                  tagId: _string(row, 'tagId'),
                ),
                mode: InsertMode.insertOrIgnore,
              );
        }

        for (final row in completions) {
          await _database
              .into(_database.completionRecords)
              .insert(
                CompletionRecordsCompanion.insert(
                  entryId: _string(row, 'entryId'),
                  dateKey: _integer(row, 'dateKey'),
                  createdAt: _dateTime(row, 'createdAt'),
                ),
              );
        }

        for (final row in habitCompletions) {
          final count = _optionalInteger(row, 'checkInCount') ?? 1;
          await _database
              .into(_database.habitCompletionRecords)
              .insert(
                HabitCompletionRecordsCompanion.insert(
                  habitId: _string(row, 'habitId'),
                  dateKey: _integer(row, 'dateKey'),
                  checkInCount: Value(count < 1 ? 1 : count),
                  createdAt: _dateTime(row, 'createdAt'),
                ),
              );
        }

        for (final row in timeEntries) {
          await _database
              .into(_database.timeEntryRecords)
              .insert(
                TimeEntryRecordsCompanion.insert(
                  id: _string(row, 'id'),
                  entryId: _string(row, 'entryId'),
                  occurrenceDateKey: Value(_optionalInteger(row, 'occurrenceDateKey')),
                  startedAt: _dateTime(row, 'startedAt'),
                  endedAt: Value(_optionalDateTime(row, 'endedAt')),
                  note: Value(_optionalString(row, 'note') ?? ''),
                  createdAt: _dateTime(row, 'createdAt'),
                  editedAt: Value(_optionalDateTime(row, 'editedAt')),
                ),
              );
        }

        for (final row in reminders) {
          await _database
              .into(_database.reminderRecords)
              .insert(
                ReminderRecordsCompanion.insert(
                  id: _string(row, 'id'),
                  entryId: _string(row, 'entryId'),
                  offsetMinutes: _integer(row, 'offsetMinutes'),
                  timeMinute: Value(_optionalInteger(row, 'timeMinute')),
                  enabled: Value(_boolean(row, 'enabled')),
                ),
              );
        }

        for (final row in patterns) {
          await _database
              .into(_database.shiftPatternRecords)
              .insert(
                ShiftPatternRecordsCompanion(
                  id: Value(_string(row, 'id')),
                  // Shifts are Work-only; a restored legacy row is repaired here
                  // instead of being stored invisible to every query.
                  spaceId: const Value('work'),
                  name: Value(_string(row, 'name')),
                  contextId: Value(_optionalString(row, 'contextId')),
                  timeZone: Value(_string(row, 'timeZone')),
                  cycleDays: Value(_integer(row, 'cycleDays')),
                  anchorDateKey: Value(_integer(row, 'anchorDateKey')),
                  commuteMinutes: Value(_optionalInteger(row, 'commuteMinutes')),
                  windDownMinutes: Value(_optionalInteger(row, 'windDownMinutes')),
                  enabled: Value(_boolean(row, 'enabled')),
                  createdAt: Value(_dateTime(row, 'createdAt')),
                  updatedAt: Value(_dateTime(row, 'updatedAt')),
                  deletedAt: Value(_optionalDateTime(row, 'deletedAt')),
                ),
              );
        }

        for (final row in slots) {
          await _database
              .into(_database.shiftSlotRecords)
              .insert(
                ShiftSlotRecordsCompanion(
                  id: Value(_integer(row, 'id')),
                  syncId: Value(_optionalString(row, 'syncId') ?? const Uuid().v4()),
                  patternId: Value(_string(row, 'patternId')),
                  dayIndex: Value(_integer(row, 'dayIndex')),
                  label: Value(_string(row, 'label')),
                  startMinute: Value(_integer(row, 'startMinute')),
                  endMinute: Value(_integer(row, 'endMinute')),
                ),
              );
        }

        for (final row in exceptions) {
          await _database
              .into(_database.shiftExceptionRecords)
              .insert(
                ShiftExceptionRecordsCompanion(
                  id: Value(_integer(row, 'id')),
                  syncId: Value(_optionalString(row, 'syncId') ?? const Uuid().v4()),
                  patternId: Value(_string(row, 'patternId')),
                  dateKey: Value(_integer(row, 'dateKey')),
                  type: Value(_string(row, 'type')),
                  startMinute: Value(_optionalInteger(row, 'startMinute')),
                  endMinute: Value(_optionalInteger(row, 'endMinute')),
                  note: Value(_string(row, 'note')),
                ),
              );
        }

        for (final row in patternTags) {
          await _database
              .into(_database.shiftPatternTagRecords)
              .insert(
                ShiftPatternTagRecordsCompanion.insert(
                  patternId: _string(row, 'patternId'),
                  tagId: _string(row, 'tagId'),
                ),
                mode: InsertMode.insertOrIgnore,
              );
        }

        for (final row in checklistItems) {
          await _database
              .into(_database.shiftChecklistItemRecords)
              .insert(
                ShiftChecklistItemRecordsCompanion(
                  id: Value(_string(row, 'id')),
                  patternId: Value(_string(row, 'patternId')),
                  label: Value(_string(row, 'label')),
                  dayIndex: Value(_optionalInteger(row, 'dayIndex')),
                  position: Value(_integer(row, 'position')),
                ),
              );
        }

        for (final row in checklistCompletions) {
          await _database
              .into(_database.shiftChecklistCompletionRecords)
              .insert(
                ShiftChecklistCompletionRecordsCompanion.insert(
                  itemId: _string(row, 'itemId'),
                  dateKey: _integer(row, 'dateKey'),
                  slotKey: Value(_optionalString(row, 'slotKey') ?? ''),
                  createdAt: _dateTime(row, 'createdAt'),
                ),
              );
        }

        for (final entry in settings.entries) {
          // A crafted or stale backup must not be able to install a lock hash.
          if (deviceLocalSettingKeys.contains(entry.key)) continue;
          await _database
              .into(_database.settingRecords)
              .insert(SettingRecordsCompanion.insert(key: entry.key, value: '${entry.value}'));
        }
        for (final entry in localSettings.entries) {
          await _database
              .into(_database.settingRecords)
              .insert(
                SettingRecordsCompanion.insert(key: entry.key, value: entry.value),
                mode: InsertMode.insertOrIgnore,
              );
        }

        // Older payloads carry category, location and unit text but no reference
        // rows. Seed the household vocabulary and map those strings inside the
        // same transaction so a failure cannot leave half the bookkeeping done.
        await _database.seedHomeReferenceDefaults();
        await _database.repairHomeItemReferences();

        // The restore replaced the plan. Start a new sync incarnation so no peer
        // cursor can skip restored rows, then give every restored row a base
        // version. The caller stops sync before this point.
        await _database.resetSyncState(newDataset: true);
        await _database.seedSyncFieldVersionsForAll();
      });
    } on Object {
      if (mediaWritten) {
        for (final path in mediaBytes.keys) {
          try {
            final file = File(path);
            if (await file.exists()) await file.delete();
          } on Object {
            // Best effort; the original restore error is more useful.
          }
        }
      }
      rethrow;
    }

    // The restore replaced the plan, so media that belonged to the old one is
    // no longer reachable. A plan-only backup has no media bytes with which to
    // decide what is obsolete, so it must never prune existing files. Best
    // effort: a failure here only leaves unused files.
    if (mediaBytes.isNotEmpty) {
      await _pruneMedia(previousMedia, keep: {...mediaBytes.keys, ...preservedMediaPaths});
    }
  }

  Future<Set<String>> _referencedMediaPaths() async {
    final paths = <String>{};
    for (final row in await _database.select(_database.contextRecords).get()) {
      final path = row.imagePath;
      if (path != null && path.isNotEmpty) paths.add(path);
    }
    for (final row in await _database.select(_database.projectRecords).get()) {
      final path = row.imagePath;
      if (path != null && path.isNotEmpty) paths.add(path);
    }
    for (final row in await _database.select(_database.journalImageRecords).get()) {
      if (row.path.isNotEmpty) paths.add(row.path);
    }
    return paths;
  }

  Future<void> _pruneMedia(Set<String> previous, {required Set<String> keep}) async {
    try {
      final directory = await _mediaDir();
      final root = p.normalize(directory.absolute.path);
      for (final path in previous) {
        if (keep.contains(path)) continue;
        final normalized = p.normalize(File(path).absolute.path);
        // Never delete outside the managed media folder, and never delete a
        // content-addressed cache file: several rows may share it and delayed
        // peers may still need that hash. v1 keeps the cache deliberately.
        if (!p.isWithin(root, normalized)) continue;
        if (MediaStore.isCachePath(normalized)) continue;
        final file = File(normalized);
        if (await file.exists()) await file.delete();
      }
    } catch (_) {
      // Orphaned media is harmless; the restore already succeeded.
    }
  }

  static void _validateEntries(List<Map<String, Object?>> entries) {
    for (final row in entries) {
      for (final field in const ['id', 'spaceId', 'title']) {
        final value = _optionalString(row, field);
        if (value == null || value.isEmpty) {
          throw BackupFormatException('entry is missing $field');
        }
      }
      final kind = row['kind'];
      if (kind is! String || !EntryKind.values.any((value) => value.name == kind)) {
        throw BackupFormatException('entry has an unknown kind');
      }
      final status = row['status'];
      if (status is! String || !EntryStatus.values.any((value) => value.name == status)) {
        throw BackupFormatException('entry has an unknown status');
      }
      final priority = row['priority'];
      if (priority != null &&
          (priority is! String || !EntryPriority.values.any((value) => value.name == priority))) {
        throw BackupFormatException('entry has an unknown priority');
      }
      final zone = _optionalString(row, 'timeZone');
      if (zone != null && zone.isNotEmpty && !isKnownTimeZone(zone)) {
        throw BackupFormatException('entry has an unknown timezone');
      }
      final recurrenceJson = _optionalString(row, 'recurrenceJson');

      // Rebuild the domain object before touching the database. The importer
      // writes rows directly, so this is the only guard against a plausible
      // looking payload whose shape throws every time the entry is read (for
      // example allDay with a start minute). Such a row would otherwise be
      // committed and break the plan after the old data was already cleared.
      try {
        final recurrence = recurrenceJson == null
            ? null
            : RecurrenceRule.fromJson(Map<String, Object?>.from(jsonDecode(recurrenceJson) as Map));
        Entry(
          id: _string(row, 'id'),
          spaceId: _string(row, 'spaceId'),
          title: _string(row, 'title'),
          notes: _optionalString(row, 'notes') ?? '',
          kind: EntryKind.values.byName(kind),
          date: _validatedEntryDate(row, 'dateKey'),
          endDate: _validatedEntryDate(row, 'endDateKey'),
          dueDate: _validatedEntryDate(row, 'dueDateKey'),
          startMinute: _optionalInteger(row, 'startMinute'),
          endMinute: _optionalInteger(row, 'endMinute'),
          timeZone: zone,
          contextId: _optionalString(row, 'contextId'),
          projectId: _optionalString(row, 'projectId'),
          icon: _optionalString(row, 'icon') ?? '',
          priority: EntryPriority.values.byName(_optionalString(row, 'priority') ?? 'none'),
          completedAt: _optionalDateTime(row, 'completedAt'),
          allDay: _boolean(row, 'allDay'),
          source: _optionalString(row, 'source'),
          externalId: _optionalString(row, 'externalId'),
          readOnly: _optionalBoolean(row, 'readOnly') ?? false,
          lastCompletedAt: _optionalDateTime(row, 'lastCompletedAt'),
          repeatAfterCompletionDays: _optionalInteger(row, 'repeatAfterCompletionDays'),
          status: EntryStatus.values.byName(status),
          recurrence: recurrence,
          createdAt: _dateTime(row, 'createdAt'),
          updatedAt: _dateTime(row, 'updatedAt'),
          deletedAt: _optionalDateTime(row, 'deletedAt'),
          startAt: _optionalDateTime(row, 'startAt'),
          endAt: _optionalDateTime(row, 'endAt'),
        );
      } on BackupFormatException {
        rethrow;
      } on Object catch (error) {
        throw BackupFormatException('entry ${row['id']} is invalid: $error');
      }
    }
  }

  /// Journal rows are written directly, so rebuild the same invariants the
  /// repository enforces before the old plan is cleared. Backups written before
  /// v21 carry title/body/place/amount instead of text; [_journalText] folds
  /// them, so an old backup still imports without losing a note.
  static void _validateJournalEntries(List<Map<String, Object?>> entries) {
    for (final row in entries) {
      final id = _optionalString(row, 'id');
      if (id == null || id.isEmpty) {
        throw BackupFormatException('journal entry is missing id');
      }
      if (_journalText(row).isEmpty) {
        throw BackupFormatException('journal entry is missing text');
      }
      final date = _optionalString(row, 'date');
      if (date == null || date.isEmpty) {
        throw BackupFormatException('journal entry is missing date');
      }
      try {
        LocalDate.parse(date);
      } on FormatException {
        throw BackupFormatException('journal entry has an invalid date');
      }
      for (final field in const ['createdAt', 'updatedAt']) {
        final value = _optionalString(row, field);
        if (value == null || DateTime.tryParse(value) == null) {
          throw BackupFormatException('journal entry is missing $field');
        }
      }
      final deletedAt = _optionalString(row, 'deletedAt');
      if (deletedAt != null && DateTime.tryParse(deletedAt) == null) {
        throw BackupFormatException('journal entry has an invalid deletedAt');
      }
    }
  }

  static void _validateJournalImages(List<Map<String, Object?>> images, List<Map<String, Object?>> entries) {
    final entryIds = {for (final row in entries) _optionalString(row, 'id')};
    for (final row in images) {
      final entryId = _optionalString(row, 'entryId');
      if (entryId == null || entryId.isEmpty) {
        throw BackupFormatException('journal image is missing entryId');
      }
      if (!entryIds.contains(entryId)) {
        throw BackupFormatException('journal image points at an unknown memory');
      }
      final path = _optionalString(row, 'path');
      if (path == null || path.isEmpty) {
        throw BackupFormatException('journal image is missing path');
      }
      final position = row['position'];
      if (position != null && position is! int) {
        throw BackupFormatException('journal image has an invalid position');
      }
    }
  }

  /// Validates the remaining plan tables before the old plan is cleared. These
  /// rows are inserted directly, so a malformed reminder, shift, habit, home
  /// item or reference would otherwise be committed and throw on every later
  /// read or widget build.
  static void _validatePlan({
    required List<Map<String, Object?>> spaces,
    required List<Map<String, Object?>> contexts,
    required List<Map<String, Object?>> projects,
    required List<Map<String, Object?>> tags,
    required List<Map<String, Object?>> habits,
    required List<Map<String, Object?>> habitCompletions,
    required List<Map<String, Object?>> timeEntries,
    required List<Map<String, Object?>> entries,
    required List<Map<String, Object?>> entryTags,
    required List<Map<String, Object?>> journalEntries,
    required List<Map<String, Object?>> journalEntryTags,
    required List<Map<String, Object?>> completions,
    required List<Map<String, Object?>> reminders,
    required List<Map<String, Object?>> shiftPatterns,
    required List<Map<String, Object?>> shiftSlots,
    required List<Map<String, Object?>> shiftExceptions,
    required List<Map<String, Object?>> shiftPatternTags,
    required List<Map<String, Object?>> shiftChecklistItems,
    required List<Map<String, Object?>> shiftChecklistCompletions,
    required List<Map<String, Object?>> homeCategories,
    required List<Map<String, Object?>> homeLocations,
    required List<Map<String, Object?>> homeUnits,
    required List<Map<String, Object?>> homeItems,
    required List<Map<String, Object?>> homeItemLocations,
    required List<Map<String, Object?>> shoppingItems,
    required List<Map<String, Object?>> homePurchases,
    required List<Map<String, Object?>> maintenanceLogs,
  }) {
    final spaceIds = <String>{};
    for (final row in spaces) {
      final id = _nonEmpty(row, 'id', 'space');
      spaceIds.add(id);
      _nonEmpty(row, 'name', 'space $id');
      _integer(row, 'color');
      _validateRowTimestamps(row, 'space $id');
    }
    for (final row in contexts) {
      final id = _nonEmpty(row, 'id', 'context');
      _nonEmpty(row, 'spaceId', 'context $id');
      _nonEmpty(row, 'name', 'context $id');
      _integer(row, 'color');
      _validateRowTimestamps(row, 'context $id');
    }
    for (final row in projects) {
      final id = _nonEmpty(row, 'id', 'project');
      _nonEmpty(row, 'spaceId', 'project $id');
      _nonEmpty(row, 'name', 'project $id');
      _integer(row, 'color');
      _validateRowTimestamps(row, 'project $id');
    }

    final entryIds = {for (final row in entries) _optionalString(row, 'id')};
    final tagIds = <String>{};
    for (final row in tags) {
      final id = _nonEmpty(row, 'id', 'tag');
      tagIds.add(id);
      _nonEmpty(row, 'name', 'tag $id');
      _integer(row, 'color');
      _validateRowTimestamps(row, 'tag $id');
    }

    final habitIds = <String>{};
    for (final row in habits) {
      final id = _nonEmpty(row, 'id', 'habit');
      habitIds.add(id);
      _nonEmpty(row, 'spaceId', 'habit $id');
      _nonEmpty(row, 'name', 'habit $id');
      _integer(row, 'color');
      _habitTargetPeriod(row);
      final target = _optionalInteger(row, 'targetCount') ?? _optionalInteger(row, 'targetPerWeek');
      if (target != null && (target < 1 || target > 100)) {
        throw BackupFormatException('habit $id has an invalid target count');
      }
      final weekdays = _optionalString(row, 'weekdays');
      if (weekdays != null && weekdays.trim().isNotEmpty) {
        for (final part in weekdays.split(',')) {
          final day = int.tryParse(part.trim());
          if (day == null || day < 1 || day > 7) {
            throw BackupFormatException('habit $id has invalid weekdays');
          }
        }
      }
      _validateRowTimestamps(row, 'habit $id');
    }
    for (final row in habitCompletions) {
      final habitId = _nonEmpty(row, 'habitId', 'habit completion');
      if (!habitIds.contains(habitId)) {
        throw BackupFormatException('habit completion points at an unknown habit');
      }
      _validatedDateKey(_integer(row, 'dateKey'), 'dateKey');
      final count = _optionalInteger(row, 'checkInCount') ?? 1;
      if (count < 1 || count > 1000) throw BackupFormatException('habit completion has an invalid count');
      _dateTime(row, 'createdAt');
    }

    for (final row in timeEntries) {
      final id = _nonEmpty(row, 'id', 'time entry');
      final entryId = _nonEmpty(row, 'entryId', 'time entry $id');
      if (!entryIds.contains(entryId)) {
        throw BackupFormatException('time entry $id points at an unknown entry');
      }
      _optionalDateKey(row, 'occurrenceDateKey');
      final started = _dateTime(row, 'startedAt');
      final ended = _optionalDateTime(row, 'endedAt');
      if (ended != null && ended.isBefore(started)) {
        throw BackupFormatException('time entry $id ends before it starts');
      }
      _optionalDateTime(row, 'editedAt');
      _optionalString(row, 'note');
      _dateTime(row, 'createdAt');
    }
    for (final row in entryTags) {
      final entryId = _nonEmpty(row, 'entryId', 'entry tag');
      final tagId = _nonEmpty(row, 'tagId', 'entry tag');
      if (!entryIds.contains(entryId) || !tagIds.contains(tagId)) {
        throw BackupFormatException('entry tag points at an unknown row');
      }
    }
    final journalIds = {for (final row in journalEntries) _optionalString(row, 'id')};
    for (final row in journalEntryTags) {
      final entryId = _nonEmpty(row, 'entryId', 'journal tag');
      final tagId = _nonEmpty(row, 'tagId', 'journal tag');
      if (!journalIds.contains(entryId) || !tagIds.contains(tagId)) {
        throw BackupFormatException('journal tag points at an unknown row');
      }
    }
    for (final row in completions) {
      final entryId = _nonEmpty(row, 'entryId', 'completion');
      if (!entryIds.contains(entryId)) throw BackupFormatException('completion points at an unknown entry');
      _validatedDateKey(_integer(row, 'dateKey'), 'dateKey');
      _dateTime(row, 'createdAt');
    }
    for (final row in reminders) {
      final id = _nonEmpty(row, 'id', 'reminder');
      final entryId = _nonEmpty(row, 'entryId', 'reminder $id');
      if (!entryIds.contains(entryId)) throw BackupFormatException('reminder $id points at an unknown entry');
      final offset = _integer(row, 'offsetMinutes');
      if (offset.abs() > 525600) throw BackupFormatException('reminder $id has an invalid offset');
      final time = _optionalInteger(row, 'timeMinute');
      if (time != null && (time < 0 || time >= 1440)) {
        throw BackupFormatException('reminder $id has an invalid time');
      }
      _boolean(row, 'enabled');
    }

    final patternCycles = <String, int>{};
    for (final row in shiftPatterns) {
      final id = _nonEmpty(row, 'id', 'shift pattern');
      _nonEmpty(row, 'name', 'shift pattern $id');
      final zone = _nonEmpty(row, 'timeZone', 'shift pattern $id');
      if (!isKnownTimeZone(zone)) throw BackupFormatException('shift pattern $id has an unknown timezone');
      final cycle = _integer(row, 'cycleDays');
      if (cycle < 1 || cycle > 3660) throw BackupFormatException('shift pattern $id has an invalid cycle');
      patternCycles[id] = cycle;
      _validatedDateKey(_integer(row, 'anchorDateKey'), 'anchorDateKey');
      for (final field in const ['commuteMinutes', 'windDownMinutes']) {
        final value = _optionalInteger(row, field);
        if (value != null && (value < 0 || value > 1440)) {
          throw BackupFormatException('shift pattern $id has an invalid $field');
        }
      }
      _boolean(row, 'enabled');
      _validateRowTimestamps(row, 'shift pattern $id');
    }
    for (final row in shiftSlots) {
      final patternId = _nonEmpty(row, 'patternId', 'shift slot');
      final cycle = patternCycles[patternId];
      if (cycle == null) throw BackupFormatException('shift slot points at an unknown pattern');
      final day = _integer(row, 'dayIndex');
      if (day < 0 || day >= cycle) throw BackupFormatException('shift slot has an invalid day index');
      final start = _integer(row, 'startMinute');
      final end = _integer(row, 'endMinute');
      if (start < 0 || start >= 1440 || end <= start || end > 2880) {
        throw BackupFormatException('shift slot has an invalid time range');
      }
      _string(row, 'label');
    }
    for (final row in shiftExceptions) {
      final patternId = _nonEmpty(row, 'patternId', 'shift exception');
      if (!patternCycles.containsKey(patternId)) {
        throw BackupFormatException('shift exception points at an unknown pattern');
      }
      _validatedDateKey(_integer(row, 'dateKey'), 'dateKey');
      final type = _nonEmpty(row, 'type', 'shift exception');
      if (!ShiftExceptionType.values.any((value) => value.name == type)) {
        throw BackupFormatException('shift exception has an unknown type');
      }
      final start = _optionalInteger(row, 'startMinute');
      final end = _optionalInteger(row, 'endMinute');
      if (start != null && (start < 0 || start >= 1440)) {
        throw BackupFormatException('shift exception has an invalid start');
      }
      if (end != null && (end <= 0 || end > 2880)) {
        throw BackupFormatException('shift exception has an invalid end');
      }
      if (start != null && end != null && end <= start) {
        throw BackupFormatException('shift exception has an invalid range');
      }
    }
    for (final row in shiftPatternTags) {
      final patternId = _nonEmpty(row, 'patternId', 'shift pattern tag');
      final tagId = _nonEmpty(row, 'tagId', 'shift pattern tag');
      if (!patternCycles.containsKey(patternId) || !tagIds.contains(tagId)) {
        throw BackupFormatException('shift pattern tag points at an unknown row');
      }
    }
    final checklistItemIds = <String>{};
    for (final row in shiftChecklistItems) {
      final id = _nonEmpty(row, 'id', 'shift checklist item');
      checklistItemIds.add(id);
      final patternId = _nonEmpty(row, 'patternId', 'shift checklist item $id');
      final cycle = patternCycles[patternId];
      if (cycle == null) throw BackupFormatException('shift checklist item points at an unknown pattern');
      _nonEmpty(row, 'label', 'shift checklist item $id');
      final day = _optionalInteger(row, 'dayIndex');
      if (day != null && (day < 0 || day >= cycle)) {
        throw BackupFormatException('shift checklist item $id has an invalid day index');
      }
      _integer(row, 'position');
    }
    for (final row in shiftChecklistCompletions) {
      final itemId = _nonEmpty(row, 'itemId', 'shift checklist completion');
      if (!checklistItemIds.contains(itemId)) {
        throw BackupFormatException('shift checklist completion points at an unknown item');
      }
      _validatedDateKey(_integer(row, 'dateKey'), 'dateKey');
      _optionalString(row, 'slotKey');
      _dateTime(row, 'createdAt');
    }

    for (final row in homeCategories) {
      final id = _nonEmpty(row, 'id', 'home category');
      _nonEmpty(row, 'name', 'home category $id');
      _integer(row, 'color');
      _validateRowTimestamps(row, 'home category $id');
    }
    for (final row in homeLocations) {
      final id = _nonEmpty(row, 'id', 'home location');
      _nonEmpty(row, 'name', 'home location $id');
      _integer(row, 'color');
      _validateRowTimestamps(row, 'home location $id');
    }
    for (final row in homeUnits) {
      final id = _nonEmpty(row, 'id', 'home unit');
      _nonEmpty(row, 'name', 'home unit $id');
      // Older/newer payloads may carry a unit kind this build does not know;
      // the importer maps it to HomeUnitKind.other, so only require a string.
      _optionalString(row, 'kind');
      _validateRowTimestamps(row, 'home unit $id');
    }
    final homeItemIds = <String>{};
    for (final row in homeItems) {
      final id = _nonEmpty(row, 'id', 'home item');
      homeItemIds.add(id);
      _nonEmpty(row, 'name', 'home item $id');
      for (final field in const ['quantity', 'minQuantity', 'reorderLevel']) {
        final value = _optionalNumber(row, field);
        if (value != null && (!value.isFinite || value < 0)) {
          throw BackupFormatException('home item $id has an invalid $field');
        }
      }
      if (row['quantity'] == null) throw BackupFormatException('home item $id is missing quantity');
      _optionalDateKey(row, 'expiresAt');
      _validateRowTimestamps(row, 'home item $id');
    }
    final shoppingItemIds = <String>{};
    for (final row in shoppingItems) {
      final id = _nonEmpty(row, 'id', 'shopping item');
      shoppingItemIds.add(id);
      _nonEmpty(row, 'name', 'shopping item $id');
      final quantity = _number(row, 'quantity');
      if (!quantity.isFinite || quantity < 0) {
        throw BackupFormatException('shopping item $id has an invalid quantity');
      }
      _boolean(row, 'checked');
      _optionalInteger(row, 'position');
      _validateRowTimestamps(row, 'shopping item $id');
    }
    for (final row in homeItemLocations) {
      _nonEmpty(row, 'homeItemId', 'home item location');
      _nonEmpty(row, 'locationId', 'home item location');
    }
    for (final row in homePurchases) {
      final id = _nonEmpty(row, 'id', 'home purchase');
      final homeItemId = _nonEmpty(row, 'homeItemId', 'home purchase $id');
      if (!homeItemIds.contains(homeItemId)) {
        throw BackupFormatException('home purchase $id points at an unknown item');
      }
      final shoppingId = _optionalString(row, 'shoppingItemId');
      if (shoppingId != null && shoppingId.isNotEmpty && !shoppingItemIds.contains(shoppingId)) {
        throw BackupFormatException('home purchase $id points at an unknown shopping line');
      }
      final quantity = _number(row, 'quantity');
      if (!quantity.isFinite || quantity <= 0) {
        throw BackupFormatException('home purchase $id has an invalid quantity');
      }
      _dateTime(row, 'purchasedAt');
    }
    for (final row in maintenanceLogs) {
      final id = _nonEmpty(row, 'id', 'maintenance log');
      final entryId = _nonEmpty(row, 'entryId', 'maintenance log $id');
      if (!entryIds.contains(entryId)) {
        throw BackupFormatException('maintenance log $id points at an unknown entry');
      }
      _dateKey(row, 'performedOn');
      _dateKey(row, 'nextDue');
      final duration = _optionalInteger(row, 'durationMinutes');
      if (duration != null && (duration < 0 || duration > 100000)) {
        throw BackupFormatException('maintenance log $id has an invalid duration');
      }
      _dateTime(row, 'createdAt');
    }
  }

  /// Finance rows are written directly, like journal rows, so the invariants
  /// the repository enforces are rebuilt here before the old plan is cleared.
  /// Unknown enum literals, unparsable recurrence/reminder JSON and dangling
  /// foreign keys are rejected up front instead of failing part-way through the
  /// insert order.
  static void _validateFinance({
    required List<Map<String, Object?>> accounts,
    required List<Map<String, Object?>> categories,
    required List<Map<String, Object?>> recurring,
    required List<Map<String, Object?>> occurrences,
    required List<Map<String, Object?>> transactions,
  }) {
    final accountIds = <String>{};
    for (final row in accounts) {
      final id = _nonEmpty(row, 'id', 'finance account');
      accountIds.add(id);
      final what = 'finance account $id';
      _nonEmpty(row, 'name', what);
      _nonEmpty(row, 'currency', what);
      _financeAccountKind(row, what);
      _integer(row, 'openingBalanceMinor');
      _validatedRowDate(row, 'openingDateKey');
      _optionalInteger(row, 'color');
      _optionalInteger(row, 'position');
      _optionalDateTime(row, 'archivedAt');
      _validateRowTimestamps(row, what);
    }

    final categoryIds = <String>{};
    for (final row in categories) {
      final id = _nonEmpty(row, 'id', 'finance category');
      categoryIds.add(id);
      final what = 'finance category $id';
      _nonEmpty(row, 'name', what);
      _financeDirection(row, what);
      _optionalDateTime(row, 'archivedAt');
      _validateRowTimestamps(row, what);
    }

    final recurringIds = <String>{};
    for (final row in recurring) {
      final id = _nonEmpty(row, 'id', 'finance template');
      recurringIds.add(id);
      final what = 'finance template $id';
      _nonEmpty(row, 'name', what);
      _financeDirection(row, what);
      final accountId = _nonEmpty(row, 'accountId', what);
      if (!accountIds.contains(accountId)) {
        throw BackupFormatException('$what points at an unknown account');
      }
      final categoryId = _optionalString(row, 'categoryId');
      if (categoryId != null && !categoryIds.contains(categoryId)) {
        throw BackupFormatException('$what points at an unknown category');
      }
      _nonEmpty(row, 'currency', what);
      _financeEnum(row, 'amountMode', _amountModes, what);
      _financeEnum(row, 'windowMode', _windowModes, what);
      _financeEnum(row, 'posting', _postingModes, what);
      _optionalInteger(row, 'fixedAmountMinor');
      _optionalInteger(row, 'payByDay');
      _optionalInteger(row, 'windowDays');
      _validateRecurrenceJson(row, what);
      _validateReminderOffsets(row, what);
      _validatedRowDate(row, 'startDateKey');
      _optionalBoolean(row, 'active');
      _validateRowTimestamps(row, what);
    }

    for (final row in occurrences) {
      final id = _nonEmpty(row, 'id', 'finance occurrence');
      final what = 'finance occurrence $id';
      final recurringId = _nonEmpty(row, 'recurringId', what);
      if (!recurringIds.contains(recurringId)) {
        throw BackupFormatException('$what points at an unknown template');
      }
      _validatedRowDate(row, 'occurrenceDateKey');
      _validatedRowDate(row, 'dueDateKey');
      _validatedRowDate(row, 'windowEndKey');
      _financeEnum(row, 'status', _occurrenceStatuses, what);
      _optionalInteger(row, 'amountMinor');
      _optionalDateTime(row, 'paidAt');
      _optionalString(row, 'transactionId');
      _validateRowTimestamps(row, what);
    }

    for (final row in transactions) {
      final id = _nonEmpty(row, 'id', 'finance transaction');
      final what = 'finance transaction $id';
      final accountId = _nonEmpty(row, 'accountId', what);
      if (!accountIds.contains(accountId)) {
        throw BackupFormatException('$what points at an unknown account');
      }
      final categoryId = _optionalString(row, 'categoryId');
      if (categoryId != null && !categoryIds.contains(categoryId)) {
        throw BackupFormatException('$what points at an unknown category');
      }
      final recurringId = _optionalString(row, 'recurringId');
      if (recurringId != null && !recurringIds.contains(recurringId)) {
        throw BackupFormatException('$what points at an unknown template');
      }
      _validatedRowDate(row, 'dateKey');
      _financeDirection(row, what);
      _integer(row, 'amountMinor');
      _nonEmpty(row, 'currency', what);
      _optionalDateKey(row, 'occurrenceDateKey');
      _optionalDateKey(row, 'fxRateDateKey');
      _optionalInteger(row, 'fxConvertedMinor');
      final fxSource = _optionalString(row, 'fxSource');
      if (fxSource != null) _financeEnum(row, 'fxSource', _fxSources, what);
      final fxRate = _optionalString(row, 'fxRate');
      if (fxRate != null && fxRate.isNotEmpty) {
        try {
          ExchangeRate.parse(fxRate);
        } on Object {
          throw BackupFormatException('$what has an invalid fx rate');
        }
      }
      _optionalBoolean(row, 'postedLate');
      _validateRowTimestamps(row, what);
    }
  }

  /// The stored enum names are the same strings the columns hold, so the
  /// normalized value is only a guard against a plausible-looking payload.
  static String _financeAccountKind(Map<String, Object?> row, [String what = 'finance account']) {
    final raw = row['kind'];
    if (raw is! String) throw BackupFormatException('$what has an invalid kind');
    try {
      return FinanceAccountKind.parse(raw).name;
    } on FormatException {
      throw BackupFormatException('$what has an unknown kind');
    }
  }

  static String _financeDirection(Map<String, Object?> row, [String what = 'finance row']) {
    final raw = row['direction'];
    if (raw is! String) throw BackupFormatException('$what has an invalid direction');
    try {
      return FinanceDirection.parse(raw).storage;
    } on FormatException {
      throw BackupFormatException('$what has an unknown direction');
    }
  }

  static String _financeEnum(Map<String, Object?> row, String key, Set<String> allowed, String what) {
    final raw = row[key];
    if (raw is! String || !allowed.contains(raw)) {
      throw BackupFormatException('$what has an unknown $key');
    }
    return raw;
  }

  static void _validateRecurrenceJson(Map<String, Object?> row, String what) {
    final raw = _nonEmpty(row, 'recurrenceJson', what);
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) throw const FormatException('recurrence is not an object');
      RecurrenceRule.fromJson(Map<String, Object?>.from(decoded));
    } on Object {
      throw BackupFormatException('$what has an invalid recurrence');
    }
  }

  static void _validateReminderOffsets(Map<String, Object?> row, String what) {
    final raw = _optionalString(row, 'reminderOffsetsJson');
    if (raw == null || raw.isEmpty) return;
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      throw BackupFormatException('$what has invalid reminder offsets');
    }
    if (decoded is! List || decoded.any((value) => value is! int)) {
      throw BackupFormatException('$what has invalid reminder offsets');
    }
  }

  static String _nonEmpty(Map<String, Object?> row, String key, String what) {
    final value = _optionalString(row, key);
    if (value == null || value.isEmpty) throw BackupFormatException('$what is missing $key');
    return value;
  }

  static void _validatedRowDate(Map<String, Object?> row, String key) {
    _validatedDateKey(_integer(row, key), key);
  }

  static void _validateRowTimestamps(Map<String, Object?> row, String what) {
    for (final field in const ['createdAt', 'updatedAt']) {
      final value = _optionalString(row, field);
      if (value == null || DateTime.tryParse(value) == null) {
        throw BackupFormatException('$what is missing $field');
      }
    }
  }

  /// The memory text, from the v21 field or from the fields older backups
  /// carried. Keeping the fold in one place means import and validation always
  /// agree on what a memory contains.
  static String _journalText(Map<String, Object?> row) {
    final text = _optionalString(row, 'text')?.trim() ?? '';
    if (text.isNotEmpty) return text;
    final parts = <String>[];
    for (final field in const ['title', 'body', 'place']) {
      final part = _optionalString(row, field)?.trim() ?? '';
      if (part.isNotEmpty) parts.add(part);
    }
    final amount = _optionalNumber(row, 'amount');
    if (amount != null) {
      final currency = _optionalString(row, 'currency')?.trim() ?? '';
      parts.add('$currency${amount.toStringAsFixed(2)}');
    }
    return parts.join('\n\n');
  }

  /// Validates a compact date key instead of constructing an impossible date
  /// such as 2026-13-40. The app's row mapper would otherwise accept it and
  /// fail later while expanding the calendar.
  static LocalDate? _validatedEntryDate(Map<String, Object?> row, String key) {
    if (row[key] == null) return null;
    return _validatedDateKey(_integer(row, key), key);
  }

  static LocalDate _validatedDateKey(int raw, String key) {
    final year = raw ~/ 10000;
    final month = (raw ~/ 100) % 100;
    final day = raw % 100;
    try {
      return LocalDate.parse(
        '${year.toString().padLeft(4, '0')}-'
        '${month.toString().padLeft(2, '0')}-'
        '${day.toString().padLeft(2, '0')}',
      );
    } on FormatException {
      throw BackupFormatException('$key is not a calendar date');
    }
  }

  static HabitTargetPeriod _habitTargetPeriod(Map<String, Object?> row) {
    final raw = _optionalString(row, 'targetPeriod');
    if (raw == null || raw.isEmpty) return HabitTargetPeriod.week;
    for (final period in HabitTargetPeriod.values) {
      if (period.name == raw) return period;
    }
    throw BackupFormatException('habit has an unknown target period');
  }

  static String? _backupMediaPath(String? path, Map<String, String> targets) {
    if (path == null || path.isEmpty) return null;
    // Only paths carried by the backup may survive import. Keeping an arbitrary
    // stored path would let a crafted backup point at a local file that the
    // next export then reads.
    return targets[path];
  }

  /// Resolves the media id and display path for an imported context or
  /// project. A v15 row carries its id; a v14 row gets the hash of the restored
  /// bytes. Missing bytes leave the id pending instead of failing the import.
  ({String? id, String? path}) _importImage(
    Map<String, Object?> row,
    Map<String, String> mediaTargets,
    Map<String, String> mediaHashes,
    Map<String, MediaCacheEntry> cachedMedia,
  ) {
    final target = _backupMediaPath(_optionalString(row, 'imagePath'), mediaTargets);
    final rawId = _optionalString(row, 'imageMediaId');
    final supplied = rawId != null && isMediaId(rawId) ? rawId : null;
    if (supplied != null) {
      String? path = target;
      if (path == null || mediaHashes[path] != supplied) path = cachedMedia[supplied]?.path;
      return (id: supplied, path: path);
    }
    if (target == null) return (id: null, path: null);
    final hash = mediaHashes[target];
    final cached = hash == null ? null : cachedMedia[hash];
    return (id: cached?.id, path: target);
  }

  static String _date(DateTime value) => value.toUtc().toIso8601String();

  static String? _nullableDate(DateTime? value) => value?.toUtc().toIso8601String();

  static List<Map<String, Object?>> _requiredMaps(Map<String, Object?> payload, String key) {
    if (!payload.containsKey(key)) throw BackupFormatException('$key is missing');
    return _maps(payload, key);
  }

  static List<Map<String, Object?>> _maps(Map<String, Object?> payload, String key) {
    final value = payload[key];
    if (value == null) return const [];
    if (value is! List) throw BackupFormatException('$key is not a list');
    return [
      for (final row in value)
        if (row is Map)
          Map<String, Object?>.from(row)
        else
          throw BackupFormatException('$key contains a non-object'),
    ];
  }

  static Map<String, Object?> _map(Map<String, Object?> payload, String key) {
    final value = payload[key];
    if (value == null) return const {};
    if (value is! Map) throw BackupFormatException('$key is not an object');
    return Map<String, Object?>.from(value);
  }

  static String _string(Map<String, Object?> row, String key) {
    final value = row[key];
    if (value is String) return value;
    throw BackupFormatException('$key is not a string');
  }

  static String? _optionalString(Map<String, Object?> row, String key) {
    final value = row[key];
    if (value == null) return null;
    if (value is String) return value;
    throw BackupFormatException('$key is not a string');
  }

  static int _integer(Map<String, Object?> row, String key) {
    final value = row[key];
    if (value is int) return value;
    if (value is num && value == value.roundToDouble()) return value.toInt();
    throw BackupFormatException('$key is not an integer');
  }

  static int? _optionalInteger(Map<String, Object?> row, String key) {
    if (row[key] == null) return null;
    return _integer(row, key);
  }

  static int _dateKey(Map<String, Object?> row, String key) {
    final value = row[key];
    if (value is int) return _validatedDateKey(value, key).key;
    if (value is String && value.isNotEmpty) {
      try {
        return LocalDate.parse(value).key;
      } on FormatException {
        // Fall through to the validation error below.
      }
    }
    throw BackupFormatException('$key is not a date');
  }

  static int? _optionalDateKey(Map<String, Object?> row, String key) {
    if (row[key] == null || row[key] == '') return null;
    return _dateKey(row, key);
  }

  static double _number(Map<String, Object?> row, String key) {
    final value = row[key];
    if (value is num) return value.toDouble();
    throw BackupFormatException('$key is not a number');
  }

  static double? _optionalNumber(Map<String, Object?> row, String key) {
    if (row[key] == null) return null;
    return _number(row, key);
  }

  static bool _boolean(Map<String, Object?> row, String key) {
    final value = row[key];
    if (value is bool) return value;
    throw BackupFormatException('$key is not a boolean');
  }

  static bool? _optionalBoolean(Map<String, Object?> row, String key) {
    if (row[key] == null) return null;
    return _boolean(row, key);
  }

  static DateTime _dateTime(Map<String, Object?> row, String key) {
    final value = _string(row, key);
    final parsed = DateTime.tryParse(value);
    if (parsed == null) throw BackupFormatException('$key is not a date');
    return parsed.toUtc();
  }

  static DateTime? _optionalDateTime(Map<String, Object?> row, String key) {
    if (row[key] == null) return null;
    return _dateTime(row, key);
  }
}

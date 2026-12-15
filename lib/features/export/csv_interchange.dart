import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:uuid/uuid.dart';

import '../../models/home_item.dart';
import '../../models/shopping_item.dart';
import '../../services/planner_repository.dart';

/// Bounds for an untrusted CSV file. The picker already caps the file size;
/// this caps row count so a small file of many tiny rows stays responsive.
const maxCsvRows = 20000;

class CsvImportReport {
  const CsvImportReport({required this.imported, required this.duplicates, required this.skipped});

  final int imported;
  final int duplicates;
  final int skipped;
}

/// RFC 4180-ish CSV with a documented, human-readable column set for entries,
/// shopping and household inventory. No network, no hidden state.
class CsvInterchangeService {
  CsvInterchangeService(this._repository);

  static const entryColumns = [
    'title',
    'space',
    'kind',
    'allDay',
    'date',
    'endDate',
    'dueDate',
    'start',
    'end',
    'timeZone',
    'status',
    'recurrence',
    'tags',
    'notes',
  ];

  static const shoppingColumns = [
    'name',
    'quantity',
    'unit',
    'packSize',
    'category',
    'catalogId',
    'icon',
    'color',
    'checked',
    'note',
    'homeItem',
    'homeItemPack',
  ];
  static const inventoryColumns = [
    'groupId',
    'catalogId',
    'name',
    'description',
    'icon',
    'color',
    'category',
    'categoryId',
    'location',
    'quantity',
    'unit',
    'unitId',
    'packSize',
    'minQuantity',
    'reorderLevel',
    'expiresAt',
    'notes',
    'lastPurchased',
  ];

  final PlannerRepository _repository;

  Future<String> exportEntries({
    required LocalDate start,
    required LocalDate end,
    required String viewerTimeZone,
  }) async {
    final spaces = await _repository.watchSpaces().first;
    final tags = await _repository.watchTags().first;
    final spacesById = {for (final space in spaces) space.id: space.name};
    final tagsById = {for (final tag in tags) tag.id: tag.name};
    final occurrences = await _repository.loadEntries(start, end, viewerTimeZone);
    final seen = <String>{};
    final rows = <List<String>>[];
    for (final occurrence in occurrences) {
      final entry = occurrence.entry;
      if (!seen.add(entry.id)) continue;
      rows.add([
        entry.title,
        spacesById[entry.spaceId] ?? entry.spaceId,
        entry.kind.name,
        '${entry.allDay}',
        entry.date?.iso ?? '',
        _entryEndDate(entry),
        entry.dueDate?.iso ?? '',
        entry.startMinute == null ? '' : _formatMinute(entry.startMinute!),
        entry.endMinute == null ? '' : _formatMinute(entry.endMinute!),
        entry.timeZone ?? '',
        entry.status.name,
        entry.recurrence == null ? '' : jsonEncode(entry.recurrence!.toJson()),
        [for (final id in entry.tagIds) tagsById[id] ?? id].join(';'),
        entry.notes,
      ]);
    }
    return encodeCsv(entryColumns, rows);
  }

  Future<String> exportShopping() async {
    final homeItems = await _repository.watchHomeItems().first;
    final byId = {for (final item in homeItems) item.id: item};
    final items = await _repository.watchShoppingItems().first;
    return encodeCsv(shoppingColumns, [
      for (final item in items)
        [
          item.name,
          _number(item.quantity),
          item.unit,
          item.packSize,
          item.category,
          item.catalogId ?? '',
          item.icon,
          item.colorValue == null ? '' : '${item.colorValue}',
          '${item.checked}',
          item.note,
          byId[item.homeItemId]?.name ?? '',
          byId[item.homeItemId]?.packSize ?? '',
        ],
    ]);
  }

  Future<String> exportInventory() async {
    final items = await _repository.watchHomeItems().first;
    return encodeCsv(inventoryColumns, [
      for (final item in items)
        [
          item.productGroupId,
          item.catalogId ?? '',
          item.name,
          item.description,
          item.icon,
          item.colorValue == null ? '' : '${item.colorValue}',
          item.category,
          item.categoryId ?? '',
          item.location,
          _number(item.quantity),
          item.unit,
          item.unitId ?? '',
          item.packSize,
          item.minimumStock == null ? '' : _number(item.minimumStock!),
          item.reorderLevel == null ? '' : _number(item.reorderLevel!),
          item.expiresAt?.iso ?? '',
          item.notes,
          item.lastPurchasedAt?.toUtc().toIso8601String() ?? '',
        ],
    ]);
  }

  Future<CsvImportReport> importEntries(String csv, {required String defaultTimeZone}) async {
    final table = decodeCsv(csv);
    if (table.length > maxCsvRows + 1) {
      throw const FormatException('CSV file has too many rows');
    }
    if (table.isEmpty) return const CsvImportReport(imported: 0, duplicates: 0, skipped: 0);
    final header = _header(table.first);
    final spaces = await _repository.watchSpaces().first;
    final tags = await _repository.watchTags().first;
    final spacesByName = {for (final space in spaces) space.name.toLowerCase(): space};
    final tagsByName = {for (final tag in tags) tag.name.toLowerCase(): tag};
    final fallbackSpace = spaces.isEmpty ? 'personal' : spaces.first.id;

    var imported = 0;
    var duplicates = 0;
    var skipped = 0;
    await _repository.runInTransaction(() async {
      for (final row in table.skip(1)) {
        try {
          final values = _rowMap(header, row);
          final title = values['title']?.trim() ?? '';
          final dateValue = values['date']?.trim() ?? '';
          if (title.isEmpty || dateValue.isEmpty) {
            skipped++;
            continue;
          }
          final date = _parseDate(dateValue);
          if (date == null) {
            skipped++;
            continue;
          }
          final allDayValue = values['allday']?.toLowerCase() == 'true';
          final spaceName = (values['space'] ?? '').trim().toLowerCase();
          final space = spacesByName[spaceName];
          final spaceId = space?.id ?? fallbackSpace;
          final startText = values['start']?.trim() ?? '';
          final endText = values['end']?.trim() ?? '';
          final startMinute = _parseMinute(startText);
          final rawEnd = _parseMinute(endText);
          final endDate = _parseDate(values['enddate']?.trim() ?? '');
          final dueDate = _parseDate(values['duedate']?.trim() ?? '');
          if (!allDayValue &&
              ((startText.isNotEmpty && startMinute == null) || (endText.isNotEmpty && rawEnd == null))) {
            skipped++;
            continue;
          }
          // Preserve the row's shape. A start-only row is a clock-in task, an
          // end-only row is a deadline and a row with neither is an anytime task.
          final allDay = allDayValue;
          var endMinute = rawEnd;
          if (!allDay && startMinute != null && endMinute != null) {
            final dayOffset = endDate == null ? 0 : endDate.differenceInDays(date);
            if (dayOffset > 0) endMinute += dayOffset * 24 * 60;
            if (endMinute <= startMinute) endMinute = startMinute + 60;
          }
          final kind = _enumByName(EntryKind.values, values['kind']) ?? EntryKind.task;
          final status = _enumByName(EntryStatus.values, values['status']) ?? EntryStatus.open;
          final timeZone = (values['timezone'] ?? '').trim();
          if (!allDay && (startMinute != null || endMinute != null)) {
            final zone = timeZone.isEmpty ? defaultTimeZone : timeZone;
            if (!isKnownTimeZone(zone)) {
              skipped++;
              continue;
            }
          }
          final recurrence = _parseRecurrence(values['recurrence'] ?? '');
          final tagIds = {
            for (final name in (values['tags'] ?? '').split(';'))
              if (tagsByName[name.trim().toLowerCase()] != null) tagsByName[name.trim().toLowerCase()]!.id,
          };

          final externalId = _entryFingerprint(
            title: title,
            spaceId: spaceId,
            date: date,
            allDay: allDay,
            startMinute: startMinute,
            endMinute: endMinute,
          );
          final storedStart = allDay ? null : startMinute;
          final storedEnd = allDay ? null : endMinute;
          if (await _repository.hasEntryLike(
            title: title,
            spaceId: spaceId,
            date: date,
            allDay: allDay,
            startMinute: storedStart,
            endMinute: storedEnd,
          )) {
            duplicates++;
            continue;
          }

          final now = DateTime.now();
          final timed = !allDay && (startMinute != null || endMinute != null);
          final entry = Entry(
            id: const Uuid().v4(),
            spaceId: spaceId,
            title: title,
            notes: values['notes'] ?? '',
            kind: kind,
            date: date,
            endDate: allDay ? endDate : null,
            dueDate: dueDate,
            startMinute: allDay ? null : startMinute,
            endMinute: allDay ? null : endMinute,
            timeZone: timed ? (timeZone.isEmpty ? defaultTimeZone : timeZone) : null,
            tagIds: tagIds,
            allDay: allDay,
            status: status,
            recurrence: recurrence,
            source: 'csv',
            externalId: externalId,
            createdAt: now,
            updatedAt: now,
          );
          await _repository.saveEntry(entry);
          imported++;
        } on FormatException {
          skipped++;
        } on ArgumentError {
          skipped++;
        } on Object {
          skipped++;
        }
      }
    });
    return CsvImportReport(imported: imported, duplicates: duplicates, skipped: skipped);
  }

  Future<CsvImportReport> importShopping(String csv) async {
    final table = decodeCsv(csv);
    if (table.isEmpty) return const CsvImportReport(imported: 0, duplicates: 0, skipped: 0);
    final header = _header(table.first);
    final existing = await _repository.watchShoppingItems().first;
    final homeItems = await _repository.watchHomeItems().first;
    final homeByKey = {for (final item in homeItems) _homeItemKey(item.name, item.packSize): item.id};
    final homeByName = <String, List<HomeItem>>{};
    for (final item in homeItems) {
      (homeByName[item.name.trim().toLowerCase()] ??= <HomeItem>[]).add(item);
    }
    final seen = {for (final item in existing) _shoppingKey(item.name, item.packSize, item.unit)};
    var imported = 0;
    var duplicates = 0;
    var skipped = 0;
    var position = existing.length;
    await _repository.runInTransaction(() async {
      for (final row in table.skip(1)) {
        final values = _rowMap(header, row);
        final name = values['name']?.trim() ?? '';
        if (name.isEmpty) {
          skipped++;
          continue;
        }
        final packSize = values['packsize']?.trim() ?? '';
        final unit = values['unit']?.trim() ?? '';
        if (!seen.add(_shoppingKey(name, packSize, unit))) {
          duplicates++;
          continue;
        }
        final quantityValue = (values['quantity'] ?? '').trim();
        final parsedQuantity = _parseFiniteNonNegative(quantityValue);
        if (quantityValue.isNotEmpty && parsedQuantity == null) {
          skipped++;
          continue;
        }
        final quantity = parsedQuantity == null || parsedQuantity <= 0 ? 1.0 : parsedQuantity;
        final homeName = (values['homeitem'] ?? '').trim().toLowerCase();
        final homePack = (values['homeitempack'] ?? '').trim();
        final homeId = homeName.isEmpty
            ? null
            : (homeByKey[_homeItemKey(homeName, homePack)] ??
                  (homeByName[homeName]?.length == 1 ? homeByName[homeName]!.single.id : null));
        final linked = homeId == null ? null : homeItems.firstWhere((item) => item.id == homeId);
        await _repository.saveShoppingItem(
          ShoppingItem(
            id: const Uuid().v4(),
            name: name,
            quantity: quantity <= 0 ? 1 : quantity,
            unit: unit,
            packSize: packSize,
            catalogId: _optionalText(values['catalogid']),
            category: linked?.category ?? (values['category'] ?? ''),
            categoryId: linked?.categoryId,
            icon: linked?.icon ?? _optionalText(values['icon']) ?? 'shopping_basket',
            colorValue: linked?.colorValue ?? _optionalInt(values['color']),
            checked: (values['checked'] ?? '').toLowerCase() == 'true',
            note: values['note'] ?? '',
            homeItemId: homeId,
            position: position++,
          ),
        );
        imported++;
      }
    });
    return CsvImportReport(imported: imported, duplicates: duplicates, skipped: skipped);
  }

  Future<CsvImportReport> importInventory(String csv) async {
    final table = decodeCsv(csv);
    if (table.isEmpty) return const CsvImportReport(imported: 0, duplicates: 0, skipped: 0);
    final header = _header(table.first);
    final existing = await _repository.watchHomeItems().first;
    final seen = {for (final item in existing) _shoppingKey(item.name, item.packSize, item.unit)};
    var imported = 0;
    var duplicates = 0;
    var skipped = 0;
    await _repository.runInTransaction(() async {
      for (final row in table.skip(1)) {
        final values = _rowMap(header, row);
        final name = values['name']?.trim() ?? '';
        if (name.isEmpty) {
          skipped++;
          continue;
        }
        final packSize = values['packsize']?.trim() ?? '';
        final unit = values['unit']?.trim() ?? '';
        if (!seen.add(_shoppingKey(name, packSize, unit))) {
          duplicates++;
          continue;
        }
        final reorderValue = (values['reorderlevel'] ?? '').trim();
        final minimumValue = (values['minquantity'] ?? '').trim();
        final reorder = _parseFiniteNonNegative(reorderValue);
        if (reorderValue.isNotEmpty && reorder == null) {
          skipped++;
          continue;
        }
        final minimumParsed = _parseFiniteNonNegative(minimumValue);
        if (minimumValue.isNotEmpty && minimumParsed == null) {
          skipped++;
          continue;
        }
        final minimum = minimumParsed ?? reorder;
        final quantityValue = (values['quantity'] ?? '').trim();
        final quantity = _parseFiniteNonNegative(quantityValue);
        if (quantityValue.isNotEmpty && quantity == null) {
          skipped++;
          continue;
        }
        await _repository.saveHomeItem(
          HomeItem(
            id: const Uuid().v4(),
            groupId: _optionalText(values['groupid']),
            catalogId: _optionalText(values['catalogid']),
            name: name,
            description: values['description'] ?? '',
            icon: _optionalText(values['icon']) ?? 'inventory',
            colorValue: _optionalInt(values['color']),
            category: values['category'] ?? '',
            categoryId: _optionalText(values['categoryid']),
            location: values['location'] ?? '',
            quantity: quantity ?? 0,
            unit: unit,
            unitId: _optionalText(values['unitid']),
            packSize: packSize,
            minQuantity: minimum,
            reorderLevel: reorder,
            expiresAt: _parseDate((values['expiresat'] ?? '').trim()),
            notes: values['notes'] ?? '',
            lastPurchasedAt: DateTime.tryParse((values['lastpurchased'] ?? '').trim()),
          ),
        );
        imported++;
      }
    });
    if (imported > 0) await _repository.repairHomeItemReferences();
    return CsvImportReport(imported: imported, duplicates: duplicates, skipped: skipped);
  }

  static String encodeCsv(List<String> columns, List<List<String>> rows) {
    final buffer = StringBuffer()..writeln(columns.map(_escape).join(','));
    for (final row in rows) {
      buffer.writeln(row.map(_escape).join(','));
    }
    return buffer.toString();
  }

  /// Parses quoted fields, doubled quotes and CRLF line endings.
  static List<List<String>> decodeCsv(String source) {
    final rows = <List<String>>[];
    final row = <String>[];
    final field = StringBuffer();
    var quoted = false;
    for (var index = 0; index < source.length; index++) {
      final char = source[index];
      if (quoted) {
        if (char == '"') {
          if (index + 1 < source.length && source[index + 1] == '"') {
            field.write('"');
            index++;
          } else {
            quoted = false;
          }
        } else {
          field.write(char);
        }
        continue;
      }
      if (char == '"') {
        quoted = true;
      } else if (char == ',') {
        row.add(field.toString());
        field.clear();
      } else if (char == '\n') {
        row.add(field.toString());
        field.clear();
        if (row.any((value) => value.isNotEmpty)) {
          if (rows.length >= maxCsvRows) throw const FormatException('CSV file has too many rows');
          rows.add(List.of(row));
        }
        row.clear();
      } else if (char != '\r') {
        field.write(char);
      }
    }
    if (field.isNotEmpty || row.isNotEmpty) {
      row.add(field.toString());
      if (row.any((value) => value.isNotEmpty)) rows.add(row);
    }
    return rows;
  }

  static String _escape(String value) {
    if (!value.contains(RegExp('[,"\\n\\r]'))) return value;
    return '"${value.replaceAll('"', '""')}"';
  }

  static Map<String, String> _header(List<String> row) {
    final header = <String, String>{};
    for (var index = 0; index < row.length; index++) {
      header[row[index].trim().toLowerCase()] = '$index';
    }
    return header;
  }

  static Map<String, String> _rowMap(Map<String, String> header, List<String> row) {
    final values = <String, String>{};
    for (final entry in header.entries) {
      final index = int.tryParse(entry.value) ?? -1;
      if (index >= 0 && index < row.length) values[entry.key] = row[index];
    }
    return values;
  }

  static int? _parseMinute(String? value) {
    final clean = value?.trim() ?? '';
    if (clean.isEmpty) return null;
    final parts = clean.split(':');
    if (parts.length != 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return null;
    if (minute < 0 || minute > 59 || hour < 0) return null;
    if (hour == 24) return minute == 0 ? 1440 : null;
    if (hour > 23) return null;
    return hour * 60 + minute;
  }

  static double? _parseFiniteNonNegative(String value) {
    if (value.isEmpty) return null;
    final parsed = double.tryParse(value);
    if (parsed == null || !parsed.isFinite || parsed < 0) return null;
    return parsed;
  }

  static String _formatMinute(int value) {
    final hour = (value ~/ 60) % 24;
    final minute = value % 60;
    return '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
  }

  static String _number(double value) =>
      value == value.roundToDouble() ? value.toInt().toString() : value.toString();

  static String _entryEndDate(Entry entry) {
    final date = entry.date;
    if (date == null) return '';
    if (entry.endDate != null) return entry.endDate!.iso;
    final endMinute = entry.endMinute;
    if (entry.allDay || endMinute == null || endMinute < 1440) return '';
    return date.addDays(endMinute ~/ 1440).iso;
  }

  static String _homeItemKey(String name, String packSize) =>
      '${name.trim().toLowerCase()}|${packSize.trim().toLowerCase()}';

  static String _shoppingKey(String name, String packSize, String unit) =>
      '${name.trim().toLowerCase()}|${packSize.trim().toLowerCase()}|${unit.trim().toLowerCase()}';

  static String? _optionalText(String? value) {
    final clean = value?.trim() ?? '';
    return clean.isEmpty ? null : clean;
  }

  static int? _optionalInt(String? value) {
    final clean = value?.trim() ?? '';
    return clean.isEmpty ? null : int.tryParse(clean);
  }

  static LocalDate? _parseDate(String value) {
    if (value.isEmpty) return null;
    try {
      return LocalDate.parse(value);
    } on FormatException {
      return null;
    }
  }

  static T? _enumByName<T extends Enum>(List<T> values, String? name) {
    for (final value in values) {
      if (value.name == name) return value;
    }
    return null;
  }

  static String _entryFingerprint({
    required String title,
    required String spaceId,
    required LocalDate date,
    required bool allDay,
    required int? startMinute,
    required int? endMinute,
  }) => sha1.convert(utf8.encode('$title|$spaceId|${date.iso}|$allDay|$startMinute|$endMinute')).toString();

  static RecurrenceRule? _parseRecurrence(String value) {
    final clean = value.trim();
    if (clean.isEmpty) return null;
    try {
      final decoded = jsonDecode(clean);
      if (decoded is Map) return RecurrenceRule.fromJson(Map<String, Object?>.from(decoded));
    } catch (_) {
      // A malformed recurrence must not make the whole CSV unimportable.
    }
    return null;
  }
}

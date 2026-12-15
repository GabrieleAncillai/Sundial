import 'dart:convert';

import 'package:sundial_core/sundial_core.dart';

import '../../models/finance.dart';
import '../../models/finance_recurring.dart';

/// Validates a merged sync row against the domain invariants the UI and
/// services rely on. Returns an error string when the row must be skipped, or
/// null when it is safe to write.
///
/// Sync payloads arrive from a paired peer, but pairing is not a guarantee that
/// the peer sent a row this build can read. Reusing the domain constructors
/// here keeps a malformed enum, date, recurrence or range from being committed
/// and then breaking every later read.
String? validateSyncRow(String entity, Map<String, Object?> row) {
  try {
    switch (entity) {
      case 'space':
        _requireString(row, 'id');
        _requireString(row, 'name');
        _requireInt(row, 'color');
        return null;
      case 'tag':
        _requireString(row, 'id');
        _requireString(row, 'name');
        _requireInt(row, 'color');
        return null;
      case 'context':
        _requireString(row, 'id');
        _requireString(row, 'space_id');
        _requireString(row, 'name');
        return null;
      case 'project':
        _requireString(row, 'id');
        _requireString(row, 'space_id');
        _requireString(row, 'name');
        return null;
      case 'habit':
        _validateHabit(row);
        return null;
      case 'habitCompletion':
        _requireString(row, 'habit_id');
        _requireDateKey(row['date_key']);
        final count = row['check_in_count'];
        if (count != null && (count is! int || count < 1 || count > 1000)) {
          throw const FormatException('Invalid habit check-in count');
        }
        return null;
      case 'shiftPattern':
        _validateShiftPattern(row);
        return null;
      case 'shiftSlot':
        _validateShiftSlot(row);
        return null;
      case 'shiftException':
        _validateShiftException(row);
        return null;
      case 'shiftPatternTag':
        _requireString(row, 'pattern_id');
        _requireString(row, 'tag_id');
        return null;
      case 'shiftChecklistItem':
        _requireString(row, 'id');
        _requireString(row, 'pattern_id');
        _requireString(row, 'label');
        final day = row['day_index'];
        if (day != null && (day is! int || day < 0)) throw const FormatException('Invalid checklist day');
        return null;
      case 'shiftChecklistCompletion':
        _requireString(row, 'item_id');
        _requireDateKey(row['date_key']);
        return null;
      case 'entry':
        _validateEntry(row);
        return null;
      case 'reminder':
        _validateReminder(row);
        return null;
      case 'completion':
        _requireString(row, 'entry_id');
        _requireDateKey(row['date_key']);
        return null;
      case 'entryTag':
        _requireString(row, 'entry_id');
        _requireString(row, 'tag_id');
        return null;
      case 'timeEntry':
        _validateTimeEntry(row);
        return null;
      case 'homeCategory':
        _requireString(row, 'id');
        _requireString(row, 'name');
        _requireInt(row, 'color');
        return null;
      case 'homeLocation':
        _requireString(row, 'id');
        _requireString(row, 'name');
        _requireInt(row, 'color');
        return null;
      case 'homeUnit':
        _requireString(row, 'id');
        _requireString(row, 'name');
        // Unknown kinds fall back to HomeUnitKind.other when mapped, so a
        // peer on a newer vocabulary does not lose its unit.
        _optionalString(row, 'kind');
        return null;
      case 'homeItem':
        _validateHomeItem(row);
        return null;
      case 'homeItemLocation':
        _requireString(row, 'home_item_id');
        _requireString(row, 'location_id');
        return null;
      case 'shoppingItem':
        _validateShoppingItem(row);
        return null;
      case 'homePurchase':
        _requireString(row, 'id');
        _requireString(row, 'home_item_id');
        final quantity = row['quantity'];
        if (quantity is! num || !quantity.isFinite || quantity <= 0) {
          throw const FormatException('Invalid purchase quantity');
        }
        _requireDateTime(row, 'purchased_at');
        return null;
      case 'maintenanceLog':
        _requireString(row, 'id');
        _requireString(row, 'entry_id');
        _requireDateKey(row['performed_date_key']);
        _requireDateKey(row['next_due_date_key']);
        final duration = row['duration_minutes'];
        if (duration != null && (duration is! int || duration < 0 || duration > 100000)) {
          throw const FormatException('Invalid maintenance duration');
        }
        return null;
      case 'journalEntry':
        _validateJournalEntry(row);
        return null;
      case 'journalEntryTag':
        _requireString(row, 'entry_id');
        _requireString(row, 'tag_id');
        return null;
      case 'setting':
        _requireString(row, 'key');
        if (row['value'] is! String) throw const FormatException('Setting value is not a string');
        return null;
      case 'financeAccount':
        _validateFinanceAccount(row);
        return null;
      case 'financeCategory':
        _validateFinanceCategory(row);
        return null;
      case 'financeRecurring':
        _validateFinanceRecurring(row);
        return null;
      case 'financeOccurrence':
        _validateFinanceOccurrence(row);
        return null;
      case 'financeTransaction':
        _validateFinanceTransaction(row);
        return null;
      default:
        // An unknown entity is rejected before this point by SyncStore; be
        // conservative for a future entity this build does not know yet.
        return null;
    }
  } on Object catch (error) {
    return '$error';
  }
}

String _requireString(Map<String, Object?> row, String key) {
  final value = row[key];
  if (value is! String || value.isEmpty) throw FormatException('Invalid $key');
  return value;
}

String? _optionalString(Map<String, Object?> row, String key) {
  final value = row[key];
  if (value != null && value is! String) throw FormatException('Invalid $key');
  return value as String?;
}

int _requireInt(Map<String, Object?> row, String key) {
  final value = row[key];
  if (value is! int) throw FormatException('Invalid $key');
  return value;
}

int? _optionalInt(Map<String, Object?> row, String key) {
  final value = row[key];
  if (value != null && value is! int) throw FormatException('Invalid $key');
  return value as int?;
}

DateTime? _optionalDateTime(Object? value, String label) {
  if (value == null) return null;
  if (value is! int || value < -8640000000000000 || value > 8640000000000000) {
    throw FormatException('Invalid $label');
  }
  return DateTime.fromMillisecondsSinceEpoch(value, isUtc: true);
}

DateTime _requireDateTime(Map<String, Object?> row, String key) {
  final value = _optionalDateTime(row[key], key);
  if (value == null) throw FormatException('Missing $key');
  return value;
}

LocalDate _requireDateKey(Object? value) {
  if (value is! int) throw const FormatException('Invalid date key');
  final year = value ~/ 10000;
  final month = (value ~/ 100) % 100;
  final day = value % 100;
  if (year < 1 || year > 9999 || month < 1 || month > 12 || day < 1) {
    throw const FormatException('Invalid date key');
  }
  final first = LocalDate(year, month, 1);
  if (day > first.daysInMonth) throw const FormatException('Invalid date key');
  return LocalDate(year, month, day);
}

LocalDate? _optionalDateKey(Object? value) => value == null ? null : _requireDateKey(value);

void _validateEntry(Map<String, Object?> row) {
  _requireString(row, 'id');
  _requireString(row, 'space_id');
  _requireString(row, 'title');
  final kind = EntryKind.values.byName(_requireString(row, 'kind'));
  final status = EntryStatus.values.byName(_requireString(row, 'status'));
  final priorityText = row['priority'];
  final priority = priorityText == null
      ? EntryPriority.none
      : EntryPriority.values.byName(
          priorityText is String ? priorityText : throw const FormatException('Invalid priority'),
        );
  final allDay = row['all_day'];
  if (allDay is! bool) throw const FormatException('Invalid all_day');
  final readOnly = row['read_only'];
  if (readOnly != null && readOnly is! bool) throw const FormatException('Invalid read_only');
  final startMinute = _optionalInt(row, 'start_minute');
  final endMinute = _optionalInt(row, 'end_minute');
  final zone = _optionalString(row, 'time_zone');
  if (zone != null && zone.isNotEmpty && !isKnownTimeZone(zone)) {
    throw const FormatException('Unknown time zone');
  }
  final rawRecurrence = _optionalString(row, 'recurrence_json');
  final recurrence = rawRecurrence == null
      ? null
      : RecurrenceRule.fromJson(Map<String, Object?>.from(jsonDecode(rawRecurrence) as Map));
  final repeatDays = _optionalInt(row, 'repeat_after_completion_days');
  if (repeatDays != null && (repeatDays <= 0 || repeatDays > 36500)) {
    throw const FormatException('Invalid maintenance interval');
  }
  Entry(
    id: row['id'] as String,
    spaceId: row['space_id'] as String,
    title: row['title'] as String,
    notes: _optionalString(row, 'notes') ?? '',
    kind: kind,
    date: _optionalDateKey(row['date_key']),
    endDate: _optionalDateKey(row['end_date_key']),
    dueDate: _optionalDateKey(row['due_date_key']),
    startMinute: startMinute,
    endMinute: endMinute,
    timeZone: zone,
    contextId: _optionalString(row, 'context_id'),
    projectId: _optionalString(row, 'project_id'),
    icon: _optionalString(row, 'icon') ?? '',
    priority: priority,
    completedAt: _optionalDateTime(row['completed_at'], 'completed_at'),
    allDay: allDay,
    source: _optionalString(row, 'source'),
    externalId: _optionalString(row, 'external_id'),
    readOnly: readOnly is bool && readOnly,
    lastCompletedAt: _optionalDateTime(row['last_completed_at'], 'last_completed_at'),
    repeatAfterCompletionDays: repeatDays,
    status: status,
    recurrence: recurrence,
    createdAt: _requireDateTime(row, 'created_at'),
    updatedAt: _requireDateTime(row, 'updated_at'),
    deletedAt: _optionalDateTime(row['deleted_at'], 'deleted_at'),
    startAt: _optionalDateTime(row['start_at'], 'start_at'),
    endAt: _optionalDateTime(row['end_at'], 'end_at'),
  );
}

void _validateReminder(Map<String, Object?> row) {
  _requireString(row, 'id');
  _requireString(row, 'entry_id');
  final offset = _optionalInt(row, 'offset_minutes');
  if (offset != null && offset.abs() > 525600) throw const FormatException('Invalid reminder offset');
  final time = _optionalInt(row, 'time_minute');
  if (time != null && (time < 0 || time >= 1440)) throw const FormatException('Invalid reminder time');
  final enabled = row['enabled'];
  if (enabled != null && enabled is! bool) throw const FormatException('Invalid reminder enabled');
}

void _validateShiftPattern(Map<String, Object?> row) {
  _requireString(row, 'id');
  _requireString(row, 'space_id');
  _requireString(row, 'name');
  final zone = row['time_zone'];
  if (zone is! String || !isKnownTimeZone(zone)) throw const FormatException('Unknown shift time zone');
  final cycle = _optionalInt(row, 'cycle_days');
  if (cycle == null || cycle < 1 || cycle > 3660) throw const FormatException('Invalid shift cycle');
  _requireDateKey(row['anchor_date_key']);
  for (final key in const ['commute_minutes', 'wind_down_minutes']) {
    final value = _optionalInt(row, key);
    if (value != null && (value < 0 || value > 1440)) throw FormatException('Invalid $key');
  }
  final enabled = row['enabled'];
  if (enabled != null && enabled is! bool) throw const FormatException('Invalid shift enabled');
}

void _validateShiftSlot(Map<String, Object?> row) {
  _requireString(row, 'sync_id');
  _requireString(row, 'pattern_id');
  final day = _optionalInt(row, 'day_index');
  if (day == null || day < 0 || day > 3660) throw const FormatException('Invalid shift day');
  final start = _optionalInt(row, 'start_minute');
  final end = _optionalInt(row, 'end_minute');
  if (start == null || start < 0 || start >= 1440) throw const FormatException('Invalid shift start');
  if (end == null || end <= start || end > 2880) throw const FormatException('Invalid shift end');
  if (row['label'] is! String) throw const FormatException('Invalid shift label');
}

void _validateShiftException(Map<String, Object?> row) {
  _requireString(row, 'sync_id');
  _requireString(row, 'pattern_id');
  _requireDateKey(row['date_key']);
  final type = row['type'];
  if (type is! String || !ShiftExceptionType.values.any((value) => value.name == type)) {
    throw const FormatException('Invalid shift exception type');
  }
  final start = _optionalInt(row, 'start_minute');
  final end = _optionalInt(row, 'end_minute');
  if (start != null && (start < 0 || start >= 1440)) throw const FormatException('Invalid exception start');
  if (end != null && (end <= 0 || end > 2880)) throw const FormatException('Invalid exception end');
  if (start != null && end != null && end <= start) throw const FormatException('Invalid exception range');
}

void _validateHabit(Map<String, Object?> row) {
  _requireString(row, 'id');
  _requireString(row, 'space_id');
  _requireString(row, 'name');
  final count = row['target_per_week'];
  if (count != null && (count is! int || count < 1 || count > 100)) {
    throw const FormatException('Invalid habit target');
  }
  final period = row['target_period'];
  if (period != null && (period is! String || (period != 'week' && period != 'month'))) {
    throw const FormatException('Invalid habit period');
  }
  final weekdays = row['weekdays'];
  if (weekdays != null) {
    if (weekdays is! String) throw const FormatException('Invalid habit weekdays');
    if (weekdays.trim().isNotEmpty) {
      for (final part in weekdays.split(',')) {
        final day = int.tryParse(part.trim());
        if (day == null || day < 1 || day > 7) throw const FormatException('Invalid habit weekday');
      }
    }
  }
  final archived = row['archived'];
  if (archived != null && archived is! bool) throw const FormatException('Invalid habit archived');
}

void _validateTimeEntry(Map<String, Object?> row) {
  _requireString(row, 'id');
  _requireString(row, 'entry_id');
  _requireDateTime(row, 'started_at');
  final started = _requireDateTime(row, 'started_at');
  final ended = _optionalDateTime(row['ended_at'], 'ended_at');
  if (ended != null && ended.isBefore(started)) throw const FormatException('Session ends before it starts');
  final occurrence = row['occurrence_date_key'];
  if (occurrence != null) _requireDateKey(occurrence);
  _optionalDateTime(row['edited_at'], 'edited_at');
  if (row['note'] != null && row['note'] is! String) throw const FormatException('Invalid time entry note');
}

void _validateHomeItem(Map<String, Object?> row) {
  _requireString(row, 'id');
  _requireString(row, 'name');
  for (final key in const ['quantity', 'min_quantity', 'reorder_level']) {
    final value = row[key];
    if (value == null) continue;
    if (value is! num || !value.isFinite || value < 0) throw FormatException('Invalid $key');
  }
  final expires = row['expires_date_key'];
  if (expires != null) _requireDateKey(expires);
  final color = row['color'];
  if (color != null && color is! int) throw const FormatException('Invalid home item color');
}

void _validateShoppingItem(Map<String, Object?> row) {
  _requireString(row, 'id');
  _requireString(row, 'name');
  final quantity = row['quantity'];
  if (quantity != null && (quantity is! num || !quantity.isFinite || quantity < 0)) {
    throw const FormatException('Invalid shopping quantity');
  }
  final checked = row['checked'];
  if (checked != null && checked is! bool) throw const FormatException('Invalid shopping checked');
  final position = row['position'];
  if (position != null && position is! int) throw const FormatException('Invalid shopping position');
}

void _validateJournalEntry(Map<String, Object?> row) {
  _requireString(row, 'id');
  _requireDateKey(row['date_key']);
  final text = row['text'];
  if (text is! String || text.isEmpty) throw const FormatException('Invalid journal text');
  _requireDateTime(row, 'created_at');
  _requireDateTime(row, 'updated_at');
  _optionalDateTime(row['deleted_at'], 'deleted_at');
}

void _validateFinanceAccount(Map<String, Object?> row) {
  _requireString(row, 'id');
  _requireString(row, 'name');
  FinanceAccountKind.parse(_requireString(row, 'kind'));
  _requireString(row, 'currency');
  _optionalInt(row, 'opening_balance_minor');
  _requireDateKey(row['opening_date_key']);
  final statement = _optionalInt(row, 'statement_day');
  if (statement != null && (statement < 1 || statement > 31)) {
    throw const FormatException('Invalid statement day');
  }
  final payment = _optionalInt(row, 'payment_days');
  if (payment != null && (payment < 0 || payment > 365)) throw const FormatException('Invalid payment days');
  final credit = _optionalInt(row, 'credit_limit_minor');
  if (credit != null && credit < 0) throw const FormatException('Invalid credit limit');
}

void _validateFinanceCategory(Map<String, Object?> row) {
  _requireString(row, 'id');
  _requireString(row, 'name');
  FinanceDirection.parse(_requireString(row, 'direction'));
}

void _validateFinanceRecurring(Map<String, Object?> row) {
  _requireString(row, 'id');
  _requireString(row, 'name');
  FinanceDirection.parse(_requireString(row, 'direction'));
  _requireString(row, 'account_id');
  _requireString(row, 'currency');
  FinanceAmountMode.parse(_requireString(row, 'amount_mode'));
  final fixed = _optionalInt(row, 'fixed_amount_minor');
  if (fixed != null && fixed < 0) throw const FormatException('Invalid fixed amount');
  RecurrenceRule.fromJson(
    Map<String, Object?>.from(jsonDecode(_requireString(row, 'recurrence_json')) as Map),
  );
  final windowMode = row['window_mode'];
  if (windowMode is! String || !FinanceWindowMode.values.any((value) => value.name == windowMode)) {
    throw const FormatException('Invalid finance window mode');
  }
  final payByDay = _optionalInt(row, 'pay_by_day');
  if (payByDay != null && (payByDay < 1 || payByDay > 31)) throw const FormatException('Invalid pay-by day');
  final windowDays = _optionalInt(row, 'window_days');
  if (windowDays != null && (windowDays < 1 || windowDays > 365)) {
    throw const FormatException('Invalid window days');
  }
  FinancePosting.parse(_requireString(row, 'posting'));
  final offsets = row['reminder_offsets_json'];
  if (offsets != null) {
    if (offsets is! String) throw const FormatException('Invalid reminder offsets');
    final decoded = jsonDecode(offsets);
    if (decoded is! List || decoded.length > 100) throw const FormatException('Invalid reminder offsets');
    for (final value in decoded) {
      if (value is! int || value < 0 || value > 3660) throw const FormatException('Invalid reminder offset');
    }
  }
  _requireDateKey(row['start_date_key']);
  final active = row['active'];
  if (active != null && active is! bool) throw const FormatException('Invalid finance active');
}

void _validateFinanceOccurrence(Map<String, Object?> row) {
  _requireString(row, 'id');
  _requireString(row, 'recurring_id');
  _requireDateKey(row['occurrence_date_key']);
  _requireDateKey(row['due_date_key']);
  _requireDateKey(row['window_end_key']);
  FinanceOccurrenceStatus.parse(_requireString(row, 'status'));
  final amount = _optionalInt(row, 'amount_minor');
  if (amount != null && amount < 0) throw const FormatException('Invalid occurrence amount');
  _optionalDateTime(row['paid_at'], 'paid_at');
}

void _validateFinanceTransaction(Map<String, Object?> row) {
  _requireString(row, 'id');
  _requireString(row, 'account_id');
  _requireDateKey(row['date_key']);
  FinanceDirection.parse(_requireString(row, 'direction'));
  final amount = _requireInt(row, 'amount_minor');
  if (amount < 0) throw const FormatException('Invalid transaction amount');
  _requireString(row, 'currency');
  final occurrence = row['occurrence_date_key'];
  if (occurrence != null) _requireDateKey(occurrence);
  final fxRate = _optionalString(row, 'fx_rate');
  if (fxRate != null && fxRate.isNotEmpty) ExchangeRate.parse(fxRate);
  final fxSource = _optionalString(row, 'fx_source');
  if (fxSource != null && fxSource != 'frankfurter' && fxSource != 'manual') {
    throw const FormatException('Invalid fx source');
  }
  final fxDate = row['fx_rate_date_key'];
  if (fxDate != null) _requireDateKey(fxDate);
  final fxConverted = _optionalInt(row, 'fx_converted_minor');
  if (fxConverted != null && fxConverted < 0) throw const FormatException('Invalid converted amount');
  final postedLate = row['posted_late'];
  if (postedLate != null && postedLate is! bool) throw const FormatException('Invalid posted late');
}

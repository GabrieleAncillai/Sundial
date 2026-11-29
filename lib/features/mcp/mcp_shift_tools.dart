import 'package:sundial_core/sundial_core.dart';
import 'package:uuid/uuid.dart';

import '../../models/shift_checklist.dart';
import 'mcp_errors.dart';
import 'mcp_tool_context.dart';
import 'mcp_tool_schema.dart';
import 'mcp_validation.dart';

enum _DaySetType { pattern, working, free, override, extra }

/// Work-shift tools. Every write goes through [PlannerRepository] so pattern
/// validation, per-row child diffing and per-day overrides match the editor.
class McpShiftTools implements McpToolModule {
  const McpShiftTools();

  static const _paginationProperties = <String, Object?>{
    'limit': {
      'type': 'integer',
      'minimum': 1,
      'maximum': McpPagination.maxLimit,
      'default': McpPagination.defaultLimit,
    },
    'cursor': {'type': 'string', 'description': 'Opaque cursor returned by the preceding page.'},
  };

  static const _dateRangeProperties = <String, Object?>{
    'start': {'type': 'string', 'description': 'First viewer-local date, YYYY-MM-DD.'},
    'end': {'type': 'string', 'description': 'Last viewer-local date, YYYY-MM-DD.'},
  };

  static const _patternIdProperty = <String, Object?>{
    'type': 'string',
    'minLength': 1,
    'maxLength': 128,
    'description': 'Shift pattern id.',
  };

  @override
  List<Map<String, Object?>> tools() => [
    mcpToolDefinition(
      'work.next_shifts',
      'Next Work shifts ordered by start, including a shift that is already in progress. '
          'Searches up to 366 days ahead.',
      {
        'count': {'type': 'integer', 'minimum': 1, 'maximum': 50, 'default': 5},
      },
      idempotent: true,
    ),
    mcpToolDefinition(
      'work.shifts',
      'List shift occurrences in an inclusive viewer-local range, optionally filtered by '
          'Work context or tag. Overnight tails appear on every display date they cover.',
      {
        ..._dateRangeProperties,
        'contextId': {'type': 'string', 'maxLength': 128, 'description': 'Work context (job) filter.'},
        'tagId': {'type': 'string', 'maxLength': 128, 'description': 'Pattern tag filter.'},
        ..._paginationProperties,
      },
      idempotent: true,
    ),
    mcpToolDefinition(
      'shifts.patterns.list',
      'List Work shift patterns with their slots, exceptions, tags and checklist items.',
      _paginationProperties,
      idempotent: true,
    ),
    mcpToolDefinition(
      'shifts.patterns.get',
      'Read one Work shift pattern with its checklist items.',
      {'patternId': _patternIdProperty},
      required: const ['patternId'],
      idempotent: true,
    ),
    mcpToolDefinition(
      'shifts.patterns.save',
      'Create or patch a Work shift pattern. Slots, exceptions, tags and checklist items replace '
          'their children when present; omitted arrays keep the current children. Missing child '
          'ids get stable UUIDs, and overlapping slots are rejected.',
      {
        'patternId': {
          'type': 'string',
          'maxLength': 128,
          'description': 'Existing pattern id. Omit to create a pattern with a new UUID.',
        },
        'spaceId': {
          'type': 'string',
          'enum': ['work'],
          'default': 'work',
        },
        'name': {'type': 'string', 'minLength': 1, 'maxLength': 200},
        'contextId': {
          'type': ['string', 'null'],
          'description': 'Work context (job) id, or null for no job.',
        },
        'timeZone': {'type': 'string', 'minLength': 1, 'maxLength': 100},
        'cycleDays': {'type': 'integer', 'minimum': 1, 'maximum': 28},
        'anchorDate': {'type': 'string', 'description': 'Cycle anchor date, YYYY-MM-DD.'},
        'slots': {
          'type': 'array',
          'maxItems': 200,
          'items': {
            'type': 'object',
            'additionalProperties': false,
            'properties': {
              'syncId': {'type': 'string', 'maxLength': 128},
              'dayIndex': {'type': 'integer', 'minimum': 0},
              'label': {'type': 'string', 'maxLength': 200},
              'startMinute': {'type': 'integer', 'minimum': 0, 'maximum': 1439},
              'endMinute': {'type': 'integer', 'minimum': 1, 'maximum': 2880},
            },
            'required': const ['dayIndex', 'startMinute', 'endMinute'],
          },
        },
        'exceptions': {
          'type': 'array',
          'maxItems': 200,
          'items': {
            'type': 'object',
            'additionalProperties': false,
            'properties': {
              'syncId': {'type': 'string', 'maxLength': 128},
              'date': {'type': 'string', 'description': 'YYYY-MM-DD'},
              'type': {
                'type': 'string',
                'enum': const ['free', 'override', 'extra'],
              },
              'startMinute': {'type': 'integer', 'minimum': 0, 'maximum': 1439},
              'endMinute': {'type': 'integer', 'minimum': 1, 'maximum': 2880},
              'note': {'type': 'string', 'maxLength': 500},
            },
            'required': const ['date', 'type'],
          },
        },
        'tagIds': {
          'type': 'array',
          'maxItems': 50,
          'items': {'type': 'string', 'maxLength': 128},
        },
        'commuteMinutes': {
          'type': ['integer', 'null'],
          'minimum': 0,
          'maximum': 1440,
        },
        'windDownMinutes': {
          'type': ['integer', 'null'],
          'minimum': 0,
          'maximum': 1440,
        },
        'enabled': {'type': 'boolean'},
        'checklistItems': {
          'type': 'array',
          'maxItems': 200,
          'items': {
            'type': 'object',
            'additionalProperties': false,
            'properties': {
              'id': {'type': 'string', 'maxLength': 128},
              'label': {'type': 'string', 'minLength': 1, 'maxLength': 500},
              'dayIndex': {
                'type': ['integer', 'null'],
                'minimum': 0,
                'maximum': 27,
              },
            },
            'required': const ['label'],
          },
        },
      },
      write: true,
      idempotent: true,
    ),
    mcpToolDefinition(
      'shifts.patterns.delete',
      'Soft-delete a Work shift pattern.',
      {'patternId': _patternIdProperty},
      required: const ['patternId'],
      write: true,
      destructive: true,
      idempotent: true,
    ),
    mcpToolDefinition(
      'shifts.day.set',
      'Set the shift for one pattern on one date: pattern (clear the override), working/override, '
          'extra or free. Working and override reuse the suggested times when times are omitted.',
      {
        'patternId': _patternIdProperty,
        'date': {'type': 'string', 'description': 'YYYY-MM-DD'},
        'type': {
          'type': 'string',
          'enum': const ['pattern', 'working', 'free', 'override', 'extra'],
        },
        'startMinute': {'type': 'integer', 'minimum': 0, 'maximum': 1439},
        'endMinute': {'type': 'integer', 'minimum': 1, 'maximum': 2880},
        'note': {'type': 'string', 'maxLength': 500},
      },
      required: const ['patternId', 'date', 'type'],
      write: true,
      idempotent: true,
    ),
    mcpToolDefinition(
      'shifts.checklist.list',
      'List a pattern\'s checklist items. Pair date with slotKey to include that shift '
          'occurrence\'s completion state; both or neither must be supplied.',
      {
        'patternId': _patternIdProperty,
        'date': {'type': 'string', 'description': 'Shift date in the pattern timezone, YYYY-MM-DD.'},
        'slotKey': {'type': 'string', 'maxLength': 300, 'description': 'slotKey from work.shifts.'},
        ..._paginationProperties,
      },
      required: const ['patternId'],
      idempotent: true,
    ),
    mcpToolDefinition(
      'shifts.checklist.set',
      'Set or clear one checklist item on one shift occurrence. Completion is keyed by '
          'pattern, date and slotKey, so another shift or date stays untouched.',
      {
        'patternId': _patternIdProperty,
        'date': {'type': 'string', 'description': 'Shift date in the pattern timezone, YYYY-MM-DD.'},
        'slotKey': {'type': 'string', 'minLength': 1, 'maxLength': 300},
        'itemId': {'type': 'string', 'minLength': 1, 'maxLength': 128},
        'completed': {'type': 'boolean'},
      },
      required: const ['patternId', 'date', 'slotKey', 'itemId', 'completed'],
      write: true,
      idempotent: true,
    ),
  ];

  @override
  Map<String, McpToolHandler> handlers() => {
    'work.next_shifts': _nextShifts,
    'work.shifts': _listShifts,
    'shifts.patterns.list': _listPatterns,
    'shifts.patterns.get': _getPattern,
    'shifts.patterns.save': _savePattern,
    'shifts.patterns.delete': _deletePattern,
    'shifts.day.set': _setDay,
    'shifts.checklist.list': _listChecklist,
    'shifts.checklist.set': _setChecklist,
  };

  Future<Map<String, Object?>> _nextShifts(McpToolContext context, Map<String, Object?> arguments) async {
    final count = McpArguments.integer(arguments, 'count', fallback: 5, min: 1, max: 50);
    final now = context.clock().toUtc();
    final today = context.today;
    final shifts = await context.repository
        .watchShifts(today.addDays(-1), today.addDays(366), context.deviceTimeZone())
        .first;
    final unique = <String, ShiftOccurrence>{};
    for (final shift in shifts) {
      if (!shift.endAt.isAfter(now)) continue;
      unique.putIfAbsent('${shift.pattern.id}|${shift.date.key}|${shift.slotKey}', () => shift);
    }
    final ordered = unique.values.toList()
      ..sort((a, b) {
        final byStart = a.startAt.compareTo(b.startAt);
        if (byStart != 0) return byStart;
        final byName = a.pattern.name.compareTo(b.pattern.name);
        if (byName != 0) return byName;
        return a.slotKey.compareTo(b.slotKey);
      });
    final selected = ordered.take(count).toList();
    return {
      'generatedAt': now.toIso8601String(),
      'shifts': [for (final shift in selected) _shiftJson(shift)],
      'count': selected.length,
      'total': ordered.length,
      'truncated': ordered.length > selected.length,
    };
  }

  Future<Map<String, Object?>> _listShifts(McpToolContext context, Map<String, Object?> arguments) async {
    final today = context.today;
    final (start, end) = _dateRange(arguments, defaultStart: today, defaultDays: 30);
    final contextId = _optionalString(arguments, 'contextId', maxLength: 128);
    if (contextId != null) await _requireWorkContext(context, contextId);
    final tagId = _optionalString(arguments, 'tagId', maxLength: 128);
    if (tagId != null) await _requireWorkTag(context, tagId);
    final shifts = await context.repository.watchShifts(start, end, context.deviceTimeZone()).first;
    final matching = [
      for (final shift in shifts)
        if ((contextId == null || shift.pattern.contextId == contextId) &&
            (tagId == null || shift.pattern.tagIds.contains(tagId)))
          shift,
    ];
    final page = McpPagination.page(
      matching,
      arguments,
      fingerprint: McpPagination.fingerprint('work.shifts', arguments),
    );
    return {
      'start': start.iso,
      'end': end.iso,
      'shifts': [for (final shift in page.items) _shiftJson(shift)],
      'total': matching.length,
      'nextCursor': page.nextCursor,
    };
  }

  Future<Map<String, Object?>> _listPatterns(McpToolContext context, Map<String, Object?> arguments) async {
    final patterns = await context.repository.watchShiftPatterns().first;
    final sorted = [...patterns]..sort(_comparePatterns);
    final page = McpPagination.page(
      sorted,
      arguments,
      fingerprint: McpPagination.fingerprint('shifts.patterns.list', arguments),
    );
    final result = <Map<String, Object?>>[];
    for (final pattern in page.items) {
      final items = await context.repository.readShiftChecklistItems(pattern.id);
      result.add(_patternJson(pattern, items));
    }
    return {'patterns': result, 'total': sorted.length, 'nextCursor': page.nextCursor};
  }

  Future<Map<String, Object?>> _getPattern(McpToolContext context, Map<String, Object?> arguments) async {
    final pattern = await _requirePattern(
      context,
      McpArguments.string(arguments, 'patternId', maxLength: 128),
    );
    final items = await context.repository.readShiftChecklistItems(pattern.id);
    return _patternJson(pattern, items);
  }

  Future<Map<String, Object?>> _savePattern(McpToolContext context, Map<String, Object?> arguments) {
    return context.write(() async {
      final patternId = _optionalString(arguments, 'patternId', maxLength: 128);
      final existing = patternId == null ? null : await _requirePattern(context, patternId);
      final spaceId = arguments.containsKey('spaceId')
          ? McpArguments.string(arguments, 'spaceId', maxLength: 64)
          : (existing?.spaceId ?? 'work');
      if (spaceId != 'work') {
        throw const McpException.invalidParams('Shifts belong to the Work space');
      }
      await _requireWorkSpace(context);
      final name = arguments.containsKey('name')
          ? McpArguments.string(arguments, 'name', maxLength: 200)
          : existing?.name;
      if (name == null) {
        throw const McpException.invalidParams('name is required for a new shift pattern');
      }
      final timeZone = arguments.containsKey('timeZone')
          ? McpArguments.string(arguments, 'timeZone', maxLength: 100)
          : (existing?.timeZone ?? context.deviceTimeZone());
      if (!isKnownTimeZone(timeZone)) {
        throw McpException.invalidParams('Unknown timeZone: $timeZone');
      }
      final cycleDays = arguments.containsKey('cycleDays')
          ? McpArguments.integer(arguments, 'cycleDays', min: 1, max: 28)
          : (existing?.cycleDays ?? 7);
      final anchorDate = arguments.containsKey('anchorDate')
          ? McpArguments.date(arguments, 'anchorDate')
          : (existing?.anchorDate ?? context.today);
      final contextId = arguments.containsKey('contextId')
          ? _optionalNullableId(arguments, 'contextId')
          : existing?.contextId;
      if (contextId != null) await _requireWorkContext(context, contextId);
      final tagIds = arguments.containsKey('tagIds')
          ? McpArguments.stringSet(arguments, 'tagIds')
          : (existing?.tagIds ?? const <String>{});
      await _requireWorkTags(context, tagIds);
      final commuteMinutes = arguments.containsKey('commuteMinutes')
          ? McpArguments.nullableInt(arguments, 'commuteMinutes', min: 0, max: 1440)
          : existing?.commuteMinutes;
      final windDownMinutes = arguments.containsKey('windDownMinutes')
          ? McpArguments.nullableInt(arguments, 'windDownMinutes', min: 0, max: 1440)
          : existing?.windDownMinutes;
      final enabled = arguments.containsKey('enabled')
          ? McpArguments.boolean(arguments, 'enabled')
          : (existing?.enabled ?? true);
      final slots = arguments.containsKey('slots')
          ? _slotsFromArguments(
              McpArguments.list(arguments, 'slots'),
              existing?.slots ?? const <ShiftSlot>[],
              cycleDays,
            )
          : (existing?.slots ?? const <ShiftSlot>[]);
      final exceptions = arguments.containsKey('exceptions')
          ? _exceptionsFromArguments(
              McpArguments.list(arguments, 'exceptions'),
              existing?.exceptions ?? const <ShiftException>[],
            )
          : (existing?.exceptions ?? const <ShiftException>[]);
      final pattern = _buildPattern(
        id: existing?.id ?? const Uuid().v4(),
        spaceId: spaceId,
        contextId: contextId,
        name: name,
        timeZone: timeZone,
        cycleDays: cycleDays,
        anchorDate: anchorDate,
        slots: slots,
        exceptions: exceptions,
        tagIds: tagIds,
        commuteMinutes: commuteMinutes,
        windDownMinutes: windDownMinutes,
        enabled: enabled,
      );
      if (pattern.findConflicts().isNotEmpty) {
        throw const McpException.invalidParams(
          'Shift slots overlap; split the conflicting slots or add a day exception',
        );
      }

      await context.repository.saveShiftPattern(pattern, previous: existing);
      if (arguments.containsKey('checklistItems')) {
        final previousItems = await context.repository.readShiftChecklistItems(pattern.id);
        final items = _checklistFromArguments(
          McpArguments.list(arguments, 'checklistItems'),
          pattern.id,
          previousItems,
          cycleDays,
        );
        await context.repository.saveShiftChecklistItems(
          pattern.id,
          items,
          previousIds: {for (final item in previousItems) item.id},
        );
      }

      final saved = await _requirePattern(context, pattern.id);
      final items = await context.repository.readShiftChecklistItems(pattern.id);
      return {'created': existing == null, 'updated': existing != null, ..._patternJson(saved, items)};
    });
  }

  Future<Map<String, Object?>> _deletePattern(McpToolContext context, Map<String, Object?> arguments) {
    return context.write(() async {
      final pattern = await _requirePattern(
        context,
        McpArguments.string(arguments, 'patternId', maxLength: 128),
      );
      await context.repository.deleteShiftPattern(pattern.id);
      return {'deleted': true, 'patternId': pattern.id};
    });
  }

  Future<Map<String, Object?>> _setDay(McpToolContext context, Map<String, Object?> arguments) {
    return context.write(() async {
      final pattern = await _requirePattern(
        context,
        McpArguments.string(arguments, 'patternId', maxLength: 128),
      );
      if (!pattern.enabled) {
        throw const McpException.invalidParams('Enable the pattern before changing one day');
      }
      final date = McpArguments.date(arguments, 'date');
      final mode = McpArguments.enumValue(arguments, 'type', _DaySetType.values);
      final note = McpArguments.string(arguments, 'note', optional: true, maxLength: 500);
      final hasTimes = arguments['startMinute'] != null || arguments['endMinute'] != null;
      ShiftException? exception;
      switch (mode) {
        case _DaySetType.pattern:
          if (hasTimes) {
            throw const McpException.invalidParams('A pattern day cannot carry shift times');
          }
        case _DaySetType.free:
          if (hasTimes) {
            throw const McpException.invalidParams('A free day cannot carry shift times');
          }
          exception = ShiftException(
            syncId: 'day:${pattern.id}:${date.key}',
            date: date,
            type: ShiftExceptionType.free,
            note: note,
          );
        case _DaySetType.working:
        case _DaySetType.override:
        case _DaySetType.extra:
          final suggested = suggestedShiftTimes(pattern, date);
          final startMinute = arguments.containsKey('startMinute')
              ? McpArguments.integer(arguments, 'startMinute', min: 0, max: 1439)
              : (mode == _DaySetType.extra ? null : suggested?.startMinute);
          final endMinute = arguments.containsKey('endMinute')
              ? McpArguments.integer(arguments, 'endMinute', min: 1, max: 2880)
              : (mode == _DaySetType.extra ? null : suggested?.endMinute);
          if (startMinute == null || endMinute == null) {
            throw const McpException.invalidParams('startMinute and endMinute are required for this shift');
          }
          if (endMinute <= startMinute) {
            throw const McpException.invalidParams('endMinute must be after startMinute');
          }
          exception = ShiftException(
            syncId: 'day:${pattern.id}:${date.key}',
            date: date,
            type: mode == _DaySetType.extra ? ShiftExceptionType.extra : ShiftExceptionType.override,
            startMinute: startMinute,
            endMinute: endMinute,
            note: note,
          );
      }
      final updated = _buildPattern(
        id: pattern.id,
        spaceId: pattern.spaceId,
        contextId: pattern.contextId,
        name: pattern.name,
        timeZone: pattern.timeZone,
        cycleDays: pattern.cycleDays,
        anchorDate: pattern.anchorDate,
        slots: pattern.slots,
        exceptions: [
          for (final existing in pattern.exceptions)
            if (existing.date != date) existing,
          ?exception,
        ],
        tagIds: pattern.tagIds,
        commuteMinutes: pattern.commuteMinutes,
        windDownMinutes: pattern.windDownMinutes,
        enabled: pattern.enabled,
      );
      if (updated.findConflicts().isNotEmpty) {
        throw const McpException.invalidParams(
          'That shift would overlap another shift; choose different times',
        );
      }
      await context.repository.setShiftDayOverride(pattern.id, date, exception);
      final saved = await _requirePattern(context, pattern.id);
      return {
        'patternId': pattern.id,
        'date': date.iso,
        'mode': mode.name,
        'day': shiftDayOverrideFor(saved, date).name,
        'exception': exception == null ? null : _exceptionJson(exception),
        'slots': [for (final slot in saved.slotsFor(date)) _slotJson(slot)],
      };
    });
  }

  Future<Map<String, Object?>> _listChecklist(McpToolContext context, Map<String, Object?> arguments) async {
    final pattern = await _requirePattern(
      context,
      McpArguments.string(arguments, 'patternId', maxLength: 128),
    );
    final date = arguments['date'] == null ? null : McpArguments.date(arguments, 'date');
    final slotKey = _optionalString(arguments, 'slotKey', maxLength: 300);
    if ((date == null) != (slotKey == null)) {
      throw const McpException.invalidParams('date and slotKey must be provided together');
    }
    if (date != null) _requireSlot(pattern, date, slotKey!);
    var items = await context.repository.readShiftChecklistItems(pattern.id);
    if (date != null) {
      final dayIndex = pattern.cycleIndexFor(date);
      items = [
        for (final item in items)
          if (item.dayIndex == null || item.dayIndex == dayIndex) item,
      ];
    }
    final done = date == null
        ? const <String>{}
        : await context.repository.readShiftChecklistCompletions(pattern.id, date, slotKey: slotKey!);
    final page = McpPagination.page(
      items,
      arguments,
      fingerprint: McpPagination.fingerprint('shifts.checklist.list', arguments),
    );
    return {
      'patternId': pattern.id,
      if (date != null) 'date': date.iso,
      'slotKey': ?slotKey,
      'items': [
        for (final item in page.items)
          {
            'id': item.id,
            'label': item.label,
            'dayIndex': item.dayIndex,
            'position': item.position,
            'completed': done.contains(item.id),
          },
      ],
      'total': items.length,
      'completed': items.where((item) => done.contains(item.id)).length,
      'nextCursor': page.nextCursor,
    };
  }

  Future<Map<String, Object?>> _setChecklist(McpToolContext context, Map<String, Object?> arguments) {
    return context.write(() async {
      final pattern = await _requirePattern(
        context,
        McpArguments.string(arguments, 'patternId', maxLength: 128),
      );
      final date = McpArguments.date(arguments, 'date');
      final slotKey = McpArguments.string(arguments, 'slotKey', maxLength: 300);
      _requireSlot(pattern, date, slotKey);
      final itemId = McpArguments.string(arguments, 'itemId', maxLength: 128);
      final items = await context.repository.readShiftChecklistItems(pattern.id);
      final item = items.where((candidate) => candidate.id == itemId).firstOrNull;
      if (item == null) {
        throw McpException.invalidParams('Unknown itemId for this pattern: $itemId');
      }
      final dayIndex = pattern.cycleIndexFor(date);
      if (item.dayIndex != null && item.dayIndex != dayIndex) {
        throw const McpException.invalidParams('Checklist item does not apply to this cycle day');
      }
      final completed = McpArguments.boolean(arguments, 'completed');
      await context.repository.setShiftChecklistCompleted(
        itemId,
        date,
        completed: completed,
        slotKey: slotKey,
      );
      final done = await context.repository.readShiftChecklistCompletions(pattern.id, date, slotKey: slotKey);
      return {
        'patternId': pattern.id,
        'date': date.iso,
        'slotKey': slotKey,
        'itemId': itemId,
        'completed': done.contains(itemId),
        'completedItemIds': done.toList()..sort(),
      };
    });
  }

  (LocalDate, LocalDate) _dateRange(
    Map<String, Object?> arguments, {
    required LocalDate defaultStart,
    required int defaultDays,
  }) {
    final start = arguments.containsKey('start') ? McpArguments.date(arguments, 'start') : defaultStart;
    final end = arguments.containsKey('end')
        ? McpArguments.date(arguments, 'end')
        : start.addDays(defaultDays);
    if (end.isBefore(start) || end.differenceInDays(start) > 366) {
      throw const McpException.invalidParams('Invalid start/end range');
    }
    return (start, end);
  }

  Future<ShiftPattern> _requirePattern(McpToolContext context, String id) async {
    final patterns = await context.repository.watchShiftPatterns().first;
    for (final pattern in patterns) {
      if (pattern.id == id) return pattern;
    }
    throw McpException.invalidParams('Unknown patternId: $id');
  }

  Future<void> _requireWorkSpace(McpToolContext context) async {
    final spaces = await context.repository.watchSpaces().first;
    if (!spaces.any((space) => space.id == 'work')) {
      throw const McpException.invalidParams('Unknown spaceId: work');
    }
  }

  Future<void> _requireWorkContext(McpToolContext context, String id) async {
    final contexts = await context.repository.watchContexts().first;
    final item = contexts.where((context) => context.id == id).firstOrNull;
    if (item == null) throw McpException.invalidParams('Unknown contextId: $id');
    if (item.spaceId != 'work') {
      throw McpException.invalidParams('Context is not in the Work space: $id');
    }
  }

  Future<void> _requireWorkTag(McpToolContext context, String id) async {
    final tags = await context.repository.watchTags().first;
    final tag = tags.where((tag) => tag.id == id).firstOrNull;
    if (tag == null) throw McpException.invalidParams('Unknown tagId: $id');
    if (!tag.appliesTo('work')) {
      throw McpException.invalidParams('Tag does not apply to the Work space: $id');
    }
  }

  Future<void> _requireWorkTags(McpToolContext context, Set<String> ids) async {
    for (final id in ids) {
      await _requireWorkTag(context, id);
    }
  }

  void _requireSlot(ShiftPattern pattern, LocalDate date, String slotKey) {
    final match = pattern.slotsFor(date).any((slot) => slot.key == slotKey);
    if (!match) {
      throw McpException.invalidParams('Unknown slotKey for this pattern and date: $slotKey');
    }
  }

  List<ShiftSlot> _slotsFromArguments(List<Object?> raw, List<ShiftSlot> existing, int cycleDays) {
    final used = <String>{};
    final reused = List<bool>.filled(existing.length, false);
    final result = <ShiftSlot>[];
    for (final value in raw) {
      if (value is! Map) throw const McpException.invalidParams('slots must contain objects');
      final slot = Map<String, Object?>.from(value);
      final dayIndex = McpArguments.integer(slot, 'dayIndex', min: 0, max: cycleDays - 1);
      final label = McpArguments.string(slot, 'label', optional: true, maxLength: 200);
      final startMinute = McpArguments.integer(slot, 'startMinute', min: 0, max: 1439);
      final endMinute = McpArguments.integer(slot, 'endMinute', min: 1, max: 2880);
      if (endMinute <= startMinute) {
        throw const McpException.invalidParams('endMinute must be after startMinute');
      }
      var syncId = McpArguments.string(slot, 'syncId', optional: true, maxLength: 128);
      if (syncId.isEmpty) {
        syncId = _reuseSlotId(existing, reused, dayIndex, label, startMinute, endMinute) ?? const Uuid().v4();
      }
      if (!used.add(syncId)) {
        throw McpException.invalidParams('Duplicate shift slot syncId: $syncId');
      }
      result.add(
        ShiftSlot(
          syncId: syncId,
          dayIndex: dayIndex,
          label: label,
          startMinute: startMinute,
          endMinute: endMinute,
        ),
      );
    }
    return result;
  }

  String? _reuseSlotId(
    List<ShiftSlot> existing,
    List<bool> reused,
    int dayIndex,
    String label,
    int startMinute,
    int endMinute,
  ) {
    for (var index = 0; index < existing.length; index++) {
      final slot = existing[index];
      if (reused[index] || slot.syncId.isEmpty) continue;
      if (slot.dayIndex == dayIndex &&
          slot.label == label &&
          slot.startMinute == startMinute &&
          slot.endMinute == endMinute) {
        reused[index] = true;
        return slot.syncId;
      }
    }
    return null;
  }

  List<ShiftException> _exceptionsFromArguments(List<Object?> raw, List<ShiftException> existing) {
    final used = <String>{};
    final reused = List<bool>.filled(existing.length, false);
    final result = <ShiftException>[];
    for (final value in raw) {
      if (value is! Map) throw const McpException.invalidParams('exceptions must contain objects');
      final exception = Map<String, Object?>.from(value);
      final date = McpArguments.date(exception, 'date');
      final type = McpArguments.enumValue(exception, 'type', ShiftExceptionType.values);
      final note = McpArguments.string(exception, 'note', optional: true, maxLength: 500);
      final hasTimes = _hasTimes(exception);
      final startMinute = hasTimes
          ? McpArguments.nullableInt(exception, 'startMinute', min: 0, max: 1439)
          : null;
      final endMinute = hasTimes ? McpArguments.nullableInt(exception, 'endMinute', min: 1, max: 2880) : null;
      if (type == ShiftExceptionType.free) {
        if (startMinute != null || endMinute != null) {
          throw const McpException.invalidParams('A free day cannot carry shift times');
        }
      } else {
        if (startMinute == null || endMinute == null) {
          throw const McpException.invalidParams('An override or extra shift needs start and end times');
        }
        if (endMinute <= startMinute) {
          throw const McpException.invalidParams('endMinute must be after startMinute');
        }
      }
      var syncId = McpArguments.string(exception, 'syncId', optional: true, maxLength: 128);
      if (syncId.isEmpty) {
        syncId =
            _reuseExceptionId(existing, reused, date, type, startMinute, endMinute, note) ??
            const Uuid().v4();
      }
      if (!used.add(syncId)) {
        throw McpException.invalidParams('Duplicate shift exception syncId: $syncId');
      }
      result.add(
        ShiftException(
          syncId: syncId,
          date: date,
          type: type,
          startMinute: startMinute,
          endMinute: endMinute,
          note: note,
        ),
      );
    }
    return result;
  }

  bool _hasTimes(Map<String, Object?> arguments) =>
      arguments.containsKey('startMinute') || arguments.containsKey('endMinute');

  String? _reuseExceptionId(
    List<ShiftException> existing,
    List<bool> reused,
    LocalDate date,
    ShiftExceptionType type,
    int? startMinute,
    int? endMinute,
    String note,
  ) {
    for (var index = 0; index < existing.length; index++) {
      final exception = existing[index];
      if (reused[index] || exception.syncId.isEmpty) continue;
      if (exception.date == date &&
          exception.type == type &&
          exception.startMinute == startMinute &&
          exception.endMinute == endMinute &&
          exception.note == note) {
        reused[index] = true;
        return exception.syncId;
      }
    }
    return null;
  }

  List<ShiftChecklistItem> _checklistFromArguments(
    List<Object?> raw,
    String patternId,
    List<ShiftChecklistItem> existing,
    int cycleDays,
  ) {
    final used = <String>{};
    final reused = List<bool>.filled(existing.length, false);
    final result = <ShiftChecklistItem>[];
    for (var index = 0; index < raw.length; index++) {
      final value = raw[index];
      if (value is! Map) throw const McpException.invalidParams('checklistItems must contain objects');
      final item = Map<String, Object?>.from(value);
      final label = McpArguments.string(item, 'label', maxLength: 500);
      final dayIndex = McpArguments.nullableInt(item, 'dayIndex', min: 0, max: cycleDays - 1);
      var id = McpArguments.string(item, 'id', optional: true, maxLength: 128);
      if (id.isEmpty) {
        id = _reuseChecklistId(existing, reused, label, dayIndex) ?? const Uuid().v4();
      }
      if (!used.add(id)) {
        throw McpException.invalidParams('Duplicate checklist item id: $id');
      }
      result.add(
        ShiftChecklistItem(id: id, patternId: patternId, label: label, dayIndex: dayIndex, position: index),
      );
    }
    return result;
  }

  String? _reuseChecklistId(
    List<ShiftChecklistItem> existing,
    List<bool> reused,
    String label,
    int? dayIndex,
  ) {
    for (var index = 0; index < existing.length; index++) {
      final item = existing[index];
      if (reused[index]) continue;
      if (item.label == label && item.dayIndex == dayIndex) {
        reused[index] = true;
        return item.id;
      }
    }
    return null;
  }

  ShiftPattern _buildPattern({
    required String id,
    required String spaceId,
    required String? contextId,
    required String name,
    required String timeZone,
    required int cycleDays,
    required LocalDate anchorDate,
    required List<ShiftSlot> slots,
    required List<ShiftException> exceptions,
    required Set<String> tagIds,
    required int? commuteMinutes,
    required int? windDownMinutes,
    required bool enabled,
  }) {
    try {
      return ShiftPattern(
        id: id,
        spaceId: spaceId,
        contextId: contextId,
        name: name,
        timeZone: timeZone,
        cycleDays: cycleDays,
        anchorDate: anchorDate,
        slots: slots,
        exceptions: exceptions,
        tagIds: tagIds,
        commuteMinutes: commuteMinutes,
        windDownMinutes: windDownMinutes,
        enabled: enabled,
      );
    } on ArgumentError catch (error) {
      throw McpException.invalidParams(error.message?.toString() ?? 'Invalid shift pattern');
    }
  }

  int _comparePatterns(ShiftPattern a, ShiftPattern b) {
    final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
    if (byName != 0) return byName;
    return a.id.compareTo(b.id);
  }

  String? _optionalString(Map<String, Object?> arguments, String name, {int? maxLength}) {
    final value = McpArguments.string(arguments, name, optional: true, maxLength: maxLength);
    return value.isEmpty ? null : value;
  }

  String? _optionalNullableId(Map<String, Object?> arguments, String name) {
    final value = McpArguments.nullableString(arguments, name, maxLength: 128);
    if (value == null) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  Map<String, Object?> _patternJson(ShiftPattern pattern, List<ShiftChecklistItem> items) {
    final slots = [...pattern.slots]
      ..sort((a, b) {
        final byDay = a.dayIndex.compareTo(b.dayIndex);
        if (byDay != 0) return byDay;
        final byStart = a.startMinute.compareTo(b.startMinute);
        if (byStart != 0) return byStart;
        final byEnd = a.endMinute.compareTo(b.endMinute);
        if (byEnd != 0) return byEnd;
        return a.syncId.compareTo(b.syncId);
      });
    final exceptions = [...pattern.exceptions]
      ..sort((a, b) {
        final byDate = a.date.compareTo(b.date);
        if (byDate != 0) return byDate;
        final byType = a.type.index.compareTo(b.type.index);
        if (byType != 0) return byType;
        return a.syncId.compareTo(b.syncId);
      });
    return {
      'id': pattern.id,
      'spaceId': pattern.spaceId,
      'contextId': pattern.contextId,
      'name': pattern.name,
      'timeZone': pattern.timeZone,
      'cycleDays': pattern.cycleDays,
      'anchorDate': pattern.anchorDate.iso,
      'enabled': pattern.enabled,
      'commuteMinutes': pattern.commuteMinutes,
      'windDownMinutes': pattern.windDownMinutes,
      'slots': [for (final slot in slots) _slotJson(slot)],
      'exceptions': [for (final exception in exceptions) _exceptionJson(exception)],
      'tagIds': pattern.tagIds.toList()..sort(),
      'checklistItems': [
        for (final item in items)
          {'id': item.id, 'label': item.label, 'dayIndex': item.dayIndex, 'position': item.position},
      ],
    };
  }

  Map<String, Object?> _slotJson(ShiftSlot slot) => {
    'syncId': slot.syncId,
    'dayIndex': slot.dayIndex,
    'label': slot.label,
    'startMinute': slot.startMinute,
    'endMinute': slot.endMinute,
    'key': slot.key,
  };

  Map<String, Object?> _exceptionJson(ShiftException exception) => {
    'syncId': exception.syncId,
    'date': exception.date.iso,
    'type': exception.type.name,
    'startMinute': exception.startMinute,
    'endMinute': exception.endMinute,
    'note': exception.note,
  };

  Map<String, Object?> _shiftJson(ShiftOccurrence shift) => {
    'patternId': shift.pattern.id,
    'patternName': shift.pattern.name,
    'spaceId': shift.pattern.spaceId,
    'contextId': shift.pattern.contextId,
    'date': shift.date.iso,
    'displayDate': shift.displayDate.iso,
    'slotKey': shift.slotKey,
    'label': shift.slot.label,
    'startMinute': shift.slot.startMinute,
    'endMinute': shift.slot.endMinute,
    'startAt': shift.startAt.toIso8601String(),
    'endAt': shift.endAt.toIso8601String(),
    'durationMinutes': shift.endAt.difference(shift.startAt).inMinutes,
    'tagIds': shift.pattern.tagIds.toList()..sort(),
  };
}

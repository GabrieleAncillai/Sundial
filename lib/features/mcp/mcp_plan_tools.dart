import 'dart:convert';

import 'package:sundial_core/sundial_core.dart';
import 'package:uuid/uuid.dart';

import '../../models/app_settings.dart';
import '../../models/reminder.dart';
import '../../models/time_entry.dart';
import 'mcp_errors.dart';
import 'mcp_tool_context.dart';
import 'mcp_tool_schema.dart';
import 'mcp_validation.dart';

/// Planner-entry and tracked-time tools. Transport and write gating stay in the
/// shared MCP server; this module only validates intent and calls the repository.
class McpPlanTools implements McpToolModule {
  const McpPlanTools();

  static final Map<String, Object?> _todayProperties = <String, Object?>{
    'date': _dateSchema('Viewer-local day, defaults to today.'),
  };

  static final Map<String, Object?> _filterProperties = <String, Object?>{
    'spaceId': _idSchema('Filter by space id.'),
    'contextId': _idSchema('Filter by context id.'),
    'projectId': _idSchema('Filter by project id.'),
    'tagId': _idSchema('Filter by tag id.'),
    'kind': {
      'type': 'string',
      'enum': [for (final kind in EntryKind.values) kind.name],
    },
    'priority': {
      'type': 'string',
      'enum': [for (final priority in EntryPriority.values) priority.name],
    },
    'dueBefore': _dateSchema('Only entries dated on or before this day.'),
    'dueAfter': _dateSchema('Only entries dated on or after this day.'),
  };

  static final Map<String, Object?> _classificationProperties = <String, Object?>{
    'kind': {
      'type': 'string',
      'enum': ['task', 'event', 'obligation', 'deadline'],
      'default': 'task',
    },
    'priority': {
      'type': 'string',
      'enum': ['none', 'low', 'medium', 'high'],
      'default': 'none',
    },
    'contextId': _nullableIdSchema('Context id in the same space, or null for no context.'),
    'projectId': _nullableIdSchema('Project id in the same space, or null for no project.'),
    'icon': {'type': 'string', 'maxLength': 100},
    'tagIds': {
      'type': 'array',
      'items': {'type': 'string'},
      'uniqueItems': true,
      'maxItems': 50,
    },
  };

  static final Map<String, Object?> _createTimingProperties = <String, Object?>{
    'date': _dateSchema('Anchor date in the entry timezone. Omit for an unscheduled entry.'),
    'endDate': _nullableDateSchema('Last date for a multi-day entry.'),
    'dueDate': _nullableDateSchema('Optional last day on which the entry can be completed.'),
    'allDay': {'type': 'boolean', 'default': false},
    'startMinute': {
      'type': ['integer', 'null'],
      'minimum': 0,
      'maximum': 1439,
    },
    'endMinute': {
      'type': ['integer', 'null'],
      'minimum': 0,
      'maximum': 2880,
      'description': 'Use 1440 or more without endDate to cross midnight.',
    },
    'timeZone': {
      'type': ['string', 'null'],
      'description': 'IANA timezone. Defaults to the configured override or the device zone.',
    },
  };

  static final Map<String, Object?> _updateTimingProperties = <String, Object?>{
    'date': _nullableDateSchema('New anchor date, or null to make the entry unscheduled.'),
    'endDate': _nullableDateSchema('Last date for a multi-day entry, or null to clear it.'),
    'dueDate': _nullableDateSchema('Optional due date, or null to clear it.'),
    'allDay': {'type': 'boolean'},
    'startMinute': {
      'type': ['integer', 'null'],
      'minimum': 0,
      'maximum': 1439,
    },
    'endMinute': {
      'type': ['integer', 'null'],
      'minimum': 0,
      'maximum': 2880,
      'description': 'Use 1440 or more without endDate to cross midnight.',
    },
    'timeZone': {
      'type': ['string', 'null'],
      'description': 'IANA timezone, or null to use the configured default.',
    },
  };

  static const Map<String, Object?> _recurrenceProperties = <String, Object?>{
    'recurrence': {
      'type': ['object', 'null'],
      'description': 'RecurrenceRule JSON, or null to remove the rule.',
      'properties': {
        'frequency': {
          'type': 'string',
          'enum': ['daily', 'weekly', 'monthly', 'yearly'],
        },
        'interval': {'type': 'integer', 'minimum': 1},
        'weekdays': {
          'type': 'array',
          'items': {'type': 'integer', 'minimum': 1, 'maximum': 7},
          'uniqueItems': true,
        },
        'monthDay': {'type': 'integer', 'minimum': -31, 'maximum': 31},
        'until': {'type': 'string', 'description': 'Inclusive YYYY-MM-DD.'},
        'count': {'type': 'integer', 'minimum': 1},
        'skipDates': {
          'type': 'array',
          'items': {'type': 'string'},
        },
        'overrides': {
          'type': 'array',
          'items': {'type': 'object'},
        },
        'ordinalWeekdays': {
          'type': 'array',
          'items': {'type': 'object'},
        },
        'setPositions': {
          'type': 'array',
          'items': {'type': 'integer'},
        },
      },
    },
    'repeatAfterCompletionDays': {
      'type': ['integer', 'null'],
      'minimum': 1,
      'maximum': 3650,
      'description': 'Maintenance interval after the actual service date.',
    },
  };

  static final Map<String, Object?> _timeMutationProperties = <String, Object?>{
    'entryId': _idSchema('Entry id.'),
    'occurrenceDate': _dateSchema('Original recurring occurrence, in the stored timezone.'),
    'date': _dateSchema('Legacy alias for occurrenceDate.'),
    'at': _instantSchema('ISO-8601 instant to record instead of now, for ending a forgotten timer.'),
  };

  static final Map<String, Object?> _timeFinishProperties = <String, Object?>{
    ..._timeMutationProperties,
    'complete': {
      'type': ['boolean', 'null'],
      'description':
          'Close the session and complete the task (or the recurring occurrence). '
          'Omit or null to use the finish behaviour setting; when that setting asks, '
          'the call returns needsDecision and changes nothing.',
    },
  };

  static final Map<String, Object?> _sessionUpdateProperties = <String, Object?>{
    'sessionId': _idSchema('Tracked session id.'),
    'startedAt': _instantSchema('New start instant.'),
    'endedAt': _instantSchema('New end instant. A running session is ended through time.finish.'),
    'note': _sessionNoteSchema,
  };

  static const Map<String, Object?> _sessionNoteSchema = <String, Object?>{
    'type': 'string',
    'maxLength': 10000,
    'description': 'Free-form session note. An empty string clears it.',
  };

  static Map<String, Object?> _dateSchema(String description) => {
    'type': 'string',
    'description': description,
  };

  static Map<String, Object?> _instantSchema(String description) => {
    'type': 'string',
    'description': description,
  };

  static Map<String, Object?> _nullableDateSchema(String description) => {
    'type': ['string', 'null'],
    'description': description,
  };

  static Map<String, Object?> _idSchema(String description) => {
    'type': 'string',
    'minLength': 1,
    'maxLength': 128,
    'description': description,
  };

  static Map<String, Object?> _nullableIdSchema(String description) => {
    'type': ['string', 'null'],
    'description': description,
  };

  static Map<String, Object?> _limitSchema() => {
    'type': 'integer',
    'minimum': 1,
    'maximum': McpPagination.maxLimit,
    'default': McpPagination.defaultLimit,
  };

  static Map<String, Object?> _statusSchema() => {
    'type': 'string',
    'enum': [for (final status in EntryStatus.values) status.name],
  };

  static const Map<String, Object?> _titleSchema = <String, Object?>{
    'type': 'string',
    'minLength': 1,
    'maxLength': 500,
    'description': 'Entry title.',
  };

  static const Map<String, Object?> _notesSchema = <String, Object?>{
    'type': 'string',
    'maxLength': 10000,
    'description': 'Free-form notes. An empty string clears them when updating.',
  };

  static Map<String, Object?> _remindersSchema() => {
    'type': 'array',
    'maxItems': 50,
    'items': const {
      'type': 'object',
      'additionalProperties': false,
      'properties': {
        'id': {'type': 'string', 'minLength': 1, 'maxLength': 128},
        'offsetMinutes': {'type': 'integer', 'minimum': 0, 'maximum': 525600},
        'timeMinute': {'type': 'integer', 'minimum': 0, 'maximum': 1439},
        'enabled': {'type': 'boolean', 'default': true},
      },
    },
  };

  @override
  List<Map<String, Object?>> tools() => [
    mcpToolDefinition(
      'personal.today',
      'Legacy Personal-only alias for plan.today.',
      _todayProperties,
      idempotent: true,
    ),
    mcpToolDefinition(
      'plan.today',
      "Today's entries and shifts, plus overdue and unscheduled open entries. Work visibility follows the Today screen.",
      _todayProperties,
      idempotent: true,
    ),
    mcpToolDefinition(
      'plan.open',
      'List open planner entries with optional ownership and due-date filters.',
      {..._filterProperties, ...mcpPaginationProperties},
      idempotent: true,
    ),
    mcpToolDefinition(
      'plan.range',
      'List entry occurrences in an inclusive date range, with optional filters.',
      {
        'start': _dateSchema('First viewer-local date. Defaults to today.'),
        'end': _dateSchema('Last viewer-local date. Defaults to seven days after start.'),
        ..._filterProperties,
        ...mcpPaginationProperties,
      },
      idempotent: true,
    ),
    mcpToolDefinition(
      'plan.search',
      'Search entry titles, notes and tag names.',
      {
        'query': const {'type': 'string', 'minLength': 1, 'maxLength': 500},
        'limit': _limitSchema(),
      },
      required: const ['query'],
      idempotent: true,
    ),
    mcpToolDefinition(
      'plan.get',
      'Read one persisted entry and its reminders.',
      {'entryId': _idSchema('Entry id.')},
      required: const ['entryId'],
      idempotent: true,
    ),
    mcpToolDefinition(
      'plan.create',
      'Create a scheduled, date-only, all-day or unscheduled entry. Omitted reminders use the configured defaults.',
      {
        'title': _titleSchema,
        'notes': _notesSchema,
        'spaceId': _idSchema('Owning space id.'),
        ..._classificationProperties,
        ..._createTimingProperties,
        ..._recurrenceProperties,
        'reminders': _remindersSchema(),
        'status': _statusSchema(),
        'occurrenceDate': _dateSchema('Original occurrence to complete or cancel on a new recurring series.'),
        'performedOn': _dateSchema('Actual service date for a completed maintenance entry.'),
      },
      required: const ['title', 'spaceId'],
      write: true,
    ),
    mcpToolDefinition(
      'plan.update',
      'Update a whole series or one recurring occurrence without moving the series anchor.',
      {
        'entryId': _idSchema('Entry id.'),
        'title': _titleSchema,
        'notes': _notesSchema,
        'spaceId': _idSchema('Owning space id.'),
        'scope': {
          'type': 'string',
          'enum': const ['series', 'occurrence'],
          'default': 'series',
          'description': 'Occurrence scope requires a recurring entry and occurrenceDate.',
        },
        ..._classificationProperties,
        ..._updateTimingProperties,
        ..._recurrenceProperties,
        'reminders': _remindersSchema(),
        'status': _statusSchema(),
        'occurrenceDate': _dateSchema('Original recurring occurrence, in the stored timezone.'),
        'performedOn': _dateSchema('Actual service date for a maintenance completion.'),
        'skipOccurrence': const {'type': 'boolean'},
      },
      required: const ['entryId'],
      write: true,
    ),
    mcpToolDefinition(
      'plan.complete',
      'Complete an entry or one real recurring occurrence. Maintenance advances from performedOn.',
      {
        'entryId': _idSchema('Entry id.'),
        'occurrenceDate': _dateSchema('Required original date for a recurring entry.'),
        'date': _dateSchema('Legacy alias for occurrenceDate.'),
        'performedOn': _dateSchema('Actual maintenance service date. Defaults to today.'),
      },
      required: const ['entryId'],
      write: true,
      idempotent: true,
    ),
    mcpToolDefinition(
      'plan.uncomplete',
      'Reopen an entry or remove completion from one real recurring occurrence.',
      {
        'entryId': _idSchema('Entry id.'),
        'occurrenceDate': _dateSchema('Required original date for a recurring entry.'),
        'date': _dateSchema('Legacy alias for occurrenceDate.'),
      },
      required: const ['entryId'],
      write: true,
      idempotent: true,
    ),
    mcpToolDefinition(
      'plan.delete',
      'Soft-delete a user entry. Read-only imports cannot be deleted.',
      {'entryId': _idSchema('Entry id.')},
      required: const ['entryId'],
      write: true,
      destructive: true,
      idempotent: true,
    ),
    mcpToolDefinition(
      'plan.reminders.set',
      'Atomically replace all reminders on an entry. An empty array removes them all.',
      {
        'entryId': _idSchema('Entry id.'),
        'reminders': {
          'type': 'array',
          'maxItems': 50,
          'items': const {
            'type': 'object',
            'additionalProperties': false,
            'properties': {
              'id': {'type': 'string', 'minLength': 1, 'maxLength': 128},
              'offsetMinutes': {'type': 'integer', 'minimum': 0, 'maximum': 525600},
              'timeMinute': {'type': 'integer', 'minimum': 0, 'maximum': 1439},
              'enabled': {'type': 'boolean', 'default': true},
            },
          },
        },
      },
      required: const ['entryId', 'reminders'],
      write: true,
      idempotent: true,
    ),
    mcpToolDefinition(
      'time.sessions',
      'List tracked-time sessions in an inclusive viewer-local date range.',
      {
        'entryId': _idSchema('Optional entry filter.'),
        'start': _dateSchema('First viewer-local date. Defaults to seven days ago.'),
        'end': _dateSchema('Last viewer-local date. Defaults to today.'),
        ...mcpPaginationProperties,
      },
      idempotent: true,
    ),
    mcpToolDefinition(
      'time.start',
      'Start or resume tracking on an open, non-scheduled entry.',
      _timeMutationProperties,
      required: const ['entryId'],
      write: true,
      idempotent: true,
    ),
    mcpToolDefinition(
      'time.stop',
      'Pause the running session for an entry occurrence without finishing the task.',
      _timeMutationProperties,
      required: const ['entryId'],
      write: true,
      idempotent: true,
    ),
    mcpToolDefinition(
      'time.finish',
      'Stop tracking and record the end time. With complete it also completes the task; '
          'omit complete to use the finishBehaviour setting, which may return needsDecision.',
      _timeFinishProperties,
      required: const ['entryId'],
      write: true,
      idempotent: true,
    ),
    mcpToolDefinition(
      'time.session.add',
      'Record a completed tracked-time session for work done while the timer was not running.',
      {
        'entryId': _idSchema('Entry id.'),
        'occurrenceDate': _dateSchema('Original recurring occurrence, in the stored timezone.'),
        'date': _dateSchema('Legacy alias for occurrenceDate.'),
        'startedAt': _instantSchema('Session start instant.'),
        'endedAt': _instantSchema('Session end instant.'),
        'note': _sessionNoteSchema,
      },
      required: const ['entryId', 'startedAt', 'endedAt'],
      write: true,
    ),
    mcpToolDefinition(
      'time.session.update',
      'Correct the start, end or note of a stored tracked-time session.',
      _sessionUpdateProperties,
      required: const ['sessionId'],
      write: true,
    ),
    mcpToolDefinition(
      'time.session.delete',
      'Delete a stored tracked-time session and remove its minutes from totals.',
      {'sessionId': _idSchema('Tracked session id.')},
      required: const ['sessionId'],
      write: true,
      destructive: true,
      idempotent: true,
    ),
  ];

  @override
  Map<String, McpToolHandler> handlers() => {
    'personal.today': (context, arguments) => _today(context, arguments, spaceId: 'personal'),
    'plan.today': _today,
    'plan.open': _open,
    'plan.range': _range,
    'plan.search': _search,
    'plan.get': _get,
    'plan.create': _create,
    'plan.update': _update,
    'plan.complete': (context, arguments) => _complete(context, arguments, completed: true),
    'plan.uncomplete': (context, arguments) => _complete(context, arguments, completed: false),
    'plan.delete': _delete,
    'plan.reminders.set': _setReminders,
    'time.sessions': _sessions,
    'time.start': (context, arguments) => _timeMutation(context, arguments, finish: false, stop: false),
    'time.stop': (context, arguments) => _timeMutation(context, arguments, finish: false, stop: true),
    'time.finish': (context, arguments) => _timeMutation(context, arguments, finish: true, stop: true),
    'time.session.add': _sessionAdd,
    'time.session.update': _sessionUpdate,
    'time.session.delete': _sessionDelete,
  };

  Future<Map<String, Object?>> _today(
    McpToolContext context,
    Map<String, Object?> arguments, {
    String? spaceId,
  }) async {
    final today = arguments.containsKey('date') ? McpArguments.date(arguments, 'date') : context.today;
    final timeZone = context.deviceTimeZone();
    final settings = context.settings();
    final now = context.clock();
    final occurrences = await context.repository.loadEntries(today, today, timeZone);
    final open = await context.repository.watchOpenEntries(today).first;
    final completions = await context.repository.watchEntryCompletions().first;
    final visible = <EntryOccurrence>[
      for (final occurrence in occurrences)
        if ((spaceId == null || occurrence.entry.spaceId == spaceId) &&
            _visibleInToday(occurrence.entry, settings, now, timeZone))
          occurrence,
    ];
    final visibleIds = {for (final occurrence in visible) occurrence.entry.id};
    final overdue = <Map<String, Object?>>[];
    final unscheduled = <Map<String, Object?>>[];
    for (final entry in open) {
      if (visibleIds.contains(entry.id) || (spaceId != null && entry.spaceId != spaceId)) continue;
      if (!_visibleInToday(entry, settings, now, timeZone)) continue;
      final date = entry.date;
      if (date == null) {
        unscheduled.add(_entryJson(entry));
        continue;
      }
      final LocalDate? missed;
      if (entry.recurrence == null) {
        missed = date.isBefore(today) ? date : null;
      } else {
        missed = _latestOpenOccurrence(entry, today, completions[entry.id] ?? const <LocalDate>{});
      }
      if (missed != null) {
        overdue.add({..._entryJson(entry), 'occurrenceDate': missed.iso});
      }
    }
    final shifts = spaceId == null && !settings.hideWorkSpace && settings.isWorkTime(now, timeZone)
        ? await context.repository.watchShifts(today, today, timeZone).first
        : const <ShiftOccurrence>[];
    return {
      'date': today.iso,
      'generatedAt': now.toUtc().toIso8601String(),
      'spaceId': ?spaceId,
      'entries': [for (final occurrence in visible) _occurrenceJson(occurrence)],
      'overdue': overdue,
      'unscheduled': unscheduled,
      'shifts': [for (final shift in shifts) _shiftJson(shift)],
      'counts': {
        'entries': visible.length,
        'overdue': overdue.length,
        'unscheduled': unscheduled.length,
        'shifts': shifts.length,
      },
    };
  }

  Future<Map<String, Object?>> _open(McpToolContext context, Map<String, Object?> arguments) async {
    final filters = await _loadFilters(context, arguments);
    final entries = await context.repository
        .watchOpenEntries(filters.dueBefore ?? LocalDate(9999, 12, 31))
        .first;
    final matching = entries.where(filters.matches).toList()..sort(_compareOpenEntries);
    final page = McpPagination.page(
      matching,
      arguments,
      fingerprint: McpPagination.fingerprint('plan.open', arguments),
    );
    return {
      'entries': [for (final entry in page.items) _entryJson(entry)],
      'total': matching.length,
      'nextCursor': page.nextCursor,
    };
  }

  Future<Map<String, Object?>> _range(McpToolContext context, Map<String, Object?> arguments) async {
    final today = context.today;
    final start = arguments.containsKey('start') ? McpArguments.date(arguments, 'start') : today;
    final end = arguments.containsKey('end') ? McpArguments.date(arguments, 'end') : start.addDays(7);
    _validateRange(start, end);
    final filters = await _loadFilters(context, arguments);
    final occurrences = await context.repository.loadEntries(start, end, context.deviceTimeZone());
    final matching = occurrences.where((occurrence) => filters.matches(occurrence.entry)).toList();
    final page = McpPagination.page(
      matching,
      arguments,
      fingerprint: McpPagination.fingerprint('plan.range', arguments),
    );
    return {
      'start': start.iso,
      'end': end.iso,
      'entries': [for (final occurrence in page.items) _occurrenceJson(occurrence)],
      'total': matching.length,
      'nextCursor': page.nextCursor,
    };
  }

  Future<Map<String, Object?>> _search(McpToolContext context, Map<String, Object?> arguments) async {
    final query = McpArguments.string(arguments, 'query', maxLength: 500);
    final limit = McpArguments.integer(
      arguments,
      'limit',
      fallback: McpPagination.defaultLimit,
      min: 1,
      max: 200,
    );
    final results = await context.repository.search(query);
    return {
      'query': query,
      'entries': [for (final entry in results.entries.take(limit)) _entryJson(entry)],
      'total': results.entries.length,
      'truncated': results.entries.length > limit,
    };
  }

  Future<Map<String, Object?>> _get(McpToolContext context, Map<String, Object?> arguments) async {
    final entry = await _readEntry(context, McpArguments.string(arguments, 'entryId', maxLength: 128));
    return _entryResult(context, entry);
  }

  Future<Map<String, Object?>> _create(McpToolContext context, Map<String, Object?> arguments) {
    return context.write(() async {
      final title = McpArguments.string(arguments, 'title', maxLength: 500);
      final spaceId = McpArguments.string(arguments, 'spaceId', maxLength: 128);
      final contextId = _optionalId(arguments, 'contextId');
      final projectId = _optionalId(arguments, 'projectId');
      final tagIds = McpArguments.stringSet(arguments, 'tagIds', optional: true);
      if (tagIds.length > 50) {
        throw const McpException.invalidParams('tagIds must contain at most 50 entries');
      }
      await _validateOwnership(
        context,
        spaceId: spaceId,
        contextId: contextId,
        projectId: projectId,
        tagIds: tagIds,
      );
      final timing = _resolveTiming(context, arguments);
      final recurrence = _parseRecurrence(arguments);
      final repeatAfterCompletionDays = McpArguments.nullableInt(
        arguments,
        'repeatAfterCompletionDays',
        min: 1,
        max: 3650,
      );
      _validateRecurrenceTiming(recurrence, timing.date, repeatAfterCompletionDays);
      final requestedStatus = _optionalStatus(arguments);
      final now = context.clock().toUtc();
      final entry = _validated(
        () => Entry(
          id: const Uuid().v4(),
          spaceId: spaceId,
          title: title,
          notes: _optionalText(arguments, 'notes', fallback: ''),
          kind: McpArguments.enumValue(arguments, 'kind', EntryKind.values, fallback: EntryKind.task),
          priority: McpArguments.enumValue(
            arguments,
            'priority',
            EntryPriority.values,
            fallback: EntryPriority.none,
          ),
          contextId: contextId,
          projectId: projectId,
          icon: _optionalText(arguments, 'icon', fallback: '', maxLength: 100),
          tagIds: tagIds,
          date: timing.date,
          endDate: timing.endDate,
          dueDate: timing.dueDate,
          startMinute: timing.startMinute,
          endMinute: timing.endMinute,
          timeZone: timing.timeZone,
          allDay: timing.allDay,
          recurrence: recurrence,
          repeatAfterCompletionDays: repeatAfterCompletionDays,
          status: recurrence == null ? (requestedStatus ?? EntryStatus.open) : EntryStatus.open,
          createdAt: now,
          updatedAt: now,
        ),
      );
      final occurrenceDate = _optionalOccurrenceDate(arguments, allowLegacyDate: false);
      final performedOn = McpArguments.nullableDate(arguments, 'performedOn');
      final status = requestedStatus == null || (recurrence != null && requestedStatus == EntryStatus.open)
          ? null
          : requestedStatus;
      if (recurrence == null) {
        if (occurrenceDate != null) {
          if (requestedStatus == null) {
            throw const McpException.invalidParams('occurrenceDate requires a status change');
          }
          if (occurrenceDate != entry.date) {
            throw const McpException.invalidParams('occurrenceDate is not a real occurrence of this entry');
          }
        }
      } else if (occurrenceDate != null && status == null) {
        throw const McpException.invalidParams('occurrenceDate requires a recurring status change');
      }
      if (recurrence != null && status != null) {
        _requireRealOccurrence(entry.recurrence!, entry.date, occurrenceDate);
      }
      final reminders = arguments.containsKey('reminders')
          ? _parseReminders(entryId: entry.id, values: McpArguments.list(arguments, 'reminders'))
          : _defaultReminders(entry.id, context);
      return _persist(
        context,
        entry,
        status: status,
        occurrenceDate: occurrenceDate,
        performedOn: performedOn,
        reminders: reminders,
        extra: {'created': true},
      );
    });
  }

  Future<Map<String, Object?>> _update(McpToolContext context, Map<String, Object?> arguments) {
    return context.write(() async {
      final entry = await _readWritableEntry(
        context,
        McpArguments.string(arguments, 'entryId', maxLength: 128),
      );
      final rawScope = arguments['scope'] ?? 'series';
      if (rawScope != 'series' && rawScope != 'occurrence') {
        throw const McpException.invalidParams('scope must be series or occurrence');
      }
      if (rawScope == 'occurrence') return _updateOccurrence(context, entry, arguments);
      return _updateSeries(context, entry, arguments);
    });
  }

  Future<Map<String, Object?>> _updateSeries(
    McpToolContext context,
    Entry existing,
    Map<String, Object?> arguments,
  ) async {
    if (arguments.containsKey('skipOccurrence')) {
      throw const McpException.invalidParams('skipOccurrence is only valid with occurrence scope');
    }
    final spaceId = _optionalId(arguments, 'spaceId') ?? existing.spaceId;
    final contextId = arguments.containsKey('contextId')
        ? _optionalId(arguments, 'contextId')
        : existing.contextId;
    final projectId = arguments.containsKey('projectId')
        ? _optionalId(arguments, 'projectId')
        : existing.projectId;
    final tagIds = arguments.containsKey('tagIds')
        ? McpArguments.stringSet(arguments, 'tagIds')
        : existing.tagIds;
    if (arguments.containsKey('tagIds') && tagIds.length > 50) {
      throw const McpException.invalidParams('tagIds must contain at most 50 entries');
    }
    await _validateOwnership(
      context,
      spaceId: spaceId,
      contextId: contextId,
      projectId: projectId,
      tagIds: tagIds,
    );
    final timing = _resolveTiming(context, arguments, existing: existing);
    final recurrence = arguments.containsKey('recurrence')
        ? _parseRecurrence(arguments)
        : existing.recurrence;
    final repeatAfterCompletionDays = arguments.containsKey('repeatAfterCompletionDays')
        ? McpArguments.nullableInt(arguments, 'repeatAfterCompletionDays', min: 1, max: 3650)
        : existing.repeatAfterCompletionDays;
    _validateRecurrenceTiming(recurrence, timing.date, repeatAfterCompletionDays);
    final requestedStatus = _optionalStatus(arguments);
    final occurrenceDate = McpArguments.nullableDate(arguments, 'occurrenceDate');
    final performedOn = McpArguments.nullableDate(arguments, 'performedOn');
    var status = requestedStatus;
    if (recurrence != null) {
      if (requestedStatus != null) {
        _requireRealOccurrence(recurrence, timing.date, occurrenceDate);
        if (requestedStatus == EntryStatus.cancelled && recurrence.skipDates.contains(occurrenceDate!)) {
          status = null;
        }
      } else if (occurrenceDate != null) {
        throw const McpException.invalidParams('occurrenceDate requires a recurring status change');
      }
    } else if (occurrenceDate != null) {
      if (requestedStatus == null) {
        throw const McpException.invalidParams('occurrenceDate requires a status change');
      }
      if (timing.date == null || occurrenceDate != timing.date) {
        throw const McpException.invalidParams('occurrenceDate is not a real occurrence of this entry');
      }
    }
    final now = context.clock().toUtc();
    final updated = _validated(
      () => existing.copyWith(
        spaceId: spaceId,
        title: arguments.containsKey('title')
            ? McpArguments.string(arguments, 'title', maxLength: 500)
            : existing.title,
        notes: arguments.containsKey('notes')
            ? McpArguments.string(arguments, 'notes', optional: true, maxLength: 10000)
            : existing.notes,
        kind: arguments.containsKey('kind')
            ? McpArguments.enumValue(arguments, 'kind', EntryKind.values)
            : existing.kind,
        priority: arguments.containsKey('priority')
            ? McpArguments.enumValue(arguments, 'priority', EntryPriority.values)
            : existing.priority,
        contextId: contextId,
        projectId: projectId,
        icon: arguments.containsKey('icon')
            ? _optionalText(arguments, 'icon', fallback: '', maxLength: 100)
            : existing.icon,
        tagIds: tagIds,
        date: timing.date,
        endDate: timing.endDate,
        dueDate: timing.dueDate,
        startMinute: timing.startMinute,
        endMinute: timing.endMinute,
        timeZone: timing.timeZone,
        allDay: timing.allDay,
        recurrence: recurrence,
        repeatAfterCompletionDays: repeatAfterCompletionDays,
        status: recurrence == null ? (requestedStatus ?? existing.status) : existing.status,
        updatedAt: now,
      ),
    );
    final reminders = arguments.containsKey('reminders')
        ? _parseReminders(entryId: existing.id, values: McpArguments.list(arguments, 'reminders'))
        : null;
    final existingReminders = await context.repository.readRemindersForEntry(existing.id);
    return _persist(
      context,
      updated,
      status: status,
      occurrenceDate: occurrenceDate,
      performedOn: performedOn,
      reminders: reminders,
      removedReminderIds: reminders == null ? null : _removedReminderIds(existingReminders, reminders),
      removedTagIds: arguments.containsKey('tagIds') ? existing.tagIds.difference(tagIds) : null,
      extra: {
        'updated': true,
        'scope': 'series',
        if (occurrenceDate != null) 'occurrenceDate': occurrenceDate.iso,
      },
    );
  }

  Future<Map<String, Object?>> _updateOccurrence(
    McpToolContext context,
    Entry existing,
    Map<String, Object?> arguments,
  ) async {
    const seriesFields = {
      'spaceId',
      'contextId',
      'projectId',
      'icon',
      'priority',
      'kind',
      'tagIds',
      'endDate',
      'dueDate',
      'timeZone',
      'recurrence',
      'repeatAfterCompletionDays',
      'reminders',
      'performedOn',
    };
    for (final field in seriesFields) {
      if (arguments.containsKey(field)) {
        throw McpException.invalidParams('$field belongs to the series, not one occurrence');
      }
    }
    final rule = existing.recurrence;
    final anchor = existing.date;
    if (rule == null || anchor == null) {
      throw const McpException.invalidParams('occurrence scope requires a dated recurring entry');
    }
    final original = McpArguments.nullableDate(arguments, 'occurrenceDate');
    if (original == null) {
      throw const McpException.invalidParams('occurrenceDate is required for a recurring entry');
    }
    if (!_isKnownOccurrence(rule, original, anchor)) {
      throw const McpException.invalidParams('occurrenceDate is not a real occurrence of this series');
    }
    final requestedStatus = _optionalStatus(arguments);
    var skipOccurrence = arguments.containsKey('skipOccurrence')
        ? McpArguments.boolean(arguments, 'skipOccurrence')
        : false;
    if (requestedStatus == EntryStatus.cancelled) skipOccurrence = true;
    const occurrenceFields = {'title', 'notes', 'date', 'startMinute', 'endMinute', 'allDay'};
    final hasOccurrenceEdit = occurrenceFields.any(arguments.containsKey);
    if (skipOccurrence && (requestedStatus == EntryStatus.done || requestedStatus == EntryStatus.open)) {
      throw const McpException.invalidParams('A skipped occurrence cannot also be completed or reopened');
    }
    if (skipOccurrence) {
      for (final field in occurrenceFields) {
        if (arguments.containsKey(field)) {
          throw const McpException.invalidParams('Clear occurrence edits before skipping it');
        }
      }
      final updated = existing.copyWith(
        recurrence: rule.withoutOverride(original).withSkipDate(original, skipped: true),
        updatedAt: context.clock().toUtc(),
      );
      return _persist(
        context,
        updated,
        extra: {'updated': true, 'scope': 'occurrence', 'occurrenceDate': original.iso, 'skipped': true},
      );
    }

    final explicitlyUnskipped = arguments.containsKey('skipOccurrence');
    if (!hasOccurrenceEdit && requestedStatus == null && !explicitlyUnskipped) {
      throw const McpException.invalidParams('No occurrence changes provided');
    }
    var updatedRule = rule.withSkipDate(original, skipped: false);
    if (!updatedRule.containsOccurrence(original, anchor)) {
      throw const McpException.invalidParams('occurrenceDate is not a real occurrence of this series');
    }
    if (explicitlyUnskipped && !hasOccurrenceEdit && requestedStatus == null) {
      final restored = rule.withSkipDate(original, skipped: false).withoutOverride(original);
      return _persist(
        context,
        existing.copyWith(recurrence: restored, updatedAt: context.clock().toUtc()),
        extra: {'updated': true, 'scope': 'occurrence', 'occurrenceDate': original.iso, 'skipped': false},
      );
    }

    final previous = rule.overrides.where((override) => override.date == original).firstOrNull;
    final title = arguments.containsKey('title')
        ? McpArguments.string(arguments, 'title', maxLength: 500)
        : (previous?.title ?? existing.title);
    final notes = arguments.containsKey('notes')
        ? McpArguments.string(arguments, 'notes', optional: true, maxLength: 10000)
        : (previous?.notes ?? existing.notes);
    final effectiveDate = arguments.containsKey('date')
        ? (McpArguments.nullableDate(arguments, 'date') ?? original)
        : (previous?.effectiveDate ?? original);
    final allDay = arguments.containsKey('allDay')
        ? McpArguments.boolean(arguments, 'allDay')
        : (previous?.allDay ?? existing.allDay);
    final startMinute = allDay
        ? null
        : arguments.containsKey('startMinute')
        ? McpArguments.nullableInt(arguments, 'startMinute', min: 0, max: 1439)
        : (previous?.startMinute ?? existing.startMinute);
    final endMinute = allDay
        ? null
        : arguments.containsKey('endMinute')
        ? McpArguments.nullableInt(arguments, 'endMinute', min: 0, max: 2880)
        : (previous?.endMinute ?? existing.endMinute);
    if (!allDay) {
      if (existing.startMinute != null && startMinute == null) {
        throw const McpException.invalidParams('An occurrence override cannot remove the start time');
      }
      if (existing.endMinute != null && endMinute == null) {
        throw const McpException.invalidParams('An occurrence override cannot remove the end time');
      }
      if ((startMinute != null || endMinute != null) && existing.timeZone == null) {
        throw const McpException.invalidParams(
          'This series has no timezone; timed occurrences are not supported',
        );
      }
    }
    final endDate = existing.endDate == null ? null : effectiveDate.addDays(existing.endDayOffset);
    _validated(
      () => Entry(
        id: existing.id,
        spaceId: existing.spaceId,
        title: title,
        notes: notes,
        kind: existing.kind,
        date: effectiveDate,
        endDate: endDate,
        startMinute: startMinute,
        endMinute: endMinute,
        timeZone: allDay || (startMinute == null && endMinute == null) ? null : existing.timeZone,
        allDay: allDay,
        createdAt: existing.createdAt,
        updatedAt: existing.updatedAt,
      ),
    );
    final hasOverride =
        effectiveDate != original ||
        startMinute != existing.startMinute ||
        endMinute != existing.endMinute ||
        allDay != existing.allDay ||
        title != existing.title ||
        notes != existing.notes;
    updatedRule = hasOverride
        ? updatedRule.withOverride(
            RecurrenceOverride(
              date: original,
              dateOverride: effectiveDate == original ? null : effectiveDate,
              startMinute: startMinute == existing.startMinute ? null : startMinute,
              endMinute: endMinute == existing.endMinute ? null : endMinute,
              allDay: allDay == existing.allDay ? null : allDay,
              title: title == existing.title ? null : title,
              notes: notes == existing.notes ? null : notes,
            ),
          )
        : updatedRule.withoutOverride(original);
    final updated = existing.copyWith(recurrence: updatedRule, updatedAt: context.clock().toUtc());
    return _persist(
      context,
      updated,
      status: requestedStatus == EntryStatus.cancelled ? null : requestedStatus,
      occurrenceDate: original,
      extra: {
        'updated': true,
        'scope': 'occurrence',
        'occurrenceDate': original.iso,
        if (arguments.containsKey('date')) 'date': effectiveDate.iso,
      },
    );
  }

  Future<Map<String, Object?>> _complete(
    McpToolContext context,
    Map<String, Object?> arguments, {
    required bool completed,
  }) {
    return context.write(() async {
      final entry = await _readWritableEntry(
        context,
        McpArguments.string(arguments, 'entryId', maxLength: 128),
      );
      final occurrenceDate = _optionalOccurrenceDate(arguments, allowLegacyDate: true);
      final performedOn = McpArguments.nullableDate(arguments, 'performedOn');
      final rule = entry.recurrence;
      if (rule != null) {
        _requireRealOccurrence(rule, entry.date, occurrenceDate);
      } else if (occurrenceDate != null && (entry.date == null || occurrenceDate != entry.date)) {
        throw const McpException.invalidParams('occurrenceDate is not a real occurrence of this entry');
      }
      if (entry.isMaintenance && !completed) {
        throw const McpException.invalidParams(
          'A maintenance service cannot be uncompleted; reschedule it instead',
        );
      }
      final serviceDate = entry.isMaintenance && completed ? (performedOn ?? context.today) : performedOn;
      final status = completed ? EntryStatus.done : EntryStatus.open;
      final result = await _persist(
        context,
        entry.copyWith(updatedAt: context.clock().toUtc()),
        status: status,
        occurrenceDate: occurrenceDate,
        performedOn: serviceDate,
        extra: {
          'completed': completed,
          if (occurrenceDate != null) 'occurrenceDate': occurrenceDate.iso,
          if (serviceDate != null) 'performedOn': serviceDate.iso,
        },
      );
      if (entry.isMaintenance && completed) {
        result['nextDate'] = (result['entry'] as Map)['date'];
      }
      return result;
    });
  }

  Future<Map<String, Object?>> _delete(McpToolContext context, Map<String, Object?> arguments) {
    return context.write(() async {
      final entryId = McpArguments.string(arguments, 'entryId', maxLength: 128);
      final entry = await _readWritableEntry(context, entryId);
      final reminders = await context.repository.readRemindersForEntry(entryId);
      await context.repository.deleteEntry(entryId);
      final persisted = await context.repository.readEntry(entryId);
      return {
        'deleted': true,
        'entryId': entryId,
        'entry': _entryJson(persisted ?? entry.copyWith(deletedAt: context.clock().toUtc())),
        'reminders': [for (final reminder in reminders) _reminderJson(reminder)],
      };
    });
  }

  Future<Map<String, Object?>> _setReminders(McpToolContext context, Map<String, Object?> arguments) {
    return context.write(() async {
      final entry = await _readWritableEntry(
        context,
        McpArguments.string(arguments, 'entryId', maxLength: 128),
      );
      final reminders = _parseReminders(entryId: entry.id, values: McpArguments.list(arguments, 'reminders'));
      final existing = await context.repository.readRemindersForEntry(entry.id);
      return _persist(
        context,
        entry.copyWith(updatedAt: context.clock().toUtc()),
        reminders: reminders,
        removedReminderIds: _removedReminderIds(existing, reminders),
        extra: {'remindersSet': true},
      );
    });
  }

  Future<Map<String, Object?>> _sessions(McpToolContext context, Map<String, Object?> arguments) async {
    final today = context.today;
    final start = arguments.containsKey('start') ? McpArguments.date(arguments, 'start') : today.addDays(-7);
    final end = arguments.containsKey('end') ? McpArguments.date(arguments, 'end') : today;
    _validateRange(start, end);
    final entryId = _optionalId(arguments, 'entryId');
    if (entryId != null) await _readEntry(context, entryId);
    final timeZone = context.deviceTimeZone();
    final sessions = await context.repository.readTimeEntriesBetween(
      instantAt(start, 0, timeZone),
      instantAt(end.addDays(1), 0, timeZone),
    );
    final matching = sessions.where((session) => entryId == null || session.entryId == entryId).toList();
    final page = McpPagination.page(
      matching,
      arguments,
      fingerprint: McpPagination.fingerprint('time.sessions', arguments),
    );
    final entries = await context.repository.readEntriesByIds({
      for (final session in page.items) session.entryId,
    });
    return {
      'start': start.iso,
      'end': end.iso,
      'sessions': [
        for (final session in page.items) _sessionJson(session, entries[session.entryId], context.clock()),
      ],
      'total': matching.length,
      'nextCursor': page.nextCursor,
    };
  }

  Future<Map<String, Object?>> _timeMutation(
    McpToolContext context,
    Map<String, Object?> arguments, {
    required bool finish,
    required bool stop,
  }) {
    return context.write(() async {
      final entry = await _readWritableEntry(
        context,
        McpArguments.string(arguments, 'entryId', maxLength: 128),
      );
      _requireTrackableEntry(entry);
      final occurrenceDate = _optionalOccurrenceDate(arguments, allowLegacyDate: true);
      final date = _timeOccurrenceDate(entry, occurrenceDate, context.today);
      await _requireOpenOccurrence(context, entry, date);
      final occurrence = EntryOccurrence(
        date: date,
        displayDate: date,
        entry: entry,
        startAt: entry.startAt,
        endAt: entry.endAt,
      );
      final now = context.clock().toUtc();
      final explicitAt = arguments.containsKey('at') ? _instantArgument(arguments, 'at', now: now) : null;
      final at = explicitAt ?? now;
      if (finish || stop) {
        final open = await context.repository.readOpenTimeEntry(
          entry.id,
          occurrenceDateKey: entry.recurrence == null ? null : date.key,
        );
        if (open != null) {
          if (explicitAt != null) {
            if (!explicitAt.isAfter(open.startedAt)) {
              throw const McpException.invalidParams('at must be after the running session startedAt');
            }
          } else if (now.isBefore(open.startedAt)) {
            throw const McpException.invalidParams(
              'The running session starts in the future; pass at with the corrected end',
            );
          } else if (now.difference(open.startedAt) > maxLiveTimeSession) {
            throw const McpException.invalidParams(
              'This session has been running for more than 24 hours; pass at with the corrected end',
            );
          }
        }
      }
      bool? requestedComplete;
      if (finish && arguments.containsKey('complete')) {
        final raw = arguments['complete'];
        if (raw != null && raw is! bool) {
          throw const McpException.invalidParams('complete must be a boolean or null');
        }
        requestedComplete = raw as bool?;
      }
      var complete = false;
      if (finish) {
        if (requestedComplete != null) {
          complete = requestedComplete;
        } else {
          final behavior = context.settings().finishBehavior;
          if (behavior == TimeFinishBehavior.ask) {
            final open = await context.repository.readOpenTimeEntry(
              entry.id,
              occurrenceDateKey: entry.recurrence == null ? null : date.key,
            );
            return {
              'needsDecision': true,
              'entryId': entry.id,
              'entry': _entryJson(entry),
              'session': open == null ? null : _sessionJson(open, entry, context.clock()),
            };
          }
          complete = behavior == TimeFinishBehavior.complete;
        }
      }
      final TimeEntry? session;
      if (finish) {
        session = await context.repository.finishTracked(occurrence, at: at, complete: complete);
      } else if (stop) {
        session = await context.repository.clockOut(occurrence, at: at);
      } else {
        session = await context.repository.clockIn(occurrence, at: at);
      }
      final persisted = await context.repository.readEntry(entry.id);
      final reminders = await context.repository.readRemindersForEntry(entry.id);
      return {
        if (session != null) 'id': session.id,
        'entryId': entry.id,
        if (!finish && !stop) 'started': true,
        if (stop) 'stopped': session != null,
        if (finish) 'finished': true,
        if (finish) 'completed': complete,
        'session': session == null ? null : _sessionJson(session, persisted ?? entry, context.clock()),
        'entry': _entryJson(persisted ?? entry),
        'reminders': [for (final reminder in reminders) _reminderJson(reminder)],
      };
    });
  }

  Future<Map<String, Object?>> _sessionAdd(McpToolContext context, Map<String, Object?> arguments) {
    return context.write(() async {
      final entry = await _readWritableEntry(
        context,
        McpArguments.string(arguments, 'entryId', maxLength: 128),
      );
      _requireTrackableEntry(entry);
      final occurrenceDate = _optionalOccurrenceDate(arguments, allowLegacyDate: true);
      final date = _timeOccurrenceDate(entry, occurrenceDate, context.today);
      await _requireOpenOccurrence(context, entry, date);
      final now = context.clock().toUtc();
      final startedAt = _instantArgument(arguments, 'startedAt', now: now);
      final endedAt = _instantArgument(arguments, 'endedAt', now: now);
      _validateSessionRange(startedAt: startedAt, endedAt: endedAt, now: now);
      final note = arguments.containsKey('note')
          ? McpArguments.string(arguments, 'note', optional: true, maxLength: 10000)
          : '';
      final session = await context.repository.insertTimeEntryAt(
        entryId: entry.id,
        occurrenceDateKey: entry.recurrence == null ? null : date.key,
        startedAt: startedAt,
        endedAt: endedAt,
        note: note,
      );
      return _sessionResult(context, entry, session);
    });
  }

  Future<Map<String, Object?>> _sessionUpdate(McpToolContext context, Map<String, Object?> arguments) {
    return context.write(() async {
      final sessionId = McpArguments.string(arguments, 'sessionId', maxLength: 128);
      final session = await context.repository.readTimeEntry(sessionId);
      if (session == null) throw McpException.invalidParams('Unknown sessionId: $sessionId');
      final entry = await _readWritableEntry(context, session.entryId);
      if (!arguments.containsKey('startedAt') &&
          !arguments.containsKey('endedAt') &&
          !arguments.containsKey('note')) {
        throw const McpException.invalidParams('Provide startedAt, endedAt or note');
      }
      if (session.isRunning && arguments.containsKey('endedAt')) {
        throw const McpException.invalidParams('End a running session with time.finish');
      }
      final now = context.clock().toUtc();
      final startedAt = arguments.containsKey('startedAt')
          ? _instantArgument(arguments, 'startedAt', now: now)
          : session.startedAt;
      final endedAt = arguments.containsKey('endedAt')
          ? _instantArgument(arguments, 'endedAt', now: now)
          : session.endedAt;
      _validateSessionRange(startedAt: startedAt, endedAt: endedAt, now: now);
      final note = arguments.containsKey('note')
          ? McpArguments.string(arguments, 'note', optional: true, maxLength: 10000)
          : null;
      final updated = await context.repository.updateTimeEntry(
        sessionId,
        startedAt: startedAt,
        endedAt: endedAt,
        note: note,
      );
      return _sessionResult(context, entry, updated);
    });
  }

  Future<Map<String, Object?>> _sessionDelete(McpToolContext context, Map<String, Object?> arguments) {
    return context.write(() async {
      final sessionId = McpArguments.string(arguments, 'sessionId', maxLength: 128);
      final session = await context.repository.readTimeEntry(sessionId);
      if (session == null) return {'deleted': false, 'sessionId': sessionId};
      final entry = await _readWritableEntry(context, session.entryId);
      final deleted = await context.repository.deleteTimeEntry(sessionId);
      return {
        'deleted': deleted,
        'sessionId': sessionId,
        'entry': _entryJson((await context.repository.readEntry(entry.id)) ?? entry),
      };
    });
  }

  Future<Map<String, Object?>> _sessionResult(McpToolContext context, Entry entry, TimeEntry session) async {
    final persisted = await context.repository.readEntry(entry.id);
    final reminders = await context.repository.readRemindersForEntry(entry.id);
    return {
      'id': session.id,
      'entryId': entry.id,
      'session': _sessionJson(session, persisted ?? entry, context.clock()),
      'entry': _entryJson(persisted ?? entry),
      'reminders': [for (final reminder in reminders) _reminderJson(reminder)],
    };
  }

  void _requireTrackableEntry(Entry entry) {
    if (entry.timing == EntryTiming.scheduled) {
      throw const McpException.invalidParams('Scheduled entries cannot be time-tracked');
    }
    if (entry.status != EntryStatus.open) {
      throw const McpException.invalidParams('Completed or cancelled entries cannot be time-tracked');
    }
  }

  Future<void> _requireOpenOccurrence(McpToolContext context, Entry entry, LocalDate date) async {
    if (entry.recurrence == null) return;
    final completions = await context.repository.watchEntryCompletions().first;
    if ((completions[entry.id] ?? const <LocalDate>{}).contains(date)) {
      throw const McpException.invalidParams('Completed occurrences cannot be time-tracked');
    }
  }

  void _validateSessionRange({
    required DateTime startedAt,
    required DateTime? endedAt,
    required DateTime now,
  }) {
    final problem = validateTimeSession(startedAt: startedAt, endedAt: endedAt, now: now);
    switch (problem) {
      case null:
        return;
      case TimeSessionProblem.range:
        throw const McpException.invalidParams('endedAt must be after startedAt');
      case TimeSessionProblem.startedInFuture:
        throw const McpException.invalidParams('startedAt must not be in the future');
      case TimeSessionProblem.endedInFuture:
        throw const McpException.invalidParams('endedAt must not be in the future');
    }
  }

  DateTime _instantArgument(Map<String, Object?> arguments, String name, {required DateTime now}) {
    final raw = McpArguments.string(arguments, name, maxLength: 64);
    if (!RegExp(r'(?:[zZ]|[+-]\d{2}:?\d{2})$').hasMatch(raw)) {
      throw McpException.invalidParams('$name must be an ISO-8601 instant with a UTC offset');
    }
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) throw McpException.invalidParams('$name must be an ISO-8601 instant');
    final instant = parsed.toUtc();
    if (instant.isAfter(now.toUtc().add(timeSessionClockSkew))) {
      throw McpException.invalidParams('$name must not be in the future');
    }
    return instant;
  }

  Future<Map<String, Object?>> _persist(
    McpToolContext context,
    Entry entry, {
    EntryStatus? status,
    LocalDate? occurrenceDate,
    LocalDate? performedOn,
    List<Reminder>? reminders,
    Set<String>? removedReminderIds,
    Set<String>? removedTagIds,
    Map<String, Object?> extra = const <String, Object?>{},
  }) async {
    final serviceDate =
        performedOn ?? (status == EntryStatus.done && entry.isMaintenance ? context.today : null);
    try {
      await context.repository.saveEntryChanges(
        entry,
        status: status,
        occurrenceDate: occurrenceDate,
        performedOn: serviceDate,
        reminders: reminders,
        removedReminderIds: removedReminderIds,
        removedTagIds: removedTagIds,
      );
    } on ArgumentError catch (error) {
      final message = error.message;
      throw McpException.invalidParams(message == null ? '$error' : '$message');
    }
    final persisted = await context.repository.readEntry(entry.id);
    if (persisted == null) throw StateError('Entry disappeared after saving: ${entry.id}');
    return {...extra, 'id': entry.id, ...await _entryResult(context, persisted)};
  }

  Future<Map<String, Object?>> _entryResult(McpToolContext context, Entry entry) async {
    final reminders = await context.repository.readRemindersForEntry(entry.id);
    return {
      'entry': _entryJson(entry),
      'reminders': [for (final reminder in reminders) _reminderJson(reminder)],
    };
  }

  bool _visibleInToday(Entry entry, AppSettings settings, DateTime now, String timeZone) {
    if (entry.spaceId != 'work') return true;
    if (settings.hideWorkSpace) return false;
    if (entry.kind == EntryKind.deadline) return true;
    return settings.isWorkTime(now, timeZone);
  }

  LocalDate? _latestOpenOccurrence(Entry entry, LocalDate today, Set<LocalDate> completed) {
    final anchor = entry.date;
    final rule = entry.recurrence;
    if (anchor == null || rule == null || today.isBefore(anchor)) return null;
    final floor = anchor.isAfter(today.addDays(-366)) ? anchor : today.addDays(-366);
    var cursor = today;
    while (cursor.isOnOrAfter(floor)) {
      if (!completed.contains(cursor) && rule.containsOccurrence(cursor, anchor)) {
        final override = rule.overrides.where((item) => item.date == cursor).firstOrNull;
        if (override == null || !override.effectiveDate.isAfter(today)) return cursor;
      }
      cursor = cursor.addDays(-1);
    }
    return null;
  }

  Map<String, Object?> _entryJson(Entry entry) => {
    'id': entry.id,
    'spaceId': entry.spaceId,
    'title': entry.title,
    'notes': entry.notes,
    'kind': entry.kind.name,
    'date': entry.date?.iso,
    'endDate': entry.endDate?.iso,
    'dueDate': entry.dueDate?.iso,
    'startMinute': entry.startMinute,
    'endMinute': entry.endMinute,
    'timeZone': entry.timeZone,
    'icon': entry.icon,
    'contextId': entry.contextId,
    'projectId': entry.projectId,
    'priority': entry.priority.name,
    'timing': entry.timing.name,
    'completedAt': entry.completedAt?.toUtc().toIso8601String(),
    'startAt': entry.startAt?.toUtc().toIso8601String(),
    'endAt': entry.endAt?.toUtc().toIso8601String(),
    'allDay': entry.allDay,
    'status': entry.status.name,
    'recurrence': entry.recurrence?.toJson(),
    'source': entry.source,
    'externalId': entry.externalId,
    'readOnly': entry.readOnly,
    'lastCompletedAt': entry.lastCompletedAt?.toUtc().toIso8601String(),
    'repeatAfterCompletionDays': entry.repeatAfterCompletionDays,
    'tagIds': entry.tagIds.toList()..sort(),
    'deletedAt': entry.deletedAt?.toUtc().toIso8601String(),
  };

  Map<String, Object?> _occurrenceJson(EntryOccurrence occurrence) => {
    'date': occurrence.date.iso,
    'displayDate': occurrence.displayDate.iso,
    'completed': occurrence.completed,
    'startAt': occurrence.startAt?.toUtc().toIso8601String(),
    'endAt': occurrence.endAt?.toUtc().toIso8601String(),
    'trackedMinutes': occurrence.tracked.inMinutes,
    'clockedIn': occurrence.clockedIn,
    'entry': _entryJson(occurrence.entry),
  };

  Map<String, Object?> _shiftJson(ShiftOccurrence occurrence) => {
    'date': occurrence.date.iso,
    'displayDate': occurrence.displayDate.iso,
    'patternId': occurrence.pattern.id,
    'patternName': occurrence.pattern.name,
    'spaceId': occurrence.pattern.spaceId,
    'contextId': occurrence.pattern.contextId,
    'label': occurrence.slot.label,
    'slotKey': occurrence.slotKey,
    'startMinute': occurrence.slot.startMinute,
    'endMinute': occurrence.slot.endMinute,
    'timeZone': occurrence.pattern.timeZone,
    'startAt': occurrence.startAt.toUtc().toIso8601String(),
    'endAt': occurrence.endAt.toUtc().toIso8601String(),
    'tagIds': occurrence.pattern.tagIds.toList()..sort(),
  };

  Map<String, Object?> _reminderJson(Reminder reminder) => {
    'id': reminder.id,
    'entryId': reminder.entryId,
    'offsetMinutes': reminder.offsetMinutes,
    'timeMinute': reminder.timeMinute,
    'enabled': reminder.enabled,
  };

  Map<String, Object?> _sessionJson(TimeEntry session, Entry? entry, DateTime now) {
    final key = session.occurrenceDateKey;
    return {
      'id': session.id,
      'entryId': session.entryId,
      'title': entry?.title,
      'spaceId': entry?.spaceId,
      'occurrenceDateKey': key,
      'occurrenceDate': key == null ? null : LocalDate.fromKey(key).iso,
      'startedAt': session.startedAt.toUtc().toIso8601String(),
      'endedAt': session.endedAt?.toUtc().toIso8601String(),
      'durationMinutes': session.durationAt(now.toUtc()).inMinutes,
      'running': session.isRunning,
      'note': session.note,
      'editedAt': session.editedAt?.toUtc().toIso8601String(),
    };
  }

  Future<_PlanFilters> _loadFilters(McpToolContext context, Map<String, Object?> arguments) async {
    final spaceId = _optionalId(arguments, 'spaceId');
    final contextId = _optionalId(arguments, 'contextId');
    final projectId = _optionalId(arguments, 'projectId');
    final tagId = _optionalId(arguments, 'tagId');
    final kind = arguments.containsKey('kind')
        ? McpArguments.enumValue(arguments, 'kind', EntryKind.values)
        : null;
    final priority = arguments.containsKey('priority')
        ? McpArguments.enumValue(arguments, 'priority', EntryPriority.values)
        : null;
    final dueBefore = McpArguments.nullableDate(arguments, 'dueBefore');
    final dueAfter = McpArguments.nullableDate(arguments, 'dueAfter');
    if (dueBefore != null && dueAfter != null && dueBefore.isBefore(dueAfter)) {
      throw const McpException.invalidParams('dueBefore must not be before dueAfter');
    }
    final spaces = await context.repository.watchSpaces().first;
    if (spaceId != null && !spaces.any((space) => space.id == spaceId)) {
      throw McpException.invalidParams('Unknown spaceId: $spaceId');
    }
    if (contextId != null) {
      final contexts = await context.repository.watchContexts().first;
      final found = contexts.where((item) => item.id == contextId).firstOrNull;
      if (found == null) throw McpException.invalidParams('Unknown contextId: $contextId');
      if (spaceId != null && found.spaceId != spaceId) {
        throw const McpException.invalidParams('contextId does not belong to spaceId');
      }
    }
    if (projectId != null) {
      final projects = await context.repository.watchProjects().first;
      final found = projects.where((item) => item.id == projectId).firstOrNull;
      if (found == null) throw McpException.invalidParams('Unknown projectId: $projectId');
      if (spaceId != null && found.spaceId != spaceId) {
        throw const McpException.invalidParams('projectId does not belong to spaceId');
      }
      if (contextId != null && found.contextId != null && found.contextId != contextId) {
        throw const McpException.invalidParams('projectId does not belong to contextId');
      }
    }
    if (tagId != null) {
      final tags = await context.repository.watchTags().first;
      final found = tags.where((item) => item.id == tagId).firstOrNull;
      if (found == null) throw McpException.invalidParams('Unknown tagId: $tagId');
      if (spaceId != null && !found.appliesTo(spaceId)) {
        throw const McpException.invalidParams('tagId does not apply to spaceId');
      }
    }
    return _PlanFilters(
      spaceId: spaceId,
      contextId: contextId,
      projectId: projectId,
      tagId: tagId,
      kind: kind,
      priority: priority,
      dueBefore: dueBefore,
      dueAfter: dueAfter,
    );
  }

  int _compareOpenEntries(Entry a, Entry b) {
    final byPriority = b.priority.index.compareTo(a.priority.index);
    if (byPriority != 0) return byPriority;
    final aDate = a.date;
    final bDate = b.date;
    if (aDate == null && bDate != null) return -1;
    if (aDate != null && bDate == null) return 1;
    if (aDate != null && bDate != null) {
      final byDate = aDate.compareTo(bDate);
      if (byDate != 0) return byDate;
    }
    return a.title.toLowerCase().compareTo(b.title.toLowerCase());
  }

  void _validateRange(LocalDate start, LocalDate end) {
    if (end.isBefore(start) || end.differenceInDays(start) > 366) {
      throw const McpException.invalidParams('Invalid start/end range');
    }
  }

  Future<Entry> _readEntry(McpToolContext context, String id) async {
    final entry = await context.repository.readEntry(id);
    if (entry == null || entry.deletedAt != null) {
      throw McpException.invalidParams('Unknown entryId: $id');
    }
    return entry;
  }

  Future<Entry> _readWritableEntry(McpToolContext context, String id) async {
    final entry = await _readEntry(context, id);
    if (entry.readOnly) throw const McpException.invalidParams('This entry is read-only');
    return entry;
  }

  String? _optionalId(Map<String, Object?> arguments, String name) {
    if (!arguments.containsKey(name) || arguments[name] == null) return null;
    return McpArguments.string(arguments, name, maxLength: 128);
  }

  Future<void> _validateOwnership(
    McpToolContext context, {
    required String spaceId,
    String? contextId,
    String? projectId,
    Set<String> tagIds = const <String>{},
  }) async {
    final spaces = await context.repository.watchSpaces().first;
    if (!spaces.any((space) => space.id == spaceId)) {
      throw McpException.invalidParams('Unknown spaceId: $spaceId');
    }
    if (contextId != null) {
      final contexts = await context.repository.watchContexts().first;
      final found = contexts.where((item) => item.id == contextId).firstOrNull;
      if (found == null) throw McpException.invalidParams('Unknown contextId: $contextId');
      if (found.spaceId != spaceId) {
        throw const McpException.invalidParams('contextId does not belong to spaceId');
      }
    }
    if (projectId != null) {
      final projects = await context.repository.watchProjects().first;
      final found = projects.where((item) => item.id == projectId).firstOrNull;
      if (found == null) throw McpException.invalidParams('Unknown projectId: $projectId');
      if (found.spaceId != spaceId) {
        throw const McpException.invalidParams('projectId does not belong to spaceId');
      }
      if (contextId != null && found.contextId != null && found.contextId != contextId) {
        throw const McpException.invalidParams('projectId does not belong to contextId');
      }
    }
    if (tagIds.isNotEmpty) {
      final tags = await context.repository.watchTags().first;
      final byId = {for (final tag in tags) tag.id: tag};
      for (final id in tagIds) {
        final tag = byId[id];
        if (tag == null) throw McpException.invalidParams('Unknown tagId: $id');
        if (tag.spaceId != null && tag.spaceId != spaceId) {
          throw McpException.invalidParams('tagId $id does not apply to spaceId $spaceId');
        }
      }
    }
  }

  _ResolvedTiming _resolveTiming(McpToolContext context, Map<String, Object?> arguments, {Entry? existing}) {
    final date = arguments.containsKey('date')
        ? McpArguments.nullableDate(arguments, 'date')
        : existing?.date;
    final dueDate = arguments.containsKey('dueDate')
        ? McpArguments.nullableDate(arguments, 'dueDate')
        : existing?.dueDate;
    final allDay = arguments.containsKey('allDay')
        ? McpArguments.boolean(arguments, 'allDay')
        : existing?.allDay ?? false;

    if (date == null) {
      if (allDay) throw const McpException.invalidParams('allDay requires a date');
      for (final field in const ['startMinute', 'endMinute']) {
        if (arguments.containsKey(field) && arguments[field] != null) {
          throw McpException.invalidParams('An unscheduled entry cannot carry $field');
        }
      }
      final timeZone = arguments.containsKey('timeZone')
          ? McpArguments.nullableString(arguments, 'timeZone')
          : null;
      if (timeZone != null && timeZone.trim().isNotEmpty) {
        throw const McpException.invalidParams('An unscheduled entry cannot carry a timeZone');
      }
      if (arguments.containsKey('endDate') && McpArguments.nullableDate(arguments, 'endDate') != null) {
        throw const McpException.invalidParams('An unscheduled entry cannot carry an endDate');
      }
      return _ResolvedTiming(
        date: null,
        endDate: null,
        dueDate: dueDate,
        startMinute: null,
        endMinute: null,
        timeZone: null,
        allDay: false,
      );
    }

    if (allDay) {
      for (final field in const ['startMinute', 'endMinute']) {
        if (arguments.containsKey(field) && arguments[field] != null) {
          throw McpException.invalidParams('An all-day entry cannot carry $field');
        }
      }
      final timeZone = arguments.containsKey('timeZone')
          ? McpArguments.nullableString(arguments, 'timeZone')
          : null;
      if (timeZone != null && timeZone.trim().isNotEmpty) {
        throw const McpException.invalidParams('An all-day entry cannot carry a timeZone');
      }
      final endDate = arguments.containsKey('endDate')
          ? McpArguments.nullableDate(arguments, 'endDate')
          : existing?.endDate;
      final resolvedEndDate =
          !arguments.containsKey('endDate') &&
              endDate != null &&
              existing?.date != null &&
              date != existing!.date
          ? date.addDays(existing.endDayOffset)
          : endDate;
      if (resolvedEndDate != null && resolvedEndDate.isBefore(date)) {
        throw const McpException.invalidParams('endDate must not be before date');
      }
      return _ResolvedTiming(
        date: date,
        endDate: resolvedEndDate,
        dueDate: dueDate,
        startMinute: null,
        endMinute: null,
        timeZone: null,
        allDay: true,
      );
    }

    final startMinute = arguments.containsKey('startMinute')
        ? McpArguments.nullableInt(arguments, 'startMinute', min: 0, max: 1439)
        : existing?.startMinute;
    final endMinute = arguments.containsKey('endMinute')
        ? McpArguments.nullableInt(arguments, 'endMinute', min: 0, max: 2880)
        : existing?.endMinute;

    if (startMinute == null && endMinute == null) {
      if (arguments.containsKey('endDate') && McpArguments.nullableDate(arguments, 'endDate') != null) {
        throw const McpException.invalidParams('A date-only entry cannot carry an endDate');
      }
      final timeZone = arguments.containsKey('timeZone')
          ? McpArguments.nullableString(arguments, 'timeZone')
          : null;
      if (timeZone != null && timeZone.trim().isNotEmpty) {
        throw const McpException.invalidParams('A date-only entry cannot carry a timeZone');
      }
      return _ResolvedTiming(
        date: date,
        endDate: null,
        dueDate: dueDate,
        startMinute: null,
        endMinute: null,
        timeZone: null,
        allDay: false,
      );
    }

    var timeZone = arguments.containsKey('timeZone')
        ? McpArguments.nullableString(arguments, 'timeZone')
        : existing?.timeZone;
    if (timeZone == null || timeZone.trim().isEmpty) {
      timeZone = _defaultTimeZone(context);
    } else {
      timeZone = timeZone.trim();
    }
    if (!isKnownTimeZone(timeZone)) {
      throw McpException.invalidParams('Unknown timeZone: $timeZone');
    }

    var endDate = arguments.containsKey('endDate')
        ? McpArguments.nullableDate(arguments, 'endDate')
        : existing?.endDate;
    if (endDate != null && (startMinute == null || endMinute == null)) {
      throw const McpException.invalidParams('endDate requires both startMinute and endMinute');
    }
    if (endDate == null &&
        existing?.endDate != null &&
        existing?.date != null &&
        date != existing!.date &&
        startMinute != null &&
        endMinute != null) {
      endDate = date.addDays(existing.endDayOffset);
    }
    if (endDate != null && endDate.isBefore(date)) {
      throw const McpException.invalidParams('endDate must not be before date');
    }
    return _ResolvedTiming(
      date: date,
      endDate: endDate,
      dueDate: dueDate,
      startMinute: startMinute,
      endMinute: endMinute,
      timeZone: timeZone,
      allDay: false,
    );
  }

  String _defaultTimeZone(McpToolContext context) {
    final override = context.settings().timezoneOverride.trim();
    if (override.isNotEmpty && isKnownTimeZone(override)) return override;
    return context.deviceTimeZone();
  }

  RecurrenceRule? _parseRecurrence(Map<String, Object?> arguments) {
    if (!arguments.containsKey('recurrence') || arguments['recurrence'] == null) return null;
    var raw = arguments['recurrence'];
    if (raw is String) {
      try {
        raw = jsonDecode(raw);
      } on FormatException {
        throw const McpException.invalidParams('recurrence must be a JSON object');
      }
    }
    if (raw is! Map) throw const McpException.invalidParams('recurrence must be an object');
    try {
      return RecurrenceRule.fromJson(Map<String, Object?>.from(raw));
    } on FormatException catch (error) {
      throw McpException.invalidParams(error.message.isEmpty ? 'Invalid recurrence' : error.message);
    } on TypeError {
      throw const McpException.invalidParams('Invalid recurrence');
    }
  }

  void _validateRecurrenceTiming(
    RecurrenceRule? recurrence,
    LocalDate? date,
    int? repeatAfterCompletionDays,
  ) {
    if (recurrence != null && date == null) {
      throw const McpException.invalidParams('A recurring entry needs a date');
    }
    if (recurrence != null && date != null && recurrence.until != null && recurrence.until!.isBefore(date)) {
      throw const McpException.invalidParams('recurrence.until must not be before date');
    }
    if (repeatAfterCompletionDays != null && date == null) {
      throw const McpException.invalidParams('repeatAfterCompletionDays requires a date');
    }
    if (recurrence != null && repeatAfterCompletionDays != null) {
      throw const McpException.invalidParams('Use either recurrence or repeatAfterCompletionDays, not both');
    }
  }

  EntryStatus? _optionalStatus(Map<String, Object?> arguments) => arguments.containsKey('status')
      ? McpArguments.enumValue(arguments, 'status', EntryStatus.values)
      : null;

  T _validated<T>(T Function() build) {
    try {
      return build();
    } on ArgumentError catch (error) {
      final message = error.message;
      throw McpException.invalidParams(message == null ? '$error' : '$message');
    } on FormatException catch (error) {
      throw McpException.invalidParams(error.message.isEmpty ? 'Invalid value' : error.message);
    }
  }

  String _optionalText(
    Map<String, Object?> arguments,
    String name, {
    required String fallback,
    int maxLength = 10000,
  }) {
    if (!arguments.containsKey(name)) return fallback;
    final value = McpArguments.nullableString(arguments, name, maxLength: maxLength);
    return value?.trim() ?? '';
  }

  LocalDate? _optionalOccurrenceDate(Map<String, Object?> arguments, {required bool allowLegacyDate}) {
    final occurrence = McpArguments.nullableDate(arguments, 'occurrenceDate');
    final legacy = allowLegacyDate ? McpArguments.nullableDate(arguments, 'date') : null;
    if (occurrence != null && legacy != null && occurrence != legacy) {
      throw const McpException.invalidParams('occurrenceDate and date disagree');
    }
    return occurrence ?? legacy;
  }

  void _requireRealOccurrence(RecurrenceRule rule, LocalDate? anchor, LocalDate? date) {
    if (date == null) {
      throw const McpException.invalidParams('occurrenceDate is required for a recurring entry');
    }
    if (anchor == null || !rule.containsOccurrence(date, anchor)) {
      throw const McpException.invalidParams('occurrenceDate is not a real occurrence of this series');
    }
  }

  bool _isKnownOccurrence(RecurrenceRule rule, LocalDate date, LocalDate anchor) =>
      rule.withSkipDate(date, skipped: false).containsOccurrence(date, anchor);

  List<Reminder> _parseReminders({required String entryId, required List<Object?> values}) {
    if (values.length > 50) {
      throw const McpException.invalidParams('reminders must contain at most 50 items');
    }
    final result = <Reminder>[];
    final ids = <String>{};
    for (var index = 0; index < values.length; index++) {
      final raw = values[index];
      if (raw is! Map) throw McpException.invalidParams('reminders[$index] must be an object');
      final Map<String, Object?> item;
      try {
        item = Map<String, Object?>.from(raw);
      } on TypeError {
        throw McpException.invalidParams('reminders[$index] must be an object');
      }
      final rawOffset = item['offsetMinutes'];
      var offset = 0;
      if (rawOffset != null) {
        if (rawOffset is! int || rawOffset < 0 || rawOffset > 525600) {
          throw McpException.invalidParams('reminders[$index].offsetMinutes is out of range');
        }
        offset = rawOffset;
      }
      final rawTime = item['timeMinute'];
      int? timeMinute;
      if (rawTime != null) {
        if (rawTime is! int || rawTime < 0 || rawTime > 1439) {
          throw McpException.invalidParams('reminders[$index].timeMinute is out of range');
        }
        timeMinute = rawTime;
      }
      final rawEnabled = item['enabled'];
      var enabled = true;
      if (rawEnabled != null) {
        if (rawEnabled is! bool) {
          throw McpException.invalidParams('reminders[$index].enabled must be a boolean');
        }
        enabled = rawEnabled;
      }
      final rawId = item['id'];
      String? explicitId;
      if (rawId != null) {
        if (rawId is! String || rawId.trim().isEmpty || rawId.length > 128) {
          throw McpException.invalidParams('reminders[$index].id must be 1..128 characters');
        }
        explicitId = rawId.trim();
      }
      final id =
          explicitId ??
          (timeMinute != null ? Reminder.timeIdFor(entryId, timeMinute) : Reminder.idFor(entryId, offset));
      if (!ids.add(id)) throw McpException.invalidParams('Duplicate reminder id: $id');
      result.add(
        Reminder(id: id, entryId: entryId, offsetMinutes: offset, timeMinute: timeMinute, enabled: enabled),
      );
    }
    return result;
  }

  List<Reminder> _defaultReminders(String entryId, McpToolContext context) {
    final offsets = <int>[];
    for (final offset in context.settings().defaultReminderOffsets) {
      if (offset < 0 || offset > 525600 || offsets.contains(offset)) continue;
      offsets.add(offset);
      if (offsets.length == 50) break;
    }
    return [
      for (final offset in offsets)
        Reminder(id: Reminder.idFor(entryId, offset), entryId: entryId, offsetMinutes: offset),
    ];
  }

  Set<String> _removedReminderIds(List<Reminder> existing, List<Reminder> reminders) {
    final current = {for (final reminder in reminders) reminder.id};
    return {for (final reminder in existing) reminder.id}..removeAll(current);
  }

  LocalDate _timeOccurrenceDate(Entry entry, LocalDate? requested, LocalDate today) {
    final rule = entry.recurrence;
    if (rule != null) {
      _requireRealOccurrence(rule, entry.date, requested);
      return requested!;
    }
    if (requested != null) {
      if (entry.date == null || requested != entry.date) {
        throw const McpException.invalidParams('occurrenceDate is not a real occurrence of this entry');
      }
      return requested;
    }
    return entry.date ?? today;
  }
}

class _PlanFilters {
  const _PlanFilters({
    this.spaceId,
    this.contextId,
    this.projectId,
    this.tagId,
    this.kind,
    this.priority,
    this.dueBefore,
    this.dueAfter,
  });

  final String? spaceId;
  final String? contextId;
  final String? projectId;
  final String? tagId;
  final EntryKind? kind;
  final EntryPriority? priority;
  final LocalDate? dueBefore;
  final LocalDate? dueAfter;

  bool matches(Entry entry) {
    if (spaceId != null && entry.spaceId != spaceId) return false;
    if (contextId != null && entry.contextId != contextId) return false;
    if (projectId != null && entry.projectId != projectId) return false;
    if (tagId != null && !entry.tagIds.contains(tagId)) return false;
    if (kind != null && entry.kind != kind) return false;
    if (priority != null && entry.priority != priority) return false;
    final date = entry.date;
    if (dueBefore != null && (date == null || date.isAfter(dueBefore!))) return false;
    if (dueAfter != null && (date == null || date.isBefore(dueAfter!))) return false;
    return true;
  }
}

class _ResolvedTiming {
  const _ResolvedTiming({
    required this.date,
    required this.endDate,
    required this.dueDate,
    required this.startMinute,
    required this.endMinute,
    required this.timeZone,
    required this.allDay,
  });

  final LocalDate? date;
  final LocalDate? endDate;
  final LocalDate? dueDate;
  final int? startMinute;
  final int? endMinute;
  final String? timeZone;
  final bool allDay;
}

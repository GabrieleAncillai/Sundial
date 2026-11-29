import 'package:sundial_core/sundial_core.dart';

import 'mcp_errors.dart';
import 'mcp_tool_context.dart';
import 'mcp_tool_schema.dart';
import 'mcp_validation.dart';

enum _StatsGroup { space, project, context }

/// Planner insight tools: the soft sleep window and a range summary which
/// reconciles tracked time, running timers, shifts and occurrence counts.
class McpInsightTools implements McpToolModule {
  const McpInsightTools();

  static const _paginationProperties = <String, Object?>{
    'limit': {
      'type': 'integer',
      'minimum': 1,
      'maximum': McpPagination.maxLimit,
      'default': McpPagination.defaultLimit,
    },
    'cursor': {'type': 'string', 'description': 'Opaque cursor returned by the preceding page.'},
  };

  @override
  List<Map<String, Object?>> tools() => [
    mcpToolDefinition(
      'sleep.window',
      'Soft sleep window for a date: the last commitment today plus commute and wind-down, '
          'and tomorrow\'s first commitment minus commute and the wake buffer. Matches the Today card.',
      {
        'date': {'type': 'string', 'description': 'YYYY-MM-DD, defaults to today in the device timezone.'},
      },
      idempotent: true,
    ),
    mcpToolDefinition(
      'stats.summary',
      'Tracked and running minutes, scheduled shift minutes and occurrence counts for an inclusive '
          'range, grouped by space, project or context. Shifts have no project, so project grouping '
          'reports their minutes under the unassigned row.',
      {
        'start': {'type': 'string', 'description': 'First viewer-local date. Defaults to the week start.'},
        'end': {'type': 'string', 'description': 'Last viewer-local date. Defaults to six days after start.'},
        'groupBy': {
          'type': 'string',
          'enum': const ['space', 'project', 'context'],
          'default': 'space',
        },
        ..._paginationProperties,
      },
      idempotent: true,
    ),
  ];

  @override
  Map<String, McpToolHandler> handlers() => {'sleep.window': _sleepWindow, 'stats.summary': _statsSummary};

  Future<Map<String, Object?>> _sleepWindow(McpToolContext context, Map<String, Object?> arguments) async {
    final date = arguments.containsKey('date') ? McpArguments.date(arguments, 'date') : context.today;
    final settings = context.settings();
    if (!settings.sleepEnabled) return {'date': date.iso, 'enabled': false};
    final timeZone = context.deviceTimeZone();
    final entries = await context.repository.loadEntries(date.addDays(-1), date.addDays(1), timeZone);
    final shifts = await context.repository.watchShifts(date.addDays(-1), date.addDays(1), timeZone).first;
    final lastEnds = <SleepCommitment>[
      for (final occurrence in entries)
        if (occurrence.endAt case final endAt?)
          if (localDateAt(endAt, timeZone) == date)
            SleepCommitment(at: endAt, commute: settings.commute, windDown: settings.windDown),
      for (final shift in shifts)
        if (localDateAt(shift.endAt, timeZone) == date)
          SleepCommitment(
            at: shift.endAt,
            commute: Duration(minutes: shift.pattern.commuteMinutes ?? settings.sleepCommuteMinutes),
            windDown: Duration(minutes: shift.pattern.windDownMinutes ?? settings.sleepWindDownMinutes),
          ),
    ];
    final firstStarts = <SleepCommitment>[
      for (final occurrence in entries)
        if (occurrence.startAt case final startAt?)
          if (localDateAt(startAt, timeZone) == date.addDays(1))
            SleepCommitment(at: startAt, commute: settings.commute),
      for (final shift in shifts)
        if (localDateAt(shift.startAt, timeZone) == date.addDays(1))
          SleepCommitment(
            at: shift.startAt,
            commute: Duration(minutes: shift.pattern.commuteMinutes ?? settings.sleepCommuteMinutes),
          ),
    ];
    final window = computeSleepWindowFromCommitments(
      lastEndsToday: lastEnds,
      firstStartsTomorrow: firstStarts,
      wakeBuffer: settings.wakeBuffer,
    );
    return {
      'date': date.iso,
      'enabled': true,
      'bedtime': window.bedtime?.toUtc().toIso8601String(),
      'wakeTime': window.wakeTime?.toUtc().toIso8601String(),
      'warning': window.warning,
    };
  }

  Future<Map<String, Object?>> _statsSummary(McpToolContext context, Map<String, Object?> arguments) async {
    final settings = context.settings();
    final today = context.today;
    final start = arguments.containsKey('start')
        ? McpArguments.date(arguments, 'start')
        : today.startOfWeek(settings.weekStart);
    final end = arguments.containsKey('end') ? McpArguments.date(arguments, 'end') : start.addDays(6);
    if (end.isBefore(start) || end.differenceInDays(start) > 366) {
      throw const McpException.invalidParams('Invalid start/end range');
    }
    final groupBy = McpArguments.enumValue(
      arguments,
      'groupBy',
      _StatsGroup.values,
      fallback: _StatsGroup.space,
    );
    final timeZone = context.deviceTimeZone();
    final now = context.clock().toUtc();
    final occurrences = await context.repository.loadEntries(start, end, timeZone);
    final sessions = await context.repository.readTimeEntriesBetween(
      instantAt(start, 0, timeZone),
      instantAt(end.addDays(1), 0, timeZone),
    );
    final shifts = await context.repository.watchShifts(start, end, timeZone).first;
    final spaces = await context.repository.watchSpaces().first;
    final projects = groupBy == _StatsGroup.project
        ? await context.repository.watchProjects().first
        : const <Project>[];
    final contexts = groupBy == _StatsGroup.context
        ? await context.repository.watchContexts().first
        : const <PlannerContext>[];

    final entriesById = <String, Entry>{
      for (final occurrence in occurrences) occurrence.entry.id: occurrence.entry,
    };
    final missingIds = {for (final session in sessions) session.entryId}.difference(entriesById.keys.toSet());
    entriesById.addAll(await context.repository.readEntriesByIds(missingIds));

    final buckets = <String, _StatsBucket>{};
    final totals = _StatsBucket(key: 'total', id: null, name: 'Total');
    for (final space in spaces) {
      buckets[space.id] = _StatsBucket(key: space.id, id: space.id, name: space.name, spaceId: space.id);
    }
    for (final project in projects) {
      buckets[project.id] = _StatsBucket(
        key: project.id,
        id: project.id,
        name: project.name,
        spaceId: project.spaceId,
      );
    }
    for (final item in contexts) {
      buckets[item.id] = _StatsBucket(key: item.id, id: item.id, name: item.name, spaceId: item.spaceId);
    }

    _StatsBucket bucketFor(String? id) {
      final key = id ?? '';
      return buckets.putIfAbsent(
        key,
        () => key.isEmpty
            ? _StatsBucket(key: 'unassigned', id: null, name: 'Unassigned')
            : _StatsBucket(key: key, id: key, name: key),
      );
    }

    String? entryKey(Entry? entry) => switch (groupBy) {
      _StatsGroup.space => entry?.spaceId,
      _StatsGroup.project => entry?.projectId,
      _StatsGroup.context => entry?.contextId,
    };

    String? shiftKey(ShiftPattern pattern) => switch (groupBy) {
      _StatsGroup.space => pattern.spaceId,
      _StatsGroup.context => pattern.contextId,
      _StatsGroup.project => null,
    };

    final uniqueOccurrences = <String, EntryOccurrence>{};
    for (final occurrence in occurrences) {
      uniqueOccurrences.putIfAbsent('${occurrence.entry.id}|${occurrence.date.key}', () => occurrence);
    }
    for (final occurrence in uniqueOccurrences.values) {
      final bucket = bucketFor(entryKey(occurrence.entry));
      totals.occurrences++;
      bucket.occurrences++;
      if (occurrence.completed) {
        totals.completed++;
        bucket.completed++;
      }
    }

    for (final session in sessions) {
      final minutes = session.durationAt(now).inMinutes;
      final entry = entriesById[session.entryId];
      final bucket = bucketFor(entryKey(entry));
      if (session.endedAt == null) {
        totals.running += minutes;
        bucket.running += minutes;
      } else {
        totals.tracked += minutes;
        bucket.tracked += minutes;
      }
    }

    final countedShifts = <String>{};
    for (final shift in shifts) {
      final key = '${shift.pattern.id}|${shift.date.key}|${shift.slotKey}';
      if (!countedShifts.add(key)) continue;
      final minutes = shift.endAt.difference(shift.startAt).inMinutes;
      totals.shiftMinutes += minutes;
      bucketFor(shiftKey(shift.pattern)).shiftMinutes += minutes;
    }

    final rows = buckets.values.toList()..sort(_compareBuckets(groupBy, spaces));
    final page = McpPagination.page(
      rows,
      arguments,
      fingerprint: McpPagination.fingerprint('stats.summary', arguments),
    );
    return {
      'start': start.iso,
      'end': end.iso,
      'groupBy': groupBy.name,
      'generatedAt': now.toIso8601String(),
      'totals': totals.toJson(),
      'groups': [for (final bucket in page.items) bucket.toJson()],
      'totalGroups': rows.length,
      'nextCursor': page.nextCursor,
    };
  }

  int Function(_StatsBucket, _StatsBucket) _compareBuckets(_StatsGroup groupBy, List<Space> spaces) {
    if (groupBy == _StatsGroup.space) {
      final position = {for (final space in spaces) space.id: space.position};
      return (a, b) {
        final byPosition = (position[a.id] ?? 1 << 30).compareTo(position[b.id] ?? 1 << 30);
        if (byPosition != 0) return byPosition;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      };
    }
    return (a, b) {
      final aUnassigned = a.id == null;
      final bUnassigned = b.id == null;
      if (aUnassigned != bUnassigned) return aUnassigned ? 1 : -1;
      final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
      if (byName != 0) return byName;
      return (a.id ?? '').compareTo(b.id ?? '');
    };
  }
}

class _StatsBucket {
  _StatsBucket({required this.key, required this.id, required this.name, this.spaceId});

  final String key;
  final String? id;
  final String name;
  final String? spaceId;

  int tracked = 0;
  int running = 0;
  int shiftMinutes = 0;
  int occurrences = 0;
  int completed = 0;

  Map<String, Object?> toJson() => {
    'key': key,
    'id': id,
    'name': name,
    'spaceId': spaceId,
    'trackedMinutes': tracked,
    'runningMinutes': running,
    'totalTrackedMinutes': tracked + running,
    'scheduledShiftMinutes': shiftMinutes,
    'occurrences': occurrences,
    'completedOccurrences': completed,
    'openOccurrences': occurrences - completed,
  };
}

import 'package:sundial_core/sundial_core.dart';
import 'package:uuid/uuid.dart';

import '../../models/journal_entry.dart';
import '../journal/journal_stats.dart';
import 'mcp_errors.dart';
import 'mcp_tool_context.dart';
import 'mcp_tool_schema.dart';
import 'mcp_validation.dart';

/// Dated memories, their patterns and the quick recall queries. Writes use the
/// same repository as the journal screen, so tags, sync and backups behave
/// identically.
class McpJournalTools implements McpToolModule {
  const McpJournalTools();

  static const _idProperty = <String, Object?>{
    'type': 'string',
    'minLength': 1,
    'maxLength': 128,
    'description': 'Journal entry id.',
  };
  static const _dateProperty = <String, Object?>{
    'type': 'string',
    'description': 'YYYY-MM-DD, defaults to today in the device timezone.',
  };
  static const _textProperty = <String, Object?>{
    'type': 'string',
    'minLength': 1,
    'maxLength': 20000,
    'description': 'The memory itself. One free-form field; newlines are kept.',
  };
  static const _tagsProperty = <String, Object?>{
    'type': 'array',
    'maxItems': 50,
    'items': {'type': 'string'},
    'description': 'Replaces the entry’s tags when sent.',
  };

  @override
  List<Map<String, Object?>> tools() => [
    mcpToolDefinition(
      'journal.list',
      'Dated memories in an inclusive range, newest first. Defaults to the last 30 days. '
          'Supports a text query and one tag.',
      {
        'start': {'type': 'string', 'description': 'First day, YYYY-MM-DD.'},
        'end': {'type': 'string', 'description': 'Last day, YYYY-MM-DD.'},
        'tagId': {'type': 'string', 'maxLength': 128},
        'query': {'type': 'string', 'maxLength': 500},
        ...mcpPaginationProperties,
      },
      idempotent: true,
    ),
    mcpToolDefinition(
      'journal.get',
      'Read one memory by id.',
      {'entryId': _idProperty},
      required: ['entryId'],
      idempotent: true,
    ),
    mcpToolDefinition(
      'journal.on_this_day',
      'Memories from the same month and day in earlier years, newest first.',
      {
        'date': _dateProperty,
        'limit': {'type': 'integer', 'minimum': 1, 'maximum': 50, 'default': 5},
      },
      idempotent: true,
    ),
    mcpToolDefinition(
      'journal.random',
      'One random memory, useful as a conversation prompt.',
      const {},
      idempotent: true,
    ),
    mcpToolDefinition(
      'journal.stats',
      'Memory counts, active days, photo counts and topic frequencies for an inclusive range. '
          'Defaults to the current year. Weekdays are Monday-first; months are January-first.',
      {
        'start': {'type': 'string', 'description': 'First day, YYYY-MM-DD. Defaults to January 1.'},
        'end': {'type': 'string', 'description': 'Last day, YYYY-MM-DD. Defaults to today.'},
      },
      idempotent: true,
    ),
    mcpToolDefinition(
      'journal.create',
      'Create a dated memory. The date is a calendar day, not a timestamp.',
      {'date': _dateProperty, 'text': _textProperty, 'tagIds': _tagsProperty},
      required: ['text'],
      write: true,
    ),
    mcpToolDefinition(
      'journal.update',
      'Patch a memory. tagIds replaces the tag set when present.',
      {
        'entryId': _idProperty,
        'date': {'type': 'string', 'description': 'YYYY-MM-DD.'},
        'text': _textProperty,
        'tagIds': _tagsProperty,
      },
      required: ['entryId'],
      write: true,
    ),
    mcpToolDefinition(
      'journal.delete',
      'Soft-delete a memory.',
      {'entryId': _idProperty},
      required: ['entryId'],
      write: true,
      destructive: true,
    ),
  ];

  @override
  Map<String, McpToolHandler> handlers() => {
    'journal.list': _list,
    'journal.get': _get,
    'journal.on_this_day': _onThisDay,
    'journal.random': _random,
    'journal.stats': _stats,
    'journal.create': _create,
    'journal.update': _update,
    'journal.delete': _delete,
  };

  Future<Map<String, Object?>> _list(McpToolContext context, Map<String, Object?> arguments) async {
    final today = context.today;
    final start = arguments.containsKey('start')
        ? McpArguments.date(arguments, 'start')
        : (arguments.containsKey('end')
              ? McpArguments.date(arguments, 'end').addDays(-30)
              : today.addDays(-30));
    final end = arguments.containsKey('end') ? McpArguments.date(arguments, 'end') : today;
    if (end.isBefore(start)) throw const McpException.invalidParams('Invalid start/end range');
    final tagId = arguments.containsKey('tagId')
        ? McpArguments.string(arguments, 'tagId', maxLength: 128)
        : null;
    final query = arguments.containsKey('query')
        ? McpArguments.string(arguments, 'query', optional: true, maxLength: 500)
        : null;
    final entries = await context.repository.readJournalEntries(
      start: start,
      end: end,
      tagIds: tagId == null ? null : {tagId},
      query: query,
    );
    final page = McpPagination.page(
      entries,
      arguments,
      fingerprint: McpPagination.fingerprint('journal.list', arguments),
    );
    return {
      'start': start.iso,
      'end': end.iso,
      'entries': [for (final entry in page.items) _entryJson(entry)],
      'total': entries.length,
      'nextCursor': page.nextCursor,
    };
  }

  Future<Map<String, Object?>> _get(McpToolContext context, Map<String, Object?> arguments) async {
    final id = McpArguments.string(arguments, 'entryId', maxLength: 128);
    final entry = await _requireEntry(context, id);
    return {'entry': _entryJson(entry)};
  }

  Future<Map<String, Object?>> _onThisDay(McpToolContext context, Map<String, Object?> arguments) async {
    final date = arguments.containsKey('date') ? McpArguments.date(arguments, 'date') : context.today;
    final limit = McpArguments.integer(arguments, 'limit', fallback: 5, min: 1, max: 50);
    final entries = await context.repository.readJournalOnThisDay(date, limit: limit);
    return {
      'date': date.iso,
      'entries': [for (final entry in entries) _entryJson(entry)],
    };
  }

  Future<Map<String, Object?>> _random(McpToolContext context, Map<String, Object?> arguments) async {
    final entry = await context.repository.readRandomJournalEntry();
    return {'entry': entry == null ? null : _entryJson(entry)};
  }

  Future<Map<String, Object?>> _stats(McpToolContext context, Map<String, Object?> arguments) async {
    final today = context.today;
    final start = arguments.containsKey('start')
        ? McpArguments.date(arguments, 'start')
        : LocalDate(today.year, 1, 1);
    final end = arguments.containsKey('end') ? McpArguments.date(arguments, 'end') : today;
    if (end.isBefore(start)) throw const McpException.invalidParams('Invalid start/end range');
    final entries = await context.repository.readJournalEntries(start: start, end: end);
    final tags = await context.repository.watchTags().first;
    final tagsById = {for (final tag in tags) tag.id: tag};
    final stats = computeJournalStats(entries);
    return {
      'start': start.iso,
      'end': end.iso,
      'entries': stats.entryCount,
      'activeDays': stats.activeDays,
      'photos': stats.photoCount,
      'firstDate': stats.firstDate?.iso,
      'lastDate': stats.lastDate?.iso,
      'tags': [
        for (final tag in stats.tags)
          {
            'id': tag.tagId,
            'name': tagsById[tag.tagId]?.name ?? tag.tagId,
            'count': tag.count,
            'withPhotos': tag.photoEntries,
          },
      ],
      'byWeekday': [
        for (var index = 0; index < 7; index++) {'weekday': index + 1, 'count': stats.weekdayCounts[index]},
      ],
      'byMonth': [
        for (var index = 0; index < 12; index++) {'month': index + 1, 'count': stats.monthCounts[index]},
      ],
    };
  }

  Future<Map<String, Object?>> _create(McpToolContext context, Map<String, Object?> arguments) async {
    final now = context.clock().toUtc();
    final entry = JournalEntry(
      id: const Uuid().v4(),
      date: arguments.containsKey('date') ? McpArguments.date(arguments, 'date') : context.today,
      text: McpArguments.string(arguments, 'text', maxLength: 20000),
      tagIds: McpArguments.stringSet(arguments, 'tagIds', optional: true),
      createdAt: now,
      updatedAt: now,
    );
    return context.write(() async {
      await _save(context, entry);
      return {'entry': _entryJson(await _requireEntry(context, entry.id))};
    });
  }

  Future<Map<String, Object?>> _update(McpToolContext context, Map<String, Object?> arguments) async {
    final id = McpArguments.string(arguments, 'entryId', maxLength: 128);
    final existing = await _requireEntry(context, id);
    final text = arguments.containsKey('text')
        ? McpArguments.string(arguments, 'text', maxLength: 20000)
        : existing.text;
    final tagIds = arguments.containsKey('tagIds')
        ? McpArguments.stringSet(arguments, 'tagIds')
        : existing.tagIds;
    final entry = existing.copyWith(
      date: arguments.containsKey('date') ? McpArguments.date(arguments, 'date') : existing.date,
      text: text,
      tagIds: tagIds,
      updatedAt: context.clock().toUtc(),
    );
    return context.write(() async {
      await _save(
        context,
        entry,
        removedTagIds: arguments.containsKey('tagIds') ? existing.tagIds.difference(tagIds) : null,
      );
      return {'updated': true, 'entry': _entryJson(await _requireEntry(context, id))};
    });
  }

  Future<Map<String, Object?>> _delete(McpToolContext context, Map<String, Object?> arguments) async {
    final id = McpArguments.string(arguments, 'entryId', maxLength: 128);
    await _requireEntry(context, id);
    return context.write(() async {
      await context.repository.deleteJournalEntry(id);
      return {'deleted': true, 'entryId': id};
    });
  }

  Future<void> _save(McpToolContext context, JournalEntry entry, {Set<String>? removedTagIds}) async {
    try {
      await context.repository.saveJournalEntry(entry, removedTagIds: removedTagIds);
    } on ArgumentError catch (error) {
      throw McpException.invalidParams('${error.message}');
    }
  }

  Future<JournalEntry> _requireEntry(McpToolContext context, String id) async {
    final entry = await context.repository.readJournalEntry(id);
    if (entry == null || entry.deletedAt != null) {
      throw const McpException.invalidParams('Journal entry not found');
    }
    return entry;
  }

  Map<String, Object?> _entryJson(JournalEntry entry) => {
    'id': entry.id,
    'date': entry.date.iso,
    'text': entry.text,
    'tagIds': entry.tagIds.toList()..sort(),
    'photoCount': entry.imagePaths.length,
    'createdAt': entry.createdAt.toUtc().toIso8601String(),
    'updatedAt': entry.updatedAt.toUtc().toIso8601String(),
  };
}

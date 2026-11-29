import 'package:sundial_core/sundial_core.dart';
import 'package:uuid/uuid.dart';

import 'mcp_errors.dart';
import 'mcp_tool_context.dart';
import 'mcp_tool_schema.dart';
import 'mcp_validation.dart';

/// Organization and habit tools backed by the same repository as the UI.
class McpOrganizationTools implements McpToolModule {
  const McpOrganizationTools();

  static const _idDescription = 'Existing row id. Omit to create a row with a new UUID.';
  static const _personalSpaceId = 'personal';
  static const _spaceProperty = <String, Object?>{
    'type': 'string',
    'description': 'Space id. Required when creating a row.',
  };
  static const _nameProperty = <String, Object?>{
    'type': 'string',
    'minLength': 1,
    'maxLength': 200,
    'description': 'Display name. Required when creating a row.',
  };
  static const _descriptionProperty = <String, Object?>{'type': 'string', 'maxLength': 5000};
  static const _colorProperty = <String, Object?>{
    'type': 'integer',
    'minimum': 0,
    'maximum': 0xFFFFFFFF,
    'description': 'ARGB color integer.',
  };
  static const _iconProperty = <String, Object?>{'type': 'string', 'minLength': 1, 'maxLength': 100};
  static const _positionProperty = <String, Object?>{'type': 'integer', 'minimum': 0};
  static const _nullableContextProperty = <String, Object?>{
    'type': ['string', 'null'],
    'description': 'Context id in the same space, or null for no context.',
  };
  static const _personalSpaceProperty = <String, Object?>{
    'type': 'string',
    'enum': ['personal'],
    'default': 'personal',
    'description': 'Habits live only in the Personal space.',
  };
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
      'spaces.list',
      'Spaces with path-free context and project summaries. Cursor and limit page the spaces; '
          'use contexts.list and projects.list to page those collections.',
      _withPagination(),
      idempotent: true,
    ),
    mcpToolDefinition(
      'contexts.list',
      'Jobs, homes or people/groups, optionally filtered to one space. Local image paths are never returned.',
      _withPagination({'spaceId': _spaceProperty}),
      idempotent: true,
    ),
    mcpToolDefinition(
      'contexts.save',
      'Create a context or patch an existing one. Its space is immutable; local image fields are preserved.',
      {
        'contextId': {'type': 'string', 'maxLength': 128, 'description': _idDescription},
        ..._contextFields,
      },
      write: true,
    ),
    mcpToolDefinition(
      'contexts.delete',
      'Soft-delete a context. The repository detaches dependent planner rows.',
      {
        'contextId': {'type': 'string', 'minLength': 1, 'maxLength': 128},
      },
      required: ['contextId'],
      write: true,
      destructive: true,
    ),
    mcpToolDefinition(
      'projects.list',
      'Projects, optionally filtered by space or context. Local image paths are never returned.',
      _withPagination({
        'spaceId': _spaceProperty,
        'contextId': {
          'type': ['string', 'null'],
          'description': 'Filter to one context, or null for projects without a context.',
        },
      }),
      idempotent: true,
    ),
    mcpToolDefinition(
      'projects.save',
      'Create a project or patch an existing one. A context must belong to the same space.',
      {
        'projectId': {'type': 'string', 'maxLength': 128, 'description': _idDescription},
        ..._contextFields,
        'contextId': _nullableContextProperty,
      },
      write: true,
    ),
    mcpToolDefinition(
      'projects.delete',
      'Soft-delete a project and detach it from writable entries.',
      {
        'projectId': {'type': 'string', 'minLength': 1, 'maxLength': 128},
      },
      required: ['projectId'],
      write: true,
      destructive: true,
    ),
    mcpToolDefinition(
      'tags.list',
      'All tags, or the global and matching tags usable in one space.',
      _withPagination({'spaceId': _spaceProperty}),
      idempotent: true,
    ),
    mcpToolDefinition(
      'tags.save',
      'Create a tag or patch an existing one. A null spaceId means global. '
          'Scoping a linked tag cannot leave it attached to entries in another space.',
      {
        'tagId': {'type': 'string', 'maxLength': 128, 'description': _idDescription},
        'spaceId': {
          'type': ['string', 'null'],
          'description': 'Space id, or null for a global tag.',
        },
        'name': _nameProperty,
        'color': _colorProperty,
        'icon': _iconProperty,
        'position': _positionProperty,
      },
      write: true,
    ),
    mcpToolDefinition(
      'tags.delete',
      'Soft-delete a tag and detach it from every entry.',
      {
        'tagId': {'type': 'string', 'minLength': 1, 'maxLength': 128},
      },
      required: ['tagId'],
      write: true,
      destructive: true,
    ),
    mcpToolDefinition(
      'habits.list',
      'Personal habits with current-period progress, streaks and today\'s check-in counts.',
      _withPagination({
        'spaceId': _personalSpaceProperty,
        'contextId': {'type': 'string', 'maxLength': 128},
        'includeArchived': {'type': 'boolean', 'default': true},
      }),
      idempotent: true,
    ),
    mcpToolDefinition(
      'habits.history',
      'Dated check-in counts for an inclusive range spanning at most 366 days.',
      {
        'habitId': {'type': 'string', 'minLength': 1, 'maxLength': 128},
        'start': {'type': 'string', 'description': 'YYYY-MM-DD'},
        'end': {'type': 'string', 'description': 'YYYY-MM-DD'},
      },
      required: ['habitId', 'start', 'end'],
      idempotent: true,
    ),
    mcpToolDefinition(
      'habits.save',
      'Create or patch a Personal habit. Weekly targets are 1..7 and cannot exceed active weekdays; '
          'monthly targets are 1..31.',
      {
        'habitId': {'type': 'string', 'maxLength': 128, 'description': _idDescription},
        'spaceId': _personalSpaceProperty,
        'contextId': _nullableContextProperty,
        'name': _nameProperty,
        'description': _descriptionProperty,
        'color': _colorProperty,
        'icon': _iconProperty,
        'targetCount': {'type': 'integer', 'minimum': 1, 'maximum': 31},
        'targetPeriod': {
          'type': 'string',
          'enum': ['week', 'month'],
        },
        'weekdays': {
          'type': 'array',
          'minItems': 1,
          'maxItems': 7,
          'uniqueItems': true,
          'items': {'type': 'integer', 'minimum': 1, 'maximum': 7},
          'description': 'ISO weekdays, Monday=1 through Sunday=7.',
        },
        'position': _positionProperty,
        'archived': {'type': 'boolean'},
      },
      write: true,
    ),
    mcpToolDefinition(
      'habits.delete',
      'Soft-delete a Personal habit.',
      {
        'habitId': {'type': 'string', 'minLength': 1, 'maxLength': 128},
      },
      required: ['habitId'],
      write: true,
      destructive: true,
    ),
    mcpToolDefinition(
      'habits.check',
      'Set, clear or adjust one scheduled, non-future check-in. Provide exactly one of completed, count or delta. '
          'Weekly counts are 0..1; monthly counts are 0..31.',
      {
        'habitId': {'type': 'string', 'minLength': 1, 'maxLength': 128},
        'date': {'type': 'string', 'description': 'YYYY-MM-DD, defaults to today in the device timezone.'},
        'completed': {'type': 'boolean'},
        'count': {'type': 'integer', 'minimum': 0, 'maximum': 31},
        'delta': {'type': 'integer'},
      },
      required: ['habitId'],
      write: true,
    ),
  ];

  static const _contextFields = <String, Object?>{
    'spaceId': _spaceProperty,
    'name': _nameProperty,
    'description': _descriptionProperty,
    'color': _colorProperty,
    'icon': _iconProperty,
    'position': _positionProperty,
  };

  static Map<String, Object?> _withPagination([Map<String, Object?> properties = const {}]) => {
    ...properties,
    ..._paginationProperties,
  };

  @override
  Map<String, McpToolHandler> handlers() => {
    'spaces.list': _listSpaces,
    'contexts.list': _listContexts,
    'contexts.save': _saveContext,
    'contexts.delete': _deleteContext,
    'projects.list': _listProjects,
    'projects.save': _saveProject,
    'projects.delete': _deleteProject,
    'tags.list': _listTags,
    'tags.save': _saveTag,
    'tags.delete': _deleteTag,
    'habits.list': _listHabits,
    'habits.history': _habitHistory,
    'habits.save': _saveHabit,
    'habits.delete': _deleteHabit,
    'habits.check': _checkHabit,
  };

  Future<Map<String, Object?>> _listSpaces(McpToolContext context, Map<String, Object?> arguments) async {
    final spaces = await context.repository.watchSpaces().first;
    final contexts = await context.repository.watchContexts().first;
    final projects = await context.repository.watchProjects().first;
    final page = McpPagination.page(
      spaces,
      arguments,
      fingerprint: McpPagination.fingerprint('spaces.list', arguments),
    );
    return {
      'spaces': [for (final space in page.items) _spaceJson(space)],
      'contexts': [for (final item in contexts) _contextJson(item)],
      'projects': [for (final project in projects) _projectJson(project)],
      'nextCursor': page.nextCursor,
    };
  }

  Future<Map<String, Object?>> _listContexts(McpToolContext context, Map<String, Object?> arguments) async {
    final spaceId = _optionalString(arguments, 'spaceId', maxLength: 128);
    if (spaceId != null) await _requireSpace(context, spaceId);
    final contexts = await context.repository.watchContexts(spaceId: spaceId).first;
    final page = McpPagination.page(
      contexts,
      arguments,
      fingerprint: McpPagination.fingerprint('contexts.list', arguments),
    );
    return {
      'contexts': [for (final item in page.items) _contextJson(item)],
      'nextCursor': page.nextCursor,
    };
  }

  Future<Map<String, Object?>> _saveContext(McpToolContext context, Map<String, Object?> arguments) async {
    final id = _optionalString(arguments, 'contextId', maxLength: 128);
    final existing = id == null ? null : await _findContext(context, id);
    final spaceId = arguments.containsKey('spaceId')
        ? McpArguments.string(arguments, 'spaceId', maxLength: 128)
        : existing?.spaceId;
    if (spaceId == null) throw const McpException.invalidParams('spaceId is required for a new context');
    await _requireSpace(context, spaceId);
    if (existing != null && existing.spaceId != spaceId) {
      throw const McpException.invalidParams('A context cannot move between spaces');
    }
    final name = arguments.containsKey('name')
        ? McpArguments.string(arguments, 'name', maxLength: 200)
        : existing?.name;
    if (name == null) throw const McpException.invalidParams('name is required for a new context');
    final saved = PlannerContext(
      id: existing?.id ?? const Uuid().v4(),
      spaceId: spaceId,
      name: name,
      description: _optionalText(arguments, 'description', fallback: existing?.description ?? ''),
      colorValue: McpArguments.color(arguments, 'color', fallback: existing?.colorValue ?? 0xFF4A6FA5),
      icon: _optionalName(arguments, 'icon', fallback: existing?.icon ?? 'folder'),
      imagePath: existing?.imagePath,
      position: McpArguments.integer(arguments, 'position', fallback: existing?.position ?? 0, min: 0),
      deletedAt: existing?.deletedAt,
    );
    return context.write(() async {
      await context.repository.saveContext(saved);
      return _contextJson(await _findContext(context, saved.id));
    });
  }

  Future<Map<String, Object?>> _deleteContext(McpToolContext context, Map<String, Object?> arguments) async {
    final id = McpArguments.string(arguments, 'contextId', maxLength: 128);
    await _findContext(context, id);
    return context.write(() async {
      await context.repository.deleteContext(id);
      return {'deleted': true, 'contextId': id};
    });
  }

  Future<Map<String, Object?>> _listProjects(McpToolContext context, Map<String, Object?> arguments) async {
    final spaceId = _optionalString(arguments, 'spaceId', maxLength: 128);
    final hasContextFilter = arguments.containsKey('contextId');
    final contextId = _optionalNullableId(arguments, 'contextId');
    if (spaceId != null) await _requireSpace(context, spaceId);
    if (contextId != null) {
      final owner = await _findContext(context, contextId);
      if (spaceId != null && owner.spaceId != spaceId) {
        throw const McpException.invalidParams('contextId does not belong to spaceId');
      }
    }
    final projects = await context.repository.watchProjects(spaceId: spaceId).first;
    final items = hasContextFilter
        ? projects.where((project) => project.contextId == contextId).toList()
        : projects;
    final page = McpPagination.page(
      items,
      arguments,
      fingerprint: McpPagination.fingerprint('projects.list', arguments),
    );
    return {
      'projects': [for (final project in page.items) _projectJson(project)],
      'nextCursor': page.nextCursor,
    };
  }

  Future<Map<String, Object?>> _saveProject(McpToolContext context, Map<String, Object?> arguments) async {
    final id = _optionalString(arguments, 'projectId', maxLength: 128);
    final existing = id == null ? null : await _findProject(context, id);
    final spaceId = arguments.containsKey('spaceId')
        ? McpArguments.string(arguments, 'spaceId', maxLength: 128)
        : existing?.spaceId;
    if (spaceId == null) throw const McpException.invalidParams('spaceId is required for a new project');
    await _requireSpace(context, spaceId);
    final contextId = arguments.containsKey('contextId')
        ? _optionalNullableId(arguments, 'contextId')
        : existing?.contextId;
    if (contextId != null) {
      final owner = await _findContext(context, contextId);
      if (owner.spaceId != spaceId) {
        throw const McpException.invalidParams('contextId does not belong to spaceId');
      }
    }
    final name = arguments.containsKey('name')
        ? McpArguments.string(arguments, 'name', maxLength: 200)
        : existing?.name;
    if (name == null) throw const McpException.invalidParams('name is required for a new project');
    final saved = Project(
      id: existing?.id ?? const Uuid().v4(),
      spaceId: spaceId,
      contextId: contextId,
      name: name,
      description: _optionalText(arguments, 'description', fallback: existing?.description ?? ''),
      colorValue: McpArguments.color(arguments, 'color', fallback: existing?.colorValue ?? 0xFF2F7ED8),
      icon: _optionalName(arguments, 'icon', fallback: existing?.icon ?? 'folder'),
      imagePath: existing?.imagePath,
      position: McpArguments.integer(arguments, 'position', fallback: existing?.position ?? 0, min: 0),
      deletedAt: existing?.deletedAt,
    );
    return context.write(() async {
      await context.repository.saveProject(saved);
      return _projectJson(await _findProject(context, saved.id));
    });
  }

  Future<Map<String, Object?>> _deleteProject(McpToolContext context, Map<String, Object?> arguments) async {
    final id = McpArguments.string(arguments, 'projectId', maxLength: 128);
    await _findProject(context, id);
    return context.write(() async {
      await context.repository.deleteProject(id);
      return {'deleted': true, 'projectId': id};
    });
  }

  Future<Map<String, Object?>> _listTags(McpToolContext context, Map<String, Object?> arguments) async {
    final spaceId = _optionalString(arguments, 'spaceId', maxLength: 128);
    if (spaceId != null) await _requireSpace(context, spaceId);
    final tags = await context.repository.watchTags().first;
    final items = spaceId == null ? tags : tags.where((tag) => tag.appliesTo(spaceId)).toList();
    final page = McpPagination.page(
      items,
      arguments,
      fingerprint: McpPagination.fingerprint('tags.list', arguments),
    );
    return {
      'tags': [for (final tag in page.items) _tagJson(tag)],
      'nextCursor': page.nextCursor,
    };
  }

  Future<Map<String, Object?>> _saveTag(McpToolContext context, Map<String, Object?> arguments) async {
    final id = _optionalString(arguments, 'tagId', maxLength: 128);
    final existing = id == null ? null : await _findTag(context, id);
    final spaceId = arguments.containsKey('spaceId')
        ? _optionalNullableId(arguments, 'spaceId')
        : existing?.spaceId;
    if (spaceId != null) await _requireSpace(context, spaceId);
    if (existing != null && existing.spaceId != spaceId && spaceId != null) {
      await _requireCompatibleTagLinks(context, existing, spaceId);
    }
    final name = arguments.containsKey('name')
        ? McpArguments.string(arguments, 'name', maxLength: 200)
        : existing?.name;
    if (name == null) throw const McpException.invalidParams('name is required for a new tag');
    final saved = Tag(
      id: existing?.id ?? const Uuid().v4(),
      spaceId: spaceId,
      name: name,
      colorValue: McpArguments.color(arguments, 'color', fallback: existing?.colorValue ?? 0xFFB07D5C),
      icon: _optionalName(arguments, 'icon', fallback: existing?.icon ?? 'folder'),
      position: McpArguments.integer(arguments, 'position', fallback: existing?.position ?? 0, min: 0),
    );
    return context.write(() async {
      await context.repository.saveTag(saved);
      return _tagJson(await _findTag(context, saved.id));
    });
  }

  Future<Map<String, Object?>> _deleteTag(McpToolContext context, Map<String, Object?> arguments) async {
    final id = McpArguments.string(arguments, 'tagId', maxLength: 128);
    await _findTag(context, id);
    return context.write(() async {
      await context.repository.deleteTag(id);
      return {'deleted': true, 'tagId': id};
    });
  }

  Future<Map<String, Object?>> _listHabits(McpToolContext context, Map<String, Object?> arguments) async {
    final spaceId = _optionalString(arguments, 'spaceId', maxLength: 128);
    final contextId = _optionalString(arguments, 'contextId', maxLength: 128);
    final includeArchived = McpArguments.boolean(arguments, 'includeArchived', fallback: true);
    if (spaceId != null) {
      if (spaceId != _personalSpaceId) {
        throw const McpException.invalidParams('Habits belong to the Personal space');
      }
      await _requireSpace(context, spaceId);
    }
    if (contextId != null) {
      final owner = await _findContext(context, contextId);
      if (owner.spaceId != _personalSpaceId) {
        throw const McpException.invalidParams('Habit contextId must belong to Personal');
      }
    }
    final habits = await context.repository
        .watchHabits(spaceId: _personalSpaceId, contextId: contextId)
        .first;
    final completions = await context.repository.watchHabitCompletions().first;
    final items = includeArchived ? habits : habits.where((habit) => !habit.archived).toList();
    final page = McpPagination.page(
      items,
      arguments,
      fingerprint: McpPagination.fingerprint('habits.list', arguments),
    );
    final today = context.today;
    final weekStart = context.settings().weekStart;
    return {
      'today': today.iso,
      'habits': [
        for (final habit in page.items)
          _habitJson(habit, completions[habit.id] ?? const {}, today, weekStart),
      ],
      'nextCursor': page.nextCursor,
    };
  }

  Future<Map<String, Object?>> _habitHistory(McpToolContext context, Map<String, Object?> arguments) async {
    final habit = await _findPersonalHabit(
      context,
      McpArguments.string(arguments, 'habitId', maxLength: 128),
    );
    final start = McpArguments.date(arguments, 'start');
    final end = McpArguments.date(arguments, 'end');
    if (end.isBefore(start) || end.differenceInDays(start) > 365) {
      throw const McpException.invalidParams('Invalid start/end range; maximum span is 366 days');
    }
    final completions = await context.repository.watchHabitCompletions(habitId: habit.id).first;
    final counts = completions[habit.id] ?? const <LocalDate, int>{};
    final history = <Map<String, Object?>>[];
    var total = 0;
    for (var date = start; !date.isAfter(end); date = date.addDays(1)) {
      final count = counts[date] ?? 0;
      total += count;
      history.add({
        'date': date.iso,
        'count': count,
        'completed': count > 0,
        'scheduled': habit.isScheduled(date),
      });
    }
    return {
      'habitId': habit.id,
      'start': start.iso,
      'end': end.iso,
      'history': history,
      'totalCheckIns': total,
    };
  }

  Future<Map<String, Object?>> _saveHabit(McpToolContext context, Map<String, Object?> arguments) async {
    final id = _optionalString(arguments, 'habitId', maxLength: 128);
    final existing = id == null ? null : await _findHabit(context, id);
    final spaceId = arguments.containsKey('spaceId')
        ? McpArguments.string(arguments, 'spaceId', maxLength: 128)
        : existing?.spaceId ?? _personalSpaceId;
    if (spaceId != _personalSpaceId) {
      throw const McpException.invalidParams('Habits belong to the Personal space');
    }
    await _requireSpace(context, spaceId);
    final contextId = arguments.containsKey('contextId')
        ? _optionalNullableId(arguments, 'contextId')
        : existing?.contextId;
    if (contextId != null) {
      final owner = await _findContext(context, contextId);
      if (owner.spaceId != spaceId) {
        throw const McpException.invalidParams('Habit contextId must belong to Personal');
      }
    }
    final name = arguments.containsKey('name')
        ? McpArguments.string(arguments, 'name', maxLength: 200)
        : existing?.name;
    if (name == null) throw const McpException.invalidParams('name is required for a new habit');
    final period = arguments.containsKey('targetPeriod')
        ? McpArguments.enumValue(arguments, 'targetPeriod', HabitTargetPeriod.values)
        : existing?.targetPeriod ?? HabitTargetPeriod.week;
    final weekdays = arguments.containsKey('weekdays')
        ? _weekdays(arguments)
        : existing?.weekdays ?? const {1, 2, 3, 4, 5, 6, 7};
    final targetCount = McpArguments.integer(
      arguments,
      'targetCount',
      fallback: existing?.targetCount ?? (period == HabitTargetPeriod.week ? weekdays.length : 7),
      min: 1,
      max: 31,
    );
    if (period == HabitTargetPeriod.week && targetCount > weekdays.length) {
      throw const McpException.invalidParams(
        'Weekly targetCount cannot exceed the number of active weekdays',
      );
    }
    final saved = Habit(
      id: existing?.id ?? const Uuid().v4(),
      spaceId: spaceId,
      contextId: contextId,
      name: name,
      description: _optionalText(arguments, 'description', fallback: existing?.description ?? ''),
      colorValue: McpArguments.color(arguments, 'color', fallback: existing?.colorValue ?? 0xFF4A6FA5),
      icon: _optionalName(arguments, 'icon', fallback: existing?.icon ?? 'star'),
      targetCount: targetCount,
      targetPeriod: period,
      weekdays: weekdays,
      position: McpArguments.integer(arguments, 'position', fallback: existing?.position ?? 0, min: 0),
      archived: McpArguments.boolean(arguments, 'archived', fallback: existing?.archived ?? false),
      createdAt: existing?.createdAt,
      deletedAt: existing?.deletedAt,
    );
    return context.write(() async {
      await context.repository.saveHabit(saved);
      final persisted = await _findHabit(context, saved.id);
      final completions = await context.repository.watchHabitCompletions(habitId: saved.id).first;
      return _habitJson(
        persisted,
        completions[saved.id] ?? const {},
        context.today,
        context.settings().weekStart,
      );
    });
  }

  Future<Map<String, Object?>> _deleteHabit(McpToolContext context, Map<String, Object?> arguments) async {
    final id = McpArguments.string(arguments, 'habitId', maxLength: 128);
    await _findPersonalHabit(context, id);
    return context.write(() async {
      await context.repository.deleteHabit(id);
      return {'deleted': true, 'habitId': id};
    });
  }

  Future<Map<String, Object?>> _checkHabit(McpToolContext context, Map<String, Object?> arguments) async {
    final habit = await _findPersonalHabit(
      context,
      McpArguments.string(arguments, 'habitId', maxLength: 128),
    );
    final today = context.today;
    final date = McpArguments.date(arguments, 'date', fallback: today);
    if (date.isAfter(today)) throw const McpException.invalidParams('Cannot check in a future date');
    if (!habit.isScheduled(date)) {
      throw const McpException.invalidParams('Cannot check in an unscheduled date');
    }
    final modes = ['completed', 'count', 'delta'].where(arguments.containsKey).length;
    if (modes != 1) {
      throw const McpException.invalidParams('Provide exactly one of completed, count or delta');
    }
    final completions = await context.repository.watchHabitCompletions(habitId: habit.id).first;
    final current = completions[habit.id]?[date] ?? 0;
    final int next;
    if (arguments.containsKey('completed')) {
      next = McpArguments.boolean(arguments, 'completed') ? (current > 0 ? current : 1) : 0;
    } else if (arguments.containsKey('count')) {
      next = McpArguments.integer(arguments, 'count', min: 0, max: 31);
    } else {
      next = current + McpArguments.integer(arguments, 'delta');
    }
    final maximum = habit.isWeekly ? 1 : 31;
    if (next < 0 || next > maximum) {
      throw McpException.invalidParams('Check-in count must be between 0 and $maximum');
    }
    return context.write(() async {
      if (arguments.containsKey('delta')) {
        await context.repository.adjustHabitCompletion(habit.id, date, next - current);
      } else {
        await context.repository.setHabitCompletionCount(habit.id, date, next);
      }
      final persisted = await context.repository.watchHabitCompletions(habitId: habit.id).first;
      final count = persisted[habit.id]?[date] ?? 0;
      return {'habitId': habit.id, 'date': date.iso, 'completed': count > 0, 'count': count};
    });
  }

  Future<void> _requireSpace(McpToolContext context, String id) async {
    final spaces = await context.repository.watchSpaces().first;
    if (!spaces.any((space) => space.id == id)) {
      throw McpException.invalidParams('Unknown spaceId: $id');
    }
  }

  Future<PlannerContext> _findContext(McpToolContext context, String id) async {
    final contexts = await context.repository.watchContexts().first;
    for (final item in contexts) {
      if (item.id == id) return item;
    }
    throw McpException.invalidParams('Unknown contextId: $id');
  }

  Future<Project> _findProject(McpToolContext context, String id) async {
    final projects = await context.repository.watchProjects().first;
    for (final project in projects) {
      if (project.id == id) return project;
    }
    throw McpException.invalidParams('Unknown projectId: $id');
  }

  Future<Tag> _findTag(McpToolContext context, String id) async {
    final tags = await context.repository.watchTags().first;
    for (final tag in tags) {
      if (tag.id == id) return tag;
    }
    throw McpException.invalidParams('Unknown tagId: $id');
  }

  Future<Habit> _findHabit(McpToolContext context, String id) async {
    final habits = await context.repository.watchHabits().first;
    for (final habit in habits) {
      if (habit.id == id) return habit;
    }
    throw McpException.invalidParams('Unknown habitId: $id');
  }

  Future<Habit> _findPersonalHabit(McpToolContext context, String id) async {
    final habit = await _findHabit(context, id);
    if (habit.spaceId != _personalSpaceId) {
      throw const McpException.invalidParams('Habits belong to the Personal space');
    }
    return habit;
  }

  Future<void> _requireCompatibleTagLinks(McpToolContext context, Tag tag, String spaceId) async {
    // The repository has no all-entries reader. Searching the current tag name
    // returns every entry linked to it; filtering by id also excludes same-name tags.
    final matches = await context.repository.search(tag.name);
    for (final entry in matches.entries) {
      if (entry.tagIds.contains(tag.id) && entry.spaceId != spaceId) {
        throw const McpException.invalidParams('Tag is linked to an entry in another space');
      }
    }
  }

  static String? _optionalString(Map<String, Object?> arguments, String name, {int? maxLength}) {
    if (!arguments.containsKey(name)) return null;
    final value = McpArguments.nullableString(arguments, name, maxLength: maxLength);
    if (value == null) throw McpException.invalidParams('$name must be a string');
    return value;
  }

  static String? _optionalNullableId(Map<String, Object?> arguments, String name) {
    if (!arguments.containsKey(name) || arguments[name] == null) return null;
    return McpArguments.string(arguments, name, maxLength: 128);
  }

  static String _optionalName(Map<String, Object?> arguments, String name, {required String fallback}) =>
      arguments.containsKey(name) ? McpArguments.string(arguments, name, maxLength: 100) : fallback;

  static String _optionalText(Map<String, Object?> arguments, String name, {required String fallback}) {
    if (!arguments.containsKey(name)) return fallback;
    final value = McpArguments.nullableString(arguments, name, maxLength: 5000);
    if (value == null) throw McpException.invalidParams('$name must be a string');
    return value.trim();
  }

  static Set<int> _weekdays(Map<String, Object?> arguments) {
    final values = McpArguments.list(arguments, 'weekdays');
    if (values.isEmpty) throw const McpException.invalidParams('weekdays must not be empty');
    final result = <int>{};
    for (final value in values) {
      if (value is! int || value < 1 || value > 7) {
        throw const McpException.invalidParams('weekdays must contain integers from 1 through 7');
      }
      if (!result.add(value)) {
        throw const McpException.invalidParams('weekdays must not contain duplicates');
      }
    }
    return result;
  }

  static Map<String, Object?> _spaceJson(Space space) => {
    'id': space.id,
    'name': space.name,
    'color': space.colorValue,
    'position': space.position,
  };

  static Map<String, Object?> _contextJson(PlannerContext context) => {
    'id': context.id,
    'spaceId': context.spaceId,
    'name': context.name,
    'description': context.description,
    'color': context.colorValue,
    'icon': context.icon,
    'position': context.position,
  };

  static Map<String, Object?> _projectJson(Project project) => {
    'id': project.id,
    'spaceId': project.spaceId,
    'contextId': project.contextId,
    'name': project.name,
    'description': project.description,
    'color': project.colorValue,
    'icon': project.icon,
    'position': project.position,
  };

  static Map<String, Object?> _tagJson(Tag tag) => {
    'id': tag.id,
    'spaceId': tag.spaceId,
    'name': tag.name,
    'color': tag.colorValue,
    'icon': tag.icon,
    'position': tag.position,
  };

  static Map<String, Object?> _habitJson(
    Habit habit,
    HabitCompletions completions,
    LocalDate today,
    int weekStart,
  ) => {
    'id': habit.id,
    'spaceId': habit.spaceId,
    'contextId': habit.contextId,
    'name': habit.name,
    'description': habit.description,
    'color': habit.colorValue,
    'icon': habit.icon,
    'targetCount': habit.targetCount,
    'targetPeriod': habit.targetPeriod.name,
    if (habit.isWeekly) 'targetPerWeek': habit.targetCount,
    'weekdays': habit.weekdays.toList()..sort(),
    'position': habit.position,
    'progressThisPeriod': habit.progress(completions, today, weekStart: weekStart),
    if (habit.isWeekly) 'progressThisWeek': habit.weekProgress(completions, today, weekStart),
    if (habit.isMonthly) 'progressThisMonth': habit.monthProgress(completions, today),
    'streak': habit.streak(completions, today, weekStart: weekStart),
    'doneToday': habit.countOn(completions, today) > 0,
    'todayCount': habit.countOn(completions, today),
    'archived': habit.archived,
  };
}

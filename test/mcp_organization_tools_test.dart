import 'dart:convert';
import 'dart:ffi';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/features/mcp/mcp_errors.dart';
import 'package:sundial/features/mcp/mcp_organization_tools.dart';
import 'package:sundial/features/mcp/mcp_tool_context.dart';
import 'package:sundial/models/app_settings.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial/services/planner_repository.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:sqlite3/open.dart';

void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
    initializeTimeZones();
  });

  late AppDatabase database;
  late McpOrganizationTools module;
  late McpToolContext toolContext;
  late List<String> afterWriteCalls;
  final now = DateTime.utc(2026, 11, 9, 12);

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    await database.seedDefaults();
    module = const McpOrganizationTools();
    afterWriteCalls = [];
    toolContext = McpToolContext(
      repository: PlannerRepository(database),
      deviceTimeZone: () => 'Europe/Madrid',
      settings: () => const AppSettings(weekStart: DateTime.sunday),
      clock: () => now,
      writesEnabled: () => true,
      afterWrite: () async => afterWriteCalls.add('write'),
    );
  });

  tearDown(() => database.close());

  Future<Map<String, Object?>> call(String name, [Map<String, Object?> arguments = const {}]) =>
      module.handlers()[name]!(toolContext, arguments);

  Matcher invalidParams(String message) => throwsA(
    isA<McpException>()
        .having((error) => error.code, 'code', -32602)
        .having((error) => error.message, 'message', message),
  );

  test('advertises every tool with pagination and write annotations', () {
    final tools = module.tools();
    expect(tools.map((tool) => tool['name']), [
      'spaces.list',
      'contexts.list',
      'contexts.save',
      'contexts.delete',
      'projects.list',
      'projects.save',
      'projects.delete',
      'tags.list',
      'tags.save',
      'tags.delete',
      'habits.list',
      'habits.history',
      'habits.save',
      'habits.delete',
      'habits.check',
    ]);
    for (final name in ['spaces.list', 'contexts.list', 'projects.list', 'tags.list', 'habits.list']) {
      final tool = tools.singleWhere((item) => item['name'] == name);
      final properties = (tool['inputSchema'] as Map)['properties'] as Map;
      expect(properties, contains('limit'));
      expect(properties, contains('cursor'));
      expect(((tool['annotations'] as Map)['readOnlyHint']), isTrue);
      expect(((tool['annotations'] as Map)['idempotentHint']), isTrue);
    }
    for (final name in [
      'contexts.save',
      'contexts.delete',
      'projects.save',
      'projects.delete',
      'tags.save',
      'tags.delete',
      'habits.save',
      'habits.delete',
      'habits.check',
    ]) {
      final tool = tools.singleWhere((item) => item['name'] == name);
      final annotations = tool['annotations'] as Map;
      expect(annotations['readOnlyHint'], isFalse);
      expect(annotations['openWorldHint'], isFalse);
      expect((tool['inputSchema'] as Map)['properties'], contains('idempotencyKey'));
      if (name.endsWith('.delete')) expect(annotations['destructiveHint'], isTrue);
    }
    for (final name in ['habits.list', 'habits.save']) {
      final tool = tools.singleWhere((item) => item['name'] == name);
      final properties = (tool['inputSchema'] as Map)['properties'] as Map;
      expect((properties['spaceId'] as Map)['enum'], ['personal']);
    }
  });

  test('spaces.list includes path-free organization summaries and pages spaces', () async {
    const imagePath = '/private/media/job.png';
    await database.saveContext(
      const PlannerContext(
        id: 'cafe',
        spaceId: 'work',
        name: 'Cafe',
        description: 'Morning job',
        colorValue: 0xFF2F7ED8,
        icon: 'local_cafe',
        imagePath: imagePath,
        position: 4,
      ),
    );
    await database.saveProject(
      const Project(
        id: 'reno',
        spaceId: 'work',
        contextId: 'cafe',
        name: 'Reno',
        colorValue: 0xFF2FA98F,
        imagePath: imagePath,
      ),
    );

    final first = await call('spaces.list', {'limit': 2});
    expect((first['spaces'] as List).map((item) => (item as Map)['id']), ['personal', 'work']);
    expect(((first['contexts'] as List).single as Map)['name'], 'Cafe');
    expect(((first['contexts'] as List).single as Map)['position'], 4);
    expect(((first['projects'] as List).single as Map)['contextId'], 'cafe');
    expect(first['nextCursor'], isNotNull);
    expect(jsonEncode(first), isNot(contains(imagePath)));
    expect(jsonEncode(first), isNot(contains('imagePath')));

    final second = await call('spaces.list', {'limit': 2, 'cursor': first['nextCursor']});
    expect((second['spaces'] as List).map((item) => (item as Map)['id']), ['home']);
    expect(second['nextCursor'], isNull);
  });

  test('contexts CRUD validates ownership and preserves local images', () async {
    await database.saveContext(
      const PlannerContext(
        id: 'cafe',
        spaceId: 'work',
        name: 'Cafe',
        description: 'Keep me',
        colorValue: 0xFF112233,
        icon: 'local_cafe',
        imagePath: '/private/media/cafe.png',
        position: 7,
      ),
    );

    final patched = await call('contexts.save', {'contextId': 'cafe', 'name': 'Cafe updated'});
    expect(patched, {
      'id': 'cafe',
      'spaceId': 'work',
      'name': 'Cafe updated',
      'description': 'Keep me',
      'color': 0xFF112233,
      'icon': 'local_cafe',
      'position': 7,
    });
    expect((await database.watchContexts().first).single.imagePath, '/private/media/cafe.png');
    expect(jsonEncode(patched), isNot(contains('imagePath')));

    final created = await call('contexts.save', {'spaceId': 'home', 'name': 'My home'});
    expect(created['id'], isA<String>());
    expect(created['spaceId'], 'home');
    expect(created['name'], 'My home');
    expect(created['color'], 0xFF4A6FA5);
    expect(created['icon'], 'folder');
    expect(afterWriteCalls, hasLength(2));

    await expectLater(
      call('contexts.save', {'spaceId': 'missing', 'name': 'Bad'}),
      invalidParams('Unknown spaceId: missing'),
    );
    await expectLater(
      call('contexts.save', {'contextId': 'cafe', 'spaceId': 'home'}),
      invalidParams('A context cannot move between spaces'),
    );
    await expectLater(
      call('contexts.save', {'spaceId': 'work'}),
      invalidParams('name is required for a new context'),
    );
    await expectLater(
      call('contexts.save', {'contextId': 'missing', 'name': 'Bad'}),
      invalidParams('Unknown contextId: missing'),
    );

    final filtered = await call('contexts.list', {'spaceId': 'work'});
    expect((filtered['contexts'] as List).map((item) => (item as Map)['id']), ['cafe']);
    await expectLater(
      call('contexts.list', {'spaceId': 'missing'}),
      invalidParams('Unknown spaceId: missing'),
    );

    expect(await call('contexts.delete', {'contextId': 'cafe'}), {'deleted': true, 'contextId': 'cafe'});
    final remainingContexts = await database.watchContexts().first;
    expect(remainingContexts.map((item) => item.id), [created['id']]);
    expect(afterWriteCalls, hasLength(3));
    await expectLater(
      call('contexts.delete', {'contextId': 'cafe'}),
      invalidParams('Unknown contextId: cafe'),
    );
  });

  test('projects CRUD enforces context ownership and patches nullable context', () async {
    await database.saveContext(
      const PlannerContext(id: 'cafe', spaceId: 'work', name: 'Cafe', colorValue: 0xFF112233),
    );
    await database.saveContext(
      const PlannerContext(id: 'home-a', spaceId: 'home', name: 'Home A', colorValue: 0xFF445566),
    );

    final created = await call('projects.save', {
      'spaceId': 'work',
      'contextId': 'cafe',
      'name': 'Reno',
      'description': 'Repairs',
      'color': 0xFF654321,
      'icon': 'build',
      'position': 3,
    });
    final id = created['id'] as String;
    expect(created['name'], 'Reno');
    expect(created['contextId'], 'cafe');
    expect(created['position'], 3);

    final patched = await call('projects.save', {'projectId': id, 'name': 'Reno phase 2'});
    expect(patched['description'], 'Repairs');
    expect(patched['color'], 0xFF654321);
    expect(patched['icon'], 'build');
    expect(patched['contextId'], 'cafe');

    final detached = await call('projects.save', {'projectId': id, 'contextId': null});
    expect(detached['contextId'], isNull);
    await expectLater(
      call('projects.save', {'projectId': id, 'contextId': 'home-a'}),
      invalidParams('contextId does not belong to spaceId'),
    );
    await expectLater(
      call('projects.save', {'spaceId': 'work', 'contextId': 'missing', 'name': 'Bad'}),
      invalidParams('Unknown contextId: missing'),
    );
    await expectLater(
      call('projects.save', {'spaceId': 'missing', 'name': 'Bad'}),
      invalidParams('Unknown spaceId: missing'),
    );
    await expectLater(
      call('projects.list', {'spaceId': 'home', 'contextId': 'cafe'}),
      invalidParams('contextId does not belong to spaceId'),
    );

    expect((await call('projects.list', {'spaceId': 'work'}))['projects'], hasLength(1));
    expect(await call('projects.delete', {'projectId': id}), {'deleted': true, 'projectId': id});
    expect(await database.watchProjects().first, isEmpty);
    expect(afterWriteCalls, hasLength(4));
    await expectLater(
      call('projects.delete', {'projectId': 'missing'}),
      invalidParams('Unknown projectId: missing'),
    );
  });

  test('projects.list treats a null contextId as projects without a context', () async {
    await database.saveContext(
      const PlannerContext(id: 'cafe', spaceId: 'work', name: 'Cafe', colorValue: 0xFF112233),
    );
    await database.saveContext(
      const PlannerContext(id: 'home-a', spaceId: 'home', name: 'Home A', colorValue: 0xFF445566),
    );
    for (final project in const [
      Project(id: 'work-cafe', spaceId: 'work', contextId: 'cafe', name: 'Cafe work', colorValue: 0xFF111111),
      Project(id: 'work-none', spaceId: 'work', name: 'Work ungrouped', colorValue: 0xFF222222),
      Project(id: 'home-none', spaceId: 'home', name: 'Home ungrouped', colorValue: 0xFF333333),
      Project(
        id: 'home-a-project',
        spaceId: 'home',
        contextId: 'home-a',
        name: 'Home A work',
        colorValue: 0xFF444444,
      ),
    ]) {
      await database.saveProject(project);
    }

    List<Object?> ids(Map<String, Object?> result) => [
      for (final item in result['projects'] as List) (item as Map)['id'],
    ];

    expect(ids(await call('projects.list')), hasLength(4));
    expect(
      ids(await call('projects.list', {'contextId': null})),
      unorderedEquals(['work-none', 'home-none']),
    );
    expect(ids(await call('projects.list', {'spaceId': 'work', 'contextId': null})), ['work-none']);
    expect(ids(await call('projects.list', {'spaceId': 'work', 'contextId': 'cafe'})), ['work-cafe']);
    await expectLater(
      call('projects.list', {'contextId': 'missing'}),
      invalidParams('Unknown contextId: missing'),
    );
  });

  test('project images survive MCP patches without leaking paths', () async {
    await database.saveContext(
      const PlannerContext(id: 'home-a', spaceId: 'home', name: 'Home A', colorValue: 0xFF445566),
    );
    await database.saveProject(
      const Project(
        id: 'repairs',
        spaceId: 'home',
        contextId: 'home-a',
        name: 'Repairs',
        colorValue: 0xFF112233,
        imagePath: '/private/media/repairs.png',
      ),
    );

    final listed = await call('projects.list');
    final patched = await call('projects.save', {'projectId': 'repairs', 'description': 'Updated'});
    expect((await database.watchProjects().first).single.imagePath, '/private/media/repairs.png');
    for (final result in [listed, patched]) {
      expect(jsonEncode(result), isNot(contains('/private/media')));
      expect(jsonEncode(result), isNot(contains('imagePath')));
    }
  });

  test('tags CRUD filters usable tags and scopes only compatible links', () async {
    await database.saveTag(const Tag(id: 'work-tag', spaceId: 'work', name: 'Job A', colorValue: 0xFF123456));
    await database.saveTag(const Tag(id: 'global-tag', name: 'Urgent', colorValue: 0xFF654321));
    await database.saveEntry(
      Entry(
        id: 'work-entry',
        spaceId: 'work',
        title: 'Work item',
        date: LocalDate.parse('2026-11-09'),
        allDay: true,
        tagIds: const {'work-tag'},
        createdAt: now,
        updatedAt: now,
      ),
    );

    final workTags = (await call('tags.list', {'spaceId': 'work'}))['tags'] as List;
    expect(workTags.map((item) => (item as Map)['id']), containsAll(['work-tag', 'global-tag']));
    final homeTags = (await call('tags.list', {'spaceId': 'home'}))['tags'] as List;
    final homeTagIds = homeTags.map((item) => (item as Map)['id']);
    expect(homeTagIds, contains('global-tag'));
    expect(homeTagIds, isNot(contains('work-tag')));

    final patched = await call('tags.save', {'tagId': 'work-tag', 'name': 'Job B', 'icon': 'work'});
    expect(patched['name'], 'Job B');
    expect(patched['spaceId'], 'work');
    expect(patched['icon'], 'work');
    final global = await call('tags.save', {'name': 'Ideas', 'spaceId': null});
    expect(global['spaceId'], isNull);
    expect(global['id'], isA<String>());
    await database.saveEntry(
      Entry(
        id: 'home-entry',
        spaceId: 'home',
        title: 'Home item',
        date: LocalDate.parse('2026-11-09'),
        allDay: true,
        tagIds: const {'global-tag'},
        createdAt: now,
        updatedAt: now,
      ),
    );

    await expectLater(
      call('tags.save', {'tagId': 'work-tag', 'spaceId': 'home'}),
      invalidParams('Tag is linked to an entry in another space'),
    );
    await expectLater(
      call('tags.save', {'tagId': 'global-tag', 'spaceId': 'work'}),
      invalidParams('Tag is linked to an entry in another space'),
    );
    await expectLater(
      call('tags.save', {'name': 'Bad', 'spaceId': 'missing'}),
      invalidParams('Unknown spaceId: missing'),
    );
    await expectLater(call('tags.list', {'spaceId': 'missing'}), invalidParams('Unknown spaceId: missing'));
    await expectLater(
      call('tags.save', {'tagId': 'missing', 'name': 'Bad'}),
      invalidParams('Unknown tagId: missing'),
    );
    await expectLater(call('tags.delete', {'tagId': 'missing'}), invalidParams('Unknown tagId: missing'));
    expect(afterWriteCalls, hasLength(2));
  });

  test('tag deletion soft-deletes the row and detaches entry links', () async {
    await database.saveTag(const Tag(id: 'job', spaceId: 'work', name: 'Job', colorValue: 0xFF123456));
    await database.saveEntry(
      Entry(
        id: 'meeting',
        spaceId: 'work',
        title: 'Meeting',
        date: LocalDate.parse('2026-11-09'),
        allDay: true,
        tagIds: const {'job'},
        createdAt: now,
        updatedAt: now,
      ),
    );

    expect(await call('tags.delete', {'tagId': 'job'}), {'deleted': true, 'tagId': 'job'});
    expect((await database.watchTags().first).map((tag) => tag.id), isNot(contains('job')));
    expect((await database.readEntry('meeting'))!.tagIds, isEmpty);
    expect(afterWriteCalls, ['write']);
  });

  test('habit saves patch Personal rows and validate contexts, weekdays and targets', () async {
    await database.saveContext(
      const PlannerContext(id: 'self', spaceId: 'personal', name: 'Self', colorValue: 0xFF112233),
    );
    await database.saveContext(
      const PlannerContext(id: 'cafe', spaceId: 'work', name: 'Cafe', colorValue: 0xFF445566),
    );

    final created = await call('habits.save', {
      'name': 'Walk',
      'contextId': 'self',
      'description': 'After lunch',
      'targetCount': 3,
      'targetPeriod': 'week',
      'weekdays': [1, 3, 5],
      'color': 0xFF00AA00,
      'icon': 'directions_walk',
      'position': 4,
    });
    final id = created['id'] as String;
    expect(created['spaceId'], 'personal');
    expect(created['targetCount'], 3);
    expect(created['weekdays'], [1, 3, 5]);
    expect(created['position'], 4);
    expect(created['progressThisWeek'], 0);

    final patched = await call('habits.save', {
      'habitId': id,
      'name': 'Long walk',
      'targetPeriod': 'month',
      'targetCount': 31,
      'archived': true,
    });
    expect(patched['id'], id);
    expect(patched['name'], 'Long walk');
    expect(patched['description'], 'After lunch');
    expect(patched['contextId'], 'self');
    expect(patched['targetPeriod'], 'month');
    expect(patched['targetCount'], 31);
    expect(patched['weekdays'], [1, 3, 5]);
    expect(patched['archived'], isTrue);
    expect((await call('habits.list'))['habits'], hasLength(1));
    expect((await call('habits.list', {'includeArchived': false}))['habits'], isEmpty);

    await expectLater(
      call('habits.save', {'name': 'Work habit', 'spaceId': 'work'}),
      invalidParams('Habits belong to the Personal space'),
    );
    await expectLater(
      call('habits.save', {'name': 'Wrong context', 'contextId': 'cafe'}),
      invalidParams('Habit contextId must belong to Personal'),
    );
    await expectLater(
      call('habits.save', {'name': 'Missing context', 'contextId': 'missing'}),
      invalidParams('Unknown contextId: missing'),
    );
    await expectLater(
      call('habits.save', {'name': 'Bad period', 'targetPeriod': 'year'}),
      invalidParams('Unknown targetPeriod: year'),
    );
    await expectLater(
      call('habits.save', {
        'name': 'Too many',
        'targetCount': 4,
        'weekdays': [1, 3, 5],
      }),
      invalidParams('Weekly targetCount cannot exceed the number of active weekdays'),
    );
    await expectLater(
      call('habits.save', {'name': 'Monthly overflow', 'targetPeriod': 'month', 'targetCount': 32}),
      invalidParams('targetCount must be at most 31'),
    );
    await expectLater(
      call('habits.save', {'name': 'No days', 'weekdays': []}),
      invalidParams('weekdays must not be empty'),
    );
    await expectLater(
      call('habits.save', {
        'name': 'Bad day',
        'weekdays': [0],
      }),
      invalidParams('weekdays must contain integers from 1 through 7'),
    );
    await expectLater(
      call('habits.save', {
        'name': 'Duplicate day',
        'weekdays': [1, 1],
      }),
      invalidParams('weekdays must not contain duplicates'),
    );
    await expectLater(
      call('habits.save', {'name': 'Missing name', 'habitId': 'missing'}),
      invalidParams('Unknown habitId: missing'),
    );
    await expectLater(
      call('habits.save', {
        'habitId': id,
        'targetPeriod': 'week',
        'weekdays': [1],
      }),
      invalidParams('Weekly targetCount cannot exceed the number of active weekdays'),
    );
    final narrowed = await call('habits.save', {
      'habitId': id,
      'targetPeriod': 'week',
      'targetCount': 1,
      'weekdays': [1],
    });
    expect(narrowed['targetPeriod'], 'week');
    expect(narrowed['targetCount'], 1);
    expect(narrowed['weekdays'], [1]);
    expect(afterWriteCalls, hasLength(3));
  });

  test('habit checks reject future, unscheduled and out-of-range counts', () async {
    await database.saveHabit(
      const Habit(
        id: 'walk',
        spaceId: 'personal',
        name: 'Walk',
        colorValue: 0xFF00AA00,
        targetCount: 3,
        weekdays: {1, 3, 5},
      ),
    );
    await database.saveHabit(
      const Habit(
        id: 'card',
        spaceId: 'personal',
        name: 'Use card',
        colorValue: 0xFF00AA00,
        targetCount: 7,
        targetPeriod: HabitTargetPeriod.month,
        weekdays: {1, 2, 3, 4, 5, 6, 7},
      ),
    );

    expect(await call('habits.check', {'habitId': 'walk', 'completed': true}), {
      'habitId': 'walk',
      'date': '2026-11-09',
      'completed': true,
      'count': 1,
    });
    await expectLater(
      call('habits.check', {'habitId': 'walk', 'delta': 1}),
      invalidParams('Check-in count must be between 0 and 1'),
    );
    expect(await call('habits.check', {'habitId': 'walk', 'delta': -1}), {
      'habitId': 'walk',
      'date': '2026-11-09',
      'completed': false,
      'count': 0,
    });
    expect((await call('habits.check', {'habitId': 'card', 'count': 31}))['count'], 31);
    expect((await call('habits.check', {'habitId': 'card', 'count': 0}))['count'], 0);

    await expectLater(
      call('habits.check', {'habitId': 'walk', 'date': '2026-11-08', 'completed': true}),
      invalidParams('Cannot check in an unscheduled date'),
    );
    await expectLater(
      call('habits.check', {'habitId': 'walk', 'date': '2026-11-16', 'completed': true}),
      invalidParams('Cannot check in a future date'),
    );
    await expectLater(
      call('habits.check', {'habitId': 'walk', 'date': 'not-a-date', 'completed': true}),
      invalidParams('date must be YYYY-MM-DD'),
    );
    await expectLater(
      call('habits.check', {'habitId': 'walk'}),
      invalidParams('Provide exactly one of completed, count or delta'),
    );
    await expectLater(
      call('habits.check', {'habitId': 'walk', 'completed': true, 'count': 1}),
      invalidParams('Provide exactly one of completed, count or delta'),
    );
    await expectLater(
      call('habits.check', {'habitId': 'walk', 'count': 2}),
      invalidParams('Check-in count must be between 0 and 1'),
    );
    await expectLater(
      call('habits.check', {'habitId': 'card', 'count': 32}),
      invalidParams('count must be at most 31'),
    );
    await expectLater(
      call('habits.check', {'habitId': 'card', 'delta': 32}),
      invalidParams('Check-in count must be between 0 and 31'),
    );
    await expectLater(
      call('habits.check', {'habitId': 'missing', 'completed': true}),
      invalidParams('Unknown habitId: missing'),
    );
    expect(afterWriteCalls, hasLength(4));
  });

  test('monthly completed flags preserve existing multi-check-in counts', () async {
    await database.saveHabit(
      const Habit(
        id: 'card',
        spaceId: 'personal',
        name: 'Use card',
        colorValue: 0xFF00AA00,
        targetCount: 7,
        targetPeriod: HabitTargetPeriod.month,
        weekdays: {1, 2, 3, 4, 5, 6, 7},
      ),
    );

    expect((await call('habits.check', {'habitId': 'card', 'count': 5}))['count'], 5);
    expect((await call('habits.check', {'habitId': 'card', 'completed': true}))['count'], 5);
    expect((await call('habits.check', {'habitId': 'card', 'completed': false}))['count'], 0);
    expect(afterWriteCalls, hasLength(3));
  });

  test('habit tools reject non-Personal rows and filters', () async {
    await database.saveContext(
      const PlannerContext(id: 'cafe', spaceId: 'work', name: 'Cafe', colorValue: 0xFF112233),
    );
    await database.saveHabit(
      const Habit(
        id: 'work-habit',
        spaceId: 'work',
        contextId: 'cafe',
        name: 'Work habit',
        colorValue: 0xFF00AA00,
        targetCount: 7,
      ),
    );

    expect((await call('habits.list'))['habits'], isEmpty);
    await expectLater(
      call('habits.list', {'spaceId': 'work'}),
      invalidParams('Habits belong to the Personal space'),
    );
    await expectLater(
      call('habits.list', {'contextId': 'cafe'}),
      invalidParams('Habit contextId must belong to Personal'),
    );
    await expectLater(
      call('habits.history', {'habitId': 'work-habit', 'start': '2026-11-09', 'end': '2026-11-09'}),
      invalidParams('Habits belong to the Personal space'),
    );
    await expectLater(
      call('habits.check', {'habitId': 'work-habit', 'completed': true}),
      invalidParams('Habits belong to the Personal space'),
    );
    await expectLater(
      call('habits.delete', {'habitId': 'work-habit'}),
      invalidParams('Habits belong to the Personal space'),
    );
    expect((await database.watchHabits().first).single.id, 'work-habit');
    expect(afterWriteCalls, isEmpty);
  });

  test('habit history returns every dated count and validates the range', () async {
    await database.saveHabit(
      const Habit(
        id: 'walk',
        spaceId: 'personal',
        name: 'Walk',
        colorValue: 0xFF00AA00,
        targetCount: 3,
        weekdays: {1, 3, 5},
      ),
    );
    await database.setHabitCompleted('walk', LocalDate.parse('2026-11-06'), completed: true);
    await database.setHabitCompletionCount('walk', LocalDate.parse('2026-11-09'), 1);
    await database.setHabitCompleted('walk', LocalDate.parse('2026-11-20'), completed: true);

    final result = await call('habits.history', {
      'habitId': 'walk',
      'start': '2026-11-06',
      'end': '2026-11-10',
    });
    expect(result['start'], '2026-11-06');
    expect(result['end'], '2026-11-10');
    expect(result['history'], [
      {'date': '2026-11-06', 'count': 1, 'completed': true, 'scheduled': true},
      {'date': '2026-11-07', 'count': 0, 'completed': false, 'scheduled': false},
      {'date': '2026-11-08', 'count': 0, 'completed': false, 'scheduled': false},
      {'date': '2026-11-09', 'count': 1, 'completed': true, 'scheduled': true},
      {'date': '2026-11-10', 'count': 0, 'completed': false, 'scheduled': false},
    ]);
    expect(result['totalCheckIns'], 2);
    expect(afterWriteCalls, isEmpty);

    await database.saveHabit(
      const Habit(
        id: 'card',
        spaceId: 'personal',
        name: 'Use card',
        colorValue: 0xFF00AA00,
        targetCount: 7,
        targetPeriod: HabitTargetPeriod.month,
        weekdays: {1, 2, 3, 4, 5, 6, 7},
      ),
    );
    await database.setHabitCompletionCount('card', LocalDate.parse('2026-11-09'), 3);
    final monthly = await call('habits.history', {
      'habitId': 'card',
      'start': '2026-11-09',
      'end': '2026-11-09',
    });
    expect(monthly['history'], [
      {'date': '2026-11-09', 'count': 3, 'completed': true, 'scheduled': true},
    ]);
    expect(monthly['totalCheckIns'], 3);

    await expectLater(
      call('habits.history', {'habitId': 'walk', 'start': '2026-11-10', 'end': '2026-11-09'}),
      invalidParams('Invalid start/end range; maximum span is 366 days'),
    );
    await expectLater(
      call('habits.history', {'habitId': 'walk', 'start': '2025-11-10', 'end': '2026-11-11'}),
      invalidParams('Invalid start/end range; maximum span is 366 days'),
    );
    final maximum = await call('habits.history', {
      'habitId': 'walk',
      'start': '2025-11-10',
      'end': '2026-11-10',
    });
    expect(maximum['history'], hasLength(366));
    await expectLater(
      call('habits.history', {'habitId': 'walk', 'start': 'bad', 'end': '2026-11-09'}),
      invalidParams('start must be YYYY-MM-DD'),
    );
    await expectLater(
      call('habits.history', {'habitId': 'missing', 'start': '2026-11-09', 'end': '2026-11-09'}),
      invalidParams('Unknown habitId: missing'),
    );
  });

  test('habit deletion is a repository soft delete', () async {
    await database.saveHabit(
      const Habit(id: 'walk', spaceId: 'personal', name: 'Walk', colorValue: 0xFF00AA00),
    );
    expect(await call('habits.delete', {'habitId': 'walk'}), {'deleted': true, 'habitId': 'walk'});
    expect(await database.watchHabits().first, isEmpty);
    expect(afterWriteCalls, ['write']);
    await expectLater(call('habits.delete', {'habitId': 'walk'}), invalidParams('Unknown habitId: walk'));
  });

  test('list cursors reject reuse with another filter', () async {
    await database.saveContext(
      const PlannerContext(id: 'a', spaceId: 'work', name: 'A', colorValue: 0xFF112233),
    );
    await database.saveContext(
      const PlannerContext(id: 'b', spaceId: 'work', name: 'B', colorValue: 0xFF112233),
    );
    final first = await call('contexts.list', {'spaceId': 'work', 'limit': 1});
    expect(first['nextCursor'], isNotNull);
    await expectLater(
      call('contexts.list', {'spaceId': 'home', 'limit': 1, 'cursor': first['nextCursor']}),
      invalidParams('Invalid cursor for this query'),
    );
    final second = await call('contexts.list', {
      'spaceId': 'work',
      'limit': 1,
      'cursor': first['nextCursor'],
    });
    expect(second['contexts'], hasLength(1));
    expect(second['nextCursor'], isNull);
  });

  test('write tools respect the shared write gate and lifecycle callback', () async {
    toolContext = McpToolContext(
      repository: PlannerRepository(database),
      deviceTimeZone: () => 'Europe/Madrid',
      settings: () => const AppSettings(),
      clock: () => now,
      writesEnabled: () => false,
      afterWrite: () async => afterWriteCalls.add('write'),
    );
    await expectLater(
      call('contexts.save', {'spaceId': 'work', 'name': 'Cafe'}),
      invalidParams('Write tools are disabled in Sundial settings'),
    );
    expect(await database.watchContexts().first, isEmpty);
    expect(afterWriteCalls, isEmpty);
  });
}

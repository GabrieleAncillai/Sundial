import 'dart:ffi';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/features/mcp/mcp_errors.dart';
import 'package:sundial/features/mcp/mcp_shift_tools.dart';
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
  late McpShiftTools module;
  late McpToolContext toolContext;
  late List<String> afterWriteCalls;
  final now = DateTime.utc(2026, 11, 9, 12);

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    await database.seedDefaults();
    module = const McpShiftTools();
    afterWriteCalls = [];
    toolContext = McpToolContext(
      repository: PlannerRepository(database),
      deviceTimeZone: () => 'Europe/Madrid',
      settings: () => const AppSettings(),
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

  Matcher invalidParamsContaining(String message) => throwsA(
    isA<McpException>()
        .having((error) => error.code, 'code', -32602)
        .having((error) => error.message, 'message', contains(message)),
  );

  Future<void> seedJob() async {
    await database.saveContext(
      const PlannerContext(id: 'job', spaceId: 'work', name: 'Cafe', colorValue: 0xFF2F7ED8),
    );
    await database.saveTag(const Tag(id: 'night', spaceId: 'work', name: 'Night', colorValue: 0xFF445566));
  }

  Future<Map<String, Object?>> savePattern(Map<String, Object?> arguments) =>
      call('shifts.patterns.save', arguments);

  test('advertises every shift tool with pagination and write annotations', () {
    final tools = module.tools();
    expect(tools.map((tool) => tool['name']), [
      'work.next_shifts',
      'work.shifts',
      'shifts.patterns.list',
      'shifts.patterns.get',
      'shifts.patterns.save',
      'shifts.patterns.delete',
      'shifts.day.set',
      'shifts.checklist.list',
      'shifts.checklist.set',
    ]);
    for (final name in ['work.shifts', 'shifts.patterns.list', 'shifts.checklist.list']) {
      final tool = tools.singleWhere((item) => item['name'] == name);
      final properties = (tool['inputSchema'] as Map)['properties'] as Map;
      expect(properties, contains('limit'));
      expect(properties, contains('cursor'));
      expect((tool['annotations'] as Map)['readOnlyHint'], isTrue);
    }
    for (final name in [
      'shifts.patterns.save',
      'shifts.patterns.delete',
      'shifts.day.set',
      'shifts.checklist.set',
    ]) {
      final tool = tools.singleWhere((item) => item['name'] == name);
      final annotations = tool['annotations'] as Map;
      expect(annotations['readOnlyHint'], isFalse);
      expect(annotations['openWorldHint'], isFalse);
      expect((tool['inputSchema'] as Map)['properties'], contains('idempotencyKey'));
      if (name == 'shifts.patterns.delete') expect(annotations['destructiveHint'], isTrue);
    }
  });

  test('work.next_shifts includes an ongoing shift and collapses overnight tails', () async {
    final day = await savePattern({
      'name': 'Day',
      'timeZone': 'Europe/Madrid',
      'cycleDays': 7,
      'anchorDate': '2026-11-09',
      'slots': [
        {'dayIndex': 0, 'startMinute': 8 * 60, 'endMinute': 16 * 60},
      ],
    });
    final night = await savePattern({
      'name': 'Night',
      'timeZone': 'Europe/Madrid',
      'cycleDays': 7,
      'anchorDate': '2026-11-09',
      'slots': [
        {'dayIndex': 0, 'startMinute': 22 * 60, 'endMinute': 6 * 60 + 1440},
      ],
    });

    final result = await call('work.next_shifts', {'count': 5});
    final shifts = (result['shifts'] as List).cast<Map<String, Object?>>();
    expect(result['count'], 5);
    expect(result['truncated'], isTrue);

    final ongoing = shifts.firstWhere((shift) => shift['patternId'] == day['id']);
    expect(DateTime.parse(ongoing['startAt'] as String).isBefore(now), isTrue);
    expect(DateTime.parse(ongoing['endAt'] as String).isAfter(now), isTrue);
    expect(ongoing['date'], '2026-11-09');
    expect(ongoing['displayDate'], '2026-11-09');
    expect(ongoing['slotKey'], isNotEmpty);
    expect(ongoing['contextId'], isNull);
    expect(ongoing['tagIds'], isEmpty);

    final overnight = shifts.where((shift) => shift['patternId'] == night['id']).toList();
    expect(overnight, isNotEmpty);
    final firstNight = overnight.firstWhere((shift) => shift['date'] == '2026-11-09');
    expect(firstNight['date'], '2026-11-09');
    expect(firstNight['durationMinutes'], 8 * 60);
    expect(
      DateTime.parse(firstNight['endAt'] as String).isAfter(DateTime.parse(firstNight['startAt'] as String)),
      isTrue,
    );
    final keys = shifts.map((shift) => '${shift['patternId']}|${shift['date']}|${shift['slotKey']}').toSet();
    expect(keys, hasLength(shifts.length));

    final capped = await call('work.next_shifts', {'count': 1});
    expect(capped['count'], 1);
    expect((capped['shifts'] as List).single['patternId'], day['id']);
    await expectLater(call('work.next_shifts', {'count': 51}), invalidParams('count must be at most 50'));
  });

  test('work.next_shifts searches far enough ahead', () async {
    final far = await savePattern({
      'name': 'Far',
      'timeZone': 'Europe/Madrid',
      'cycleDays': 1,
      'anchorDate': '2026-11-09',
      'slots': <Object?>[],
      'exceptions': [
        {'date': '2027-08-01', 'type': 'extra', 'startMinute': 8 * 60, 'endMinute': 16 * 60},
      ],
    });
    final result = await call('work.next_shifts', {'count': 1});
    final shift = (result['shifts'] as List).single as Map<String, Object?>;
    expect(shift['patternId'], far['id']);
    expect(shift['date'], '2027-08-01');
  });

  test('work.shifts filters by context and tag and paginates every field', () async {
    await seedJob();
    await database.saveContext(
      const PlannerContext(id: 'shop', spaceId: 'work', name: 'Shop', colorValue: 0xFF885522),
    );
    await database.saveTag(const Tag(id: 'early', spaceId: null, name: 'Early', colorValue: 0xFF226688));
    final job = await savePattern({
      'name': 'Job',
      'contextId': 'job',
      'tagIds': ['night'],
      'timeZone': 'Europe/Madrid',
      'cycleDays': 1,
      'anchorDate': '2026-11-09',
      'slots': [
        {'dayIndex': 0, 'startMinute': 8 * 60, 'endMinute': 12 * 60},
      ],
    });
    final shop = await savePattern({
      'name': 'Shop',
      'contextId': 'shop',
      'tagIds': ['early'],
      'timeZone': 'Europe/Madrid',
      'cycleDays': 1,
      'anchorDate': '2026-11-09',
      'slots': [
        {'dayIndex': 0, 'startMinute': 13 * 60, 'endMinute': 17 * 60},
      ],
    });

    final first = await call('work.shifts', {'start': '2026-11-09', 'end': '2026-11-10', 'limit': 1});
    expect(first['total'], 4);
    expect(first['nextCursor'], isNotNull);
    final collected = <Map<String, Object?>>[...(first['shifts'] as List).cast<Map<String, Object?>>()];
    var cursor = first['nextCursor'] as String?;
    while (cursor != null) {
      final page = await call('work.shifts', {
        'start': '2026-11-09',
        'end': '2026-11-10',
        'limit': 1,
        'cursor': cursor,
      });
      collected.addAll((page['shifts'] as List).cast<Map<String, Object?>>());
      cursor = page['nextCursor'] as String?;
    }
    expect(collected, hasLength(4));
    for (final shift in collected) {
      expect(shift['patternId'], isIn([job['id'], shop['id']]));
      expect(shift['date'], isNotEmpty);
      expect(shift['displayDate'], isNotEmpty);
      expect(shift['slotKey'], isNotEmpty);
      expect(shift['startAt'], isNotEmpty);
      expect(shift['endAt'], isNotEmpty);
      expect(shift['tagIds'], isA<List<Object?>>());
    }

    final byJob = await call('work.shifts', {'start': '2026-11-09', 'end': '2026-11-10', 'contextId': 'job'});
    expect(byJob['total'], 2);
    for (final shift in (byJob['shifts'] as List).cast<Map<String, Object?>>()) {
      expect(shift['patternId'], job['id']);
      expect(shift['contextId'], 'job');
      expect(shift['tagIds'], ['night']);
    }

    final byTag = await call('work.shifts', {'start': '2026-11-09', 'end': '2026-11-10', 'tagId': 'early'});
    expect(byTag['total'], 2);
    for (final shift in (byTag['shifts'] as List).cast<Map<String, Object?>>()) {
      expect(shift['patternId'], shop['id']);
    }

    await expectLater(
      call('work.shifts', {'contextId': 'missing'}),
      invalidParams('Unknown contextId: missing'),
    );
    await expectLater(call('work.shifts', {'tagId': 'missing'}), invalidParams('Unknown tagId: missing'));
    await expectLater(
      call('work.shifts', {'start': '2026-11-09', 'end': '2027-11-11'}),
      invalidParams('Invalid start/end range'),
    );
  });

  test('shifts.patterns.save persists full fields and stable child ids', () async {
    await seedJob();
    final created = await savePattern({
      'name': 'Rotation',
      'contextId': 'job',
      'timeZone': 'Europe/Madrid',
      'cycleDays': 14,
      'anchorDate': '2026-11-09',
      'slots': [
        {'dayIndex': 0, 'label': 'Night', 'startMinute': 22 * 60, 'endMinute': 6 * 60 + 1440},
        {'dayIndex': 7, 'startMinute': 8 * 60, 'endMinute': 16 * 60},
      ],
      'exceptions': [
        {'date': '2026-12-25', 'type': 'free', 'note': 'Christmas'},
      ],
      'tagIds': ['night'],
      'commuteMinutes': 20,
      'windDownMinutes': 45,
      'checklistItems': [
        {'label': 'Check taps'},
        {'label': 'Close till', 'dayIndex': 0},
      ],
    });
    expect(created['created'], isTrue);
    expect(created['updated'], isFalse);
    expect(created['spaceId'], 'work');
    expect(created['contextId'], 'job');
    expect(created['cycleDays'], 14);
    expect(created['anchorDate'], '2026-11-09');
    expect(created['commuteMinutes'], 20);
    expect(created['windDownMinutes'], 45);
    expect(created['tagIds'], ['night']);
    final slots = (created['slots'] as List).cast<Map<String, Object?>>();
    final exceptions = (created['exceptions'] as List).cast<Map<String, Object?>>();
    final checklist = (created['checklistItems'] as List).cast<Map<String, Object?>>();
    expect(slots, hasLength(2));
    expect(slots.map((slot) => slot['syncId']).toSet(), hasLength(2));
    expect(slots.every((slot) => (slot['syncId'] as String).isNotEmpty), isTrue);
    expect((exceptions.single['syncId'] as String), isNotEmpty);
    expect(checklist, hasLength(2));
    expect(checklist.every((item) => (item['id'] as String).isNotEmpty), isTrue);
    final patternId = created['id'] as String;
    final firstSlotId = slots.first['syncId'] as String;
    final firstItemId = checklist.first['id'] as String;
    final slotKey = slots.first['key'] as String;

    await database.setShiftChecklistCompleted(
      firstItemId,
      LocalDate.parse('2026-11-09'),
      completed: true,
      slotKey: slotKey,
    );
    expect(
      await database.readShiftChecklistCompletions(
        patternId,
        LocalDate.parse('2026-11-09'),
        slotKey: slotKey,
      ),
      {firstItemId},
    );

    final resaved = await savePattern({
      'patternId': patternId,
      'name': 'Rotation v2',
      'slots': [
        for (final slot in slots)
          {
            'dayIndex': slot['dayIndex'],
            'label': slot['label'],
            'startMinute': slot['startMinute'],
            'endMinute': slot['endMinute'],
          },
      ],
      'exceptions': [
        for (final exception in exceptions)
          {'date': exception['date'], 'type': exception['type'], 'note': exception['note']},
      ],
      'checklistItems': [
        for (final item in checklist) {'label': item['label'], 'dayIndex': item['dayIndex']},
      ],
    });
    expect(resaved['name'], 'Rotation v2');
    expect(resaved['created'], isFalse);
    expect(resaved['updated'], isTrue);
    expect((resaved['slots'] as List).map((slot) => (slot as Map)['syncId']), [
      for (final slot in slots) slot['syncId'],
    ]);
    expect((resaved['exceptions'] as List).single['syncId'], exceptions.single['syncId']);
    expect((resaved['checklistItems'] as List).map((item) => (item as Map)['id']), [
      for (final item in checklist) item['id'],
    ]);

    final replaced = await savePattern({
      'patternId': patternId,
      'slots': [
        {
          'dayIndex': slots.first['dayIndex'],
          'label': slots.first['label'],
          'startMinute': slots.first['startMinute'],
          'endMinute': slots.first['endMinute'],
        },
      ],
      'checklistItems': [
        {'label': checklist.last['label'], 'dayIndex': checklist.last['dayIndex']},
      ],
    });
    expect(replaced['slots'], hasLength(1));
    expect((replaced['slots'] as List).single['syncId'], firstSlotId);
    expect(replaced['checklistItems'], hasLength(1));
    expect((replaced['checklistItems'] as List).single['id'], checklist.last['id']);
    expect(
      await database.readShiftChecklistCompletions(
        patternId,
        LocalDate.parse('2026-11-09'),
        slotKey: slotKey,
      ),
      isEmpty,
    );

    final stored = await call('shifts.patterns.get', {'patternId': patternId});
    expect(stored['slots'], hasLength(1));
    expect(stored['checklistItems'], hasLength(1));
    expect(afterWriteCalls, hasLength(3));
  });

  test('shifts.patterns.save rejects invalid ownership, cycle, timezone and overlap', () async {
    await seedJob();
    final base = <String, Object?>{
      'name': 'Bad',
      'timeZone': 'Europe/Madrid',
      'cycleDays': 7,
      'anchorDate': '2026-11-09',
    };
    await expectLater(
      savePattern({...base, 'spaceId': 'personal'}),
      invalidParams('Shifts belong to the Work space'),
    );
    await expectLater(
      savePattern({...base, 'contextId': 'missing'}),
      invalidParams('Unknown contextId: missing'),
    );
    await database.saveContext(
      const PlannerContext(id: 'home-job', spaceId: 'home', name: 'Home', colorValue: 0xFF665544),
    );
    await expectLater(
      savePattern({...base, 'contextId': 'home-job'}),
      invalidParams('Context is not in the Work space: home-job'),
    );
    await expectLater(
      savePattern({
        ...base,
        'tagIds': ['missing'],
      }),
      invalidParams('Unknown tagId: missing'),
    );
    await expectLater(
      savePattern({...base, 'timeZone': 'Mars/Olympus'}),
      invalidParams('Unknown timeZone: Mars/Olympus'),
    );
    await expectLater(savePattern({...base, 'cycleDays': 29}), invalidParams('cycleDays must be at most 28'));
    await expectLater(
      savePattern({
        ...base,
        'slots': [
          {'dayIndex': 0, 'startMinute': 8 * 60, 'endMinute': 16 * 60},
          {'dayIndex': 0, 'startMinute': 15 * 60, 'endMinute': 20 * 60},
        ],
      }),
      invalidParamsContaining('overlap'),
    );
    await expectLater(
      savePattern({
        ...base,
        'exceptions': [
          {'date': '2026-11-10', 'type': 'free', 'startMinute': 8 * 60, 'endMinute': 9 * 60},
        ],
      }),
      invalidParams('A free day cannot carry shift times'),
    );
    await expectLater(
      savePattern({
        ...base,
        'slots': [
          {'syncId': 'same', 'dayIndex': 0, 'startMinute': 8 * 60, 'endMinute': 12 * 60},
          {'syncId': 'same', 'dayIndex': 1, 'startMinute': 8 * 60, 'endMinute': 12 * 60},
        ],
      }),
      invalidParams('Duplicate shift slot syncId: same'),
    );
    expect((await database.watchShiftPatterns().first), isEmpty);
  });

  test('shifts.day.set writes, clears and rejects overlapping days', () async {
    final pattern = await savePattern({
      'name': 'Floating',
      'timeZone': 'Europe/Madrid',
      'cycleDays': 1,
      'anchorDate': '2026-11-09',
      'slots': <Object?>[],
    });
    final patternId = pattern['id'] as String;

    final working = await call('shifts.day.set', {
      'patternId': patternId,
      'date': '2026-11-09',
      'type': 'working',
      'startMinute': 9 * 60,
      'endMinute': 17 * 60,
    });
    expect(working['day'], 'working');
    expect((working['exception'] as Map)['type'], 'override');
    expect(working['slots'], hasLength(1));
    final shiftPage = await call('work.shifts', {'start': '2026-11-09', 'end': '2026-11-09'});
    expect(shiftPage['total'], 1);
    expect(((shiftPage['shifts'] as List).single as Map)['patternId'], patternId);

    final free = await call('shifts.day.set', {'patternId': patternId, 'date': '2026-11-09', 'type': 'free'});
    expect(free['day'], 'free');
    expect((free['exception'] as Map)['type'], 'free');
    expect(free['slots'], isEmpty);
    expect((await call('work.shifts', {'start': '2026-11-09', 'end': '2026-11-09'}))['total'], 0);

    final cleared = await call('shifts.day.set', {
      'patternId': patternId,
      'date': '2026-11-09',
      'type': 'pattern',
    });
    expect(cleared['day'], 'pattern');
    expect(cleared['exception'], isNull);
    expect(cleared['slots'], isEmpty);

    final fixed = await savePattern({
      'name': 'Fixed',
      'timeZone': 'Europe/Madrid',
      'cycleDays': 7,
      'anchorDate': '2026-11-09',
      'slots': [
        {'dayIndex': 0, 'startMinute': 8 * 60, 'endMinute': 16 * 60},
      ],
    });
    await expectLater(
      call('shifts.day.set', {
        'patternId': fixed['id'],
        'date': '2026-11-09',
        'type': 'extra',
        'startMinute': 15 * 60,
        'endMinute': 20 * 60,
      }),
      invalidParamsContaining('overlap'),
    );
    await expectLater(
      call('shifts.day.set', {'patternId': 'missing', 'date': '2026-11-09', 'type': 'free'}),
      invalidParams('Unknown patternId: missing'),
    );
    await expectLater(
      call('shifts.day.set', {
        'patternId': patternId,
        'date': '2026-11-09',
        'type': 'pattern',
        'startMinute': 8 * 60,
      }),
      invalidParams('A pattern day cannot carry shift times'),
    );
  });

  test('shifts.checklist keeps slot and date completions independent', () async {
    final pattern = await savePattern({
      'name': 'Double',
      'timeZone': 'Europe/Madrid',
      'cycleDays': 7,
      'anchorDate': '2026-11-09',
      'slots': [
        {'dayIndex': 0, 'label': 'Early', 'startMinute': 8 * 60, 'endMinute': 12 * 60},
        {'dayIndex': 0, 'label': 'Late', 'startMinute': 14 * 60, 'endMinute': 18 * 60},
      ],
      'checklistItems': [
        {'label': 'Open store'},
        {'label': 'Count till', 'dayIndex': 0},
        {'label': 'Sunday prep', 'dayIndex': 6},
      ],
    });
    final patternId = pattern['id'] as String;
    final slots = (pattern['slots'] as List).cast<Map<String, Object?>>();
    final earlyKey = slots.firstWhere((slot) => slot['label'] == 'Early')['key'] as String;
    final lateKey = slots.firstWhere((slot) => slot['label'] == 'Late')['key'] as String;

    final firstPage = await call('shifts.checklist.list', {
      'patternId': patternId,
      'date': '2026-11-09',
      'slotKey': earlyKey,
      'limit': 1,
    });
    expect(firstPage['total'], 2);
    expect(firstPage['nextCursor'], isNotNull);
    final secondPage = await call('shifts.checklist.list', {
      'patternId': patternId,
      'date': '2026-11-09',
      'slotKey': earlyKey,
      'limit': 1,
      'cursor': firstPage['nextCursor'],
    });
    final items = [
      ...(firstPage['items'] as List).cast<Map<String, Object?>>(),
      ...(secondPage['items'] as List).cast<Map<String, Object?>>(),
    ];
    expect(items.map((item) => item['label']), containsAll(['Open store', 'Count till']));
    expect(items.every((item) => item['completed'] == false), isTrue);
    final openStore = items.firstWhere((item) => item['label'] == 'Open store');

    final marked = await call('shifts.checklist.set', {
      'patternId': patternId,
      'date': '2026-11-09',
      'slotKey': earlyKey,
      'itemId': openStore['id'],
      'completed': true,
    });
    expect(marked['completed'], isTrue);
    expect(marked['completedItemIds'], [openStore['id']]);

    final early = await call('shifts.checklist.list', {
      'patternId': patternId,
      'date': '2026-11-09',
      'slotKey': earlyKey,
    });
    final earlyItems = (early['items'] as List).cast<Map<String, Object?>>();
    expect(earlyItems.firstWhere((item) => item['id'] == openStore['id'])['completed'], isTrue);
    expect(early['completed'], 1);

    final late = await call('shifts.checklist.list', {
      'patternId': patternId,
      'date': '2026-11-09',
      'slotKey': lateKey,
    });
    expect(
      (late['items'] as List).cast<Map<String, Object?>>().every((item) => item['completed'] == false),
      isTrue,
    );
    expect(late['completed'], 0);

    final nextDay = await call('shifts.checklist.list', {
      'patternId': patternId,
      'date': '2026-11-16',
      'slotKey': earlyKey,
    });
    final nextDayItems = (nextDay['items'] as List).cast<Map<String, Object?>>();
    expect(nextDayItems, hasLength(2));
    expect(nextDayItems.map((item) => item['label']), containsAll(['Open store', 'Count till']));
    expect(nextDayItems.every((item) => item['completed'] == false), isTrue);

    final sunday = (pattern['checklistItems'] as List).cast<Map<String, Object?>>().firstWhere(
      (item) => item['label'] == 'Sunday prep',
    );
    await expectLater(
      call('shifts.checklist.set', {
        'patternId': patternId,
        'date': '2026-11-09',
        'slotKey': earlyKey,
        'itemId': sunday['id'],
        'completed': true,
      }),
      invalidParams('Checklist item does not apply to this cycle day'),
    );
    await expectLater(
      call('shifts.checklist.list', {'patternId': patternId, 'date': '2026-11-09', 'slotKey': 'bogus'}),
      invalidParams('Unknown slotKey for this pattern and date: bogus'),
    );
    await expectLater(
      call('shifts.checklist.set', {
        'patternId': patternId,
        'date': '2026-11-09',
        'slotKey': earlyKey,
        'itemId': 'missing',
        'completed': true,
      }),
      invalidParams('Unknown itemId for this pattern: missing'),
    );
  });

  test('shifts.patterns list, get and delete follow repository state', () async {
    final alpha = await savePattern({
      'name': 'Alpha',
      'timeZone': 'Europe/Madrid',
      'cycleDays': 7,
      'anchorDate': '2026-11-09',
      'slots': [
        {'dayIndex': 0, 'startMinute': 8 * 60, 'endMinute': 12 * 60},
      ],
    });
    final beta = await savePattern({
      'name': 'Beta',
      'timeZone': 'Europe/Madrid',
      'cycleDays': 7,
      'anchorDate': '2026-11-09',
    });

    final first = await call('shifts.patterns.list', {'limit': 1});
    expect(first['total'], 2);
    expect(((first['patterns'] as List).single as Map)['id'], alpha['id']);
    expect(first['nextCursor'], isNotNull);
    final second = await call('shifts.patterns.list', {'limit': 1, 'cursor': first['nextCursor']});
    expect(((second['patterns'] as List).single as Map)['id'], beta['id']);

    final got = await call('shifts.patterns.get', {'patternId': beta['id']});
    expect(got['name'], 'Beta');
    expect(got['slots'], isEmpty);

    expect(await call('shifts.patterns.delete', {'patternId': alpha['id']}), {
      'deleted': true,
      'patternId': alpha['id'],
    });
    final after = await call('shifts.patterns.list');
    expect(after['total'], 1);
    expect(((after['patterns'] as List).single as Map)['id'], beta['id']);
    await expectLater(
      call('shifts.patterns.get', {'patternId': alpha['id']}),
      invalidParams('Unknown patternId: ${alpha['id']}'),
    );
  });
}

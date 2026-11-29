import 'dart:ffi';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/features/mcp/mcp_errors.dart';
import 'package:sundial/features/mcp/mcp_insight_tools.dart';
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
  late McpInsightTools module;
  late McpToolContext toolContext;
  late AppSettings settings;
  final now = DateTime.utc(2026, 11, 9, 12);
  const timeZone = 'Europe/Madrid';

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: timeZone);
    await database.seedDefaults();
    module = const McpInsightTools();
    settings = const AppSettings();
    toolContext = McpToolContext(
      repository: PlannerRepository(database),
      deviceTimeZone: () => timeZone,
      settings: () => settings,
      clock: () => now,
      writesEnabled: () => true,
      afterWrite: () async {},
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

  Future<void> seedStats() async {
    await database.saveContext(
      const PlannerContext(id: 'job', spaceId: 'work', name: 'Cafe', colorValue: 0xFF2F7ED8),
    );
    await database.saveProject(
      const Project(id: 'reno', spaceId: 'work', contextId: 'job', name: 'Reno', colorValue: 0xFF2FA98F),
    );
    await database.saveEntry(
      Entry(
        id: 'work1',
        spaceId: 'work',
        title: 'Work task',
        contextId: 'job',
        projectId: 'reno',
        date: LocalDate.parse('2026-11-09'),
        startMinute: 9 * 60,
        endMinute: 10 * 60,
        timeZone: timeZone,
        status: EntryStatus.done,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await database.saveEntry(
      Entry(
        id: 'personal1',
        spaceId: 'personal',
        title: 'Personal task',
        date: LocalDate.parse('2026-11-09'),
        startMinute: 9 * 60,
        endMinute: 9 * 60 + 30,
        timeZone: timeZone,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await database.saveEntry(
      Entry(
        id: 'trip',
        spaceId: 'work',
        title: 'Trip',
        date: LocalDate.parse('2026-11-09'),
        endDate: LocalDate.parse('2026-11-10'),
        allDay: true,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await database.saveShiftPattern(
      ShiftPattern(
        id: 'day-shift',
        spaceId: 'work',
        contextId: 'job',
        name: 'Day shift',
        timeZone: timeZone,
        cycleDays: 1,
        anchorDate: LocalDate.parse('2026-11-09'),
        slots: const [ShiftSlot(dayIndex: 0, startMinute: 8 * 60, endMinute: 16 * 60)],
      ),
    );
    await database.saveShiftPattern(
      ShiftPattern(
        id: 'night-shift',
        spaceId: 'work',
        contextId: 'job',
        name: 'Night shift',
        timeZone: timeZone,
        cycleDays: 1,
        anchorDate: LocalDate.parse('2026-11-09'),
        slots: const [ShiftSlot(dayIndex: 0, startMinute: 22 * 60, endMinute: 6 * 60 + 1440)],
      ),
    );
    await database.startTimeEntry(entryId: 'work1', at: DateTime.utc(2026, 11, 9, 9));
    await database.stopTimeEntry('work1', at: DateTime.utc(2026, 11, 9, 9, 30));
    await database.startTimeEntry(entryId: 'personal1', at: DateTime.utc(2026, 11, 9, 11));
  }

  List<Map<String, Object?>> groups(Map<String, Object?> result) =>
      (result['groups'] as List).cast<Map<String, Object?>>();

  Map<String, Object?> group(Map<String, Object?> result, String name) =>
      groups(result).firstWhere((group) => group['name'] == name);

  void expectReconciled(Map<String, Object?> result) {
    final totals = result['totals'] as Map<String, Object?>;
    final rows = groups(result);
    for (final field in [
      'trackedMinutes',
      'runningMinutes',
      'totalTrackedMinutes',
      'scheduledShiftMinutes',
      'occurrences',
      'completedOccurrences',
    ]) {
      final sum = rows.fold<int>(0, (value, row) => value + (row[field] as int));
      expect(sum, totals[field], reason: field);
    }
  }

  test('advertises both insight tools as read-only', () {
    final tools = module.tools();
    expect(tools.map((tool) => tool['name']), ['sleep.window', 'stats.summary']);
    for (final tool in tools) {
      expect((tool['annotations'] as Map)['readOnlyHint'], isTrue);
      expect((tool['annotations'] as Map)['openWorldHint'], isFalse);
      expect((tool['inputSchema'] as Map)['properties'], isNot(contains('idempotencyKey')));
    }
    final summary = tools.singleWhere((tool) => tool['name'] == 'stats.summary');
    final properties = (summary['inputSchema'] as Map)['properties'] as Map;
    expect(properties.keys, containsAll(['start', 'end', 'groupBy', 'limit', 'cursor']));
  });

  test('sleep.window matches the Today card buffers and pattern overrides', () async {
    settings = const AppSettings(
      sleepCommuteMinutes: 30,
      sleepWindDownMinutes: 60,
      sleepWakeBufferMinutes: 30,
    );
    await database.saveEntry(
      Entry(
        id: 'late',
        spaceId: 'work',
        title: 'Late',
        date: LocalDate.parse('2026-11-09'),
        startMinute: 9 * 60,
        endMinute: 18 * 60,
        timeZone: timeZone,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await database.saveShiftPattern(
      ShiftPattern(
        id: 'early',
        spaceId: 'work',
        name: 'Early',
        timeZone: timeZone,
        cycleDays: 7,
        anchorDate: LocalDate.parse('2026-11-09'),
        slots: const [ShiftSlot(dayIndex: 1, startMinute: 6 * 60, endMinute: 14 * 60)],
        commuteMinutes: 20,
      ),
    );

    final result = await call('sleep.window', {'date': '2026-11-09'});
    final expectedBedtime = instantAt(
      LocalDate.parse('2026-11-09'),
      18 * 60,
      timeZone,
    ).add(const Duration(minutes: 90));
    final expectedWake = instantAt(
      LocalDate.parse('2026-11-10'),
      6 * 60,
      timeZone,
    ).subtract(const Duration(minutes: 50));
    expect(result, {
      'date': '2026-11-09',
      'enabled': true,
      'bedtime': expectedBedtime.toIso8601String(),
      'wakeTime': expectedWake.toIso8601String(),
      'warning': false,
    });

    settings = const AppSettings(sleepEnabled: false);
    expect(await call('sleep.window', {'date': '2026-11-09'}), {'date': '2026-11-09', 'enabled': false});
  });

  test('sleep.window warns when the plan leaves no gap', () async {
    settings = const AppSettings();
    await database.saveEntry(
      Entry(
        id: 'late',
        spaceId: 'work',
        title: 'Late',
        date: LocalDate.parse('2026-11-09'),
        startMinute: 20 * 60,
        endMinute: 23 * 60,
        timeZone: timeZone,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await database.saveShiftPattern(
      ShiftPattern(
        id: 'evening',
        spaceId: 'work',
        name: 'Evening',
        timeZone: timeZone,
        cycleDays: 7,
        anchorDate: LocalDate.parse('2026-11-09'),
        slots: const [ShiftSlot(dayIndex: 1, startMinute: 0, endMinute: 8 * 60)],
        commuteMinutes: 0,
      ),
    );
    final result = await call('sleep.window', {'date': '2026-11-09'});
    expect(result['warning'], isTrue);
  });

  test('sleep.window returns an empty enabled window without commitments', () async {
    final result = await call('sleep.window', {'date': '2026-11-09'});
    expect(result, {
      'date': '2026-11-09',
      'enabled': true,
      'bedtime': null,
      'wakeTime': null,
      'warning': false,
    });
  });

  test('stats.summary reconciles tracked, running, shifts and occurrences by space', () async {
    await seedStats();
    final result = await call('stats.summary', {
      'start': '2026-11-09',
      'end': '2026-11-10',
      'groupBy': 'space',
    });
    final totals = result['totals'] as Map<String, Object?>;
    expect(totals['trackedMinutes'], 30);
    expect(totals['runningMinutes'], 60);
    expect(totals['totalTrackedMinutes'], 90);
    expect(totals['scheduledShiftMinutes'], 2400);
    expect(totals['occurrences'], 3);
    expect(totals['completedOccurrences'], 1);
    expect(totals['openOccurrences'], 2);

    final personal = group(result, 'Personal');
    expect(personal['trackedMinutes'], 0);
    expect(personal['runningMinutes'], 60);
    expect(personal['scheduledShiftMinutes'], 0);
    expect(personal['occurrences'], 1);
    expect(personal['completedOccurrences'], 0);

    final work = group(result, 'Work');
    expect(work['trackedMinutes'], 30);
    expect(work['runningMinutes'], 0);
    expect(work['scheduledShiftMinutes'], 2400);
    expect(work['occurrences'], 2);
    expect(work['completedOccurrences'], 1);

    final home = group(result, 'Home');
    expect(home['totalTrackedMinutes'], 0);
    expect(home['occurrences'], 0);
    expectReconciled(result);

    final first = await call('stats.summary', {'start': '2026-11-09', 'end': '2026-11-10', 'limit': 1});
    expect(first['totalGroups'], 3);
    expect(first['nextCursor'], isNotNull);
    final second = await call('stats.summary', {
      'start': '2026-11-09',
      'end': '2026-11-10',
      'limit': 1,
      'cursor': first['nextCursor'],
    });
    expect(groups(second).single['name'], 'Work');
  });

  test('stats.summary groups by project and context with shifts reconciled', () async {
    await seedStats();
    final byProject = await call('stats.summary', {
      'start': '2026-11-09',
      'end': '2026-11-10',
      'groupBy': 'project',
    });
    final project = group(byProject, 'Reno');
    expect(project['trackedMinutes'], 30);
    expect(project['scheduledShiftMinutes'], 0);
    expect(project['occurrences'], 1);
    expect(project['completedOccurrences'], 1);
    final unassignedProject = group(byProject, 'Unassigned');
    expect(unassignedProject['runningMinutes'], 60);
    expect(unassignedProject['scheduledShiftMinutes'], 2400);
    expect(unassignedProject['occurrences'], 2);
    expectReconciled(byProject);

    final byContext = await call('stats.summary', {
      'start': '2026-11-09',
      'end': '2026-11-10',
      'groupBy': 'context',
    });
    final context = group(byContext, 'Cafe');
    expect(context['trackedMinutes'], 30);
    expect(context['scheduledShiftMinutes'], 2400);
    expect(context['occurrences'], 1);
    final unassignedContext = group(byContext, 'Unassigned');
    expect(unassignedContext['runningMinutes'], 60);
    expect(unassignedContext['scheduledShiftMinutes'], 0);
    expect(unassignedContext['occurrences'], 2);
    expectReconciled(byContext);
  });

  test('stats.summary validates the range and group key', () async {
    await expectLater(
      call('stats.summary', {'start': '2026-11-10', 'end': '2026-11-09'}),
      invalidParams('Invalid start/end range'),
    );
    await expectLater(
      call('stats.summary', {'start': '2026-01-01', 'end': '2027-01-03'}),
      invalidParams('Invalid start/end range'),
    );
    await expectLater(call('stats.summary', {'groupBy': 'job'}), invalidParams('Unknown groupBy: job'));
    final defaulted = await call('stats.summary', {'start': '2026-11-09'});
    expect(defaulted['end'], '2026-11-15');
  });
}

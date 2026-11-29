import 'dart:ffi';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/features/mcp/mcp_errors.dart';
import 'package:sundial/features/mcp/mcp_plan_tools.dart';
import 'package:sundial/features/mcp/mcp_tool_context.dart';
import 'package:sundial/models/app_settings.dart';
import 'package:sundial/models/reminder.dart';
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
  late PlannerRepository repository;
  late McpPlanTools module;
  late McpToolContext toolContext;
  late AppSettings settings;
  late List<String> afterWriteCalls;
  final now = DateTime.utc(2026, 11, 9, 12);
  final today = LocalDate(2026, 11, 9);

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    await database.seedDefaults();
    repository = PlannerRepository(database);
    module = McpPlanTools();
    settings = const AppSettings();
    afterWriteCalls = [];
    toolContext = McpToolContext(
      repository: repository,
      deviceTimeZone: () => 'Europe/Madrid',
      settings: () => settings,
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

  Map<String, Object?> entryOf(Map<String, Object?> result) =>
      Map<String, Object?>.from(result['entry'] as Map);

  List<Map<String, Object?>> remindersOf(Map<String, Object?> result) => [
    for (final reminder in result['reminders'] as List) Map<String, Object?>.from(reminder as Map),
  ];

  Future<String> createWeekly({
    String spaceId = 'home',
    LocalDate? anchor,
    bool allDay = true,
    int? startMinute,
    int? endMinute,
  }) async {
    final date = anchor ?? today;
    final result = await call('plan.create', {
      'title': 'Bins',
      'spaceId': spaceId,
      'date': date.iso,
      if (allDay) 'allDay': true,
      'startMinute': ?startMinute,
      'endMinute': ?endMinute,
      'recurrence': {
        'frequency': 'weekly',
        'weekdays': [date.weekday],
      },
      'reminders': <Object?>[],
    });
    return result['id'] as String;
  }

  test('advertises every plan and time tool with pagination and write annotations', () {
    final tools = module.tools();
    expect(tools.map((tool) => tool['name']), [
      'personal.today',
      'plan.today',
      'plan.open',
      'plan.range',
      'plan.search',
      'plan.get',
      'plan.create',
      'plan.update',
      'plan.complete',
      'plan.uncomplete',
      'plan.delete',
      'plan.reminders.set',
      'time.sessions',
      'time.start',
      'time.stop',
      'time.finish',
    ]);

    for (final name in ['plan.open', 'plan.range', 'time.sessions']) {
      final tool = tools.singleWhere((item) => item['name'] == name);
      final properties = (tool['inputSchema'] as Map)['properties'] as Map;
      expect(properties, contains('limit'));
      expect(properties, contains('cursor'));
    }
    for (final name in [
      'plan.create',
      'plan.update',
      'plan.complete',
      'plan.uncomplete',
      'plan.delete',
      'plan.reminders.set',
      'time.start',
      'time.stop',
      'time.finish',
    ]) {
      final tool = tools.singleWhere((item) => item['name'] == name);
      final annotations = tool['annotations'] as Map;
      expect(annotations['readOnlyHint'], isFalse);
      expect(annotations['openWorldHint'], isFalse);
      expect((tool['inputSchema'] as Map)['properties'], contains('idempotencyKey'));
    }
    for (final name in ['time.start', 'time.stop', 'time.finish']) {
      final tool = tools.singleWhere((item) => item['name'] == name);
      expect((tool['inputSchema'] as Map)['required'], contains('entryId'));
    }
  });

  test('create persists rich fields, configured defaults and a persisted read model', () async {
    await database.saveContext(
      const PlannerContext(id: 'cafe', spaceId: 'work', name: 'Cafe', colorValue: 0xFF2F7ED8),
    );
    await database.saveProject(
      const Project(id: 'reno', spaceId: 'work', contextId: 'cafe', name: 'Reno', colorValue: 0xFF2FA98F),
    );
    await database.saveTag(const Tag(id: 'job', spaceId: 'work', name: 'Job', colorValue: 0xFF111111));
    await database.saveTag(const Tag(id: 'global', name: 'Global', colorValue: 0xFF222222));
    settings = const AppSettings(timezoneOverride: 'Europe/Madrid', defaultReminderOffsets: [10, 60]);

    final created = await call('plan.create', {
      'title': 'Opening shift',
      'spaceId': 'work',
      'kind': 'event',
      'priority': 'high',
      'contextId': 'cafe',
      'projectId': 'reno',
      'icon': 'local_cafe',
      'tagIds': ['job', 'global'],
      'date': '2026-11-10',
      'startMinute': 540,
      'endMinute': 660,
      'notes': 'Bring keys',
    });

    expect(created['created'], isTrue);
    final entry = entryOf(created);
    expect(entry['title'], 'Opening shift');
    expect(entry['spaceId'], 'work');
    expect(entry['kind'], 'event');
    expect(entry['priority'], 'high');
    expect(entry['contextId'], 'cafe');
    expect(entry['projectId'], 'reno');
    expect(entry['icon'], 'local_cafe');
    expect(entry['tagIds'], ['global', 'job']);
    expect(entry['date'], '2026-11-10');
    expect(entry['startMinute'], 540);
    expect(entry['endMinute'], 660);
    expect(entry['timeZone'], 'Europe/Madrid');
    expect(entry['timing'], 'scheduled');
    expect(entry['notes'], 'Bring keys');
    expect(entry['startAt'], isNotNull);
    expect(entry['endAt'], isNotNull);
    expect(remindersOf(created).map((item) => item['offsetMinutes']), [10, 60]);
    expect(afterWriteCalls, hasLength(1));

    final read = await call('plan.get', {'entryId': entry['id']});
    expect(entryOf(read)['title'], 'Opening shift');
    expect(remindersOf(read), hasLength(2));

    final replaced = await call('plan.reminders.set', {
      'entryId': entry['id'],
      'reminders': [
        {'offsetMinutes': 5},
        {'timeMinute': 420},
      ],
    });
    final replacedReminders = remindersOf(replaced);
    expect(replacedReminders.map((item) => item['offsetMinutes']), [0, 5]);
    expect(replacedReminders.map((item) => item['timeMinute']), [420, null]);

    final cleared = await call('plan.reminders.set', {'entryId': entry['id'], 'reminders': <Object?>[]});
    expect(remindersOf(cleared), isEmpty);
    expect(afterWriteCalls, hasLength(3));
  });

  test('create supports unscheduled and date-only entries without inventing times', () async {
    final unscheduled = await call('plan.create', {
      'title': 'Someday',
      'spaceId': 'personal',
      'reminders': <Object?>[],
    });
    final unscheduledEntry = entryOf(unscheduled);
    expect(unscheduledEntry['date'], isNull);
    expect(unscheduledEntry['timing'], 'anytime');
    expect(unscheduledEntry['timeZone'], isNull);

    final dateOnly = await call('plan.create', {
      'title': 'Renew passport',
      'spaceId': 'personal',
      'date': '2026-11-20',
      'reminders': <Object?>[],
    });
    final dateOnlyEntry = entryOf(dateOnly);
    expect(dateOnlyEntry['date'], '2026-11-20');
    expect(dateOnlyEntry['allDay'], isFalse);
    expect(dateOnlyEntry['timing'], 'anytime');

    await expectLater(
      call('plan.create', {'title': 'Bad', 'spaceId': 'personal', 'allDay': true}),
      invalidParams('allDay requires a date'),
    );
  });

  test('ownership validation rejects cross-space contexts, projects and tags', () async {
    await database.saveContext(
      const PlannerContext(id: 'friend', spaceId: 'personal', name: 'Friend', colorValue: 0xFF111111),
    );
    await database.saveContext(
      const PlannerContext(id: 'job', spaceId: 'work', name: 'Job', colorValue: 0xFF222222),
    );
    await database.saveProject(
      const Project(id: 'work-project', spaceId: 'work', name: 'Work project', colorValue: 0xFF333333),
    );
    await database.saveTag(
      const Tag(id: 'work-tag', spaceId: 'work', name: 'Work tag', colorValue: 0xFF444444),
    );

    await expectLater(
      call('plan.create', {'title': 'Bad', 'spaceId': 'work', 'contextId': 'friend'}),
      invalidParams('contextId does not belong to spaceId'),
    );
    await expectLater(
      call('plan.create', {'title': 'Bad', 'spaceId': 'personal', 'projectId': 'work-project'}),
      invalidParams('projectId does not belong to spaceId'),
    );
    await expectLater(
      call('plan.create', {
        'title': 'Bad',
        'spaceId': 'home',
        'tagIds': ['work-tag'],
      }),
      invalidParams('tagId work-tag does not apply to spaceId home'),
    );
    await expectLater(
      call('plan.create', {'title': 'Bad', 'spaceId': 'missing'}),
      invalidParams('Unknown spaceId: missing'),
    );
    expect(afterWriteCalls, isEmpty);
  });

  test('plan.today and personal.today follow the Today screen work visibility', () async {
    await call('plan.create', {
      'title': 'Personal plan',
      'spaceId': 'personal',
      'date': today.iso,
      'allDay': true,
      'reminders': <Object?>[],
    });
    await call('plan.create', {
      'title': 'Work plan',
      'spaceId': 'work',
      'date': today.iso,
      'allDay': true,
      'reminders': <Object?>[],
    });
    await call('plan.create', {
      'title': 'Work deadline',
      'spaceId': 'work',
      'kind': 'deadline',
      'date': today.iso,
      'allDay': true,
      'reminders': <Object?>[],
    });
    await call('plan.create', {'title': 'Someday', 'spaceId': 'personal', 'reminders': <Object?>[]});

    settings = const AppSettings(hideWorkSpace: true);
    final hidden = await call('plan.today');
    final hiddenTitles = [
      for (final occurrence in hidden['entries'] as List)
        (Map<String, Object?>.from(occurrence as Map)['entry'] as Map)['title'],
    ];
    expect(hiddenTitles, ['Personal plan']);
    expect((hidden['unscheduled'] as List).single, containsPair('title', 'Someday'));
    expect(hidden['spaceId'], isNull);

    final personal = await call('personal.today');
    expect(personal['spaceId'], 'personal');
    final personalTitles = [
      for (final occurrence in personal['entries'] as List)
        (Map<String, Object?>.from(occurrence as Map)['entry'] as Map)['title'],
    ];
    expect(personalTitles, ['Personal plan']);

    settings = const AppSettings();
    final visible = await call('plan.today');
    final visibleTitles = [
      for (final occurrence in visible['entries'] as List)
        (Map<String, Object?>.from(occurrence as Map)['entry'] as Map)['title'],
    ];
    expect(visibleTitles, containsAll(['Personal plan', 'Work plan', 'Work deadline']));
  });

  test('occurrence updates preserve the series anchor and use the original date as the key', () async {
    final entryId = await createWeekly();

    final moved = await call('plan.update', {
      'entryId': entryId,
      'scope': 'occurrence',
      'occurrenceDate': today.iso,
      'date': '2026-11-10',
      'title': 'Bins moved',
    });
    expect(moved['scope'], 'occurrence');
    final stored = await repository.readEntry(entryId);
    expect(stored!.date, today);
    final override = stored.recurrence!.overrides.single;
    expect(override.date, today);
    expect(override.effectiveDate, LocalDate(2026, 11, 10));
    expect(override.title, 'Bins moved');

    var occurrences = await repository.loadEntries(today, today.addDays(7), 'Europe/Madrid');
    expect(occurrences.map((item) => item.displayDate), [LocalDate(2026, 11, 10), LocalDate(2026, 11, 16)]);
    var completions = await repository.watchEntryCompletions().first;
    expect(completions[entryId] ?? const <LocalDate>{}, isEmpty);

    await expectLater(
      call('plan.complete', {'entryId': entryId, 'occurrenceDate': '2026-11-10'}),
      invalidParams('occurrenceDate is not a real occurrence of this series'),
    );
    final completed = await call('plan.complete', {'entryId': entryId, 'occurrenceDate': today.iso});
    expect(completed['completed'], isTrue);
    completions = await repository.watchEntryCompletions().first;
    expect(completions[entryId], {today});
    final movedDay = await repository.loadEntries(
      LocalDate(2026, 11, 10),
      LocalDate(2026, 11, 10),
      'Europe/Madrid',
    );
    expect(movedDay.single.displayDate, LocalDate(2026, 11, 10));
    expect(movedDay.single.completed, isTrue);

    final reopened = await call('plan.uncomplete', {'entryId': entryId, 'occurrenceDate': today.iso});
    expect(reopened['completed'], isFalse);
    completions = await repository.watchEntryCompletions().first;
    expect(completions[entryId] ?? const <LocalDate>{}, isEmpty);

    const skippedDate = '2026-11-16';
    final skipped = await call('plan.update', {
      'entryId': entryId,
      'scope': 'occurrence',
      'occurrenceDate': skippedDate,
      'status': 'cancelled',
    });
    expect(skipped['skipped'], isTrue);
    final skippedEntry = await repository.readEntry(entryId);
    expect(skippedEntry!.recurrence!.skipDates, {LocalDate(2026, 11, 16)});
    occurrences = await repository.loadEntries(today, today.addDays(7), 'Europe/Madrid');
    expect(occurrences.map((item) => item.displayDate), [LocalDate(2026, 11, 10)]);
    await expectLater(
      call('plan.complete', {'entryId': entryId, 'occurrenceDate': skippedDate}),
      invalidParams('occurrenceDate is not a real occurrence of this series'),
    );

    final restored = await call('plan.update', {
      'entryId': entryId,
      'scope': 'occurrence',
      'occurrenceDate': skippedDate,
      'skipOccurrence': false,
    });
    expect(restored['skipped'], isFalse);
    final restoredEntry = await repository.readEntry(entryId);
    expect(restoredEntry!.recurrence!.skipDates, isEmpty);
    occurrences = await repository.loadEntries(today, today.addDays(7), 'Europe/Madrid');
    expect(occurrences.map((item) => item.displayDate), [LocalDate(2026, 11, 10), LocalDate(2026, 11, 16)]);
  });

  test('occurrence time overrides apply only to that date and can be reset', () async {
    final created = await call('plan.create', {
      'title': 'Standup',
      'spaceId': 'work',
      'date': today.iso,
      'startMinute': 540,
      'endMinute': 600,
      'recurrence': {
        'frequency': 'weekly',
        'weekdays': [today.weekday],
      },
      'reminders': <Object?>[],
    });
    final entryId = created['id'] as String;

    await call('plan.update', {
      'entryId': entryId,
      'scope': 'occurrence',
      'occurrenceDate': today.iso,
      'startMinute': 600,
      'endMinute': 720,
    });
    final stored = await repository.readEntry(entryId);
    final override = stored!.recurrence!.overrides.single;
    expect(override.startMinute, 600);
    expect(override.endMinute, 720);
    final occurrences = await repository.loadEntries(today, today, 'Europe/Madrid');
    expect(localMinuteAt(occurrences.single.startAt!, 'Europe/Madrid'), 600);
    expect(localMinuteAt(occurrences.single.endAt!, 'Europe/Madrid'), 720);

    await expectLater(
      call('plan.update', {
        'entryId': entryId,
        'scope': 'occurrence',
        'occurrenceDate': today.iso,
        'startMinute': null,
      }),
      invalidParams('An occurrence override cannot remove the start time'),
    );

    await call('plan.update', {
      'entryId': entryId,
      'scope': 'occurrence',
      'occurrenceDate': today.iso,
      'startMinute': 540,
      'endMinute': 600,
    });
    expect((await repository.readEntry(entryId))!.recurrence!.overrides, isEmpty);
  });

  test('invalid occurrences and mixed skip edits are rejected before writing', () async {
    final entryId = await createWeekly();
    afterWriteCalls.clear();
    final before = await repository.readEntry(entryId);

    await expectLater(
      call('plan.update', {
        'entryId': entryId,
        'scope': 'occurrence',
        'occurrenceDate': '2026-11-11',
        'title': 'Bad',
      }),
      invalidParams('occurrenceDate is not a real occurrence of this series'),
    );
    await expectLater(
      call('plan.complete', {'entryId': entryId, 'occurrenceDate': '2026-11-11'}),
      invalidParams('occurrenceDate is not a real occurrence of this series'),
    );
    await expectLater(
      call('plan.complete', {'entryId': entryId}),
      invalidParams('occurrenceDate is required for a recurring entry'),
    );
    await expectLater(
      call('plan.update', {
        'entryId': entryId,
        'scope': 'occurrence',
        'occurrenceDate': today.iso,
        'status': 'cancelled',
        'title': 'Bad',
      }),
      invalidParams('Clear occurrence edits before skipping it'),
    );

    final after = await repository.readEntry(entryId);
    expect(after!.recurrence!.overrides, isEmpty);
    expect(after.recurrence!.skipDates, isEmpty);
    expect(after.title, before!.title);
    expect(afterWriteCalls, isEmpty);
  });

  test('series date edits do not double as completion', () async {
    final oneOff = await call('plan.create', {
      'title': 'One off',
      'spaceId': 'personal',
      'date': today.iso,
      'allDay': true,
      'reminders': <Object?>[],
    });
    final oneOffId = oneOff['id'] as String;

    await call('plan.update', {'entryId': oneOffId, 'date': '2026-11-12'});
    final moved = await repository.readEntry(oneOffId);
    expect(moved!.date, LocalDate(2026, 11, 12));
    expect(moved.status, EntryStatus.open);
    expect(moved.completedAt, isNull);
    expect((await repository.watchEntryCompletions().first)[oneOffId] ?? const <LocalDate>{}, isEmpty);

    final recurringId = await createWeekly();
    await call('plan.update', {'entryId': recurringId, 'date': '2026-11-10'});
    final series = await repository.readEntry(recurringId);
    expect(series!.date, LocalDate(2026, 11, 10));
    expect(series.status, EntryStatus.open);
    expect((await repository.watchEntryCompletions().first)[recurringId] ?? const <LocalDate>{}, isEmpty);

    await expectLater(
      call('plan.update', {'entryId': recurringId, 'occurrenceDate': today.iso}),
      invalidParams('occurrenceDate requires a recurring status change'),
    );
    await expectLater(
      call('plan.update', {'entryId': recurringId, 'date': '2026-11-11', 'occurrenceDate': today.iso}),
      invalidParams('occurrenceDate requires a recurring status change'),
    );
    expect((await repository.watchEntryCompletions().first)[recurringId] ?? const <LocalDate>{}, isEmpty);
  });

  test('repository validation failures propagate and leave every row untouched', () async {
    final a = Entry(
      id: 'entry-a',
      spaceId: 'personal',
      title: 'A',
      date: today,
      allDay: true,
      createdAt: now,
      updatedAt: now,
    );
    final b = Entry(
      id: 'entry-b',
      spaceId: 'personal',
      title: 'B',
      date: today,
      allDay: true,
      createdAt: now,
      updatedAt: now,
    );
    await repository.saveEntry(a);
    await repository.saveEntry(b);
    await repository.saveRemindersForEntry(a.id, const [
      Reminder(id: 'shared-reminder', entryId: 'entry-a', offsetMinutes: 30),
    ]);

    await expectLater(
      call('plan.update', {
        'entryId': b.id,
        'title': 'Changed',
        'reminders': [
          {'id': 'shared-reminder', 'offsetMinutes': 5},
        ],
      }),
      throwsA(isA<StateError>()),
    );

    expect((await repository.readEntry(b.id))!.title, 'B');
    expect(await repository.readRemindersForEntry(b.id), isEmpty);
    expect(afterWriteCalls, isEmpty);
  });

  test('read-only imports reject every write path', () async {
    final imported = Entry(
      id: 'imported',
      spaceId: 'work',
      title: 'Imported',
      date: today,
      allDay: true,
      readOnly: true,
      source: 'ics',
      externalId: 'external-1',
      createdAt: now,
      updatedAt: now,
    );
    await repository.saveImportedEntry(imported);

    for (final callFuture in [
      call('plan.update', {'entryId': imported.id, 'title': 'Changed'}),
      call('plan.complete', {'entryId': imported.id}),
      call('plan.delete', {'entryId': imported.id}),
      call('plan.reminders.set', {'entryId': imported.id, 'reminders': <Object?>[]}),
      call('time.start', {'entryId': imported.id}),
    ]) {
      await expectLater(callFuture, invalidParams('This entry is read-only'));
    }

    final stored = await repository.readEntry(imported.id);
    expect(stored!.title, 'Imported');
    expect(stored.deletedAt, isNull);
    expect(afterWriteCalls, isEmpty);
  });

  test('time.start, time.stop and time.finish resolve occurrences and reject invalid states', () async {
    final created = await call('plan.create', {
      'title': 'Focus',
      'spaceId': 'personal',
      'date': today.iso,
      'startMinute': 600,
      'reminders': <Object?>[],
    });
    final entryId = created['id'] as String;

    final started = await call('time.start', {'entryId': entryId, 'occurrenceDate': today.iso});
    expect(started['started'], isTrue);
    final resumed = await call('time.start', {'entryId': entryId});
    expect(resumed['id'], started['id']);

    final stopped = await call('time.stop', {'entryId': entryId});
    expect(stopped['stopped'], isTrue);
    expect((await repository.readEntry(entryId))!.endMinute, isNull);

    await call('time.start', {'entryId': entryId});
    final finished = await call('time.finish', {'entryId': entryId});
    expect(finished['finished'], isTrue);
    final finishedEntry = await repository.readEntry(entryId);
    expect(finishedEntry!.endMinute, 780);
    expect(finishedEntry.status, EntryStatus.open);
    expect(await database.readOpenTimeEntry(entryId), isNull);

    await expectLater(
      call('time.start', {'entryId': entryId}),
      invalidParams('Scheduled entries cannot be time-tracked'),
    );

    final completedTask = await call('plan.create', {
      'title': 'Done task',
      'spaceId': 'personal',
      'date': today.iso,
      'reminders': <Object?>[],
    });
    final completedId = completedTask['id'] as String;
    await call('plan.complete', {'entryId': completedId});
    await expectLater(
      call('time.start', {'entryId': completedId}),
      invalidParams('Completed or cancelled entries cannot be time-tracked'),
    );

    final recurringId = await createWeekly(spaceId: 'personal', allDay: false, startMinute: 600);
    await expectLater(
      call('time.start', {'entryId': recurringId, 'occurrenceDate': '2026-11-11'}),
      invalidParams('occurrenceDate is not a real occurrence of this series'),
    );
    await call('time.start', {'entryId': recurringId, 'occurrenceDate': today.iso});
    await call('time.stop', {'entryId': recurringId, 'occurrenceDate': today.iso});
    await call('plan.complete', {'entryId': recurringId, 'occurrenceDate': today.iso});
    await expectLater(
      call('time.start', {'entryId': recurringId, 'occurrenceDate': today.iso}),
      invalidParams('Completed occurrences cannot be time-tracked'),
    );
  });

  test('maintenance completion defaults performedOn to today and returns the next date', () async {
    final created = await call('plan.create', {
      'title': 'Replace filter',
      'spaceId': 'home',
      'date': today.iso,
      'allDay': true,
      'repeatAfterCompletionDays': 7,
      'reminders': <Object?>[],
    });
    final entryId = created['id'] as String;

    final completed = await call('plan.complete', {'entryId': entryId});
    expect(completed['completed'], isTrue);
    expect(completed['nextDate'], '2026-11-16');
    final stored = await repository.readEntry(entryId);
    expect(stored!.date, LocalDate(2026, 11, 16));
    expect(stored.lastCompletedAt, isNotNull);
    expect(stored.status, EntryStatus.open);
    expect(stored.repeatAfterCompletionDays, 7);

    await expectLater(
      call('plan.uncomplete', {'entryId': entryId}),
      invalidParams('A maintenance service cannot be uncompleted; reschedule it instead'),
    );
  });

  test('endDate spans survive date edits and delete returns the persisted row', () async {
    final created = await call('plan.create', {
      'title': 'Trip',
      'spaceId': 'personal',
      'date': '2026-11-10',
      'endDate': '2026-11-12',
      'allDay': true,
      'reminders': <Object?>[],
    });
    final entryId = created['id'] as String;
    expect(entryOf(created)['endDate'], '2026-11-12');

    await call('plan.update', {'entryId': entryId, 'date': '2026-11-11'});
    var stored = await repository.readEntry(entryId);
    expect(stored!.date, LocalDate(2026, 11, 11));
    expect(stored.endDate, LocalDate(2026, 11, 13));

    await call('plan.update', {'entryId': entryId, 'endDate': null});
    stored = await repository.readEntry(entryId);
    expect(stored!.endDate, isNull);

    final first = await call('plan.delete', {'entryId': entryId});
    expect(first['deleted'], isTrue);
    expect((first['entry'] as Map)['deletedAt'], isNotNull);
    await expectLater(call('plan.delete', {'entryId': entryId}), invalidParams('Unknown entryId: $entryId'));
    await expectLater(call('plan.get', {'entryId': entryId}), invalidParams('Unknown entryId: $entryId'));
  });

  test('lists paginate, filter ownership and search persisted entries', () async {
    for (final title in ['Task A', 'Task B', 'Task C']) {
      await call('plan.create', {
        'title': title,
        'spaceId': 'personal',
        'date': today.iso,
        'allDay': true,
        'reminders': <Object?>[],
      });
    }
    await call('plan.create', {
      'title': 'Work task',
      'spaceId': 'work',
      'date': today.iso,
      'allDay': true,
      'reminders': <Object?>[],
    });

    final first = await call('plan.open', {'limit': 2, 'spaceId': 'personal'});
    expect((first['entries'] as List), hasLength(2));
    expect(first['total'], 3);
    expect(first['nextCursor'], isNotNull);

    final second = await call('plan.open', {
      'limit': 2,
      'spaceId': 'personal',
      'cursor': first['nextCursor'],
    });
    expect((second['entries'] as List), hasLength(1));
    expect(second['total'], 3);
    expect(second['nextCursor'], isNull);

    final range = await call('plan.range', {'start': today.iso, 'end': today.iso, 'spaceId': 'personal'});
    expect(range['total'], 3);
    expect((range['entries'] as List), hasLength(3));

    final search = await call('plan.search', {'query': 'Task A'});
    expect(search['total'], 1);
    expect(((search['entries'] as List).single as Map)['title'], 'Task A');
    expect(search['truncated'], isFalse);

    await expectLater(call('plan.get', {'entryId': 'missing'}), invalidParams('Unknown entryId: missing'));
    await expectLater(
      call('plan.range', {'start': '2026-11-09', 'end': '2025-11-09'}),
      invalidParams('Invalid start/end range'),
    );
  });
}

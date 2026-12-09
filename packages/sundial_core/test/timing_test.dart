import 'package:sundial_core/sundial_core.dart';
import 'package:test/test.dart';

void main() {
  final day = LocalDate.parse('2026-11-09');
  final now = DateTime.utc(2026, 11, 9, 12);
  const zone = 'Europe/Madrid';

  Entry build({int? start, int? end, bool allDay = false}) => Entry(
    id: 'one',
    spaceId: 'work',
    title: 'Task',
    date: allDay ? null : day,
    allDay: allDay,
    startMinute: allDay ? null : start,
    endMinute: allDay ? null : end,
    timeZone: allDay || (start == null && end == null) ? null : zone,
    createdAt: now,
    updatedAt: now,
  );

  test('a start and end make a scheduled entry', () {
    final entry = build(start: 9 * 60, end: 10 * 60);
    expect(entry.timing, EntryTiming.scheduled);
    expect(entry.startAt, isNotNull);
    expect(entry.endAt, isNotNull);
  });

  test('a start without an end is a clock-in task', () {
    final entry = build(start: 9 * 60);
    expect(entry.timing, EntryTiming.clockIn);
    expect(entry.isClockInTask, isTrue);
    expect(entry.startAt, isNotNull);
    expect(entry.endAt, isNull);
  });

  test('an end without a start is a deadline', () {
    final entry = build(end: 18 * 60);
    expect(entry.timing, EntryTiming.deadline);
    expect(entry.isDeadline, isTrue);
    expect(entry.startAt, isNull);
    expect(entry.endAt, isNotNull);
  });

  test('no start or end is an anytime task', () {
    final entry = build();
    expect(entry.timing, EntryTiming.anytime);
    expect(entry.isAnytime, isTrue);
    expect(entry.startAt, isNull);
    expect(entry.endAt, isNull);
  });

  test('a planned all-day task without a due date stays non-urgent', () {
    final entry = Entry(
      id: 'shopping',
      spaceId: 'home',
      title: 'Buy groceries',
      date: day,
      allDay: true,
      priority: EntryPriority.low,
      createdAt: now,
      updatedAt: now,
    );
    expect(entry.dueDayFor(), isNull);
    expect(deadlineUrgency(entry, now, today: day), DeadlineUrgency.none);
    expect(effectivePriority(entry, now, today: day), EntryPriority.low);
  });

  test('an explicit due date drives day-level urgency', () {
    final dueToday = Entry(
      id: 'mothers-day',
      spaceId: 'personal',
      title: "Mother's Day",
      date: day,
      dueDate: day,
      allDay: true,
      createdAt: now,
      updatedAt: now,
    );
    expect(dueToday.isDueOn(day), isTrue);
    expect(deadlineUrgency(dueToday, now, today: day), DeadlineUrgency.high);
    expect(effectivePriority(dueToday, now, today: day), EntryPriority.high);

    final overdue = dueToday.copyWith(dueDate: day.addDays(-1));
    expect(deadlineUrgency(overdue, now, today: day), DeadlineUrgency.high);

    final tomorrow = dueToday.copyWith(dueDate: day.addDays(1));
    expect(deadlineUrgency(tomorrow, now, today: day), DeadlineUrgency.medium);

    final later = dueToday.copyWith(dueDate: day.addDays(4));
    expect(deadlineUrgency(later, now, today: day), DeadlineUrgency.none);
  });

  test('a recurring due date follows each occurrence offset', () {
    final series = Entry(
      id: 'report',
      spaceId: 'work',
      title: 'Weekly report',
      date: day,
      dueDate: day.addDays(2),
      allDay: true,
      recurrence: const RecurrenceRule(frequency: RecurrenceFrequency.weekly),
      createdAt: now,
      updatedAt: now,
    );
    final next = day.addDays(7);
    expect(series.dueDayFor(occurrenceDate: day), day.addDays(2));
    expect(series.dueDayFor(occurrenceDate: next), next.addDays(2));
  });

  test('deadline urgency raises the effective priority', () {
    final dueSoon = build(end: 13 * 60);
    expect(deadlineUrgency(dueSoon, now), DeadlineUrgency.high);
    expect(effectivePriority(dueSoon, now), EntryPriority.high);

    final tomorrow = Entry(
      id: 'later',
      spaceId: 'work',
      title: 'Later',
      date: day.addDays(1),
      endMinute: 12 * 60,
      timeZone: zone,
      createdAt: now,
      updatedAt: now,
    );
    expect(deadlineUrgency(tomorrow, now), DeadlineUrgency.medium);
    expect(effectivePriority(tomorrow.copyWith(priority: EntryPriority.low), now), EntryPriority.medium);
  });

  test('expansion keeps clock-in, deadline and anytime tasks on their day', () {
    final entries = [build(start: 9 * 60), build(end: 17 * 60), build()];
    final occurrences = expandEntries(entries: entries, start: day, end: day, viewerTimeZone: zone);
    expect(occurrences, hasLength(3));
    expect(occurrences.where((item) => item.entry.isClockInTask), hasLength(1));
    expect(occurrences.where((item) => item.entry.isDeadline), hasLength(1));
    expect(occurrences.where((item) => item.entry.isAnytime), hasLength(1));
  });

  test('habit progress and streaks use the configured week start', () {
    final habit = Habit(
      id: 'walk',
      spaceId: 'personal',
      name: 'Walk',
      colorValue: 0xFF00AA00,
      targetCount: 3,
    );
    final completions = {day: 1, day.addDays(1): 1, day.addDays(2): 1};
    final today = day.addDays(2);
    expect(habit.weekProgress(completions, today, DateTime.monday), 3);
    expect(habit.streak(completions, today, weekStart: DateTime.monday), 1);

    // Sunday of the same week: the weekly target still qualifies as one week.
    final sunday = day.addDays(6);
    expect(habit.streak(completions, sunday, weekStart: DateTime.monday), 1);

    // A second qualifying week makes a two-week streak.
    final secondWeek = {...completions, day.addDays(7): 1, day.addDays(8): 1, day.addDays(9): 1};
    expect(habit.streak(secondWeek, day.addDays(13), weekStart: DateTime.monday), 2);
  });

  test('habit weekday schedules scope progress and skip off days', () {
    // Monday, Wednesday and Friday only.
    final habit = Habit(
      id: 'gym',
      spaceId: 'personal',
      name: 'Gym',
      colorValue: 0xFF00AA00,
      targetCount: 3,
      weekdays: const {1, 3, 5},
    );
    expect(habit.cleanTarget, 3);
    expect(habit.scheduledPerWeek, 3);
    expect(habit.isDaily, isTrue);

    final monday = LocalDate.parse('2026-11-09');
    final wednesday = monday.addDays(2);
    final friday = monday.addDays(4);
    final tuesday = monday.addDays(1);

    // A Tuesday check-in does not count towards a Mon/Wed/Fri habit.
    expect(habit.weekProgress({tuesday: 1}, monday, DateTime.monday), 0);
    expect(habit.weekProgress({monday: 1, wednesday: 1, friday: 1}, friday, DateTime.monday), 3);

    // Tuesday is skipped by the day streak instead of breaking it.
    expect(habit.streak({monday: 1, wednesday: 1}, wednesday, weekStart: DateTime.monday), 2);
    expect(habit.streak({monday: 1, wednesday: 1}, tuesday, weekStart: DateTime.monday), 1);

    // A lighter target keeps a weekly streak.
    final twice = Habit(
      id: 'run',
      spaceId: 'personal',
      name: 'Run',
      colorValue: 0xFF00AA00,
      targetCount: 2,
      weekdays: const {1, 3, 5},
    );
    expect(twice.isDaily, isFalse);
    expect(twice.streak({monday: 1, wednesday: 1}, friday, weekStart: DateTime.monday), 1);
  });

  test('a monthly habit counts every check-in in the calendar month', () {
    final habit = Habit(
      id: 'card',
      spaceId: 'personal',
      name: 'Card',
      colorValue: 0xFF00AA00,
      targetCount: 7,
      targetPeriod: HabitTargetPeriod.month,
    );
    final november = LocalDate.parse('2026-11-01');
    final completions = {
      november: 2,
      november.addDays(1): 1,
      november.addDays(2): 1,
      november.addDays(30): 1,
    };

    expect(habit.cleanTarget, 7);
    expect(habit.isDaily, isFalse);
    expect(habit.monthProgress(completions, november), 4);
    expect(habit.progress(completions, november), 4);
    expect(habit.progress(completions, november.addDays(30)), 1);
  });

  test('monthly streaks count consecutive qualifying months', () {
    final habit = Habit(
      id: 'card',
      spaceId: 'personal',
      name: 'Card',
      colorValue: 0xFF00AA00,
      targetCount: 2,
      targetPeriod: HabitTargetPeriod.month,
    );
    final november = LocalDate.parse('2026-11-01');
    final october = november.addMonths(-1);
    final september = october.addMonths(-1);
    final completions = {november: 2, october: 1, october.addDays(20): 1, september: 2};
    expect(habit.streak(completions, november.addDays(20)), 3);

    // A month still in progress does not break the previous run.
    final priorOnly = {october: 2, september: 2};
    expect(habit.streak(priorOnly, november.addDays(20)), 2);
  });

  test('habit targets scale to the visible range', () {
    final weekly = Habit(id: 'walk', spaceId: 'personal', name: 'Walk', colorValue: 0, targetCount: 3);
    final monthly = Habit(
      id: 'card',
      spaceId: 'personal',
      name: 'Card',
      colorValue: 0,
      targetCount: 7,
      targetPeriod: HabitTargetPeriod.month,
    );
    final start = LocalDate.parse('2026-11-01');
    final end = LocalDate.parse('2026-11-30');

    expect(weekly.targetForRange(start, end), closeTo(3 * 30 / 7, 0.001));
    expect(monthly.targetForRange(start, end), closeTo(7, 0.001));
    expect(monthly.targetForRange(start, end.addDays(31)), closeTo(14, 0.001));
  });

  test('habit weekdays round-trip through storage', () {
    expect(Habit.parseWeekdays('5,1,3'), {1, 3, 5});
    expect(Habit.parseWeekdays(''), {1, 2, 3, 4, 5, 6, 7});
    expect(Habit.parseWeekdays('0,8,2'), {2});
    const habit = Habit(id: 'x', spaceId: 'personal', name: 'X', colorValue: 0, weekdays: {3, 1, 5});
    expect(habit.weekdaysKey, '1,3,5');
  });

  test('maintenance due dates follow the service anchor', () {
    final today = LocalDate.parse('2026-11-09');
    final due = LocalDate.parse('2026-12-09');

    // Serviced dates win over the old due date.
    expect(
      nextMaintenanceDue(
        lastServiced: LocalDate.parse('2026-11-01'),
        currentDue: due,
        currentInterval: 30,
        interval: 90,
        today: today,
      ),
      LocalDate.parse('2027-01-30'),
    );

    // Never serviced: changing the interval keeps the anchor, not a second
    // interval on top of the existing due date.
    expect(
      nextMaintenanceDue(currentDue: due, currentInterval: 30, interval: 60, today: today),
      LocalDate.parse('2027-01-08'),
    );

    // A new gadget counts from today.
    expect(nextMaintenanceDue(interval: 30, today: today), LocalDate.parse('2026-12-09'));

    // A broken interval falls back to one day.
    expect(nextMaintenanceDue(interval: 0, today: today), today.addDays(1));
  });
}

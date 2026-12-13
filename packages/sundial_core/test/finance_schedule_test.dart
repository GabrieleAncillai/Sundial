import 'package:sundial_core/sundial_core.dart';
import 'package:test/test.dart';

void main() {
  LocalDate date(String value) => LocalDate.parse(value);

  FinanceSchedule monthlyDayOne(FinanceWindow window) => FinanceSchedule(
    recurrence: const RecurrenceRule(frequency: RecurrenceFrequency.monthly, monthDay: 1),
    anchor: date('2027-01-01'),
    window: window,
  );

  test('expands monthly occurrences with their windows', () {
    final schedule = monthlyDayOne(const FinanceWindow.dayOfMonth(11));
    final occurrences = schedule.occurrencesBetween(date('2027-01-01'), date('2027-03-01'));
    expect(occurrences, [
      const FinanceOccurrenceDate(dueDate: LocalDate(2027, 1, 1), closes: LocalDate(2027, 1, 11)),
      const FinanceOccurrenceDate(dueDate: LocalDate(2027, 2, 1), closes: LocalDate(2027, 2, 11)),
      const FinanceOccurrenceDate(dueDate: LocalDate(2027, 3, 1), closes: LocalDate(2027, 3, 11)),
    ]);
  });

  test('clamps a day-31 rule and its window', () {
    final schedule = FinanceSchedule(
      recurrence: const RecurrenceRule(frequency: RecurrenceFrequency.monthly, monthDay: 31),
      anchor: date('2027-01-31'),
      window: const FinanceWindow.dayOfMonth(31),
    );
    final occurrences = schedule.occurrencesBetween(date('2027-01-01'), date('2027-03-31'));
    expect(occurrences.map((o) => o.dueDate.iso), ['2027-01-31', '2027-02-28', '2027-03-31']);
    expect(occurrences[1].closes, date('2027-02-28'));
  });

  test('respects until and count', () {
    final schedule = FinanceSchedule(
      recurrence: const RecurrenceRule(
        frequency: RecurrenceFrequency.monthly,
        monthDay: 1,
        until: LocalDate(2027, 2, 15),
      ),
      anchor: date('2027-01-01'),
      window: const FinanceWindow.none(),
    );
    expect(schedule.occurrencesBetween(date('2027-01-01'), date('2027-12-31')).length, 2);

    final counted = FinanceSchedule(
      recurrence: const RecurrenceRule(frequency: RecurrenceFrequency.monthly, monthDay: 1, count: 3),
      anchor: date('2027-01-01'),
      window: const FinanceWindow.none(),
    );
    expect(counted.occurrencesBetween(date('2027-01-01'), date('2027-12-31')).length, 3);
  });

  test('days-after windows follow the due date', () {
    final schedule = monthlyDayOne(const FinanceWindow.daysAfter(10));
    final occurrence = schedule.occurrencesBetween(date('2027-01-01'), date('2027-01-01')).single;
    expect(occurrence.dueDate, date('2027-01-01'));
    expect(occurrence.closes, date('2027-01-10'));
    expect(occurrence.hasWindow, isTrue);
  });

  test('next occurrence skips a closed window', () {
    final schedule = monthlyDayOne(const FinanceWindow.dayOfMonth(11));
    final next = schedule.nextOnOrAfter(date('2027-01-20'));
    expect(next?.dueDate, date('2027-02-01'));
    expect(next?.closes, date('2027-02-11'));
  });

  test('the same day is still open', () {
    final schedule = monthlyDayOne(const FinanceWindow.dayOfMonth(11));
    final next = schedule.nextOnOrAfter(date('2027-01-11'));
    expect(next?.dueDate, date('2027-01-01'));
  });

  test('a rule with no future occurrence returns null', () {
    final schedule = FinanceSchedule(
      recurrence: const RecurrenceRule(
        frequency: RecurrenceFrequency.monthly,
        monthDay: 1,
        until: LocalDate(2027, 1, 5),
      ),
      anchor: date('2027-01-01'),
      window: const FinanceWindow.none(),
    );
    expect(schedule.nextOnOrAfter(date('2027-06-01')), isNull);
  });
}

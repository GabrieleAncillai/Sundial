import 'package:sundial_core/sundial_core.dart';
import 'package:test/test.dart';

void main() {
  final monday = LocalDate.parse('2026-11-09');
  final wednesday = LocalDate.parse('2026-11-11');
  final friday = LocalDate.parse('2026-11-13');

  group('daily', () {
    test('every day matches the anchor and the next days', () {
      const rule = RecurrenceRule(frequency: RecurrenceFrequency.daily);
      expect(rule.occursOn(monday, monday), isTrue);
      expect(rule.occursOn(monday.addDays(1), monday), isTrue);
      expect(rule.occursOn(monday.addDays(-1), monday), isFalse);
    });

    test('an interval skips days', () {
      const rule = RecurrenceRule(frequency: RecurrenceFrequency.daily, interval: 3);
      expect(rule.occursOn(monday.addDays(3), monday), isTrue);
      expect(rule.occursOn(monday.addDays(2), monday), isFalse);
    });
  });

  group('weekly', () {
    test('matches the selected weekdays', () {
      const rule = RecurrenceRule(frequency: RecurrenceFrequency.weekly, weekdays: {1, 3, 5});
      expect(rule.occursOn(monday, monday), isTrue);
      expect(rule.occursOn(wednesday, monday), isTrue);
      expect(rule.occursOn(friday, monday), isTrue);
      expect(rule.occursOn(monday.addDays(1), monday), isFalse);
    });

    test('an interval skips whole weeks', () {
      const rule = RecurrenceRule(frequency: RecurrenceFrequency.weekly, interval: 2, weekdays: {1});
      expect(rule.occursOn(monday.addDays(14), monday), isTrue);
      expect(rule.occursOn(monday.addDays(7), monday), isFalse);
    });
  });

  group('monthly', () {
    test('a 31st rule clamps to the end of shorter months', () {
      final january = LocalDate.parse('2026-01-31');
      const rule = RecurrenceRule(frequency: RecurrenceFrequency.monthly, interval: 1, monthDay: 31);
      expect(rule.occursOn(LocalDate.parse('2026-02-28'), january), isTrue);
      expect(rule.occursOn(LocalDate.parse('2026-03-31'), january), isTrue);
      expect(rule.occursOn(LocalDate.parse('2026-04-30'), january), isTrue);
      expect(rule.occursOn(LocalDate.parse('2026-03-30'), january), isFalse);
    });
  });

  group('yearly', () {
    test('a leap-day anniversary falls on the 28th in normal years', () {
      final leapDay = LocalDate.parse('2024-02-29');
      const rule = RecurrenceRule(frequency: RecurrenceFrequency.yearly);
      expect(rule.occursOn(LocalDate.parse('2025-02-28'), leapDay), isTrue);
      expect(rule.occursOn(LocalDate.parse('2026-02-28'), leapDay), isTrue);
      expect(rule.occursOn(LocalDate.parse('2028-02-29'), leapDay), isTrue);
      expect(rule.occursOn(LocalDate.parse('2025-03-01'), leapDay), isFalse);
    });
  });

  group('bounds', () {
    test('until is inclusive', () {
      final rule = RecurrenceRule(frequency: RecurrenceFrequency.daily, until: LocalDate.parse('2026-11-11'));
      expect(rule.occursOn(LocalDate.parse('2026-11-11'), monday), isTrue);
      expect(rule.occursOn(LocalDate.parse('2026-11-12'), monday), isFalse);
    });

    test('count includes the anchor', () {
      const rule = RecurrenceRule(frequency: RecurrenceFrequency.daily, count: 3);
      expect(rule.occursOn(monday, monday), isTrue);
      expect(rule.occursOn(monday.addDays(2), monday), isTrue);
      expect(rule.occursOn(monday.addDays(3), monday), isFalse);
    });

    test('weekly count respects a mid-week anchor and selected days', () {
      const rule = RecurrenceRule(frequency: RecurrenceFrequency.weekly, weekdays: {1, 3, 5}, count: 4);
      expect(rule.occursOn(wednesday, wednesday), isTrue); // 1
      expect(rule.occursOn(friday, wednesday), isTrue); // 2
      expect(rule.occursOn(monday.addDays(7), wednesday), isTrue); // 3
      expect(rule.occursOn(wednesday.addDays(7), wednesday), isTrue); // 4
      expect(rule.occursOn(friday.addDays(7), wednesday), isFalse);
    });

    test('weekly count with an interval counts only matching weeks', () {
      const rule = RecurrenceRule(
        frequency: RecurrenceFrequency.weekly,
        interval: 2,
        weekdays: {1},
        count: 2,
      );
      expect(rule.occursOn(monday, monday), isTrue);
      expect(rule.occursOn(monday.addDays(7), monday), isFalse);
      expect(rule.occursOn(monday.addDays(14), monday), isTrue);
      expect(rule.occursOn(monday.addDays(28), monday), isFalse);
    });

    test('a long-running count rule expands a year quickly', () {
      final anchor = LocalDate.parse('2000-01-01');
      const rule = RecurrenceRule(frequency: RecurrenceFrequency.daily, count: 1000000);
      final start = LocalDate.parse('2026-01-01');
      final stopwatch = Stopwatch()..start();
      final result = rule.occurrencesBetween(start, start.addDays(365), anchor);
      stopwatch.stop();
      expect(result, hasLength(366));
      expect(stopwatch.elapsedMilliseconds, lessThan(1000));
    });
  });

  group('containsOccurrence', () {
    test('respects the anchor and count', () {
      const rule = RecurrenceRule(frequency: RecurrenceFrequency.daily, count: 3);
      expect(rule.containsOccurrence(monday.addDays(-1), monday), isFalse);
      expect(rule.containsOccurrence(monday, monday), isTrue);
      expect(rule.containsOccurrence(monday.addDays(2), monday), isTrue);
      expect(rule.containsOccurrence(monday.addDays(3), monday), isFalse);
    });

    test('treats until as inclusive', () {
      final rule = RecurrenceRule(frequency: RecurrenceFrequency.daily, until: wednesday);
      expect(rule.containsOccurrence(wednesday, monday), isTrue);
      expect(rule.containsOccurrence(friday, monday), isFalse);
    });

    test('skip dates suppress regular and overridden occurrences', () {
      final rule = RecurrenceRule(
        frequency: RecurrenceFrequency.daily,
        skipDates: {wednesday},
        overrides: [RecurrenceOverride(date: wednesday, dateOverride: friday)],
      );
      expect(rule.containsOccurrence(wednesday, monday), isFalse);
    });

    test('keys a moved override by its original date', () {
      final rule = RecurrenceRule(
        frequency: RecurrenceFrequency.weekly,
        overrides: [RecurrenceOverride(date: monday, dateOverride: monday.addDays(1))],
      );
      expect(rule.containsOccurrence(monday, monday), isTrue);
      expect(rule.containsOccurrence(monday.addDays(1), monday), isFalse);
    });

    test('an override identifies an occurrence beyond count and until', () {
      final nextMonday = monday.addDays(7);
      final rule = RecurrenceRule(
        frequency: RecurrenceFrequency.weekly,
        count: 1,
        until: monday,
        overrides: [RecurrenceOverride(date: nextMonday)],
      );
      expect(rule.occursOn(nextMonday, monday), isFalse);
      expect(rule.containsOccurrence(nextMonday, monday), isTrue);
    });
  });

  group('occurrence edits', () {
    test('withOverride appends a new original date in order', () {
      const rule = RecurrenceRule(
        frequency: RecurrenceFrequency.daily,
        overrides: [
          RecurrenceOverride(date: LocalDate(2026, 11, 9), title: 'First'),
          RecurrenceOverride(date: LocalDate(2026, 11, 11), title: 'Second'),
        ],
      );
      const added = RecurrenceOverride(date: LocalDate(2026, 11, 13), title: 'Third');
      final updated = rule.withOverride(added);
      expect(updated.overrides.map((override) => override.date), [monday, wednesday, friday]);
      expect(updated.overrides.last.title, 'Third');
      expect(rule.overrides, hasLength(2));
    });

    test('withOverride replaces by original date without reordering', () {
      final rule = RecurrenceRule(
        frequency: RecurrenceFrequency.daily,
        overrides: [
          RecurrenceOverride(date: monday, title: 'Original'),
          RecurrenceOverride(date: wednesday, title: 'Keep'),
        ],
      );
      final replacement = RecurrenceOverride(date: monday, dateOverride: friday, title: 'Replacement');
      final updated = rule.withOverride(replacement);
      expect(updated.overrides.map((override) => override.date), [monday, wednesday]);
      expect(updated.overrides.first.effectiveDate, friday);
      expect(updated.overrides.first.title, 'Replacement');
      expect(updated.overrides[1].title, 'Keep');
      expect(rule.overrides.first.title, 'Original');
    });

    test('withoutOverride removes by original date, not moved date', () {
      final rule = RecurrenceRule(
        frequency: RecurrenceFrequency.daily,
        overrides: [
          RecurrenceOverride(date: monday, dateOverride: monday.addDays(1), title: 'Moved'),
          RecurrenceOverride(date: wednesday, title: 'Keep'),
        ],
      );
      final updated = rule.withoutOverride(monday);
      expect(updated.overrides.map((override) => override.date), [wednesday]);
      expect(updated.overrides.single.title, 'Keep');
      expect(rule.withoutOverride(monday.addDays(1)).overrides, hasLength(2));
      expect(rule.overrides, hasLength(2));
    });

    test('withSkipDate adds and removes EXDATE without mutating the rule', () {
      final rule = RecurrenceRule(frequency: RecurrenceFrequency.daily, skipDates: {LocalDate(2026, 11, 11)});
      final skipped = rule.withSkipDate(friday, skipped: true);
      expect(skipped.skipDates, {wednesday, friday});
      expect(skipped.withSkipDate(friday, skipped: true).skipDates, {wednesday, friday});
      expect(skipped.withSkipDate(friday, skipped: false).skipDates, {wednesday});
      expect(rule.skipDates, {wednesday});
    });
  });

  group('helpers', () {
    test('nextOnOrAfter finds the next match', () {
      const rule = RecurrenceRule(frequency: RecurrenceFrequency.weekly, weekdays: {1, 3, 5});
      expect(rule.nextOnOrAfter(monday.addDays(1), monday), wednesday);
      expect(rule.nextOnOrAfter(monday, monday), monday);
    });

    test('nextOnOrAfter returns null after until', () {
      final rule = RecurrenceRule(frequency: RecurrenceFrequency.daily, until: LocalDate.parse('2026-11-10'));
      expect(rule.nextOnOrAfter(LocalDate.parse('2026-11-11'), monday), isNull);
    });

    test('occurrencesBetween expands a range', () {
      const rule = RecurrenceRule(frequency: RecurrenceFrequency.weekly, weekdays: {1, 3, 5});
      final result = rule.occurrencesBetween(monday, LocalDate.parse('2026-11-15'), monday);
      expect(result, [monday, wednesday, friday]);
    });

    test('JSON round-trips', () {
      final rule = RecurrenceRule(
        frequency: RecurrenceFrequency.weekly,
        interval: 2,
        weekdays: {1, 5},
        until: LocalDate.parse('2027-01-01'),
        count: 10,
      );
      final restored = RecurrenceRule.fromJson(rule.toJson());
      expect(restored.frequency, rule.frequency);
      expect(restored.interval, rule.interval);
      expect(restored.weekdays, rule.weekdays);
      expect(restored.until, rule.until);
      expect(restored.count, rule.count);
    });

    test('a readable description is available', () {
      const rule = RecurrenceRule(frequency: RecurrenceFrequency.weekly, weekdays: {1, 3});
      expect(rule.describe(), 'Every week on Mon, Wed');
    });

    test('rejects malformed JSON values instead of asserting later', () {
      for (final payload in <Map<String, Object?>>[
        {'frequency': 'daily', 'interval': 0},
        {'frequency': 'monthly', 'monthDay': 0},
        {'frequency': 'daily', 'count': 0},
        {
          'frequency': 'weekly',
          'weekdays': [0],
        },
        {
          'frequency': 'monthly',
          'ordinalWeekdays': [
            {'weekday': 8, 'ordinal': 1},
          ],
        },
        {
          'frequency': 'daily',
          'overrides': [
            {'date': '2026-11-09', 'startMinute': -1},
          ],
        },
        {
          'frequency': 'daily',
          'overrides': [
            {'date': '2026-11-09', 'endMinute': 3000},
          ],
        },
      ]) {
        expect(() => RecurrenceRule.fromJson(payload), throwsFormatException);
      }
    });
  });

  group('advanced rules', () {
    final november = LocalDate.parse('2026-11-01');

    test('the first Monday of each month matches', () {
      const rule = RecurrenceRule(
        frequency: RecurrenceFrequency.monthly,
        ordinalWeekdays: [WeekdayOrdinal(weekday: DateTime.monday, ordinal: 1)],
      );
      expect(rule.occursOn(LocalDate.parse('2026-11-02'), november), isTrue);
      expect(rule.occursOn(LocalDate.parse('2026-12-07'), november), isTrue);
      expect(rule.occursOn(LocalDate.parse('2026-11-09'), november), isFalse);
    });

    test('the last Friday of each month matches', () {
      const rule = RecurrenceRule(
        frequency: RecurrenceFrequency.monthly,
        ordinalWeekdays: [WeekdayOrdinal(weekday: DateTime.friday, ordinal: -1)],
      );
      expect(rule.occursOn(LocalDate.parse('2026-11-27'), november), isTrue);
      expect(rule.occursOn(LocalDate.parse('2026-12-25'), november), isTrue);
      expect(rule.occursOn(LocalDate.parse('2026-11-20'), november), isFalse);
    });

    test('a negative month day counts from the end', () {
      const rule = RecurrenceRule(frequency: RecurrenceFrequency.monthly, monthDay: -1);
      expect(rule.occursOn(LocalDate.parse('2026-11-30'), november), isTrue);
      expect(rule.occursOn(LocalDate.parse('2026-12-31'), november), isTrue);
      expect(rule.occursOn(LocalDate.parse('2027-02-28'), november), isTrue);
      expect(rule.occursOn(LocalDate.parse('2026-11-29'), november), isFalse);
    });

    test('BYSETPOS picks the last weekday of the month', () {
      const rule = RecurrenceRule(
        frequency: RecurrenceFrequency.monthly,
        weekdays: {1, 2, 3, 4, 5},
        setPositions: [-1],
      );
      expect(rule.occursOn(LocalDate.parse('2026-11-30'), november), isTrue);
      expect(rule.occursOn(LocalDate.parse('2026-12-31'), november), isTrue);
      expect(rule.occursOn(LocalDate.parse('2026-11-27'), november), isFalse);
    });

    test('skip dates remove single occurrences', () {
      final rule = RecurrenceRule(frequency: RecurrenceFrequency.daily, skipDates: {LocalDate(2026, 11, 11)});
      expect(rule.occursOn(LocalDate.parse('2026-11-10'), monday), isTrue);
      expect(rule.occursOn(LocalDate.parse('2026-11-11'), monday), isFalse);
      expect(rule.occursOn(LocalDate.parse('2026-11-12'), monday), isTrue);
    });

    test('advanced rules and exceptions survive JSON', () {
      final rule = RecurrenceRule(
        frequency: RecurrenceFrequency.monthly,
        ordinalWeekdays: const [WeekdayOrdinal(weekday: DateTime.friday, ordinal: -1)],
        skipDates: {LocalDate.parse('2026-12-25')},
        overrides: [
          RecurrenceOverride(
            date: LocalDate.parse('2026-11-27'),
            dateOverride: LocalDate.parse('2026-11-28'),
            startMinute: 18 * 60,
            endMinute: 20 * 60,
            title: 'Moved dinner',
          ),
        ],
      );
      final restored = RecurrenceRule.fromJson(rule.toJson());
      expect(restored.ordinalWeekdays.single.ordinal, -1);
      expect(restored.skipDates, {LocalDate.parse('2026-12-25')});
      expect(restored.overrides.single.effectiveDate, LocalDate.parse('2026-11-28'));
      expect(restored.overrides.single.title, 'Moved dinner');
    });
  });
}

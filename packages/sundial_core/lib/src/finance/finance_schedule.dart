/// Expanding a recurring obligation into dated occurrences.
library;

import '../local_date.dart';
import '../recurrence.dart';
import 'finance_window.dart';

/// One dated occurrence of a recurring payment.
class FinanceOccurrenceDate {
  const FinanceOccurrenceDate({required this.dueDate, required this.closes});

  /// The day the money is expected.
  final LocalDate dueDate;

  /// The last day it can be paid. Equal to [dueDate] for a same-day window.
  final LocalDate closes;

  bool get hasWindow => closes.isAfter(dueDate);

  bool isOpenOn(LocalDate date) => date.isOnOrAfter(dueDate) && date.isOnOrBefore(closes);

  bool isOverdueOn(LocalDate date) => date.isAfter(closes);

  @override
  bool operator ==(Object other) =>
      other is FinanceOccurrenceDate && other.dueDate == dueDate && other.closes == closes;

  @override
  int get hashCode => Object.hash(dueDate, closes);

  @override
  String toString() => '$dueDate..$closes';
}

/// A recurrence plus the window rule that applies to each occurrence.
///
/// The recurrence is the existing [RecurrenceRule], so monthly day clamping,
/// ordinal weekdays, `until`, `count` and skip dates behave exactly as they do
/// for planner entries. This class adds only the pay-by date.
class FinanceSchedule {
  const FinanceSchedule({required this.recurrence, required this.anchor, required this.window});

  final RecurrenceRule recurrence;

  /// The first date the rule may produce.
  final LocalDate anchor;

  final FinanceWindow window;

  /// Occurrences whose due date lands inside [start]..[end], inclusive.
  List<FinanceOccurrenceDate> occurrencesBetween(LocalDate start, LocalDate end) {
    final dates = recurrence.occurrencesBetween(start, end, anchor);
    return [
      for (final dueDate in dates)
        FinanceOccurrenceDate(dueDate: dueDate, closes: window.closeDateFor(dueDate)),
    ];
  }

  /// The next occurrence closing on or after [today], if any.
  FinanceOccurrenceDate? nextOnOrAfter(LocalDate today) {
    // A year of lookahead covers every supported cadence; a yearly rule anchored
    // today is found on day 365, and the loop exits on the first hit.
    final horizon = today.addDays(400);
    for (final occurrence in occurrencesBetween(today.addDays(-31), horizon)) {
      if (occurrence.closes.isOnOrAfter(today)) return occurrence;
    }
    return null;
  }
}

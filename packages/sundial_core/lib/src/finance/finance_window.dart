/// The payment window on a recurring obligation.
///
/// A condominium fee is due on the first of the month and can be paid up to ten
/// days later; a credit-card bill closes mid-month and is due at the end. The
/// window is part of the domain, not a UI hint: reminders, "overdue" and the
/// Today card all read it.
library;

import '../local_date.dart';

/// How a recurring obligation's pay-by date is derived from its due date.
enum FinanceWindowMode {
  /// Due and payable the same day.
  none,

  /// Due on its scheduled day, payable until [FinanceWindow.payByDay] of the
  /// same month. Short months clamp, and a day that precedes the due date is
  /// clamped up to the due date.
  dayOfMonth,

  /// Payable for [FinanceWindow.windowDays] days counting the due date
  /// (1 = same day).
  daysAfter,
}

/// A validated window rule.
class FinanceWindow {
  const FinanceWindow.none() : mode = FinanceWindowMode.none, payByDay = null, windowDays = null;

  const FinanceWindow.dayOfMonth(int this.payByDay)
    : mode = FinanceWindowMode.dayOfMonth,
      windowDays = null,
      assert(payByDay >= 1 && payByDay <= 31);

  const FinanceWindow.daysAfter(int this.windowDays)
    : mode = FinanceWindowMode.daysAfter,
      payByDay = null,
      assert(windowDays >= 1 && windowDays <= 365);

  final FinanceWindowMode mode;

  /// Day of the month the window closes on, for [FinanceWindowMode.dayOfMonth].
  final int? payByDay;

  /// Length of the window in days including the due date, for
  /// [FinanceWindowMode.daysAfter].
  final int? windowDays;

  /// The last day the obligation can be paid.
  LocalDate closeDateFor(LocalDate dueDate) {
    switch (mode) {
      case FinanceWindowMode.none:
        return dueDate;
      case FinanceWindowMode.dayOfMonth:
        final day = payByDay!;
        final lastDay = LocalDate(dueDate.year, dueDate.month, 1).daysInMonth;
        final clamped = day > lastDay ? lastDay : day;
        final close = LocalDate(dueDate.year, dueDate.month, clamped);
        // A window cannot close before it opens.
        return close.isBefore(dueDate) ? dueDate : close;
      case FinanceWindowMode.daysAfter:
        return dueDate.addDays(windowDays! - 1);
    }
  }

  /// Whether [date] falls inside the window that opens on [dueDate].
  bool contains(LocalDate date, LocalDate dueDate) =>
      date.isOnOrAfter(dueDate) && date.isOnOrBefore(closeDateFor(dueDate));

  /// Whether the window closed before [today] with the obligation unpaid.
  bool isOverdue(LocalDate today, LocalDate dueDate) => today.isAfter(closeDateFor(dueDate));

  /// A stable description for diagnostics; user-facing copy comes from l10n.
  String get debugLabel => switch (mode) {
    FinanceWindowMode.none => 'same day',
    FinanceWindowMode.dayOfMonth => 'until day $payByDay',
    FinanceWindowMode.daysAfter => '$windowDays days',
  };

  @override
  bool operator ==(Object other) =>
      other is FinanceWindow &&
      other.mode == mode &&
      other.payByDay == payByDay &&
      other.windowDays == windowDays;

  @override
  int get hashCode => Object.hash(mode, payByDay, windowDays);

  @override
  String toString() => 'FinanceWindow($debugLabel)';
}

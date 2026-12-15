/// Credit-card cycle rules: statement closing day (cut) and the grace period
/// (payment days after the cut). Pure date math plus a statement summary
/// derived from the ledger, so screens and tests share one definition.
library;

import '../local_date.dart';

/// Calendar rules for one credit card.
///
/// [statementDay] is the day of the month the billing cycle closes, clamped to
/// the month's last day (31 closes on 30 April and 28/29 February).
/// [paymentDays] is how many days after the cut the issuer gives to pay.
class CreditCardSchedule {
  const CreditCardSchedule({required this.statementDay, required this.paymentDays});

  final int statementDay;
  final int paymentDays;

  static const int minStatementDay = 1;
  static const int maxStatementDay = 31;
  static const int minPaymentDays = 1;
  static const int maxPaymentDays = 60;

  bool get isValid =>
      statementDay >= minStatementDay &&
      statementDay <= maxStatementDay &&
      paymentDays >= minPaymentDays &&
      paymentDays <= maxPaymentDays;

  static int daysInMonth(int year, int month) {
    if (month == 2) {
      final leap = (year % 4 == 0 && year % 100 != 0) || year % 400 == 0;
      return leap ? 29 : 28;
    }
    const days = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
    return days[month - 1];
  }

  /// The cut date in [year]-[month], clamping [statementDay] to the month.
  LocalDate cutDateForMonth(int year, int month) {
    final day = statementDay > daysInMonth(year, month) ? daysInMonth(year, month) : statementDay;
    return LocalDate(year, month, day);
  }

  /// The most recent cut date on or before [date].
  LocalDate lastCutOnOrBefore(LocalDate date) {
    final thisMonth = cutDateForMonth(date.year, date.month);
    if (!thisMonth.isAfter(date)) return thisMonth;
    if (date.month == 1) return cutDateForMonth(date.year - 1, 12);
    return cutDateForMonth(date.year, date.month - 1);
  }

  /// The first cut date strictly after [date].
  LocalDate nextCutAfter(LocalDate date) {
    final thisMonth = cutDateForMonth(date.year, date.month);
    if (thisMonth.isAfter(date)) return thisMonth;
    if (date.month == 12) return cutDateForMonth(date.year + 1, 1);
    return cutDateForMonth(date.year, date.month + 1);
  }

  /// The payment due date for a statement that closed on [cut].
  LocalDate dueDateForCut(LocalDate cut) => cut.addDays(paymentDays);
}

/// One ledger line, signed the way a balance moves: expenses are negative,
/// payments and refunds are positive.
class CardLedgerEntry {
  const CardLedgerEntry({required this.date, required this.deltaMinor});

  final LocalDate date;
  final int deltaMinor;
}

/// What a card account looks like on a given day.
///
/// The statement balance is what was owed when the last cycle closed; payments
/// made after the cut reduce [remainingStatementMinor] until it reaches zero.
/// Everything spent after the cut is [unbilledMinor] and lands on the next
/// statement. No interest is modelled.
class CreditCardSummary {
  const CreditCardSummary({
    required this.today,
    required this.owedMinor,
    required this.statementBalanceMinor,
    required this.remainingStatementMinor,
    required this.unbilledMinor,
    required this.lastCut,
    required this.nextCut,
    required this.dueDate,
  });

  final LocalDate today;

  /// Total currently owed (0 when the card is overpaid).
  final int owedMinor;

  /// Amount that was owed when [lastCut] closed the cycle.
  final int statementBalanceMinor;

  /// Statement balance minus payments/refunds received after the cut.
  final int remainingStatementMinor;

  /// Net spending since the cut that will appear on the next statement.
  final int unbilledMinor;

  final LocalDate lastCut;
  final LocalDate nextCut;
  final LocalDate dueDate;

  bool get isOverdue => remainingStatementMinor > 0 && today.isAfter(dueDate);

  bool get statementSettled => remainingStatementMinor == 0;

  /// Computes the summary from the opening anchor and the card's ledger.
  ///
  /// The ledger rule matches the database balance: income adds, expenses
  /// subtract, and every non-deleted row counts regardless of date order.
  factory CreditCardSummary.compute({
    required int openingBalanceMinor,
    required CreditCardSchedule schedule,
    required List<CardLedgerEntry> entries,
    required LocalDate today,
  }) {
    final lastCut = schedule.lastCutOnOrBefore(today);
    final nextCut = schedule.nextCutAfter(today);
    var balanceNow = openingBalanceMinor;
    var balanceAtCut = openingBalanceMinor;
    var creditsAfterCut = 0;
    for (final entry in entries) {
      balanceNow += entry.deltaMinor;
      if (!entry.date.isAfter(lastCut)) {
        balanceAtCut += entry.deltaMinor;
      } else if (entry.deltaMinor > 0) {
        creditsAfterCut += entry.deltaMinor;
      }
    }
    final owedNow = balanceNow < 0 ? -balanceNow : 0;
    final owedAtCut = balanceAtCut < 0 ? -balanceAtCut : 0;
    var remaining = owedAtCut - creditsAfterCut;
    if (remaining < 0) remaining = 0;
    if (remaining > owedNow) remaining = owedNow;
    final unbilled = owedNow - remaining;
    return CreditCardSummary(
      today: today,
      owedMinor: owedNow,
      statementBalanceMinor: owedAtCut,
      remainingStatementMinor: remaining,
      unbilledMinor: unbilled,
      lastCut: lastCut,
      nextCut: nextCut,
      dueDate: schedule.dueDateForCut(lastCut),
    );
  }
}

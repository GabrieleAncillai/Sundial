import 'package:sundial_core/sundial_core.dart';
import 'package:test/test.dart';

void main() {
  final schedule = CreditCardSchedule(statementDay: 15, paymentDays: 21);

  group('schedule', () {
    test('clamps the cut day to short months and leap years', () {
      final end = CreditCardSchedule(statementDay: 31, paymentDays: 21);
      expect(end.cutDateForMonth(2026, 2), LocalDate.parse('2026-02-28'));
      expect(end.cutDateForMonth(2028, 2), LocalDate.parse('2028-02-29'));
      expect(end.cutDateForMonth(2026, 4), LocalDate.parse('2026-04-30'));
      expect(end.cutDateForMonth(2026, 12), LocalDate.parse('2026-12-31'));
    });

    test('last cut and next cut bracket any date, including the cut day itself', () {
      expect(schedule.lastCutOnOrBefore(LocalDate.parse('2026-12-14')), LocalDate.parse('2026-11-15'));
      expect(schedule.lastCutOnOrBefore(LocalDate.parse('2026-12-15')), LocalDate.parse('2026-12-15'));
      expect(schedule.nextCutAfter(LocalDate.parse('2026-12-15')), LocalDate.parse('2027-01-15'));
      expect(schedule.nextCutAfter(LocalDate.parse('2026-12-14')), LocalDate.parse('2026-12-15'));
      expect(schedule.lastCutOnOrBefore(LocalDate.parse('2026-01-03')), LocalDate.parse('2025-12-15'));
      expect(schedule.nextCutAfter(LocalDate.parse('2026-12-31')), LocalDate.parse('2027-01-15'));
    });

    test('payment due date is the cut plus the grace days', () {
      expect(schedule.dueDateForCut(LocalDate.parse('2026-12-15')), LocalDate.parse('2027-01-05'));
    });

    test('rejects out-of-range terms', () {
      expect(const CreditCardSchedule(statementDay: 0, paymentDays: 21).isValid, isFalse);
      expect(const CreditCardSchedule(statementDay: 32, paymentDays: 21).isValid, isFalse);
      expect(const CreditCardSchedule(statementDay: 15, paymentDays: 0).isValid, isFalse);
      expect(schedule.isValid, isTrue);
    });
  });

  group('summary', () {
    test('splits statement balance, payments after the cut and unbilled spending', () {
      final today = LocalDate.parse('2026-12-20');
      // Cycle closed Dec 15. Owed 110000 when it closed; a 10000 payment on
      // Dec 19 reduces the statement due; 15000 spent Dec 18 is unbilled.
      final entries = [
        const CardLedgerEntry(date: LocalDate(2026, 10, 20), deltaMinor: -100000),
        const CardLedgerEntry(date: LocalDate(2026, 11, 14), deltaMinor: -20000),
        const CardLedgerEntry(date: LocalDate(2026, 11, 20), deltaMinor: 40000),
        const CardLedgerEntry(date: LocalDate(2026, 12, 2), deltaMinor: -30000),
        const CardLedgerEntry(date: LocalDate(2026, 12, 18), deltaMinor: -15000),
        const CardLedgerEntry(date: LocalDate(2026, 12, 19), deltaMinor: 10000),
      ];
      final summary = CreditCardSummary.compute(
        openingBalanceMinor: 0,
        schedule: schedule,
        entries: entries,
        today: today,
      );
      expect(summary.lastCut, LocalDate.parse('2026-12-15'));
      expect(summary.statementBalanceMinor, 110000);
      expect(summary.remainingStatementMinor, 100000);
      expect(summary.owedMinor, 115000);
      expect(summary.unbilledMinor, 15000);
      expect(summary.dueDate, LocalDate.parse('2027-01-05'));
      expect(summary.isOverdue, isFalse);
      expect(summary.statementSettled, isFalse);
    });

    test('marks a statement settled and flags overdue ones', () {
      final today = LocalDate.parse('2026-12-20');
      final entries = [
        const CardLedgerEntry(date: LocalDate(2026, 12, 1), deltaMinor: -50000),
        const CardLedgerEntry(date: LocalDate(2026, 12, 10), deltaMinor: 50000),
      ];
      final settled = CreditCardSummary.compute(
        openingBalanceMinor: 0,
        schedule: schedule,
        entries: entries,
        today: today,
      );
      expect(settled.remainingStatementMinor, 0);
      expect(settled.statementSettled, isTrue);
      expect(settled.owedMinor, 0);
      expect(settled.isOverdue, isFalse);

      final overdue = CreditCardSummary.compute(
        openingBalanceMinor: -50000,
        schedule: schedule,
        entries: const [],
        today: const LocalDate(2027, 1, 10),
      );
      // Last cut before 2027-01-10 is 2026-12-15, due 2027-01-05: overdue.
      expect(overdue.dueDate, LocalDate.parse('2027-01-05'));
      expect(overdue.isOverdue, isTrue);
    });

    test('an overpaid card owes nothing and never shows negative owed', () {
      final summary = CreditCardSummary.compute(
        openingBalanceMinor: -10000,
        schedule: schedule,
        entries: const [CardLedgerEntry(date: LocalDate(2026, 12, 16), deltaMinor: 25000)],
        today: LocalDate.parse('2026-12-20'),
      );
      expect(summary.owedMinor, 0);
      expect(summary.remainingStatementMinor, 0);
      expect(summary.unbilledMinor, 0);
    });
  });
}

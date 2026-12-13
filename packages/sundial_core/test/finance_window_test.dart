import 'package:sundial_core/sundial_core.dart';
import 'package:test/test.dart';

void main() {
  LocalDate date(String value) => LocalDate.parse(value);

  group('same day', () {
    test('closes on the due date', () {
      const window = FinanceWindow.none();
      expect(window.closeDateFor(date('2027-01-01')), date('2027-01-01'));
      expect(window.contains(date('2027-01-01'), date('2027-01-01')), isTrue);
      expect(window.contains(date('2027-01-02'), date('2027-01-01')), isFalse);
    });
  });

  group('day of month', () {
    test('closes on the pay-by day of the same month', () {
      const window = FinanceWindow.dayOfMonth(11);
      expect(window.closeDateFor(date('2027-01-01')), date('2027-01-11'));
      expect(window.closeDateFor(date('2027-02-01')), date('2027-02-11'));
    });

    test('clamps to the length of a short month', () {
      const window = FinanceWindow.dayOfMonth(31);
      expect(window.closeDateFor(date('2027-02-01')), date('2027-02-28'));
      expect(window.closeDateFor(date('2028-02-01')), date('2028-02-29'));
      expect(window.closeDateFor(date('2027-04-01')), date('2027-04-30'));
    });

    test('never closes before the due date', () {
      const window = FinanceWindow.dayOfMonth(11);
      expect(window.closeDateFor(date('2027-01-25')), date('2027-01-25'));
    });

    test('contains only dates inside the window', () {
      const window = FinanceWindow.dayOfMonth(11);
      expect(window.contains(date('2027-01-01'), date('2027-01-01')), isTrue);
      expect(window.contains(date('2027-01-11'), date('2027-01-01')), isTrue);
      expect(window.contains(date('2027-01-12'), date('2027-01-01')), isFalse);
      expect(window.isOverdue(date('2027-01-12'), date('2027-01-01')), isTrue);
    });
  });

  group('days after', () {
    test('counts the due date as the first day', () {
      const window = FinanceWindow.daysAfter(10);
      expect(window.closeDateFor(date('2027-01-01')), date('2027-01-10'));
    });

    test('one day means the due date itself', () {
      const window = FinanceWindow.daysAfter(1);
      expect(window.closeDateFor(date('2027-03-05')), date('2027-03-05'));
    });

    test('crosses a month boundary', () {
      const window = FinanceWindow.daysAfter(10);
      expect(window.closeDateFor(date('2027-01-28')), date('2027-02-06'));
    });
  });

  test('rejects impossible windows', () {
    expect(() => FinanceWindow.dayOfMonth(0), throwsA(isA<AssertionError>()));
    expect(() => FinanceWindow.dayOfMonth(32), throwsA(isA<AssertionError>()));
    expect(() => FinanceWindow.daysAfter(0), throwsA(isA<AssertionError>()));
  });
}

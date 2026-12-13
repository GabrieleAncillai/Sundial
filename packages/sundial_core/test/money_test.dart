import 'package:sundial_core/sundial_core.dart';
import 'package:test/test.dart';

void main() {
  group('parse', () {
    test('reads the Spanish convention', () {
      expect(Money.parse('1.284.000,50', currency: 'COP').minor, 128400050);
      expect(Money.parse('COP 1.284.000,50', currency: 'COP').minor, 128400050);
    });

    test('reads the English convention', () {
      expect(Money.parse('1,284,000.50', currency: 'COP').minor, 128400050);
      expect(Money.parse(r'$ 1,284,000.50', currency: 'USD').minor, 128400050);
    });

    test('treats a three-digit tail as grouping, not decimals', () {
      expect(Money.parse('189.900', currency: 'COP').minor, 18990000);
      expect(Money.parse('1.284.000', currency: 'COP').minor, 128400000);
    });

    test('pads short decimals and accepts one separator', () {
      expect(Money.parse('1.5', currency: 'USD').minor, 150);
      expect(Money.parse('1,5', currency: 'COP').minor, 150);
    });

    test('keeps the sign', () {
      expect(Money.parse('-1.284.000', currency: 'COP').minor, -128400000);
      expect(Money.parse('-0,99', currency: 'USD').minor, -99);
    });

    test('honours zero- and three-decimal currencies', () {
      expect(Money.parse('12,345', currency: 'JPY').minor, 12345);
      expect(Money.parse('1.234', currency: 'KWD').minor, 1234);
    });

    test('rejects junk', () {
      expect(() => Money.parse('', currency: 'USD'), throwsFormatException);
      expect(() => Money.parse('-', currency: 'USD'), throwsFormatException);
      expect(() => Money.parse('abc', currency: 'USD'), throwsFormatException);
    });
  });

  group('format', () {
    test('groups thousands and fixes the exponent', () {
      expect(const Money(128400000, 'COP').format(), 'COP 1,284,000.00');
      expect(const Money(128400050, 'COP').format(), 'COP 1,284,000.50');
      expect(const Money(-128400050, 'COP').format(), '-COP 1,284,000.50');
      expect(const Money(1234, 'KWD').format(), 'KWD 1.234');
      expect(const Money(12345, 'JPY').format(), 'JPY 12,345');
    });

    test('round-trips through parse', () {
      for (final money in [
        const Money(128400050, 'COP'),
        const Money(-99, 'USD'),
        const Money(1234, 'KWD'),
        const Money(0, 'JPY'),
      ]) {
        expect(Money.parse(money.format(), currency: money.currency), money);
      }
    });
  });

  group('arithmetic', () {
    test('adds and subtracts within one currency', () {
      expect(const Money(100, 'USD') + const Money(250, 'USD'), const Money(350, 'USD'));
      expect(const Money(100, 'USD') - const Money(250, 'USD'), const Money(-150, 'USD'));
      expect(-const Money(100, 'USD'), const Money(-100, 'USD'));
    });

    test('refuses to mix currencies', () {
      expect(() => const Money(100, 'USD') + const Money(100, 'COP'), throwsArgumentError);
    });
  });
}

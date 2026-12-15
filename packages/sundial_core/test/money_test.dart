import 'package:sundial_core/sundial_core.dart';
import 'package:test/test.dart';

void main() {
  group('parse', () {
    test('reads the Spanish convention', () {
      expect(Money.parse('1.284.000,50', currency: 'USD').minor, 128400050);
      expect(Money.parse('COP 1.284.000', currency: 'COP').minor, 1284000);
      expect(Money.parse('1.284.000,00', currency: 'COP').minor, 1284000);
    });

    test('reads the English convention', () {
      expect(Money.parse('1,284,000.50', currency: 'USD').minor, 128400050);
      expect(Money.parse(r'$ 1,284,000.50', currency: 'USD').minor, 128400050);
    });

    test('treats a three-digit tail as grouping, not decimals', () {
      expect(Money.parse('189.900', currency: 'COP').minor, 189900);
      expect(Money.parse('1.284.000', currency: 'COP').minor, 1284000);
    });

    test('pads short decimals and accepts one separator', () {
      expect(Money.parse('1.5', currency: 'USD').minor, 150);
      expect(Money.parse('1,5', currency: 'USD').minor, 150);
    });

    test('keeps the sign', () {
      expect(Money.parse('-1.284.000', currency: 'COP').minor, -1284000);
      expect(Money.parse('-0,99', currency: 'USD').minor, -99);
    });

    test('COP has no cents; a typed fraction rounds half away from zero', () {
      expect(Money.parse('184.300,00', currency: 'COP').minor, 184300);
      expect(Money.parse('184.300,50', currency: 'COP').minor, 184301);
      expect(Money.parse('184.300,49', currency: 'COP').minor, 184300);
      expect(Money.parse('1234', currency: 'COP').minor, 1234);
    });

    test('honours zero-, three-, crypto- and metal-decimal assets', () {
      expect(Money.parse('12,345', currency: 'JPY').minor, 12345);
      expect(Money.parse('1.234', currency: 'KWD').minor, 1234);
      expect(Money.parse('0.0125', currency: 'BTC').minor, 1250000);
      expect(Money.parse('12.50', currency: 'USDC').minor, 12500000);
      expect(Money.parse('2', currency: 'XAU').minor, 20000);
    });

    test('rejects junk', () {
      expect(() => Money.parse('', currency: 'USD'), throwsFormatException);
      expect(() => Money.parse('-', currency: 'USD'), throwsFormatException);
      expect(() => Money.parse('abc', currency: 'USD'), throwsFormatException);
    });
  });

  group('format', () {
    test('groups thousands and fixes the exponent', () {
      expect(const Money(1284000, 'COP').format(), 'COP 1,284,000');
      expect(const Money(-1284000, 'COP').format(), '-COP 1,284,000');
      expect(const Money(128400050, 'USD').format(), 'USD 1,284,000.50');
      expect(const Money(1234, 'KWD').format(), 'KWD 1.234');
      expect(const Money(12345, 'JPY').format(), 'JPY 12,345');
      expect(const Money(1250000, 'BTC').format(), 'BTC 0.01250000');
      expect(const Money(12500000, 'USDC').format(), 'USDC 12.500000');
      expect(const Money(20000, 'XAU').format(), 'XAU 2.0000');
    });

    test('round-trips through parse', () {
      for (final money in [
        const Money(1284000, 'COP'),
        const Money(-99, 'USD'),
        const Money(1234, 'KWD'),
        const Money(0, 'JPY'),
        const Money(1250000, 'BTC'),
        const Money(12500000, 'USDC'),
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

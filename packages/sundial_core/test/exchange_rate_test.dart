import 'package:sundial_core/sundial_core.dart';
import 'package:test/test.dart';

void main() {
  group('parse', () {
    test('keeps the published digits', () {
      expect(ExchangeRate.parse('3507.56').value, '3507.56');
      expect(ExchangeRate.parse(' 0.0002851 ').value, '0.0002851');
      expect(ExchangeRate.parse('.5').value, '0.5');
    });

    test('rejects malformed and zero rates', () {
      expect(() => ExchangeRate.parse(''), throwsFormatException);
      expect(() => ExchangeRate.parse('abc'), throwsFormatException);
      expect(() => ExchangeRate.parse('0.000'), throwsFormatException);
    });
  });

  group('convert', () {
    test('COP to USD at the live Frankfurter rate', () {
      // 1,284,000.00 COP on 2026-12-13 -> USD 366.07
      final rate = ExchangeRate.parse('0.0002851');
      final usdMinor = rate.convert(128400000, fromCurrency: 'COP', toCurrency: 'USD');
      expect(usdMinor, 36607);
    });

    test('USD to COP with the inverse of the display rate', () {
      // $300.00 at 3,498.20 -> 1,049,460.00 COP
      final rate = ExchangeRate.parse('3498.20');
      expect(rate.convert(30000, fromCurrency: 'USD', toCurrency: 'COP'), 104946000);
    });

    test('inverse round-trips a large amount without drift', () {
      final rate = ExchangeRate.parse('3507.56');
      final cop = rate.convert(100000, fromCurrency: 'USD', toCurrency: 'COP');
      expect(cop, 350756000);
      expect(rate.inverse.convert(cop, fromCurrency: 'COP', toCurrency: 'USD'), 100000);
    });

    test('rounds half away from zero', () {
      final rate = ExchangeRate.parse('0.5');
      expect(rate.convert(3, fromCurrency: 'USD', toCurrency: 'COP'), 2);
      expect(rate.convert(-3, fromCurrency: 'USD', toCurrency: 'COP'), -2);
    });

    test('same currency is a no-op even at an odd rate', () {
      expect(ExchangeRate.parse('123.45').convert(99, fromCurrency: 'USD', toCurrency: 'USD'), 99);
    });

    test('respects differing exponents', () {
      // 1,000 JPY -> USD at 0.0067: 1000 * 0.0067 = 6.70 USD -> 670 cents.
      expect(ExchangeRate.parse('0.0067').convert(1000, fromCurrency: 'JPY', toCurrency: 'USD'), 670);
    });
  });
}

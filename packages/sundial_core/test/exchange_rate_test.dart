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
      // 1,284,000 COP at 0.0002851 -> USD 366.07
      final rate = ExchangeRate.parse('0.0002851');
      final usdMinor = rate.convert(1284000, fromCurrency: 'COP', toCurrency: 'USD');
      expect(usdMinor, 36607);
    });

    test('USD to COP with the inverse of the display rate', () {
      // $300.00 at 3,498.20 -> 1,049,460 COP (COP has no cents)
      final rate = ExchangeRate.parse('3498.20');
      expect(rate.convert(30000, fromCurrency: 'USD', toCurrency: 'COP'), 1049460);
    });

    test('inverse round-trips a large amount without drift', () {
      final rate = ExchangeRate.parse('3507.56');
      final cop = rate.convert(100000, fromCurrency: 'USD', toCurrency: 'COP');
      expect(cop, 3507560);
      expect(rate.inverse.convert(cop, fromCurrency: 'COP', toCurrency: 'USD'), 100000);
    });

    test('rounds half away from zero', () {
      // 1 cent at 50 JPY/USD is half a yen: it rounds up; -1 cent rounds down.
      final rate = ExchangeRate.parse('50');
      expect(rate.convert(1, fromCurrency: 'USD', toCurrency: 'JPY'), 1);
      expect(rate.convert(-1, fromCurrency: 'USD', toCurrency: 'JPY'), -1);
    });

    test('same currency is a no-op even at an odd rate', () {
      expect(ExchangeRate.parse('123.45').convert(99, fromCurrency: 'USD', toCurrency: 'USD'), 99);
    });

    test('respects differing exponents', () {
      // 1,000 JPY -> USD at 0.0067: 1000 * 0.0067 = 6.70 USD -> 670 cents.
      expect(ExchangeRate.parse('0.0067').convert(1000, fromCurrency: 'JPY', toCurrency: 'USD'), 670);
    });

    test('converts crypto minor units through their own decimals', () {
      // 0.01 BTC (1,000,000 satoshi) at $47,325 -> $473.25 = 47,325 cents.
      final rate = ExchangeRate.parse('47325');
      expect(rate.convert(1000000, fromCurrency: 'BTC', toCurrency: 'USD'), 47325);
      // 1,000,000 COP at 5,119,042 COP per ETH -> 195.348... USD? use direct:
      // 0.01 ETH (1,000,000 wei at 8-decimal ledger precision) at 5,119,042 COP -> 51,190 COP.
      expect(ExchangeRate.parse('5119042').convert(1000000, fromCurrency: 'ETH', toCurrency: 'COP'), 51190);
    });
  });
}

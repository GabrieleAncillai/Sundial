/// Exchange-rate arithmetic without floating point.
///
/// Frankfurter returns rates as JSON numbers, but a rate is a decimal and the
/// conversion is money. This file parses the decimal string into an exact
/// fraction and does the whole conversion in [BigInt], rounding once at the end.
library;

import 'money.dart';

/// A rate expressed exactly as a fraction, plus the text it came from.
///
/// A rate held as a `double` is already wrong for large amounts: 3507.56 has no
/// exact binary representation, and multiplying millions of cents by it grows a
/// column of off-by-one rows. The fraction keeps exactly the digits the provider
/// published.
class ExchangeRate {
  const ExchangeRate._(this._numerator, this._denominator, this.value);

  /// Parses a plain decimal such as `3507.56` or `0.0002851`.
  factory ExchangeRate.parse(String raw) {
    final text = raw.trim().replaceAll(' ', '');
    final match = RegExp(r'^(\d*)(?:\.(\d*))?$').firstMatch(text);
    if (match == null) throw FormatException('Not a rate', raw);
    final whole = match.group(1) ?? '';
    final fraction = match.group(2) ?? '';
    if (whole.isEmpty && fraction.isEmpty) throw FormatException('Not a rate', raw);
    final digits = '$whole$fraction';
    final numerator = BigInt.parse(digits.isEmpty ? '0' : digits);
    final denominator = BigInt.from(10).pow(fraction.length);
    if (numerator == BigInt.zero) throw FormatException('A rate cannot be zero', raw);
    return ExchangeRate._(numerator, denominator, whole.isEmpty ? '0.$fraction' : text);
  }

  final BigInt _numerator;
  final BigInt _denominator;

  /// The text exactly as parsed, for storage and display.
  final String value;

  bool get isPositive => _numerator > BigInt.zero;

  /// The opposite direction, as a fraction (no rounding here).
  ExchangeRate get inverse => ExchangeRate._(_denominator, _numerator, _inverseText());

  String _inverseText() {
    // Twelve decimal places is plenty for display; arithmetic never uses this.
    final scaled = (_denominator * BigInt.from(1000000000000)) ~/ _numerator;
    final text = scaled.toString().padLeft(13, '0');
    final whole = text.substring(0, text.length - 12);
    final fraction = text.substring(text.length - 12).replaceFirst(RegExp(r'0+$'), '');
    return fraction.isEmpty ? whole : '$whole.$fraction';
  }

  /// Converts [amountMinor] from [fromCurrency] to [toCurrency].
  ///
  /// The rate always means "one [fromCurrency] equals rate [toCurrency]". The
  /// result is rounded once, half away from zero, in destination minor units.
  int convert(int amountMinor, {required String fromCurrency, required String toCurrency}) {
    if (fromCurrency.toUpperCase() == toCurrency.toUpperCase()) return amountMinor;
    final fromScale = BigInt.from(10).pow(minorUnitsFor(fromCurrency));
    final toScale = BigInt.from(10).pow(minorUnitsFor(toCurrency));
    final numerator = BigInt.from(amountMinor) * _numerator * toScale;
    final denominator = _denominator * fromScale;
    final result = _divideRoundedHalfAway(numerator, denominator);
    if (result.bitLength > 62) throw StateError('Converted amount out of range');
    return result.toInt();
  }

  @override
  bool operator ==(Object other) =>
      other is ExchangeRate && other._numerator == _numerator && other._denominator == _denominator;

  @override
  int get hashCode => Object.hash(_numerator, _denominator);

  @override
  String toString() => value;
}

BigInt _divideRoundedHalfAway(BigInt numerator, BigInt denominator) {
  final negative = numerator.isNegative;
  final absolute = numerator.abs();
  final quotient = absolute ~/ denominator;
  final remainder = absolute % denominator;
  final rounded = remainder * BigInt.two >= denominator ? quotient + BigInt.one : quotient;
  return negative ? -rounded : rounded;
}

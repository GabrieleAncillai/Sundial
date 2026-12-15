/// Money as integer minor units plus an ISO-4217 currency code.
///
/// No amount in Sundial is ever a `double`. Floats cannot represent 0.10 and a
/// ledger that drifts by a cent per row is worse than no ledger, so every
/// amount is an `int` count of the currency's smallest unit (cents for USD and
/// COP, yen for JPY, fils for KWD).
library;

import 'currencies.dart';

/// Minor units for fiat currencies Sundial can carry.
///
/// ISO-4217 exponents: 0 for JPY/KRW/CLP and the other zero-decimal list,
/// 3 for KWD/BHD/OMR, 2 for most others. COP is deliberately 0: Colombian
/// pesos are not used with cents in practice and the editor must not invent
/// them. An unknown code falls back to 2, which is correct for the
/// overwhelming majority and is never silent in the UI: the code is always
/// displayed.
const Map<String, int> currencyMinorUnits = {
  'BIF': 0,
  'CLP': 0,
  'COP': 0,
  'DJF': 0,
  'GNF': 0,
  'ISK': 0,
  'JPY': 0,
  'KMF': 0,
  'KRW': 0,
  'PYG': 0,
  'RWF': 0,
  'UGX': 0,
  'UYI': 0,
  'VND': 0,
  'VUV': 0,
  'XAF': 0,
  'XOF': 0,
  'XPF': 0,
  'BHD': 3,
  'IQD': 3,
  'JOD': 3,
  'KWD': 3,
  'LYD': 3,
  'OMR': 3,
  'TND': 3,
};

/// Ledger decimals used for crypto assets. Eight decimals covers satoshis and
/// keeps every amount well inside a 62-bit minor value; assets that are
/// normally quoted with fewer decimals override it.
const Map<String, int> cryptoMinorUnits = {'ADA': 6, 'ALGO': 6, 'USDC': 6, 'USDT': 6, 'XLM': 7, 'XRP': 6};

const int defaultCryptoMinorUnits = 8;

/// Troy-ounce metals from the provider are quoted with four decimals.
const int metalMinorUnits = 4;

/// Number of decimal places [currency] uses.
int minorUnitsFor(String currency) {
  final code = currency.toUpperCase();
  final fiat = currencyMinorUnits[code];
  if (fiat != null) return fiat;
  if (cryptoCurrencyCodes.contains(code)) return cryptoMinorUnits[code] ?? defaultCryptoMinorUnits;
  if (metalCurrencyCodes.contains(code)) return metalMinorUnits;
  return 2;
}

int _pow10(int exponent) {
  var value = 1;
  for (var i = 0; i < exponent; i++) {
    value *= 10;
  }
  return value;
}

/// An amount in one currency.
///
/// Arithmetic is only defined between equal currencies; mixing currencies is a
/// programming error, not something to convert behind the caller's back.
class Money implements Comparable<Money> {
  const Money(this.minor, this.currency);

  /// Zero in [currency].
  factory Money.zero(String currency) => Money(0, currency);

  /// Reads user input such as `1.284.000,50`, `1,284,000.50` or `COP 189.900`.
  ///
  /// Both decimal conventions are accepted because a phone set to Spanish and
  /// a receipt printed in English can meet in the same session. The last
  /// separator wins when it leaves at most the currency's exponent digits
  /// after it; otherwise every separator is grouping.
  factory Money.parse(String input, {required String currency}) {
    final code = currency.toUpperCase();
    final exponent = minorUnitsFor(code);
    var text = input.trim().replaceAll('\u00A0', '').replaceAll(' ', '');
    // Keep digits, both separators and a leading sign; drop currency codes and symbols.
    text = text.replaceAll(RegExp(r'[^0-9.,\-]'), '');
    if (text.isEmpty || text == '-' || text == '.' || text == ',') {
      throw FormatException('Not an amount', input);
    }
    var negative = false;
    if (text.startsWith('-')) {
      negative = true;
      text = text.substring(1);
    }
    text = text.replaceAll('-', '');
    if (text.isEmpty) throw FormatException('Not an amount', input);

    String? decimalSeparator;
    var decimalIndex = -1;
    final lastDot = text.lastIndexOf('.');
    final lastComma = text.lastIndexOf(',');
    final last = lastDot > lastComma ? lastDot : lastComma;
    if (last >= 0) {
      final tail = text.substring(last + 1);
      final separator = lastDot > lastComma ? '.' : ',';
      if (RegExp(r'^\d*$').hasMatch(tail)) {
        final tailLength = tail.length;
        if (exponent > 0) {
          if (tailLength <= exponent) {
            decimalSeparator = separator;
            decimalIndex = last;
          }
        } else if (tailLength > 0 && tailLength <= 2) {
          // Zero-decimal currencies: receipts and pasted values still print
          // cents ("184.300,00"). A 1–2 digit tail is a fraction to round
          // away; a group of three stays a thousands separator.
          decimalSeparator = separator;
          decimalIndex = last;
        }
      }
    }

    String whole;
    String fraction;
    if (decimalIndex >= 0) {
      whole = text.substring(0, decimalIndex);
      fraction = text.substring(decimalIndex + 1);
    } else {
      whole = text;
      fraction = '';
    }
    final wholeDigits = whole.replaceAll(RegExp(r'[.,]'), '');
    if (wholeDigits.isEmpty && fraction.isEmpty) throw FormatException('Not an amount', input);
    if (!RegExp(r'^\d*$').hasMatch(wholeDigits) || !RegExp(r'^\d*$').hasMatch(fraction)) {
      throw FormatException('Not an amount', input);
    }

    var minor = BigInt.parse(wholeDigits.isEmpty ? '0' : wholeDigits) * BigInt.from(_pow10(exponent));
    if (fraction.isNotEmpty) {
      if (exponent == 0) {
        // Half away from zero, so 0.50 COP rounds up to 1 COP.
        if (int.parse(fraction[0]) >= 5) minor += BigInt.one;
      } else {
        final padded = fraction.padRight(exponent, '0').substring(0, exponent);
        minor += BigInt.parse(padded);
      }
    }
    if (minor.bitLength > 62) throw FormatException('Amount out of range', input);
    final value = minor.toInt();
    return Money(negative ? -value : value, code);
  }

  /// Amount in the currency's smallest unit. Negative means money out or owed.
  final int minor;

  final String currency;

  int get exponent => minorUnitsFor(currency);

  bool get isNegative => minor < 0;

  bool get isZero => minor == 0;

  Money operator +(Money other) {
    _assertSameCurrency(other);
    return Money(minor + other.minor, currency);
  }

  Money operator -(Money other) {
    _assertSameCurrency(other);
    return Money(minor - other.minor, currency);
  }

  Money operator -() => Money(-minor, currency);

  /// Formats with grouped thousands and a fixed number of decimals.
  ///
  /// Core keeps the format mechanical; the UI may re-render with `intl` for the
  /// device locale, and the tests pin these strings so a formatting change is
  /// visible in a diff.
  String format({bool withCode = true, String grouping = ',', String decimal = '.'}) {
    final negative = minor < 0;
    final absolute = minor.abs();
    final scale = _pow10(exponent);
    final whole = (absolute ~/ scale).toString();
    final fraction = absolute % scale;
    final grouped = _group(whole, grouping);
    final fractionText = exponent == 0 ? '' : '$decimal${fraction.toString().padLeft(exponent, '0')}';
    final sign = negative ? '-' : '';
    return '$sign${withCode ? '$currency ' : ''}$grouped$fractionText';
  }

  static String _group(String digits, String separator) {
    if (separator.isEmpty || digits.length <= 3) return digits;
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(separator);
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }

  void _assertSameCurrency(Money other) {
    if (other.currency != currency) {
      throw ArgumentError('Cannot combine ${other.currency} with $currency');
    }
  }

  @override
  int compareTo(Money other) {
    _assertSameCurrency(other);
    return minor.compareTo(other.minor);
  }

  @override
  bool operator ==(Object other) => other is Money && other.minor == minor && other.currency == currency;

  @override
  int get hashCode => Object.hash(minor, currency);

  @override
  String toString() => format();
}

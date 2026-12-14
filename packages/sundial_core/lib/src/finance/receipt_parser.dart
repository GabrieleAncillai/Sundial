/// Extracts the fields a spending entry needs from OCR text of an invoice.
///
/// The parser is deliberately pure Dart and deliberately humble: it proposes a
/// total, a date, a currency and a merchant, each with a confidence, and the UI
/// always shows them for review. It never decides the account or the amount to
/// save. Constants live here so tests can pin the behaviour without a platform.
library;

import '../local_date.dart';
import 'money.dart';

/// How much a parsed field should be trusted.
enum ReceiptConfidence { high, medium, low }

/// The result of reading one receipt's text.
class ParsedReceipt {
  const ParsedReceipt({
    this.merchant,
    this.merchantConfidence = ReceiptConfidence.low,
    this.totalMinor,
    this.totalConfidence = ReceiptConfidence.low,
    this.currency,
    this.currencyConfidence = ReceiptConfidence.low,
    this.currencyAmbiguous = false,
    this.date,
    this.dateConfidence = ReceiptConfidence.low,
  });

  final String? merchant;
  final ReceiptConfidence merchantConfidence;

  /// Total in minor units of [currency].
  final int? totalMinor;
  final ReceiptConfidence totalConfidence;

  /// ISO code when one is explicit or a symbol maps to one; otherwise the
  /// caller's default currency.
  final String? currency;
  final ReceiptConfidence currencyConfidence;

  /// True when the receipt only said `$`, which several currencies share.
  final bool currencyAmbiguous;

  final LocalDate? date;
  final ReceiptConfidence dateConfidence;

  bool get isEmpty => merchant == null && totalMinor == null && date == null && currency == null;
}

/// Curated ISO codes a receipt can print. A three-letter word on a receipt is
/// often not a currency (NIT, IVA, RFC), so the parser only accepts known ones.
const Set<String> _currencyCodes = {
  'COP',
  'USD',
  'EUR',
  'GBP',
  'MXN',
  'BRL',
  'ARS',
  'CLP',
  'PEN',
  'UYU',
  'PYG',
  'BOB',
  'VES',
  'CAD',
  'AUD',
  'CHF',
  'JPY',
  'CNY',
  'INR',
  'CRC',
  'GTQ',
  'HNL',
  'NIO',
  'PAB',
  'DOP',
  'ECU',
};

const Map<String, int> _monthNames = {
  'ene': 1,
  'jan': 1,
  'feb': 2,
  'mar': 3,
  'abr': 4,
  'apr': 4,
  'may': 5,
  'jun': 6,
  'jul': 7,
  'ago': 8,
  'aug': 8,
  'sep': 9,
  'sept': 9,
  'oct': 10,
  'nov': 11,
  'dic': 12,
  'dec': 12,
};

final RegExp _numberToken = RegExp(r'(?<![\d.,])(?:\d{1,3}(?:[.,]\d{3})+|\d+)(?:[.,]\d{1,2})?(?![\d.,])');

final RegExp _keyword = RegExp(
  r'\b(total\s+a\s+pagar|total|importe|amount|suma|valor\s+a\s+pagar|valor)\b',
  caseSensitive: false,
);

final RegExp _dateIso = RegExp(r'\b(\d{4})-(\d{2})-(\d{2})\b');
final RegExp _dateNumeric = RegExp(r'\b(\d{1,2})([/.-])(\d{1,2})\2(\d{2,4})\b');
final RegExp _dateNamed = RegExp(
  r'\b(\d{1,2})\s*(?:de\s+)?(ene|feb|mar|abr|may|jun|jul|ago|sep|sept|oct|nov|dic|jan|apr|aug|dec)[a-zé]*\.?\s*(?:de\s+)?(\d{2,4})\b',
  caseSensitive: false,
);

final RegExp _merchantSkip = RegExp(
  r'\b(factura|invoice|recibo|ticket|nit|ruc|rfc|tel[eé]fono|tel\b|fecha|date|total|cliente|cajero|gracias|vuelva|www\.|http|@)',
  caseSensitive: false,
);

/// Parses OCR text into propose-able fields.
ParsedReceipt parseReceipt(String text, {String defaultCurrency = 'USD', bool dayFirst = true}) {
  final normalized = text.replaceAll('\u00a0', ' ');
  if (normalized.trim().isEmpty) return const ParsedReceipt();

  final currency = _detectCurrency(normalized, defaultCurrency);
  final date = _detectDate(normalized, dayFirst: dayFirst);
  final merchant = _detectMerchant(normalized);
  final total = _detectTotal(normalized, currency.code);

  return ParsedReceipt(
    merchant: merchant.$1,
    merchantConfidence: merchant.$2,
    totalMinor: total.$1,
    totalConfidence: total.$2,
    currency: currency.code,
    currencyConfidence: currency.confidence,
    currencyAmbiguous: currency.ambiguous,
    date: date.$1,
    dateConfidence: date.$2,
  );
}

class _CurrencyGuess {
  const _CurrencyGuess(this.code, this.confidence, this.ambiguous);

  final String code;
  final ReceiptConfidence confidence;
  final bool ambiguous;
}

_CurrencyGuess _detectCurrency(String text, String defaultCurrency) {
  final upper = text.toUpperCase();
  for (final code in _currencyCodes) {
    if (RegExp(r'\b' + code + r'\b').hasMatch(upper)) {
      return _CurrencyGuess(code, ReceiptConfidence.high, false);
    }
  }
  if (RegExp(r'US\$').hasMatch(upper)) return const _CurrencyGuess('USD', ReceiptConfidence.high, false);
  if (text.contains('€')) return const _CurrencyGuess('EUR', ReceiptConfidence.high, false);
  if (text.contains('£')) return const _CurrencyGuess('GBP', ReceiptConfidence.high, false);
  if (text.contains(r'$')) {
    return _CurrencyGuess(defaultCurrency.toUpperCase(), ReceiptConfidence.medium, true);
  }
  return _CurrencyGuess(defaultCurrency.toUpperCase(), ReceiptConfidence.low, false);
}

(String?, ReceiptConfidence) _detectMerchant(String text) {
  for (final rawLine in text.split('\n')) {
    final line = rawLine.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (line.length < 3 || line.length > 80) continue;
    final letters = RegExp(r'[A-Za-zÁÉÍÓÚÜÑáéíóúüñ]').allMatches(line).length;
    if (letters < 3) continue;
    if (_merchantSkip.hasMatch(line)) continue;
    if (RegExp(r'^[\d\s.,/-]+$').hasMatch(line)) continue;
    final cleaned = line.replaceAll(RegExp(r'^[^\wÁÉÍÓÚÜÑáéíóúüñ]+|[^\wÁÉÍÓÚÜÑáéíóúüñ)]+$'), '');
    if (cleaned.isEmpty) continue;
    return (cleaned.length > 60 ? cleaned.substring(0, 60).trim() : cleaned, ReceiptConfidence.medium);
  }
  return (null, ReceiptConfidence.low);
}

(LocalDate?, ReceiptConfidence) _detectDate(String text, {required bool dayFirst}) {
  final iso = _dateIso.firstMatch(text);
  if (iso != null) {
    final candidate = _safeDate(int.parse(iso.group(1)!), int.parse(iso.group(2)!), int.parse(iso.group(3)!));
    if (candidate != null) return (candidate, ReceiptConfidence.high);
  }

  final named = _dateNamed.firstMatch(text);
  if (named != null) {
    final day = int.parse(named.group(1)!);
    final month = _monthNames[named.group(2)!.toLowerCase()];
    final year = _expandYear(int.parse(named.group(3)!));
    if (month != null) {
      final candidate = _safeDate(year, month, day);
      if (candidate != null) return (candidate, ReceiptConfidence.high);
    }
  }

  for (final match in _dateNumeric.allMatches(text)) {
    final first = int.parse(match.group(1)!);
    final second = int.parse(match.group(3)!);
    final year = _expandYear(int.parse(match.group(4)!));
    // A number that cannot be a month settles the order; otherwise follow the
    // receipt's locale convention.
    final looksDayFirst = first > 12 && second <= 12 ? true : (second > 12 && first <= 12 ? false : dayFirst);
    final candidate = looksDayFirst ? _safeDate(year, second, first) : _safeDate(year, first, second);
    if (candidate != null) return (candidate, ReceiptConfidence.medium);
  }

  return (null, ReceiptConfidence.low);
}

int _expandYear(int year) {
  if (year >= 100) return year;
  return 2000 + year;
}

LocalDate? _safeDate(int year, int month, int day) {
  if (year < 1990 || year > 2100) return null;
  if (month < 1 || month > 12) return null;
  final days = LocalDate(year, month, 1).daysInMonth;
  if (day < 1 || day > days) return null;
  return LocalDate(year, month, day);
}

(int?, ReceiptConfidence) _detectTotal(String text, String currency) {
  final lines = text.split('\n');
  String? bestAmount;
  var bestPriority = -1;
  var bestMinorValue = -1;
  var bestCandidateCount = 0;

  final priorities = [
    (RegExp(r'total\s+a\s+pagar', caseSensitive: false), 4),
    (RegExp(r'\btotal\b', caseSensitive: false), 3),
    (RegExp(r'\b(importe|amount)\b', caseSensitive: false), 2),
    (RegExp(r'\b(suma|valor)', caseSensitive: false), 1),
  ];

  var bestFromBelow = false;
  for (var index = 0; index < lines.length; index++) {
    final line = lines[index].trim();
    if (line.isEmpty || !_keyword.hasMatch(line)) continue;
    // Dates on the same line must not participate in the amount candidates.
    final withoutDates = line
        .replaceAll(_dateIso, ' ')
        .replaceAll(_dateNumeric, ' ')
        .replaceAll(_dateNamed, ' ');
    var candidates = _numberTokens(withoutDates);
    var fromBelow = false;
    if (candidates.isEmpty) {
      // Many receipts (and OCR line splitting) put the label on its own line
      // with the figure directly underneath: "TOTAL" / "184.300,00". Without
      // this the fallback would borrow an unrelated, larger number such as
      // the NIT above.
      final below = _amountTokensBelow(lines, index);
      if (below != null) {
        candidates = below;
        fromBelow = true;
      }
    }
    if (candidates.isEmpty) continue;
    var priority = 0;
    for (final (pattern, value) in priorities) {
      if (pattern.hasMatch(line)) {
        priority = value;
        break;
      }
    }
    final amount = _largest(candidates, currency);
    if (amount == null) continue;
    final minor = _toMinor(amount, currency);
    if (minor == null) continue;
    // A higher-priority keyword beats a lower one; between equal keywords the
    // bigger figure wins, so "Total artículos 3" cannot beat "TOTAL 184.300,00".
    final better = priority > bestPriority || (priority == bestPriority && minor > bestMinorValue);
    if (better) {
      bestPriority = priority;
      bestAmount = amount;
      bestMinorValue = minor;
      bestCandidateCount = candidates.length;
      bestFromBelow = fromBelow;
    }
  }

  if (bestAmount != null) {
    final confident = bestCandidateCount == 1 && !bestFromBelow;
    return (bestMinorValue, confident ? ReceiptConfidence.high : ReceiptConfidence.medium);
  }

  // No keyword line: the largest plausible number on the page, flagged low so
  // the review screen highlights it.
  final all = <String>[];
  for (final rawLine in lines) {
    final line = rawLine.replaceAll(_dateIso, ' ').replaceAll(_dateNumeric, ' ').replaceAll(_dateNamed, ' ');
    all.addAll(_numberTokens(line));
  }
  final largest = _largest(all, currency);
  if (largest == null) return (null, ReceiptConfidence.low);
  return (_toMinor(largest, currency), ReceiptConfidence.low);
}

/// Amount tokens on the lines below a label-only keyword line.
///
/// Receipts split the label and its figure across lines in two common ways:
/// the figure sits on the very next line, or OCR returns a two-column receipt
/// column-wise, so `TOTAL` is followed by a block of bare amounts belonging to
/// the whole column. Bare amount lines (at most a currency symbol or code
/// beside the number) are collected; blank and currency-only lines are skipped;
/// anything with words, or a line carrying its own keyword, ends the block.
/// The caller picks the largest figure, which is the column's total.
List<String>? _amountTokensBelow(List<String> lines, int start) {
  final collected = <String>[];
  for (var cursor = start + 1; cursor < lines.length && cursor <= start + 10; cursor++) {
    final next = lines[cursor].trim();
    if (next.isEmpty) continue;
    if (_keyword.hasMatch(next)) break;
    final withoutDates = next
        .replaceAll(_dateIso, ' ')
        .replaceAll(_dateNumeric, ' ')
        .replaceAll(_dateNamed, ' ');
    final tokens = _numberTokens(withoutDates);
    var remainder = withoutDates;
    for (final token in tokens) {
      remainder = remainder.replaceFirst(token, ' ');
    }
    final letters = RegExp(r'[A-Za-zÁÉÍÓÚÜÑáéíóúüñ]').allMatches(remainder).length;
    if (tokens.isEmpty) {
      // A currency marker (COP, $, €) between the label and the amount column
      // is not the end of the block; a wordy line is.
      if (letters <= 3) continue;
      break;
    }
    if (letters > 3) break;
    collected.addAll(tokens);
  }
  return collected.isEmpty ? null : collected;
}

List<String> _numberTokens(String line) {
  final result = <String>[];
  for (final match in _numberToken.allMatches(line)) {
    final token = match.group(0)!;
    // A bare four-digit year is not an amount.
    if (RegExp(r'^(19|20)\d{2}$').hasMatch(token)) continue;
    result.add(token);
  }
  return result;
}

String? _largest(List<String> tokens, String currency) {
  String? best;
  int? bestMinor;
  for (final token in tokens) {
    final minor = _toMinor(token, currency);
    if (minor == null) continue;
    if (bestMinor == null || minor > bestMinor) {
      bestMinor = minor;
      best = token;
    }
  }
  return best;
}

int? _toMinor(String token, String currency) {
  try {
    return Money.parse(token, currency: currency).minor;
  } on FormatException {
    return null;
  }
}

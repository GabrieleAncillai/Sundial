import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sundial_core/sundial_core.dart';

import '../../../core/widgets/ui_kit.dart';

/// Live formatter for a money field.
///
/// Digits are grouped with commas, the decimal separator is always a dot and
/// the fraction length follows [currency]'s ledger exponent (COP has none,
/// crypto usually eight). A leading minus is kept only when [allowNegative].
/// The formatter does not parse into minor units while the user is typing, so
/// partial input such as `1,` or `-` stays visible instead of snapping to a
/// rounded value.
class CurrencyAmountInputFormatter extends TextInputFormatter {
  CurrencyAmountInputFormatter({required String currency, this.allowNegative = false})
    : currency = currency.toUpperCase();

  final String currency;
  final bool allowNegative;

  int get exponent => minorUnitsFor(currency);

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final formatted = formatText(oldValue.text, newValue.text);
    final rawCursor = newValue.selection.baseOffset < 0
        ? newValue.text.length
        : newValue.selection.baseOffset;
    final caret = _caretFor(
      formatted: formatted,
      rawText: newValue.text,
      rawCursor: rawCursor,
      decimalPresent: exponent > 0,
    );
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: caret),
    );
  }

  /// Pure formatting step, exposed so tests and controller reformatting share
  /// the exact same rules without a widget.
  String formatText(String oldText, String newText) {
    final inserted = _insertedText(oldText, newText);
    // A multi-character change is a paste (or a programmatic fill): trust the
    // locale conventions in the raw string like Money.parse does. A one-char
    // edit is handled incrementally so a lone separator stays a decimal mark
    // instead of being mistaken for a thousands group.
    final bulk = oldText.isEmpty ? newText.length > 1 : inserted.length > 1;
    if (bulk) return _formatBulk(newText);
    return _formatIncremental(oldText, newText, inserted);
  }

  String _formatBulk(String raw) {
    final sign = _extractSign(raw);
    final body = sign.body;
    final hasDigit = RegExp(r'\d').hasMatch(body);
    if (!hasDigit) {
      if (sign.negative && (body.isEmpty || body == '.' || body == ',')) return '-';
      return '';
    }
    if (exponent == 0) {
      // Let core own zero-decimal rounding: pasted cents such as 184.300,00
      // round through Money.parse and come back grouped without a fraction.
      final allowed = allowNegative ? _stripInvalid(raw) : _stripInvalid(raw).replaceAll('-', '');
      try {
        final parsed = Money.parse(allowed, currency: currency);
        return Money(parsed.minor, currency).format(withCode: false);
      } on FormatException {
        return '';
      }
    }
    return _formatBulkWithFraction(body, negative: sign.negative);
  }

  String _formatBulkWithFraction(String body, {required bool negative}) {
    final lastDot = body.lastIndexOf('.');
    final lastComma = body.lastIndexOf(',');
    final last = lastDot > lastComma ? lastDot : lastComma;
    int? decimalIndex;
    if (last >= 0) {
      final tail = body.substring(last + 1);
      if (RegExp(r'^\d*$').hasMatch(tail) && tail.isNotEmpty) {
        if (tail.length <= exponent) {
          decimalIndex = last;
        } else if (tail.length != 3) {
          // Too many fraction digits for this asset (for example a pasted
          // 9-decimal value into an 8-decimal wallet): keep it a fraction
          // and truncate below instead of inflating the whole part.
          decimalIndex = last;
        }
      }
    }
    String wholeRaw;
    String fractionRaw;
    if (decimalIndex != null) {
      wholeRaw = body.substring(0, decimalIndex);
      fractionRaw = body.substring(decimalIndex + 1);
    } else {
      wholeRaw = body;
      fractionRaw = '';
    }
    final wholeDigits = wholeRaw.replaceAll(RegExp(r'[^0-9]'), '');
    var fractionDigits = fractionRaw.replaceAll(RegExp(r'[^0-9]'), '');
    if (fractionDigits.length > exponent) {
      fractionDigits = fractionDigits.substring(0, exponent);
    }
    var whole = _trimLeadingZeros(wholeDigits);
    final hasDecimal = decimalIndex != null;
    if (hasDecimal && whole.isEmpty) whole = '0';
    if (whole.isEmpty && !hasDecimal) return negative ? '-' : '';
    final buffer = StringBuffer();
    if (negative) buffer.write('-');
    buffer.write(_groupDigits(whole));
    if (hasDecimal) {
      buffer.write('.');
      buffer.write(fractionDigits);
    }
    return buffer.toString();
  }

  String _formatIncremental(String oldText, String newText, String inserted) {
    final sign = _extractSign(newText);
    final body = sign.body;
    if (exponent == 0) {
      // Zero-decimal assets strip separators while typing; a pasted fraction
      // is rounded by the bulk path through Money.parse.
      final digits = body.replaceAll(RegExp(r'[.,]'), '');
      if (digits.isEmpty) return sign.negative ? '-' : '';
      final whole = _trimLeadingZeros(digits);
      final buffer = StringBuffer();
      if (sign.negative) buffer.write('-');
      buffer.write(_groupDigits(whole));
      return buffer.toString();
    }

    final oldHasDecimal = oldText.contains('.');
    int? decimalIndex;
    final dot = body.indexOf('.');
    if (dot >= 0) {
      // Canonical text has at most one dot; extra separators typed later are
      // ignored when locating the decimal mark.
      decimalIndex = dot;
    } else if ((!oldHasDecimal && (inserted == ',' || inserted == '.')) ||
        (oldHasDecimal && inserted == ',')) {
      // A freshly typed comma (Spanish decimal comma) or dot becomes the
      // decimal separator. Find its position by sanitizing the prefix up to
      // and including the inserted character.
      final info = _insertedInfo(oldText, newText);
      if (info.text.isNotEmpty) {
        final prefixRaw = newText.substring(0, (info.start + 1).clamp(0, newText.length));
        final prefixBody = _extractSign(prefixRaw).body;
        if (prefixBody.isNotEmpty) decimalIndex = prefixBody.length - 1;
      }
    }

    String wholeRaw;
    String fractionRaw;
    final decimalAt = decimalIndex;
    final hasDecimal = decimalAt != null;
    if (decimalAt != null) {
      final index = decimalAt.clamp(0, body.length);
      wholeRaw = body.substring(0, index);
      fractionRaw = body.substring(index + 1);
    } else {
      wholeRaw = body;
      fractionRaw = '';
    }
    final wholeDigits = wholeRaw.replaceAll(RegExp(r'[^0-9]'), '');
    var fractionDigits = fractionRaw.replaceAll(RegExp(r'[^0-9]'), '');
    // Once the decimal point itself was deleted there is no fraction left.
    if (hasDecimal && fractionDigits.length > exponent) {
      fractionDigits = fractionDigits.substring(0, exponent);
    }
    var whole = _trimLeadingZeros(wholeDigits);
    if (hasDecimal && whole.isEmpty) whole = '0';
    if (whole.isEmpty && !hasDecimal) return sign.negative ? '-' : '';
    final buffer = StringBuffer();
    if (sign.negative) buffer.write('-');
    buffer.write(_groupDigits(whole));
    if (hasDecimal) {
      buffer.write('.');
      buffer.write(fractionDigits);
    }
    return buffer.toString();
  }

  ({bool negative, String body}) _extractSign(String raw) {
    var text = _stripInvalid(raw);
    var negative = false;
    if (allowNegative && text.startsWith('-')) {
      negative = true;
    }
    text = text.replaceAll('-', '');
    return (negative: negative, body: text);
  }

  String _stripInvalid(String raw) => raw.replaceAll(RegExp(r'[^0-9.,\-]'), '');

  String _trimLeadingZeros(String digits) {
    if (digits.isEmpty) return digits;
    return digits.replaceFirst(RegExp(r'^0+(?=\d)'), '');
  }

  String _groupDigits(String digits) {
    if (digits.length <= 3) return digits;
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }

  ({int start, String text}) _insertedInfo(String oldText, String newText) {
    var prefix = 0;
    while (prefix < oldText.length && prefix < newText.length && oldText[prefix] == newText[prefix]) {
      prefix++;
    }
    var suffix = 0;
    while (suffix < oldText.length - prefix &&
        suffix < newText.length - prefix &&
        oldText[oldText.length - 1 - suffix] == newText[newText.length - 1 - suffix]) {
      suffix++;
    }
    final end = newText.length - suffix;
    if (end < prefix) return (start: prefix, text: '');
    return (start: prefix, text: newText.substring(prefix, end));
  }

  String _insertedText(String oldText, String newText) => _insertedInfo(oldText, newText).text;

  int _caretFor({
    required String formatted,
    required String rawText,
    required int rawCursor,
    required bool decimalPresent,
  }) {
    final cursor = rawCursor.clamp(0, rawText.length);
    final before = rawText.substring(0, cursor);
    final digitsBefore = before.replaceAll(RegExp(r'[^0-9]'), '').length;
    var pos = 0;
    if (formatted.startsWith('-') && before.contains('-')) pos = 1;
    if (decimalPresent && digitsBefore == 0 && (before.endsWith('.') || before.endsWith(','))) {
      final dot = formatted.indexOf('.');
      if (dot >= 0) return (dot + 1).clamp(0, formatted.length);
    }
    var seen = 0;
    while (pos < formatted.length && seen < digitsBefore) {
      final unit = formatted.codeUnitAt(pos);
      if (unit >= 0x30 && unit <= 0x39) seen++;
      pos++;
    }
    if (decimalPresent && pos < formatted.length && formatted.codeUnitAt(pos) == 0x2E) {
      if (before.endsWith('.') || before.endsWith(',')) pos++;
    }
    return pos.clamp(0, formatted.length);
  }
}

/// Reformat [text] from [fromCurrency]'s exponent to [toCurrency]'s exponent.
///
/// The numeric value is preserved as closely as the new precision allows:
/// USD `1,234.56` becomes COP `1,235`, and switching back turns COP `1,235`
/// into USD `1,235.00`. Rounding is half away from zero, matching Money.parse.
String reformatCurrencyAmount(
  String text, {
  required String fromCurrency,
  required String toCurrency,
  bool allowNegative = true,
}) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return '';
  if (trimmed == '-') return allowNegative ? '-' : '';
  final input = allowNegative ? trimmed : trimmed.replaceAll('-', '');
  final Money parsed;
  try {
    parsed = Money.parse(input, currency: fromCurrency);
  } on FormatException {
    return '';
  }
  final fromExponent = minorUnitsFor(fromCurrency);
  final toExponent = minorUnitsFor(toCurrency);
  var magnitude = BigInt.from(parsed.minor.abs());
  if (toExponent > fromExponent) {
    magnitude *= _pow10(toExponent - fromExponent);
  } else if (toExponent < fromExponent) {
    final divisor = _pow10(fromExponent - toExponent);
    magnitude = (magnitude + divisor ~/ BigInt.two) ~/ divisor;
  }
  var minor = magnitude.toInt();
  if (parsed.minor < 0 && allowNegative) minor = -minor;
  if (!allowNegative && minor < 0) minor = -minor;
  return Money(minor, toCurrency).format(withCode: false);
}

BigInt _pow10(int exponent) {
  var value = BigInt.one;
  for (var i = 0; i < exponent; i++) {
    value *= BigInt.from(10);
  }
  return value;
}

/// Updates [controller] in place after the selected currency changes.
void reformatCurrencyAmountController(
  TextEditingController controller, {
  required String fromCurrency,
  required String toCurrency,
  bool allowNegative = true,
}) {
  final next = reformatCurrencyAmount(
    controller.text,
    fromCurrency: fromCurrency,
    toCurrency: toCurrency,
    allowNegative: allowNegative,
  );
  if (next == controller.text) return;
  controller.value = TextEditingValue(
    text: next,
    selection: TextSelection.collapsed(offset: next.length),
  );
}

/// A Sundial-styled money field with live grouping and asset-aware decimals.
class CurrencyAmountField extends StatefulWidget {
  const CurrencyAmountField({
    super.key,
    required this.label,
    required this.controller,
    required this.currency,
    this.allowNegative = false,
    this.hintText,
    this.helperText,
    this.validator,
    this.onChanged,
    this.autofocus = false,
    this.enabled = true,
    this.textInputAction,
  });

  final String label;
  final TextEditingController controller;
  final String currency;
  final bool allowNegative;
  final String? hintText;
  final String? helperText;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onChanged;
  final bool autofocus;
  final bool enabled;
  final TextInputAction? textInputAction;

  @override
  State<CurrencyAmountField> createState() => _CurrencyAmountFieldState();
}

class _CurrencyAmountFieldState extends State<CurrencyAmountField> {
  @override
  void didUpdateWidget(covariant CurrencyAmountField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currency != widget.currency) {
      // The controller carries a value in the old asset's exponent; convert
      // it before the next frame so the visible figure and stored minor units
      // never disagree about decimal places.
      reformatCurrencyAmountController(
        widget.controller,
        fromCurrency: oldWidget.currency,
        toCurrency: widget.currency,
        allowNegative: widget.allowNegative,
      );
    } else if (oldWidget.allowNegative && !widget.allowNegative) {
      final text = widget.controller.text;
      if (text.startsWith('-')) {
        final next = text.substring(1);
        final offset = (widget.controller.selection.baseOffset - 1).clamp(0, next.length);
        widget.controller.value = TextEditingValue(
          text: next,
          selection: TextSelection.collapsed(offset: offset),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final formatter = CurrencyAmountInputFormatter(
      currency: widget.currency,
      allowNegative: widget.allowNegative,
    );
    final hasDecimals = minorUnitsFor(widget.currency) > 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SundialFieldLabel(widget.label),
        Semantics(
          label: widget.label,
          child: TextFormField(
            controller: widget.controller,
            autofocus: widget.autofocus,
            enabled: widget.enabled,
            textInputAction: widget.textInputAction,
            keyboardType: TextInputType.numberWithOptions(decimal: hasDecimals, signed: widget.allowNegative),
            inputFormatters: [formatter],
            validator: widget.validator,
            onChanged: widget.onChanged,
            decoration: InputDecoration(hintText: widget.hintText, helperText: widget.helperText),
          ),
        ),
      ],
    );
  }
}

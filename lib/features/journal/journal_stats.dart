import 'package:sundial_core/sundial_core.dart';

import '../../models/journal_entry.dart';

/// One tag's journal footprint.
class JournalTagStat {
  const JournalTagStat({
    required this.tagId,
    required this.count,
    required this.amountByCurrency,
    required this.amountEntries,
  });

  final String tagId;
  final int count;
  final Map<String, double> amountByCurrency;
  final int amountEntries;
}

/// One currency total across a journal range.
class JournalCurrencyTotal {
  const JournalCurrencyTotal({required this.currency, required this.total, required this.entries});

  final String currency;
  final double total;
  final int entries;
}

/// Aggregated journal patterns for a range.
///
/// This is deliberately independent of Flutter and of the database so the
/// screen and the MCP summary use exactly the same arithmetic.
class JournalStats {
  const JournalStats({
    required this.entryCount,
    required this.activeDays,
    required this.amountEntries,
    required this.weekdayCounts,
    required this.monthCounts,
    required this.tags,
    required this.currencies,
    this.firstDate,
    this.lastDate,
  });

  final int entryCount;
  final int activeDays;
  final int amountEntries;

  /// Monday-first counts, index 0 = Monday … index 6 = Sunday.
  final List<int> weekdayCounts;

  /// January-first counts, index 0 = January.
  final List<int> monthCounts;

  /// Tags sorted by frequency, then by id for a stable result.
  final List<JournalTagStat> tags;

  /// Currencies sorted by total, largest first.
  final List<JournalCurrencyTotal> currencies;

  final LocalDate? firstDate;
  final LocalDate? lastDate;
}

JournalStats computeJournalStats(Iterable<JournalEntry> source) {
  final entries = [
    for (final entry in source)
      if (entry.deletedAt == null) entry,
  ];
  final days = <int>{};
  final weekdays = List<int>.filled(7, 0);
  final months = List<int>.filled(12, 0);
  final tagCounts = <String, int>{};
  final tagAmounts = <String, Map<String, double>>{};
  final tagAmountEntries = <String, int>{};
  final currencyTotals = <String, double>{};
  final currencyEntries = <String, int>{};
  var amountEntries = 0;
  LocalDate? firstDate;
  LocalDate? lastDate;

  for (final entry in entries) {
    days.add(entry.date.key);
    weekdays[entry.date.weekday - 1]++;
    months[entry.date.month - 1]++;
    if (firstDate == null || entry.date.isBefore(firstDate)) firstDate = entry.date;
    if (lastDate == null || entry.date.isAfter(lastDate)) lastDate = entry.date;

    final amount = entry.amount;
    if (amount != null) {
      amountEntries++;
      final currency = entry.currency.trim();
      currencyTotals[currency] = (currencyTotals[currency] ?? 0) + amount;
      currencyEntries[currency] = (currencyEntries[currency] ?? 0) + 1;
    }

    for (final tagId in entry.tagIds) {
      tagCounts[tagId] = (tagCounts[tagId] ?? 0) + 1;
      if (amount == null) continue;
      tagAmountEntries[tagId] = (tagAmountEntries[tagId] ?? 0) + 1;
      final amounts = tagAmounts[tagId] ??= <String, double>{};
      final currency = entry.currency.trim();
      amounts[currency] = (amounts[currency] ?? 0) + amount;
    }
  }

  final tags =
      [
        for (final tagId in tagCounts.keys)
          JournalTagStat(
            tagId: tagId,
            count: tagCounts[tagId]!,
            amountByCurrency: tagAmounts[tagId] ?? const <String, double>{},
            amountEntries: tagAmountEntries[tagId] ?? 0,
          ),
      ]..sort((a, b) {
        final byCount = b.count.compareTo(a.count);
        return byCount != 0 ? byCount : a.tagId.compareTo(b.tagId);
      });

  final currencies =
      [
        for (final currency in currencyTotals.keys)
          JournalCurrencyTotal(
            currency: currency,
            total: currencyTotals[currency]!,
            entries: currencyEntries[currency] ?? 0,
          ),
      ]..sort((a, b) {
        final byTotal = b.total.compareTo(a.total);
        return byTotal != 0 ? byTotal : a.currency.compareTo(b.currency);
      });

  return JournalStats(
    entryCount: entries.length,
    activeDays: days.length,
    amountEntries: amountEntries,
    weekdayCounts: weekdays,
    monthCounts: months,
    tags: tags,
    currencies: currencies,
    firstDate: firstDate,
    lastDate: lastDate,
  );
}

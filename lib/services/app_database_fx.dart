part of 'app_database.dart';

/// How old a cached rate is, in the three bands the UI distinguishes.
enum FxFreshness { fresh, recent, stale }

/// One cached exchange rate, keyed by pair and date.
class FxRateEntry {
  const FxRateEntry({
    required this.base,
    required this.quote,
    required this.date,
    required this.rateText,
    required this.source,
    required this.provider,
    required this.fetchedAt,
  });

  final String base;
  final String quote;
  final LocalDate date;

  /// The published decimal, kept as text so it never passes through a double.
  final String rateText;

  /// `frankfurter` or `manual`.
  final String source;
  final String provider;
  final DateTime fetchedAt;
}

/// The outcome of a cache lookup: what rate applies, for which real date, and
/// how much it should be trusted.
class FxResolution {
  const FxResolution({
    required this.base,
    required this.quote,
    required this.rateText,
    required this.actualDate,
    required this.requestedDate,
    required this.source,
    required this.fetchDate,
    required this.freshness,
  });

  final String base;
  final String quote;
  final String rateText;

  /// The date the rate really belongs to, which may be earlier than the one
  /// asked for on a weekend or holiday.
  final LocalDate actualDate;
  final LocalDate requestedDate;
  final String source;

  /// When the row was written, for the 6-hour freshness check.
  final DateTime fetchDate;
  final FxFreshness freshness;

  bool get lookedBack => actualDate != requestedDate;
}

/// Device-local exchange-rate cache.
///
/// The cache is deliberately keyed by date rather than "latest value": a
/// conversion of an old transaction needs the rate of that day, and an offline
/// balance needs to know how old the number it shows is.
extension FxDatabase on AppDatabase {
  /// A rate fetched more than this ago is shown dimmed with "as of".
  static const fxRecentWindow = Duration(hours: 36);

  /// A rate older than this is shown with a warning chip.
  static const fxStaleWindow = Duration(days: 7);

  /// Today's row is refreshed at most this often while the app is open.
  static const fxTodayTtl = Duration(hours: 6);

  Future<FxRateEntry?> readFxRate(String base, String quote, LocalDate date) async {
    final row =
        await (select(fxRateRecords)..where(
              (row) =>
                  row.base.equals(base.toUpperCase()) &
                  row.quote.equals(quote.toUpperCase()) &
                  row.rateDateKey.equals(date.key),
            ))
            .getSingleOrNull();
    return row == null ? null : _fxEntryFromRow(row);
  }

  /// Every manual row, ordered by pair and newest date first.
  Future<List<FxRateEntry>> readManualFxRates() async {
    final query = select(fxRateRecords)
      ..where((row) => row.source.equals('manual'))
      ..orderBy([
        (row) => OrderingTerm(expression: row.base),
        (row) => OrderingTerm(expression: row.quote),
        (row) => OrderingTerm(expression: row.rateDateKey, mode: OrderingMode.desc),
      ]);
    final rows = await query.get();
    return rows.map(_fxEntryFromRow).toList(growable: false);
  }

  /// Deletes the exact row for [base], [quote] and [date]; returns whether one
  /// existed.
  Future<bool> deleteFxRate(String base, String quote, LocalDate date) async {
    final deleted =
        await (delete(fxRateRecords)..where(
              (row) =>
                  row.base.equals(base.toUpperCase()) &
                  row.quote.equals(quote.toUpperCase()) &
                  row.rateDateKey.equals(date.key),
            ))
            .go();
    return deleted > 0;
  }

  /// The newest row on or before [notAfter], if any.
  Future<FxRateEntry?> readLatestFxRate(String base, String quote, {LocalDate? notAfter}) async {
    final query = select(fxRateRecords)
      ..where((row) => row.base.equals(base.toUpperCase()) & row.quote.equals(quote.toUpperCase()))
      ..orderBy([(row) => OrderingTerm(expression: row.rateDateKey, mode: OrderingMode.desc)])
      ..limit(1);
    if (notAfter != null) query.where((row) => row.rateDateKey.isSmallerOrEqualValue(notAfter.key));
    final row = await query.getSingleOrNull();
    return row == null ? null : _fxEntryFromRow(row);
  }

  /// Every cached rate row, newest date first within each pair. Used by the
  /// Manage exchange rates screen; the cache is device-local and reproducible.
  Future<List<FxRateEntry>> readAllFxRates() async {
    final rows =
        await (select(fxRateRecords)..orderBy([
              (row) => OrderingTerm.asc(row.base),
              (row) => OrderingTerm.asc(row.quote),
              (row) => OrderingTerm.desc(row.rateDateKey),
            ]))
            .get();
    return [for (final row in rows) _fxEntryFromRow(row)];
  }

  /// Writes a rate. A manual row always wins; a provider refresh returns false
  /// instead of overwriting one.
  Future<bool> writeFxRate(FxRateEntry entry) async {
    final base = entry.base.toUpperCase();
    final quote = entry.quote.toUpperCase();
    final existing = await readFxRate(base, quote, entry.date);
    if (existing != null && existing.source == 'manual' && entry.source != 'manual') return false;
    await into(fxRateRecords).insertOnConflictUpdate(
      FxRateRecordsCompanion.insert(
        base: base,
        quote: quote,
        rateDateKey: entry.date.key,
        rateText: entry.rateText,
        source: Value(entry.source),
        provider: Value(entry.provider),
        fetchedAt: entry.fetchedAt,
      ),
    );
    return true;
  }

  /// Resolves the best cached rate for [date], walking back at most
  /// [maxLookbackDays] days. Same-currency is the identity and touches no row.
  Future<FxResolution?> resolveFxRate({
    required String base,
    required String quote,
    required LocalDate date,
    int maxLookbackDays = 7,
    DateTime? now,
  }) async {
    final b = base.toUpperCase();
    final q = quote.toUpperCase();
    final stamp = now ?? DateTime.now();
    if (b == q) {
      return FxResolution(
        base: b,
        quote: q,
        rateText: '1',
        actualDate: date,
        requestedDate: date,
        source: 'identity',
        fetchDate: stamp,
        freshness: FxFreshness.fresh,
      );
    }
    final entry = await readLatestFxRate(b, q, notAfter: date);
    if (entry == null) return null;
    // Current-date display keeps the latest cached row however old it is: the
    // UI labels it by date and freshness, and going offline for more than a
    // week must not blank every balance. Historical lookups stay bounded to a
    // week's walkback for weekends and holidays.
    final today = LocalDate.fromDateTime(stamp);
    final isCurrent = !date.isBefore(today);
    if (!isCurrent && date.differenceInDays(entry.date) > maxLookbackDays) return null;
    return FxResolution(
      base: b,
      quote: q,
      rateText: entry.rateText,
      actualDate: entry.date,
      requestedDate: date,
      source: entry.source,
      fetchDate: entry.fetchedAt,
      freshness: fxFreshnessOf(entry.fetchedAt, stamp),
    );
  }

  /// Deletes cached rates, for one pair or everything.
  Future<void> clearFxRates({String? base, String? quote}) async {
    final query = delete(fxRateRecords);
    if (base != null) query.where((row) => row.base.equals(base.toUpperCase()));
    if (quote != null) query.where((row) => row.quote.equals(quote.toUpperCase()));
    await query.go();
  }

  static FxFreshness fxFreshnessOf(DateTime fetchedAt, DateTime now) {
    final age = now.difference(fetchedAt);
    if (age < fxRecentWindow) return FxFreshness.fresh;
    if (age < fxStaleWindow) return FxFreshness.recent;
    return FxFreshness.stale;
  }
}

FxRateEntry _fxEntryFromRow(FxRateRow row) => FxRateEntry(
  base: row.base,
  quote: row.quote,
  date: LocalDate.fromKey(row.rateDateKey),
  rateText: row.rateText,
  source: row.source,
  provider: row.provider,
  fetchedAt: row.fetchedAt,
);

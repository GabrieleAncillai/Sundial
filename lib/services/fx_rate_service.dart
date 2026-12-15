import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:sundial_core/sundial_core.dart';

import 'app_database.dart';

/// Outcome of a bulk refresh: how many pairs refreshed and how many failed.
class FxRefreshSummary {
  const FxRefreshSummary({required this.updated, required this.failed});

  final int updated;
  final int failed;
}

/// One published rate for a pair on a date.
class FxQuote {
  const FxQuote({required this.base, required this.quote, required this.date, required this.rateText});

  final String base;
  final String quote;
  final LocalDate date;
  final String rateText;
}

/// The narrow seam the service needs: one pair, optionally on a date.
abstract class FxRateClient {
  Future<FxQuote?> latest(String base, String quote, {LocalDate? date});
}

/// The provider does not serve this pair (HTTP 422/404). Callers should offer a
/// manual rate instead of retrying.
class FxUnsupportedPairException implements Exception {
  const FxUnsupportedPairException(this.base, this.quote);

  final String base;
  final String quote;

  @override
  String toString() => 'FxUnsupportedPairException($base→$quote)';
}

/// Transport failure: timeout, socket error or a 5xx after the retry.
class FxNetworkException implements Exception {
  const FxNetworkException(this.message);

  final String message;

  @override
  String toString() => 'FxNetworkException($message)';
}

/// Keyless Frankfurter v2 client.
///
/// v1 is deprecated and does not carry COP, so v2 is the only endpoint used.
/// Only currency codes and a date go out; no amount, account or identifier.
class FrankfurterFxClient implements FxRateClient {
  FrankfurterFxClient({
    this.scheme = 'https',
    this.host = 'api.frankfurter.dev',
    this.port,
    HttpClient Function()? clientFactory,
    this.timeout = const Duration(seconds: 8),
    this.retryDelay = const Duration(milliseconds: 300),
  }) : _clientFactory = clientFactory ?? HttpClient.new;

  final String scheme;
  final String host;
  final int? port;
  final HttpClient Function() _clientFactory;
  final Duration timeout;
  final Duration retryDelay;

  Uri _uri(String base, String quote, LocalDate? date) => Uri(
    scheme: scheme,
    host: host,
    port: port,
    path: '/v2/rate/${base.toUpperCase()}/${quote.toUpperCase()}',
    queryParameters: date == null ? null : {'date': date.iso},
  );

  @override
  Future<FxQuote?> latest(String base, String quote, {LocalDate? date}) async {
    final uri = _uri(base, quote, date);
    for (var attempt = 0; ; attempt++) {
      try {
        return await _fetchOnce(uri);
      } on FxUnsupportedPairException {
        rethrow;
      } on FxNetworkException {
        if (attempt >= 1) rethrow;
        await Future<void>.delayed(retryDelay);
      }
    }
  }

  Future<FxQuote?> _fetchOnce(Uri uri) async {
    final client = _clientFactory();
    try {
      final request = await client.getUrl(uri).timeout(timeout);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close().timeout(timeout);
      const maxResponseBytes = 64 * 1024;
      final builder = BytesBuilder(copy: false);
      await for (final chunk in response.timeout(timeout)) {
        builder.add(chunk);
        if (builder.length > maxResponseBytes) {
          throw const FxNetworkException('Response too large');
        }
      }
      final body = utf8.decode(builder.takeBytes(), allowMalformed: true);
      if (response.statusCode == 422 || response.statusCode == 404) {
        final segments = uri.pathSegments;
        throw FxUnsupportedPairException(
          segments.length >= 4 ? segments[2] : '?',
          segments.length >= 4 ? segments[3] : '?',
        );
      }
      if (response.statusCode != 200) {
        throw FxNetworkException('HTTP ${response.statusCode}');
      }
      final decoded = jsonDecode(body);
      // `/v2/rate/{base}/{quote}` answers with a single object; the batch
      // `/v2/rates` endpoint answers with an array. Accept both so a provider
      // change or a shared fixture never turns into "Unexpected response shape".
      Map<Object?, Object?>? row;
      if (decoded is Map) {
        row = decoded;
      } else if (decoded is List) {
        if (decoded.isEmpty) return null;
        final first = decoded.first;
        if (first is! Map) throw const FxNetworkException('Unexpected rate row');
        row = first;
      } else {
        throw const FxNetworkException('Unexpected response shape');
      }
      final rate = row['rate'];
      final dateText = row['date'];
      if (rate is! num || dateText is! String) throw const FxNetworkException('Malformed rate row');
      final baseText = row['base'] is String ? row['base'] as String : uri.pathSegments[2];
      final quoteText = row['quote'] is String ? row['quote'] as String : uri.pathSegments[3];
      return FxQuote(
        base: baseText.toUpperCase(),
        quote: quoteText.toUpperCase(),
        date: LocalDate.parse(dateText),
        rateText: rate.toString(),
      );
    } on FxUnsupportedPairException {
      rethrow;
    } on FxNetworkException {
      rethrow;
    } on TimeoutException {
      throw const FxNetworkException('Timed out');
    } on SocketException catch (error) {
      throw FxNetworkException(error.message);
    } on HttpException catch (error) {
      throw FxNetworkException(error.message);
    } on FormatException catch (error) {
      throw FxNetworkException('Malformed response: ${error.message}');
    } finally {
      client.close(force: true);
    }
  }
}

/// Resolves rates through the local cache first and the network only when the
/// policy allows it (docs/finance §6.2).
///
/// Historical rows never expire. Today's row is refreshed at most once every
/// six hours while the app is open, and a failed refresh falls back to what is
/// already cached instead of hiding the number.
class FxRateService {
  FxRateService(this._database, this._client, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final AppDatabase _database;
  final FxRateClient _client;
  final DateTime Function() _clock;

  Future<FxResolution?> resolve({
    required String base,
    required String quote,
    required LocalDate date,
    bool allowNetwork = false,
  }) async {
    final b = base.toUpperCase();
    final q = quote.toUpperCase();
    final now = _clock();
    final today = LocalDate.fromDateTime(now);
    if (b == q) {
      return FxResolution(
        base: b,
        quote: q,
        rateText: '1',
        actualDate: date,
        requestedDate: date,
        source: 'identity',
        fetchDate: now,
        freshness: FxFreshness.fresh,
      );
    }

    final cached = await _database.resolveFxRate(base: b, quote: q, date: date, now: now);
    final isPast = date.isBefore(today);

    if (cached != null) {
      if (isPast) return cached;
      final age = now.difference(cached.fetchDate);
      if (age < FxDatabase.fxTodayTtl || !allowNetwork) return cached;
      // The row is older than the TTL and network is allowed: refresh, but keep
      // the stale number if the refresh fails.
      try {
        final refreshed = await _fetchAndStore(b, q, null, date, now);
        return refreshed ?? cached;
      } on FxNetworkException {
        return cached;
      }
    }

    if (!allowNetwork) return null;

    if (isPast) {
      // Ask for the exact date, then walk back up to a week: a weekend or a
      // holiday has no row of its own.
      for (var offset = 0; offset <= 7; offset++) {
        final quoteResult = await _fetchAndStore(b, q, date.addDays(-offset), date, now);
        if (quoteResult != null) return quoteResult;
      }
      return null;
    }

    // Today: the provider answers with its latest published date, which may be
    // an earlier business day. An empty array falls back over the last week.
    final latest = await _fetchAndStore(b, q, null, date, now);
    if (latest != null) return latest;
    for (var offset = 1; offset <= 7; offset++) {
      final fallback = await _fetchAndStore(b, q, today.addDays(-offset), date, now);
      if (fallback != null) return fallback;
    }
    return null;
  }

  Future<int?> convertMinor({
    required int amountMinor,
    required String from,
    required String to,
    required LocalDate date,
    bool allowNetwork = false,
  }) async {
    if (from.toUpperCase() == to.toUpperCase()) return amountMinor;
    final resolution = await resolve(base: from, quote: to, date: date, allowNetwork: allowNetwork);
    if (resolution == null) return null;
    return ExchangeRate.parse(resolution.rateText).convert(amountMinor, fromCurrency: from, toCurrency: to);
  }

  /// Refreshes every distinct pair in [pairs] once, ignoring the six-hour TTL.
  /// Used by "Manage exchange rates": each pair is independent, so an
  /// unsupported or offline pair fails without blocking the rest.
  Future<FxRefreshSummary> refreshAll(Iterable<({String base, String quote})> pairs) async {
    final now = _clock();
    final today = LocalDate.fromDateTime(now);
    final seen = <String>{};
    var updated = 0;
    var failed = 0;
    for (final pair in pairs) {
      final base = pair.base.toUpperCase();
      final quote = pair.quote.toUpperCase();
      if (base == quote) continue;
      if (!seen.add('$base>$quote')) continue;
      try {
        final fresh = await _fetchAndStore(base, quote, null, today, now);
        if (fresh == null) {
          failed++;
        } else {
          updated++;
        }
      } on FxUnsupportedPairException {
        failed++;
      } on FxNetworkException {
        failed++;
      } catch (_) {
        failed++;
      }
    }
    return FxRefreshSummary(updated: updated, failed: failed);
  }

  /// Fetches the latest quote now, ignoring the six-hour TTL, for the settings
  /// "Refresh now" action. Falls back to the cached row on a network failure.
  Future<FxResolution?> refreshLatest(String base, String quote, {LocalDate? date}) async {
    final now = _clock();
    final b = base.toUpperCase();
    final q = quote.toUpperCase();
    final requested = date ?? LocalDate.fromDateTime(now);
    try {
      final fresh = await _fetchAndStore(b, q, date, requested, now);
      if (fresh != null) return fresh;
    } on FxNetworkException {
      // Fall through to whatever is cached.
    }
    return _database.resolveFxRate(base: b, quote: q, date: requested, now: now);
  }

  Future<FxResolution?> _fetchAndStore(
    String base,
    String quote,
    LocalDate? requestDate,
    LocalDate requestedDate,
    DateTime now,
  ) async {
    final quoteResult = await _client.latest(base, quote, date: requestDate);
    if (quoteResult == null) return null;
    final entry = FxRateEntry(
      base: base,
      quote: quote,
      date: quoteResult.date,
      rateText: quoteResult.rateText,
      source: 'frankfurter',
      provider: 'frankfurter',
      fetchedAt: now,
    );
    await _database.writeFxRate(entry);
    // A manual row may have won the write; report what is actually stored.
    final stored = await _database.readFxRate(base, quote, quoteResult.date) ?? entry;
    return FxResolution(
      base: base,
      quote: quote,
      rateText: stored.rateText,
      actualDate: stored.date,
      requestedDate: requestedDate,
      source: stored.source,
      fetchDate: stored.fetchedAt,
      freshness: FxDatabase.fxFreshnessOf(stored.fetchedAt, now),
    );
  }
}

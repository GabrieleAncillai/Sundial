import 'dart:ffi';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/models/app_settings.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial/services/fx_rate_service.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:sqlite3/open.dart';

class _FakeClient implements FxRateClient {
  final Map<String, FxQuote> quotes = {};
  int calls = 0;
  Object? failWith;

  @override
  Future<FxQuote?> latest(String base, String quote, {LocalDate? date}) async {
    calls++;
    if (failWith != null) throw failWith!;
    return quotes['$base/$quote@${date?.iso ?? 'latest'}'] ?? quotes['$base/$quote'];
  }
}

void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
  });

  final today = LocalDate.parse('2026-12-13');
  final now = DateTime(2026, 12, 13, 12);

  late AppDatabase database;
  late _FakeClient client;
  late FxRateService service;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'America/Bogota');
    client = _FakeClient();
    service = FxRateService(database, client, clock: () => now);
  });

  tearDown(() => database.close());

  Future<bool> cacheRate({
    required String base,
    required String quote,
    required LocalDate date,
    required String rate,
    required DateTime fetchedAt,
    String source = 'frankfurter',
  }) => database.writeFxRate(
    FxRateEntry(
      base: base,
      quote: quote,
      date: date,
      rateText: rate,
      source: source,
      provider: source == 'manual' ? 'manual' : 'frankfurter',
      fetchedAt: fetchedAt,
    ),
  );

  test('same currency is the identity and never touches the client', () async {
    final resolution = await service.resolve(base: 'USD', quote: 'usd', date: today, allowNetwork: true);
    expect(resolution?.rateText, '1');
    expect(resolution?.source, 'identity');
    expect(client.calls, 0);
  });

  test('a cached historical row is returned without any network call', () async {
    await cacheRate(
      base: 'USD',
      quote: 'COP',
      date: LocalDate.parse('2025-01-02'),
      rate: '4414.16',
      fetchedAt: now,
    );

    final resolution = await service.resolve(
      base: 'USD',
      quote: 'COP',
      date: LocalDate.parse('2025-01-02'),
      allowNetwork: true,
    );
    expect(resolution?.rateText, '4414.16');
    expect(resolution?.actualDate, LocalDate.parse('2025-01-02'));
    expect(resolution?.freshness, FxFreshness.fresh);
    expect(client.calls, 0);
  });

  test('a today row older than six hours refreshes once when online', () async {
    await cacheRate(
      base: 'USD',
      quote: 'COP',
      date: today,
      rate: '3500.00',
      fetchedAt: now.subtract(const Duration(hours: 7)),
    );
    client.quotes['USD/COP@latest'] = FxQuote(base: 'USD', quote: 'COP', date: today, rateText: '3507.56');

    final resolution = await service.resolve(base: 'USD', quote: 'COP', date: today, allowNetwork: true);
    expect(client.calls, 1);
    expect(resolution?.rateText, '3507.56');

    final stored = await database.readFxRate('USD', 'COP', today);
    expect(stored?.rateText, '3507.56');
    expect(stored?.fetchedAt, now);
  });

  test('the same stale row is used offline without a request', () async {
    await cacheRate(
      base: 'USD',
      quote: 'COP',
      date: today,
      rate: '3500.00',
      fetchedAt: now.subtract(const Duration(hours: 7)),
    );

    final resolution = await service.resolve(base: 'USD', quote: 'COP', date: today, allowNetwork: false);
    expect(client.calls, 0);
    expect(resolution?.rateText, '3500.00');
    expect(resolution?.freshness, FxFreshness.fresh);
  });

  test('a failed refresh keeps the stale number', () async {
    await cacheRate(
      base: 'USD',
      quote: 'COP',
      date: today,
      rate: '3500.00',
      fetchedAt: now.subtract(const Duration(hours: 7)),
    );
    client.failWith = const FxNetworkException('offline');

    final resolution = await service.resolve(base: 'USD', quote: 'COP', date: today, allowNetwork: true);
    expect(resolution?.rateText, '3500.00');
    expect(client.calls, 1);
  });

  test('a missing date walks back and reports the real date', () async {
    final threeDaysAgo = today.addDays(-3);
    await cacheRate(base: 'USD', quote: 'COP', date: threeDaysAgo, rate: '3490.00', fetchedAt: now);

    final resolution = await service.resolve(base: 'USD', quote: 'COP', date: today, allowNetwork: false);
    expect(resolution?.actualDate, threeDaysAgo);
    expect(resolution?.lookedBack, isTrue);
    expect(resolution?.rateText, '3490.00');
  });

  test('walk-back stops after seven days for a historical date', () async {
    final requested = today.addDays(-1);
    await cacheRate(base: 'USD', quote: 'COP', date: requested.addDays(-9), rate: '3400.00', fetchedAt: now);

    final resolution = await service.resolve(base: 'USD', quote: 'COP', date: requested, allowNetwork: false);
    expect(resolution, isNull);
  });

  test('the current date keeps the latest cached rate even after seven offline days', () async {
    final cachedDate = today.addDays(-9);
    await cacheRate(
      base: 'USD',
      quote: 'COP',
      date: cachedDate,
      rate: '3400.00',
      fetchedAt: now.subtract(const Duration(days: 9)),
    );

    final resolution = await service.resolve(base: 'USD', quote: 'COP', date: today, allowNetwork: false);
    expect(resolution?.rateText, '3400.00');
    expect(resolution?.actualDate, cachedDate);
    expect(resolution?.lookedBack, isTrue);
    expect(resolution?.freshness, FxFreshness.stale);
  });

  test('a manual rate beats a provider row and is never overwritten', () async {
    final first = await cacheRate(
      base: 'USD',
      quote: 'COP',
      date: today,
      rate: '4000.00',
      fetchedAt: now,
      source: 'manual',
    );
    expect(first, isTrue);

    final provider = await cacheRate(base: 'USD', quote: 'COP', date: today, rate: '3507.56', fetchedAt: now);
    expect(provider, isFalse);

    final stored = await database.readFxRate('USD', 'COP', today);
    expect(stored?.rateText, '4000.00');
    expect(stored?.source, 'manual');
  });

  test('a refresh cannot replace a manual row through the service either', () async {
    await cacheRate(
      base: 'USD',
      quote: 'COP',
      date: today,
      rate: '4000.00',
      fetchedAt: now.subtract(const Duration(hours: 9)),
      source: 'manual',
    );
    client.quotes['USD/COP@latest'] = FxQuote(base: 'USD', quote: 'COP', date: today, rateText: '3507.56');

    final resolution = await service.resolve(base: 'USD', quote: 'COP', date: today, allowNetwork: true);
    expect(client.calls, 1);
    expect(resolution?.rateText, '4000.00');
    expect(resolution?.source, 'manual');
  });

  test('freshness bands follow the documented thresholds', () {
    expect(FxDatabase.fxFreshnessOf(now.subtract(const Duration(hours: 35)), now), FxFreshness.fresh);
    expect(FxDatabase.fxFreshnessOf(now.subtract(const Duration(hours: 37)), now), FxFreshness.recent);
    expect(FxDatabase.fxFreshnessOf(now.subtract(const Duration(days: 6)), now), FxFreshness.recent);
    expect(FxDatabase.fxFreshnessOf(now.subtract(const Duration(days: 8)), now), FxFreshness.stale);
  });

  test('an unsupported pair propagates instead of being cached as zero', () async {
    client.failWith = const FxUnsupportedPairException('XYZ', 'USD');

    await expectLater(
      service.resolve(base: 'XYZ', quote: 'USD', date: today, allowNetwork: true),
      throwsA(isA<FxUnsupportedPairException>()),
    );
    expect(await database.readFxRate('XYZ', 'USD', today), isNull);
  });

  test('convertMinor rounds like the live COP example', () async {
    client.quotes['COP/USD@latest'] = FxQuote(base: 'COP', quote: 'USD', date: today, rateText: '0.0002851');
    final usd = await service.convertMinor(
      amountMinor: 1284000,
      from: 'COP',
      to: 'USD',
      date: today,
      allowNetwork: true,
    );
    expect(usd, 36607);

    client.quotes['USD/COP@latest'] = FxQuote(base: 'USD', quote: 'COP', date: today, rateText: '3498.20');
    final cop = await service.convertMinor(
      amountMinor: 30000,
      from: 'USD',
      to: 'COP',
      date: today,
      allowNetwork: true,
    );
    expect(cop, 1049460);
  });

  test('settings default exchange rates off and the display currency to USD', () {
    const defaults = AppSettings();
    expect(defaults.financeFxEnabled, isFalse);
    expect(defaults.financeDisplayCurrency, 'USD');

    final parsed = AppSettings.fromMap({
      SettingsKeys.financeFxEnabled: 'true',
      SettingsKeys.financeDisplayCurrency: 'eur',
    });
    expect(parsed.financeFxEnabled, isTrue);
    expect(parsed.financeDisplayCurrency, 'EUR');

    final invalid = AppSettings.fromMap({SettingsKeys.financeDisplayCurrency: 'euro'});
    expect(invalid.financeDisplayCurrency, 'USD');
  });

  test('refreshAll updates independent pairs and counts failures', () async {
    client.quotes['USD/COP@latest'] = FxQuote(base: 'USD', quote: 'COP', date: today, rateText: '3507.56');
    client.quotes['EUR/USD@latest'] = FxQuote(base: 'EUR', quote: 'USD', date: today, rateText: '1.0842');
    // BTC/COP is missing from the fake client -> counts as failed, no throw.
    final summary = await service.refreshAll([
      (base: 'USD', quote: 'COP'),
      (base: 'EUR', quote: 'USD'),
      (base: 'BTC', quote: 'COP'),
      (base: 'usd', quote: 'cop'), // duplicate ignored
    ]);
    expect(summary.updated, 2);
    expect(summary.failed, 1);
    expect((await database.readFxRate('USD', 'COP', today))?.rateText, '3507.56');
    expect(await database.readFxRate('BTC', 'COP', today), isNull);
  });

  test('refreshAll counts unsupported pairs as failed instead of throwing', () async {
    client.failWith = const FxUnsupportedPairException('XYZ', 'USD');
    final summary = await service.refreshAll([(base: 'XYZ', quote: 'USD')]);
    expect(summary.updated, 0);
    expect(summary.failed, 1);
  });

  group('FrankfurterFxClient', () {
    late HttpServer server;
    late Map<String, int> hits;
    late FrankfurterFxClient httpClient;

    setUp(() async {
      hits = {};
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((request) async {
        final key = '${request.uri.path}${request.uri.query.isEmpty ? '' : '?${request.uri.query}'}';
        hits[key] = (hits[key] ?? 0) + 1;
        final response = request.response;
        if (request.uri.path == '/v2/rate/USD/COP') {
          // The real `/v2/rate/{base}/{quote}` endpoint returns a single object.
          response.headers.contentType = ContentType.json;
          response.write('{"date":"2026-12-13","base":"USD","quote":"COP","rate":3507.56}');
        } else if (request.uri.path == '/v2/rate/LEGACY/PAIR') {
          // Batch/legacy shape: an array of rows.
          response.headers.contentType = ContentType.json;
          response.write('[{"date":"2026-12-13","base":"LEGACY","quote":"PAIR","rate":1.25}]');
        } else if (request.uri.path == '/v2/rate/EMPTY/PAIR') {
          response.headers.contentType = ContentType.json;
          response.write('[]');
        } else if (request.uri.path == '/v2/rate/AAA/BBB') {
          response.statusCode = 422;
          response.write('{"status":422,"message":"invalid currency: AAA"}');
        } else if (request.uri.path == '/v2/rate/FLAKY/PAIR') {
          if ((hits[key] ?? 0) == 1) {
            response.statusCode = 500;
            response.write('boom');
          } else {
            response.headers.contentType = ContentType.json;
            response.write('{"date":"2026-12-13","base":"FLAKY","quote":"PAIR","rate":2.5}');
          }
        } else if (request.uri.path == '/v2/rate/DEAD/PAIR') {
          response.statusCode = 500;
          response.write('boom');
        } else {
          response.statusCode = 404;
          response.write('{"status":404,"message":"not found"}');
        }
        await response.close();
      });
      httpClient = FrankfurterFxClient(
        scheme: 'http',
        host: '127.0.0.1',
        port: server.port,
        retryDelay: Duration.zero,
        timeout: const Duration(seconds: 2),
      );
    });

    tearDown(() => server.close(force: true));

    test('parses the v2 single-object response', () async {
      final quote = await httpClient.latest('usd', 'cop');
      expect(quote?.base, 'USD');
      expect(quote?.quote, 'COP');
      expect(quote?.date, LocalDate.parse('2026-12-13'));
      expect(quote?.rateText, '3507.56');
    });

    test('still accepts the array shape used by batch endpoints', () async {
      final quote = await httpClient.latest('legacy', 'pair');
      expect(quote?.rateText, '1.25');
    });

    test('sends the requested date as a query parameter', () async {
      await httpClient.latest('USD', 'COP', date: LocalDate.parse('2025-01-02'));
      expect(hits.keys, contains('/v2/rate/USD/COP?date=2025-01-02'));
    });

    test('an empty array means no data, not an error', () async {
      expect(await httpClient.latest('EMPTY', 'PAIR'), isNull);
    });

    test('422 and 404 are unsupported pairs', () async {
      await expectLater(httpClient.latest('AAA', 'BBB'), throwsA(isA<FxUnsupportedPairException>()));
      await expectLater(httpClient.latest('NOPE', 'PAIR'), throwsA(isA<FxUnsupportedPairException>()));
      expect(hits['/v2/rate/AAA/BBB'], 1);
    });

    test('a 5xx is retried once', () async {
      final quote = await httpClient.latest('FLAKY', 'PAIR');
      expect(quote?.rateText, '2.5');
      expect(hits['/v2/rate/FLAKY/PAIR'], 2);
    });

    test('a second 5xx becomes a network failure', () async {
      await expectLater(httpClient.latest('DEAD', 'PAIR'), throwsA(isA<FxNetworkException>()));
      expect(hits['/v2/rate/DEAD/PAIR'], 2);
    });
  });
}

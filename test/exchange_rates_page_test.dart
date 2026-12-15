import 'dart:async';
import 'dart:ffi' show DynamicLibrary;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/features/finance/pages/exchange_rates_page.dart';
import 'package:sundial/features/finance/pages/manual_rates_page.dart';
import 'package:sundial/features/settings/pages/settings_page.dart';
import 'package:sundial/models/app_settings.dart';
import 'package:sundial/models/finance.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial/services/finance_repository.dart';
import 'package:sundial/services/fx_rate_service.dart';
import 'package:sundial/state/providers.dart';
import 'package:sundial/state/settings_controller.dart';
import 'package:sundial/theme/app_colors.dart';
import 'package:sundial/theme/app_theme.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:sqlite3/open.dart';

class _FakeFxClient implements FxRateClient {
  final List<String> requests = [];
  final Map<String, FxQuote> quotes = {};
  Completer<void>? gate;

  @override
  Future<FxQuote?> latest(String base, String quote, {LocalDate? date}) async {
    requests.add('$base/$quote');
    final pending = gate;
    if (pending != null) await pending.future;
    return quotes['$base/$quote'];
  }
}

void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
    initializeTimeZones();
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late AppDatabase database;
  late FinanceRepository repository;
  late _FakeFxClient client;
  final now = DateTime.utc(2026, 12, 14, 12);
  final today = LocalDate(2026, 12, 14);

  setUp(() {
    database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'America/Bogota');
    repository = FinanceRepository(database);
    client = _FakeFxClient();
  });

  tearDown(() => database.close());

  FxRateEntry rate({
    String base = 'USD',
    String quote = 'COP',
    LocalDate? date,
    String rateText = '3507.56',
    String source = 'frankfurter',
    DateTime? fetchedAt,
  }) => FxRateEntry(
    base: base,
    quote: quote,
    date: date ?? today,
    rateText: rateText,
    source: source,
    provider: source == 'manual' ? 'manual' : 'frankfurter',
    fetchedAt: fetchedAt ?? now,
  );

  FxQuote quote(String base, String quote, String rateText, {LocalDate? date}) =>
      FxQuote(base: base, quote: quote, date: date ?? today, rateText: rateText);

  Future<void> addAccount({required String id, required String currency, bool archived = false}) =>
      repository.saveAccount(
        FinanceAccount(
          id: id,
          name: id,
          kind: FinanceAccountKind.bank,
          currency: currency,
          openingBalanceMinor: 0,
          openingDate: LocalDate(2026, 12, 1),
          createdAt: now,
          updatedAt: now,
          archivedAt: archived ? now : null,
        ),
      );

  Widget host(
    Widget child, {
    AppSettings settings = const AppSettings(onlineEnabled: true, financeFxEnabled: true),
  }) => ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(database),
      deviceTimeZoneProvider.overrideWith(() => DeviceTimeZoneController(initial: 'America/Bogota')),
      nowProvider.overrideWithValue(now),
      initialSettingsProvider.overrideWithValue(settings),
      fxRateClientProvider.overrideWithValue(client),
    ],
    child: MaterialApp(
      theme: SundialTheme.light,
      locale: const Locale('en'),
      localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  );

  Future<void> pumpTall(WidgetTester tester, Widget widget, {Size size = const Size(600, 1700)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(widget);
  }

  Future<void> allowAsync(WidgetTester tester) async {
    await tester.runAsync(() async {
      for (var i = 0; i < 10; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pumpAndSettle();
  }

  Future<void> tapAndWrite(WidgetTester tester, Finder finder) async {
    await tester.runAsync(() async {
      await tester.tap(finder);
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
      }
    });
    await tester.pumpAndSettle();
  }

  Future<void> drainAsync(WidgetTester tester, {int rounds = 30}) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      });
      await tester.pump();
    }
  }

  Future<void> settleAndDispose(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  }

  group('exchange rates page', () {
    testWidgets('shows provider and manual rows with dates, sources and staleness', (tester) async {
      await database.writeFxRate(
        rate(
          base: 'EUR',
          quote: 'USD',
          date: LocalDate(2026, 12, 13),
          rateText: '1.0842',
          fetchedAt: now.subtract(const Duration(days: 8)),
        ),
      );
      await database.writeFxRate(
        rate(base: 'USD', quote: 'COP', date: today, rateText: '4000', source: 'manual', fetchedAt: now),
      );

      await pumpTall(tester, host(const ExchangeRatesPage()));
      await allowAsync(tester);

      expect(find.text('Manage exchange rates'), findsOneWidget);
      expect(find.text('Provider'), findsOneWidget);
      expect(find.text('Frankfurter'), findsOneWidget);
      expect(find.text('2 cached'), findsOneWidget);
      expect(find.text('Last updated December 14, 2026'), findsOneWidget);

      expect(find.text('EUR → USD'), findsOneWidget);
      expect(find.text('1.0842'), findsOneWidget);
      expect(find.text('Dec 13'), findsOneWidget);
      expect(find.text('USD → COP'), findsOneWidget);
      expect(find.text('4000'), findsOneWidget);
      expect(find.text('Dec 14'), findsOneWidget);
      expect(find.text('provider'), findsOneWidget);
      expect(find.text('manual'), findsOneWidget);
      expect(find.text('stale'), findsOneWidget);
      final staleText = tester.widget<Text>(find.text('stale'));
      expect(staleText.style?.color, SundialColors.light.warning);
      expect(find.byKey(const ValueKey('exchangeRateRow-EUR-USD-20261213')), findsOneWidget);
      expect(find.byKey(const ValueKey('exchangeRateRow-USD-COP-20261214')), findsOneWidget);
      expect(tester.takeException(), isNull);

      await settleAndDispose(tester);
    });

    testWidgets('shows the empty state when no rates are stored', (tester) async {
      await pumpTall(tester, host(const ExchangeRatesPage()));
      await allowAsync(tester);

      expect(find.text('Manage exchange rates'), findsOneWidget);
      expect(find.text('Frankfurter'), findsOneWidget);
      expect(find.text('0 cached'), findsOneWidget);
      expect(find.text('No rates stored yet'), findsNWidgets(2));
      expect(find.byKey(const ValueKey('exchangeRatesRefresh')), findsOneWidget);
      expect(tester.takeException(), isNull);

      await settleAndDispose(tester);
    });

    testWidgets('refresh shows progress while pending, disables the button and refreshes deduped pairs', (
      tester,
    ) async {
      await repository.ensureDefaults();
      await addAccount(id: 'acc-cop', currency: 'COP');
      await addAccount(id: 'acc-eur', currency: 'EUR');
      await addAccount(id: 'acc-usd', currency: 'USD');
      await addAccount(id: 'acc-gbp', currency: 'GBP', archived: true);

      await database.writeFxRate(
        rate(
          base: 'EUR',
          quote: 'USD',
          date: LocalDate(2026, 12, 13),
          rateText: '1.07',
          fetchedAt: now.subtract(const Duration(hours: 1)),
        ),
      );
      await database.writeFxRate(
        rate(
          base: 'USD',
          quote: 'COP',
          date: LocalDate(2026, 12, 13),
          rateText: '3500',
          fetchedAt: now.subtract(const Duration(hours: 1)),
        ),
      );
      client.quotes['EUR/USD'] = quote('EUR', 'USD', '1.08');
      client.quotes['USD/COP'] = quote('USD', 'COP', '3507.56');
      client.quotes['COP/USD'] = quote('COP', 'USD', '0.0002851');

      await pumpTall(tester, host(const ExchangeRatesPage()));
      await allowAsync(tester);

      client.gate = Completer<void>();
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('exchangeRatesRefresh')));
        for (var i = 0; i < 20; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 25));
        }
      });
      await tester.pump();

      expect(find.byKey(const ValueKey('exchangeRatesRefreshing')), findsOneWidget);
      expect(find.text('Refreshing rates…'), findsOneWidget);
      expect(find.text('Refresh rates now'), findsNothing);
      final busyButton = tester.widget<FilledButton>(find.byKey(const ValueKey('exchangeRatesRefresh')));
      expect(busyButton.onPressed, isNull);
      expect(client.requests, hasLength(1));

      await tester.runAsync(() async {
        client.gate!.complete();
      });
      await drainAsync(tester);
      await tester.pumpAndSettle();

      expect(find.text('3 updated · 0 failed'), findsOneWidget);
      final requested = [...client.requests]..sort();
      expect(requested, ['COP/USD', 'EUR/USD', 'USD/COP']);
      expect(client.requests.where((pair) => pair == 'USD/USD' || pair.contains('GBP')), isEmpty);
      expect(find.text('Refresh rates now'), findsOneWidget);
      final readyButton = tester.widget<FilledButton>(find.byKey(const ValueKey('exchangeRatesRefresh')));
      expect(readyButton.onPressed, isNotNull);
      expect(find.text('COP → USD'), findsOneWidget);
      expect(find.text('0.0002851'), findsOneWidget);
      expect(find.text('5 cached'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await settleAndDispose(tester);
    });

    testWidgets('clear cached rates asks for confirmation and empties the list', (tester) async {
      await database.writeFxRate(
        rate(base: 'EUR', quote: 'USD', date: LocalDate(2026, 12, 13), rateText: '1.0842'),
      );
      await database.writeFxRate(rate(rateText: '4000', source: 'manual'));

      await pumpTall(tester, host(const ExchangeRatesPage()));
      await allowAsync(tester);
      expect(find.text('EUR → USD'), findsOneWidget);
      expect(find.text('USD → COP'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('exchangeRatesClearRow')));
      await tester.pumpAndSettle();
      expect(find.text('Clear all cached rates?'), findsOneWidget);
      expect(find.byKey(const ValueKey('exchangeRatesClearCancel')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('exchangeRatesClearCancel')));
      await tester.pumpAndSettle();
      expect(find.text('EUR → USD'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('exchangeRatesClearRow')));
      await tester.pumpAndSettle();
      await tapAndWrite(tester, find.byKey(const ValueKey('exchangeRatesClearConfirm')));

      expect(find.text('Cached rates cleared'), findsOneWidget);
      expect(find.text('0 cached'), findsOneWidget);
      expect(find.text('No rates stored yet'), findsNWidgets(2));
      expect(find.text('EUR → USD'), findsNothing);
      expect(find.text('USD → COP'), findsNothing);
      final remaining = await tester.runAsync(() => database.readAllFxRates());
      expect(remaining, isEmpty);
      expect(client.requests, isEmpty);
      expect(tester.takeException(), isNull);

      await settleAndDispose(tester);
    });

    testWidgets('opens manual rates and reloads the stored list on return', (tester) async {
      await pumpTall(tester, host(const ExchangeRatesPage()));
      await allowAsync(tester);
      expect(find.text('No rates stored yet'), findsNWidgets(2));

      await tester.tap(find.byKey(const ValueKey('exchangeRatesManualRates')));
      await tester.pumpAndSettle();
      expect(find.byType(ManualRatesPage), findsOneWidget);
      expect(find.text('No manual rates'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('financeManualRateAdd')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('financeManualRateValue')), '3507.56');
      await tester.pump();
      await tester.ensureVisible(find.byKey(const ValueKey('financeManualRateSave')));
      await tester.pumpAndSettle();
      await tapAndWrite(tester, find.byKey(const ValueKey('financeManualRateSave')));
      expect(find.text('USD → COP'), findsOneWidget);

      Navigator.of(tester.element(find.byType(ManualRatesPage))).pop();
      await tester.pumpAndSettle();
      expect(find.byType(ExchangeRatesPage), findsOneWidget);
      expect(find.byType(ManualRatesPage), findsNothing);
      expect(find.text('USD → COP'), findsOneWidget);
      expect(find.text('3507.56'), findsOneWidget);
      expect(find.text('manual'), findsOneWidget);
      expect(find.text('1 cached'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await settleAndDispose(tester);
    });
  });

  group('settings manage exchange rates row', () {
    testWidgets('shows the single manage row and none of the old rate rows', (tester) async {
      await pumpTall(
        tester,
        host(const SettingsPage(), settings: const AppSettings(onlineEnabled: true, financeFxEnabled: true)),
        size: const Size(500, 2000),
      );
      await tester.pumpAndSettle();

      expect(find.text('Exchange rates'), findsOneWidget);
      expect(find.text('Display currency'), findsOneWidget);
      expect(find.text('Manage exchange rates'), findsOneWidget);
      expect(find.text('Refresh, stored rates, cache and manual rates'), findsOneWidget);
      expect(find.text('Refresh rates now'), findsNothing);
      expect(find.text('Clear cached rates'), findsNothing);
      expect(find.text('Manual rates'), findsNothing);

      await tester.tap(find.text('Manage exchange rates'));
      await tester.pumpAndSettle();
      expect(find.byType(ExchangeRatesPage), findsOneWidget);
      expect(tester.takeException(), isNull);

      await settleAndDispose(tester);
    });
  });
}

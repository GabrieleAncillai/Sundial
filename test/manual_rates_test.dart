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
import 'package:sundial/services/app_database.dart';
import 'package:sundial/state/providers.dart';
import 'package:sundial/state/settings_controller.dart';
import 'package:sundial/theme/app_theme.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:sqlite3/open.dart';

void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
    initializeTimeZones();
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late AppDatabase database;
  final now = DateTime.utc(2026, 12, 14, 12);
  final today = LocalDate(2026, 12, 14);

  FxRateEntry rate({
    String base = 'USD',
    String quote = 'COP',
    LocalDate? date,
    String rateText = '3507.56',
    String source = 'manual',
    String? provider,
    DateTime? fetchedAt,
  }) => FxRateEntry(
    base: base,
    quote: quote,
    date: date ?? today,
    rateText: rateText,
    source: source,
    provider: provider ?? source,
    fetchedAt: fetchedAt ?? now,
  );

  setUp(() {
    database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'America/Bogota');
  });

  tearDown(() => database.close());

  group('manual rate cache', () {
    test('writing a manual rate lists it via readManualFxRates', () async {
      await database.writeFxRate(rate(rateText: '3507.56'));
      await database.writeFxRate(rate(date: LocalDate(2026, 12, 13), rateText: '3490.00'));
      await database.writeFxRate(rate(base: 'EUR', quote: 'USD', rateText: '1.08'));
      await database.writeFxRate(rate(base: 'GBP', quote: 'USD', rateText: '1.25', source: 'frankfurter'));

      final rows = await database.readManualFxRates();
      expect(rows, hasLength(3));
      expect(rows.every((row) => row.source == 'manual'), isTrue);
      expect(rows.map((row) => '${row.base}/${row.quote}/${row.date.key}').toList(), [
        'EUR/USD/20261214',
        'USD/COP/20261214',
        'USD/COP/20261213',
      ]);
      expect(rows[1].rateText, '3507.56');
      expect(rows[1].provider, 'manual');
    });

    test('deleteFxRate removes only the exact row and reports whether it existed', () async {
      final first = LocalDate(2026, 12, 14);
      final second = LocalDate(2026, 12, 13);
      final providerDate = LocalDate(2026, 12, 12);
      await database.writeFxRate(rate(date: first));
      await database.writeFxRate(rate(date: second, rateText: '3490.00'));
      await database.writeFxRate(rate(base: 'EUR', quote: 'USD', date: first, rateText: '1.08'));
      await database.writeFxRate(rate(date: providerDate, rateText: '3480.00', source: 'frankfurter'));

      expect(await database.deleteFxRate('usd', 'cop', first), isTrue);
      expect(await database.readFxRate('USD', 'COP', first), isNull);
      expect(await database.readFxRate('USD', 'COP', second), isNotNull);
      expect(await database.readFxRate('EUR', 'USD', first), isNotNull);
      expect((await database.readFxRate('USD', 'COP', providerDate))?.source, 'frankfurter');
      expect(await database.deleteFxRate('USD', 'COP', first), isFalse);
      expect(await database.deleteFxRate('USD', 'COP', second), isTrue);
      expect(await database.readFxRate('USD', 'COP', providerDate), isNotNull);
    });

    test('provider rows cannot overwrite manual rows but manual can replace manual', () async {
      expect(await database.writeFxRate(rate(rateText: '4000.00')), isTrue);

      final provider = await database.writeFxRate(rate(rateText: '3507.56', source: 'frankfurter'));
      expect(provider, isFalse);
      expect((await database.readFxRate('USD', 'COP', today))?.rateText, '4000.00');
      expect((await database.readFxRate('USD', 'COP', today))?.source, 'manual');

      final replacement = await database.writeFxRate(rate(rateText: '4100.00'));
      expect(replacement, isTrue);
      expect((await database.readFxRate('USD', 'COP', today))?.rateText, '4100.00');
      expect((await database.readFxRate('USD', 'COP', today))?.source, 'manual');
    });

    test('resolveFxRate returns the manual rate', () async {
      await database.writeFxRate(rate(rateText: '4000.00'));

      final resolution = await database.resolveFxRate(base: 'USD', quote: 'COP', date: today, now: now);
      expect(resolution, isNotNull);
      expect(resolution!.rateText, '4000.00');
      expect(resolution.source, 'manual');
      expect(resolution.actualDate, today);
      expect(resolution.freshness, FxFreshness.fresh);
    });
  });

  Widget host(
    Widget child, {
    AppSettings settings = const AppSettings(onlineEnabled: true, financeFxEnabled: true),
  }) => ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(database),
      deviceTimeZoneProvider.overrideWith(() => DeviceTimeZoneController(initial: 'America/Bogota')),
      nowProvider.overrideWithValue(now),
      initialSettingsProvider.overrideWithValue(settings),
    ],
    child: MaterialApp(
      theme: SundialTheme.light,
      locale: const Locale('en'),
      localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  );

  Future<void> pumpTall(WidgetTester tester, Widget widget, {Size size = const Size(500, 1600)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(widget);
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

  Future<void> settleAndDispose(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  }

  group('manual rates page', () {
    testWidgets('shows the empty state', (tester) async {
      await pumpTall(tester, host(const ManualRatesPage()));
      await tester.pumpAndSettle();

      expect(find.text('Manual rates'), findsOneWidget);
      expect(find.text('No manual rates'), findsOneWidget);
      expect(find.text('A manual rate overrides the provider for the same pair and date.'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await settleAndDispose(tester);
    });

    testWidgets('adding a manual rate saves it and lists the row', (tester) async {
      await pumpTall(tester, host(const ManualRatesPage()));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('financeManualRateAdd')));
      await tester.pumpAndSettle();
      expect(find.text('Add manual rate'), findsOneWidget);

      await tester.enterText(find.byKey(const ValueKey('financeManualRateValue')), ' 3507.56 ');
      await tester.pump();
      await tester.ensureVisible(find.byKey(const ValueKey('financeManualRateSave')));
      await tester.pumpAndSettle();
      await tapAndWrite(tester, find.byKey(const ValueKey('financeManualRateSave')));

      expect(find.text('USD → COP'), findsOneWidget);
      expect(find.text('3507.56'), findsOneWidget);
      expect(find.text('December 14, 2026'), findsOneWidget);
      expect(find.text('Manual rate saved'), findsOneWidget);

      final saved = await database.readManualFxRates();
      expect(saved, hasLength(1));
      expect(saved.single.base, 'USD');
      expect(saved.single.quote, 'COP');
      expect(saved.single.date, today);
      expect(saved.single.rateText, '3507.56');
      expect(saved.single.source, 'manual');
      expect(saved.single.provider, 'manual');
      expect(tester.takeException(), isNull);

      await tester.pump(const Duration(seconds: 5));
      await settleAndDispose(tester);
    });

    testWidgets('an invalid rate shows the inline error and saves nothing', (tester) async {
      await pumpTall(tester, host(const ManualRatesPage()));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('financeManualRateAdd')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('financeManualRateValue')), '0');
      await tester.pump();
      await tester.ensureVisible(find.byKey(const ValueKey('financeManualRateSave')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('financeManualRateSave')));
      await tester.pumpAndSettle();

      expect(find.text('Enter a positive rate, like 0.0002851'), findsOneWidget);
      expect(find.text('Add manual rate'), findsOneWidget);
      expect(await database.readManualFxRates(), isEmpty);
      expect(tester.takeException(), isNull);

      await settleAndDispose(tester);
    });

    testWidgets('the same currency on both sides shows the pair error', (tester) async {
      await pumpTall(tester, host(const ManualRatesPage()));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('financeManualRateAdd')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('financeManualRateQuote')));
      await tester.pumpAndSettle();
      expect(find.text('Currency'), findsOneWidget);
      await tester.tap(find.text('USD'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const ValueKey('financeManualRateValue')), '1.5');
      await tester.pump();
      await tester.ensureVisible(find.byKey(const ValueKey('financeManualRateSave')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('financeManualRateSave')));
      await tester.pumpAndSettle();

      expect(find.text('Choose two different currencies'), findsOneWidget);
      expect(await database.readManualFxRates(), isEmpty);
      expect(tester.takeException(), isNull);

      await settleAndDispose(tester);
    });

    testWidgets('deleting asks for confirmation and removes the rate', (tester) async {
      await database.writeFxRate(rate());
      await pumpTall(tester, host(const ManualRatesPage()));
      await tester.pumpAndSettle();

      expect(find.text('USD → COP'), findsOneWidget);
      await tester.tap(find.byKey(ValueKey('financeManualRateDelete-USD-COP-${today.key}')));
      await tester.pumpAndSettle();
      expect(find.text('Remove this manual rate?'), findsOneWidget);

      await tapAndWrite(tester, find.widgetWithText(FilledButton, 'Delete'));

      expect(find.text('No manual rates'), findsOneWidget);
      expect(find.text('Manual rate removed'), findsOneWidget);
      expect(await database.readManualFxRates(), isEmpty);
      expect(tester.takeException(), isNull);

      await tester.pump(const Duration(seconds: 5));
      await settleAndDispose(tester);
    });

    testWidgets('editing prefills the sheet and replaces the moved key', (tester) async {
      await database.writeFxRate(rate(rateText: '3507.56'));
      await pumpTall(tester, host(const ManualRatesPage()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('USD → COP'));
      await tester.pumpAndSettle();
      expect(find.text('Edit manual rate'), findsOneWidget);
      expect(find.text('3507.56'), findsNWidgets(2));

      await tester.tap(find.byKey(const ValueKey('financeManualRateQuote')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('EUR'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('financeManualRateValue')), '3600.00');
      await tester.pump();
      await tester.ensureVisible(find.byKey(const ValueKey('financeManualRateSave')));
      await tester.pumpAndSettle();
      await tapAndWrite(tester, find.byKey(const ValueKey('financeManualRateSave')));

      expect(find.text('USD → EUR'), findsOneWidget);
      expect(find.text('USD → COP'), findsNothing);
      final rows = await database.readManualFxRates();
      expect(rows, hasLength(1));
      expect(rows.single.quote, 'EUR');
      expect(rows.single.rateText, '3600.00');
      expect(tester.takeException(), isNull);

      await tester.pump(const Duration(seconds: 5));
      await settleAndDispose(tester);
    });
  });

  group('settings exchange rates rows', () {
    testWidgets('shows only the manage row when exchange rates are enabled and opens the page', (
      tester,
    ) async {
      await pumpTall(
        tester,
        host(const SettingsPage(), settings: const AppSettings(onlineEnabled: true, financeFxEnabled: true)),
        size: const Size(500, 1800),
      );
      await tester.pumpAndSettle();

      expect(find.text('Manage exchange rates'), findsOneWidget);
      expect(find.text('Refresh, stored rates, cache and manual rates'), findsOneWidget);
      expect(find.text('Manual rates'), findsNothing);
      expect(find.text('Refresh rates now'), findsNothing);
      expect(find.text('Clear cached rates'), findsNothing);

      await tester.tap(find.text('Manage exchange rates'));
      await tester.pumpAndSettle();
      expect(find.byType(ExchangeRatesPage), findsOneWidget);
      expect(find.byType(ManualRatesPage), findsNothing);
      expect(tester.takeException(), isNull);

      await settleAndDispose(tester);
    });

    testWidgets('is hidden when exchange rates are disabled', (tester) async {
      await pumpTall(
        tester,
        host(const SettingsPage(), settings: const AppSettings(onlineEnabled: true)),
        size: const Size(500, 1800),
      );
      await tester.pumpAndSettle();

      expect(find.text('Exchange rates'), findsOneWidget);
      expect(find.text('Manage exchange rates'), findsNothing);
      expect(find.text('Manual rates'), findsNothing);
      expect(tester.takeException(), isNull);

      await settleAndDispose(tester);
    });

    testWidgets('is hidden when online functionalities are disabled', (tester) async {
      await pumpTall(
        tester,
        host(const SettingsPage(), settings: const AppSettings()),
        size: const Size(500, 1800),
      );
      await tester.pumpAndSettle();

      expect(find.text('Manage exchange rates'), findsNothing);
      expect(find.text('Manual rates'), findsNothing);
      expect(tester.takeException(), isNull);

      await settleAndDispose(tester);
    });
  });
}

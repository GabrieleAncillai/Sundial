import 'dart:ffi' show DynamicLibrary;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/features/finance/pages/finance_hub_page.dart';
import 'package:sundial/features/finance/widgets/currency_amount_field.dart';
import 'package:sundial/features/finance/widgets/currency_picker_sheet.dart';
import 'package:sundial/models/app_settings.dart';
import 'package:sundial/models/finance.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial/services/finance_repository.dart';
import 'package:sundial/state/providers.dart';
import 'package:sundial/state/settings_controller.dart';
import 'package:sundial/theme/app_theme.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:sqlite3/open.dart';

TextEditingValue _insert(
  CurrencyAmountInputFormatter formatter,
  TextEditingValue value,
  String text, {
  int? at,
}) {
  final position = at ?? value.selection.baseOffset.clamp(0, value.text.length).toInt();
  final next = value.text.substring(0, position) + text + value.text.substring(position);
  final newValue = TextEditingValue(
    text: next,
    selection: TextSelection.collapsed(offset: position + text.length),
  );
  return formatter.formatEditUpdate(value, newValue);
}

TextEditingValue _deleteAt(CurrencyAmountInputFormatter formatter, TextEditingValue value, int index) {
  final next = value.text.substring(0, index) + value.text.substring(index + 1);
  return formatter.formatEditUpdate(
    value,
    TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: index),
    ),
  );
}

TextEditingValue _type(CurrencyAmountInputFormatter formatter, String keys, {String start = ''}) {
  var value = TextEditingValue(
    text: start,
    selection: TextSelection.collapsed(offset: start.length),
  );
  for (final rune in keys.runes) {
    value = _insert(formatter, value, String.fromCharCode(rune));
  }
  return value;
}

TextEditingValue _paste(CurrencyAmountInputFormatter formatter, String raw) {
  final old = TextEditingValue(text: '', selection: const TextSelection.collapsed(offset: 0));
  final next = TextEditingValue(
    text: raw,
    selection: TextSelection.collapsed(offset: raw.length),
  );
  return formatter.formatEditUpdate(old, next);
}

TextEditingValue _backspace(CurrencyAmountInputFormatter formatter, TextEditingValue value) {
  final cursor = value.selection.baseOffset;
  if (cursor <= 0) return value;
  final next = value.text.substring(0, cursor - 1) + value.text.substring(cursor);
  return formatter.formatEditUpdate(
    value,
    TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: cursor - 1),
    ),
  );
}

void main() {
  group('CurrencyAmountInputFormatter typing', () {
    test('groups digits every three and keeps the caret after the last digit', () {
      final formatter = CurrencyAmountInputFormatter(currency: 'USD');
      final value = _type(formatter, '1234567');
      expect(value.text, '1,234,567');
      expect(value.selection.baseOffset, 9);
    });

    test('uses a dot decimal separator and limits the fraction to the exponent', () {
      final usd = CurrencyAmountInputFormatter(currency: 'USD');
      expect(_type(usd, '1234.567').text, '1,234.56');
      expect(_type(usd, '0.5').text, '0.5');
      expect(_type(usd, '.').text, '0.');
      expect(_type(usd, '12,5').text, '12.5');
    });

    test('drops invalid characters and keeps a leading zero when needed', () {
      final formatter = CurrencyAmountInputFormatter(currency: 'USD');
      var value = _type(formatter, '1234');
      value = _insert(formatter, value, 'a', at: 2);
      expect(value.text, '1,234');
      expect(_paste(formatter, 'abc').text, '');
      expect(_paste(formatter, '12a3b4.5x6').text, '1,234.56');
      expect(_type(formatter, '00012').text, '12');
    });

    test('caret stays after the same number of digits when inserting in the middle', () {
      final formatter = CurrencyAmountInputFormatter(currency: 'USD');
      final typed = _type(formatter, '1234');
      expect(typed.text, '1,234');
      final inserted = _insert(formatter, typed, '9', at: 3);
      expect(inserted.text, '12,934');
      // Three digits sit before the caret in both the raw and formatted text.
      expect(inserted.selection.baseOffset, 4);
    });

    test('deleting digits recomputes grouping and works across separators', () {
      final formatter = CurrencyAmountInputFormatter(currency: 'USD');
      var value = _type(formatter, '1000');
      expect(value.text, '1,000');
      value = _backspace(formatter, value);
      expect(value.text, '100');
      expect(value.selection.baseOffset, 3);
      value = _backspace(formatter, value);
      expect(value.text, '10');
      value = _backspace(formatter, value);
      expect(value.text, '1');

      // Deleting a digit inside a group recomputes the separators.
      final typed = _type(formatter, '1234');
      final middleDelete = _deleteAt(formatter, typed, 3);
      expect(middleDelete.text, '124');
    });

    test('keeps a negative sign only when allowNegative is true', () {
      final signed = CurrencyAmountInputFormatter(currency: 'USD', allowNegative: true);
      expect(_type(signed, '-1234.5').text, '-1,234.5');
      expect(_type(signed, '1234-').text, '1,234');
      final unsigned = CurrencyAmountInputFormatter(currency: 'USD');
      expect(_type(unsigned, '-1234').text, '1,234');
      expect(_paste(unsigned, '-1,234.50').text, '1,234.50');
    });
  });

  group('CurrencyAmountInputFormatter asset exponents', () {
    test('COP accepts no decimals: typing separators strips them', () {
      final formatter = CurrencyAmountInputFormatter(currency: 'COP');
      expect(formatter.exponent, 0);
      expect(_type(formatter, '184300').text, '184,300');
      expect(_type(formatter, '1234.56').text, '123,456');
      expect(_type(formatter, '12,').text, '12');
    });

    test('COP pasted cents round with Money.parse semantics', () {
      final formatter = CurrencyAmountInputFormatter(currency: 'COP');
      expect(_paste(formatter, '184.300,00').text, '184,300');
      expect(_paste(formatter, '184300,50').text, '184,301');
      expect(_paste(formatter, '99.50').text, '100');
      expect(_paste(formatter, '1.284.000,50').text, '1,284,001');
    });

    test('crypto uses its ledger decimals (8 default, 6 for USDC)', () {
      final btc = CurrencyAmountInputFormatter(currency: 'BTC');
      expect(btc.exponent, 8);
      expect(_type(btc, '1.123456789').text, '1.12345678');
      expect(_type(btc, '12345678.12345678').text, '12,345,678.12345678');
      expect(_paste(btc, '1.123456789').text, '1.12345678');

      final usdc = CurrencyAmountInputFormatter(currency: 'USDC');
      expect(usdc.exponent, 6);
      expect(_type(usdc, '1234.1234567').text, '1,234.123456');
      expect(_type(usdc, '0.000001').text, '0.000001');
    });

    test('KWD uses three decimals', () {
      final formatter = CurrencyAmountInputFormatter(currency: 'KWD');
      expect(formatter.exponent, 3);
      expect(_type(formatter, '1234.5678').text, '1,234.567');
    });
  });

  group('CurrencyAmountInputFormatter paste', () {
    test('normalises both locale conventions to grouped dot-decimal form', () {
      final usd = CurrencyAmountInputFormatter(currency: 'USD');
      expect(_paste(usd, '1.284.000,50').text, '1,284,000.50');
      expect(_paste(usd, '1,284,000.50').text, '1,284,000.50');
      expect(_paste(usd, '1,234').text, '1,234');
      expect(_paste(usd, '1234.5678').text, '1,234.56');
    });

    test('keeps a pasted sign only when allowed', () {
      final signed = CurrencyAmountInputFormatter(currency: 'USD', allowNegative: true);
      expect(_paste(signed, '-1.234,50').text, '-1,234.50');
      final unsigned = CurrencyAmountInputFormatter(currency: 'USD');
      expect(_paste(unsigned, '-1.234,50').text, '1,234.50');
    });
  });

  group('reformatCurrencyAmount', () {
    test('USD to COP rounds to whole pesos and back restores USD decimals', () {
      expect(reformatCurrencyAmount('1,234.56', fromCurrency: 'USD', toCurrency: 'COP'), '1,235');
      expect(reformatCurrencyAmount('1,235', fromCurrency: 'COP', toCurrency: 'USD'), '1,235.00');
    });

    test('rounds half away from zero and keeps the sign', () {
      expect(reformatCurrencyAmount('12.50', fromCurrency: 'USD', toCurrency: 'COP'), '13');
      expect(reformatCurrencyAmount('12.49', fromCurrency: 'USD', toCurrency: 'COP'), '12');
      expect(reformatCurrencyAmount('-12.50', fromCurrency: 'USD', toCurrency: 'COP'), '-13');
      expect(
        reformatCurrencyAmount('-12.50', fromCurrency: 'USD', toCurrency: 'COP', allowNegative: false),
        '13',
      );
    });

    test('scales into higher exponents without losing the value', () {
      expect(reformatCurrencyAmount('12.50', fromCurrency: 'USD', toCurrency: 'BTC'), '12.50000000');
      expect(reformatCurrencyAmount('1.500000', fromCurrency: 'USDC', toCurrency: 'KWD'), '1.500');
      expect(reformatCurrencyAmount('0.00000001', fromCurrency: 'BTC', toCurrency: 'USD'), '0.00');
      expect(reformatCurrencyAmount('', fromCurrency: 'USD', toCurrency: 'COP'), '');
      expect(reformatCurrencyAmount('-', fromCurrency: 'USD', toCurrency: 'COP', allowNegative: true), '-');
      expect(reformatCurrencyAmount('abc', fromCurrency: 'USD', toCurrency: 'COP'), '');
    });

    test('controller wrapper rewrites text when currency changes', () {
      final controller = TextEditingController(text: '1,234.56');
      reformatCurrencyAmountController(controller, fromCurrency: 'USD', toCurrency: 'COP');
      expect(controller.text, '1,235');
      reformatCurrencyAmountController(controller, fromCurrency: 'COP', toCurrency: 'USD');
      expect(controller.text, '1,235.00');
      controller.dispose();
    });
  });

  group('widgets', () {
    setUpAll(() {
      open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
      initializeTimeZones();
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    });

    late AppDatabase database;
    late FinanceRepository repository;
    final now = DateTime.utc(2026, 12, 14, 12);

    setUp(() {
      database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'America/Bogota');
      repository = FinanceRepository(database);
    });

    tearDown(() => database.close());

    Widget host(Widget child) => ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(database),
        deviceTimeZoneProvider.overrideWith(() => DeviceTimeZoneController(initial: 'America/Bogota')),
        nowProvider.overrideWithValue(now),
        initialSettingsProvider.overrideWithValue(const AppSettings()),
      ],
      child: MaterialApp(
        theme: SundialTheme.light,
        locale: const Locale('en'),
        localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: child),
      ),
    );

    Future<void> settleAndDispose(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    }

    testWidgets('picker shows kind chips, sections, search and manual crypto codes', (tester) async {
      String? picked;
      await tester.pumpWidget(
        host(
          Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () async {
                  picked = await showCurrencyPicker(context, selected: 'USD');
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text('All'), findsOneWidget);
      // Chip and section header share the same localised label.
      expect(find.text('Crypto'), findsNWidgets(2));
      expect(find.text('Metals'), findsNWidgets(2));
      expect(find.text('Bitcoin'), findsOneWidget);
      expect(find.text('Euro'), findsOneWidget);

      await tester.tap(find.text('Crypto').first);
      await tester.pumpAndSettle();
      expect(find.text('Bitcoin'), findsOneWidget);
      expect(find.text('Euro'), findsNothing);

      await tester.enterText(find.byKey(const ValueKey('financeCurrencyManualCode')), 'AAVE');
      await tester.tap(find.byKey(const ValueKey('financeCurrencyUse')));
      await tester.pumpAndSettle();
      expect(picked, 'AAVE');

      await settleAndDispose(tester);
    });

    testWidgets('picker rejects invalid manual codes and respects kinds filter', (tester) async {
      await tester.pumpWidget(
        host(
          Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () =>
                    showCurrencyPicker(context, selected: 'BTC', kinds: const {CurrencyKind.crypto}),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Bitcoin'), findsOneWidget);
      expect(find.text('Euro'), findsNothing);
      expect(find.text('Metals'), findsNothing);

      await tester.enterText(find.byKey(const ValueKey('financeCurrencyManualCode')), 'US');
      await tester.tap(find.byKey(const ValueKey('financeCurrencyUse')));
      await tester.pumpAndSettle();
      expect(find.text('Use three letters, like USD.'), findsOneWidget);

      await tester.enterText(find.byKey(const ValueKey('financeCurrencyManualCode')), 'USDC');
      await tester.tap(find.byKey(const ValueKey('financeCurrencyUse')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('financeCurrencyManualCode')), findsNothing);

      await settleAndDispose(tester);
    });

    testWidgets('account editor saves card terms and starts a card owed', (tester) async {
      tester.view.physicalSize = const Size(900, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(host(const FinanceHubPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add account'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const ValueKey('financeAccountName')), 'Tarjeta');
      await tester.tap(find.text('Card'));
      await tester.pumpAndSettle();
      expect(find.text('Current amount owed'), findsOneWidget);
      expect(find.text('Credit limit'), findsOneWidget);
      expect(find.text('Statement closing day'), findsOneWidget);
      expect(find.text('Payment period (days)'), findsOneWidget);

      await tester.enterText(find.byKey(const ValueKey('financeOpeningBalance')), '1250.50');
      await tester.enterText(find.byKey(const ValueKey('financeCreditLimit')), '5000');
      await tester.enterText(find.byKey(const ValueKey('financeStatementDay')), '15');
      await tester.enterText(find.byKey(const ValueKey('financePaymentDays')), '20');
      await tester.pump();
      await tester.ensureVisible(find.text('Create account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create account'));
      await tester.pumpAndSettle();

      final saved = (await repository.readAccounts()).single;
      expect(saved.kind, FinanceAccountKind.card);
      expect(saved.openingBalanceMinor, -125050);
      expect(saved.creditLimitMinor, 500000);
      expect(saved.statementDay, 15);
      expect(saved.paymentDays, 20);
      expect(saved.walletNetwork, isNull);
      expect(tester.takeException(), isNull);
      await settleAndDispose(tester);
    });

    testWidgets('card terms must be paired and in range', (tester) async {
      tester.view.physicalSize = const Size(900, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(host(const FinanceHubPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add account'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('financeAccountName')), 'Tarjeta');
      await tester.tap(find.text('Card'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('financeStatementDay')), '15');
      await tester.ensureVisible(find.text('Create account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create account'));
      await tester.pumpAndSettle();
      expect(find.text('Set both the closing day and the payment period.'), findsOneWidget);
      expect(await repository.readAccounts(), isEmpty);

      await tester.enterText(find.byKey(const ValueKey('financePaymentDays')), '61');
      await tester.tap(find.text('Create account'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a closing day 1–31 and a payment period 1–60.'), findsOneWidget);
      expect(await repository.readAccounts(), isEmpty);
      await settleAndDispose(tester);
    });

    testWidgets('crypto editor defaults to BTC, stores quantity and wallet metadata', (tester) async {
      tester.view.physicalSize = const Size(900, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(host(const FinanceHubPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add account'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('financeAccountName')), 'Cold wallet');
      await tester.tap(find.text('Crypto wallet'));
      await tester.pumpAndSettle();
      expect(find.text('Asset'), findsOneWidget);
      expect(find.text('Opening quantity'), findsOneWidget);
      expect(find.textContaining('BTC'), findsWidgets);

      await tester.enterText(find.byKey(const ValueKey('financeOpeningBalance')), '0.5');
      await tester.enterText(find.byKey(const ValueKey('financeWalletNetwork')), ' Bitcoin ');
      await tester.enterText(find.byKey(const ValueKey('financeWalletAddress')), ' bc1qexample ');
      await tester.pump();
      await tester.ensureVisible(find.text('Create account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create account'));
      await tester.pumpAndSettle();

      final saved = (await repository.readAccounts()).single;
      expect(saved.kind, FinanceAccountKind.crypto);
      expect(saved.currency, 'BTC');
      expect(saved.openingBalanceMinor, 50000000);
      expect(saved.walletNetwork, 'Bitcoin');
      expect(saved.walletAddress, 'bc1qexample');
      expect(saved.creditLimitMinor, isNull);
      expect(saved.statementDay, isNull);
      expect(tester.takeException(), isNull);
      await settleAndDispose(tester);
    });
  });
}

import 'dart:ffi' show DynamicLibrary;
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/features/finance/capture/receipt_ocr_service.dart';
import 'package:sundial/features/finance/capture/receipt_store.dart';
import 'package:sundial/features/finance/pages/capture_spending_page.dart';
import 'package:sundial/features/finance/widgets/converted_amount.dart';
import 'package:sundial/models/app_settings.dart';
import 'package:sundial/models/finance.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial/services/finance_repository.dart';
import 'package:sundial/state/providers.dart';
import 'package:sundial/state/settings_controller.dart';
import 'package:sundial/theme/app_theme.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:sqlite3/open.dart';
import 'package:timezone/data/latest.dart' as tzdata;

class _FakeReader implements ReceiptTextReader {
  _FakeReader(this.text);

  final String text;

  @override
  Future<ReceiptOcrResult?> read(File image) async => ReceiptOcrResult(text: text, confidence: 0.9);
}

class _ThrowingReader implements ReceiptTextReader {
  @override
  Future<ReceiptOcrResult?> read(File image) async => throw StateError('engine unavailable');
}

Uint8List _png() {
  final image = img.Image(width: 60, height: 90, numChannels: 3);
  img.fill(image, color: img.ColorRgb8(250, 250, 245));
  return Uint8List.fromList(img.encodePng(image));
}

const _receiptText = '''
SUPERMERCADO ÉXITO
NIT 900.123.456-7
Factura de venta 12345
12/12/2026 15:42
Arroz 12.000
TOTAL 184.300,00
COP
''';

void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
    tzdata.initializeTimeZones();
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late AppDatabase database;
  late FinanceRepository repository;
  late Directory receiptsDir;
  late ReceiptStore store;
  final now = DateTime.utc(2026, 12, 14, 12);

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'America/Bogota');
    repository = FinanceRepository(database);
    await repository.ensureDefaults();
    await repository.saveAccount(
      FinanceAccount(
        id: 'cop',
        name: 'Banco Atlántida',
        kind: FinanceAccountKind.bank,
        currency: 'COP',
        openingBalanceMinor: 0,
        openingDate: LocalDate.parse('2026-12-01'),
        createdAt: now,
        updatedAt: now,
      ),
    );
    receiptsDir = await Directory.systemTemp.createTemp('sundial-capture-test');
    store = ReceiptStore(root: () async => receiptsDir);
  });

  tearDown(() async {
    await database.close();
    await receiptsDir.delete(recursive: true);
  });

  Widget host(Widget child, {AppSettings settings = const AppSettings()}) => ProviderScope(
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

  Widget launcher(Widget page) => Builder(
    builder: (context) => Center(
      child: TextButton(
        onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page)),
        child: const Text('open'),
      ),
    ),
  );

  Future<void> pumpTall(WidgetTester tester, Widget widget) async {
    tester.view.physicalSize = const Size(900, 1700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(widget);
  }

  /// Runs the tap inside the real async zone so the receipt store and the temp
  /// OCR file can complete their IO, then settles the review screen.
  Future<void> tapThenIo(WidgetTester tester, Finder finder) async {
    await tester.runAsync(() async {
      await tester.tap(finder);
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
      }
    });
    await tester.pumpAndSettle();
  }

  Future<void> settleAndDispose(WidgetTester tester) async {
    await pumpTall(tester, const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('a readable receipt prefills the review and saves with its receipt id', (tester) async {
    await pumpTall(
      tester,
      host(
        launcher(
          CaptureSpendingPage(
            photoPicker: ({required bool camera}) async => _png(),
            textReader: _FakeReader(_receiptText),
            receiptStore: store,
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tapThenIo(tester, find.byKey(const ValueKey('financeCaptureChooseImage')));

    expect(find.text('184,300'), findsOneWidget);
    expect(find.text('SUPERMERCADO ÉXITO'), findsOneWidget);
    expect(find.text('December 12, 2026'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('financeCaptureSave')));
    await tester.pumpAndSettle();

    final saved = (await repository.readTransactions()).single;
    expect(saved.amountMinor, 184300);
    expect(saved.currency, 'COP');
    expect(saved.payee, 'SUPERMERCADO ÉXITO');
    expect(saved.date, LocalDate.parse('2026-12-12'));
    expect(saved.attachmentMediaId, isNotNull);
    expect(ReceiptStore.isReceiptId(saved.attachmentMediaId!), isTrue);
    expect(await store.fileFor(saved.attachmentMediaId!), isNotNull);

    await settleAndDispose(tester);
  });

  testWidgets('manual entry saves without a receipt', (tester) async {
    await pumpTall(
      tester,
      host(
        launcher(
          CaptureSpendingPage(
            photoPicker: ({required bool camera}) async => null,
            textReader: _FakeReader(''),
            receiptStore: store,
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('financeCaptureManual')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('financeCaptureAmount')), '12500');
    await tester.tap(find.byKey(const ValueKey('financeCaptureSave')));
    await tester.pumpAndSettle();

    final saved = (await repository.readTransactions()).single;
    expect(saved.amountMinor, 12500);
    expect(saved.attachmentMediaId, isNull);

    await settleAndDispose(tester);
  });

  testWidgets('a failed read keeps the photo and blocks save until an amount is typed', (tester) async {
    await pumpTall(
      tester,
      host(
        launcher(
          CaptureSpendingPage(
            photoPicker: ({required bool camera}) async => _png(),
            textReader: _FakeReader('Tienda\nSin importes'),
            receiptStore: store,
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tapThenIo(tester, find.byKey(const ValueKey('financeCaptureChooseImage')));

    expect(find.textContaining("Couldn't read a total"), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('financeCaptureSave')));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid amount.'), findsOneWidget);
    expect(await repository.readTransactions(), isEmpty);

    await tester.enterText(find.byKey(const ValueKey('financeCaptureAmount')), '5000');
    await tester.tap(find.byKey(const ValueKey('financeCaptureSave')));
    await tester.pumpAndSettle();
    expect((await repository.readTransactions()).single.amountMinor, 5000);

    await settleAndDispose(tester);
  });

  testWidgets('a failed read on a supported platform never claims it needs Android', (tester) async {
    await pumpTall(
      tester,
      host(
        launcher(
          CaptureSpendingPage(
            photoPicker: ({required bool camera}) async => _png(),
            textReader: _ThrowingReader(),
            receiptStore: store,
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tapThenIo(tester, find.byKey(const ValueKey('financeCaptureChooseImage')));

    expect(find.textContaining("Couldn't read this receipt"), findsOneWidget);
    expect(find.textContaining('needs Android'), findsNothing);
    // The photo is kept and the review stays open for manual entry.
    expect(find.byKey(const ValueKey('financeCaptureAmount')), findsOneWidget);

    await settleAndDispose(tester);
  });

  testWidgets('a failed image pick does not blame the platform either', (tester) async {
    await pumpTall(
      tester,
      host(
        launcher(
          CaptureSpendingPage(
            photoPicker: ({required bool camera}) async => throw StateError('picker gone'),
            textReader: _FakeReader(_receiptText),
            receiptStore: store,
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('financeCaptureChooseImage')));
    await tester.pumpAndSettle();

    expect(find.textContaining("Couldn't open that image"), findsOneWidget);
    expect(find.textContaining('needs Android'), findsNothing);

    await settleAndDispose(tester);
  });

  testWidgets('off Android the picker explains that reading needs Android', (tester) async {
    await pumpTall(
      tester,
      host(
        launcher(
          CaptureSpendingPage(photoPicker: ({required bool camera}) async => null, receiptStore: store),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(ReceiptOcrService.isSupported, isFalse);
    expect(find.textContaining('needs Android'), findsOneWidget);

    await settleAndDispose(tester);
  });

  testWidgets('the converted line stays hidden with rates off and shows the rate when on', (tester) async {
    final resolution = FxResolution(
      base: 'COP',
      quote: 'USD',
      rateText: '0.0002851',
      actualDate: LocalDate.parse('2026-12-14'),
      requestedDate: LocalDate.parse('2026-12-14'),
      source: 'frankfurter',
      fetchDate: now,
      freshness: FxFreshness.fresh,
    );
    Future<FxResolution?> fakeResolve(Ref ref, FxPairQuery query) async => resolution;

    await pumpTall(
      tester,
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(database),
          deviceTimeZoneProvider.overrideWith(() => DeviceTimeZoneController(initial: 'America/Bogota')),
          nowProvider.overrideWithValue(now),
          initialSettingsProvider.overrideWithValue(const AppSettings()),
          fxResolutionProvider.overrideWith(fakeResolve),
        ],
        child: MaterialApp(
          theme: SundialTheme.light,
          locale: const Locale('en'),
          localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: FinanceConvertedLine(amountMinor: 128400000, fromCurrency: 'COP')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('36,606.84'), findsNothing);

    // Riverpod keeps its container while the same ProviderScope element stays
    // mounted, so tear the first tree down before applying different overrides.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();

    await pumpTall(
      tester,
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(database),
          deviceTimeZoneProvider.overrideWith(() => DeviceTimeZoneController(initial: 'America/Bogota')),
          nowProvider.overrideWithValue(now),
          initialSettingsProvider.overrideWithValue(
            const AppSettings(onlineEnabled: true, financeFxEnabled: true, financeDisplayCurrency: 'USD'),
          ),
          fxResolutionProvider.overrideWith(fakeResolve),
        ],
        child: MaterialApp(
          theme: SundialTheme.light,
          locale: const Locale('en'),
          localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: FinanceConvertedLine(amountMinor: 128400000, fromCurrency: 'COP')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('USD 36,606.84'), findsOneWidget);
    expect(find.textContaining('0.0002851'), findsOneWidget);

    await settleAndDispose(tester);
  });
}

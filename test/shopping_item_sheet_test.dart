import 'dart:ffi' show DynamicLibrary;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/features/home_inventory/widgets/shopping_item_sheet.dart';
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

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    await database.seedDefaults();
    await database.saveContext(
      const PlannerContext(id: 'flat', spaceId: 'home', name: 'Flat', colorValue: 0xFF2F7ED8),
    );
  });

  tearDown(() => database.close());

  Widget host(Widget child) => ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(database),
      deviceTimeZoneProvider.overrideWith(() => DeviceTimeZoneController(initial: 'Europe/Madrid')),
      nowProvider.overrideWithValue(DateTime.utc(2026, 11, 17, 12)),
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

  testWidgets('typing a recognisable item previews and saves its icon and colour', (tester) async {
    tester.view.physicalSize = const Size(460, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(host(const ShoppingItemSheet(contextId: 'flat')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'Bananas');
    await tester.pump();
    expect(find.byIcon(Icons.apple), findsOneWidget);

    await tester.ensureVisible(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('Save'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();

    final saved = await tester.runAsync(() => database.watchShoppingItems().first);
    expect(saved, hasLength(1));
    expect(saved!.single.icon, 'fruit');
    expect(saved.single.colorValue, 0xFFD39A2E);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the icon and colour buttons open pickers and persist a manual choice', (tester) async {
    tester.view.physicalSize = const Size(460, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(host(const ShoppingItemSheet(contextId: 'flat')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'Mystery thing');

    await tester.tap(find.text('Icon'));
    await tester.pumpAndSettle();
    expect(find.text('Choose an icon'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('milk').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Colour'));
    await tester.pumpAndSettle();
    expect(find.text('Colour'), findsWidgets);
    final swatch = find.byWidgetPredicate(
      (widget) =>
          widget is Container &&
          widget.decoration is BoxDecoration &&
          (widget.decoration! as BoxDecoration).shape == BoxShape.circle &&
          (widget.decoration! as BoxDecoration).color == const Color(0xFFD14B4B),
    );
    await tester.tap(swatch.last);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('Save'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();

    final saved = await tester.runAsync(() => database.watchShoppingItems().first);
    expect(saved, hasLength(1));
    expect(saved!.single.icon, 'milk');
    expect(saved.single.colorValue, 0xFFD14B4B);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}

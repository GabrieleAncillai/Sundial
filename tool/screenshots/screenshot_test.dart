import 'dart:ffi' show DynamicLibrary;
import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/app/app_shell.dart';
import 'package:sundial/core/glass/glass_programs.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/core/settings_scope.dart';
import 'package:sundial/features/home_inventory/pages/home_inventory_page.dart';
import 'package:sundial/features/home_inventory/pages/household_catalog_page.dart';
import 'package:sundial/features/home_inventory/pages/maintenance_page.dart';
import 'package:sundial/features/home_inventory/pages/shopping_list_page.dart';
import 'package:sundial/features/sync/pages/sync_debug_page.dart';
import 'package:sundial/features/tags/widgets/tag_chip.dart';
import 'package:sundial/models/app_settings.dart';
import 'package:sundial/models/home_item.dart';
import 'package:sundial/models/journal_entry.dart';
import 'package:sundial/models/shopping_item.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial/services/notification_service.dart';
import 'package:sundial/state/providers.dart';
import 'package:sundial/state/settings_controller.dart';
import 'package:sundial/theme/app_theme.dart';
import 'package:sundial/theme/sundial_style.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:sqlite3/open.dart';

const _phone = (size: Size(1290, 2796), dpr: 3.0);
const _desktop = (size: Size(2560, 1600), dpr: 2.0);
final _today = LocalDate.parse('2026-11-09');
final _now = DateTime.utc(2026, 11, 9, 10, 30);

void main() {
  setUpAll(() async {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    initializeTimeZones();
    await _loadFonts();
    await GlassPrograms.ensureLoaded();
  });

  late AppDatabase database;

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    await _seed(database);
  });

  tearDown(() => database.close());

  testWidgets('render mobile tag filter with icons', (tester) async {
    await _renderShell(
      tester,
      'v2-tag-filter-mobile.png',
      database,
      view: _phone,
      act: (tester) async {
        await tester.tap(find.byIcon(Icons.filter_alt_outlined));
        await tester.pumpAndSettle();
      },
    );
  });

  testWidgets('render mobile entry editor tag chips', (tester) async {
    await _renderShell(
      tester,
      'v2-entry-editor-tags-mobile.png',
      database,
      view: _phone,
      act: (tester) async {
        await tester.tap(find.text('Call the dentist').first);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.widgetWithText(TagChip, 'Health').last);
        await tester.pumpAndSettle();
      },
    );
  });

  testWidgets('render mobile sync debug log', (tester) async {
    await _renderShell(
      tester,
      'v2-sync-debug-mobile.png',
      database,
      view: _phone,
      settings: const AppSettings(developerOptionsEnabled: true),
      home: const SyncDebugPage(),
    );
  });

  testWidgets('render Aero dark Today', (tester) async {
    await _renderShell(
      tester,
      'v2-aero-today-dark.png',
      database,
      view: _phone,
      brightness: Brightness.dark,
      settings: const AppSettings(visualStyle: SundialVisualStyle.aero, themeMode: ThemeMode.dark),
    );
  });

  testWidgets('render Aero dark Today scrolling under the shelf', (tester) async {
    await _renderShell(
      tester,
      'v2-aero-nav-frost-mobile.png',
      database,
      view: _phone,
      brightness: Brightness.dark,
      settings: const AppSettings(visualStyle: SundialVisualStyle.aero, themeMode: ThemeMode.dark),
      act: (tester) async {
        await tester.drag(find.byType(ListView).first, const Offset(0, -60));
        await tester.pumpAndSettle();
      },
    );
  });

  testWidgets('render Classic dark Today scrolling under the shelf', (tester) async {
    await _renderShell(
      tester,
      'v2-classic-nav-frost-mobile.png',
      database,
      view: _phone,
      brightness: Brightness.dark,
      settings: const AppSettings(themeMode: ThemeMode.dark),
      act: (tester) async {
        await tester.drag(find.byType(ListView).first, const Offset(0, -60));
        await tester.pumpAndSettle();
      },
    );
  });

  testWidgets('render Aero desktop Plan', (tester) async {
    await _renderShell(
      tester,
      'v2-aero-plan-desktop.png',
      database,
      view: _desktop,
      settings: const AppSettings(visualStyle: SundialVisualStyle.aero),
      act: (tester) async {
        await tester.tap(find.text('Plan'));
        await tester.pumpAndSettle();
      },
    );
  });

  testWidgets('render Aero settings mobile', (tester) async {
    await _renderShell(
      tester,
      'v2-aero-settings-mobile.png',
      database,
      view: _phone,
      settings: const AppSettings(visualStyle: SundialVisualStyle.aero),
      act: (tester) async {
        await tester.tap(find.byIcon(Icons.settings_outlined));
        await tester.pumpAndSettle();
      },
    );
  });

  testWidgets('render Aero appearance settings', (tester) async {
    await _renderShell(
      tester,
      'v2-aero-appearance-mobile.png',
      database,
      view: _phone,
      settings: const AppSettings(visualStyle: SundialVisualStyle.aero),
      act: (tester) async {
        await tester.tap(find.byIcon(Icons.settings_outlined));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Appearance'));
        await tester.pumpAndSettle();
      },
    );
  });

  testWidgets('render mobile Home inventory with sizes', (tester) async {
    await _renderShell(
      tester,
      'v1.6-home-inventory-mobile.png',
      database,
      view: _phone,
      home: const HomeInventoryPage(),
    );
  });

  testWidgets('render mobile household catalog', (tester) async {
    await _renderShell(
      tester,
      'v1.6-home-catalog-mobile.png',
      database,
      view: _phone,
      home: const HouseholdCatalogPage(homeId: 'home'),
    );
  });

  testWidgets('render mobile shopping suggestions', (tester) async {
    await _renderShell(
      tester,
      'v1.6-home-shopping-mobile.png',
      database,
      view: _phone,
      home: const ShoppingListPage(),
    );
  });

  testWidgets('render mobile gadgets with service state', (tester) async {
    await _renderShell(
      tester,
      'v1.6-home-gadgets-mobile.png',
      database,
      view: _phone,
      home: const MaintenancePage(),
    );
  });

  testWidgets('render mobile context menu', (tester) async {
    await _renderShell(
      tester,
      'v2-context-menu-mobile.png',
      database,
      view: _phone,
      home: const HomeInventoryPage(),
      act: (tester) async {
        await tester.tap(find.byIcon(Icons.more_horiz).first);
        await tester.pumpAndSettle();
      },
    );
  });

  testWidgets('render Aero context menu', (tester) async {
    await _renderShell(
      tester,
      'v2-aero-context-menu-mobile.png',
      database,
      view: _phone,
      settings: const AppSettings(visualStyle: SundialVisualStyle.aero),
      home: const HomeInventoryPage(),
      act: (tester) async {
        await tester.tap(find.byIcon(Icons.more_horiz).first);
        await tester.pumpAndSettle();
      },
    );
  });

  testWidgets('render v4 Today desktop', (tester) async {
    await _renderShell(
      tester,
      'v4-today-desktop.png',
      database,
      view: _desktop,
      settings: const AppSettings(visualStyle: SundialVisualStyle.aero),
    );
  });

  testWidgets('render v4 Plan month desktop', (tester) async {
    await _renderShell(
      tester,
      'v4-plan-desktop.png',
      database,
      view: _desktop,
      settings: const AppSettings(visualStyle: SundialVisualStyle.aero),
      act: (tester) async {
        await tester.tap(find.text('Plan'));
        await tester.pumpAndSettle();
      },
    );
  });

  testWidgets('render v4 Plan week desktop', (tester) async {
    await _renderShell(
      tester,
      'v4-plan-week-desktop.png',
      database,
      view: _desktop,
      settings: const AppSettings(visualStyle: SundialVisualStyle.aero),
      act: (tester) async {
        await tester.tap(find.text('Plan'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Week'));
        await tester.pumpAndSettle();
      },
    );
  });

  testWidgets('render v4 Journal timeline desktop', (tester) async {
    await _renderShell(
      tester,
      'v4-journal-desktop.png',
      database,
      view: _desktop,
      settings: const AppSettings(visualStyle: SundialVisualStyle.aero),
      act: (tester) async {
        await tester.tap(find.text('Journal'));
        await tester.pumpAndSettle();
      },
    );
  });

  testWidgets('render v4 Journal insights desktop', (tester) async {
    await _renderShell(
      tester,
      'v4-journal-insights-desktop.png',
      database,
      view: _desktop,
      settings: const AppSettings(visualStyle: SundialVisualStyle.aero),
      act: (tester) async {
        await tester.tap(find.text('Journal'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Insights'));
        await tester.pumpAndSettle();
      },
    );
  });

  testWidgets('render v4 Stats desktop', (tester) async {
    await _renderShell(
      tester,
      'v4-stats-desktop.png',
      database,
      view: _desktop,
      settings: const AppSettings(visualStyle: SundialVisualStyle.aero),
      act: (tester) async {
        await tester.tap(find.text('Stats'));
        await tester.pumpAndSettle();
      },
    );
  });

  testWidgets('render Liquid light Today', (tester) async {
    await _renderShell(
      tester,
      'v4-liquid-today.png',
      database,
      view: _phone,
      settings: const AppSettings(visualStyle: SundialVisualStyle.liquid),
    );
  });

  testWidgets('render Liquid dark Today', (tester) async {
    await _renderShell(
      tester,
      'v4-liquid-today-dark.png',
      database,
      view: _phone,
      brightness: Brightness.dark,
      settings: const AppSettings(visualStyle: SundialVisualStyle.liquid, themeMode: ThemeMode.dark),
    );
  });

  testWidgets('render Liquid light Plan desktop', (tester) async {
    await _renderShell(
      tester,
      'v4-liquid-plan-desktop.png',
      database,
      view: _desktop,
      settings: const AppSettings(visualStyle: SundialVisualStyle.liquid),
      act: (tester) async {
        await tester.tap(find.text('Plan'));
        await tester.pumpAndSettle();
      },
    );
  });

  testWidgets('render Liquid dark Appearance settings', (tester) async {
    await _renderShell(
      tester,
      'v4-liquid-appearance-dark.png',
      database,
      view: _phone,
      brightness: Brightness.dark,
      settings: const AppSettings(visualStyle: SundialVisualStyle.liquid, themeMode: ThemeMode.dark),
      act: (tester) async {
        await tester.tap(find.byIcon(Icons.settings_outlined));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Appearance'));
        await tester.pumpAndSettle();
      },
    );
  });
}

Future<void> _loadFonts() async {
  final materialFont = _locateMaterialFont();
  if (materialFont != null) {
    final icons = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.sublistView(materialFont.readAsBytesSync())));
    await icons.load();
  }
  final loader = FontLoader('Nunito');
  for (final file in [
    'Nunito-Regular.ttf',
    'Nunito-Italic.ttf',
    'Nunito-Medium.ttf',
    'Nunito-SemiBold.ttf',
    'Nunito-SemiBoldItalic.ttf',
    'Nunito-Bold.ttf',
    'Nunito-ExtraBold.ttf',
    'Nunito-Black.ttf',
  ]) {
    loader.addFont(rootBundle.load('assets/fonts/$file'));
  }
  await loader.load();

  final aeroLoader = FontLoader('Open Sans');
  for (final file in [
    'OpenSans-Regular.ttf',
    'OpenSans-Italic.ttf',
    'OpenSans-SemiBold.ttf',
    'OpenSans-Bold.ttf',
    'OpenSans-ExtraBold.ttf',
  ]) {
    aeroLoader.addFont(rootBundle.load('assets/fonts/OpenSans/$file'));
  }
  await aeroLoader.load();

  final liquidLoader = FontLoader('Plus Jakarta Sans');
  for (final file in [
    'PlusJakartaSans-Regular.ttf',
    'PlusJakartaSans-Italic.ttf',
    'PlusJakartaSans-Medium.ttf',
    'PlusJakartaSans-SemiBold.ttf',
    'PlusJakartaSans-SemiBoldItalic.ttf',
    'PlusJakartaSans-Bold.ttf',
  ]) {
    liquidLoader.addFont(rootBundle.load('assets/fonts/PlusJakartaSans/$file'));
  }
  await liquidLoader.load();
}

Future<void> _renderShell(
  WidgetTester tester,
  String name,
  AppDatabase database, {
  required ({Size size, double dpr}) view,
  Future<void> Function(WidgetTester tester)? act,
  AppSettings settings = const AppSettings(),
  Brightness brightness = Brightness.light,
  Widget? home,
}) async {
  tester.view.physicalSize = view.size;
  tester.view.devicePixelRatio = view.dpr;
  if (view.size == _phone.size) {
    // The phone shell runs under the status bar; give the capture the same
    // 24 dp inset a phone reports so the header blur reaches the top edge.
    tester.view.padding = FakeViewPadding(top: 24 * view.dpr);
  }
  addTearDown(tester.view.reset);

  final key = GlobalKey();
  // flutter_test disables shadow blur by default, so docs screenshots show
  // harder shadows than the running app. Capture with production shadows and
  // restore the binding's value afterwards.
  final shadowsDisabled = debugDisableShadows;
  debugDisableShadows = false;
  try {
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(database),
            notificationServiceProvider.overrideWithValue(
              // ignore: invalid_use_of_visible_for_testing_member
              NotificationService.withPlugin(FlutterLocalNotificationsPlugin()),
            ),
            initialSettingsProvider.overrideWithValue(settings),
            deviceTimeZoneProvider.overrideWith(() => DeviceTimeZoneController(initial: 'Europe/Madrid')),
            nowProvider.overrideWithValue(_now),
            clockProvider.overrideWithValue(() => _now),
          ],
          child: AppSettingsScope(
            settings: settings,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: SundialTheme.forSettings(settings, brightness),
              locale: const Locale('en'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(disableAnimations: true),
                child: child ?? const SizedBox.shrink(),
              ),
              home: home ?? const AppShell(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    if (act != null) await act(tester);

    // flutter_test does not finish asynchronous image decoding during a normal
    // pump. Resolve bundled images before capture so the screenshots show the
    // real art instead of blank image frames.
    final images = tester.widgetList<Image>(find.byType(Image)).toList();
    if (images.isNotEmpty) {
      final context = tester.element(find.byType(Navigator).first);
      await tester.runAsync(() async {
        for (final image in images) {
          final provider = image.image;
          if (provider is AssetImage) await precacheImage(provider, context);
        }
      });
      await tester.pumpAndSettle();
    }

    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final dir = Directory('docs/screenshots')..createSync(recursive: true);
      File('${dir.path}/$name').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  } finally {
    debugDisableShadows = shadowsDisabled;
  }

  // AppShell owns a periodic clock; drop the tree so the timer is cancelled.
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _seed(AppDatabase database) async {
  await database.seedDefaults();
  final created = DateTime.utc(2026, 11, 1, 8);

  const cafe = PlannerContext(
    id: 'cafe',
    spaceId: 'work',
    name: 'The Cafe',
    description: 'Morning shifts and counter prep',
    colorValue: 0xFFE08A3C,
    icon: 'restaurant',
    position: 0,
  );
  const studio = PlannerContext(
    id: 'studio',
    spaceId: 'work',
    name: 'Studio',
    description: 'Design and front-end work',
    colorValue: 0xFF4F7CAC,
    icon: 'laptop',
    position: 1,
  );
  const apartment = PlannerContext(
    id: 'apartment',
    spaceId: 'home',
    name: 'Home',
    description: 'Everything shared under one roof',
    colorValue: 0xFF6B9B7B,
    icon: 'home',
    position: 0,
  );
  const family = PlannerContext(
    id: 'family',
    spaceId: 'personal',
    name: 'Family',
    description: 'Time with the people who matter',
    colorValue: 0xFFB06AB3,
    icon: 'group',
    position: 0,
  );
  for (final context in [cafe, studio, apartment, family]) {
    await database.saveContext(context);
  }

  for (final project in const [
    Project(
      id: 'relaunch',
      spaceId: 'work',
      contextId: 'studio',
      name: 'Website relaunch',
      description: 'Portfolio refresh',
      colorValue: 0xFF4F7CAC,
      icon: 'rocket',
    ),
    Project(
      id: 'deep-clean',
      spaceId: 'home',
      contextId: 'apartment',
      name: 'Deep clean',
      description: 'Room-by-room reset',
      colorValue: 0xFF6B9B7B,
      icon: 'cleaning',
    ),
    Project(
      id: 'parents',
      spaceId: 'personal',
      contextId: 'family',
      name: 'Weekend visit',
      description: 'Monthly visit',
      colorValue: 0xFFB06AB3,
      icon: 'favorite',
    ),
  ]) {
    await database.saveProject(project);
  }

  await database.saveHabit(
    Habit(
      id: 'walk',
      spaceId: 'personal',
      contextId: 'family',
      name: 'Morning walk',
      description: 'Twenty minutes before work',
      colorValue: 0xFF6B9B7B,
      icon: 'directions_run',
      targetCount: 5,
      createdAt: created,
    ),
  );

  for (final entry in _entries(created)) {
    await database.saveEntry(entry);
  }

  await database.saveShiftPattern(
    ShiftPattern(
      id: 'cafe-shifts',
      spaceId: 'work',
      contextId: 'cafe',
      name: 'Cafe',
      timeZone: 'Europe/Madrid',
      cycleDays: 7,
      anchorDate: _today,
      slots: const [ShiftSlot(dayIndex: 0, startMinute: 9 * 60, endMinute: 17 * 60, label: 'Counter')],
    ),
  );

  for (final tag in const [
    Tag(id: 'health', name: 'Health', colorValue: 0xFF4A6FA5),
    Tag(id: 'money', name: 'Money', colorValue: 0xFFB07D5C),
    Tag(id: 'social', name: 'Social', colorValue: 0xFFB06AB3),
  ]) {
    await database.saveTag(tag);
  }
  for (final memory in [
    JournalEntry(
      id: 'memory-crash',
      date: LocalDate(2025, 11, 9),
      text: 'Watched a car crash\n\nFrom the bus window, nobody hurt.\n\nAv. Libertador',
      createdAt: created,
      updatedAt: created,
    ),
    JournalEntry(
      id: 'memory-lunch',
      date: _today,
      text: 'Lunch with Marta\n\nPaella and too much coffee.\n\nLa Latina',
      tagIds: const {'social'},
      createdAt: created,
      updatedAt: created,
    ),
    JournalEntry(
      id: 'memory-lamp',
      date: _today.addDays(-4),
      text: 'Bought the desk lamp\n\nMarket',
      tagIds: const {'money'},
      createdAt: created,
      updatedAt: created,
    ),
    JournalEntry(
      id: 'memory-run',
      date: _today.addDays(-2),
      text: 'First 5k in months\n\nSlow, but the knee held.',
      tagIds: const {'health'},
      createdAt: created,
      updatedAt: created,
    ),
    JournalEntry(
      id: 'memory-monitor',
      date: LocalDate(2026, 10, 18),
      text: 'Sold the old monitor\n\nWallapop',
      tagIds: const {'money'},
      createdAt: created,
      updatedAt: created,
    ),
    JournalEntry(
      id: 'memory-dinner',
      date: LocalDate(2026, 10, 3),
      text: 'Dinner with Ana\n\nEl Rincón',
      tagIds: const {'social'},
      createdAt: created,
      updatedAt: created,
    ),
    JournalEntry(
      id: 'memory-10k',
      date: LocalDate(2026, 8, 21),
      text: 'Ran 10k without stopping\n\nHot morning, cold shower after.',
      tagIds: const {'health'},
      createdAt: created,
      updatedAt: created,
    ),
    JournalEntry(
      id: 'memory-beach',
      date: LocalDate(2026, 6, 14),
      text: 'Beach weekend\n\nChoroní',
      tagIds: const {'social'},
      createdAt: created,
      updatedAt: created,
    ),
  ]) {
    await database.saveJournalEntry(memory);
  }

  await database.startTimeEntry(entryId: 'review', at: DateTime.utc(2026, 11, 9, 10));
  await database.insertTimeEntryAt(
    entryId: 'inbox-zero',
    startedAt: DateTime.utc(2026, 11, 9, 8),
    endedAt: DateTime.utc(2026, 11, 9, 8, 45),
    note: 'Triaged and answered',
  );
  await database.insertTimeEntryAt(
    entryId: 'standup',
    startedAt: DateTime.utc(2026, 11, 9, 10),
    endedAt: DateTime.utc(2026, 11, 9, 10, 30),
    note: '',
  );
  await database.insertTimeEntryAt(
    entryId: 'plants',
    startedAt: DateTime.utc(2026, 11, 9, 7, 45),
    endedAt: DateTime.utc(2026, 11, 9, 8, 10),
    note: '',
  );
  await database.insertTimeEntryAt(
    entryId: 'fix-tap',
    startedAt: DateTime.utc(2026, 11, 4, 10),
    endedAt: DateTime.utc(2026, 11, 4, 10, 40),
    note: 'New cartridge',
  );
  await database.insertTimeEntryAt(
    entryId: 'insurance',
    startedAt: DateTime.utc(2026, 11, 6, 9),
    endedAt: DateTime.utc(2026, 11, 6, 9, 20),
    note: '',
  );

  await database.saveHomeItem(
    const HomeItem(
      id: 'rice',
      name: 'Rice',
      category: 'Pantry',
      location: 'Kitchen',
      quantity: 2,
      unit: 'kg',
      reorderLevel: 1,
    ),
  );
  await database.saveHomeItem(
    const HomeItem(
      id: 'water-gallon',
      contextId: 'apartment',
      groupId: 'water',
      catalogId: 'catalog-drinking-water',
      name: 'Drinking water',
      icon: 'water',
      category: 'Food & pantry',
      categoryId: 'home-food',
      location: 'Kitchen',
      locationIds: ['home-loc-kitchen'],
      quantity: 3,
      unit: 'Bottle',
      unitId: 'home-unit-bottle',
      packSize: '5 gal',
      minQuantity: 2,
    ),
  );
  await database.saveHomeItem(
    const HomeItem(
      id: 'water-litre',
      contextId: 'apartment',
      groupId: 'water',
      catalogId: 'catalog-drinking-water',
      name: 'Drinking water',
      icon: 'water',
      category: 'Food & pantry',
      categoryId: 'home-food',
      location: 'Kitchen',
      locationIds: ['home-loc-kitchen'],
      quantity: 1,
      unit: 'Bottle',
      unitId: 'home-unit-bottle',
      packSize: '5 L',
      minQuantity: 2,
    ),
  );
  await database.saveHomeItem(
    HomeItem(
      id: 'coffee',
      contextId: 'apartment',
      catalogId: 'catalog-ground-coffee',
      name: 'Ground coffee',
      icon: 'local_cafe',
      category: 'Food & pantry',
      categoryId: 'home-food',
      location: 'Pantry',
      locationIds: const ['home-loc-pantry'],
      quantity: 1,
      unit: 'Bag',
      unitId: 'home-unit-bag',
      packSize: '1 kg',
      minQuantity: 2,
      expiresAt: _today.addDays(9),
    ),
  );
  await database.saveHomeItem(
    const HomeItem(
      id: 'toilet-paper',
      contextId: 'apartment',
      catalogId: 'catalog-toilet-paper',
      name: 'Toilet paper',
      icon: 'toilet_paper',
      category: 'Household consumables',
      categoryId: 'home-consumables',
      location: 'Main bathroom, Guest bathroom',
      locationIds: ['home-loc-main-bathroom', 'home-loc-guest-bathroom'],
      quantity: 8,
      unit: 'Roll',
      unitId: 'home-unit-roll',
      packSize: 'pack of 12',
      minQuantity: 4,
    ),
  );
  await database.saveHomeItem(
    const HomeItem(
      id: 'olive-oil',
      contextId: 'apartment',
      catalogId: 'catalog-olive-oil',
      name: 'Olive oil',
      icon: 'oil',
      category: 'Food & pantry',
      categoryId: 'home-food',
      location: 'Pantry',
      locationIds: ['home-loc-pantry'],
      quantity: 2,
      unit: 'Bottle',
      unitId: 'home-unit-bottle',
      packSize: '1 L',
      minQuantity: 1,
    ),
  );
  await database.saveShoppingItem(
    const ShoppingItem(
      id: 'buy-water',
      contextId: 'apartment',
      name: 'Drinking water',
      quantity: 2,
      unit: 'Bottle',
      packSize: '5 gal',
      homeItemId: 'water-gallon',
      category: 'Food & pantry',
      categoryId: 'home-food',
      icon: 'water',
    ),
  );
  await database.saveShoppingItem(
    const ShoppingItem(
      id: 'buy-coffee',
      contextId: 'apartment',
      name: 'Ground coffee',
      quantity: 2,
      unit: 'Bag',
      packSize: '1 kg',
      homeItemId: 'coffee',
      category: 'Food & pantry',
      categoryId: 'home-food',
      icon: 'local_cafe',
    ),
  );
  await database.saveShoppingItem(
    const ShoppingItem(
      id: 'mugs',
      contextId: 'apartment',
      name: 'Coffee mugs',
      quantity: 4,
      unit: 'Piece',
      category: 'Kitchenware & goods',
      categoryId: 'home-kitchenware',
      icon: 'mug',
    ),
  );
  await database.saveShoppingItem(const ShoppingItem(id: 'milk', name: 'Milk', quantity: 2, unit: 'L'));
}

List<Entry> _entries(DateTime created) {
  Entry entry(
    String id,
    String space,
    String title, {
    EntryKind kind = EntryKind.task,
    bool allDay = true,
    int? start,
    int? end,
    String? context,
    String? project,
    EntryPriority priority = EntryPriority.none,
    EntryStatus status = EntryStatus.open,
    DateTime? completedAt,
    LocalDate? date,
    LocalDate? dueDate,
    bool undated = false,
    int? repeatAfterCompletionDays,
    DateTime? lastCompletedAt,
  }) {
    return Entry(
      id: id,
      spaceId: space,
      title: title,
      kind: kind,
      date: undated ? null : (date ?? _today),
      dueDate: dueDate,
      allDay: allDay,
      startMinute: allDay ? null : start,
      endMinute: allDay ? null : end,
      timeZone: allDay ? null : 'Europe/Madrid',
      contextId: context,
      projectId: project,
      priority: priority,
      status: status,
      completedAt: completedAt,
      repeatAfterCompletionDays: repeatAfterCompletionDays,
      lastCompletedAt: lastCompletedAt,
      createdAt: created,
      updatedAt: created,
    );
  }

  return [
    entry('dough', 'work', 'Prep the counter', allDay: false, start: 8 * 60, end: 10 * 60, context: 'cafe'),
    entry(
      'standup',
      'work',
      'Team standup',
      allDay: false,
      start: 10 * 60,
      end: 10 * 60 + 30,
      context: 'studio',
      project: 'relaunch',
      status: EntryStatus.done,
      completedAt: DateTime.utc(2026, 11, 9, 9, 40),
    ),
    entry(
      'review',
      'work',
      'Review the release notes',
      allDay: false,
      start: 11 * 60,
      end: 12 * 60 + 30,
      context: 'studio',
      project: 'relaunch',
      priority: EntryPriority.high,
    ),
    entry('dentist', 'personal', 'Call the dentist', context: 'family'),
    entry(
      'passport',
      'personal',
      'Renew the passport',
      kind: EntryKind.deadline,
      allDay: false,
      end: 17 * 60,
      context: 'family',
      priority: EntryPriority.medium,
    ),
    entry('plants', 'home', 'Water the plants', kind: EntryKind.obligation, context: 'apartment'),
    entry(
      'pump',
      'home',
      'Service the water pump',
      kind: EntryKind.obligation,
      context: 'apartment',
      date: _today.addDays(-9),
      repeatAfterCompletionDays: 90,
      lastCompletedAt: DateTime.utc(2026, 8, 2, 12),
    ),
    entry(
      'ac',
      'home',
      'Service the AC',
      kind: EntryKind.obligation,
      allDay: false,
      start: 9 * 60,
      end: 11 * 60,
      context: 'apartment',
      date: _today.addDays(12),
      repeatAfterCompletionDays: 180,
    ),
    entry(
      'fridge',
      'home',
      'Clean the fridge filter',
      kind: EntryKind.obligation,
      context: 'apartment',
      date: _today.addDays(4),
      repeatAfterCompletionDays: 60,
    ),
    entry(
      'dinner',
      'personal',
      'Anniversary dinner',
      kind: EntryKind.event,
      allDay: false,
      start: 20 * 60,
      end: 22 * 60,
      context: 'family',
      date: _today.addDays(3),
    ),
    entry(
      'taxes',
      'personal',
      'File the property tax',
      kind: EntryKind.obligation,
      context: 'family',
      dueDate: _today.addDays(-2),
      priority: EntryPriority.high,
    ),
    entry(
      'water-bill',
      'home',
      'Pay the water bill',
      context: 'apartment',
      dueDate: _today,
      priority: EntryPriority.medium,
    ),
    entry(
      'undated-high',
      'personal',
      'Book the dentist follow-up',
      context: 'family',
      priority: EntryPriority.medium,
      undated: true,
    ),
    entry(
      'undated-done',
      'work',
      'Send the September invoice',
      context: 'studio',
      status: EntryStatus.done,
      completedAt: DateTime.utc(2026, 11, 9, 9, 50),
      undated: true,
    ),
    entry(
      'inbox-zero',
      'work',
      'Clear the inbox',
      allDay: false,
      start: 8 * 60,
      end: 9 * 60,
      context: 'studio',
      project: 'relaunch',
      status: EntryStatus.done,
      completedAt: DateTime.utc(2026, 11, 9, 8, 55),
    ),
    entry('groceries', 'personal', 'Buy groceries', context: 'family', date: _today.addDays(1)),
    entry(
      'yoga',
      'personal',
      'Yoga class',
      allDay: false,
      start: 19 * 60,
      end: 20 * 60,
      context: 'family',
      date: _today.addDays(1),
    ),
    entry(
      'design-review',
      'work',
      'Design review',
      allDay: false,
      start: 15 * 60,
      end: 16 * 60,
      context: 'studio',
      project: 'relaunch',
      date: _today.addDays(2),
    ),
    entry(
      'bike',
      'home',
      'Fix the bike chain',
      kind: EntryKind.obligation,
      context: 'apartment',
      date: _today.addDays(5),
    ),
    entry(
      'dentist-appt',
      'personal',
      'Dentist appointment',
      allDay: false,
      start: 11 * 60,
      end: 12 * 60,
      context: 'family',
      date: _today.addDays(9),
    ),
    entry(
      'rent',
      'home',
      'Pay the rent',
      kind: EntryKind.obligation,
      context: 'apartment',
      date: _today.addDays(11),
    ),
    entry(
      'offsite',
      'work',
      'Team offsite',
      allDay: false,
      start: 10 * 60,
      end: 17 * 60,
      context: 'studio',
      date: _today.addDays(15),
    ),
    entry(
      'deep-clean-kitchen',
      'home',
      'Deep clean the kitchen',
      kind: EntryKind.obligation,
      context: 'apartment',
      date: _today.addDays(18),
    ),
    entry(
      'plants',
      'home',
      'Water the plants',
      kind: EntryKind.obligation,
      context: 'apartment',
      status: EntryStatus.done,
      completedAt: DateTime.utc(2026, 11, 9, 8, 10),
    ),
    entry(
      'fix-tap',
      'home',
      'Fix the kitchen tap',
      kind: EntryKind.obligation,
      context: 'apartment',
      date: _today.addDays(-5),
      status: EntryStatus.done,
      completedAt: DateTime.utc(2026, 11, 4, 10, 40),
    ),
    entry(
      'insurance',
      'personal',
      'Renew the home insurance',
      kind: EntryKind.obligation,
      context: 'family',
      date: _today.addDays(-3),
      status: EntryStatus.done,
      completedAt: DateTime.utc(2026, 11, 6, 9, 20),
    ),
  ];
}

File? _locateMaterialFont() {
  var dir = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 10; i++) {
    for (final candidate in [
      File('${dir.path}/artifacts/material_fonts/MaterialIcons-Regular.otf'),
      File('${dir.path}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'),
      File('${dir.path}/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'),
    ]) {
      if (candidate.existsSync()) return candidate;
    }
    if (dir.parent.path == dir.path) break;
    dir = dir.parent;
  }
  return null;
}

// On-device sanity pass for Sundial 5's non-Finance surface:
// phone shell + Spaces shelf, the Stats move, Appearance (no Liquid Glass),
// journal v2, midnight rollover, backup round-trip and delete-all finance.
//
//   flutter test integration_test/v5_app_sanity_device_test.dart -d <device-id>
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sundial/app/app_shell.dart';
import 'package:sundial/app/spaces_shelf.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/core/widgets/sundial_nav_bar.dart';
import 'package:sundial/core/widgets/sundial_shelf.dart';
import 'package:sundial/features/backup/backup_service.dart';
import 'package:sundial/features/finance/capture/receipt_store.dart';
import 'package:sundial/features/finance/pages/finance_hub_page.dart';
import 'package:sundial/features/journal/pages/journal_page.dart';
import 'package:sundial/features/plan/pages/plan_page.dart';
import 'package:sundial/features/settings/pages/settings_page.dart';
import 'package:sundial/features/stats/pages/stats_page.dart';
import 'package:sundial/models/app_settings.dart';
import 'package:sundial/models/finance.dart';
import 'package:sundial/models/journal_entry.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial/services/finance_repository.dart';
import 'package:sundial/services/notification_service.dart';
import 'package:sundial/state/providers.dart';
import 'package:sundial/state/settings_controller.dart';
import 'package:sundial/theme/app_theme.dart';
import 'package:sundial/theme/sundial_style.dart';
import 'package:sundial_core/sundial_core.dart';

class _NoopNotifications extends NotificationService {
  _NoopNotifications() : super();

  @override
  Future<bool> ensurePermissions() async => true;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  initializeTimeZones();

  const zone = 'America/Bogota';
  final now = DateTime.utc(2026, 12, 14, 20);
  final today = LocalDate(2026, 12, 14);

  late AppDatabase database;
  late FinanceRepository finance;
  late Directory tempDir;
  var logicalSize = const Size(360, 800);

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: zone);
    await database.seedDefaults();
    finance = FinanceRepository(database);
    tempDir = await Directory.systemTemp.createTemp('sundial-sanity-qa-');
  });

  tearDown(() async {
    await database.close();
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {}
  });

  Widget host(
    Widget child, {
    AppSettings settings = const AppSettings(),
    DateTime Function()? clock,
    AppDatabase? db,
    String timeZone = zone,
  }) => ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(db ?? database),
      deviceTimeZoneProvider.overrideWith(() => DeviceTimeZoneController(initial: timeZone)),
      notificationServiceProvider.overrideWithValue(_NoopNotifications()),
      receiptStoreProvider.overrideWithValue(ReceiptStore(root: () async => tempDir)),
      nowProvider.overrideWith((ref) => clock == null ? now : clock()),
      clockProvider.overrideWithValue(clock ?? () => now),
      initialSettingsProvider.overrideWithValue(settings),
    ],
    child: MaterialApp(
      theme: SundialTheme.light,
      locale: const Locale('en'),
      localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(size: logicalSize),
        child: child!,
      ),
      home: Scaffold(body: child),
    ),
  );

  Future<void> view(WidgetTester tester, Size size) async {
    logicalSize = size;
    await tester.binding.setSurfaceSize(size);
    addTearDown(() {
      logicalSize = const Size(360, 800);
      return tester.binding.setSurfaceSize(null);
    });
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pumpAndSettle();
  }

  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    for (var attempt = 0; attempt < 40; attempt++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (finder.evaluate().isNotEmpty) return;
    }
  }

  Future<void> reveal(WidgetTester tester, Finder finder) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    for (var attempt = 0; attempt < 18; attempt++) {
      if (finder.evaluate().isEmpty) {
        await tester.drag(find.byType(Scrollable).last, const Offset(0, -180));
        await tester.pumpAndSettle();
        continue;
      }
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      final rect = tester.getRect(finder);
      final size = tester.view.physicalSize / tester.view.devicePixelRatio;
      if (rect.top >= 4 && rect.bottom <= size.height - 100) return;
      final dy = rect.bottom > size.height - 100
          ? -(rect.bottom - (size.height - 100) + 24)
          : (16 - rect.top);
      await tester.drag(find.byType(Scrollable).last, Offset(0, dy));
      await tester.pumpAndSettle();
    }
  }

  Future<void> toTop(WidgetTester tester) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    final lists = find.byWidgetPredicate(
      (widget) => widget is Scrollable && widget.axisDirection == AxisDirection.down,
    );
    if (lists.evaluate().isEmpty) return;
    await tester.drag(lists.last, const Offset(0, 4000));
    await tester.pumpAndSettle();
  }

  testWidgets('phone shell: five slots, Spaces shelf open/select/back, labels at 393dp', (tester) async {
    await view(tester, const Size(360, 840));
    await tester.pumpWidget(host(const AppShell()));
    await waitFor(tester, find.byType(SundialNavBar));
    await settle(tester);

    var bar = tester.widget<SundialNavBar>(find.byType(SundialNavBar));
    expect(bar.items, hasLength(5));
    expect(bar.items.map((item) => item.label), ['Today', 'Spaces', 'Plan', 'Journal', 'Finance']);
    expect(find.text('TODAY'), findsOneWidget, reason: 'the shell opens on Today');

    Finder shelfItem(String label) =>
        find.byWidgetPredicate((widget) => widget is SundialShelfItem && widget.label == label);

    // Opening the Spaces slot lands on Work and shows the shelf.
    await tester.tap(shelfItem('Spaces'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(shelfItem('Work'), findsOneWidget);
    expect(shelfItem('Home'), findsOneWidget);
    expect(shelfItem('Personal'), findsOneWidget);
    expect(find.text('Jobs'), findsOneWidget, reason: 'opening the shelf lands on Work');
    final shelfOpacity = tester
        .widget<Opacity>(find.ancestor(of: find.byType(SpacesShelf), matching: find.byType(Opacity)).first)
        .opacity;
    expect(shelfOpacity, greaterThan(0.9));

    // Picking Home swaps the page in place and closes the shelf.
    await tester.tap(shelfItem('Home'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('Homes'), findsOneWidget);
    final container = ProviderScope.containerOf(tester.element(find.byType(AppShell)), listen: false);
    expect(container.read(viewerSpaceProvider), 'home');
    expect(
      tester
          .widget<Opacity>(find.ancestor(of: find.byType(SpacesShelf), matching: find.byType(Opacity)).first)
          .opacity,
      0,
    );
    bar = tester.widget<SundialNavBar>(find.byType(SundialNavBar));
    expect(bar.index, 1, reason: 'the bar stays on the Spaces slot');

    // Reopening comes back on the last-used space; Android back dismisses it.
    await tester.tap(shelfItem('Spaces'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Opacity>(find.ancestor(of: find.byType(SpacesShelf), matching: find.byType(Opacity)).first)
          .opacity,
      0,
    );
    // The shell itself did not close: Today is still reachable.
    expect(find.byType(SundialNavBar), findsOneWidget);

    // At 393 dp the labels fit and re-appear.
    await view(tester, const Size(393, 840));
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byType(SundialNavBar), matching: find.text('Plan')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('phone Stats toggle adds a slot; desktop rail has seven and opens Finance', (tester) async {
    await view(tester, const Size(360, 840));
    await tester.pumpWidget(
      host(const AppShell(), settings: const AppSettings().copyWith(statsInMobileTabs: true)),
    );
    await waitFor(tester, find.byType(SundialNavBar));
    await settle(tester);

    final bar = tester.widget<SundialNavBar>(find.byType(SundialNavBar));
    expect(bar.items, hasLength(6));
    expect(bar.items.map((item) => item.label), ['Today', 'Spaces', 'Plan', 'Journal', 'Stats', 'Finance']);
    await tester.tap(
      find.byWidgetPredicate((widget) => widget is SundialShelfItem && widget.label == 'Stats'),
    );
    await tester.pump();
    await waitFor(tester, find.byType(StatsPage));
    expect(find.byType(StatsPage), findsOneWidget);
    expect(find.text('Report filters'), findsOneWidget);

    // Desktop rail: seven entries, no Stats, Finance navigates to the hub.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    await view(tester, const Size(1280, 800));
    await tester.pumpWidget(host(const AppShell()));
    await settle(tester);
    expect(find.byType(SundialNavBar), findsNothing);
    for (final label in ['Today', 'Work', 'Home', 'Personal', 'Plan', 'Journal', 'Finance']) {
      expect(find.text(label), findsWidgets, reason: 'desktop rail entry $label');
    }
    expect(find.descendant(of: find.byType(AppShell), matching: find.text('Stats')), findsNothing);
    await tester.tap(find.text('Finance').first);
    await settle(tester);
    expect(find.byType(FinanceHubPage), findsOneWidget);
    expect(find.text('No accounts yet.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('Settings: Appearance offers only Classic and Aero, no Liquid Glass', (tester) async {
    await view(tester, const Size(360, 840));
    await tester.pumpWidget(
      host(const SettingsPage(), settings: const AppSettings().copyWith(onlineEnabled: true)),
    );
    await settle(tester);

    expect(find.text('Open statistics'), findsOneWidget);
    expect(find.text('Show stats in the mobile bottom bar'), findsOneWidget);
    await reveal(tester, find.text('Exchange rates'));
    expect(find.text('Exchange rates'), findsOneWidget);
    expect(find.text('Display currency'), findsNothing, reason: 'display currency needs the FX switch');

    await tester.tap(find.text('Exchange rates'));
    await settle(tester);
    expect(find.text('Display currency'), findsOneWidget);
    expect(find.text('Manage exchange rates'), findsOneWidget);
    expect(
      (await tester.runAsync(() => database.readSettings()))![SettingsKeys.financeFxEnabled],
      'true',
    );
    await toTop(tester);

    await reveal(tester, find.text('Appearance').first);
    await tester.tap(find.text('Appearance').first);
    await settle(tester);
    expect(find.text('Classic'), findsOneWidget);
    expect(find.text('Aero'), findsOneWidget);
    expect(find.text('Liquid Glass'), findsNothing);
    expect(find.text('Liquid'), findsNothing);
    expect(find.text('Glass material'), findsNothing);

    // Aero selection persists through the settings controller.
    await reveal(tester, find.text('Aero').first);
    await tester.tap(find.text('Aero').first);
    await settle(tester);
    expect(
      (await tester.runAsync(() => database.readSettings()))![SettingsKeys.visualStyle],
      SundialVisualStyle.aero.name,
    );

    // Preferences → Sound packs: Soft and Aero only, no Liquid pack.
    await tester.binding.handlePopRoute();
    await settle(tester);
    await reveal(tester, find.text('Preferences').first);
    await tester.tap(find.text('Preferences').first);
    await settle(tester);
    await tester.scrollUntilVisible(
      find.text('Sound pack'),
      220,
      scrollable: find
          .byWidgetPredicate(
            (widget) => widget is Scrollable && widget.axisDirection == AxisDirection.down,
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Sound pack'), findsOneWidget);
    expect(find.text('Soft'), findsWidgets);
    expect(find.text('Liquid'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('journal v2: quick capture, multiline edit, tags, insights and delete', (tester) async {
    await database.saveTag(const Tag(id: 'health', name: 'Health', colorValue: 0xFF4A6FA5));
    await database.saveJournalEntry(
      JournalEntry(
        id: 'old',
        date: LocalDate(2025, 12, 14),
        text: 'A year ago today',
        createdAt: now,
        updatedAt: now,
      ),
    );
    await database.saveJournalEntry(
      JournalEntry(
        id: 'recent',
        date: LocalDate(2026, 12, 10),
        text: 'A longer note\n\nWith a second paragraph',
        tagIds: const {'health'},
        createdAt: now,
        updatedAt: now,
      ),
    );

    await view(tester, const Size(360, 840));
    await tester.pumpWidget(host(const JournalPage()));
    await settle(tester);

    expect(find.text('Memories'), findsWidgets);
    expect(find.text('ON THIS DAY'), findsOneWidget);
    expect(find.text('A year ago today'), findsOneWidget);
    expect(find.text('A longer note\n\nWith a second paragraph'), findsOneWidget);

    final quick = find.byWidgetPredicate(
      (widget) => widget is TextField && widget.decoration?.hintText == 'What happened today?',
    );
    expect(quick, findsOneWidget);
    await tester.enterText(quick, 'Got promoted');
    await tester.tap(find.byTooltip('Save memory'));
    await settle(tester);
    expect(find.text('Got promoted'), findsOneWidget);

    // The editor is one free-form field plus date, tags and photos.
    await tester.tap(find.text('A longer note\n\nWith a second paragraph'));
    await settle(tester);
    expect(find.text('What happened?'), findsOneWidget);
    expect(find.text('Photos'), findsOneWidget);
    expect(find.text('Tags'), findsOneWidget);
    final editorField = find.byType(TextFormField).last;
    await tester.enterText(editorField, 'A longer note\n\nWith a second paragraph\n\nAnd a third line');
    await reveal(tester, find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await settle(tester);
    expect(find.textContaining('And a third line'), findsOneWidget);

    // Insights report memories, active days, top tags and histograms; no amounts.
    await tester.tap(find.text('Insights'));
    await settle(tester);
    expect(find.text('Memories'), findsWidgets);
    expect(find.text('Active days'), findsOneWidget);
    expect(find.text('MOST LOGGED'), findsOneWidget);
    expect(find.text('BY WEEKDAY'), findsOneWidget);
    expect(find.text('BY MONTH'), findsOneWidget);
    expect(find.textContaining('Average'), findsNothing);

    await tester.tap(find.text('Timeline'));
    await settle(tester);

    // Delete one memory through its editor.
    await tester.tap(find.text('Got promoted'));
    await settle(tester);
    await reveal(tester, find.text('Delete'));
    await tester.tap(find.text('Delete').last);
    await settle(tester);
    expect(find.text('Delete this memory?'), findsOneWidget);
    await tester.tap(find.text('Delete').last);
    await settle(tester);
    expect(find.text('Got promoted'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('plan follows the current day across midnight', (tester) async {
    await view(tester, const Size(360, 800));
    // Sunday 13 Dec 2026 23:30 in Madrid.
    var clock = DateTime.utc(2026, 12, 13, 22, 30);
    Future<void> advance(DateTime instant) async {
      clock = instant;
      ProviderScope.containerOf(tester.element(find.byType(PlanPage)), listen: false).invalidate(nowProvider);
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(host(const PlanPage(), clock: () => clock, timeZone: 'Europe/Madrid'));
    await settle(tester);
    expect(find.text('December 2026'), findsOneWidget);
    // Monday 14 Dec 00:30 in Madrid.
    await advance(DateTime.utc(2026, 12, 13, 23, 30));
    await tester.tap(find.text('Week'));
    await settle(tester);
    expect(find.text('Dec 14 – Dec 20'), findsOneWidget);
    await tester.tap(find.text('Day'));
    await settle(tester);
    expect(find.text('Monday · Dec 14'), findsOneWidget);

    // Month boundary rolls too.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    clock = DateTime.utc(2026, 12, 31, 22, 30);
    await tester.pumpWidget(host(const PlanPage(), clock: () => clock, timeZone: 'Europe/Madrid'));
    await settle(tester);
    expect(find.text('December 2026'), findsOneWidget);
    await advance(DateTime.utc(2026, 12, 31, 23, 30));
    expect(find.text('January 2027'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('backup round-trip keeps v24 rows and finance survives, delete-all clears only finance', (
    tester,
  ) async {
    await database.saveEntry(
      Entry(id: 'entry', spaceId: 'work', title: 'Keep me', date: today, createdAt: now, updatedAt: now),
    );
    await database.saveTag(const Tag(id: 'tag', name: 'Keep tag', colorValue: 0xFF4A6FA5));
    await database.saveJournalEntry(
      JournalEntry(id: 'j', date: today, text: 'Kept memory', createdAt: now, updatedAt: now),
    );
    await finance.saveAccount(
      FinanceAccount(
        id: 'bank',
        name: 'Banco',
        kind: FinanceAccountKind.bank,
        currency: 'COP',
        openingBalanceMinor: 50000,
        openingDate: today,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await database.writeFxRate(
      FxRateEntry(
        base: 'USD',
        quote: 'COP',
        date: today,
        rateText: '4000',
        source: 'manual',
        provider: 'manual',
        fetchedAt: now,
      ),
    );

    final backup = BackupService(database);
    final json = await backup.exportJson();
    expect(json.contains('"schemaVersion": 24'), isTrue);
    expect(json.contains('fx_rates'), isFalse);

    final restored = AppDatabase(NativeDatabase.memory(), defaultTimeZone: zone);
    addTearDown(restored.close);
    await restored.seedDefaults();
    await BackupService(restored).importJson(json);
    expect((await restored.readEntry('entry'))?.title, 'Keep me');
    expect((await restored.readJournalEntries()).single.text, 'Kept memory');
    expect((await FinanceRepository(restored).readAccounts()).single.name, 'Banco');
    expect(await restored.readAllFxRates(), isEmpty, reason: 'rate cache is device-local');

    // Delete-all finance from Settings → Data clears finance + rates, keeps planner rows.
    await view(tester, const Size(360, 840));
    await tester.pumpWidget(host(const SettingsPage()));
    await settle(tester);
    await reveal(tester, find.text('Data and backup'));
    await tester.tap(find.text('Data and backup'));
    await settle(tester);
    await reveal(tester, find.text('Delete all finance data'));
    await tester.tap(find.text('Delete all finance data'));
    await settle(tester);
    expect(find.text('Delete all finance data? This cannot be undone.'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await settle(tester);
    expect(await finance.readAccounts(), isEmpty);
    expect(await database.readAllFxRates(), isEmpty);
    expect((await database.readEntry('entry'))?.title, 'Keep me');
    expect((await database.readJournalEntries()).single.text, 'Kept memory');
    expect(tester.takeException(), isNull);
  });
}

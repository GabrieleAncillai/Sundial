// On-device verification for the Settings statistics entry and filtered reports.
//
// Run against a physical Android device:
//   flutter test integration_test/reporting_device_test.dart -d <device-id>
//
// Uses an in-memory plan so the installed database is untouched.
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sundial/app/app_shell.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/core/widgets/sundial_nav_bar.dart';
import 'package:sundial/core/widgets/sundial_shelf.dart';
import 'package:sundial/features/settings/pages/settings_page.dart';
import 'package:sundial/features/stats/pages/stats_page.dart';
import 'package:sundial/models/app_settings.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial/services/notification_service.dart';
import 'package:sundial/state/providers.dart';
import 'package:sundial/state/settings_controller.dart';
import 'package:sundial/theme/app_theme.dart';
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

  const zone = 'Europe/Madrid';
  final now = DateTime.utc(2026, 12, 18, 18);
  late AppDatabase database;

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: zone);
    await database.seedDefaults();
  });

  tearDown(() async {
    await database.close();
  });

  Widget host(Widget child, {bool showStats = false}) => ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(database),
      deviceTimeZoneProvider.overrideWith(() => DeviceTimeZoneController(initial: zone)),
      notificationServiceProvider.overrideWithValue(_NoopNotifications()),
      nowProvider.overrideWithValue(now),
      clockProvider.overrideWithValue(() => now),
      initialSettingsProvider.overrideWithValue(AppSettings(statsInMobileTabs: showStats)),
    ],
    child: MaterialApp(
      theme: SundialTheme.light,
      locale: const Locale('en'),
      localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  );

  Widget shellHost({required bool showStats}) => ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(database),
      deviceTimeZoneProvider.overrideWith(() => DeviceTimeZoneController(initial: zone)),
      notificationServiceProvider.overrideWithValue(_NoopNotifications()),
      nowProvider.overrideWithValue(now),
      clockProvider.overrideWithValue(() => now),
      initialSettingsProvider.overrideWithValue(AppSettings(statsInMobileTabs: showStats)),
    ],
    child: MaterialApp(
      theme: SundialTheme.light,
      locale: const Locale('en'),
      localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
      supportedLocales: AppLocalizations.supportedLocales,
      home: const AppShell(),
    ),
  );

  Future<void> phoneSurface(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 840));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 2));
    });
  }

  Future<void> reveal(WidgetTester tester, Finder finder) async {
    final viewport = tester.view.physicalSize / tester.view.devicePixelRatio;
    final bottom = viewport.height - 120;
    for (var attempt = 0; attempt < 14; attempt++) {
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      final rect = tester.getRect(finder);
      if (rect.top >= 8 && rect.bottom <= bottom) return;
      final delta = rect.bottom > bottom ? -(rect.bottom - bottom + 48) : (8 - rect.top);
      await tester.drag(find.byType(Scrollable).last, Offset(0, delta));
      await tester.pumpAndSettle();
    }
    await tester.pumpAndSettle();
  }

  Finder verticalList() =>
      find.byWidgetPredicate((widget) => widget is Scrollable && widget.axisDirection == AxisDirection.down);

  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    for (var attempt = 0; attempt < 30; attempt++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (finder.evaluate().isNotEmpty) return;
    }
  }

  testWidgets('settings opens statistics and persists the mobile tab toggle', (tester) async {
    await phoneSurface(tester);
    await tester.pumpWidget(host(const SettingsPage()));
    await tester.pumpAndSettle();

    expect(find.text('Open statistics'), findsOneWidget);
    expect(find.text('Show stats in the mobile bottom bar'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Open statistics')).dy,
      lessThan(tester.getTopLeft(find.text('Show stats in the mobile bottom bar')).dy),
    );

    await tester.tap(find.text('Open statistics'));
    await tester.pumpAndSettle();
    expect(find.byType(StatsPage), findsOneWidget);
    expect(find.text('Report filters'), findsOneWidget);
    expect(find.byTooltip('Export report'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Show stats in the mobile bottom bar'));
    await tester.tap(find.text('Show stats in the mobile bottom bar'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      for (var attempt = 0; attempt < 20; attempt++) {
        final settings = await database.readSettings();
        if (settings[SettingsKeys.statsInMobileTabs] == 'true') break;
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    expect((await tester.runAsync(() => database.readSettings()))![SettingsKeys.statsInMobileTabs], 'true');
    expect(find.text('Open statistics'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('statistics filters by jobs and projects and updates every metric', (tester) async {
    await phoneSurface(tester);
    await database.saveContext(
      const PlannerContext(id: 'sofka', spaceId: 'work', name: 'Sofka', colorValue: 0xFF4A6FA5),
    );
    await database.saveContext(
      const PlannerContext(id: 'bda', spaceId: 'work', name: 'BDA', colorValue: 0xFF2F7ED8),
    );
    await database.saveContext(
      const PlannerContext(id: 'pida', spaceId: 'work', name: 'Pida Pizza', colorValue: 0xFF3B83C4),
    );
    await database.saveContext(
      const PlannerContext(id: 'oasis', spaceId: 'home', name: 'Oasis 6-III', colorValue: 0xFF5B7F6B),
    );
    await database.saveContext(
      const PlannerContext(id: 'diana', spaceId: 'personal', name: 'Diana', colorValue: 0xFFB07D5C),
    );
    await database.saveProject(
      const Project(
        id: 'eos',
        spaceId: 'work',
        contextId: 'sofka',
        name: 'EOS Cloud Bridge',
        colorValue: 0xFF6B9BC3,
      ),
    );

    Future<void> addEntry({
      required String id,
      required String space,
      String? context,
      String? project,
      required String title,
      required LocalDate date,
      EntryStatus status = EntryStatus.done,
    }) => database.saveEntry(
      Entry(
        id: id,
        spaceId: space,
        contextId: context,
        projectId: project,
        title: title,
        date: date,
        status: status,
        completedAt: status == EntryStatus.done ? DateTime.utc(2026, 12, date.day, 12) : null,
        createdAt: now,
        updatedAt: now,
      ),
    );

    await addEntry(
      id: 'sofka-deploy',
      space: 'work',
      context: 'sofka',
      project: 'eos',
      title: 'Sofka deploy',
      date: LocalDate(2026, 12, 10),
    );
    await addEntry(
      id: 'bda-migration',
      space: 'work',
      context: 'bda',
      title: 'BDA migration',
      date: LocalDate(2026, 12, 11),
    );
    await addEntry(
      id: 'pida-order',
      space: 'work',
      context: 'pida',
      title: 'Pida order',
      date: LocalDate(2026, 12, 12),
    );
    await addEntry(
      id: 'oasis-fumigate',
      space: 'home',
      context: 'oasis',
      title: 'Fumigar casa',
      date: LocalDate(2026, 12, 13),
    );
    await addEntry(
      id: 'diana-birthday',
      space: 'personal',
      context: 'diana',
      title: 'Cumple Diana',
      date: LocalDate(2026, 12, 14),
    );
    await database.saveEntry(
      Entry(
        id: 'aegis-followup',
        spaceId: 'work',
        contextId: 'sofka',
        title: 'Aegis follow-up',
        status: EntryStatus.done,
        completedAt: DateTime.utc(2026, 12, 16, 12),
        createdAt: now,
        updatedAt: now,
      ),
    );
    await addEntry(
      id: 'sofka-open',
      space: 'work',
      context: 'sofka',
      title: 'Sofka timed task',
      date: LocalDate(2026, 12, 17),
      status: EntryStatus.open,
    );
    await database.startTimeEntry(entryId: 'sofka-open', at: DateTime.utc(2026, 12, 18, 17, 15));
    await database.stopTimeEntry('sofka-open', at: DateTime.utc(2026, 12, 18, 17, 45));

    await tester.pumpWidget(host(const StatsPage()));
    await tester.pumpAndSettle();

    expect(find.text('All activities'), findsOneWidget);
    expect(find.text('86%'), findsOneWidget);
    expect(find.text('0:30'), findsWidgets);

    await tester.tap(find.byTooltip('Previous period'));
    await tester.pumpAndSettle();
    expect(find.text('Today'), findsOneWidget);
    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();
    expect(find.text('Today'), findsNothing);
    expect(find.text('86%'), findsOneWidget);

    await tester.tap(find.text('Report filters'));
    await tester.pumpAndSettle();
    expect(find.text('JOBS'), findsOneWidget);
    expect(find.text('PEOPLE'), findsOneWidget);
    expect(find.text('HOME'), findsOneWidget);
    expect(find.text('PROJECTS'), findsOneWidget);
    expect(find.text('Sofka'), findsOneWidget);
    expect(find.text('Pida Pizza'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilterChip, 'Sofka'));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilterChip, 'BDA'));
    await tester.pump();
    await reveal(tester, find.text('Apply filters'));
    await tester.tap(find.text('Apply filters'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Jobs:'), findsOneWidget);
    expect(find.textContaining('Sofka'), findsWidgets);
    expect(find.text('75%'), findsOneWidget);
    expect(find.text('All activities'), findsNothing);

    await tester.scrollUntilVisible(find.text('Aegis follow-up'), 360, scrollable: verticalList().first);
    expect(find.text('Sofka deploy'), findsOneWidget);
    expect(find.text('BDA migration'), findsOneWidget);
    expect(find.text('Aegis follow-up'), findsOneWidget);
    expect(find.text('Pida order'), findsNothing);
    expect(find.text('Fumigar casa'), findsNothing);
    expect(find.text('Cumple Diana'), findsNothing);

    await tester.fling(verticalList().first, const Offset(0, 2400), 1800);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Report filters'));
    await tester.pumpAndSettle();
    await reveal(tester, find.text('Clear all'));
    await tester.tap(find.text('Clear all'));
    await tester.pump();
    await reveal(tester, find.text('EOS Cloud Bridge'));
    await tester.tap(find.widgetWithText(FilterChip, 'EOS Cloud Bridge'));
    await tester.pump();
    await reveal(tester, find.text('Apply filters'));
    await tester.tap(find.text('Apply filters'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Projects: EOS Cloud Bridge'), findsOneWidget);
    expect(find.text('100%'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Sofka deploy'), 360, scrollable: verticalList().first);
    expect(find.text('Sofka deploy'), findsOneWidget);
    expect(find.text('BDA migration'), findsNothing);
    expect(find.text('Pida order'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('phone bottom bar adds the Stats slot only when the toggle is on', (tester) async {
    await phoneSurface(tester);
    await tester.pumpWidget(shellHost(showStats: false));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    await waitFor(tester, find.byType(SundialNavBar));
    var bar = tester.widget<SundialNavBar>(find.byType(SundialNavBar));
    expect(bar.items, hasLength(5));
    expect(bar.items.map((item) => item.label), isNot(contains('Stats')));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));

    await tester.pumpWidget(shellHost(showStats: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    await waitFor(tester, find.byType(SundialShelfItem));
    bar = tester.widget<SundialNavBar>(find.byType(SundialNavBar));
    expect(bar.items, hasLength(6));
    expect(bar.items.map((item) => item.label), contains('Stats'));

    final statsItem = find.byWidgetPredicate(
      (widget) => widget is SundialShelfItem && widget.label == 'Stats',
    );
    expect(statsItem, findsOneWidget);
    await tester.tap(statsItem);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    await waitFor(tester, find.byType(StatsPage));
    expect(find.byType(StatsPage), findsOneWidget);
    expect(find.text('Report filters'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}

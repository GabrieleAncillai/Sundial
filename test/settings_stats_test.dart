import 'dart:ffi' show DynamicLibrary;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/features/settings/pages/settings_page.dart';
import 'package:sundial/features/stats/pages/stats_page.dart';
import 'package:sundial/models/app_settings.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial/state/providers.dart';
import 'package:sundial/state/settings_controller.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:sqlite3/open.dart';

void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
    initializeTimeZones();
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late AppDatabase database;
  final now = DateTime.utc(2026, 11, 9, 12);

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    await database.seedDefaults();
  });

  tearDown(() => database.close());

  Widget host(Widget child, {Size size = const Size(800, 900)}) => ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(database),
      deviceTimeZoneProvider.overrideWith(() => DeviceTimeZoneController(initial: 'Europe/Madrid')),
      nowProvider.overrideWithValue(now),
      initialSettingsProvider.overrideWithValue(const AppSettings()),
    ],
    child: MediaQuery(
      data: MediaQueryData(size: size),
      child: MaterialApp(
        theme: ThemeData(useMaterial3: true),
        locale: const Locale('en'),
        localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: child),
      ),
    ),
  );

  testWidgets('settings exposes statistics access and its mobile tab toggle together', (tester) async {
    await tester.pumpWidget(host(const SettingsPage()));
    await tester.pumpAndSettle();

    expect(find.text('Open statistics'), findsOneWidget);
    expect(find.text('Show stats in the mobile bottom bar'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Open statistics')).dy,
      lessThan(tester.getTopLeft(find.text('Show stats in the mobile bottom bar')).dy),
    );

    await tester.runAsync(() async {
      await tester.tap(find.text('Show stats in the mobile bottom bar'));
      await Future<void>.delayed(const Duration(milliseconds: 80));
    });
    await tester.pumpAndSettle();
    expect((await database.readSettings())[SettingsKeys.statsInMobileTabs], 'true');

    await tester.tap(find.text('Open statistics'));
    await tester.pumpAndSettle();
    expect(find.byType(StatsPage), findsOneWidget);
    expect(find.text('Report filters'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('desktop settings shows the same statistics section in its own pane', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(host(const SettingsPage(), size: const Size(1280, 900)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Stats'));
    await tester.pumpAndSettle();
    expect(find.text('Open statistics'), findsOneWidget);
    expect(find.text('Show stats in the mobile bottom bar'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('report filters narrow activities to the selected job without leaking other spaces', (
    tester,
  ) async {
    await database.saveContext(
      const PlannerContext(id: 'sofka', spaceId: 'work', name: 'Sofka', colorValue: 0xFF4A6FA5),
    );
    await database.saveContext(
      const PlannerContext(id: 'pida', spaceId: 'work', name: 'Pida Pizza', colorValue: 0xFF2F7ED8),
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
      LocalDate? date,
      EntryStatus status = EntryStatus.open,
      DateTime? completedAt,
    }) => database.saveEntry(
      Entry(
        id: id,
        spaceId: space,
        contextId: context,
        projectId: project,
        title: title,
        date: date,
        status: status,
        completedAt: completedAt,
        createdAt: now,
        updatedAt: now,
      ),
    );

    await addEntry(
      id: 'sofka-task',
      space: 'work',
      context: 'sofka',
      title: 'Sofka task',
      date: LocalDate(2026, 11, 2),
      status: EntryStatus.done,
      completedAt: DateTime.utc(2026, 11, 2, 15),
    );
    await addEntry(
      id: 'pida-task',
      space: 'work',
      context: 'pida',
      title: 'Pida task',
      date: LocalDate(2026, 11, 3),
      status: EntryStatus.done,
      completedAt: DateTime.utc(2026, 11, 3, 15),
    );
    await addEntry(
      id: 'home-task',
      space: 'home',
      context: 'oasis',
      title: 'Home task',
      date: LocalDate(2026, 11, 4),
      status: EntryStatus.done,
      completedAt: DateTime.utc(2026, 11, 4, 15),
    );
    await addEntry(
      id: 'person-task',
      space: 'personal',
      context: 'diana',
      title: 'Person task',
      date: LocalDate(2026, 11, 5),
      status: EntryStatus.done,
      completedAt: DateTime.utc(2026, 11, 5, 15),
    );
    await addEntry(
      id: 'undated-sofka',
      space: 'work',
      context: 'sofka',
      title: 'Undated Sofka task',
      status: EntryStatus.done,
      completedAt: DateTime.utc(2026, 11, 6, 15),
    );

    await tester.pumpWidget(host(const StatsPage()));
    await tester.pumpAndSettle();

    expect(find.text('All activities'), findsOneWidget);
    await tester.tap(find.text('Report filters'));
    await tester.pumpAndSettle();

    expect(find.text('JOBS'), findsOneWidget);
    expect(find.text('PEOPLE'), findsOneWidget);
    expect(find.text('HOME'), findsOneWidget);
    expect(find.text('PROJECTS'), findsOneWidget);
    expect(find.text('Sofka'), findsOneWidget);
    expect(find.text('Pida Pizza'), findsOneWidget);

    await tester.tap(find.text('Sofka'));
    await tester.pump();
    await tester.ensureVisible(find.text('Apply filters'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply filters'));
    await tester.pumpAndSettle();

    expect(find.text('Jobs: Sofka'), findsOneWidget);
    expect(find.text('All activities'), findsNothing);

    await tester.scrollUntilVisible(
      find.text('Undated Sofka task'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Undated Sofka task'), findsOneWidget);
    expect(find.text('Sofka task'), findsOneWidget);
    expect(find.text('Pida task'), findsNothing);
    expect(find.text('Home task'), findsNothing);
    expect(find.text('Person task'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}

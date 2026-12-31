import 'dart:ffi' show DynamicLibrary;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/features/spaces/pages/context_detail_page.dart';
import 'package:sundial/features/spaces/pages/space_overview_page.dart';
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
  final today = LocalDate.parse('2026-11-09');

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    await database.seedDefaults();
    await database.saveContext(
      const PlannerContext(id: 'flat', spaceId: 'home', name: 'Flat', colorValue: 0xFF2F7ED8),
    );
    await database.saveProject(
      const Project(
        id: 'remodel',
        spaceId: 'home',
        contextId: 'flat',
        name: 'Remodelación',
        colorValue: 0xFFE07B39,
      ),
    );
    await database.saveProject(
      const Project(id: 'garden', spaceId: 'home', contextId: 'flat', name: 'Garden', colorValue: 0xFF6E9E3E),
    );
    await database.saveEntry(
      Entry(
        id: 'tiles',
        spaceId: 'home',
        contextId: 'flat',
        projectId: 'remodel',
        title: 'Buy tiles',
        date: today,
        allDay: true,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await database.saveEntry(
      Entry(
        id: 'plants',
        spaceId: 'home',
        contextId: 'flat',
        projectId: 'garden',
        title: 'Water plants',
        date: today,
        allDay: true,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await database.saveEntry(
      Entry(
        id: 'loose',
        spaceId: 'home',
        contextId: 'flat',
        title: 'Fix the door',
        date: today,
        allDay: true,
        createdAt: now,
        updatedAt: now,
      ),
    );
  });

  tearDown(() => database.close());

  Widget host(Widget child) => ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(database),
      deviceTimeZoneProvider.overrideWith(() => DeviceTimeZoneController(initial: 'Europe/Madrid')),
      nowProvider.overrideWithValue(now),
      initialSettingsProvider.overrideWithValue(const AppSettings()),
    ],
    child: MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  );

  testWidgets('context detail project chips filter tasks and hold edits', (tester) async {
    tester.view.physicalSize = const Size(520, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(host(const ContextDetailPage(spaceId: 'home', contextId: 'flat')));
    await tester.pumpAndSettle();

    expect(find.text('Buy tiles'), findsOneWidget);
    expect(find.text('Water plants'), findsOneWidget);
    expect(find.text('Fix the door'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('project-chip-remodel')));
    await tester.pumpAndSettle();
    expect(find.text('Buy tiles'), findsOneWidget);
    expect(find.text('Water plants'), findsNothing);
    expect(find.text('Fix the door'), findsNothing);

    await tester.tap(find.text('Clear filters'));
    await tester.pumpAndSettle();
    expect(find.text('Water plants'), findsOneWidget);

    await tester.longPress(find.byKey(const ValueKey('project-chip-remodel')));
    await tester.pumpAndSettle();
    expect(find.text('Edit project'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('space overview project chips filter open tasks and hold edits', (tester) async {
    tester.view.physicalSize = const Size(520, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(host(const SpaceOverviewPage(spaceId: 'home')));
    await tester.pumpAndSettle();

    expect(find.text('Buy tiles'), findsOneWidget);
    expect(find.text('Water plants'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('project-chip-garden')));
    await tester.pumpAndSettle();
    expect(find.text('Water plants'), findsOneWidget);
    expect(find.text('Buy tiles'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('project-chip-garden')));
    await tester.pumpAndSettle();
    expect(find.text('Buy tiles'), findsOneWidget);

    await tester.longPress(find.byKey(const ValueKey('project-chip-garden')));
    await tester.pumpAndSettle();
    expect(find.text('Edit project'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}

import 'dart:ffi' show DynamicLibrary;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/core/settings_scope.dart';
import 'package:sundial/features/tags/pages/tags_page.dart';
import 'package:sundial/features/tags/widgets/tag_avatar.dart';
import 'package:sundial/features/tags/widgets/tag_filter_sheet.dart';
import 'package:sundial/models/app_settings.dart';
import 'package:sundial/screens/entry_editor.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial/state/providers.dart';
import 'package:sundial/state/settings_controller.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:sqlite3/open.dart';

void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  late AppDatabase database;
  final now = DateTime.utc(2026, 11, 9, 12);
  const rocket = Tag(id: 'rocket-tag', name: 'Launch', colorValue: 0xFF4A6FA5, icon: 'rocket');

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    await database.seedDefaults();
  });

  tearDown(() => database.close());

  Future<void> settleStreams(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  }

  Widget host(Widget child, {AppSettings settings = const AppSettings()}) => ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(database),
      deviceTimeZoneProvider.overrideWith(() => DeviceTimeZoneController(initial: 'Europe/Madrid')),
      nowProvider.overrideWithValue(now),
      initialSettingsProvider.overrideWithValue(settings),
    ],
    child: AppSettingsScope(
      settings: settings,
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: child),
      ),
    ),
  );

  testWidgets('a tag avatar shows its icon on a tinted plate', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: TagAvatar(icon: 'rocket', colorValue: 0xFF4A6FA5)),
        ),
      ),
    );

    expect(find.byIcon(Icons.rocket_launch), findsOneWidget);
    final plate = tester.widget<Container>(
      find.descendant(of: find.byType(TagAvatar), matching: find.byType(Container)),
    );
    expect((plate.decoration! as BoxDecoration).color, const Color(0xFF4A6FA5).withValues(alpha: 0.16));
  });

  testWidgets('the tags manager renders each tag icon', (tester) async {
    await database.saveTag(rocket);

    await tester.pumpWidget(host(const TagsPage()));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.rocket_launch), findsOneWidget);

    await settleStreams(tester);
  });

  testWidgets('the tag filter sheet renders each tag icon', (tester) async {
    await database.saveTag(rocket);

    await tester.pumpWidget(
      host(
        Builder(
          builder: (context) => Center(
            child: TextButton(onPressed: () => showTagFilterSheet(context), child: const Text('open')),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.rocket_launch), findsOneWidget);

    await settleStreams(tester);
  });

  testWidgets('the entry editor tag chips render tag icons', (tester) async {
    await database.saveTag(rocket);
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      host(
        Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () => showEntryEditor(context, spaces: fallbackSpaces),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Launch'));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.rocket_launch), findsOneWidget);

    await settleStreams(tester);
  });
}

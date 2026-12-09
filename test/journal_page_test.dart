import 'dart:ffi' show DynamicLibrary;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/features/journal/pages/journal_page.dart';
import 'package:sundial/models/app_settings.dart';
import 'package:sundial/models/journal_entry.dart';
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
  final now = DateTime.utc(2026, 11, 9, 12);

  setUp(() {
    database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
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
      theme: SundialTheme.light,
      locale: const Locale('en'),
      localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
      supportedLocales: AppLocalizations.supportedLocales,
      home: child,
    ),
  );

  testWidgets('Journal shows today, on this day and saves a quick memory', (tester) async {
    await database.seedDefaults();
    await database.saveJournalEntry(
      JournalEntry(
        id: 'old',
        date: LocalDate.parse('2025-11-09'),
        title: 'Watched a car crash',
        createdAt: now,
        updatedAt: now,
      ),
    );

    await tester.pumpWidget(host(const Scaffold(body: JournalPage())));
    await tester.pumpAndSettle();

    expect(find.text('Memories'), findsOneWidget);
    expect(find.text('ON THIS DAY'), findsOneWidget);
    expect(find.text('Watched a car crash'), findsOneWidget);

    final quick = find.byWidgetPredicate(
      (widget) => widget is TextField && widget.decoration?.hintText == 'What happened today?',
    );
    expect(quick, findsOneWidget);
    await tester.enterText(quick, 'Got promoted');
    await tester.tap(find.byTooltip('Save memory'));
    await tester.pumpAndSettle();

    expect(find.text('Got promoted'), findsOneWidget);
    expect((await database.readJournalEntries()).map((entry) => entry.title), contains('Got promoted'));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('Journal insights counts memories and topics', (tester) async {
    await database.seedDefaults();
    await database.saveTag(const Tag(id: 'shaved', name: 'Shaved', colorValue: 0xFF4A6FA5));
    await database.saveJournalEntry(
      JournalEntry(
        id: 'shave',
        date: LocalDate.parse('2026-11-09'),
        title: 'Shaved my beard',
        amount: 12,
        currency: '€',
        tagIds: const {'shaved'},
        createdAt: now,
        updatedAt: now,
      ),
    );

    await tester.pumpWidget(host(const Scaffold(body: JournalPage())));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Insights'));
    await tester.pumpAndSettle();

    expect(find.text('Active days'), findsOneWidget);
    expect(find.text('Recorded'), findsOneWidget);
    expect(find.textContaining('12.00'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}

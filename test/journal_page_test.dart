import 'dart:convert';
import 'dart:ffi' show DynamicLibrary;
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/features/journal/pages/journal_page.dart';
import 'package:sundial/features/tags/widgets/tag_chip.dart';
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

  Widget host(Widget child, {DateTime Function()? clock}) => ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(database),
      deviceTimeZoneProvider.overrideWith(() => DeviceTimeZoneController(initial: 'Europe/Madrid')),
      if (clock == null) nowProvider.overrideWithValue(now) else nowProvider.overrideWith((ref) => clock()),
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
        text: 'Watched a car crash',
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
    expect((await database.readJournalEntries()).map((entry) => entry.text), contains('Got promoted'));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('Journal tag filter chips expose their selected state', (tester) async {
    await database.seedDefaults();
    await database.saveTag(const Tag(id: 'health', name: 'Health', colorValue: 0xFF4A6FA5));
    await database.saveJournalEntry(
      JournalEntry(
        id: 'shave',
        date: LocalDate.parse('2026-11-09'),
        text: 'Shaved my beard',
        tagIds: const {'health'},
        createdAt: now,
        updatedAt: now,
      ),
    );

    await tester.pumpWidget(host(const Scaffold(body: JournalPage())));
    await tester.pumpAndSettle();

    TagChip chip() => tester.widget<TagChip>(find.widgetWithText(TagChip, 'Health'));
    expect(chip().selected, isFalse);
    expect(find.byIcon(Icons.check_rounded), findsNothing);

    await tester.tap(find.widgetWithText(TagChip, 'Health'));
    await tester.pumpAndSettle();

    expect(chip().selected, isTrue);
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);

    await tester.tap(find.widgetWithText(TagChip, 'Health'));
    await tester.pumpAndSettle();

    expect(chip().selected, isFalse);
    expect(find.byIcon(Icons.check_rounded), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the editor stores one free-form text with selected tag chips', (tester) async {
    await database.seedDefaults();
    await database.saveTag(const Tag(id: 'health', name: 'Health', colorValue: 0xFF4A6FA5));

    await tester.pumpWidget(host(const Scaffold(body: JournalPage())));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Add a memory'));
    await tester.pumpAndSettle();

    final field = find.byType(TextFormField);
    expect(field, findsOneWidget);
    await tester.enterText(field, 'Bought a lamp\n\nTwo warm bulbs');
    await tester.pumpAndSettle();

    final chips = find.byWidgetPredicate((widget) => widget is TagChip && widget.tag.id == 'health');
    expect(chips, findsOneWidget, reason: 'the sheet lists the health tag once');
    await tester.ensureVisible(chips);
    await tester.tap(chips);
    await tester.pumpAndSettle();
    expect(tester.widget<TagChip>(chips).selected, isTrue);

    await tester.ensureVisible(find.text('Save memory'));
    await tester.tap(find.text('Save memory'));
    await tester.pumpAndSettle();

    final saved = (await database.readJournalEntries()).single;
    expect(saved.text, 'Bought a lamp\n\nTwo warm bulbs');
    expect(saved.tagIds, {'health'});
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('Journal insights count memories, topics and photos', (tester) async {
    await database.seedDefaults();
    await database.saveTag(const Tag(id: 'shaved', name: 'Shaved', colorValue: 0xFF4A6FA5));
    await database.saveJournalEntry(
      JournalEntry(
        id: 'shave',
        date: LocalDate.parse('2026-11-09'),
        text: 'Shaved my beard',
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
    expect(find.text('Recorded'), findsNothing);
    expect(find.text('Spending by tag'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('Journal photo strip fits 4 photos in a 360dp tile without overflow', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await database.seedDefaults();
    final temp = Directory.systemTemp.createTempSync('sundial-journal-photos');
    addTearDown(() => temp.deleteSync(recursive: true));
    final png = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
    );
    final paths = <String>[];
    for (var index = 0; index < 4; index++) {
      final file = File('${temp.path}/photo$index.png');
      file.writeAsBytesSync(png);
      paths.add(file.path);
    }
    await database.saveJournalEntry(
      JournalEntry(
        id: 'photos',
        date: LocalDate.parse('2026-11-09'),
        text: 'Four photos',
        imagePaths: paths,
        createdAt: now,
        updatedAt: now,
      ),
    );

    await tester.pumpWidget(host(const Scaffold(body: JournalPage())));
    await tester.runAsync(() async {
      for (var index = 0; index < 5; index++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pump();

    expect(find.text('Four photos'), findsOneWidget);
    final images = tester.widgetList<Image>(find.byType(Image)).toList();
    expect(images, isNotEmpty);
    for (final image in images) {
      expect(image.image, isA<ResizeImage>());
      final resized = image.image as ResizeImage;
      expect(resized.width, isNotNull);
      expect(resized.height, isNotNull);
    }
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('selected journal tag stays visible and can be cleared in a month without it', (tester) async {
    await database.seedDefaults();
    await database.saveTag(const Tag(id: 'health', name: 'Health', colorValue: 0xFF4A6FA5));
    await database.saveJournalEntry(
      JournalEntry(
        id: 'nov',
        date: LocalDate.parse('2026-11-09'),
        text: 'Shaved my beard',
        tagIds: const {'health'},
        createdAt: now,
        updatedAt: now,
      ),
    );
    await database.saveJournalEntry(
      JournalEntry(
        id: 'dec',
        date: LocalDate.parse('2026-12-05'),
        text: 'December note',
        createdAt: now,
        updatedAt: now,
      ),
    );

    await tester.pumpWidget(host(const Scaffold(body: JournalPage())));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(TagChip, 'Health'));
    await tester.pumpAndSettle();
    expect(find.text('Shaved my beard'), findsOneWidget);

    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    expect(find.text('December 2026'), findsOneWidget);

    final chip = find.widgetWithText(TagChip, 'Health');
    expect(chip, findsOneWidget);
    expect(tester.widget<TagChip>(chip).selected, isTrue);
    expect(find.text('December note'), findsNothing);

    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(find.text('December note'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('Journal all-time insights include future-dated memories', (tester) async {
    await database.seedDefaults();
    await database.saveJournalEntry(
      JournalEntry(
        id: 'now',
        date: LocalDate.parse('2026-11-09'),
        text: 'Present memory',
        createdAt: now,
        updatedAt: now,
      ),
    );
    await database.saveJournalEntry(
      JournalEntry(
        id: 'future',
        date: LocalDate.parse('2027-01-02'),
        text: 'Future memory',
        createdAt: now,
        updatedAt: now,
      ),
    );

    await tester.pumpWidget(host(const Scaffold(body: JournalPage())));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Insights'));
    await tester.pumpAndSettle();

    String activeDaysValue() {
      final column = find.ancestor(of: find.text('Active days'), matching: find.byType(Column)).first;
      final texts = tester
          .widgetList<Text>(find.descendant(of: column, matching: find.byType(Text)))
          .map((text) => text.data)
          .toList();
      return texts.first!;
    }

    expect(activeDaysValue(), '1');
    await tester.tap(find.text('All time'));
    await tester.pumpAndSettle();
    expect(activeDaysValue(), '2');
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('Journal timeline follows the today month across midnight rollover', (tester) async {
    await database.seedDefaults();
    // 23:30 on 30 November 2026 in Madrid.
    var clock = DateTime.utc(2026, 11, 30, 22, 30);

    await tester.pumpWidget(host(const Scaffold(body: JournalPage()), clock: () => clock));
    await tester.pumpAndSettle();
    expect(find.text('November 2026'), findsOneWidget);

    // 00:30 on 1 December 2026 in Madrid.
    clock = DateTime.utc(2026, 11, 30, 23, 30);
    ProviderScope.containerOf(
      tester.element(find.byType(JournalPage)),
      listen: false,
    ).invalidate(nowProvider);
    await tester.pumpAndSettle();
    expect(find.text('December 2026'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}

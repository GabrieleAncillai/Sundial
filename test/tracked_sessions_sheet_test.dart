import 'dart:ffi';

import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/features/entries/widgets/task_card.dart';
import 'package:sundial/services/app_database.dart';
import 'package:sundial/state/providers.dart';
import 'package:sundial/theme/app_theme.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:sqlite3/open.dart';

void main() {
  setUpAll(() {
    open.overrideFor(OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
    initializeTimeZones();
  });

  late AppDatabase database;
  final now = DateTime.utc(2026, 11, 9, 12);
  final day = LocalDate.parse('2026-11-09');

  setUp(() async {
    database = AppDatabase(NativeDatabase.memory(), defaultTimeZone: 'Europe/Madrid');
    await database.seedDefaults();
  });

  tearDown(() => database.close());

  Widget host(Widget child) => ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(database),
      deviceTimeZoneProvider.overrideWith(() => DeviceTimeZoneController(initial: 'Europe/Madrid')),
      nowProvider.overrideWithValue(now),
      clockProvider.overrideWithValue(() => now),
    ],
    child: MaterialApp(
      theme: SundialTheme.light,
      locale: const Locale('en'),
      localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  );

  testWidgets('a tracked session is reachable and deletable from the entry card', (tester) async {
    final entry = Entry(
      id: 'clock',
      spaceId: 'work',
      title: 'Run the pump',
      date: day,
      startMinute: 9 * 60,
      timeZone: 'Europe/Madrid',
      createdAt: now,
      updatedAt: now,
    );
    await database.saveEntry(entry);
    await database.startTimeEntry(entryId: 'clock', at: now.subtract(const Duration(hours: 1)));
    await database.stopTimeEntry('clock', at: now);

    await tester.pumpWidget(host(TaskCard(entry: entry)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('01:00:00'), findsOneWidget);

    await tester.tap(find.text('01:00:00'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Tracked sessions'), findsOneWidget);
    expect(find.textContaining('01:00:00'), findsWidgets);

    await tester.tap(find.textContaining('12:00'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Edit session'), findsOneWidget);
    expect(find.text('Starts'), findsOneWidget);
    expect(find.text('Ends'), findsOneWidget);

    await tester.tap(find.text('Delete session'));
    // The delete runs through Drift, which needs the real event loop.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('No tracked sessions yet.'), findsOneWidget);
    final remaining = await tester.runAsync(
      () => database.readTimeEntriesBetween(now.subtract(const Duration(hours: 2)), now),
    );
    expect(remaining, isEmpty);

    // Let the Drift stream subscriptions and their queued timers close before
    // the test binding checks for pending work.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}

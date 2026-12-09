import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/core/i18n/l10n.dart';
import 'package:sundial/features/entries/widgets/task_card.dart';
import 'package:sundial/models/time_entry.dart';
import 'package:sundial/state/providers.dart';
import 'package:sundial/theme/app_theme.dart';
import 'package:sundial_core/sundial_core.dart';

void main() {
  final now = DateTime.utc(2026, 11, 9, 8);
  final day = LocalDate.parse('2026-11-09');

  Entry clockTask() => Entry(
    id: 'clock',
    spaceId: 'work',
    title: 'Run the pump',
    date: day,
    startMinute: 9 * 60,
    timeZone: 'Europe/Madrid',
    createdAt: now,
    updatedAt: now,
  );

  Widget host(Widget child, {required List<TimeEntry> sessions, required DateTime Function() clock}) =>
      ProviderScope(
        overrides: [
          spacesProvider.overrideWith((ref) => Stream.value(fallbackSpaces)),
          contextsProvider.overrideWith((ref, _) => Stream.value(const <PlannerContext>[])),
          projectsProvider.overrideWith((ref, _) => Stream.value(const <Project>[])),
          entryTimeProvider.overrideWith((ref, _) => Stream.value(sessions)),
          entryCompletionsProvider.overrideWith((ref) => Stream.value(const <String, Set<LocalDate>>{})),
          deviceTimeZoneProvider.overrideWith(() => DeviceTimeZoneController(initial: 'Europe/Madrid')),
          nowProvider.overrideWithValue(now),
          clockProvider.overrideWithValue(clock),
        ],
        child: MaterialApp(
          theme: SundialTheme.light,
          locale: const Locale('en'),
          localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: child),
        ),
      );

  Future<void> pumpUntil(WidgetTester tester, Finder finder) async {
    for (var attempt = 0; attempt < 20 && finder.evaluate().isEmpty; attempt++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('a running timer shows seconds and keeps advancing', (tester) async {
    var clockNow = now;
    final sessions = [TimeEntry(id: 'session', entryId: 'clock', startedAt: now, createdAt: now)];

    await tester.pumpWidget(
      host(
        TaskCard(entry: clockTask()),
        sessions: sessions,
        clock: () => clockNow,
      ),
    );
    await tester.pumpWidget(
      host(
        TaskCard(entry: clockTask()),
        sessions: sessions,
        clock: () => clockNow,
      ),
    );
    await pumpUntil(tester, find.text('00:00:00'));
    expect(find.text('00:00:00'), findsOneWidget);

    clockNow = now.add(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('00:00:05'), findsOneWidget);

    clockNow = now.add(const Duration(hours: 1, minutes: 1, seconds: 5));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('01:01:05'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('a paused timer shows its exact seconds and stays still', (tester) async {
    final clockNow = now.add(const Duration(minutes: 30, seconds: 45));
    final endedAt = now.add(const Duration(minutes: 30, seconds: 45));
    final sessions = [
      TimeEntry(id: 'session', entryId: 'clock', startedAt: now, endedAt: endedAt, createdAt: now),
    ];

    await tester.pumpWidget(
      host(
        TaskCard(entry: clockTask()),
        sessions: sessions,
        clock: () => clockNow,
      ),
    );
    await pumpUntil(tester, find.text('00:30:45'));
    expect(find.text('00:30:45'), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    expect(find.text('00:30:45'), findsOneWidget);
  });
}

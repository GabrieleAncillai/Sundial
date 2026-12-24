import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/features/stats/report_builder.dart';
import 'package:sundial/features/stats/report_data.dart' show ReportData;
import 'package:sundial/features/stats/report_filter.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:sundial/models/time_entry.dart';

void main() {
  final now = DateTime.utc(2026, 12, 19, 12);

  Entry entry({
    required String id,
    required String space,
    String? context,
    String? project,
    required String title,
    LocalDate? date,
    EntryStatus status = EntryStatus.open,
    DateTime? completedAt,
  }) => Entry(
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
  );

  EntryOccurrence occ(Entry value, LocalDate date, {bool completed = false}) =>
      EntryOccurrence(date: date, displayDate: date, entry: value, completed: completed);

  ReportData build({
    ReportFilter filter = const ReportFilter(),
    List<EntryOccurrence> occurrences = const [],
    List<Entry> undated = const [],
    List<TimeEntry> timeEntries = const [],
    List<PlannerContext>? contexts,
    List<Project>? projects,
  }) => ReportBuilder.build(
    start: LocalDate(2026, 12, 1),
    end: LocalDate(2026, 12, 31),
    generatedAt: now,
    nowUtc: now,
    viewerTimeZone: 'UTC',
    languageCode: 'en',
    datePattern: 'yyyy-MM-dd',
    title: 'Stats',
    rangeLabel: 'December 2026',
    scopeLabel: 'All activities',
    filter: filter,
    occurrences: occurrences,
    undatedCompleted: undated,
    timeEntries: timeEntries,
    entryById: const {},
    spaces: const [
      Space(id: 'work', name: 'Work', colorValue: 0xFF4A6FA5),
      Space(id: 'home', name: 'Home', colorValue: 0xFF5B7F6B),
      Space(id: 'personal', name: 'Personal', colorValue: 0xFFB07D5C),
    ],
    contexts:
        contexts ??
        const [
          PlannerContext(id: 'sofka', spaceId: 'work', name: 'Sofka', colorValue: 0xFF111111),
          PlannerContext(id: 'bda', spaceId: 'work', name: 'BDA', colorValue: 0xFF222222),
          PlannerContext(id: 'pida', spaceId: 'work', name: 'Pida Pizza', colorValue: 0xFF333333),
          PlannerContext(id: 'oasis', spaceId: 'home', name: 'Oasis 6-III', colorValue: 0xFF444444),
          PlannerContext(id: 'diana', spaceId: 'personal', name: 'Diana', colorValue: 0xFF555555),
        ],
    projects:
        projects ??
        const [
          Project(
            id: 'eos',
            spaceId: 'work',
            contextId: 'sofka',
            name: 'EOS Cloud Bridge',
            colorValue: 0xFF666666,
          ),
          Project(id: 'home-project', spaceId: 'home', name: 'Casa', colorValue: 0xFF777777),
          Project(id: 'personal-project', spaceId: 'personal', name: 'Familia', colorValue: 0xFF888888),
        ],
  );

  group('ReportBuilder', () {
    late Entry sofkaDone;
    late Entry eosDone;
    late Entry pidaDone;
    late Entry homeDone;
    late Entry personalDone;
    late Entry undatedDone;
    late Entry openTask;
    late List<EntryOccurrence> occurrences;
    late List<Entry> undated;
    late List<TimeEntry> sessions;

    setUp(() {
      sofkaDone = entry(
        id: 'sofka-done',
        space: 'work',
        context: 'sofka',
        title: 'Actualizar Aegis',
        date: LocalDate(2026, 12, 2),
        status: EntryStatus.done,
      );
      eosDone = entry(
        id: 'eos-done',
        space: 'work',
        context: 'sofka',
        project: 'eos',
        title: 'EOS-244',
        date: LocalDate(2026, 12, 3),
        status: EntryStatus.done,
      );
      pidaDone = entry(
        id: 'pida-done',
        space: 'work',
        context: 'pida',
        title: 'Pedido de mercancía',
        date: LocalDate(2026, 12, 4),
        status: EntryStatus.done,
      );
      homeDone = entry(
        id: 'home-done',
        space: 'home',
        context: 'oasis',
        title: 'Fumigar la casa',
        date: LocalDate(2026, 12, 5),
        status: EntryStatus.done,
      );
      personalDone = entry(
        id: 'personal-done',
        space: 'personal',
        context: 'diana',
        project: 'personal-project',
        title: 'Felicitaciones',
        date: LocalDate(2026, 12, 6),
        status: EntryStatus.done,
      );
      undatedDone = entry(
        id: 'undated-done',
        space: 'work',
        context: 'sofka',
        title: 'Undated Sofka follow-up',
        status: EntryStatus.done,
        completedAt: DateTime.utc(2026, 12, 10, 21),
      );
      openTask = entry(
        id: 'open',
        space: 'work',
        context: 'sofka',
        title: 'Open follow-up',
        date: LocalDate(2026, 12, 8),
      );
      occurrences = [
        occ(sofkaDone, LocalDate(2026, 12, 2), completed: true),
        occ(eosDone, LocalDate(2026, 12, 3), completed: true),
        occ(pidaDone, LocalDate(2026, 12, 4), completed: true),
        occ(homeDone, LocalDate(2026, 12, 5), completed: true),
        occ(personalDone, LocalDate(2026, 12, 6), completed: true),
        occ(openTask, LocalDate(2026, 12, 8), completed: false),
      ];
      undated = [undatedDone];
      sessions = [
        TimeEntry(
          id: 's1',
          entryId: 'undated-done',
          startedAt: DateTime.utc(2026, 12, 10, 1),
          endedAt: DateTime.utc(2026, 12, 10, 1, 30),
          createdAt: now,
        ),
        TimeEntry(
          id: 's2',
          entryId: 'pida-done',
          startedAt: DateTime.utc(2026, 12, 4, 15),
          endedAt: DateTime.utc(2026, 12, 4, 16),
          createdAt: now,
        ),
      ];
    });

    test('includes undated completions and all activities, not only timed sessions', () {
      final result = build(occurrences: occurrences, undated: undated, timeEntries: sessions);
      expect(result.activities.map((activity) => activity.title), contains('Undated Sofka follow-up'));
      expect(result.completedTasks, 6);
      expect(result.openTasks, 1);
      expect(result.totalTracked, const Duration(hours: 1, minutes: 30));
      expect(result.details, hasLength(2));
      final undatedActivity = result.activities.singleWhere(
        (activity) => activity.title == 'Undated Sofka follow-up',
      );
      expect(undatedActivity.tracked, const Duration(minutes: 30));
      expect(undatedActivity.context, 'Sofka');
    });

    test('filters by spaces while keeping only matching sessions and groups', () {
      final result = build(
        filter: const ReportFilter(spaceIds: {'work'}),
        occurrences: occurrences,
        undated: undated,
        timeEntries: sessions,
      );
      expect(result.activities.map((activity) => activity.title), isNot(contains('Fumigar la casa')));
      expect(result.activities.map((activity) => activity.title), isNot(contains('Felicitaciones')));
      expect(result.activities.map((activity) => activity.title), contains('Pedido de mercancía'));
      expect(result.totalTracked, const Duration(hours: 1, minutes: 30));
      expect(result.details, hasLength(2));
      expect(result.rows.map((row) => row.label), isNot(contains('Home')));
    });

    test('filters to a single job and a single project without leaking other work', () {
      final sofka = build(
        filter: const ReportFilter(contextIds: {'sofka'}),
        occurrences: occurrences,
        undated: undated,
        timeEntries: sessions,
      );
      expect(
        sofka.activities.map((activity) => activity.title),
        containsAll(['Actualizar Aegis', 'EOS-244', 'Undated Sofka follow-up', 'Open follow-up']),
      );
      expect(sofka.activities.map((activity) => activity.title), isNot(contains('Pedido de mercancía')));
      expect(sofka.activities.map((activity) => activity.title), isNot(contains('Fumigar la casa')));
      expect(sofka.totalTracked, const Duration(minutes: 30));
      expect(sofka.details.single.title, 'Undated Sofka follow-up');
      expect(sofka.completedTasks, 3);

      final eos = build(
        filter: const ReportFilter(projectIds: {'eos'}),
        occurrences: occurrences,
        undated: undated,
        timeEntries: sessions,
      );
      expect(eos.activities.map((activity) => activity.title), ['EOS-244']);
      expect(eos.totalTracked, Duration.zero);
      expect(eos.rows.single.label, 'EOS Cloud Bridge');
    });

    test('filters by person and home contexts', () {
      final home = build(
        filter: const ReportFilter(contextIds: {'oasis'}),
        occurrences: occurrences,
        undated: undated,
        timeEntries: sessions,
      );
      expect(home.activities.map((activity) => activity.title), ['Fumigar la casa']);

      final person = build(
        filter: const ReportFilter(contextIds: {'diana'}),
        occurrences: occurrences,
        undated: undated,
        timeEntries: sessions,
      );
      expect(person.activities.map((activity) => activity.title), ['Felicitaciones']);
      expect(person.totalTracked, Duration.zero);
    });

    test('combines space, context and project filters with AND semantics', () {
      final none = build(
        filter: const ReportFilter(spaceIds: {'home'}, contextIds: {'sofka'}),
        occurrences: occurrences,
        undated: undated,
        timeEntries: sessions,
      );
      expect(none.activities, isEmpty);
      expect(none.totalTracked, Duration.zero);
      expect(none.rows, isEmpty);
    });

    test('matches projects through their parent context when an entry has no context id', () {
      final projectEntry = entry(
        id: 'project-only',
        space: 'work',
        project: 'eos',
        title: 'Project only',
        date: LocalDate(2026, 12, 9),
        status: EntryStatus.done,
      );
      final result = build(
        filter: const ReportFilter(contextIds: {'sofka'}),
        occurrences: [occ(projectEntry, LocalDate(2026, 12, 9), completed: true)],
      );
      expect(result.activities.map((activity) => activity.title), ['Project only']);
      expect(result.activities.single.context, 'Sofka');
      expect(result.activities.single.project, 'EOS Cloud Bridge');
    });

    test('keeps same-name contexts and projects as separate report rows', () {
      const contexts = [
        PlannerContext(id: 'office-a', spaceId: 'work', name: 'Office', colorValue: 0xFF101010),
        PlannerContext(id: 'office-b', spaceId: 'work', name: 'Office', colorValue: 0xFF202020),
      ];
      const projects = [
        Project(
          id: 'launch-a',
          spaceId: 'work',
          contextId: 'office-a',
          name: 'Launch',
          colorValue: 0xFF303030,
        ),
        Project(
          id: 'launch-b',
          spaceId: 'work',
          contextId: 'office-b',
          name: 'Launch',
          colorValue: 0xFF404040,
        ),
      ];
      final firstContext = entry(
        id: 'ctx-a',
        space: 'work',
        context: 'office-a',
        title: 'Office A task',
        date: LocalDate(2026, 12, 2),
        status: EntryStatus.done,
      );
      final secondContext = entry(
        id: 'ctx-b',
        space: 'work',
        context: 'office-b',
        title: 'Office B task',
        date: LocalDate(2026, 12, 3),
        status: EntryStatus.done,
      );
      final firstProject = entry(
        id: 'proj-a',
        space: 'work',
        context: 'office-a',
        project: 'launch-a',
        title: 'Launch A task',
        date: LocalDate(2026, 12, 4),
        status: EntryStatus.done,
      );
      final secondProject = entry(
        id: 'proj-b',
        space: 'work',
        context: 'office-b',
        project: 'launch-b',
        title: 'Launch B task',
        date: LocalDate(2026, 12, 5),
        status: EntryStatus.done,
      );

      final contextResult = build(
        contexts: contexts,
        projects: projects,
        occurrences: [
          occ(firstContext, LocalDate(2026, 12, 2), completed: true),
          occ(secondContext, LocalDate(2026, 12, 3), completed: true),
        ],
      );
      final contextRows = contextResult.rows.where((row) => row.label == 'Office').toList();
      expect(contextRows, hasLength(2));
      expect(contextRows.map((row) => row.contextId).toSet(), {'office-a', 'office-b'});
      expect(contextRows.every((row) => row.completed == 1), isTrue);

      final projectResult = build(
        contexts: contexts,
        projects: projects,
        occurrences: [
          occ(firstProject, LocalDate(2026, 12, 4), completed: true),
          occ(secondProject, LocalDate(2026, 12, 5), completed: true),
        ],
      );
      final projectRows = projectResult.rows.where((row) => row.label == 'Launch').toList();
      expect(projectRows, hasLength(2));
      expect(projectRows.map((row) => row.projectId).toSet(), {'launch-a', 'launch-b'});
      expect(projectRows.every((row) => row.completed == 1), isTrue);
    });
  });
}

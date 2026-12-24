import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:sundial_core/sundial_core.dart';

import '../../../core/i18n/date_labels.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/icons/aero_glyph.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../features/export/export_files.dart';
import '../../../models/app_settings.dart';
import '../../../models/time_entry.dart';
import '../../../state/providers.dart';
import '../../../state/settings_controller.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_radii.dart';
import '../../../theme/app_typography.dart';
import '../../../theme/sundial_style.dart';
import '../report_builder.dart';
import '../report_data.dart';
import '../report_filter.dart';
import '../report_writer.dart';
import '../widgets/report_filter_sheet.dart';

export '../report_builder.dart' show uniqueTaskOccurrences;

enum _StatsRange { week, month, quarter, year }

class StatsPage extends ConsumerStatefulWidget {
  const StatsPage({super.key, this.standalone = false});

  /// Opened from Settings as a pushed page instead of a shell tab.
  final bool standalone;

  @override
  ConsumerState<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends ConsumerState<StatsPage> {
  _StatsRange _range = _StatsRange.month;
  LocalDate? _anchor;
  ReportFilter _filter = const ReportFilter();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.mc;
    final timeZone = ref.watch(deviceTimeZoneProvider);
    final now = ref.watch(nowProvider);
    final nowUtc = now.toUtc();
    final today = localDateAt(now, timeZone);
    final settings = ref.watch(settingsProvider);
    final tagFilter = ref.watch(tagFilterProvider);
    final knownTags = ref.watch(tagsProvider).value;
    final activeTagFilter = knownTags == null
        ? tagFilter
        : tagFilter.intersection({for (final tag in knownTags) tag.id});
    final (start, end) = _bounds(today, settings.weekStart);
    final entriesState = ref.watch(entriesProvider((start: start, end: end)));
    final openState = ref.watch(openEntriesProvider(today));
    final spaces = ref.watch(spacesProvider).value ?? fallbackSpaces;
    final contexts = ref.watch(contextsProvider(null)).value ?? const <PlannerContext>[];
    final projects = ref.watch(projectsProvider(null)).value ?? const <Project>[];
    final habits = ref.watch(habitsProvider('personal')).value ?? const <Habit>[];
    final completions = ref.watch(habitCompletionsProvider).value ?? const <String, HabitCompletions>{};
    final timeEntries =
        ref
            .watch(
              timeEntriesRangeProvider((
                start: instantAt(start, 0, timeZone),
                end: instantAt(end.addDays(1), 0, timeZone),
              )),
            )
            .value ??
        const <TimeEntry>[];
    final trackedEntries =
        ref
            .watch(
              trackedEntriesProvider((
                start: instantAt(start, 0, timeZone),
                end: instantAt(end.addDays(1), 0, timeZone),
              )),
            )
            .value ??
        const <String, Entry>{};
    final undatedCompleted =
        ref.watch(undatedCompletedRangeProvider((start: start, end: end))).value ?? const <Entry>[];
    final projectsById = {for (final project in projects) project.id: project};

    bool allowed(Entry entry) {
      if (settings.hideWorkSpace && entry.spaceId == 'work') return false;
      if (activeTagFilter.isNotEmpty && !entry.tagIds.any(activeTagFilter.contains)) return false;
      return _filter.matchesEntry(entry, projectsById);
    }

    final visibleOccurrences = uniqueTaskOccurrences(
      (entriesState.value ?? const <EntryOccurrence>[]).where((occurrence) {
        if (occurrence.displayDate.isBefore(start) || occurrence.displayDate.isAfter(end)) return false;
        return allowed(occurrence.entry);
      }),
    );
    final visibleUndated = undatedCompleted.where((entry) {
      if (!allowed(entry)) return false;
      final completedAt = entry.completedAt;
      if (completedAt == null) return false;
      final completedDate = localDateAt(completedAt, timeZone);
      return !completedDate.isBefore(start) && !completedDate.isAfter(end);
    }).toList();
    final allEntries = <String, Entry>{
      for (final occurrence in visibleOccurrences) occurrence.entry.id: occurrence.entry,
      ...trackedEntries,
      for (final entry in visibleUndated) entry.id: entry,
    };
    final filteredTimeEntries = timeEntries.where((session) {
      final entry = allEntries[session.entryId] ?? trackedEntries[session.entryId];
      return entry != null && allowed(entry);
    }).toList();
    final tracked = filteredTimeEntries.fold(Duration.zero, (sum, entry) => sum + entry.durationAt(nowUtc));
    final overdue = (openState.value ?? const <Entry>[]).where((entry) {
      if (entry.status != EntryStatus.open || !allowed(entry)) return false;
      final dueDay = entry.dueDayFor();
      if (dueDay != null && dueDay.isBefore(today)) return true;
      final due = entry.endAt;
      return entry.isDeadline && due != null && due.isBefore(nowUtc);
    }).length;

    final shifts = ref.watch(shiftsProvider((start: start, end: end))).value ?? const <ShiftOccurrence>[];
    // An overnight shift is emitted once per day it covers so every timeline
    // can draw its tail. Sum its duration once, not once per display copy.
    final countedShifts = <String>{};
    var shiftTime = Duration.zero;
    for (final shift in shifts) {
      if (settings.hideWorkSpace && shift.pattern.spaceId == 'work') continue;
      if (activeTagFilter.isNotEmpty && !shift.pattern.tagIds.any(activeTagFilter.contains)) continue;
      if (!_filter.matchesShift(shift.pattern)) continue;
      final key = '${shift.pattern.id}|${shift.date.key}|${shift.slotKey}';
      if (countedShifts.add(key)) shiftTime += shift.endAt.difference(shift.startAt);
    }

    final locale = Localizations.localeOf(context).toLanguageTag();
    final scopeLabel = _describeScope(l10n, spaces, contexts, projects);
    final reportData = ReportBuilder.build(
      start: start,
      end: end,
      generatedAt: localDateTimeAt(nowUtc, timeZone),
      nowUtc: nowUtc,
      viewerTimeZone: timeZone,
      languageCode: locale,
      datePattern: _datePattern(settings),
      title: l10n.exportReport,
      rangeLabel: _rangeLabel(context, start, end),
      scopeLabel: scopeLabel,
      filter: _filter,
      occurrences: visibleOccurrences,
      undatedCompleted: visibleUndated,
      timeEntries: filteredTimeEntries,
      entryById: trackedEntries,
      spaces: spaces,
      contexts: contexts,
      projects: projects,
      hideWorkSpace: settings.hideWorkSpace,
    );

    final completed = reportData.completedTasks;
    final total = reportData.activities.length;
    final dailyValues = _dailyValues(start, end, reportData.activities);
    final visibleHabits = habits
        .where((habit) => !(settings.hideWorkSpace && habit.spaceId == 'work') && _filter.matchesHabit(habit))
        .toList();
    final visibleSpaces = spaces.where((space) {
      if (_filter.spaceIds.isNotEmpty && !_filter.spaceIds.contains(space.id)) return false;
      if (_filter.isEmpty) return true;
      final time = _trackedForSpace(filteredTimeEntries, allEntries, space.id, nowUtc);
      final completedForSpace =
          visibleOccurrences.where((item) => item.completed && item.entry.spaceId == space.id).length +
          visibleUndated.where((entry) => entry.spaceId == space.id).length;
      return time > Duration.zero || completedForSpace > 0;
    }).toList();
    final visibleProjectRows = <({Project project, Duration tracked, int completed})>[];
    for (final project in projects) {
      if (_filter.projectIds.isNotEmpty && !_filter.projectIds.contains(project.id)) continue;
      final projectTracked = _trackedForProject(filteredTimeEntries, allEntries, project.id, nowUtc);
      final projectCompleted =
          visibleOccurrences.where((item) => item.completed && item.entry.projectId == project.id).length +
          visibleUndated.where((entry) => entry.projectId == project.id).length;
      if (projectTracked > Duration.zero || projectCompleted > 0) {
        visibleProjectRows.add((project: project, tracked: projectTracked, completed: projectCompleted));
      }
    }

    final rangeSelector = SundialSegmented<_StatsRange>(
      segments: [
        SundialSegment(value: _StatsRange.week, label: l10n.rangeWeek),
        SundialSegment(value: _StatsRange.month, label: l10n.rangeMonth),
        SundialSegment(value: _StatsRange.quarter, label: l10n.rangeQuarter),
        SundialSegment(value: _StatsRange.year, label: l10n.rangeYear),
      ],
      selected: _range,
      onChanged: (value) => setState(() {
        _range = value;
        _anchor = null;
      }),
      compact: true,
    );
    final exportButton = _ExportButton(onSelected: (value) => _export(value, reportData));

    final list = ListView(
      padding: widget.standalone
          ? const EdgeInsets.fromLTRB(20, 6, 20, 28)
          : EdgeInsets.fromLTRB(
              20,
              14 + MediaQuery.paddingOf(context).top,
              20,
              28 + MediaQuery.paddingOf(context).bottom,
            ),
      children: [
        if (!widget.standalone)
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SectionLabel(l10n.stats, color: c.accent),
                    Text(l10n.overview, style: SundialType.headline(26, color: c.text)),
                  ],
                ),
              ),
              exportButton,
            ],
          ),
        if (!widget.standalone) const SizedBox(height: 12),
        rangeSelector,
        const SizedBox(height: 6),
        Row(
          children: [
            IconButton(
              tooltip: l10n.previousPeriod,
              onPressed: () => _shiftPeriod(-1, today, settings),
              icon: const Icon(Icons.chevron_left),
              color: c.textSecondary,
              visualDensity: VisualDensity.compact,
            ),
            Expanded(
              child: Text(
                _rangeLabel(context, start, end),
                maxLines: 2,
                textAlign: TextAlign.center,
                style: SundialType.body(11.5, color: c.textTertiary),
              ),
            ),
            if (_anchor != null)
              TextButton(
                onPressed: () => setState(() => _anchor = null),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(l10n.today),
              )
            else
              const SizedBox(width: 8),
            IconButton(
              tooltip: l10n.nextPeriod,
              onPressed: () => _shiftPeriod(1, today, settings),
              icon: const Icon(Icons.chevron_right),
              color: c.textSecondary,
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
        const SizedBox(height: 10),
        _FilterBar(label: scopeLabel, activeCount: _filter.activeCount, onTap: _openFilters),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = (constraints.maxWidth - 10) / 2;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                SizedBox(
                  width: width,
                  child: _StatCard(
                    icon: Icons.task_alt,
                    label: l10n.tasksCompleted,
                    value: '$completed',
                    accent: c.success,
                  ),
                ),
                SizedBox(
                  width: width,
                  child: _StatCard(
                    icon: Icons.donut_large,
                    label: l10n.completionRate,
                    value: total == 0 ? '—' : '${(completed / total * 100).round()}%',
                    accent: c.accent,
                  ),
                ),
                SizedBox(
                  width: width,
                  child: _StatCard(
                    icon: Icons.timer_outlined,
                    label: l10n.totalTracked,
                    value: _duration(tracked),
                    accent: c.info,
                  ),
                ),
                SizedBox(
                  width: width,
                  child: _StatCard(
                    icon: Icons.flag_outlined,
                    label: l10n.overdueDeadlines,
                    value: '$overdue',
                    accent: overdue > 0 ? c.warning : c.textSecondary,
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 18),
        SoftCard(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.work_history_outlined, size: 19, color: c.accent),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      l10n.shiftHours,
                      style: SundialType.body(13.5, weight: FontWeight.w700, color: c.text),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(_duration(shiftTime), style: SundialType.title(15, color: c.text)),
                ],
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.only(left: 31),
                child: Text(l10n.shiftHoursHint, style: SundialType.body(10.5, color: c.textSecondary)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SoftCard(
          padding: const EdgeInsets.fromLTRB(14, 13, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionLabel(l10n.byDay),
              const SizedBox(height: 10),
              if (dailyValues.every((value) => value == 0))
                Text(l10n.noDataInRange, style: SundialType.body(12.5, color: c.textTertiary))
              else
                _BarChart(values: dailyValues),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SoftCard(
          padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionLabel(l10n.bySpace),
              const SizedBox(height: 8),
              if (visibleSpaces.isEmpty)
                Text(l10n.noActivitiesInRange, style: SundialType.body(12, color: c.textTertiary))
              else
                for (final space in visibleSpaces)
                  _BreakdownRow(
                    label: space.name,
                    color: Color(space.colorValue),
                    tracked: _trackedForSpace(filteredTimeEntries, allEntries, space.id, nowUtc),
                    completed:
                        visibleOccurrences
                            .where((item) => item.completed && item.entry.spaceId == space.id)
                            .length +
                        visibleUndated.where((entry) => entry.spaceId == space.id).length,
                    totalTracked: tracked,
                  ),
            ],
          ),
        ),
        if (projects.isNotEmpty) ...[
          const SizedBox(height: 14),
          SoftCard(
            padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionLabel(l10n.byProject),
                const SizedBox(height: 8),
                if (visibleProjectRows.isEmpty)
                  Text(l10n.noTrackedTime, style: SundialType.body(12, color: c.textTertiary))
                else
                  for (final row in visibleProjectRows)
                    _BreakdownRow(
                      label: row.project.name,
                      color: Color(row.project.colorValue),
                      tracked: row.tracked,
                      completed: row.completed,
                      totalTracked: tracked,
                    ),
              ],
            ),
          ),
        ],
        if (reportData.rows.isNotEmpty) ...[
          const SizedBox(height: 14),
          SoftCard(
            padding: const EdgeInsets.fromLTRB(14, 13, 14, 5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionLabel(l10n.byGroup),
                const SizedBox(height: 8),
                SundialPagedList<ReportRow>(
                  items: reportData.rows,
                  initialVisible: 8,
                  itemBuilder: (context, row, _) => _BreakdownRow(
                    label: row.label,
                    color: _rowColor(row, c.accent, spaces, contexts, projects),
                    tracked: row.tracked,
                    completed: row.completed,
                    totalTracked: tracked,
                  ),
                ),
              ],
            ),
          ),
        ],
        if (reportData.activities.isNotEmpty) ...[
          const SizedBox(height: 14),
          SoftCard(
            padding: const EdgeInsets.fromLTRB(14, 13, 14, 5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionLabel('${l10n.activities} · ${reportData.activities.length}'),
                const SizedBox(height: 4),
                SundialPagedList<ReportActivity>(
                  items: List<ReportActivity>.of(reportData.activities)
                    ..sort((a, b) {
                      final byDate = b.date.compareTo(a.date);
                      if (byDate != 0) return byDate;
                      return b.title.toLowerCase().compareTo(a.title.toLowerCase());
                    }),
                  initialVisible: 12,
                  itemBuilder: (context, activity, _) => _ActivityRow(activity: activity),
                ),
              ],
            ),
          ),
        ],
        if (visibleHabits.isNotEmpty) ...[
          const SizedBox(height: 14),
          SoftCard(
            padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionLabel(l10n.habitConsistency),
                const SizedBox(height: 10),
                for (final habit in visibleHabits)
                  _HabitRow(
                    habit: habit,
                    completions: completions[habit.id] ?? const <LocalDate, int>{},
                    start: start,
                    end: end,
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        if (tracked == Duration.zero)
          Text(l10n.noTrackedTime, style: SundialType.body(10.5, color: c.textTertiary)),
      ],
    );

    final refresh = RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(entriesProvider((start: start, end: end)));
        ref.invalidate(openEntriesProvider(today));
        ref.invalidate(habitCompletionsProvider);
        ref.invalidate(undatedCompletedRangeProvider((start: start, end: end)));
        ref.invalidate(
          timeEntriesRangeProvider((
            start: instantAt(start, 0, timeZone),
            end: instantAt(end.addDays(1), 0, timeZone),
          )),
        );
      },
      child: list,
    );

    if (widget.standalone) {
      return SundialPage(
        title: l10n.stats,
        subtitle: l10n.statsOpenSubtitle,
        actions: [exportButton],
        padding: EdgeInsets.zero,
        child: refresh,
      );
    }
    return refresh;
  }

  Color _rowColor(
    ReportRow row,
    Color fallback,
    List<Space> spaces,
    List<PlannerContext> contexts,
    List<Project> projects,
  ) {
    if (row.projectId != null) {
      for (final project in projects) {
        if (project.id == row.projectId) return Color(project.colorValue);
      }
    }
    if (row.contextId != null) {
      for (final context in contexts) {
        if (context.id == row.contextId) return Color(context.colorValue);
      }
    }
    if (row.spaceId != null) {
      for (final space in spaces) {
        if (space.id == row.spaceId) return Color(space.colorValue);
      }
    }
    return fallback;
  }

  String _datePattern(AppSettings settings) => switch (settings.dateFormat) {
    SundialDateFormat.dmy => 'dd/MM/yyyy',
    SundialDateFormat.mdy => 'MM/dd/yyyy',
    SundialDateFormat.ymd => 'yyyy/MM/dd',
    SundialDateFormat.system => 'dd MMM yyyy',
  };

  String _rangeLabel(BuildContext context, LocalDate start, LocalDate end) {
    return '${formatFullDate(context, start.toDateTime())} – '
        '${formatFullDate(context, end.toDateTime())}';
  }

  String _describeScope(
    AppLocalizations l10n,
    List<Space> spaces,
    List<PlannerContext> contexts,
    List<Project> projects,
  ) {
    if (_filter.isEmpty) return l10n.allActivities;
    final parts = <String>[];
    if (_filter.spaceIds.isNotEmpty) {
      final names = [
        for (final space in spaces)
          if (_filter.spaceIds.contains(space.id)) space.name,
      ];
      if (names.isNotEmpty) parts.add('${l10n.filterSpaces}: ${names.join(', ')}');
    }
    final selectedContexts = [
      for (final context in contexts)
        if (_filter.contextIds.contains(context.id)) context,
    ];
    if (selectedContexts.isNotEmpty) {
      final jobs = [
        for (final context in selectedContexts)
          if (context.spaceId == 'work') context.name,
      ];
      final people = [
        for (final context in selectedContexts)
          if (context.spaceId == 'personal') context.name,
      ];
      final homes = [
        for (final context in selectedContexts)
          if (context.spaceId == 'home') context.name,
      ];
      if (jobs.isNotEmpty) parts.add('${l10n.filterJobs}: ${jobs.join(', ')}');
      if (people.isNotEmpty) parts.add('${l10n.filterPeople}: ${people.join(', ')}');
      if (homes.isNotEmpty) parts.add('${l10n.filterHome}: ${homes.join(', ')}');
    }
    if (_filter.projectIds.isNotEmpty) {
      final names = [
        for (final project in projects)
          if (_filter.projectIds.contains(project.id)) project.name,
      ];
      if (names.isNotEmpty) parts.add('${l10n.filterProjects}: ${names.join(', ')}');
    }
    return parts.isEmpty ? l10n.allActivities : parts.join(' · ');
  }

  (LocalDate, LocalDate) _boundsFor(LocalDate base, int weekStart) {
    return switch (_range) {
      _StatsRange.week => () {
        final start = base.startOfWeek(weekStart);
        return (start, start.addDays(6));
      }(),
      _StatsRange.month => (LocalDate(base.year, base.month, 1), _lastDayOfMonth(base.year, base.month)),
      _StatsRange.quarter => () {
        final startMonth = ((base.month - 1) ~/ 3) * 3 + 1;
        return (LocalDate(base.year, startMonth, 1), _lastDayOfMonth(base.year, startMonth + 2));
      }(),
      _StatsRange.year => (LocalDate(base.year, 1, 1), LocalDate(base.year, 12, 31)),
    };
  }

  (LocalDate, LocalDate) _bounds(LocalDate today, int weekStart) => _boundsFor(_anchor ?? today, weekStart);

  void _shiftPeriod(int direction, LocalDate today, AppSettings settings) {
    final (baseStart, _) = _bounds(today, settings.weekStart);
    final next = switch (_range) {
      _StatsRange.week => baseStart.addDays(7 * direction),
      _StatsRange.month => baseStart.addMonths(direction),
      _StatsRange.quarter => baseStart.addMonths(3 * direction),
      _StatsRange.year => LocalDate(baseStart.year + direction, 1, 1),
    };
    setState(() => _anchor = next);
  }

  LocalDate _lastDayOfMonth(int year, int month) {
    final next = month == 12 ? LocalDate(year + 1, 1, 1) : LocalDate(year, month + 1, 1);
    return next.addDays(-1);
  }

  List<double> _dailyValues(LocalDate start, LocalDate end, List<ReportActivity> activities) {
    final days = end.differenceInDays(start) + 1;
    final bucketDays = days <= 62 ? 1 : 7;
    final count = (days / bucketDays).ceil();
    final values = List<double>.filled(count, 0);
    for (final activity in activities) {
      if (!activity.completed) continue;
      final date = LocalDate.fromDateTime(activity.date);
      final index = date.differenceInDays(start) ~/ bucketDays;
      if (index >= 0 && index < values.length) values[index] += 1;
    }
    return values;
  }

  Duration _trackedForSpace(
    List<TimeEntry> entries,
    Map<String, Entry> byId,
    String spaceId,
    DateTime nowUtc,
  ) {
    return entries.fold(Duration.zero, (sum, item) {
      if (byId[item.entryId]?.spaceId != spaceId) return sum;
      return sum + item.durationAt(nowUtc);
    });
  }

  Duration _trackedForProject(
    List<TimeEntry> entries,
    Map<String, Entry> byId,
    String projectId,
    DateTime nowUtc,
  ) {
    return entries.fold(Duration.zero, (sum, item) {
      if (byId[item.entryId]?.projectId != projectId) return sum;
      return sum + item.durationAt(nowUtc);
    });
  }

  Future<void> _openFilters() async {
    final result = await showReportFilterSheet(
      context,
      filter: _filter,
      spaces: ref.read(spacesProvider).value ?? fallbackSpaces,
      contexts: ref.read(contextsProvider(null)).value ?? const <PlannerContext>[],
      projects: ref.read(projectsProvider(null)).value ?? const <Project>[],
    );
    if (result == null || !mounted) return;
    setState(() => _filter = result);
  }

  Future<void> _export(String value, ReportData data) async {
    final l10n = context.l10n;
    try {
      String? savedPath;
      if (value == 'summary') {
        final bytes = await ReportWriter.summaryPdf(data);
        savedPath = await savePdfFile(
          bytes,
          dialogTitle: l10n.exportSummaryReport,
          fileName: _fileName('summary'),
        );
      } else if (value == 'detailed') {
        final bytes = await ReportWriter.detailedPdf(data);
        savedPath = await savePdfFile(
          bytes,
          dialogTitle: l10n.exportDetailedReport,
          fileName: _fileName('detailed'),
        );
      } else if (value == 'summaryCsv') {
        savedPath = await saveCsvFile(
          ReportWriter.summaryCsv(data),
          dialogTitle: l10n.exportSummaryCsv,
          fileName: _fileName('summary').replaceAll('.pdf', '.csv'),
        );
      } else {
        savedPath = await saveCsvFile(
          ReportWriter.csv(data),
          dialogTitle: l10n.exportDetailedCsv,
          fileName: _fileName('detailed').replaceAll('.pdf', '.csv'),
        );
      }
      if (!mounted || savedPath == null) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.reportExported)));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.reportFailed('$error'))));
    }
  }

  String _fileName(String kind) {
    final now = DateTime.now();
    return 'sundial-$kind-${now.year}${now.month.toString().padLeft(2, '0')}'
        '${now.day.toString().padLeft(2, '0')}.pdf';
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({required this.label, required this.activeCount, required this.onTap});

  final String label;
  final int activeCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.mc;
    return Pressable(
      onTap: onTap,
      semanticButton: true,
      child: SoftCard(
        padding: const EdgeInsets.fromLTRB(13, 10, 10, 10),
        child: Row(
          children: [
            Icon(Icons.tune, size: 19, color: c.accent),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.reportFilters,
                    style: SundialType.body(13, weight: FontWeight.w700, color: c.text),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: SundialType.body(11, color: c.textSecondary),
                  ),
                ],
              ),
            ),
            if (activeCount > 0) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: c.accentSoft,
                  borderRadius: BorderRadius.circular(SundialRadii.pill),
                ),
                child: Text(l10n.selectedCount(activeCount), style: SundialType.label(10, color: c.accent)),
              ),
            ],
            const SizedBox(width: 4),
            Icon(Icons.chevron_right, size: 19, color: c.textTertiary),
          ],
        ),
      ),
    );
  }
}

class _ExportButton extends StatelessWidget {
  const _ExportButton({required this.onSelected});

  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SundialMenuButton<String>(
      tooltip: l10n.exportReport,
      icon: Icons.ios_share_outlined,
      iconColor: context.mc.text,
      onSelected: onSelected,
      actions: [
        SundialMenuAction(value: 'summary', label: l10n.exportSummaryReport, icon: Icons.summarize_outlined),
        SundialMenuAction(
          value: 'detailed',
          label: l10n.exportDetailedReport,
          icon: Icons.format_list_bulleted_rounded,
        ),
        SundialMenuAction(
          value: 'summaryCsv',
          label: l10n.exportSummaryCsv,
          icon: Icons.table_view_outlined,
          dividerBefore: true,
        ),
        SundialMenuAction(
          value: 'detailedCsv',
          label: l10n.exportDetailedCsv,
          icon: Icons.table_view_outlined,
        ),
      ],
    );
  }
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({required this.activity});

  final ReportActivity activity;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final l10n = context.l10n;
    final meta = [
      formatFullDate(context, activity.date),
      activity.space,
      if (activity.context != null) activity.context!,
      if (activity.project != null) activity.project!,
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(
              activity.completed ? Icons.check_circle : Icons.radio_button_unchecked,
              size: 18,
              color: activity.completed ? c.success : c.textTertiary,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  activity.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: SundialType.body(12.5, weight: FontWeight.w700, color: c.text),
                ),
                const SizedBox(height: 1),
                Text(
                  '$meta · ${activity.completed ? l10n.completed : l10n.openLabel}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: SundialType.body(10.5, color: c.textTertiary),
                ),
              ],
            ),
          ),
          if (activity.tracked > Duration.zero) ...[
            const SizedBox(width: 8),
            Text(_duration(activity.tracked), style: SundialType.label(10.5, color: c.textSecondary)),
          ],
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.icon, required this.label, required this.value, required this.accent});

  final IconData icon;
  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final style = context.style;
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AeroGlyph(icon: icon, size: 19, color: accent),
        const SizedBox(height: 9),
        Text(value, style: SundialType.headline(23, color: c.text)),
        const SizedBox(height: 1),
        Text(label, maxLines: 2, style: SundialType.body(11, color: c.textSecondary)),
      ],
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(13, 12, 13, 12),
      decoration: BoxDecoration(
        color: style.hasSurfaceGradient ? null : c.surface,
        gradient: style.hasSurfaceGradient ? style.surfaceGradient : null,
        borderRadius: BorderRadius.circular(SundialRadii.lg),
        border: Border.all(color: style.hasSurfaceGradient ? style.rim : c.border),
        boxShadow: style.hasSurfaceGradient ? style.cardShadows : null,
      ),
      foregroundDecoration: style.hasSurfaceGradient && style.gloss
          ? BoxDecoration(borderRadius: BorderRadius.circular(SundialRadii.lg), gradient: style.glossGradient)
          : null,
      child: content,
    );
  }
}

class _BarChart extends StatelessWidget {
  const _BarChart({required this.values});

  final List<double> values;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final top = values.isEmpty ? 1.0 : math.max(1.0, values.reduce(math.max));
    final emptyBar = c.surfaceHigh;
    return Column(
      children: [
        SizedBox(
          height: 84,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var index = 0; index < values.length; index++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 1.4),
                    child: Container(
                      height: math.max(3, values[index] / top * 80),
                      decoration: BoxDecoration(
                        color: values[index] == 0 ? emptyBar : c.accent,
                        borderRadius: BorderRadius.circular(SundialRadii.marker),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 5),
        Row(
          children: [
            Text('1', style: SundialType.label(9, color: c.textTertiary)),
            const Spacer(),
            Text('${values.length}', style: SundialType.label(9, color: c.textTertiary)),
          ],
        ),
      ],
    );
  }
}

class _BreakdownRow extends StatelessWidget {
  const _BreakdownRow({
    required this.label,
    required this.color,
    required this.tracked,
    required this.completed,
    required this.totalTracked,
  });

  final String label;
  final Color color;
  final Duration tracked;
  final int completed;
  final Duration totalTracked;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final ratio = totalTracked.inSeconds == 0 ? 0.0 : tracked.inSeconds / totalTracked.inSeconds;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: SundialType.body(12.5, weight: FontWeight.w700, color: c.text),
                ),
              ),
              Text(
                '${_duration(tracked)} · ${context.l10n.completed} $completed',
                style: SundialType.label(10, color: c.textTertiary),
              ),
            ],
          ),
          const SizedBox(height: 4),
          SundialProgressBar(value: ratio.clamp(0, 1), height: 4, color: color),
        ],
      ),
    );
  }
}

class _HabitRow extends StatelessWidget {
  const _HabitRow({required this.habit, required this.completions, required this.start, required this.end});

  final Habit habit;
  final HabitCompletions completions;
  final LocalDate start;
  final LocalDate end;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final done = completions.entries
        .where((entry) => entry.key.isOnOrAfter(start) && entry.key.isOnOrBefore(end))
        .fold<int>(0, (sum, entry) => sum + entry.value);
    final target = math.max(1.0, habit.targetForRange(start, end));
    final ratio = (done / target).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: Color(habit.colorValue), shape: BoxShape.circle),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              habit.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: SundialType.body(12.5, color: c.text),
            ),
          ),
          SizedBox(
            width: 100,
            child: SundialProgressBar(value: ratio, height: 5, color: Color(habit.colorValue)),
          ),
          const SizedBox(width: 8),
          Text('${(ratio * 100).round()}%', style: SundialType.label(10, color: c.textTertiary)),
        ],
      ),
    );
  }
}

String _duration(Duration value) {
  final minutes = value.inMinutes;
  final hours = minutes ~/ 60;
  return '$hours:${(minutes % 60).toString().padLeft(2, '0')}';
}

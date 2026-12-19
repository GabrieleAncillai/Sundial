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
import '../../liquid_feature_recipes.dart';
import '../report_data.dart';
import '../report_writer.dart';

enum _StatsRange { week, month, quarter, year }

/// One row per task occurrence, collapsing the per-day copies the calendar
/// uses to draw multi-day spans.
@visibleForTesting
List<EntryOccurrence> uniqueTaskOccurrences(Iterable<EntryOccurrence> occurrences) {
  final byKey = <String, EntryOccurrence>{};
  for (final occurrence in occurrences) {
    byKey.putIfAbsent('${occurrence.entry.id}|${occurrence.date.key}', () => occurrence);
  }
  return byKey.values.toList();
}

class StatsPage extends ConsumerStatefulWidget {
  const StatsPage({super.key});

  @override
  ConsumerState<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends ConsumerState<StatsPage> {
  _StatsRange _range = _StatsRange.month;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.mc;
    final timeZone = ref.watch(deviceTimeZoneProvider);
    final now = ref.watch(nowProvider);
    final today = localDateAt(now, timeZone);
    final settings = ref.watch(settingsProvider);
    final (start, end) = _bounds(today, settings.weekStart);
    final entriesState = ref.watch(entriesProvider((start: start, end: end)));
    final openState = ref.watch(openEntriesProvider(today));
    final spaces = ref.watch(spacesProvider).value ?? fallbackSpaces;
    final projects = ref.watch(projectsProvider(null)).value ?? const <Project>[];
    final habits = ref.watch(habitsProvider('personal')).value ?? const <Habit>[];
    final completions = ref.watch(habitCompletionsProvider).value ?? const <String, HabitCompletions>{};
    final timeAsync = ref.watch(
      timeEntriesRangeProvider((
        start: instantAt(start, 0, timeZone),
        end: instantAt(end.addDays(1), 0, timeZone),
      )),
    );
    final timeEntries = timeAsync.value ?? const <TimeEntry>[];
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
    final visibleOccurrences = (entriesState.value ?? const <EntryOccurrence>[]).where((occurrence) {
      if (occurrence.displayDate.isBefore(start) || occurrence.displayDate.isAfter(end)) return false;
      if (occurrence.entry.spaceId != 'work') return true;
      if (settings.hideWorkSpace) return false;
      return true;
    });
    // The calendar draws a multi-day occurrence once per day. Stats count it as
    // one task; otherwise a five-day trip would dilute the completion rate five
    // times.
    final occurrences = uniqueTaskOccurrences(visibleOccurrences);
    final allEntries = <String, Entry>{
      for (final occurrence in occurrences) occurrence.entry.id: occurrence.entry,
      ...trackedEntries,
    };
    final completed = occurrences.where((occurrence) => occurrence.completed).length;
    final total = occurrences.length;
    final tracked = timeEntries.fold(Duration.zero, (sum, entry) => sum + entry.durationAt(now.toUtc()));
    final overdue = (openState.value ?? const <Entry>[]).where((entry) {
      if (entry.status != EntryStatus.open) return false;
      final dueDay = entry.dueDayFor();
      if (dueDay != null && dueDay.isBefore(today)) return true;
      final due = entry.endAt;
      return entry.isDeadline && due != null && due.isBefore(now.toUtc());
    }).length;
    final shifts = ref.watch(shiftsProvider((start: start, end: end))).value ?? const <ShiftOccurrence>[];
    // An overnight shift is emitted once per day it covers so every timeline
    // can draw its tail. Sum its duration once, not once per display copy.
    final countedShifts = <String>{};
    var shiftTime = Duration.zero;
    for (final shift in shifts) {
      final key = '${shift.pattern.id}|${shift.date.key}|${shift.slotKey}';
      if (countedShifts.add(key)) shiftTime += shift.endAt.difference(shift.startAt);
    }
    final dailyValues = _dailyValues(start, end, occurrences);
    final rangeSelector = SundialSegmented<_StatsRange>(
      segments: [
        SundialSegment(value: _StatsRange.week, label: l10n.rangeWeek),
        SundialSegment(value: _StatsRange.month, label: l10n.rangeMonth),
        SundialSegment(value: _StatsRange.quarter, label: l10n.rangeQuarter),
        SundialSegment(value: _StatsRange.year, label: l10n.rangeYear),
      ],
      selected: _range,
      onChanged: (value) => setState(() => _range = value),
      compact: true,
    );

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(entriesProvider((start: start, end: end)));
        ref.invalidate(openEntriesProvider(today));
        ref.invalidate(habitCompletionsProvider);
        ref.invalidate(
          timeEntriesRangeProvider((
            start: instantAt(start, 0, timeZone),
            end: instantAt(end.addDays(1), 0, timeZone),
          )),
        );
      },
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          20,
          14 + MediaQuery.paddingOf(context).top,
          20,
          28 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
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
              _ExportButton(
                onSelected: (value) => _export(value, start, end, occurrences, timeEntries, allEntries),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (context.style.isLiquid)
            SingleChildScrollView(scrollDirection: Axis.horizontal, child: rangeSelector)
          else
            rangeSelector,
          const SizedBox(height: 6),
          Text(
            '${formatFullDate(context, start.toDateTime())} – '
            '${formatFullDate(context, end.toDateTime())}',
            style: SundialType.body(11.5, color: c.textTertiary),
          ),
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
                for (final space in spaces)
                  _BreakdownRow(
                    label: space.name,
                    color: Color(space.colorValue),
                    tracked: _trackedForSpace(timeEntries, allEntries, space.id, now),
                    completed: occurrences
                        .where((item) => item.entry.spaceId == space.id && item.completed)
                        .length,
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
                  for (final project in projects.where((project) {
                    return timeEntries.any((time) => allEntries[time.entryId]?.projectId == project.id);
                  }))
                    _BreakdownRow(
                      label: project.name,
                      color: Color(project.colorValue),
                      tracked: _trackedForProject(timeEntries, allEntries, project.id, now),
                      completed: occurrences
                          .where((item) => item.entry.projectId == project.id && item.completed)
                          .length,
                      totalTracked: tracked,
                    ),
                  if (!timeEntries.any((time) => allEntries[time.entryId]?.projectId != null))
                    Text(l10n.noTrackedTime, style: SundialType.body(12, color: c.textTertiary)),
                ],
              ),
            ),
          ],
          if (habits.isNotEmpty) ...[
            const SizedBox(height: 14),
            SoftCard(
              padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SectionLabel(l10n.habitConsistency),
                  const SizedBox(height: 10),
                  for (final habit in habits)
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
      ),
    );
  }

  (LocalDate, LocalDate) _bounds(LocalDate today, int weekStart) {
    return switch (_range) {
      _StatsRange.week => (today.startOfWeek(weekStart), today.startOfWeek(weekStart).addDays(6)),
      _StatsRange.month => (LocalDate(today.year, today.month, 1), _lastDayOfMonth(today.year, today.month)),
      _StatsRange.quarter => () {
        final startMonth = ((today.month - 1) ~/ 3) * 3 + 1;
        return (LocalDate(today.year, startMonth, 1), _lastDayOfMonth(today.year, startMonth + 2));
      }(),
      _StatsRange.year => (LocalDate(today.year, 1, 1), LocalDate(today.year, 12, 31)),
    };
  }

  LocalDate _lastDayOfMonth(int year, int month) {
    final next = month == 12 ? LocalDate(year + 1, 1, 1) : LocalDate(year, month + 1, 1);
    return next.addDays(-1);
  }

  List<double> _dailyValues(LocalDate start, LocalDate end, List<EntryOccurrence> entries) {
    final days = end.differenceInDays(start) + 1;
    final bucketDays = days <= 62 ? 1 : 7;
    final count = (days / bucketDays).ceil();
    final values = List<double>.filled(count, 0);
    for (final entry in entries) {
      if (!entry.completed) continue;
      final index = entry.displayDate.differenceInDays(start) ~/ bucketDays;
      if (index >= 0 && index < values.length) values[index] += 1;
    }
    return values;
  }

  Duration _trackedForSpace(List<TimeEntry> entries, Map<String, Entry> byId, String spaceId, DateTime now) {
    return entries.fold(Duration.zero, (sum, item) {
      if (byId[item.entryId]?.spaceId != spaceId) return sum;
      return sum + item.durationAt(now.toUtc());
    });
  }

  Duration _trackedForProject(
    List<TimeEntry> entries,
    Map<String, Entry> byId,
    String projectId,
    DateTime now,
  ) {
    return entries.fold(Duration.zero, (sum, item) {
      if (byId[item.entryId]?.projectId != projectId) return sum;
      return sum + item.durationAt(now.toUtc());
    });
  }

  Future<void> _export(
    String value,
    LocalDate start,
    LocalDate end,
    List<EntryOccurrence> occurrences,
    List<TimeEntry> timeEntries,
    Map<String, Entry> entryById,
  ) async {
    final l10n = context.l10n;
    final spaces = ref.read(spacesProvider).value ?? fallbackSpaces;
    final contexts = ref.read(contextsProvider(null)).value ?? const <PlannerContext>[];
    final projects = ref.read(projectsProvider(null)).value ?? const <Project>[];
    final spaceNames = {for (final space in spaces) space.id: space.name};
    final contextNames = {for (final context in contexts) context.id: context.name};
    final projectNames = {for (final project in projects) project.id: project.name};
    final locale = Localizations.localeOf(context).toLanguageTag();
    final now = DateTime.now().toUtc();
    final rows = <String, ReportRow>{};
    for (final entry in entryById.values) {
      final label = entry.projectId != null
          ? projectNames[entry.projectId] ?? l10n.noProject
          : entry.contextId != null
          ? contextNames[entry.contextId] ?? l10n.noContext
          : spaceNames[entry.spaceId] ?? entry.spaceId;
      final current = rows[label] ?? ReportRow(label: label, tracked: Duration.zero, completed: 0);
      rows[label] = ReportRow(
        label: label,
        tracked: current.tracked,
        completed: current.completed,
        spaceId: entry.spaceId,
        contextId: entry.contextId,
        projectId: entry.projectId,
      );
    }
    for (final item in timeEntries) {
      final entry = entryById[item.entryId];
      if (entry == null) continue;
      final label = entry.projectId != null
          ? projectNames[entry.projectId] ?? l10n.noProject
          : entry.contextId != null
          ? contextNames[entry.contextId] ?? l10n.noContext
          : spaceNames[entry.spaceId] ?? entry.spaceId;
      final current = rows[label] ?? const ReportRow(label: '', tracked: Duration.zero, completed: 0);
      rows[label] = ReportRow(
        label: label,
        tracked: current.tracked + item.durationAt(now),
        completed: current.completed,
        spaceId: entry.spaceId,
        contextId: entry.contextId,
        projectId: entry.projectId,
      );
    }
    for (final occurrence in occurrences.where((item) => item.completed)) {
      final entry = occurrence.entry;
      final label = entry.projectId != null
          ? projectNames[entry.projectId] ?? l10n.noProject
          : entry.contextId != null
          ? contextNames[entry.contextId] ?? l10n.noContext
          : spaceNames[entry.spaceId] ?? entry.spaceId;
      final current = rows[label] ?? ReportRow(label: label, tracked: Duration.zero, completed: 0);
      rows[label] = ReportRow(
        label: label,
        tracked: current.tracked,
        completed: current.completed + 1,
        spaceId: entry.spaceId,
        contextId: entry.contextId,
        projectId: entry.projectId,
      );
    }
    final details = <ReportDetail>[];
    for (final item in timeEntries) {
      final entry = entryById[item.entryId];
      if (entry == null) continue;
      final ended = item.endedAt ?? now;
      details.add(
        ReportDetail(
          date: localDateTimeAt(item.startedAt, ref.read(deviceTimeZoneProvider)),
          start: localDateTimeAt(item.startedAt, ref.read(deviceTimeZoneProvider)),
          end: localDateTimeAt(ended, ref.read(deviceTimeZoneProvider)),
          duration: item.durationAt(now),
          title: entry.title,
          space: spaceNames[entry.spaceId] ?? entry.spaceId,
          context: entry.contextId == null ? null : contextNames[entry.contextId],
          project: entry.projectId == null ? null : projectNames[entry.projectId],
        ),
      );
    }
    final totalTracked = timeEntries.fold(Duration.zero, (sum, item) => sum + item.durationAt(now));
    final data = ReportData(
      title: switch (value) {
        'summary' => l10n.exportSummaryReport,
        'detailed' => l10n.exportDetailedReport,
        'summaryCsv' => l10n.exportSummaryCsv,
        _ => l10n.exportDetailedCsv,
      },
      rangeLabel:
          '${formatFullDate(context, start.toDateTime())} – '
          '${formatFullDate(context, end.toDateTime())}',
      generatedAt: now,
      totalTracked: totalTracked,
      completedTasks: occurrences.where((item) => item.completed).length,
      openTasks: occurrences.where((item) => !item.completed).length,
      rows: rows.values.toList(),
      details: details,
      languageCode: locale,
      datePattern: switch (ref.read(settingsProvider).dateFormat) {
        SundialDateFormat.dmy => 'dd/MM/yyyy',
        SundialDateFormat.mdy => 'MM/dd/yyyy',
        SundialDateFormat.ymd => 'yyyy/MM/dd',
        SundialDateFormat.system => 'dd MMM yyyy',
      },
    );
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
    if (style.isLiquid) {
      return LiquidGlassPanel(
        radius: SundialRadii.lg,
        blur: 10,
        padding: const EdgeInsets.fromLTRB(13, 12, 13, 12),
        child: content,
      );
    }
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
    final emptyBar = context.style.isLiquid ? context.mc.text.withValues(alpha: 0.08) : c.surfaceHigh;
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

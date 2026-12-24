import 'package:sundial_core/sundial_core.dart';

import '../../models/time_entry.dart';
import 'report_data.dart';
import 'report_filter.dart';

/// One row per activity occurrence, collapsing the per-day copies the calendar
/// uses to draw multi-day spans.
List<EntryOccurrence> uniqueTaskOccurrences(Iterable<EntryOccurrence> occurrences) {
  final byKey = <String, EntryOccurrence>{};
  for (final occurrence in occurrences) {
    byKey.putIfAbsent('${occurrence.entry.id}|${occurrence.date.key}', () => occurrence);
  }
  return byKey.values.toList();
}

/// Pure report builder shared by the Stats screen, exports and tests.
///
/// It applies the report filter once to activities, completed undated tasks
/// and tracked sessions so the screen and both exports always reconcile. An
/// activity is one occurrence (or one undated completion); a time session is
/// never invented as an activity when its entry is outside the plan window.
abstract final class ReportBuilder {
  static ReportData build({
    required LocalDate start,
    required LocalDate end,
    required DateTime generatedAt,
    required DateTime nowUtc,
    required String viewerTimeZone,
    required String languageCode,
    required String datePattern,
    required String title,
    required String rangeLabel,
    required String scopeLabel,
    required ReportFilter filter,
    required List<EntryOccurrence> occurrences,
    required List<Entry> undatedCompleted,
    required List<TimeEntry> timeEntries,
    required Map<String, Entry> entryById,
    required List<Space> spaces,
    required List<PlannerContext> contexts,
    required List<Project> projects,
    bool hideWorkSpace = false,
  }) {
    final spacesById = {for (final space in spaces) space.id: space};
    final contextsById = {for (final context in contexts) context.id: context};
    final projectsById = {for (final project in projects) project.id: project};

    bool allowed(Entry entry) {
      if (hideWorkSpace && entry.spaceId == 'work') return false;
      return filter.matchesEntry(entry, projectsById);
    }

    String spaceName(String id) => spacesById[id]?.name ?? id;

    String? contextName(Entry entry) {
      final project = entry.projectId == null ? null : projectsById[entry.projectId];
      final id = entry.contextId ?? project?.contextId;
      return id == null ? null : contextsById[id]?.name ?? id;
    }

    String? projectName(Entry entry) {
      final id = entry.projectId;
      return id == null ? null : projectsById[id]?.name ?? id;
    }

    ({String key, String label, String spaceId, String? contextId, String? projectId}) rowMeta(Entry entry) {
      final project = entry.projectId == null ? null : projectsById[entry.projectId];
      final contextId = entry.contextId ?? project?.contextId;
      final context = contextId == null ? null : contextsById[contextId];
      if (project != null) {
        return (
          key: 'project:${project.id}',
          label: project.name,
          spaceId: entry.spaceId,
          contextId: contextId,
          projectId: project.id,
        );
      }
      if (context != null) {
        return (
          key: 'context:${context.id}',
          label: context.name,
          spaceId: entry.spaceId,
          contextId: context.id,
          projectId: null,
        );
      }
      return (
        key: 'space:${entry.spaceId}',
        label: spaceName(entry.spaceId),
        spaceId: entry.spaceId,
        contextId: null,
        projectId: null,
      );
    }

    final allEntries = <String, Entry>{...entryById};
    final drafts = <_ActivityDraft>[];

    for (final occurrence in uniqueTaskOccurrences(occurrences)) {
      if (occurrence.displayDate.isBefore(start) || occurrence.displayDate.isAfter(end)) continue;
      final entry = occurrence.entry;
      if (!allowed(entry)) continue;
      allEntries[entry.id] = entry;
      final startLocal = occurrence.startAt == null
          ? null
          : localDateTimeAt(occurrence.startAt!, viewerTimeZone);
      final endLocal = occurrence.endAt == null ? null : localDateTimeAt(occurrence.endAt!, viewerTimeZone);
      drafts.add(
        _ActivityDraft(
          entryId: entry.id,
          occurrenceKey: entry.recurrence == null ? null : occurrence.date.key,
          date: occurrence.displayDate.toDateTime(),
          start: startLocal,
          end: endLocal,
          title: entry.title,
          space: spaceName(entry.spaceId),
          context: contextName(entry),
          project: projectName(entry),
          completed: occurrence.completed,
          kind: entry.kind,
        ),
      );
    }

    for (final entry in undatedCompleted) {
      if (entry.date != null) continue;
      final completedAt = entry.completedAt;
      if (completedAt == null) continue;
      final completedDate = localDateAt(completedAt, viewerTimeZone);
      if (completedDate.isBefore(start) || completedDate.isAfter(end)) continue;
      if (!allowed(entry)) continue;
      allEntries[entry.id] = entry;
      drafts.add(
        _ActivityDraft(
          entryId: entry.id,
          occurrenceKey: null,
          date: completedDate.toDateTime(),
          start: null,
          end: null,
          title: entry.title,
          space: spaceName(entry.spaceId),
          context: contextName(entry),
          project: projectName(entry),
          completed: entry.status == EntryStatus.done,
          kind: entry.kind,
        ),
      );
    }

    ReportActivity toActivity(_ActivityDraft draft) => ReportActivity(
      date: draft.date,
      start: draft.start,
      end: draft.end,
      tracked: draft.tracked,
      title: draft.title,
      space: draft.space,
      context: draft.context,
      project: draft.project,
      status: draft.completed ? ReportActivityStatus.completed : ReportActivityStatus.open,
      kind: draft.kind,
    );

    final details = <ReportDetail>[];
    final rows = <String, _RowAccumulator>{};
    var totalTracked = Duration.zero;

    _RowAccumulator rowFor(Entry entry) {
      final meta = rowMeta(entry);
      return rows.putIfAbsent(
        meta.key,
        () => _RowAccumulator(
          label: meta.label,
          spaceId: meta.spaceId,
          contextId: meta.contextId,
          projectId: meta.projectId,
        ),
      );
    }

    for (final draft in drafts) {
      if (!draft.completed) continue;
      final entry = allEntries[draft.entryId];
      if (entry == null) continue;
      rowFor(entry).completed += 1;
    }

    for (final session in timeEntries) {
      final startedLocalDate = localDateAt(session.startedAt, viewerTimeZone);
      if (startedLocalDate.isBefore(start) || startedLocalDate.isAfter(end)) continue;
      final entry = allEntries[session.entryId] ?? entryById[session.entryId];
      if (entry == null || !allowed(entry)) continue;
      allEntries[entry.id] = entry;
      final duration = session.durationAt(nowUtc);
      totalTracked += duration;
      rowFor(entry).tracked += duration;

      final startLocal = localDateTimeAt(session.startedAt, viewerTimeZone);
      final endedAt = session.endedAt ?? nowUtc;
      final endLocal = localDateTimeAt(endedAt, viewerTimeZone);
      details.add(
        ReportDetail(
          date: startLocal,
          start: startLocal,
          end: endLocal,
          duration: duration,
          title: entry.title,
          space: spaceName(entry.spaceId),
          context: contextName(entry),
          project: projectName(entry),
        ),
      );

      _ActivityDraft? target;
      if (session.occurrenceDateKey != null) {
        for (final draft in drafts) {
          if (draft.entryId == session.entryId && draft.occurrenceKey == session.occurrenceDateKey) {
            target = draft;
            break;
          }
        }
      }
      if (target == null) {
        for (final draft in drafts) {
          if (draft.entryId == session.entryId && draft.occurrenceKey == null) {
            target = draft;
            break;
          }
        }
      }
      target ??= _firstDraftForEntry(drafts, session.entryId);
      if (target != null) target.tracked += duration;
    }

    drafts.sort((a, b) {
      final byDate = a.date.compareTo(b.date);
      if (byDate != 0) return byDate;
      final aStart = a.start;
      final bStart = b.start;
      if (aStart != null && bStart != null) {
        final byStart = aStart.compareTo(bStart);
        if (byStart != 0) return byStart;
      } else if (aStart == null && bStart != null) {
        return -1;
      } else if (aStart != null && bStart == null) {
        return 1;
      }
      return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });

    details.sort((a, b) {
      final byStart = a.start.compareTo(b.start);
      if (byStart != 0) return byStart;
      return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });

    final activities = [for (final draft in drafts) toActivity(draft)];
    final reportRows =
        [
          for (final row in rows.values)
            if (row.tracked > Duration.zero || row.completed > 0)
              ReportRow(
                label: row.label,
                tracked: row.tracked,
                completed: row.completed,
                spaceId: row.spaceId,
                contextId: row.contextId,
                projectId: row.projectId,
              ),
        ]..sort((a, b) {
          final byTracked = b.tracked.compareTo(a.tracked);
          if (byTracked != 0) return byTracked;
          final byCompleted = b.completed.compareTo(a.completed);
          if (byCompleted != 0) return byCompleted;
          return a.label.toLowerCase().compareTo(b.label.toLowerCase());
        });

    return ReportData(
      title: title,
      rangeLabel: rangeLabel,
      scopeLabel: scopeLabel,
      generatedAt: generatedAt,
      totalTracked: totalTracked,
      completedTasks: activities.where((activity) => activity.completed).length,
      openTasks: activities.where((activity) => !activity.completed).length,
      rows: reportRows,
      details: details,
      activities: activities,
      languageCode: languageCode,
      datePattern: datePattern,
    );
  }
}

_ActivityDraft? _firstDraftForEntry(List<_ActivityDraft> drafts, String entryId) {
  for (final draft in drafts) {
    if (draft.entryId == entryId) return draft;
  }
  return null;
}

class _ActivityDraft {
  _ActivityDraft({
    required this.entryId,
    required this.occurrenceKey,
    required this.date,
    required this.start,
    required this.end,
    required this.title,
    required this.space,
    required this.context,
    required this.project,
    required this.completed,
    required this.kind,
  });

  final String entryId;
  final int? occurrenceKey;
  final DateTime date;
  final DateTime? start;
  final DateTime? end;
  final String title;
  final String space;
  final String? context;
  final String? project;
  final bool completed;
  final EntryKind kind;
  Duration tracked = Duration.zero;
}

class _RowAccumulator {
  _RowAccumulator({
    required this.label,
    required this.spaceId,
    required this.contextId,
    required this.projectId,
  });

  final String label;
  final String spaceId;
  final String? contextId;
  final String? projectId;
  Duration tracked = Duration.zero;
  int completed = 0;
}

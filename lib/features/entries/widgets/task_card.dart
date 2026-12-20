import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:sundial_core/sundial_core.dart';

import '../../../core/i18n/date_labels.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/sound/sound_service.dart';
import '../../../core/time/duration_format.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../models/app_settings.dart';
import '../../../models/time_entry.dart';
import '../../../screens/entry_editor.dart';
import '../../../state/providers.dart';
import '../../../state/settings_controller.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_radii.dart';
import '../../../theme/app_typography.dart';
import '../../../theme/sundial_style.dart';
import 'finish_decision_sheet.dart';
import 'tracked_sessions_sheet.dart';

/// A friendly task row used by Today, space overviews and project screens.
///
/// It accepts either a calendar occurrence (for recurring entries) or a bare
/// entry (for unscheduled and overdue tasks).
class TaskCard extends ConsumerWidget {
  const TaskCard({super.key, required this.entry, this.occurrence, this.compact = false});

  final Entry entry;
  final EntryOccurrence? occurrence;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final c = context.mc;
    final style = context.style;
    final now = ref.watch(nowProvider);
    final timeZone = ref.watch(deviceTimeZoneProvider);
    final today = localDateAt(now.toUtc(), timeZone);
    final contexts = ref.watch(contextsProvider(null)).value ?? const <PlannerContext>[];
    final projects = ref.watch(projectsProvider(null)).value ?? const <Project>[];
    final entryTimes = ref.watch(entryTimeProvider(entry.id)).value ?? const <TimeEntry>[];
    final entryCompletions = ref.watch(entryCompletionsProvider).value ?? const <String, Set<LocalDate>>{};
    final spaces = ref.watch(spacesProvider).value ?? fallbackSpaces;
    final sessions = _relevant(entryTimes);
    final running = sessions.any((item) => item.isRunning);
    final recurringDate = occurrence?.date ?? _nextOccurrenceDate(today);
    final completed =
        occurrence?.completed ??
        (entry.recurrence != null
            ? recurringDate != null && (entryCompletions[entry.id]?.contains(recurringDate) ?? false)
            : entry.isDone);
    // A list card shows the next uncompleted recurring occurrence. An ended
    // series, or one whose next occurrence is already checked, has nothing
    // left to show here; the calendar still owns its history.
    if (occurrence == null && entry.recurrence != null && (recurringDate == null || completed)) {
      return const SizedBox.shrink();
    }
    final plannerContext = _contextFor(contexts);
    final project = _projectFor(projects);
    final startAt = occurrence?.startAt ?? entry.startAt;
    final endAt = occurrence?.endAt ?? entry.endAt;
    // A bare recurring series in a space list stands for its next occurrence,
    // so its due offset and multi-day end follow that date, not the anchor.
    final occurrenceAnchor = occurrence?.date ?? recurringDate;
    final displayDate = occurrence?.displayDate ?? recurringDate ?? entry.date;
    final dueDay = entry.dueDayFor(occurrenceDate: occurrenceAnchor);
    final endDay = _endDayFor(occurrenceAnchor);
    final urgent = !completed && dueDay != null && !dueDay.isAfter(today);
    final liquid = style.isLiquid;
    final spaceColor = liquid
        ? (plannerContext != null ? Color(plannerContext.colorValue) : c.forSpace(entry.spaceId))
        : Color(plannerContext?.colorValue ?? _spaceColor(spaces));
    final tintColor = urgent ? c.danger : spaceColor;
    final padding = EdgeInsets.fromLTRB(compact ? 10 : 12, compact ? 9 : 11, 10, compact ? 9 : 11);

    final content = Stack(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (entry.readOnly)
              Padding(
                padding: const EdgeInsets.only(top: 2, right: 2),
                child: Icon(Icons.lock_outline, size: 20, color: c.textTertiary),
              )
            else
              _Check(
                completed: completed,
                color: spaceColor,
                onTap: () => _toggleComplete(ref, timeZone, completed),
              ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          entry.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style:
                              SundialType.body(
                                compact ? 13.5 : 14.5,
                                weight: FontWeight.w700,
                                color: completed ? c.textTertiary : c.text,
                              ).copyWith(
                                decoration: completed ? TextDecoration.lineThrough : null,
                                decorationColor: c.textTertiary,
                              ),
                        ),
                      ),
                      if (!completed)
                        _PriorityChip(entry: entry, now: now, today: today, occurrenceDate: occurrenceAnchor),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (dueDay != null)
                        _DueMeta(
                          text: _dueLabel(context, dueDay, today),
                          color: _dueColor(context, dueDay, today),
                          emphasized: urgent,
                        ),
                      if (startAt != null)
                        _Meta(
                          icon: entry.isDeadline ? Icons.flag_outlined : Icons.schedule,
                          text: _timeLabel(context, startAt, endAt, timeZone),
                          color: entry.isDeadline ? c.warning : c.textSecondary,
                        )
                      else if (endAt != null && entry.date != null)
                        _Meta(
                          icon: Icons.flag_outlined,
                          text: l10n.dueAtTime(
                            DateFormat.Hm(Localizations.localeOf(context).toLanguageTag())
                                .format(localDateTimeAt(endAt, timeZone)),
                          ),
                          color: c.warning,
                        )
                      else if (dueDay == null && entry.allDay && entry.date != null)
                        _Meta(
                          icon: endDay == null ? Icons.event_outlined : Icons.event_busy_outlined,
                          text: _allDayLabel(context, endDay, today, displayDate),
                          color: endDay == today || displayDate == today ? c.accent : c.textSecondary,
                        )
                      else if (dueDay == null && entry.timing == EntryTiming.anytime)
                        _Meta(icon: Icons.all_inclusive, text: l10n.anytime, color: c.textTertiary),
                      if (plannerContext != null)
                        _Meta(
                          icon: Icons.circle,
                          text: plannerContext.name,
                          color: Color(plannerContext.colorValue),
                          tinyIcon: true,
                        ),
                      if (project != null)
                        _Meta(icon: Icons.folder_outlined, text: project.name, color: c.textSecondary),
                      if (sessions.isNotEmpty)
                        _TrackedDuration(
                          sessions: sessions,
                          onTap: () => showTrackedSessionsSheet(context, entry: entry),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            if (!entry.readOnly && !completed && entry.timing != EntryTiming.scheduled)
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: IconButton(
                  tooltip: running ? l10n.pauseTask : l10n.resumeTask,
                  onPressed: () => _toggleClock(ref, timeZone),
                  icon: Icon(
                    running ? Icons.pause_circle_outlined : Icons.play_circle_outline,
                    color: running ? c.success : c.accent,
                  ),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            if (!entry.readOnly && !completed && running)
              IconButton(
                tooltip: l10n.finishTask,
                onPressed: () => _finish(ref, timeZone, context: context),
                icon: Icon(Icons.stop_circle_outlined, color: c.textSecondary),
                visualDensity: VisualDensity.compact,
              ),
          ],
        ),
        if (urgent && !liquid)
          Positioned(
            left: 0,
            top: 12,
            bottom: 12,
            child: Container(
              width: 3,
              decoration: BoxDecoration(color: c.danger, borderRadius: BorderRadius.circular(2)),
            ),
          ),
      ],
    );

    return Pressable(
      onTap: () => showEntryEditor(context, entry: entry, initialDate: occurrence?.date, spaces: spaces),
      // Secondary action: one long-press finishes the timer and completes the
      // task without going through the decision sheet.
      onLongPress: !entry.readOnly && !completed && running
          ? () => _finish(ref, timeZone, context: context, forceComplete: true)
          : null,
      child: liquid
          ? LiquidCard(
              radius: SundialRadii.lg,
              padding: padding,
              tint: tintColor,
              borderColor: urgent ? c.danger.withValues(alpha: 0.42) : null,
              child: content,
            )
          : Container(
              padding: padding,
              decoration: BoxDecoration(
                color: style.hasSurfaceGradient
                    ? null
                    : urgent
                    ? Color.lerp(c.surface, c.danger, 0.07)
                    : c.surface,
                gradient: style.surfaceGradient,
                borderRadius: BorderRadius.circular(SundialRadii.lg),
                border: Border.all(
                  color: urgent
                      ? c.danger.withValues(alpha: 0.55)
                      : (style.hasSurfaceGradient ? style.rim : c.border),
                ),
                boxShadow: style.hasSurfaceGradient ? style.cardShadows : null,
              ),
              foregroundDecoration: style.hasSurfaceGradient && style.gloss
                  ? BoxDecoration(
                      borderRadius: BorderRadius.circular(SundialRadii.lg),
                      gradient: style.glossGradient,
                    )
                  : null,
              child: content,
            ),
    );
  }

  LocalDate? _endDayFor(LocalDate? occurrenceAnchor) {
    final endDate = entry.endDate;
    if (endDate == null) return null;
    final anchor = entry.date;
    if (anchor == null) return endDate;
    return (occurrenceAnchor ?? anchor).addDays(endDate.differenceInDays(anchor));
  }

  String _dueLabel(BuildContext context, LocalDate dueDay, LocalDate today) {
    final l10n = context.l10n;
    if (dueDay.isBefore(today)) return l10n.overdue;
    if (dueDay == today) return l10n.dueToday;
    if (dueDay == today.addDays(1)) return l10n.dueTomorrow;
    return l10n.dueOnDate(formatShortDate(context, dueDay.toDateTime()));
  }

  Color _dueColor(BuildContext context, LocalDate dueDay, LocalDate today) {
    final c = context.mc;
    if (!dueDay.isAfter(today)) return c.danger;
    if (dueDay == today.addDays(1)) return c.warning;
    return c.textSecondary;
  }

  String _allDayLabel(BuildContext context, LocalDate? endDay, LocalDate today, LocalDate? displayDate) {
    final l10n = context.l10n;
    if (endDay != null) {
      if (endDay == today) return l10n.endsToday;
      return l10n.endsOnDate(formatShortDate(context, endDay.toDateTime()));
    }
    if (displayDate == null) return l10n.anytime;
    if (displayDate == today) return l10n.today;
    return formatShortDate(context, displayDate.toDateTime());
  }

  int _spaceColor(List<Space> spaces) {
    for (final space in spaces) {
      if (space.id == entry.spaceId) return space.colorValue;
    }
    return 0xFF4F6D5A;
  }

  PlannerContext? _contextFor(List<PlannerContext> contexts) {
    final id = entry.contextId;
    if (id == null) return null;
    for (final context in contexts) {
      if (context.id == id) return context;
    }
    return null;
  }

  Project? _projectFor(List<Project> projects) {
    final id = entry.projectId;
    if (id == null) return null;
    for (final project in projects) {
      if (project.id == id) return project;
    }
    return null;
  }

  List<TimeEntry> _relevant(List<TimeEntry> entries) {
    final occurrenceDate = occurrence?.date;
    if (occurrenceDate == null || entry.recurrence == null) return entries;
    return entries
        .where((item) => item.occurrenceDateKey == null || item.occurrenceDateKey == occurrenceDate.key)
        .toList();
  }

  LocalDate? _nextOccurrenceDate(LocalDate today) {
    final recurrence = entry.recurrence;
    final anchor = entry.date;
    if (recurrence == null || anchor == null) return null;
    return recurrence.nextOnOrAfter(today, anchor);
  }

  EntryOccurrence _asOccurrence(LocalDate today) {
    final existing = occurrence;
    if (existing != null) return existing;
    // Maintenance and recurring cards in open lists act on their next real
    // date, never on an arbitrary "today" that may not be an occurrence.
    final date = entry.isMaintenance
        ? today
        : entry.recurrence != null
        ? (_nextOccurrenceDate(today) ?? today)
        : (entry.date ?? today);
    return EntryOccurrence(
      date: date,
      displayDate: date,
      entry: entry,
      completed: entry.isDone,
      startAt: entry.startAt,
      endAt: entry.endAt,
    );
  }

  Future<void> _toggleComplete(WidgetRef ref, String timeZone, bool completed) async {
    if (entry.readOnly) return;
    final repository = ref.read(repositoryProvider);
    final today = localDateAt(ref.read(nowProvider).toUtc(), timeZone);
    await repository.setCompletion(_asOccurrence(today), completed: !completed);
    // The queue was built before this change; drop the completed occurrence
    // now instead of waiting for the next app resume.
    await ref.read(reminderCoordinatorProvider).reschedule();
    ref.read(soundControllerProvider).play(completed ? UiSound.uncomplete : UiSound.complete);
  }

  Future<void> _toggleClock(WidgetRef ref, String timeZone) async {
    if (entry.readOnly) return;
    final repository = ref.read(repositoryProvider);
    final today = localDateAt(ref.read(nowProvider).toUtc(), timeZone);
    final occ = _asOccurrence(today);
    final running = _relevant(ref.read(entryTimeProvider(entry.id)).value ?? const <TimeEntry>[])
        .any((item) => item.isRunning);
    if (running) {
      await repository.clockOut(occ);
    } else {
      await repository.clockIn(occ);
    }
    ref.read(soundControllerProvider).play(running ? UiSound.pause : UiSound.start);
  }

  Future<void> _finish(
    WidgetRef ref,
    String timeZone, {
    required BuildContext context,
    bool forceComplete = false,
  }) async {
    if (entry.readOnly) return;
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    final settings = ref.read(settingsProvider);
    bool complete;
    var remember = false;
    if (forceComplete) {
      complete = true;
    } else {
      switch (settings.finishBehavior) {
        case TimeFinishBehavior.complete:
          complete = true;
        case TimeFinishBehavior.keepOpen:
          complete = false;
        case TimeFinishBehavior.ask:
          final decision = await showFinishDecisionSheet(context, title: entry.title);
          if (decision == null) return;
          complete = decision.complete;
          remember = decision.remember;
      }
    }
    final today = localDateAt(ref.read(nowProvider).toUtc(), timeZone);
    final occ = _asOccurrence(today);
    await ref.read(repositoryProvider).finishTracked(occ, complete: complete);
    if (remember) {
      await ref
          .read(settingsProvider.notifier)
          .setFinishBehavior(complete ? TimeFinishBehavior.complete : TimeFinishBehavior.keepOpen);
    }
    await ref.read(reminderCoordinatorProvider).reschedule();
    ref.read(soundControllerProvider).play(UiSound.finish);
    messenger.showSnackBar(
      SnackBar(
        // material_ui persists any SnackBar that carries an action; this one is
        // a timeout confirmation with an optional Reopen, not a sticky prompt.
        persist: false,
        content: Text(complete ? l10n.finishCompleted : l10n.finishKeptOpen),
        action: complete
            ? SnackBarAction(
                label: l10n.reopenTask,
                onPressed: () => ref.read(repositoryProvider).setCompletion(occ, completed: false),
              )
            : null,
      ),
    );
  }

  String _timeLabel(BuildContext context, DateTime startAt, DateTime? endAt, String timeZone) {
    final format = DateFormat.Hm(Localizations.localeOf(context).toLanguageTag());
    final start = format.format(localDateTimeAt(startAt, timeZone));
    if (endAt == null) return start;
    final end = format.format(localDateTimeAt(endAt, timeZone));
    return '$start – $end';
  }
}

class _Check extends StatelessWidget {
  const _Check({required this.completed, required this.color, required this.onTap});

  final bool completed;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final style = context.style;
    return Pressable(
      onTap: onTap,
      semanticButton: true,
      semanticLabel: completed ? context.l10n.reopenTask : context.l10n.completeTask,
      child: Container(
        width: 24,
        height: 24,
        margin: const EdgeInsets.only(top: 1),
        decoration: BoxDecoration(
          color: completed && (!style.hasControlGradient || style.isLiquid) ? color : null,
          gradient: completed && !style.isLiquid && style.hasControlGradient
              ? LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color.lerp(color, Colors.white, 0.28)!, color],
                )
              : null,
          shape: BoxShape.circle,
          border: Border.all(
            color: completed
                ? color
                : (style.isLiquid
                      ? c.textSecondary.withValues(alpha: 0.62)
                      : style.hasControlGradient
                      ? style.rim
                      : c.borderStrong),
            width: 1.7,
          ),
          boxShadow: completed && style.hasControlGradient && !style.performanceMode
              ? [BoxShadow(color: color.withValues(alpha: 0.28), blurRadius: 8, offset: const Offset(0, 2))]
              : null,
        ),
        foregroundDecoration: completed && !style.isLiquid && style.hasControlGradient && style.gloss
            ? const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x66FFFFFF), Color(0x00FFFFFF)],
                  stops: [0, 0.55],
                ),
              )
            : null,
        child: completed ? Icon(Icons.check, size: 15, color: c.onAccent) : null,
      ),
    );
  }
}

class _PriorityChip extends StatelessWidget {
  const _PriorityChip({required this.entry, required this.now, required this.today, this.occurrenceDate});

  final Entry entry;
  final DateTime now;
  final LocalDate today;
  final LocalDate? occurrenceDate;

  @override
  Widget build(BuildContext context) {
    final priority = effectivePriority(entry, now, today: today, occurrenceDate: occurrenceDate);
    if (priority == EntryPriority.none) return const SizedBox.shrink();
    final l10n = context.l10n;
    final color = switch (priority) {
      EntryPriority.none => context.mc.textTertiary,
      EntryPriority.low => context.mc.info,
      EntryPriority.medium => context.mc.warning,
      EntryPriority.high => context.mc.danger,
    };
    final label = switch (priority) {
      EntryPriority.none => l10n.priorityNone,
      EntryPriority.low => l10n.priorityLow,
      EntryPriority.medium => l10n.priorityMedium,
      EntryPriority.high => l10n.priorityHigh,
    };
    final style = context.style;
    final liquid = style.isLiquid;
    final spec = context.glassSpec;
    final fill = liquid
        ? Color.alphaBlend(
            color.withValues(alpha: spec.isDark ? 0.30 : 0.20),
            spec.isDark ? const Color(0xCC0B0F1A) : const Color(0xCCFFFFFF),
          )
        : color.withValues(alpha: 0.12);
    return Container(
      margin: const EdgeInsets.only(left: 6),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(SundialRadii.xs),
        border: liquid
            ? Border.all(color: color.withValues(alpha: spec.isDark ? 0.45 : 0.35), width: 0.8)
            : null,
      ),
      child: Text(
        label,
        style: SundialType.label(liquid ? 10.0 : 9.5, color: color).copyWith(fontWeight: FontWeight.w800),
      ),
    );
  }
}

/// A day-level due label. Due-today and overdue dates get a tinted flag pill so
/// the card reads as urgent without relying on colour alone: the text is the
/// primary signal and the colour reinforces it.
class _DueMeta extends StatelessWidget {
  const _DueMeta({required this.text, required this.color, required this.emphasized});

  final String text;
  final Color color;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    if (!emphasized) return _Meta(icon: Icons.flag_outlined, text: text, color: color);
    final style = context.style;
    final liquid = style.isLiquid;
    final spec = context.glassSpec;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: liquid
            ? Color.alphaBlend(
                color.withValues(alpha: spec.isDark ? 0.28 : 0.18),
                spec.isDark ? const Color(0xCC0B0F1A) : const Color(0xCCFFFFFF),
              )
            : color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(SundialRadii.xs),
        border: liquid
            ? Border.all(color: color.withValues(alpha: spec.isDark ? 0.42 : 0.32), width: 0.8)
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.flag_rounded, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            text,
            style: SundialType.label(10.5, color: color).copyWith(fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

/// Tracked-time chip. It rebuilds only itself once per second while a session
/// runs, so the timer visibly moves without refreshing the whole card list.
class _TrackedDuration extends ConsumerStatefulWidget {
  const _TrackedDuration({required this.sessions, required this.onTap});

  final List<TimeEntry> sessions;
  final VoidCallback onTap;

  @override
  ConsumerState<_TrackedDuration> createState() => _TrackedDurationState();
}

class _TrackedDurationState extends ConsumerState<_TrackedDuration> {
  Timer? _ticker;
  bool _running = false;

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _syncTicker(bool running) {
    if (running == _running) return;
    _running = running;
    _ticker?.cancel();
    _ticker = running
        ? Timer.periodic(const Duration(seconds: 1), (_) {
            if (mounted) setState(() {});
          })
        : null;
  }

  @override
  Widget build(BuildContext context) {
    final running = widget.sessions.any((item) => item.isRunning);
    _syncTicker(running);
    final now = ref.watch(clockProvider)().toUtc();
    final tracked = widget.sessions.fold(Duration.zero, (total, item) => total + item.durationAt(now));
    final text = formatTrackedDuration(tracked);
    return Pressable(
      onTap: widget.onTap,
      semanticLabel: '${context.l10n.trackedSessions}: $text',
      semanticButton: true,
      child: _Meta(
        icon: running ? Icons.timer : Icons.timer_outlined,
        text: text,
        color: running ? context.mc.success : context.mc.textSecondary,
        tabular: true,
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({
    required this.icon,
    required this.text,
    required this.color,
    this.tinyIcon = false,
    this.tabular = false,
  });

  final IconData icon;
  final String text;
  final Color color;
  final bool tinyIcon;
  final bool tabular;

  @override
  Widget build(BuildContext context) {
    final style = SundialType.label(10.5, color: color);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: tinyIcon ? 7 : 13, color: color),
        const SizedBox(width: 4),
        Text(
          text,
          style: tabular ? style.copyWith(fontFeatures: const [FontFeature.tabularFigures()]) : style,
        ),
      ],
    );
  }
}

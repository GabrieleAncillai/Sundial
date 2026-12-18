import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:sundial_core/sundial_core.dart';

import '../core/i18n/date_labels.dart';
import '../core/i18n/l10n.dart';
import '../core/time/duration_format.dart';
import '../core/widgets/ui_kit.dart';
import '../features/calendar/widgets/day_timeline.dart';
import '../features/entries/widgets/task_card.dart';
import '../features/finance/widgets/record_payment_sheet.dart';
import '../features/sleep/sleep_window_card.dart';
import '../features/shifts/widgets/shift_checklist_view.dart';
import '../models/finance.dart';
import '../models/finance_recurring.dart';
import '../models/time_entry.dart';
import '../state/providers.dart';
import '../state/settings_controller.dart';
import '../theme/app_colors.dart';
import '../theme/app_radii.dart';
import '../theme/app_typography.dart';
import '../theme/sundial_style.dart';
import '../widgets/entry_widgets.dart';
import 'entry_editor.dart';

enum _TodayMode { list, timeline }

class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  _TodayMode _mode = _TodayMode.list;

  @override
  Widget build(BuildContext context) {
    final deviceTimeZone = ref.watch(deviceTimeZoneProvider);
    final now = ref.watch(nowProvider);
    final today = localDateAt(now, deviceTimeZone);
    final range = (start: today, end: today);
    final settings = ref.watch(settingsProvider);
    final spaces = ref.watch(spacesProvider).value ?? fallbackSpaces;
    final contexts = ref.watch(contextsProvider(null)).value ?? const <PlannerContext>[];
    final entriesState = ref.watch(entriesProvider(range));
    final shiftsState = ref.watch(shiftsProvider(range));
    final openState = ref.watch(openEntriesProvider(today));
    final doneToday = ref.watch(undatedCompletedProvider(today)).value ?? const <Entry>[];
    ref.watch(financeMaintenanceProvider);
    final financeTemplates = ref.watch(financeRecurringProvider).value ?? const <FinanceRecurring>[];
    final templateById = {for (final template in financeTemplates) template.id: template};
    final rawFinanceUpcoming =
        ref.watch(financeUpcomingOccurrencesProvider).value ?? const <FinanceOccurrence>[];
    final financeObligations = <({FinanceOccurrence occurrence, FinanceRecurring template})>[];
    for (final occurrence in rawFinanceUpcoming) {
      if (occurrence.dueDate.isAfter(today)) continue;
      final template = templateById[occurrence.recurringId];
      if (template == null || !template.active) continue;
      financeObligations.add((occurrence: occurrence, template: template));
    }
    final rawAutoPosted = ref.watch(financeAutoPostedTodayProvider).value ?? const <FinanceOccurrence>[];
    final financeAutoPosted = <({FinanceOccurrence occurrence, FinanceRecurring template})>[];
    for (final occurrence in rawAutoPosted) {
      final paidAt = occurrence.paidAt;
      if (paidAt == null || localDateAt(paidAt.toUtc(), deviceTimeZone) != today) continue;
      final template = templateById[occurrence.recurringId];
      if (template == null) continue;
      financeAutoPosted.add((occurrence: occurrence, template: template));
    }
    final l10n = context.l10n;
    final c = context.mc;

    final occurrences = (entriesState.value ?? const <EntryOccurrence>[]).where((entry) {
      if (entry.entry.spaceId != 'work') return true;
      if (settings.hideWorkSpace) return false;
      if (entry.entry.kind == EntryKind.deadline) return true;
      return settings.isWorkTime(now, deviceTimeZone);
    }).toList();
    final shifts = settings.hideWorkSpace || !settings.isWorkTime(now, deviceTimeZone)
        ? const <ShiftOccurrence>[]
        : shiftsState.value ?? const <ShiftOccurrence>[];
    final occurrenceIds = {for (final occurrence in occurrences) occurrence.entry.id};
    final extras = (openState.value ?? const <Entry>[]).where((entry) {
      if (occurrenceIds.contains(entry.id)) return false;
      // A recurring series only belongs in Today on a day it occurs.
      if (entry.recurrence != null && !entry.occursOn(today)) return false;
      if (entry.spaceId != 'work') return true;
      if (settings.hideWorkSpace) return false;
      if (entry.kind == EntryKind.deadline) return true;
      return settings.isWorkTime(now, deviceTimeZone);
    }).toList();
    final done = occurrences.where((occurrence) => occurrence.completed).length;
    final total = occurrences.length + extras.length;
    final dueToday =
        occurrences
            .where(
              (occurrence) =>
                  !occurrence.completed && occurrence.entry.isDueOn(today, occurrenceDate: occurrence.date),
            )
            .length +
        extras
            .where(
              (entry) =>
                  !entry.isDone &&
                  entry.isDueOn(today, occurrenceDate: entry.recurrence == null ? null : today),
            )
            .length;

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(entriesProvider(range));
        ref.invalidate(shiftsProvider(range));
        ref.invalidate(openEntriesProvider(today));
      },
      child: ListView(
        // The shell publishes the floating shelf's clearance through the bottom
        // MediaQuery padding, so the last card clears the bar instead of
        // scrolling under it.
        padding: EdgeInsets.fromLTRB(
          20,
          14 + MediaQuery.paddingOf(context).top,
          20,
          28 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          _TodayTopBar(date: today, mode: _mode, onModeChanged: (value) => setState(() => _mode = value)),
          const SizedBox(height: 14),
          if (total > 0) _ProgressCard(done: done, total: total, dueToday: dueToday),
          // Timeline mode already shows the shifts as blocks plus its own
          // checklist card, so the list-style section would repeat it.
          if (_mode == _TodayMode.list && shifts.isNotEmpty) ...[
            const SizedBox(height: 14),
            SectionLabel(l10n.shiftsSection),
            for (final item in shifts) ...[
              ShiftTile(occurrence: item, contexts: contexts),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 2, 0, 10),
                child: ShiftChecklistSection(
                  patternId: item.pattern.id,
                  date: item.date,
                  slotKey: item.slotKey,
                  dayIndex: item.pattern.cycleIndexFor(item.date),
                ),
              ),
            ],
          ],
          const SizedBox(height: 12),
          if (entriesState.hasError)
            _ErrorNotice(text: l10n.couldNotLoadDay('${entriesState.error}'))
          else
            AnimatedSwitcher(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 260),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween<Offset>(begin: const Offset(0, 0.025), end: Offset.zero).animate(animation),
                  child: child,
                ),
              ),
              child: _mode == _TodayMode.list
                  ? _TodayList(
                      key: const ValueKey('today-list'),
                      occurrences: occurrences,
                      extras: extras,
                      spaces: spaces,
                      now: now,
                      today: today,
                    )
                  : _TodayTimeline(
                      key: const ValueKey('today-timeline'),
                      date: today,
                      occurrences: occurrences,
                      extras: extras,
                      shifts: shifts,
                      spaces: spaces,
                      contexts: contexts,
                    ),
            ),
          if (_mode == _TodayMode.list && doneToday.isNotEmpty) ...[
            const SizedBox(height: 18),
            _DoneTodaySection(entries: doneToday, contexts: contexts, timeZone: deviceTimeZone),
          ],
          if (financeObligations.isNotEmpty || financeAutoPosted.isNotEmpty) ...[
            const SizedBox(height: 18),
            SectionLabel(l10n.financeTab),
            for (final entry in financeObligations) ...[
              _TodayFinanceObligationCard(
                occurrence: entry.occurrence,
                template: entry.template,
                today: today,
              ),
              const SizedBox(height: 8),
            ],
            for (final entry in financeAutoPosted) ...[
              _TodayFinanceAutoRow(occurrence: entry.occurrence, template: entry.template, date: today),
              const SizedBox(height: 8),
            ],
          ],
          if (occurrences.isEmpty &&
              extras.isEmpty &&
              shifts.isEmpty &&
              financeObligations.isEmpty &&
              financeAutoPosted.isEmpty) ...[
            const SizedBox(height: 10),
            // Liquid Glass draws the empty state on its own glass panel; a
            // second card around it reads as a card inside a card.
            if (context.style.isLiquid)
              AppEmptyState(
                icon: Icons.event_available_outlined,
                title: l10n.noPlanToday,
                message: l10n.noPlanTodayHint,
                action: FilledButton.tonalIcon(
                  onPressed: () => showEntryEditor(context, spaces: spaces),
                  icon: const Icon(Icons.add, size: 18),
                  label: Text(l10n.addSomething),
                ),
              )
            else
              SoftCard(
                padding: EdgeInsets.zero,
                color: c.surface.withValues(alpha: 0.7),
                child: AppEmptyState(
                  icon: Icons.event_available_outlined,
                  title: l10n.noPlanToday,
                  message: l10n.noPlanTodayHint,
                  action: FilledButton.tonalIcon(
                    onPressed: () => showEntryEditor(context, spaces: spaces),
                    icon: const Icon(Icons.add, size: 18),
                    label: Text(l10n.addSomething),
                  ),
                ),
              ),
          ],
          const SizedBox(height: 14),
          const SleepWindowCard(),
        ],
      ),
    );
  }
}

class _TodayTopBar extends StatelessWidget {
  const _TodayTopBar({required this.date, required this.mode, required this.onModeChanged});

  final LocalDate date;
  final _TodayMode mode;
  final ValueChanged<_TodayMode> onModeChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final header = _TodayHeader(date: date);
    final switcher = SundialSegmented<_TodayMode>(
      segments: [
        SundialSegment(value: _TodayMode.list, label: l10n.listView, icon: Icons.checklist),
        SundialSegment(value: _TodayMode.timeline, label: l10n.timelineView, icon: Icons.view_day_outlined),
      ],
      selected: mode,
      onChanged: onModeChanged,
      compact: true,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        // The full weekday does not fit beside the view switch on a 360 dp
        // phone. Stack the switch below the header there instead of letting
        // the display type wrap mid-word or shrinking accessibility text.
        if (constraints.maxWidth < 420) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [header, const SizedBox(height: 10), switcher],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(child: header),
            switcher,
          ],
        );
      },
    );
  }
}

class _TodayHeader extends StatelessWidget {
  const _TodayHeader({required this.date});

  final LocalDate date;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final locale = Localizations.localeOf(context).toLanguageTag();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionLabel(context.l10n.today, color: c.accent),
        Text(
          DateFormat('EEEE', locale).format(date.toDateTime()),
          style: SundialType.display(31, color: c.text),
        ),
        const SizedBox(height: 2),
        Text(formatFullDate(context, date.toDateTime()), style: SundialType.body(14, color: c.textSecondary)),
      ],
    );
  }
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({required this.done, required this.total, required this.dueToday});

  final int done;
  final int total;
  final int dueToday;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final ratio = total == 0 ? 0.0 : done / total;
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(16, 13, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(context.l10n.progressToday, style: SundialType.label(11.5, color: c.textSecondary)),
              const Spacer(),
              Text(
                context.l10n.doneOfTotal(done, total),
                style: SundialType.label(11.5, color: c.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 9),
          SundialProgressBar(value: ratio, height: 8),
          if (dueToday > 0) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.flag_rounded, size: 13, color: c.danger),
                const SizedBox(width: 5),
                Text(
                  context.l10n.dueTodayCount(dueToday),
                  style: SundialType.label(11, color: c.danger).copyWith(fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ],
          if (total > 0 && done == total) ...[
            const SizedBox(height: 8),
            Text(context.l10n.allDone, style: SundialType.body(11.5, color: c.success)),
          ],
        ],
      ),
    );
  }
}

/// A dated occurrence or an undated/overdue open entry, ready to render.
class _TodayItem {
  const _TodayItem(this.entry, {this.occurrence});

  final Entry entry;
  final EntryOccurrence? occurrence;

  bool get completed => occurrence?.completed ?? entry.isDone;
}

class _TodayList extends StatelessWidget {
  const _TodayList({
    super.key,
    required this.occurrences,
    required this.extras,
    required this.spaces,
    required this.now,
    required this.today,
  });

  final List<EntryOccurrence> occurrences;
  final List<Entry> extras;
  final List<Space> spaces;
  final DateTime now;
  final LocalDate today;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final grouped = <String, List<_TodayItem>>{};
    for (final occurrence in occurrences) {
      (grouped[occurrence.entry.spaceId] ??= []).add(_TodayItem(occurrence.entry, occurrence: occurrence));
    }
    for (final entry in extras) {
      (grouped[entry.spaceId] ??= []).add(_TodayItem(entry));
    }
    final orderedSpaces = [
      ...spaces,
      for (final id in grouped.keys)
        if (!spaces.any((space) => space.id == id)) Space(id: id, name: id, colorValue: 0xFF888888),
    ];
    final children = <Widget>[];
    for (final space in orderedSpaces) {
      final items = grouped.remove(space.id);
      if (items == null || items.isEmpty) continue;
      final ordered = _byPriority(items);
      children
        ..add(const SizedBox(height: 14))
        ..add(
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(color: Color(space.colorValue), shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Text(space.name.toUpperCase(), style: SundialType.kicker(color: c.textTertiary)),
            ],
          ),
        )
        ..add(const SizedBox(height: 7))
        ..addAll([
          for (final item in ordered)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: TaskCard(entry: item.entry, occurrence: item.occurrence),
            ),
        ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
  }

  /// Incomplete cards stay above completed ones, and each group follows
  /// effective priority. Both source streams arrive sorted for their own kind
  /// only, so neither rule survives the merge on its own.
  List<_TodayItem> _byPriority(List<_TodayItem> items) {
    final active = <_TodayItem>[];
    final completed = <_TodayItem>[];
    for (final item in items) {
      (item.completed ? completed : active).add(item);
    }
    return [..._bucketByPriority(active), ..._bucketByPriority(completed)];
  }

  List<_TodayItem> _bucketByPriority(List<_TodayItem> items) {
    final buckets = List.generate(EntryPriority.values.length, (_) => <_TodayItem>[]);
    for (final item in items) {
      buckets[effectivePriority(item.entry, now, today: today, occurrenceDate: item.occurrence?.date).index]
          .add(item);
    }
    return [for (var index = buckets.length - 1; index >= 0; index--) ...buckets[index]];
  }
}

class _TodayTimeline extends StatelessWidget {
  const _TodayTimeline({
    super.key,
    required this.date,
    required this.occurrences,
    required this.extras,
    required this.shifts,
    required this.spaces,
    required this.contexts,
  });

  final LocalDate date;
  final List<EntryOccurrence> occurrences;
  final List<Entry> extras;
  final List<ShiftOccurrence> shifts;
  final List<Space> spaces;
  final List<PlannerContext> contexts;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (extras.isNotEmpty) ...[
          SectionLabel(context.l10n.unscheduledTasks),
          const SizedBox(height: 6),
          for (final entry in extras)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: TaskCard(entry: entry, compact: true),
            ),
          const SizedBox(height: 12),
        ],
        SoftCard(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          child: DayTimeline(
            day: date,
            entries: occurrences,
            shifts: shifts,
            spaces: spaces,
            contexts: contexts,
            onAdd: () => showEntryEditor(context, initialDate: date, spaces: spaces),
          ),
        ),
        if (shifts.isNotEmpty) const SizedBox(height: 4),
      ],
    );
  }
}

class _DoneTodaySection extends StatefulWidget {
  const _DoneTodaySection({required this.entries, required this.contexts, required this.timeZone});

  final List<Entry> entries;
  final List<PlannerContext> contexts;
  final String timeZone;

  @override
  State<_DoneTodaySection> createState() => _DoneTodaySectionState();
}

class _DoneTodaySectionState extends State<_DoneTodaySection> {
  bool _open = true;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.mc;
    return SoftCard(
      padding: EdgeInsets.zero,
      color: c.surface.withValues(alpha: 0.75),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Pressable(
            onTap: () => setState(() => _open = !_open),
            semanticButton: true,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
              child: Row(
                children: [
                  Icon(Icons.check_circle_outline, size: 18, color: c.success),
                  const SizedBox(width: 8),
                  Text(l10n.doneToday, style: SundialType.label(11, color: c.textSecondary)),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: c.success.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(SundialRadii.marker),
                    ),
                    child: Text('${widget.entries.length}', style: SundialType.label(10, color: c.success)),
                  ),
                  const Spacer(),
                  Icon(_open ? Icons.expand_less : Icons.expand_more, size: 18, color: c.textTertiary),
                ],
              ),
            ),
          ),
          if (_open)
            for (final entry in widget.entries)
              _DoneTodayRow(entry: entry, contexts: widget.contexts, timeZone: widget.timeZone),
        ],
      ),
    );
  }
}

class _DoneTodayRow extends ConsumerWidget {
  const _DoneTodayRow({required this.entry, required this.contexts, required this.timeZone});

  final Entry entry;
  final List<PlannerContext> contexts;
  final String timeZone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.mc;
    final now = ref.watch(nowProvider).toUtc();
    final sessions = ref.watch(entryTimeProvider(entry.id)).value ?? const <TimeEntry>[];
    final tracked = sessions.fold(Duration.zero, (sum, session) => sum + session.durationAt(now));
    final completedAt = entry.completedAt;
    PlannerContext? plannerContext;
    for (final item in contexts) {
      if (item.id == entry.contextId) {
        plannerContext = item;
        break;
      }
    }
    final meta = <String>[
      if (completedAt != null) formatInstantTime(context, completedAt, timeZone),
      if (plannerContext != null) plannerContext.name,
      if (tracked > Duration.zero) formatTrackedDuration(tracked),
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 2, 14, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(Icons.check, size: 15, color: c.success),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: SundialType.body(
                    13,
                    color: c.textSecondary,
                  ).copyWith(decoration: TextDecoration.lineThrough, decorationColor: c.textTertiary),
                ),
                if (meta.isNotEmpty) Text(meta, style: SundialType.body(11, color: c.textTertiary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorNotice extends StatelessWidget {
  const _ErrorNotice({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.dangerSoft,
        borderRadius: BorderRadius.circular(SundialRadii.md),
        border: Border.all(color: c.danger.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, size: 18, color: c.danger),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: SundialType.body(12.5, color: c.danger)),
          ),
        ],
      ),
    );
  }
}

/// F-11: one open or overdue obligation in Today with its Mark paid action.
class _TodayFinanceObligationCard extends StatelessWidget {
  const _TodayFinanceObligationCard({required this.occurrence, required this.template, required this.today});

  final FinanceOccurrence occurrence;
  final FinanceRecurring template;
  final LocalDate today;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.mc;
    final overdue = occurrence.windowEnd.isBefore(today);
    final income = template.direction == FinanceDirection.income;
    final meta = overdue
        ? l10n.financeOverdue
        : l10n.financeClosesOn(formatShortDate(context, occurrence.windowEnd.toDateTime()));
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: income ? c.successSoft : c.dangerSoft,
                  borderRadius: BorderRadius.circular(SundialRadii.sm),
                ),
                child: Icon(
                  income ? Icons.south_west_rounded : Icons.north_east_rounded,
                  size: 17,
                  color: income ? c.success : c.danger,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      template.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: SundialType.body(13.5, weight: FontWeight.w700, color: c.text),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      meta,
                      style: SundialType.body(
                        11.5,
                        color: overdue ? c.danger : c.textTertiary,
                      ).copyWith(fontWeight: overdue ? FontWeight.w800 : null),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                financeOccurrenceAmountLabel(context, occurrence, template),
                style: SundialType.title(13.5, color: c.text),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.tonal(
              key: ValueKey('financeMarkPaid-${occurrence.id}'),
              onPressed: () => showRecordPaymentSheet(context, occurrence: occurrence, template: template),
              child: Text(l10n.financeMarkPaid),
            ),
          ),
        ],
      ),
    );
  }
}

/// F-11: an automatic posting today is information, not a task to complete.
class _TodayFinanceAutoRow extends StatelessWidget {
  const _TodayFinanceAutoRow({required this.occurrence, required this.template, required this.date});

  final FinanceOccurrence occurrence;
  final FinanceRecurring template;
  final LocalDate date;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.mc;
    return Opacity(
      opacity: 0.78,
      child: SoftCard(
        padding: const EdgeInsets.fromLTRB(14, 11, 12, 11),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: c.successSoft,
                borderRadius: BorderRadius.circular(SundialRadii.sm),
              ),
              child: Icon(Icons.check_rounded, size: 17, color: c.success),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    template.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: SundialType.body(
                      13,
                      color: c.textSecondary,
                    ).copyWith(decoration: TextDecoration.lineThrough, decorationColor: c.textTertiary),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    l10n.financeAutoPostedOn(formatShortDate(context, date.toDateTime())),
                    style: SundialType.body(11.5, color: c.textTertiary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  financeOccurrenceAmountLabel(context, occurrence, template),
                  style: SundialType.title(12.5, color: c.textSecondary),
                ),
                const SizedBox(height: 4),
                FinancePostingChip(posting: FinancePosting.auto),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:sundial_core/sundial_core.dart';

import '../../../core/i18n/l10n.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../screens/entry_editor.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_radii.dart';
import '../../../theme/app_typography.dart';
import '../../../widgets/entry_widgets.dart';

/// A vertical seven-day agenda. Phones use it instead of the seven-column
/// [WeekTimeGrid], which needs more width than a 360 dp screen can give each
/// day.
///
/// The agenda scrolls itself to today so opening the week does not strand the
/// user on earlier days, and reveals today again whenever the visible week
/// changes to one that contains it.
class WeekAgenda extends StatefulWidget {
  const WeekAgenda({
    super.key,
    required this.start,
    required this.today,
    required this.entries,
    required this.shifts,
    required this.spaces,
    required this.contexts,
    this.focused = true,
  });

  final LocalDate start;
  final LocalDate today;
  final List<EntryOccurrence> entries;
  final List<ShiftOccurrence> shifts;
  final List<Space> spaces;
  final List<PlannerContext> contexts;

  /// Whether the week is the visible surface. The agenda can stay mounted
  /// behind the month panel, so becoming focused again re-runs the reveal.
  final bool focused;

  @override
  State<WeekAgenda> createState() => _WeekAgendaState();
}

class _WeekAgendaState extends State<WeekAgenda> {
  final _scroll = ScrollController();
  final _dayKeys = List.generate(7, (_) => GlobalKey());
  bool _userScrolled = false;

  @override
  void initState() {
    super.initState();
    if (widget.focused) _scheduleReveal();
  }

  @override
  void didUpdateWidget(covariant WeekAgenda oldWidget) {
    super.didUpdateWidget(oldWidget);
    final becameFocused = widget.focused && !oldWidget.focused;
    final weekMoved = widget.start != oldWidget.start;
    final dayChanged = widget.today != oldWidget.today;
    final dataChanged =
        widget.entries.length != oldWidget.entries.length || widget.shifts.length != oldWidget.shifts.length;
    if (becameFocused || (widget.focused && (weekMoved || dayChanged))) {
      _userScrolled = false;
      _scheduleReveal();
    } else if (widget.focused && dataChanged && !_userScrolled) {
      // The first reveal can run before the week's streams arrive. Re-align
      // once the cards have their real height, but never fight a manual scroll.
      _scheduleReveal();
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  int? get _todayIndex {
    for (var index = 0; index < 7; index++) {
      if (widget.start.addDays(index) == widget.today) return index;
    }
    return null;
  }

  void _scheduleReveal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final index = _todayIndex;
      // A week without today starts at its first day instead of keeping the
      // offset from the week the user came from.
      if (index == null) {
        if (_scroll.hasClients && _scroll.offset > 0) _scroll.jumpTo(0);
        return;
      }
      final target = _dayKeys[index].currentContext;
      if (target == null) return;
      Scrollable.ensureVisible(
        target,
        alignment: 0,
        duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final start = widget.start;
    final entriesByDate = <LocalDate, List<EntryOccurrence>>{};
    for (final occurrence in widget.entries) {
      (entriesByDate[occurrence.displayDate] ??= []).add(occurrence);
    }
    final shiftsByDate = <LocalDate, List<ShiftOccurrence>>{};
    for (final occurrence in widget.shifts) {
      (shiftsByDate[occurrence.displayDate] ??= []).add(occurrence);
    }

    return LayoutBuilder(
      builder: (context, constraints) => NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          if (notification is ScrollStartNotification && notification.dragDetails != null) {
            _userScrolled = true;
          }
          return false;
        },
        child: SingleChildScrollView(
          controller: _scroll,
          // Today is usually the last day of the week. Without room below it,
          // the last card can only be revealed at the bottom edge; the extra
          // viewport lets the reveal put its header at the top.
          padding: EdgeInsets.only(bottom: constraints.hasBoundedHeight ? constraints.maxHeight + 6 : 6),
          child: Column(
            children: [
              for (var index = 0; index < 7; index++) ...[
                KeyedSubtree(
                  key: ValueKey('week-agenda-${start.addDays(index).iso}'),
                  child: WeekAgendaDay(
                    key: _dayKeys[index],
                    date: start.addDays(index),
                    isToday: start.addDays(index) == widget.today,
                    entries: entriesByDate[start.addDays(index)] ?? const [],
                    shifts: shiftsByDate[start.addDays(index)] ?? const [],
                    spaces: widget.spaces,
                    contexts: widget.contexts,
                  ),
                ),
                if (index < 6) const SizedBox(height: 10),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class WeekAgendaDay extends StatelessWidget {
  const WeekAgendaDay({
    super.key,
    required this.date,
    required this.isToday,
    required this.entries,
    required this.shifts,
    required this.spaces,
    required this.contexts,
  });

  final LocalDate date;
  final bool isToday;
  final List<EntryOccurrence> entries;
  final List<ShiftOccurrence> shifts;
  final List<Space> spaces;
  final List<PlannerContext> contexts;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final empty = entries.isEmpty && shifts.isEmpty;
    final locale = Localizations.localeOf(context).toLanguageTag();

    return SoftCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 10),
      color: isToday ? c.accentSoft : c.surface,
      borderColor: isToday ? c.accent.withValues(alpha: 0.35) : c.border,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isToday ? c.accent : c.surfaceAlt,
                  borderRadius: BorderRadius.circular(SundialRadii.sm),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      DateFormat.E(locale).format(date.toDateTime()).toUpperCase(),
                      style: SundialType.label(9.5, color: isToday ? c.onAccent : c.textTertiary),
                    ),
                    Text('${date.day}', style: SundialType.title(16, color: isToday ? c.onAccent : c.text)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: shifts.isEmpty
                    ? const SizedBox.shrink()
                    : Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: shifts
                            .map((item) => ShiftChip(occurrence: item, contexts: contexts))
                            .toList(),
                      ),
              ),
              GlassIconButton(
                icon: Icons.add,
                tooltip: context.l10n.addOnThisDay,
                size: 34,
                onTap: () => showEntryEditor(context, initialDate: date, spaces: spaces),
              ),
            ],
          ),
          if (empty)
            Padding(
              padding: const EdgeInsets.fromLTRB(54, 8, 8, 2),
              child: Text(context.l10n.nothingPlanned, style: SundialType.body(12, color: c.textTertiary)),
            )
          else if (entries.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 4, top: 6),
              child: Column(
                children: [
                  for (var index = 0; index < entries.length; index++) ...[
                    if (index > 0) const Divider(height: 1, indent: 44),
                    EntryTile(occurrence: entries[index], spaces: spaces, dense: true),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

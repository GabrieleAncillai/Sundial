import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sundial_core/sundial_core.dart';

import '../../../core/i18n/date_labels.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/sound/sound_service.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../models/finance.dart';
import '../../../models/finance_recurring.dart';
import '../../../state/providers.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_radii.dart';
import '../../../theme/app_typography.dart';
import '../widgets/record_payment_sheet.dart';
import '../widgets/recurring_editor_sheet.dart';
import '../widgets/sensitive_amount.dart';

/// F-04: every recurring template, active or paused, with its cadence, window,
/// posting mode and next occurrence.
class FinanceRecurringPage extends ConsumerWidget {
  const FinanceRecurringPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    // Keep the horizon warm when this page is opened directly; both providers
    // are idempotent and cheap once the container has run them.
    ref.watch(financeSeedProvider);
    ref.watch(financeMaintenanceProvider);
    final templatesState = ref.watch(financeRecurringProvider);
    final templates = templatesState.value;
    final today = localDateAt(ref.watch(nowProvider), ref.watch(deviceTimeZoneProvider));

    return SundialPage(
      title: l10n.financeRecurringTitle,
      subtitle: templates == null || templates.isEmpty ? null : l10n.financeRecurringCount(templates.length),
      actions: [
        GlassIconButton(
          icon: Icons.add,
          tooltip: l10n.financeRecurringAdd,
          size: 40,
          onTap: () => showRecurringEditor(context),
        ),
      ],
      child: ListView(
        padding: const EdgeInsets.only(bottom: 12),
        children: [
          if (templatesState.hasError)
            SundialNotice(text: l10n.financeRecurringCouldNotLoad('${templatesState.error}')),
          if (templates == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (templates.isEmpty)
            AppEmptyState(
              icon: Icons.event_repeat,
              title: l10n.financeRecurringEmptyTitle,
              message: l10n.financeRecurringEmptyMessage,
              action: FilledButton.tonalIcon(
                onPressed: () => showRecurringEditor(context),
                icon: const Icon(Icons.add, size: 18),
                label: Text(l10n.financeRecurringAdd),
              ),
            )
          else
            for (var index = 0; index < templates.length; index++) ...[
              if (index > 0) const SizedBox(height: 8),
              _RecurringCard(template: templates[index], today: today),
            ],
        ],
      ),
    );
  }
}

enum _RecurringAction { edit, toggleActive, delete }

class _RecurringCard extends ConsumerWidget {
  const _RecurringCard({required this.template, required this.today});

  final FinanceRecurring template;
  final LocalDate today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final c = context.mc;
    final next = template.active ? template.schedule.nextOnOrAfter(today)?.dueDate : null;
    final income = template.direction == FinanceDirection.income;
    final card = SoftCard(
      padding: EdgeInsets.zero,
      clip: true,
      child: Row(
        children: [
          Expanded(
            child: Pressable(
              onTap: () => showRecurringEditor(context, template: template),
              semanticLabel: template.name,
              semanticButton: true,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 13, 4, 13),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: income ? c.successSoft : c.dangerSoft,
                        borderRadius: BorderRadius.circular(SundialRadii.sm),
                      ),
                      child: Icon(
                        income ? Icons.south_west_rounded : Icons.north_east_rounded,
                        size: 18,
                        color: income ? c.success : c.danger,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  template.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: SundialType.body(14.5, weight: FontWeight.w700, color: c.text),
                                ),
                              ),
                              const SizedBox(width: 10),
                              FinanceAmountText(
                                financeTemplateAmountLabel(context, template),
                                style: SundialType.title(14, color: c.text),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _scheduleSummary(context, template, today),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: SundialType.body(11.5, color: c.textTertiary),
                          ),
                          const SizedBox(height: 7),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              FinancePostingChip(posting: template.posting),
                              if (!template.active) const _PausedChip(),
                              if (next != null)
                                Text(
                                  l10n.financeNextOccurrence(formatShortDate(context, next.toDateTime())),
                                  style: SundialType.body(11.5, color: c.textSecondary),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SundialMenuButton<_RecurringAction>(
            actions: [
              SundialMenuAction(
                value: _RecurringAction.edit,
                label: l10n.financeEdit,
                icon: Icons.edit_outlined,
              ),
              SundialMenuAction(
                value: _RecurringAction.toggleActive,
                label: template.active ? l10n.financePause : l10n.financeResume,
                icon: template.active ? Icons.pause_circle_outline : Icons.play_circle_outline,
              ),
              SundialMenuAction(
                value: _RecurringAction.delete,
                label: l10n.financeDeleteTemplate,
                icon: Icons.delete_outline,
                destructive: true,
                dividerBefore: true,
              ),
            ],
            onSelected: (action) => _onAction(context, ref, action),
            tooltip: l10n.financeMoreActions,
            iconSize: 20,
          ),
        ],
      ),
    );
    return Opacity(opacity: template.active ? 1 : 0.55, child: card);
  }

  Future<void> _onAction(BuildContext context, WidgetRef ref, _RecurringAction action) async {
    switch (action) {
      case _RecurringAction.edit:
        await showRecurringEditor(context, template: template);
      case _RecurringAction.toggleActive:
        await _toggleActive(context, ref);
      case _RecurringAction.delete:
        await _confirmDelete(context, ref);
    }
  }

  Future<void> _toggleActive(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final now = ref.read(nowProvider);
    final today = localDateAt(now, ref.read(deviceTimeZoneProvider));
    final stamp = now.toUtc();
    final repository = ref.read(financeRepositoryProvider);
    final updated = template.copyWith(active: !template.active, updatedAt: stamp);
    try {
      await repository.saveRecurring(updated, today: today);
    } catch (error) {
      if (!context.mounted) return;
      playUiSound(context, UiSound.error);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.financeCouldNotSave('$error'))));
      return;
    }
    try {
      await repository.autoPostDue(today: today, now: stamp);
    } catch (_) {
      // The toggle is saved; the next Finance open retries maintenance.
    }
    if (!context.mounted) return;
    playUiSound(context, template.active ? UiSound.pause : UiSound.confirm);
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.financeDeleteRecurringQuestion(template.name)),
        content: Text(l10n.financeDeleteRecurringBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.financeCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.financeDelete),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await ref.read(financeRepositoryProvider).deleteRecurring(template.id);
    } catch (error) {
      if (!context.mounted) return;
      playUiSound(context, UiSound.error);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.financeCouldNotDelete('$error'))));
      return;
    }
    if (!context.mounted) return;
    playUiSound(context, UiSound.remove);
  }
}

class _PausedChip extends StatelessWidget {
  const _PausedChip();

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: c.surfaceAlt,
        borderRadius: BorderRadius.circular(SundialRadii.marker),
      ),
      child: Text(context.l10n.financePaused, style: SundialType.label(10, color: c.textSecondary)),
    );
  }
}

String _scheduleBase(BuildContext context, FinanceRecurring template) {
  final l10n = context.l10n;
  final rule = template.schedule.recurrence;
  switch (rule.frequency) {
    case RecurrenceFrequency.daily:
      return l10n.financeScheduleDaily;
    case RecurrenceFrequency.yearly:
      return l10n.financeScheduleYearly;
    case RecurrenceFrequency.weekly:
      final days = rule.weekdays.isEmpty ? <int>{template.schedule.anchor.weekday} : rule.weekdays;
      return l10n.financeScheduleWeekly(shortWeekdayList(context, days));
    case RecurrenceFrequency.monthly:
      final day = rule.monthDay;
      if (day == -1) return l10n.financeScheduleMonthlyLastDay;
      return l10n.financeScheduleMonthly(day != null && day > 0 ? day : template.schedule.anchor.day);
  }
}

String _scheduleSummary(BuildContext context, FinanceRecurring template, LocalDate today) {
  final l10n = context.l10n;
  final base = _scheduleBase(context, template);
  final window = template.schedule.window;
  if (window.mode == FinanceWindowMode.none) {
    return '$base · ${l10n.financeScheduleNoWindow}';
  }
  final next = template.schedule.nextOnOrAfter(today);
  final due = next?.dueDate ?? template.schedule.anchor;
  final closes = next?.closes ?? window.closeDateFor(due);
  if (closes == due) return '$base · ${l10n.financeScheduleSameDay}';
  return '$base · ${l10n.financeScheduleWindowRange(due.day, closes.day)}';
}

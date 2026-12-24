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
import '../../../state/settings_controller.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_radii.dart';
import '../../../theme/app_typography.dart';
import 'currency_amount_field.dart';
import 'sensitive_amount.dart';

/// Amount copy for a template row: the fixed figure or the variable label.
String financeTemplateAmountLabel(BuildContext context, FinanceRecurring template) {
  final amount = template.fixedAmountMinor;
  if (template.isFixed && amount != null) return Money(amount, template.currency).format();
  return context.l10n.financeVariable;
}

/// Amount copy for one occurrence. Falls back to the template's fixed amount
/// while an occurrence predates the amount snapshot.
String financeOccurrenceAmountLabel(
  BuildContext context,
  FinanceOccurrence occurrence,
  FinanceRecurring template,
) {
  final amount = occurrence.amountMinor ?? template.fixedAmountMinor;
  if (amount != null) return Money(amount, template.currency).format();
  return context.l10n.financeVariable;
}

/// Short date or date range for a row: `18 Dec` or `1 Dec → 11 Dec`.
String financeOccurrenceRangeText(BuildContext context, FinanceOccurrence occurrence) {
  final due = formatShortDate(context, occurrence.dueDate.toDateTime());
  if (occurrence.windowEnd == occurrence.dueDate) return due;
  final closes = formatShortDate(context, occurrence.windowEnd.toDateTime());
  return context.l10n.financePreviewRange(due, closes);
}

/// Full window sentence for the payment sheet.
String financeOccurrenceWindowText(BuildContext context, FinanceOccurrence occurrence) {
  final due = formatShortDate(context, occurrence.dueDate.toDateTime());
  if (occurrence.windowEnd == occurrence.dueDate) return context.l10n.financeDueOn(due);
  final closes = formatShortDate(context, occurrence.windowEnd.toDateTime());
  return context.l10n.financeDueCloses(due, closes);
}

/// Auto/Manual chip shared by the hub, the recurring list and Today.
class FinancePostingChip extends StatelessWidget {
  const FinancePostingChip({super.key, required this.posting});

  final FinancePosting posting;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.mc;
    final auto = posting == FinancePosting.auto;
    final color = auto ? c.accent : c.warning;
    final soft = auto ? c.accentSoft : c.warningSoft;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(color: soft, borderRadius: BorderRadius.circular(SundialRadii.marker)),
      child: Text(
        auto ? l10n.financePostingAuto : l10n.financePostingManual,
        style: SundialType.label(10, color: color),
      ),
    );
  }
}

/// Opens F-06 for one occurrence. Returns `true` after paying or skipping so
/// callers can react without listening to the streams themselves.
Future<bool?> showRecordPaymentSheet(
  BuildContext context, {
  required FinanceOccurrence occurrence,
  required FinanceRecurring template,
}) {
  return showAppSheet<bool>(
    context: context,
    builder: (_) => RecordPaymentSheet(occurrence: occurrence, template: template),
  );
}

class RecordPaymentSheet extends ConsumerStatefulWidget {
  const RecordPaymentSheet({super.key, required this.occurrence, required this.template});

  final FinanceOccurrence occurrence;
  final FinanceRecurring template;

  @override
  ConsumerState<RecordPaymentSheet> createState() => _RecordPaymentSheetState();
}

class _RecordPaymentSheetState extends ConsumerState<RecordPaymentSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amount;
  late final TextEditingController _note;
  late LocalDate _date;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _date = localDateAt(ref.read(nowProvider), ref.read(deviceTimeZoneProvider));
    final initial = widget.occurrence.amountMinor ?? widget.template.fixedAmountMinor;
    _amount = TextEditingController(
      text: initial == null ? '' : Money(initial, widget.template.currency).format(withCode: false),
    );
    _note = TextEditingController(text: widget.occurrence.note);
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  String? _validateAmount(String? value) {
    final l10n = context.l10n;
    final text = (value ?? '').trim();
    if (text.isEmpty) return l10n.financeAmountInvalid;
    try {
      final parsed = Money.parse(text, currency: widget.template.currency);
      if (parsed.minor <= 0) return l10n.financeAmountPositive;
    } on FormatException {
      return l10n.financeAmountInvalid;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.mc;
    final accounts = ref.watch(financeAccountsProvider).value ?? const <FinanceAccount>[];
    FinanceAccount? account;
    for (final item in accounts) {
      if (item.id == widget.template.accountId) {
        account = item;
        break;
      }
    }
    final occurrences =
        ref.watch(financeRecurringOccurrencesProvider(widget.template.id)).value ??
        const <FinanceOccurrence>[];
    FinanceOccurrence? lastPaid;
    for (final item in occurrences) {
      if (item.id == widget.occurrence.id || !item.isPaid || item.amountMinor == null) continue;
      if (lastPaid == null || item.occurrenceDate.isAfter(lastPaid.occurrenceDate)) lastPaid = item;
    }
    final hintMinor = lastPaid?.amountMinor ?? widget.occurrence.amountMinor;
    final variable = widget.template.amountMode == FinanceAmountMode.variable;
    // The hint spells out a real amount; while balances are hidden it must not
    // leak the figure in plain text.
    final balanceHidden =
        ref.watch(settingsProvider.select((settings) => settings.financeHideBalances)) &&
        !ref.watch(financeAmountsRevealedProvider);
    final hintText = variable && hintMinor != null
        ? balanceHidden
              ? null
              : l10n.financeLastPaid(Money(hintMinor, widget.template.currency).format())
        : variable
        ? l10n.financeVariableHint
        : null;
    final outside = _date.isBefore(widget.occurrence.dueDate) || _date.isAfter(widget.occurrence.windowEnd);
    final accountLabel = account?.name ?? widget.template.accountId;
    final windowText = financeOccurrenceWindowText(context, widget.occurrence);

    return AppSheet(
      title: l10n.financeRecordPayment,
      subtitle: widget.template.name,
      children: [
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.event_outlined, size: 17, color: c.textSecondary),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(windowText, style: SundialType.body(12.5, color: c.textSecondary)),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              CurrencyAmountField(
                key: const ValueKey('financePaymentAmount'),
                label: '${l10n.financeAmount} · ${widget.template.currency}',
                controller: _amount,
                currency: widget.template.currency,
                allowNegative: false,
                autofocus: true,
                validator: _validateAmount,
                helperText: hintText,
              ),
              const SizedBox(height: 12),
              SundialDateField(
                label: l10n.financeDate,
                valueLabel: formatFullDate(context, _date.toDateTime()),
                onTap: _pickDate,
              ),
              if (outside) SundialNotice(tone: SundialNoticeTone.warning, text: l10n.financeOutsideWindow),
              const SizedBox(height: 12),
              SundialSelectField(
                label: l10n.financeAccount,
                valueLabel: accountLabel,
                leading: const Icon(Icons.account_balance_wallet_outlined),
              ),
              const SizedBox(height: 12),
              SundialTextField(
                key: const ValueKey('financePaymentNote'),
                label: l10n.financePaymentNote,
                controller: _note,
                textCapitalization: TextCapitalization.sentences,
              ),
              const SizedBox(height: 22),
              FilledButton(
                key: const ValueKey('financeRecordPaymentConfirm'),
                onPressed: _saving ? null : _pay,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(l10n.financeRecordPayment),
                ),
              ),
              const SizedBox(height: 4),
              TextButton(onPressed: _saving ? null : _skip, child: Text(l10n.financeSkipThisMonth)),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.toDateTime(),
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    setState(() => _date = LocalDate.fromDateTime(picked));
  }

  Future<void> _pay() async {
    if (!_formKey.currentState!.validate()) return;
    int amountMinor;
    try {
      amountMinor = Money.parse(_amount.text, currency: widget.template.currency).minor;
    } on FormatException {
      return;
    }
    if (amountMinor <= 0) return;
    final l10n = context.l10n;
    setState(() => _saving = true);
    final note = _note.text.trim();
    final settings = ref.read(settingsProvider);
    FxSnapshot? fx;
    if (settings.financeFxEnabled &&
        settings.onlineEnabled &&
        widget.template.currency != settings.financeDisplayCurrency) {
      try {
        final resolution = await ref
            .read(fxRateServiceProvider)
            .resolve(
              base: widget.template.currency,
              quote: settings.financeDisplayCurrency,
              date: _date,
              allowNetwork: true,
            );
        if (resolution != null) {
          final converted = ExchangeRate.parse(resolution.rateText).convert(
            amountMinor,
            fromCurrency: widget.template.currency,
            toCurrency: settings.financeDisplayCurrency,
          );
          fx = FxSnapshot(
            rateText: resolution.rateText,
            rateDate: resolution.actualDate,
            source: resolution.source,
            convertedMinor: converted,
            displayCurrency: settings.financeDisplayCurrency,
          );
        }
      } catch (_) {
        // A payment without a rate still posts; the snapshot stays null.
      }
    }
    try {
      await ref
          .read(financeRepositoryProvider)
          .payOccurrence(
            occurrenceId: widget.occurrence.id,
            amountMinor: amountMinor,
            paidOn: _date,
            note: note.isEmpty ? null : note,
            fx: fx,
          );
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      playUiSound(context, UiSound.error);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.financeCouldNotSave('$error'))));
      return;
    }
    if (!mounted) return;
    playUiSound(context, UiSound.confirm);
    Navigator.of(context).pop(true);
  }

  Future<void> _skip() async {
    final l10n = context.l10n;
    setState(() => _saving = true);
    try {
      await ref.read(financeRepositoryProvider).skipOccurrence(widget.occurrence.id);
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      playUiSound(context, UiSound.error);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.financeCouldNotSkip('$error'))));
      return;
    }
    if (!mounted) return;
    playUiSound(context, UiSound.remove);
    Navigator.of(context).pop(true);
  }
}

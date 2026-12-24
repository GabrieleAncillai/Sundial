import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:uuid/uuid.dart';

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
import 'currency_amount_field.dart';

/// Opens F-05. Returns `true` after a save so callers can refresh if needed.
Future<bool?> showRecurringEditor(BuildContext context, {FinanceRecurring? template}) {
  return showAppSheet<bool>(
    context: context,
    builder: (_) => RecurringEditorSheet(template: template),
  );
}

class RecurringEditorSheet extends ConsumerStatefulWidget {
  const RecurringEditorSheet({super.key, this.template});

  final FinanceRecurring? template;

  @override
  ConsumerState<RecurringEditorSheet> createState() => _RecurringEditorSheetState();
}

class _RecurringEditorSheetState extends ConsumerState<RecurringEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _amount;
  late final TextEditingController _monthDay;
  late final TextEditingController _payByDay;
  late final TextEditingController _windowDays;
  late final TextEditingController _payee;
  late final TextEditingController _notes;

  FinanceDirection _direction = FinanceDirection.expense;
  FinanceAmountMode _amountMode = FinanceAmountMode.fixed;
  RecurrenceFrequency _frequency = RecurrenceFrequency.monthly;
  int _weekday = DateTime.monday;
  FinanceWindowMode _windowMode = FinanceWindowMode.none;
  FinancePosting _posting = FinancePosting.manual;
  final Set<int> _reminders = <int>{};
  String? _accountId;
  String? _categoryId;
  late LocalDate _startDate;
  bool _ruleTouched = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.template;
    final today = localDateAt(ref.read(nowProvider), ref.read(deviceTimeZoneProvider));
    _name = TextEditingController(text: existing?.name ?? '');
    _payee = TextEditingController(text: existing?.payee ?? '');
    _notes = TextEditingController(text: existing?.notes ?? '');
    final fixedAmount = existing?.fixedAmountMinor;
    _amount = TextEditingController(
      text: existing != null && existing.isFixed && fixedAmount != null
          ? Money(fixedAmount, existing.currency).format(withCode: false)
          : '',
    );
    _direction = existing?.direction ?? FinanceDirection.expense;
    _amountMode = existing?.amountMode ?? FinanceAmountMode.fixed;
    final rule = existing?.schedule.recurrence;
    _frequency = rule?.frequency == RecurrenceFrequency.weekly
        ? RecurrenceFrequency.weekly
        : RecurrenceFrequency.monthly;
    if (rule != null && rule.weekdays.isNotEmpty) {
      _weekday = (rule.weekdays.toList()..sort()).first;
    } else {
      _weekday = (existing?.startDate ?? today).weekday;
    }
    final monthDay = rule?.monthDay;
    final initialMonthDay = monthDay != null && monthDay >= 1 && monthDay <= 31
        ? monthDay
        : (existing?.startDate ?? today).day;
    _monthDay = TextEditingController(text: '$initialMonthDay');
    final window = existing?.schedule.window;
    _windowMode = window?.mode ?? FinanceWindowMode.none;
    _payByDay = TextEditingController(text: '${window?.payByDay ?? 1}');
    _windowDays = TextEditingController(text: '${window?.windowDays ?? 1}');
    _posting = existing?.posting ?? FinancePosting.manual;
    // A variable amount cannot be auto-posted; repair a legacy/inconsistent row
    // locally instead of letting save fail.
    if (_amountMode == FinanceAmountMode.variable) _posting = FinancePosting.manual;
    _reminders.addAll(existing?.reminderOffsets ?? const <int>[]);
    _accountId = existing?.accountId;
    _categoryId = existing?.categoryId;
    _startDate = existing?.startDate ?? today;
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _monthDay.dispose();
    _payByDay.dispose();
    _windowDays.dispose();
    _payee.dispose();
    _notes.dispose();
    super.dispose();
  }

  FinanceAccount? _resolveAccount(List<FinanceAccount> accounts) {
    for (final account in accounts) {
      if (account.id == _accountId) return account;
    }
    return accounts.isEmpty ? null : accounts.first;
  }

  FinanceWindow? _currentWindow() {
    switch (_windowMode) {
      case FinanceWindowMode.none:
        return const FinanceWindow.none();
      case FinanceWindowMode.dayOfMonth:
        final day = int.tryParse(_payByDay.text.trim());
        if (day == null || day < 1 || day > 31) return null;
        return FinanceWindow.dayOfMonth(day);
      case FinanceWindowMode.daysAfter:
        final days = int.tryParse(_windowDays.text.trim());
        if (days == null || days < 1 || days > 365) return null;
        return FinanceWindow.daysAfter(days);
    }
  }

  RecurrenceRule? _currentRule() {
    final existing = widget.template;
    if (existing != null && !_ruleTouched) return existing.schedule.recurrence;
    final base = existing?.schedule.recurrence;
    if (_frequency == RecurrenceFrequency.monthly) {
      final day = int.tryParse(_monthDay.text.trim());
      if (day == null || day < 1 || day > 31) return null;
      if (base != null) {
        return base.copyWith(frequency: RecurrenceFrequency.monthly, monthDay: day, weekdays: const <int>{});
      }
      return RecurrenceRule(frequency: RecurrenceFrequency.monthly, monthDay: day);
    }
    if (base != null) {
      return base.copyWith(frequency: RecurrenceFrequency.weekly, weekdays: <int>{_weekday}, monthDay: null);
    }
    return RecurrenceRule(frequency: RecurrenceFrequency.weekly, weekdays: <int>{_weekday});
  }

  FinanceSchedule? _previewSchedule() {
    final rule = _currentRule();
    final window = _currentWindow();
    if (rule == null || window == null) return null;
    return FinanceSchedule(recurrence: rule, anchor: _startDate, window: window);
  }

  String? _validateAmount(String? value, String currency) {
    final l10n = context.l10n;
    final text = (value ?? '').trim();
    if (text.isEmpty) return l10n.financeAmountInvalid;
    try {
      final parsed = Money.parse(text, currency: currency);
      if (parsed.minor <= 0) return l10n.financeAmountPositive;
    } on FormatException {
      return l10n.financeAmountInvalid;
    }
    return null;
  }

  String? _validateMonthDay(String? value) {
    final day = int.tryParse((value ?? '').trim());
    if (day == null || day < 1 || day > 31) return context.l10n.financeMonthDayInvalid;
    return null;
  }

  String? _validatePayByDay(String? value) {
    if (_windowMode != FinanceWindowMode.dayOfMonth) return null;
    final day = int.tryParse((value ?? '').trim());
    if (day == null || day < 1 || day > 31) return context.l10n.financeMonthDayInvalid;
    return null;
  }

  String? _validateWindowDays(String? value) {
    if (_windowMode != FinanceWindowMode.daysAfter) return null;
    final days = int.tryParse((value ?? '').trim());
    if (days == null || days < 1 || days > 365) return context.l10n.financeWindowDaysInvalid;
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.mc;
    final existing = widget.template;
    final accounts = ref.watch(financeAccountsProvider).value ?? const <FinanceAccount>[];
    final selectedAccount = _resolveAccount(accounts);
    if (selectedAccount == null) {
      return AppSheet(
        title: existing == null ? l10n.financeRecurringNew : l10n.financeRecurringEdit,
        children: [SundialNotice(text: l10n.financeRecurringNoAccounts)],
      );
    }
    // Editing keeps the template's asset until the account is changed; a new
    // template follows the selected account. When no account is loaded there
    // is no amount field to format, and saving is blocked by the notice above.
    final currency = existing != null && existing.accountId == selectedAccount.id
        ? existing.currency
        : selectedAccount.currency;
    final categories = ref.watch(financeCategoriesProvider).value ?? const <FinanceCategory>[];
    final matching = [
      for (final category in categories)
        if (category.direction == _direction) category,
    ];
    String? selectedCategoryName;
    for (final category in matching) {
      if (category.id == _categoryId) selectedCategoryName = category.name;
    }
    final today = localDateAt(ref.watch(nowProvider), ref.watch(deviceTimeZoneProvider));
    final schedule = _previewSchedule();
    final previewRanges = <String>[];
    if (schedule != null) {
      final first = LocalDate.max(today, _startDate);
      final dates = schedule.occurrencesBetween(first, first.addDays(366 * 3 + 15));
      for (final range in dates.take(3)) {
        final due = formatShortDate(context, range.dueDate.toDateTime());
        if (range.closes == range.dueDate) {
          previewRanges.add(due);
        } else {
          previewRanges.add(
            l10n.financePreviewRange(due, formatShortDate(context, range.closes.toDateTime())),
          );
        }
      }
    }
    final reminderDays = <int>{
      ...const [1, 3, 7],
      ..._reminders,
    }.toList()..sort();

    return AppSheet(
      title: existing == null ? l10n.financeRecurringNew : l10n.financeRecurringEdit,
      children: [
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SundialTextField(
                key: const ValueKey('financeRecurringName'),
                label: l10n.financeRecurringName,
                controller: _name,
                autofocus: existing == null,
                textCapitalization: TextCapitalization.sentences,
                validator: (value) =>
                    value == null || value.trim().isEmpty ? l10n.financeRecurringNameRequired : null,
              ),
              const SizedBox(height: 14),
              SundialFieldLabel(l10n.financeDirection),
              SundialSegmented<FinanceDirection>(
                segments: [
                  SundialSegment(value: FinanceDirection.expense, label: l10n.financeDirectionExpense),
                  SundialSegment(value: FinanceDirection.income, label: l10n.financeDirectionIncome),
                ],
                selected: _direction,
                onChanged: (value) => setState(() {
                  _direction = value;
                  // Categories are direction-specific; clear a stale pick.
                  _categoryId = null;
                }),
                compact: true,
              ),
              const SizedBox(height: 14),
              SundialSelectField(
                key: const ValueKey('financeRecurringAccount'),
                label: l10n.financeAccount,
                valueLabel: '${selectedAccount.name} · ${selectedAccount.currency}',
                leading: const Icon(Icons.account_balance_wallet_outlined),
                onTap: () => _pickAccount(accounts, selectedAccount),
              ),
              const SizedBox(height: 14),
              SundialFieldLabel(l10n.financeAmountType),
              SundialSegmented<FinanceAmountMode>(
                segments: [
                  SundialSegment(value: FinanceAmountMode.fixed, label: l10n.financeFixed),
                  SundialSegment(value: FinanceAmountMode.variable, label: l10n.financeVariable),
                ],
                selected: _amountMode,
                onChanged: (value) => setState(() {
                  _amountMode = value;
                  if (value == FinanceAmountMode.variable) _posting = FinancePosting.manual;
                }),
                compact: true,
              ),
              if (_amountMode == FinanceAmountMode.fixed) ...[
                const SizedBox(height: 12),
                CurrencyAmountField(
                  key: const ValueKey('financeRecurringFixedAmount'),
                  label: l10n.financeAmount,
                  controller: _amount,
                  currency: currency,
                  allowNegative: false,
                  validator: (value) => _validateAmount(value, currency),
                ),
              ] else ...[
                const SizedBox(height: 8),
                Text(l10n.financeVariableHint, style: SundialType.body(11.5, color: c.textSecondary)),
              ],
              const SizedBox(height: 14),
              SundialFieldLabel(l10n.financeRepeat),
              SundialSegmented<RecurrenceFrequency>(
                segments: [
                  SundialSegment(value: RecurrenceFrequency.monthly, label: l10n.financeRepeatMonthly),
                  SundialSegment(value: RecurrenceFrequency.weekly, label: l10n.financeRepeatWeekly),
                ],
                selected: _frequency,
                onChanged: (value) => setState(() {
                  _frequency = value;
                  _ruleTouched = true;
                }),
                compact: true,
              ),
              if (_frequency == RecurrenceFrequency.monthly) ...[
                const SizedBox(height: 12),
                SundialTextField(
                  key: const ValueKey('financeMonthDayField'),
                  label: l10n.financeMonthDay,
                  controller: _monthDay,
                  keyboardType: TextInputType.number,
                  validator: _validateMonthDay,
                  onChanged: (_) => setState(() => _ruleTouched = true),
                  helperText: l10n.financeClampHint,
                ),
              ] else ...[
                const SizedBox(height: 12),
                SundialSelectField(
                  key: const ValueKey('financeWeekdaySelect'),
                  label: l10n.financeWeekday,
                  valueLabel: shortWeekday(context, _weekday),
                  leading: const Icon(Icons.calendar_today_outlined),
                  onTap: _pickWeekday,
                ),
              ],
              const SizedBox(height: 14),
              SundialFieldLabel(l10n.financeWindow),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SundialSegmented<FinanceWindowMode>(
                  segments: [
                    SundialSegment(value: FinanceWindowMode.none, label: l10n.financeWindowNone),
                    SundialSegment(value: FinanceWindowMode.dayOfMonth, label: l10n.financeWindowDayOfMonth),
                    SundialSegment(value: FinanceWindowMode.daysAfter, label: l10n.financeWindowDaysAfter),
                  ],
                  selected: _windowMode,
                  onChanged: (value) => setState(() => _windowMode = value),
                  compact: true,
                ),
              ),
              if (_windowMode == FinanceWindowMode.dayOfMonth) ...[
                const SizedBox(height: 12),
                SundialTextField(
                  key: const ValueKey('financePayByDayField'),
                  label: l10n.financePayByDay,
                  controller: _payByDay,
                  keyboardType: TextInputType.number,
                  validator: _validatePayByDay,
                  onChanged: (_) => setState(() {}),
                ),
              ] else if (_windowMode == FinanceWindowMode.daysAfter) ...[
                const SizedBox(height: 12),
                SundialTextField(
                  key: const ValueKey('financeWindowDaysField'),
                  label: l10n.financeWindowDays,
                  controller: _windowDays,
                  keyboardType: TextInputType.number,
                  validator: _validateWindowDays,
                  onChanged: (_) => setState(() {}),
                  helperText: l10n.financeWindowDaysHint,
                ),
              ],
              if (previewRanges.isNotEmpty) ...[
                const SizedBox(height: 14),
                SundialFieldLabel(l10n.financePreview),
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  decoration: BoxDecoration(
                    color: c.surfaceAlt,
                    borderRadius: BorderRadius.circular(SundialRadii.md),
                    border: Border.all(color: c.border),
                  ),
                  child: Text(
                    l10n.financePreviewText(previewRanges.join(' · ')),
                    style: SundialType.body(12.5, color: c.text),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              SundialFieldLabel(l10n.financePosting),
              _PostingSegmented(
                value: _posting,
                autoEnabled: _amountMode == FinanceAmountMode.fixed,
                onChanged: (value) => setState(() => _posting = value),
              ),
              if (_amountMode == FinanceAmountMode.variable) ...[
                const SizedBox(height: 6),
                Text(l10n.financeAutoNeedsFixed, style: SundialType.body(11.5, color: c.textTertiary)),
              ],
              const SizedBox(height: 14),
              SundialFieldLabel(l10n.financeReminders),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final days in reminderDays)
                    _ReminderChip(
                      label: l10n.financeReminderDaysBefore(days),
                      selected: _reminders.contains(days),
                      onTap: () => setState(() {
                        if (!_reminders.remove(days)) _reminders.add(days);
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              SundialSelectField(
                key: const ValueKey('financeRecurringCategory'),
                label: l10n.financeCategory,
                valueLabel: selectedCategoryName ?? l10n.financeCategoryNone,
                leading: const Icon(Icons.category_outlined),
                onTap: () => _pickCategory(matching),
              ),
              const SizedBox(height: 12),
              SundialTextField(
                key: const ValueKey('financeRecurringPayee'),
                label: l10n.financePayee,
                controller: _payee,
                textCapitalization: TextCapitalization.sentences,
              ),
              const SizedBox(height: 12),
              SundialFieldLabel(l10n.financeNotes),
              TextField(
                key: const ValueKey('financeRecurringNotes'),
                controller: _notes,
                maxLines: 2,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(),
              ),
              const SizedBox(height: 22),
              FilledButton(
                key: const ValueKey('financeSaveRecurringButton'),
                onPressed: _saving ? null : _save,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(existing == null ? l10n.financeCreateRecurring : l10n.financeSaveChanges),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _pickAccount(List<FinanceAccount> accounts, FinanceAccount? selected) async {
    final l10n = context.l10n;
    final picked = await showSundialSelectSheet<String>(
      context: context,
      title: l10n.financeAccount,
      selected: selected?.id ?? '',
      options: [
        for (final account in accounts)
          SundialSelectOption(value: account.id, label: account.name, subtitle: account.currency),
      ],
    );
    if (picked == null || !mounted) return;
    setState(() => _accountId = picked);
  }

  Future<void> _pickWeekday() async {
    final l10n = context.l10n;
    final options = [
      for (var day = 1; day <= 7; day++) SundialSelectOption(value: day, label: shortWeekday(context, day)),
    ];
    final picked = await showSundialSelectSheet<int>(
      context: context,
      title: l10n.financeWeekday,
      selected: _weekday,
      options: options,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _weekday = picked;
      _ruleTouched = true;
    });
  }

  Future<void> _pickCategory(List<FinanceCategory> matching) async {
    final l10n = context.l10n;
    final picked = await showSundialSelectSheet<String>(
      context: context,
      title: l10n.financeCategory,
      selected: _categoryId ?? '',
      options: [
        SundialSelectOption(value: '', label: l10n.financeCategoryNone),
        for (final category in matching) SundialSelectOption(value: category.id, label: category.name),
      ],
    );
    if (picked == null || !mounted) return;
    setState(() => _categoryId = picked.isEmpty ? null : picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final l10n = context.l10n;
    final accounts = ref.read(financeAccountsProvider).value ?? const <FinanceAccount>[];
    final account = _resolveAccount(accounts);
    if (account == null) return;
    final existing = widget.template;
    final currency = existing != null && existing.accountId == account.id
        ? existing.currency
        : account.currency;
    final rule = _currentRule();
    final window = _currentWindow();
    if (rule == null || window == null) return;
    int? fixedMinor;
    if (_amountMode == FinanceAmountMode.fixed) {
      try {
        fixedMinor = Money.parse(_amount.text.trim(), currency: currency).minor;
      } on FormatException {
        return;
      }
      if (fixedMinor <= 0) return;
    }
    setState(() => _saving = true);
    final now = DateTime.now().toUtc();
    final template = FinanceRecurring(
      id: existing?.id ?? const Uuid().v4(),
      name: _name.text.trim(),
      direction: _direction,
      accountId: account.id,
      currency: account.currency.toUpperCase(),
      amountMode: _amountMode,
      fixedAmountMinor: fixedMinor,
      categoryId: _categoryId,
      payee: _payee.text.trim(),
      schedule: FinanceSchedule(recurrence: rule, anchor: _startDate, window: window),
      posting: _amountMode == FinanceAmountMode.variable ? FinancePosting.manual : _posting,
      reminderOffsets: _reminders.toList()..sort(),
      startDate: _startDate,
      active: existing?.active ?? true,
      notes: _notes.text.trim(),
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );
    final repository = ref.read(financeRepositoryProvider);
    final clockNow = ref.read(nowProvider);
    final today = localDateAt(clockNow, ref.read(deviceTimeZoneProvider));
    final stamp = clockNow.toUtc();
    try {
      await repository.saveRecurring(template, today: today);
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      playUiSound(context, UiSound.error);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.financeCouldNotSave('$error'))));
      return;
    }
    try {
      await repository.autoPostDue(today: today, now: stamp);
    } catch (_) {
      // The template is saved; the next Finance open retries maintenance.
    }
    if (!mounted) return;
    playUiSound(context, UiSound.confirm);
    Navigator.of(context).pop(true);
  }
}

/// Manual/Auto switch that can visibly disable Auto for a variable amount.
/// [SundialSegmented] has no disabled option and lives outside this feature's
/// file ownership, so the two choices mirror its pill styling here.
class _PostingSegmented extends StatelessWidget {
  const _PostingSegmented({required this.value, required this.autoEnabled, required this.onChanged});

  final FinancePosting value;
  final bool autoEnabled;
  final ValueChanged<FinancePosting> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final l10n = context.l10n;
    Widget segment(FinancePosting option, String label, {required bool enabled}) {
      final selected = option == value;
      return Semantics(
        button: true,
        enabled: enabled,
        selected: selected,
        child: Opacity(
          opacity: enabled ? 1 : 0.45,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: enabled
                ? () {
                    playUiSound(context, UiSound.select);
                    onChanged(option);
                  }
                : null,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 170),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
              decoration: BoxDecoration(
                color: selected ? c.surface : Colors.transparent,
                borderRadius: BorderRadius.circular(SundialRadii.pill),
                boxShadow: selected
                    ? [BoxShadow(color: c.shadow, blurRadius: 8, offset: const Offset(0, 2))]
                    : null,
              ),
              child: Text(
                label,
                style: SundialType.label(
                  12.5,
                  color: selected
                      ? c.text
                      : enabled
                      ? c.textSecondary
                      : c.textTertiary,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: c.surfaceAlt,
        borderRadius: BorderRadius.circular(SundialRadii.pill),
        border: Border.all(color: c.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          segment(FinancePosting.manual, l10n.financePostingManual, enabled: true),
          segment(FinancePosting.auto, l10n.financePostingAuto, enabled: autoEnabled),
        ],
      ),
    );
  }
}

class _ReminderChip extends StatelessWidget {
  const _ReminderChip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      semanticButton: true,
      semanticSelected: selected,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? c.accentSoft : c.surfaceAlt,
          borderRadius: BorderRadius.circular(SundialRadii.pill),
          border: Border.all(color: selected ? c.accent.withValues(alpha: 0.5) : c.border),
        ),
        child: Text(label, style: SundialType.label(11.5, color: selected ? c.accent : c.textSecondary)),
      ),
    );
  }
}

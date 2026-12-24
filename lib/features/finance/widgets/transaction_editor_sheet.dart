import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:uuid/uuid.dart';

import '../../../core/i18n/date_labels.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/sound/sound_service.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../models/finance.dart';
import '../../../state/providers.dart';
import '../../../state/settings_controller.dart';
import 'currency_amount_field.dart';

/// Opens the ledger transaction editor for one account.
///
/// Passing [transaction] edits the existing row in place (same id, upsert on
/// save); without one the sheet adds a new movement. Returns `true` after a
/// successful save so a detail page can confirm it.
Future<bool?> showTransactionEditor(
  BuildContext context, {
  required FinanceAccount account,
  FinanceTransaction? transaction,
}) {
  return showAppSheet<bool>(
    context: context,
    builder: (_) => TransactionEditorSheet(account: account, transaction: transaction),
  );
}

class TransactionEditorSheet extends ConsumerStatefulWidget {
  const TransactionEditorSheet({super.key, required this.account, this.transaction});

  final FinanceAccount account;
  final FinanceTransaction? transaction;

  @override
  ConsumerState<TransactionEditorSheet> createState() => _TransactionEditorSheetState();
}

class _TransactionEditorSheetState extends ConsumerState<TransactionEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amount;
  late final TextEditingController _payee;
  late final TextEditingController _notes;
  late FinanceDirection _direction;
  late LocalDate _date;
  String? _categoryId;
  bool _saving = false;

  String get _currency => widget.transaction?.currency ?? widget.account.currency;

  @override
  void initState() {
    super.initState();
    final existing = widget.transaction;
    _direction = existing?.direction ?? FinanceDirection.expense;
    _date = existing?.date ?? localDateAt(ref.read(nowProvider), ref.read(deviceTimeZoneProvider));
    _categoryId = existing?.categoryId;
    _amount = TextEditingController(
      text: existing == null ? '' : Money(existing.amountMinor, existing.currency).format(withCode: false),
    );
    _payee = TextEditingController(text: existing?.payee ?? '');
    _notes = TextEditingController(text: existing?.notes ?? '');
  }

  @override
  void dispose() {
    _amount.dispose();
    _payee.dispose();
    _notes.dispose();
    super.dispose();
  }

  String? _validateAmount(String? value) {
    final l10n = context.l10n;
    final text = (value ?? '').trim();
    if (text.isEmpty) return l10n.financeAmountInvalid;
    try {
      final parsed = Money.parse(text, currency: _currency);
      if (parsed.minor <= 0) return l10n.financeAmountPositive;
    } on FormatException {
      return l10n.financeAmountInvalid;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final existing = widget.transaction;
    final categories = ref.watch(financeCategoriesProvider).value ?? const <FinanceCategory>[];
    final matching = [
      for (final category in categories)
        if (category.direction == _direction) category,
    ];
    String? selectedCategoryName;
    for (final category in matching) {
      if (category.id == _categoryId) selectedCategoryName = category.name;
    }
    return AppSheet(
      title: existing == null ? l10n.financeAddTransaction : l10n.financeEditTransaction,
      children: [
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SundialFieldLabel(l10n.financeDirection),
              SundialSegmented<FinanceDirection>(
                segments: [
                  SundialSegment(value: FinanceDirection.expense, label: l10n.financeDirectionExpense),
                  SundialSegment(value: FinanceDirection.income, label: l10n.financeDirectionIncome),
                ],
                selected: _direction,
                onChanged: (value) => setState(() {
                  _direction = value;
                  // Categories are direction-specific; keep the picker honest
                  // when the user switches sides of the ledger.
                  _categoryId = null;
                }),
                compact: true,
              ),
              const SizedBox(height: 14),
              CurrencyAmountField(
                key: const ValueKey('financeTransactionAmount'),
                label: l10n.financeAmount,
                controller: _amount,
                currency: _currency,
                allowNegative: false,
                autofocus: existing == null,
                validator: _validateAmount,
              ),
              const SizedBox(height: 12),
              SundialDateField(
                label: l10n.financeDate,
                valueLabel: formatFullDate(context, _date.toDateTime()),
                onTap: _pickDate,
              ),
              const SizedBox(height: 12),
              SundialTextField(
                key: const ValueKey('financeTransactionPayee'),
                label: l10n.financePayee,
                controller: _payee,
                textCapitalization: TextCapitalization.sentences,
              ),
              const SizedBox(height: 12),
              SundialSelectField(
                label: l10n.financeCategory,
                valueLabel: selectedCategoryName ?? l10n.financeCategoryNone,
                leading: const Icon(Icons.category_outlined),
                onTap: () => _pickCategory(matching),
              ),
              const SizedBox(height: 12),
              SundialFieldLabel(l10n.financeNotes),
              TextField(
                controller: _notes,
                maxLines: 2,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(),
              ),
              const SizedBox(height: 22),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(l10n.financeSaveTransaction),
                ),
              ),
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

  Future<FxSnapshot?> _resolveFxSnapshot({
    required String currency,
    required LocalDate date,
    required int amountMinor,
    required String displayCurrency,
  }) async {
    try {
      final resolution = await ref
          .read(fxRateServiceProvider)
          .resolve(base: currency, quote: displayCurrency, date: date, allowNetwork: true);
      if (resolution == null) return null;
      final converted = ExchangeRate.parse(resolution.rateText)
          .convert(amountMinor, fromCurrency: currency, toCurrency: displayCurrency);
      return FxSnapshot(
        rateText: resolution.rateText,
        rateDate: resolution.actualDate,
        source: resolution.source,
        convertedMinor: converted,
        displayCurrency: displayCurrency,
      );
    } catch (_) {
      // A movement without a rate still saves; the snapshot stays null.
      return null;
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    int amountMinor;
    try {
      amountMinor = Money.parse(_amount.text, currency: _currency).minor;
    } on FormatException {
      // Validation should have caught it already; never throw out of a form.
      return;
    }
    if (amountMinor <= 0) return;
    final l10n = context.l10n;
    setState(() => _saving = true);
    final existing = widget.transaction;
    final now = DateTime.now().toUtc();
    final settings = ref.read(settingsProvider);
    final display = settings.financeDisplayCurrency;
    final fxOn = settings.financeFxEnabled && settings.onlineEnabled;
    final currency = widget.account.currency;
    final previous = existing?.fx;
    FxSnapshot? fx;
    if (existing == null || previous == null) {
      // New movement, or one saved before snapshots existed: record the rate
      // the same way receipt capture does when exchange rates are on.
      if (fxOn && currency != display) {
        fx = await _resolveFxSnapshot(
          currency: currency,
          date: _date,
          amountMinor: amountMinor,
          displayCurrency: display,
        );
      }
    } else if (fxOn && (_date != existing.date || existing.currency != currency)) {
      // The saved rate belongs to another date or currency; resolve a fresh
      // one. If none is available the row saves without a stale snapshot.
      fx = await _resolveFxSnapshot(
        currency: currency,
        date: _date,
        amountMinor: amountMinor,
        displayCurrency: display,
      );
    } else {
      // Editing preserves the immutable snapshot; only an amount change needs
      // the stored converted figure recomputed from the saved rate, rounded
      // once like the original conversion.
      fx = previous;
      if (existing.amountMinor != amountMinor) {
        fx = FxSnapshot(
          rateText: previous.rateText,
          rateDate: previous.rateDate,
          source: previous.source,
          convertedMinor: ExchangeRate.parse(previous.rateText)
              .convert(amountMinor, fromCurrency: existing.currency, toCurrency: previous.displayCurrency),
          displayCurrency: previous.displayCurrency,
        );
      }
    }
    final transaction = FinanceTransaction(
      id: existing?.id ?? const Uuid().v4(),
      accountId: widget.account.id,
      date: _date,
      direction: _direction,
      amountMinor: amountMinor,
      currency: widget.account.currency,
      categoryId: _categoryId,
      payee: _payee.text.trim(),
      notes: _notes.text.trim(),
      recurringId: existing?.recurringId,
      occurrenceDate: existing?.occurrenceDate,
      transferGroupId: existing?.transferGroupId,
      attachmentMediaId: existing?.attachmentMediaId,
      fx: fx,
      postedLate: existing?.postedLate ?? false,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );
    try {
      await ref.read(financeRepositoryProvider).saveTransaction(transaction);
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
}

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

/// Opens the ledger transaction editor for one account.
Future<void> showTransactionEditor(BuildContext context, {required FinanceAccount account}) {
  return showAppSheet<void>(
    context: context,
    builder: (_) => TransactionEditorSheet(account: account),
  );
}

class TransactionEditorSheet extends ConsumerStatefulWidget {
  const TransactionEditorSheet({super.key, required this.account});

  final FinanceAccount account;

  @override
  ConsumerState<TransactionEditorSheet> createState() => _TransactionEditorSheetState();
}

class _TransactionEditorSheetState extends ConsumerState<TransactionEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _payee = TextEditingController();
  final _notes = TextEditingController();
  FinanceDirection _direction = FinanceDirection.expense;
  late LocalDate _date;
  String? _categoryId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _date = localDateAt(ref.read(nowProvider), ref.read(deviceTimeZoneProvider));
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
      final parsed = Money.parse(text, currency: widget.account.currency);
      if (parsed.minor <= 0) return l10n.financeAmountPositive;
    } on FormatException {
      return l10n.financeAmountInvalid;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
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
      title: l10n.financeAddTransaction,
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
              SundialTextField(
                key: const ValueKey('financeTransactionAmount'),
                label: l10n.financeAmount,
                controller: _amount,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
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

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    int amountMinor;
    try {
      amountMinor = Money.parse(_amount.text, currency: widget.account.currency).minor;
    } on FormatException {
      // Validation should have caught it already; never throw out of a form.
      return;
    }
    if (amountMinor <= 0) return;
    final l10n = context.l10n;
    setState(() => _saving = true);
    final now = DateTime.now().toUtc();
    final transaction = FinanceTransaction(
      id: const Uuid().v4(),
      accountId: widget.account.id,
      date: _date,
      direction: _direction,
      amountMinor: amountMinor,
      currency: widget.account.currency,
      categoryId: _categoryId,
      payee: _payee.text.trim(),
      notes: _notes.text.trim(),
      createdAt: now,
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
    Navigator.of(context).pop();
  }
}

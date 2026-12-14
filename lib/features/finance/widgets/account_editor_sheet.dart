import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:uuid/uuid.dart';

import '../../../core/i18n/date_labels.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/sound/sound_service.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../data/currency_catalog.dart';
import '../../../models/finance.dart';
import '../../../state/providers.dart';
import '../../../theme/app_colors.dart';
import 'account_visuals.dart';
import 'currency_picker_sheet.dart';

/// Opens the account editor. Returns `true` when the account was archived or
/// deleted, so an already-open detail page can close itself behind the sheet.
Future<bool?> showAccountEditor(BuildContext context, {FinanceAccount? account}) {
  return showAppSheet<bool>(
    context: context,
    builder: (_) => AccountEditorSheet(account: account),
  );
}

class AccountEditorSheet extends ConsumerStatefulWidget {
  const AccountEditorSheet({super.key, this.account});

  final FinanceAccount? account;

  @override
  ConsumerState<AccountEditorSheet> createState() => _AccountEditorSheetState();
}

class _AccountEditorSheetState extends ConsumerState<AccountEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _balance;
  late final TextEditingController _institution;
  late final TextEditingController _notes;
  late FinanceAccountKind _kind;
  late String _currency;
  late LocalDate _openingDate;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.account;
    final today = localDateAt(ref.read(nowProvider), ref.read(deviceTimeZoneProvider));
    _name = TextEditingController(text: existing?.name ?? '');
    _institution = TextEditingController(text: existing?.institution ?? '');
    _notes = TextEditingController(text: existing?.notes ?? '');
    _balance = TextEditingController(
      text: existing == null
          ? ''
          : Money(existing.openingBalanceMinor, existing.currency).format(withCode: false),
    );
    _kind = existing?.kind ?? FinanceAccountKind.bank;
    _currency = existing?.currency ?? 'USD';
    _openingDate = existing?.openingDate ?? today;
  }

  @override
  void dispose() {
    _name.dispose();
    _balance.dispose();
    _institution.dispose();
    _notes.dispose();
    super.dispose();
  }

  String get _currencyLabel {
    final info = currencyInfoFor(_currency);
    return info == null ? _currency : '${info.code} · ${info.name}';
  }

  String? _validateBalance(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return null;
    try {
      Money.parse(text, currency: _currency);
    } on FormatException {
      return context.l10n.financeAmountInvalid;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.mc;
    final existing = widget.account;
    return AppSheet(
      title: existing == null ? l10n.financeNewAccount : l10n.financeEditAccount,
      children: [
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SundialTextField(
                key: const ValueKey('financeAccountName'),
                label: l10n.financeAccountName,
                controller: _name,
                autofocus: existing == null,
                textCapitalization: TextCapitalization.sentences,
                validator: (value) => value == null || value.trim().isEmpty ? l10n.financeNameRequired : null,
              ),
              const SizedBox(height: 14),
              SundialFieldLabel(l10n.financeKind),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SundialSegmented<FinanceAccountKind>(
                  segments: [
                    for (final kind in FinanceAccountKind.values)
                      SundialSegment(value: kind, label: financeKindLabel(context, kind)),
                  ],
                  selected: _kind,
                  onChanged: (value) => setState(() => _kind = value),
                  compact: true,
                ),
              ),
              const SizedBox(height: 14),
              SundialSelectField(
                key: const ValueKey('financeCurrencySelect'),
                label: l10n.financeCurrency,
                valueLabel: _currencyLabel,
                leading: const Icon(Icons.currency_exchange),
                onTap: _pickCurrency,
              ),
              const SizedBox(height: 14),
              SundialTextField(
                key: const ValueKey('financeOpeningBalance'),
                label: l10n.financeOpeningBalance,
                controller: _balance,
                hintText: '0.00',
                keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                validator: _validateBalance,
              ),
              const SizedBox(height: 12),
              SundialDateField(
                label: l10n.financeOpeningDate,
                valueLabel: formatFullDate(context, _openingDate.toDateTime()),
                onTap: _pickDate,
              ),
              const SizedBox(height: 12),
              SundialTextField(
                label: l10n.financeInstitution,
                controller: _institution,
                textCapitalization: TextCapitalization.words,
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
                      : Text(existing == null ? l10n.financeCreateAccount : l10n.financeSaveAccount),
                ),
              ),
              if (existing != null) ...[
                const SizedBox(height: 4),
                TextButton.icon(
                  onPressed: _saving ? null : _toggleArchived,
                  icon: Icon(
                    existing.isArchived ? Icons.unarchive_outlined : Icons.archive_outlined,
                    size: 18,
                  ),
                  label: Text(existing.isArchived ? l10n.financeUnarchive : l10n.financeArchive),
                ),
                TextButton.icon(
                  onPressed: _saving ? null : _delete,
                  style: TextButton.styleFrom(foregroundColor: c.danger),
                  icon: Icon(Icons.delete_outline, size: 18, color: c.danger),
                  label: Text(l10n.financeDeleteAccount),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _pickCurrency() async {
    final picked = await showCurrencyPicker(context, selected: _currency);
    if (picked == null || !mounted) return;
    setState(() => _currency = picked.toUpperCase());
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _openingDate.toDateTime(),
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    setState(() => _openingDate = LocalDate.fromDateTime(picked));
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final l10n = context.l10n;
    final openingText = _balance.text.trim();
    int openingMinor;
    try {
      openingMinor = openingText.isEmpty ? 0 : Money.parse(openingText, currency: _currency).minor;
    } on FormatException {
      // The validator already covers this, but never let a bad string escape.
      return;
    }
    setState(() => _saving = true);
    final existing = widget.account;
    final now = DateTime.now().toUtc();
    final account = FinanceAccount(
      id: existing?.id ?? const Uuid().v4(),
      name: _name.text.trim(),
      kind: _kind,
      currency: _currency.toUpperCase(),
      openingBalanceMinor: openingMinor,
      openingDate: _openingDate,
      institution: _institution.text.trim(),
      icon: existing?.icon ?? _kind.name,
      colorValue: existing?.colorValue,
      position: existing?.position ?? 0,
      notes: _notes.text.trim(),
      archivedAt: existing?.archivedAt,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );
    try {
      await ref.read(financeRepositoryProvider).saveAccount(account);
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      playUiSound(context, UiSound.error);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.financeCouldNotSave('$error'))));
      return;
    }
    if (!mounted) return;
    playUiSound(context, UiSound.confirm);
    Navigator.of(context).pop(false);
  }

  Future<void> _toggleArchived() async {
    final existing = widget.account;
    if (existing == null) return;
    final l10n = context.l10n;
    final archive = !existing.isArchived;
    setState(() => _saving = true);
    try {
      await ref.read(financeRepositoryProvider).setAccountArchived(existing.id, archived: archive);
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

  Future<void> _delete() async {
    final existing = widget.account;
    if (existing == null) return;
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.financeDeleteAccountQuestion(existing.name)),
        content: Text(l10n.financeDeleteAccountBody),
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
    if (confirmed != true || !mounted) return;
    setState(() => _saving = true);
    try {
      await ref.read(financeRepositoryProvider).deleteAccount(existing.id);
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      playUiSound(context, UiSound.error);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.financeCouldNotDelete('$error'))));
      return;
    }
    if (!mounted) return;
    playUiSound(context, UiSound.remove);
    Navigator.of(context).pop(true);
  }
}

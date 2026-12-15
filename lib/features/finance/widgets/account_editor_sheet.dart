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
import 'currency_amount_field.dart';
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
  late final TextEditingController _creditLimit;
  late final TextEditingController _statementDay;
  late final TextEditingController _paymentDays;
  late final TextEditingController _walletNetwork;
  late final TextEditingController _walletAddress;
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
    _kind = existing?.kind ?? FinanceAccountKind.bank;
    _currency = existing?.currency ?? 'USD';
    _name = TextEditingController(text: existing?.name ?? '');
    _institution = TextEditingController(text: existing?.institution ?? '');
    _notes = TextEditingController(text: existing?.notes ?? '');
    final openingMinor = existing == null
        ? null
        : (_kind == FinanceAccountKind.card
              ? existing.openingBalanceMinor.abs()
              : existing.openingBalanceMinor);
    _balance = TextEditingController(
      text: openingMinor == null ? '' : Money(openingMinor, existing!.currency).format(withCode: false),
    );
    _creditLimit = TextEditingController(
      text: existing?.creditLimitMinor == null
          ? ''
          : Money(existing!.creditLimitMinor!, existing.currency).format(withCode: false),
    );
    _statementDay = TextEditingController(text: existing?.statementDay?.toString() ?? '');
    _paymentDays = TextEditingController(text: existing?.paymentDays?.toString() ?? '');
    _walletNetwork = TextEditingController(text: existing?.walletNetwork ?? '');
    _walletAddress = TextEditingController(text: existing?.walletAddress ?? '');
    _openingDate = existing?.openingDate ?? today;
  }

  @override
  void dispose() {
    _name.dispose();
    _balance.dispose();
    _creditLimit.dispose();
    _statementDay.dispose();
    _paymentDays.dispose();
    _walletNetwork.dispose();
    _walletAddress.dispose();
    _institution.dispose();
    _notes.dispose();
    super.dispose();
  }

  String get _currencyLabel {
    final info = currencyInfoFor(_currency);
    return info == null ? _currency : '${info.code} · ${info.name}';
  }

  String _zeroHint(String currency) {
    final exponent = minorUnitsFor(currency);
    return exponent == 0 ? '0' : '0.${'0' * exponent}';
  }

  String _openingLabel(AppLocalizations l10n) => switch (_kind) {
    FinanceAccountKind.card => l10n.financeOpeningBalanceOwed,
    FinanceAccountKind.crypto => l10n.financeOpeningQuantity,
    _ => l10n.financeOpeningBalance,
  };

  String? _validateOpening(String? value) {
    final l10n = context.l10n;
    final text = (value ?? '').trim();
    if (text.isEmpty) return null;
    try {
      final parsed = Money.parse(text, currency: _currency);
      if ((_kind == FinanceAccountKind.card || _kind == FinanceAccountKind.crypto) && parsed.minor < 0) {
        return l10n.financeAmountInvalid;
      }
    } on FormatException {
      return l10n.financeAmountInvalid;
    }
    return null;
  }

  String? _validateCreditLimit(String? value) {
    final l10n = context.l10n;
    final text = (value ?? '').trim();
    if (text.isEmpty) return null;
    try {
      final parsed = Money.parse(text, currency: _currency);
      if (parsed.minor < 0) return l10n.financeAmountInvalid;
    } on FormatException {
      return l10n.financeAmountInvalid;
    }
    return null;
  }

  String? _validateStatementDay(String? value) {
    if (_kind != FinanceAccountKind.card) return null;
    final l10n = context.l10n;
    final text = (value ?? '').trim();
    final other = _paymentDays.text.trim();
    if (text.isEmpty) {
      if (other.isNotEmpty) {
        final otherDays = int.tryParse(other);
        if (otherDays != null && otherDays >= 1 && otherDays <= 60) {
          return l10n.financeCardTermsIncomplete;
        }
      }
      return null;
    }
    final day = int.tryParse(text);
    if (day == null || day < 1 || day > 31) return l10n.financeCardTermsInvalid;
    return null;
  }

  String? _validatePaymentDays(String? value) {
    if (_kind != FinanceAccountKind.card) return null;
    final l10n = context.l10n;
    final text = (value ?? '').trim();
    final other = _statementDay.text.trim();
    if (text.isEmpty) {
      if (other.isNotEmpty) {
        final otherDay = int.tryParse(other);
        if (otherDay != null && otherDay >= 1 && otherDay <= 31) {
          return l10n.financeCardTermsIncomplete;
        }
      }
      return null;
    }
    final days = int.tryParse(text);
    if (days == null || days < 1 || days > 60) return l10n.financeCardTermsInvalid;
    return null;
  }

  void _selectKind(FinanceAccountKind kind) {
    setState(() {
      _kind = kind;
      if (kind == FinanceAccountKind.crypto) {
        if (!isCryptoCurrency(_currency)) _currency = 'BTC';
      } else if (isCryptoCurrency(_currency)) {
        _currency = 'USD';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.mc;
    final existing = widget.account;
    final nonNegativeOpening = _kind == FinanceAccountKind.card || _kind == FinanceAccountKind.crypto;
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
                  onChanged: _selectKind,
                  compact: true,
                ),
              ),
              const SizedBox(height: 14),
              SundialSelectField(
                key: const ValueKey('financeCurrencySelect'),
                label: _kind == FinanceAccountKind.crypto ? l10n.financeCryptoAsset : l10n.financeCurrency,
                valueLabel: _currencyLabel,
                leading: const Icon(Icons.currency_exchange),
                onTap: _pickCurrency,
              ),
              const SizedBox(height: 14),
              CurrencyAmountField(
                key: const ValueKey('financeOpeningBalance'),
                label: _openingLabel(l10n),
                controller: _balance,
                currency: _currency,
                allowNegative: !nonNegativeOpening,
                hintText: _zeroHint(_currency),
                validator: _validateOpening,
              ),
              if (_kind == FinanceAccountKind.card) ...[
                const SizedBox(height: 12),
                CurrencyAmountField(
                  key: const ValueKey('financeCreditLimit'),
                  label: l10n.financeCreditLimit,
                  controller: _creditLimit,
                  currency: _currency,
                  allowNegative: false,
                  hintText: l10n.financeCreditLimitHint,
                  validator: _validateCreditLimit,
                ),
                const SizedBox(height: 12),
                SundialTextField(
                  key: const ValueKey('financeStatementDay'),
                  label: l10n.financeStatementDay,
                  controller: _statementDay,
                  hintText: l10n.financeStatementDayHint,
                  keyboardType: TextInputType.number,
                  validator: _validateStatementDay,
                ),
                const SizedBox(height: 12),
                SundialTextField(
                  key: const ValueKey('financePaymentDays'),
                  label: l10n.financePaymentDays,
                  controller: _paymentDays,
                  hintText: l10n.financePaymentDaysHint,
                  keyboardType: TextInputType.number,
                  validator: _validatePaymentDays,
                ),
              ],
              if (_kind == FinanceAccountKind.crypto) ...[
                const SizedBox(height: 12),
                SundialTextField(
                  key: const ValueKey('financeWalletNetwork'),
                  label: l10n.financeWalletNetwork,
                  hintText: l10n.financeWalletNetworkHint,
                  controller: _walletNetwork,
                  textCapitalization: TextCapitalization.words,
                ),
                const SizedBox(height: 12),
                SundialFieldLabel(l10n.financeWalletAddress),
                Semantics(
                  label: l10n.financeWalletAddress,
                  child: TextField(
                    key: const ValueKey('financeWalletAddress'),
                    controller: _walletAddress,
                    autocorrect: false,
                    enableSuggestions: false,
                    textInputAction: TextInputAction.done,
                    decoration: InputDecoration(hintText: l10n.financeWalletAddressHint),
                  ),
                ),
              ],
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
    final kinds = _kind == FinanceAccountKind.crypto
        ? const {CurrencyKind.crypto}
        : const {CurrencyKind.fiat, CurrencyKind.metal};
    final picked = await showCurrencyPicker(context, selected: _currency, kinds: kinds);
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
    final currency = _currency.toUpperCase();
    final openingText = _balance.text.trim();
    int openingValue;
    try {
      openingValue = openingText.isEmpty ? 0 : Money.parse(openingText, currency: currency).minor;
    } on FormatException {
      // The validator already covers this, but never let a bad string escape.
      return;
    }
    if ((_kind == FinanceAccountKind.card || _kind == FinanceAccountKind.crypto) && openingValue < 0) {
      return;
    }
    // A card starts owed: the editor asks for the positive amount owed and the
    // ledger stores it as a negative balance anchor.
    final openingMinor = _kind == FinanceAccountKind.card ? -openingValue : openingValue;
    int? creditLimitMinor;
    int? statementDay;
    int? paymentDays;
    if (_kind == FinanceAccountKind.card) {
      final limitText = _creditLimit.text.trim();
      if (limitText.isNotEmpty) {
        try {
          final parsed = Money.parse(limitText, currency: currency).minor;
          if (parsed < 0) return;
          creditLimitMinor = parsed;
        } on FormatException {
          return;
        }
      }
      final dayText = _statementDay.text.trim();
      final daysText = _paymentDays.text.trim();
      if (dayText.isNotEmpty || daysText.isNotEmpty) {
        if (dayText.isEmpty || daysText.isEmpty) return;
        final day = int.tryParse(dayText);
        final days = int.tryParse(daysText);
        if (day == null || day < 1 || day > 31 || days == null || days < 1 || days > 60) return;
        statementDay = day;
        paymentDays = days;
      }
    }
    String? walletNetwork;
    String? walletAddress;
    if (_kind == FinanceAccountKind.crypto) {
      final network = _walletNetwork.text.trim();
      if (network.isNotEmpty) walletNetwork = network;
      final address = _walletAddress.text.trim();
      if (address.isNotEmpty) walletAddress = address;
    }
    setState(() => _saving = true);
    final existing = widget.account;
    final now = DateTime.now().toUtc();
    final account = FinanceAccount(
      id: existing?.id ?? const Uuid().v4(),
      name: _name.text.trim(),
      kind: _kind,
      currency: currency,
      openingBalanceMinor: openingMinor,
      openingDate: _openingDate,
      institution: _institution.text.trim(),
      icon: existing?.icon ?? _kind.name,
      colorValue: existing?.colorValue,
      position: existing?.position ?? 0,
      notes: _notes.text.trim(),
      creditLimitMinor: _kind == FinanceAccountKind.card ? creditLimitMinor : null,
      statementDay: _kind == FinanceAccountKind.card ? statementDay : null,
      paymentDays: _kind == FinanceAccountKind.card ? paymentDays : null,
      walletAddress: _kind == FinanceAccountKind.crypto ? walletAddress : null,
      walletNetwork: _kind == FinanceAccountKind.crypto ? walletNetwork : null,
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

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sundial_core/sundial_core.dart';
import 'package:uuid/uuid.dart';

import '../../../core/i18n/date_labels.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/sound/sound_service.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../models/finance.dart';
import '../../../state/providers.dart';
import '../../../state/settings_controller.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_radii.dart';
import '../../../theme/app_typography.dart';
import 'account_visuals.dart';
import 'sensitive_amount.dart';

/// Opens the transfer sheet. [fromAccountId] or [toAccountId] preselect one
/// side (the account page passes From; Pay card passes To) while both pickers
/// stay editable.
Future<bool?> showTransferSheet(
  BuildContext context, {
  String? fromAccountId,
  String? toAccountId,
  String? title,
}) {
  return showAppSheet<bool>(
    context: context,
    builder: (_) => TransferSheet(fromAccountId: fromAccountId, toAccountId: toAccountId, title: title),
  );
}

class TransferSheet extends ConsumerStatefulWidget {
  const TransferSheet({super.key, this.fromAccountId, this.toAccountId, this.title});

  final String? fromAccountId;
  final String? toAccountId;
  final String? title;

  @override
  ConsumerState<TransferSheet> createState() => _TransferSheetState();
}

class _TransferSheetState extends ConsumerState<TransferSheet> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _rate = TextEditingController();
  final _note = TextEditingController();
  late LocalDate _date;
  String? _fromId;
  String? _toId;
  bool _seeded = false;
  bool _saving = false;
  bool _rateEdited = false;

  @override
  void initState() {
    super.initState();
    _date = localDateAt(ref.read(nowProvider), ref.read(deviceTimeZoneProvider));
  }

  @override
  void dispose() {
    _amount.dispose();
    _rate.dispose();
    _note.dispose();
    super.dispose();
  }

  FinanceAccount? _find(List<FinanceAccount> accounts, String? id) {
    if (id == null) return null;
    for (final account in accounts) {
      if (account.id == id) return account;
    }
    return null;
  }

  void _seedSelection(List<FinanceAccount> accounts) {
    _seeded = true;
    FinanceAccount? from = _find(accounts, widget.fromAccountId);
    FinanceAccount? to = _find(accounts, widget.toAccountId);
    if (from == null && to == null) {
      if (accounts.isNotEmpty) from = accounts.first;
      final first = from;
      if (first != null && accounts.length > 1) {
        for (final account in accounts) {
          if (account.id != first.id) {
            to = account;
            break;
          }
        }
      }
    } else if (from == null) {
      final chosenTo = to;
      if (chosenTo != null) {
        for (final account in accounts) {
          if (account.id != chosenTo.id) {
            from = account;
            break;
          }
        }
      }
    } else if (to == null) {
      final chosenFrom = from;
      for (final account in accounts) {
        if (account.id != chosenFrom.id) {
          to = account;
          break;
        }
      }
    }
    _fromId = from?.id;
    _toId = to?.id;
  }

  String? _pairKey(FinanceAccount? from, FinanceAccount? to) {
    if (from == null || to == null) return null;
    return '${from.currency.toUpperCase()}->${to.currency.toUpperCase()}';
  }

  String _accountLabel(FinanceAccount? account) {
    if (account == null) return '—';
    return '${account.name} · ${account.currency}';
  }

  String? _validateAmount(String? value) {
    final l10n = context.l10n;
    final text = (value ?? '').trim();
    if (text.isEmpty) return l10n.financeAmountInvalid;
    final accounts = ref.read(financeAccountsProvider).value ?? const <FinanceAccount>[];
    final from = _find(accounts.where((account) => !account.isArchived).toList(growable: false), _fromId);
    if (from == null) return l10n.financeAmountInvalid;
    try {
      final parsed = Money.parse(text, currency: from.currency);
      if (parsed.minor <= 0) return l10n.financeAmountPositive;
    } on FormatException {
      return l10n.financeAmountInvalid;
    }
    return null;
  }

  String? _validateRate(String? value) {
    final l10n = context.l10n;
    final text = (value ?? '').trim();
    if (text.isEmpty) return l10n.financeTransferRateRequired;
    try {
      final rate = ExchangeRate.parse(text);
      if (!rate.isPositive) return l10n.financeTransferRateRequired;
    } on FormatException {
      return l10n.financeTransferRateRequired;
    }
    return null;
  }

  int? _parsedAmountMinor(FinanceAccount? from) {
    if (from == null) return null;
    final text = _amount.text.trim();
    if (text.isEmpty) return null;
    try {
      final parsed = Money.parse(text, currency: from.currency);
      return parsed.minor > 0 ? parsed.minor : null;
    } on FormatException {
      return null;
    }
  }

  ExchangeRate? _parsedRate() {
    final text = _rate.text.trim();
    if (text.isEmpty) return null;
    try {
      final rate = ExchangeRate.parse(text);
      return rate.isPositive ? rate : null;
    } on FormatException {
      return null;
    }
  }

  String _receivedLabel(FinanceAccount? from, FinanceAccount? to) {
    if (from == null || to == null) return '—';
    final fromMinor = _parsedAmountMinor(from);
    if (fromMinor == null) return '—';
    if (from.currency.toUpperCase() == to.currency.toUpperCase()) {
      return Money(fromMinor, to.currency).format();
    }
    final rate = _parsedRate();
    if (rate == null) return '—';
    try {
      final converted = rate.convert(fromMinor, fromCurrency: from.currency, toCurrency: to.currency);
      return Money(converted, to.currency).format();
    } on StateError {
      return '—';
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.mc;
    final title = widget.title ?? l10n.financeTransfer;
    final accountsState = ref.watch(financeAccountsProvider);
    if (accountsState.isLoading && !accountsState.hasValue) {
      return AppSheet(
        title: title,
        children: const [SizedBox(key: ValueKey('transferAccountsLoading'), height: 64)],
      );
    }
    final accounts = (accountsState.value ?? const <FinanceAccount>[])
        .where((account) => !account.isArchived)
        .toList(growable: false);
    if (!_seeded) _seedSelection(accounts);
    final from = _find(accounts, _fromId);
    final to = _find(accounts, _toId);
    final tooFew = accounts.length < 2;
    final sameAccount = from != null && to != null && from.id == to.id;
    final crossCurrency =
        from != null && to != null && from.currency.toUpperCase() != to.currency.toUpperCase();
    final receivedText = _receivedLabel(from, to);

    final settings = ref.watch(settingsProvider);
    final fxAvailable = settings.financeFxEnabled && settings.onlineEnabled;
    final fxAsync = crossCurrency && fxAvailable
        ? ref.watch(fxResolutionProvider((base: from.currency, quote: to.currency, date: _date)))
        : null;
    if (crossCurrency && fxAsync != null && fxAsync.hasValue) {
      final resolution = fxAsync.value;
      if (!_rateEdited && resolution != null && resolution.rateText != _rate.text) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || _rateEdited) return;
          if (_rate.text != resolution.rateText) {
            setState(() => _rate.text = resolution.rateText);
          }
        });
      }
    }

    return AppSheet(
      title: title,
      children: [
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (tooFew)
                SundialNotice(
                  key: const ValueKey('financeTransferNoTarget'),
                  tone: SundialNoticeTone.warning,
                  text: l10n.financeTransferNoTarget,
                ),
              SundialSelectField(
                key: const ValueKey('financeTransferFrom'),
                label: l10n.financeTransferFrom,
                valueLabel: _accountLabel(from),
                leading: const Icon(Icons.account_balance_wallet_outlined),
                onTap: accounts.isEmpty ? null : () => _pickAccount(accounts, from: true),
              ),
              const SizedBox(height: 14),
              SundialSelectField(
                key: const ValueKey('financeTransferTo'),
                label: l10n.financeTransferTo,
                valueLabel: _accountLabel(to),
                leading: const Icon(Icons.savings_outlined),
                onTap: accounts.isEmpty ? null : () => _pickAccount(accounts, from: false),
              ),
              if (sameAccount)
                SundialNotice(
                  key: const ValueKey('financeTransferSameAccount'),
                  tone: SundialNoticeTone.danger,
                  text: l10n.financeTransferSameAccount,
                ),
              const SizedBox(height: 14),
              SundialDateField(
                key: const ValueKey('financeTransferDate'),
                label: l10n.financeDate,
                valueLabel: formatFullDate(context, _date.toDateTime()),
                onTap: _pickDate,
              ),
              const SizedBox(height: 14),
              SundialTextField(
                key: const ValueKey('financeTransferAmount'),
                label: from == null
                    ? l10n.financeTransferAmount
                    : '${l10n.financeTransferAmount} · ${from.currency}',
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                validator: _validateAmount,
                onChanged: (_) => setState(() {}),
              ),
              if (crossCurrency) ...[
                const SizedBox(height: 12),
                SundialTextField(
                  key: const ValueKey('financeTransferRate'),
                  label: l10n.financeTransferRate,
                  controller: _rate,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  validator: _validateRate,
                  onChanged: (_) {
                    _rateEdited = true;
                    setState(() {});
                  },
                ),
              ],
              const SizedBox(height: 12),
              SundialFieldLabel(l10n.financeTransferReceived),
              Container(
                key: const ValueKey('financeTransferReceived'),
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
                decoration: BoxDecoration(
                  color: c.surfaceAlt,
                  borderRadius: BorderRadius.circular(SundialRadii.md),
                  border: Border.all(color: c.border),
                ),
                child: FinanceAmountText(
                  receivedText,
                  key: const ValueKey('financeTransferReceivedValue'),
                  style: SundialType.body(14, weight: FontWeight.w700, color: c.text),
                ),
              ),
              const SizedBox(height: 12),
              SundialTextField(
                key: const ValueKey('financeTransferNote'),
                label: l10n.financeNotes,
                controller: _note,
                textCapitalization: TextCapitalization.sentences,
              ),
              const SizedBox(height: 22),
              FilledButton(
                key: const ValueKey('financeTransferSave'),
                onPressed: _saving || tooFew || sameAccount ? null : _save,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(l10n.financeTransfer),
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

  Future<void> _pickAccount(List<FinanceAccount> accounts, {required bool from}) async {
    final l10n = context.l10n;
    final otherId = from ? _toId : _fromId;
    final options = [
      for (final account in accounts)
        if (account.id != otherId)
          SundialSelectOption(
            value: account.id,
            label: account.name,
            subtitle: l10n.financeAccountMeta(financeKindLabel(context, account.kind), account.currency),
            leading: FinanceAccountAvatar(kind: account.kind, size: 28),
          ),
    ];
    final picked = await showSundialSelectSheet<String>(
      context: context,
      title: from ? l10n.financeTransferFrom : l10n.financeTransferTo,
      selected: from ? _fromId : _toId,
      options: options,
    );
    if (picked == null || !mounted) return;
    final oldPair = _pairKey(_find(accounts, _fromId), _find(accounts, _toId));
    final newFromId = from ? picked : _fromId;
    final newToId = from ? _toId : picked;
    final newPair = _pairKey(_find(accounts, newFromId), _find(accounts, newToId));
    setState(() {
      _fromId = newFromId;
      _toId = newToId;
      if (newPair != oldPair) {
        _rateEdited = false;
        _rate.clear();
      }
    });
  }

  Future<void> _save() async {
    final l10n = context.l10n;
    if (!_formKey.currentState!.validate()) return;
    final accounts = (ref.read(financeAccountsProvider).value ?? const <FinanceAccount>[])
        .where((account) => !account.isArchived)
        .toList(growable: false);
    final from = _find(accounts, _fromId);
    final to = _find(accounts, _toId);
    if (from == null || to == null) return;
    if (from.id == to.id) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.financeTransferSameAccount)));
      return;
    }
    int fromMinor;
    try {
      fromMinor = Money.parse(_amount.text.trim(), currency: from.currency).minor;
    } on FormatException {
      return;
    }
    if (fromMinor <= 0) return;
    var toMinor = fromMinor;
    var rateText = '';
    if (from.currency.toUpperCase() != to.currency.toUpperCase()) {
      final raw = _rate.text.trim();
      ExchangeRate rate;
      try {
        rate = ExchangeRate.parse(raw);
      } on FormatException {
        return;
      }
      if (!rate.isPositive) return;
      rateText = rate.value;
      toMinor = rate.convert(fromMinor, fromCurrency: from.currency, toCurrency: to.currency);
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(financeRepositoryProvider)
          .saveTransfer(
            transferGroupId: const Uuid().v4(),
            fromAccountId: from.id,
            toAccountId: to.id,
            date: _date,
            fromAmountMinor: fromMinor,
            toAmountMinor: toMinor,
            rateText: rateText,
            note: _note.text.trim(),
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
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.financeTransferSaved)));
    Navigator.of(context).pop(true);
  }
}

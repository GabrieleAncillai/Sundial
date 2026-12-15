import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sundial_core/sundial_core.dart';

import '../../../core/i18n/date_labels.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/sound/sound_service.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../data/currency_catalog.dart';
import '../../../services/app_database.dart';
import '../../../state/providers.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_radii.dart';
import '../../../theme/app_typography.dart';
import '../widgets/currency_picker_sheet.dart';

/// Manual exchange rates, ordered by pair and newest date first.
final manualFxRatesProvider = FutureProvider<List<FxRateEntry>>(
  (ref) => ref.watch(databaseProvider).readManualFxRates(),
);

/// F-10 sub-page: manual rates that override the provider for a pair and date.
class ManualRatesPage extends ConsumerWidget {
  const ManualRatesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final state = ref.watch(manualFxRatesProvider);
    final rates = state.value;
    return SundialPage(
      title: l10n.financeManualRates,
      actions: [
        GlassIconButton(
          key: const ValueKey('financeManualRateAdd'),
          icon: Icons.add,
          tooltip: l10n.financeManualRateAdd,
          size: 40,
          onTap: () => _openEditor(context, ref, null),
        ),
      ],
      child: ListView(
        padding: const EdgeInsets.only(bottom: 12),
        children: [
          if (state.hasError) SundialNotice(text: '${state.error}'),
          if (rates == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (rates.isEmpty)
            AppEmptyState(
              icon: Icons.price_change_outlined,
              title: l10n.financeManualRateEmpty,
              message: l10n.financeManualRateEmptyHint,
            )
          else
            for (var index = 0; index < rates.length; index++) ...[
              if (index > 0) const SizedBox(height: 8),
              _ManualRateCard(entry: rates[index]),
            ],
        ],
      ),
    );
  }

  Future<void> _openEditor(BuildContext context, WidgetRef ref, FxRateEntry? entry) async {
    final saved = await showManualRateEditor(context, entry: entry);
    if (saved != true || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.financeManualRateSaved)));
  }
}

class _ManualRateCard extends ConsumerWidget {
  const _ManualRateCard({required this.entry});

  final FxRateEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final c = context.mc;
    final pair = '${entry.base} → ${entry.quote}';
    return SoftCard(
      padding: EdgeInsets.zero,
      clip: true,
      child: Row(
        children: [
          Expanded(
            child: Pressable(
              key: ValueKey('financeManualRateRow-${entry.base}-${entry.quote}-${entry.date.key}'),
              onTap: () => _openEditor(context, ref),
              semanticLabel: pair,
              semanticButton: true,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: c.accentSoft,
                        borderRadius: BorderRadius.circular(SundialRadii.sm),
                      ),
                      child: Icon(Icons.currency_exchange, size: 18, color: c.accent),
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
                                  pair,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: SundialType.body(14.5, weight: FontWeight.w700, color: c.text),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(entry.rateText, style: SundialType.title(14, color: c.text)),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  formatFullDate(context, entry.date.toDateTime()),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: SundialType.body(11.5, color: c.textTertiary),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                l10n.financeRateSourceManual,
                                style: SundialType.label(10, color: c.textSecondary),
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
          GlassIconButton(
            key: ValueKey('financeManualRateDelete-${entry.base}-${entry.quote}-${entry.date.key}'),
            icon: Icons.delete_outline,
            tooltip: l10n.financeDelete,
            size: 34,
            onTap: () => _confirmDelete(context, ref),
          ),
          const SizedBox(width: 10),
        ],
      ),
    );
  }

  Future<void> _openEditor(BuildContext context, WidgetRef ref) async {
    final saved = await showManualRateEditor(context, entry: entry);
    if (saved != true || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.financeManualRateSaved)));
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.financeManualRateDeleteQuestion),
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
      await ref.read(databaseProvider).deleteFxRate(entry.base, entry.quote, entry.date);
    } catch (error) {
      if (!context.mounted) return;
      playUiSound(context, UiSound.error);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.financeCouldNotDelete('$error'))));
      return;
    }
    ref.invalidate(manualFxRatesProvider);
    ref.invalidate(fxRatesProvider);
    ref.invalidate(fxResolutionProvider);
    if (!context.mounted) return;
    playUiSound(context, UiSound.remove);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.financeManualRateDeleted)));
  }
}

/// Opens the manual-rate editor. Returns `true` after a successful save.
Future<bool?> showManualRateEditor(BuildContext context, {FxRateEntry? entry}) {
  return showAppSheet<bool>(
    context: context,
    builder: (_) => ManualRateEditorSheet(entry: entry),
  );
}

class ManualRateEditorSheet extends ConsumerStatefulWidget {
  const ManualRateEditorSheet({super.key, this.entry});

  final FxRateEntry? entry;

  @override
  ConsumerState<ManualRateEditorSheet> createState() => _ManualRateEditorSheetState();
}

class _ManualRateEditorSheetState extends ConsumerState<ManualRateEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _rate;
  late String _base;
  late String _quote;
  late LocalDate _date;
  bool _pairError = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.entry;
    _base = existing?.base ?? 'USD';
    _quote = existing?.quote ?? 'COP';
    _date = existing?.date ?? localDateAt(ref.read(nowProvider), ref.read(deviceTimeZoneProvider));
    _rate = TextEditingController(text: existing?.rateText ?? '');
  }

  @override
  void dispose() {
    _rate.dispose();
    super.dispose();
  }

  String _currencyLabel(String code) {
    final info = currencyInfoFor(code);
    return info == null ? code : '${info.code} · ${info.name}';
  }

  String? _validateRate(String? value) {
    final l10n = context.l10n;
    final text = (value ?? '').trim();
    if (text.isEmpty) return l10n.financeManualRateInvalid;
    try {
      if (!ExchangeRate.parse(text).isPositive) return l10n.financeManualRateInvalid;
    } on FormatException {
      return l10n.financeManualRateInvalid;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.mc;
    final existing = widget.entry;
    return AppSheet(
      title: existing == null ? l10n.financeManualRateAdd : l10n.financeManualRateEdit,
      children: [
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SundialSelectField(
                key: const ValueKey('financeManualRateBase'),
                label: l10n.financeManualRateBase,
                valueLabel: _currencyLabel(_base),
                leading: const Icon(Icons.currency_exchange),
                onTap: _pickBase,
              ),
              const SizedBox(height: 14),
              SundialSelectField(
                key: const ValueKey('financeManualRateQuote'),
                label: l10n.financeManualRateQuote,
                valueLabel: _currencyLabel(_quote),
                leading: const Icon(Icons.currency_exchange),
                onTap: _pickQuote,
              ),
              if (_pairError)
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
                  child: Text(l10n.financeManualRateSamePair, style: SundialType.body(11.5, color: c.danger)),
                ),
              const SizedBox(height: 14),
              SundialTextField(
                key: const ValueKey('financeManualRateValue'),
                label: l10n.financeManualRateValue,
                controller: _rate,
                autofocus: existing == null,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                validator: _validateRate,
              ),
              const SizedBox(height: 14),
              SundialDateField(
                key: const ValueKey('financeManualRateDate'),
                label: l10n.financeManualRateDate,
                valueLabel: formatFullDate(context, _date.toDateTime()),
                onTap: _pickDate,
              ),
              const SizedBox(height: 22),
              FilledButton(
                key: const ValueKey('financeManualRateSave'),
                onPressed: _saving ? null : _save,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(l10n.financeSaveChanges),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _pickBase() async {
    final picked = await showCurrencyPicker(context, selected: _base);
    if (picked == null || !mounted) return;
    setState(() {
      _base = picked.toUpperCase();
      if (_base != _quote) _pairError = false;
    });
  }

  Future<void> _pickQuote() async {
    final picked = await showCurrencyPicker(context, selected: _quote);
    if (picked == null || !mounted) return;
    setState(() {
      _quote = picked.toUpperCase();
      if (_base != _quote) _pairError = false;
    });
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

  Future<void> _save() async {
    final l10n = context.l10n;
    final formValid = _formKey.currentState!.validate();
    final samePair = _base == _quote;
    if (samePair && !_pairError) setState(() => _pairError = true);
    if (!formValid || samePair) return;
    final rateText = _rate.text.trim();
    try {
      if (!ExchangeRate.parse(rateText).isPositive) return;
    } on FormatException {
      return;
    }
    setState(() => _saving = true);
    final existing = widget.entry;
    final database = ref.read(databaseProvider);
    final entry = FxRateEntry(
      base: _base,
      quote: _quote,
      date: _date,
      rateText: rateText,
      source: 'manual',
      provider: 'manual',
      fetchedAt: DateTime.now().toUtc(),
    );
    try {
      if (existing != null &&
          (existing.base.toUpperCase() != entry.base ||
              existing.quote.toUpperCase() != entry.quote ||
              existing.date != entry.date)) {
        await database.deleteFxRate(existing.base, existing.quote, existing.date);
      }
      await database.writeFxRate(entry);
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      playUiSound(context, UiSound.error);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.financeCouldNotSave('$error'))));
      return;
    }
    if (!mounted) return;
    ref.invalidate(manualFxRatesProvider);
    ref.invalidate(fxRatesProvider);
    ref.invalidate(fxResolutionProvider);
    playUiSound(context, UiSound.confirm);
    Navigator.of(context).pop(true);
  }
}

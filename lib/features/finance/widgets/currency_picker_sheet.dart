import 'package:material_ui/material_ui.dart';
import 'package:sundial_core/sundial_core.dart';

import '../../../core/i18n/l10n.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../data/currency_catalog.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_radii.dart';
import '../../../theme/app_typography.dart';

/// Opens the searchable asset picker. The catalog covers fiat currencies,
/// metals and crypto offline; the manual field accepts any 3–5 character
/// uppercase alphanumeric code (USDC and AAVE included) so an account is never
/// blocked on a missing list entry.
///
/// [kinds] narrows the picker to a set of asset classes (the account editor
/// uses crypto-only for wallets and fiat+metals for money accounts).
Future<String?> showCurrencyPicker(
  BuildContext context, {
  required String selected,
  Set<CurrencyKind>? kinds,
}) {
  return showAppSheet<String>(
    context: context,
    builder: (_) => _CurrencyPickerSheet(selected: selected, kinds: kinds),
  );
}

class _CurrencyPickerSheet extends StatefulWidget {
  const _CurrencyPickerSheet({required this.selected, this.kinds});

  final String selected;
  final Set<CurrencyKind>? kinds;

  @override
  State<_CurrencyPickerSheet> createState() => _CurrencyPickerSheetState();
}

class _CurrencyPickerSheetState extends State<_CurrencyPickerSheet> {
  final _search = TextEditingController();
  final _manual = TextEditingController();
  String _query = '';
  CurrencyKind? _filter;
  bool _manualError = false;

  static const _sectionOrder = <CurrencyKind>[CurrencyKind.fiat, CurrencyKind.metal, CurrencyKind.crypto];
  static const _chipOrder = <CurrencyKind>[CurrencyKind.fiat, CurrencyKind.crypto, CurrencyKind.metal];

  @override
  void dispose() {
    _search.dispose();
    _manual.dispose();
    super.dispose();
  }

  Set<CurrencyKind> get _allowedKinds =>
      widget.kinds ?? const {CurrencyKind.fiat, CurrencyKind.metal, CurrencyKind.crypto};

  void _submitManual() {
    final code = _manual.text.trim().toUpperCase();
    if (!RegExp(r'^[A-Z0-9]{3,5}$').hasMatch(code)) {
      setState(() => _manualError = true);
      return;
    }
    Navigator.of(context).pop(code);
  }

  String _kindLabel(AppLocalizations l10n, CurrencyKind kind) => switch (kind) {
    CurrencyKind.fiat => l10n.financeAssetsFiat,
    CurrencyKind.metal => l10n.financeAssetsMetals,
    CurrencyKind.crypto => l10n.financeAssetsCrypto,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.mc;
    final query = _query.trim().toLowerCase();
    final allowedKinds = _allowedKinds;
    final filter = _filter;
    final visible = [
      for (final entry in currencyCatalog)
        if (allowedKinds.contains(entry.kind) &&
            (filter == null || entry.kind == filter) &&
            (query.isEmpty ||
                entry.code.toLowerCase().contains(query) ||
                entry.name.toLowerCase().contains(query) ||
                entry.symbol.toLowerCase().contains(query)))
          entry,
    ];
    final chips = <Widget>[
      _KindChip(
        label: l10n.financeAssetsAll,
        selected: filter == null,
        onTap: () => setState(() => _filter = null),
      ),
      for (final kind in _chipOrder)
        if (allowedKinds.contains(kind))
          _KindChip(
            label: _kindLabel(l10n, kind),
            selected: filter == kind,
            onTap: () => setState(() => _filter = kind),
          ),
    ];
    final showSections = query.isEmpty;
    final rows = <Widget>[];
    if (visible.isEmpty) {
      rows.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Text(
            l10n.financeCurrencyEmpty,
            textAlign: TextAlign.center,
            style: SundialType.body(13, color: c.textTertiary),
          ),
        ),
      );
    } else if (!showSections) {
      for (final entry in visible) {
        rows.add(
          _CurrencyRow(
            entry: entry,
            selected: entry.code == widget.selected,
            onTap: () => Navigator.of(context).pop(entry.code),
          ),
        );
      }
    } else {
      for (final kind in _sectionOrder) {
        final section = [
          for (final entry in visible)
            if (entry.kind == kind) entry,
        ];
        if (section.isEmpty) continue;
        rows.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 6),
            child: Text(_kindLabel(l10n, kind), style: SundialType.label(11.5, color: c.textTertiary)),
          ),
        );
        for (final entry in section) {
          rows.add(
            _CurrencyRow(
              entry: entry,
              selected: entry.code == widget.selected,
              onTap: () => Navigator.of(context).pop(entry.code),
            ),
          );
        }
      }
    }
    return AppSheet(
      title: l10n.financeCurrency,
      children: [
        SundialSearchField(
          controller: _search,
          hint: l10n.financeCurrencySearchHint,
          onChanged: (value) => setState(() => _query = value),
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 6, children: chips),
        const SizedBox(height: 14),
        SundialFieldLabel(l10n.financeCurrencyManual),
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const ValueKey('financeCurrencyManualCode'),
                controller: _manual,
                textCapitalization: TextCapitalization.characters,
                autocorrect: false,
                enableSuggestions: false,
                onChanged: (_) {
                  if (_manualError) setState(() => _manualError = false);
                },
                onSubmitted: (_) => _submitManual(),
                decoration: const InputDecoration(counterText: ''),
              ),
            ),
            const SizedBox(width: 10),
            FilledButton.tonal(
              key: const ValueKey('financeCurrencyUse'),
              onPressed: _submitManual,
              child: Text(l10n.financeCurrencyUse),
            ),
          ],
        ),
        if (_manualError)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
            child: Text(l10n.financeCurrencyManualInvalid, style: SundialType.body(11.5, color: c.danger)),
          ),
        const SizedBox(height: 12),
        ...rows,
      ],
    );
  }
}

class _KindChip extends StatelessWidget {
  const _KindChip({required this.label, required this.selected, required this.onTap});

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
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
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

class _CurrencyRow extends StatelessWidget {
  const _CurrencyRow({required this.entry, required this.selected, required this.onTap});

  final CurrencyInfo entry;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    return Pressable(
      onTap: onTap,
      semanticLabel: '${entry.code} ${entry.name}',
      semanticButton: true,
      child: Container(
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? c.accentSoft : Colors.transparent,
          borderRadius: BorderRadius.circular(SundialRadii.md),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 30,
              child: Text(
                entry.symbol,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: SundialType.body(13, color: c.textSecondary),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 46,
              child: Text(
                entry.code,
                style: SundialType.label(12.5, color: selected ? c.accent : c.textSecondary),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                entry.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: SundialType.body(14, weight: FontWeight.w700, color: selected ? c.accent : c.text),
              ),
            ),
            if (selected) ...[const SizedBox(width: 8), Icon(Icons.check_rounded, size: 19, color: c.accent)],
          ],
        ),
      ),
    );
  }
}

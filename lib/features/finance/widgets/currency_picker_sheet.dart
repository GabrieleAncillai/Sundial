import 'package:material_ui/material_ui.dart';

import '../../../core/i18n/l10n.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../data/currency_catalog.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_radii.dart';
import '../../../theme/app_typography.dart';

/// Opens the searchable currency picker. The catalog covers the common codes
/// offline, and the manual field accepts any other three-letter ISO code so an
/// account is never blocked on a missing list entry.
Future<String?> showCurrencyPicker(BuildContext context, {required String selected}) {
  return showAppSheet<String>(
    context: context,
    builder: (_) => _CurrencyPickerSheet(selected: selected),
  );
}

class _CurrencyPickerSheet extends StatefulWidget {
  const _CurrencyPickerSheet({required this.selected});

  final String selected;

  @override
  State<_CurrencyPickerSheet> createState() => _CurrencyPickerSheetState();
}

class _CurrencyPickerSheetState extends State<_CurrencyPickerSheet> {
  final _search = TextEditingController();
  final _manual = TextEditingController();
  String _query = '';
  bool _manualError = false;

  @override
  void dispose() {
    _search.dispose();
    _manual.dispose();
    super.dispose();
  }

  void _submitManual() {
    final code = _manual.text.trim().toUpperCase();
    if (!RegExp(r'^[A-Z]{3}$').hasMatch(code)) {
      setState(() => _manualError = true);
      return;
    }
    Navigator.of(context).pop(code);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.mc;
    final query = _query.trim().toLowerCase();
    final visible = [
      for (final entry in currencyCatalog)
        if (query.isEmpty ||
            entry.code.toLowerCase().contains(query) ||
            entry.name.toLowerCase().contains(query))
          entry,
    ];
    return AppSheet(
      title: l10n.financeCurrency,
      children: [
        SundialSearchField(
          controller: _search,
          hint: l10n.financeCurrencySearchHint,
          onChanged: (value) => setState(() => _query = value),
        ),
        const SizedBox(height: 14),
        SundialFieldLabel(l10n.financeCurrencyManual),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _manual,
                maxLength: 3,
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
            FilledButton.tonal(onPressed: _submitManual, child: Text(l10n.financeCurrencyUse)),
          ],
        ),
        if (_manualError)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
            child: Text(l10n.financeCurrencyManualInvalid, style: SundialType.body(11.5, color: c.danger)),
          ),
        const SizedBox(height: 12),
        if (visible.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Text(
              l10n.financeCurrencyEmpty,
              textAlign: TextAlign.center,
              style: SundialType.body(13, color: c.textTertiary),
            ),
          )
        else
          for (final entry in visible)
            _CurrencyRow(
              entry: entry,
              selected: entry.code == widget.selected,
              onTap: () => Navigator.of(context).pop(entry.code),
            ),
      ],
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
              width: 46,
              child: Text(
                entry.code,
                style: SundialType.label(
                  12.5,
                  color: selected ? c.accent : c.textSecondary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                entry.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: SundialType.body(
                  14,
                  weight: FontWeight.w700,
                  color: selected ? c.accent : c.text,
                ),
              ),
            ),
            if (selected) ...[const SizedBox(width: 8), Icon(Icons.check_rounded, size: 19, color: c.accent)],
          ],
        ),
      ),
    );
  }
}

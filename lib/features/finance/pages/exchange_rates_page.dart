import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/i18n/date_labels.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../services/app_database.dart';
import '../../../state/providers.dart';
import '../../../state/settings_controller.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_radii.dart';
import '../../../theme/app_typography.dart';
import '../../settings/widgets/settings_rows.dart';
import 'manual_rates_page.dart';

/// F-10 sub-page: provider status, refresh, stored rates, clear cache and the
/// manual-rate entry. The cache is device-local and reproducible.
class ExchangeRatesPage extends ConsumerStatefulWidget {
  const ExchangeRatesPage({super.key});

  @override
  ConsumerState<ExchangeRatesPage> createState() => _ExchangeRatesPageState();
}

class _ExchangeRatesPageState extends ConsumerState<ExchangeRatesPage> {
  bool _refreshing = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.mc;
    final ratesState = ref.watch(fxRatesProvider);
    final rows = ratesState.value;
    final now = ref.watch(nowProvider);
    final count = rows?.length ?? 0;

    return SundialPage(
      title: l10n.financeManageRates,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 12),
        children: [
          SoftCard(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _StatusLine(
                  label: l10n.financeRatesProvider,
                  value: 'Frankfurter',
                  valueKey: const ValueKey('exchangeRatesProvider'),
                ),
                const SizedBox(height: 10),
                _StatusLine(
                  label: l10n.financeStoredRates,
                  value: l10n.financeStoredRatesCount('$count'),
                  valueKey: const ValueKey('exchangeRatesCount'),
                ),
                const SizedBox(height: 10),
                Text(
                  rows == null || rows.isEmpty
                      ? l10n.financeStoredRatesEmpty
                      : l10n.financeRatesLastUpdated(
                          formatFullDate(context, _newestFetchedAt(rows).toLocal()),
                        ),
                  key: const ValueKey('exchangeRatesLastUpdated'),
                  style: SundialType.body(12, color: c.textSecondary),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  key: const ValueKey('exchangeRatesRefresh'),
                  onPressed: _refreshing ? null : _refresh,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (_refreshing)
                          const SizedBox(
                            key: ValueKey('exchangeRatesRefreshing'),
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        else
                          const Icon(Icons.refresh, size: 18),
                        const SizedBox(width: 8),
                        Text(_refreshing ? l10n.financeRatesRefreshing : l10n.financeRefreshRatesNow),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SectionLabel(l10n.financeStoredRates),
          if (ratesState.hasError) SundialNotice(text: '${ratesState.error}'),
          if (rows == null && !ratesState.hasError)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (rows == null)
            const SizedBox.shrink()
          else if (rows.isEmpty)
            AppEmptyState(
              icon: Icons.price_change_outlined,
              title: l10n.financeStoredRatesEmpty,
              compact: true,
            )
          else
            SoftCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              clip: true,
              child: Column(
                children: [
                  for (var index = 0; index < rows.length; index++) ...[
                    if (index > 0) Divider(height: 1, indent: 58, color: c.border),
                    _StoredRateRow(entry: rows[index], now: now),
                  ],
                ],
              ),
            ),
          const SizedBox(height: 18),
          SoftCard(
            padding: const EdgeInsets.symmetric(vertical: 2),
            clip: true,
            child: Column(
              children: [
                SettingsNavRow(
                  key: const ValueKey('exchangeRatesClearRow'),
                  icon: Icons.delete_outline,
                  title: l10n.financeClearRates,
                  subtitle: l10n.financeClearRatesSubtitle,
                  onTap: _confirmClear,
                ),
                Divider(height: 1, indent: 58, color: c.border),
                SettingsNavRow(
                  key: const ValueKey('exchangeRatesManualRates'),
                  icon: Icons.edit_note,
                  title: l10n.financeManualRates,
                  subtitle: l10n.financeManualRatesSubtitle,
                  onTap: _openManualRates,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  DateTime _newestFetchedAt(List<FxRateEntry> rows) {
    var newest = rows.first.fetchedAt;
    for (final row in rows) {
      if (row.fetchedAt.isAfter(newest)) newest = row.fetchedAt;
    }
    return newest;
  }

  /// Pairs the user actually uses: every cached pair plus each active account
  /// currency against the display currency, deduplicated in upper case.
  Future<List<({String base, String quote})>> _refreshPairs() async {
    final settings = ref.read(settingsProvider);
    final display = settings.financeDisplayCurrency.trim().toUpperCase();
    final pairs = <({String base, String quote})>[];
    final seen = <String>{};

    void addPair(String base, String quote) {
      final b = base.trim().toUpperCase();
      final q = quote.trim().toUpperCase();
      if (b.isEmpty || q.isEmpty || b == q) return;
      if (!seen.add('$b>$q')) return;
      pairs.add((base: b, quote: q));
    }

    final rows = await ref.read(databaseProvider).readAllFxRates();
    for (final row in rows) {
      addPair(row.base, row.quote);
    }

    final accounts =
        ref.read(financeAccountsProvider).value ?? await ref.read(financeRepositoryProvider).readAccounts();
    for (final account in accounts) {
      if (account.isArchived || account.deletedAt != null) continue;
      final currency = account.currency.trim().toUpperCase();
      if (currency == display) continue;
      addPair(currency, display);
    }
    return pairs;
  }

  Future<void> _refresh() async {
    if (_refreshing) return;
    final l10n = context.l10n;
    setState(() => _refreshing = true);
    try {
      final pairs = await _refreshPairs();
      final summary = await ref.read(fxRateServiceProvider).refreshAll(pairs);
      if (!mounted) return;
      ref.invalidate(fxRatesProvider);
      ref.invalidate(fxResolutionProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.financeRatesRefreshSummary('${summary.updated}', '${summary.failed}'))),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.financeCouldNotSave('$error'))));
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<void> _confirmClear() async {
    final l10n = context.l10n;
    final c = context.mc;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.financeClearRatesQuestion),
        actions: [
          TextButton(
            key: const ValueKey('exchangeRatesClearCancel'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.financeCancel),
          ),
          FilledButton(
            key: const ValueKey('exchangeRatesClearConfirm'),
            style: FilledButton.styleFrom(backgroundColor: c.danger, foregroundColor: c.onAccent),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.financeClearRates),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(databaseProvider).clearFxRates();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.financeCouldNotDelete('$error'))));
      return;
    }
    if (!mounted) return;
    ref.invalidate(fxRatesProvider);
    ref.invalidate(fxResolutionProvider);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.financeRatesCleared)));
  }

  Future<void> _openManualRates() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ManualRatesPage()));
    if (!mounted) return;
    ref.invalidate(fxRatesProvider);
    ref.invalidate(fxResolutionProvider);
  }
}

class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.label, required this.value, this.valueKey});

  final String label;
  final String value;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    return Row(
      children: [
        Expanded(
          child: Text(label, style: SundialType.body(13, color: c.textSecondary)),
        ),
        const SizedBox(width: 12),
        Text(
          value,
          key: valueKey,
          style: SundialType.body(13.5, weight: FontWeight.w700, color: c.text),
        ),
      ],
    );
  }
}

class _StoredRateRow extends StatelessWidget {
  const _StoredRateRow({required this.entry, required this.now});

  final FxRateEntry entry;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.mc;
    final pair = '${entry.base} → ${entry.quote}';
    final stale = FxDatabase.fxFreshnessOf(entry.fetchedAt, now) == FxFreshness.stale;
    final sourceLabel = entry.source == 'manual'
        ? l10n.financeRateSourceManual
        : l10n.financeRateSourceProvider;
    final sourceColor = entry.source == 'manual' ? c.accent : c.textSecondary;

    return Container(
      key: ValueKey('exchangeRateRow-${entry.base}-${entry.quote}-${entry.date.key}'),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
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
                const SizedBox(height: 3),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      formatShortDate(context, entry.date.toDateTime()),
                      style: SundialType.body(11.5, color: stale ? c.warning : c.textTertiary),
                    ),
                    _RateChip(label: sourceLabel, color: sourceColor, background: c.surfaceAlt),
                    if (stale)
                      _RateChip(label: l10n.financeRateStale, color: c.warning, background: c.warningSoft),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RateChip extends StatelessWidget {
  const _RateChip({required this.label, required this.color, required this.background});

  final String label;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(999)),
      child: Text(label, style: SundialType.label(10, color: color)),
    );
  }
}

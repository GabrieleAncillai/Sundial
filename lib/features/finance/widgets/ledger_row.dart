import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sundial_core/sundial_core.dart';

import '../../../core/i18n/date_labels.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../models/finance.dart';
import '../../../state/providers.dart';
import '../../../state/settings_controller.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_radii.dart';
import '../../../theme/app_typography.dart';
import 'sensitive_amount.dart';

/// One row of an account's ledger (F-02).
///
/// The converted amount sits under the native one. A row that carries its own
/// FX snapshot uses that immutable record; a row saved without one (offline or
/// with rates off) is converted from the cache for its own date and marked
/// "looked up" so it never masquerades as a snapshot.
class LedgerRow extends StatelessWidget {
  const LedgerRow({
    super.key,
    required this.transaction,
    required this.categoryName,
    required this.onDelete,
    this.onTap,
  });

  final FinanceTransaction transaction;
  final String categoryName;
  final VoidCallback onDelete;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.mc;
    final income = transaction.direction == FinanceDirection.income;
    final payee = transaction.payee.trim();
    final title = transaction.isTransfer
        ? l10n.financeTransfer
        : payee.isEmpty
        ? l10n.financeMovement
        : payee;
    final amount = Money(transaction.amountMinor, transaction.currency).format(withCode: false);
    final signed = '${income ? '+' : '-'}$amount';
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 2, 6),
      child: Row(
        children: [
          Expanded(
            child: Pressable(
              onTap: onTap,
              semanticButton: onTap != null,
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: income ? c.successSoft : c.dangerSoft,
                      borderRadius: BorderRadius.circular(SundialRadii.xs),
                    ),
                    child: Icon(
                      income ? Icons.south_west_rounded : Icons.north_east_rounded,
                      size: 18,
                      color: income ? c.success : c.danger,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: SundialType.body(13.5, weight: FontWeight.w700, color: c.text),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          l10n.financeMovementMeta(
                            formatShortDate(context, transaction.date.toDateTime()),
                            categoryName,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: SundialType.body(11.5, color: c.textTertiary),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      FinanceAmountText(
                        signed,
                        style: SundialType.title(13.5, color: income ? c.success : c.danger),
                      ),
                      LedgerConvertedAmount(transaction: transaction),
                    ],
                  ),
                ],
              ),
            ),
          ),
          SundialMenuButton<_LedgerAction>(
            actions: [
              SundialMenuAction(
                value: _LedgerAction.delete,
                label: l10n.financeDeleteMovement,
                icon: Icons.delete_outline,
                destructive: true,
              ),
            ],
            onSelected: (_) => onDelete(),
            tooltip: l10n.financeMoreActions,
            iconSize: 20,
          ),
        ],
      ),
    );
  }
}

enum _LedgerAction { delete }

/// The secondary line under a ledger row's native amount.
class LedgerConvertedAmount extends ConsumerWidget {
  const LedgerConvertedAmount({super.key, required this.transaction});

  final FinanceTransaction transaction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    if (!settings.financeFxEnabled || !settings.onlineEnabled) return const SizedBox.shrink();
    final c = context.mc;
    final l10n = context.l10n;
    final income = transaction.direction == FinanceDirection.income;
    final sign = income ? '+' : '-';
    final style = SundialType.body(11, color: c.textTertiary);

    final snapshot = transaction.fx;
    if (snapshot != null) {
      if (snapshot.displayCurrency.toUpperCase() == transaction.currency.toUpperCase()) {
        return const SizedBox.shrink();
      }
      return FinanceAmountText(
        '≈ $sign${Money(snapshot.convertedMinor.abs(), snapshot.displayCurrency).format()}',
        maxLines: 1,
        style: style,
      );
    }

    final display = settings.financeDisplayCurrency;
    if (display.toUpperCase() == transaction.currency.toUpperCase()) return const SizedBox.shrink();
    final async = ref.watch(
      fxResolutionProvider((base: transaction.currency, quote: display, date: transaction.date)),
    );
    if (async.isLoading && !async.hasValue) return const SizedBox.shrink();
    final resolution = async.value;
    if (resolution == null) return Text('≈ —', maxLines: 1, style: style);
    final converted = ExchangeRate.parse(resolution.rateText)
        .convert(transaction.amountMinor, fromCurrency: transaction.currency, toCurrency: display);
    return FinanceAmountText(
      '≈ $sign${Money(converted.abs(), display).format()} · ${l10n.financeRateLookupTag}',
      maxLines: 1,
      style: style,
    );
  }
}

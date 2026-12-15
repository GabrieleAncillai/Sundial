import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sundial_core/sundial_core.dart';

import '../../../core/i18n/date_labels.dart';
import '../../../core/i18n/l10n.dart';
import '../../../models/finance.dart';
import '../../../state/providers.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_typography.dart';
import 'sensitive_amount.dart';

/// Statement summary for one card account.
///
/// The provider subscribes to the account list and the ledger stream so a new
/// transaction or card payment recomputes the statement without a manual
/// invalidation from the editor.
final cardSummaryProvider = FutureProvider.family<CreditCardSummary?, String>((ref, accountId) async {
  final accounts = ref.watch(financeAccountsProvider).value;
  ref.watch(financeTransactionsProvider(accountId));
  if (accounts == null) return null;
  FinanceAccount? account;
  for (final item in accounts) {
    if (item.id == accountId) {
      account = item;
      break;
    }
  }
  if (account == null || !account.isCard || account.cardSchedule == null) return null;
  final today = localDateAt(ref.watch(nowProvider), ref.watch(deviceTimeZoneProvider));
  return ref.watch(financeRepositoryProvider).readCardSummary(account, today: today);
}, isAutoDispose: true);

/// Credit-card summary rendered inside the account header card.
///
/// It sits under the native/converted balance so the header keeps the current
/// owed figure while adding the cycle's statement, payment due, unbilled spend
/// and available credit. Every amount goes through [FinanceAmountText] so the
/// hide-balances setting covers the whole header.
class CardSummaryCard extends ConsumerWidget {
  const CardSummaryCard({super.key, required this.account});

  final FinanceAccount account;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!account.isCard || account.cardSchedule == null) return const SizedBox.shrink();
    final l10n = context.l10n;
    final c = context.mc;
    final summaryState = ref.watch(cardSummaryProvider(account.id));
    final summary = summaryState.value;
    if (summary == null) {
      if (summaryState.isLoading) {
        // A quiet placeholder instead of a spinner: the read is local and a
        // rotating indicator inside the header would flash and keep animations
        // running after every ledger write.
        return const SizedBox(key: ValueKey('cardSummaryLoading'), height: 18);
      }
      return const SizedBox.shrink();
    }

    String shortDate(LocalDate date) => formatShortDate(context, date.toDateTime());
    final currency = account.currency;
    final statementBalance = Money(summary.statementBalanceMinor, currency).format();
    final remainingDue = Money(summary.remainingStatementMinor, currency).format();
    final unbilled = Money(summary.unbilledMinor, currency).format();

    late final String dueStatus;
    late final Color dueColor;
    if (summary.statementSettled) {
      dueStatus = l10n.financeCardPaid;
      dueColor = c.success;
    } else if (summary.isOverdue) {
      dueStatus = l10n.financeCardOverdue(shortDate(summary.dueDate));
      dueColor = c.danger;
    } else {
      dueStatus = l10n.financeCardDueOn(shortDate(summary.dueDate));
      dueColor = c.textSecondary;
    }

    final limit = account.creditLimitMinor;
    int? availableMinor;
    String? limitLine;
    if (limit != null) {
      final room = limit - summary.owedMinor;
      availableMinor = room < 0 ? 0 : room;
      limitLine = l10n.financeCardLimitLine(Money(limit, currency).format());
    }

    return Column(
      key: const ValueKey('cardSummary'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(l10n.financeCardStatement, style: SundialType.label(11.5, color: c.textTertiary)),
            ),
            Text(
              l10n.financeCardClosesOn(shortDate(summary.nextCut)),
              key: const ValueKey('cardSummaryClosesOn'),
              style: SundialType.body(11.5, color: c.textTertiary),
            ),
          ],
        ),
        const SizedBox(height: 6),
        _CardSummaryRow(
          label: l10n.financeCardStatementBalance,
          value: statementBalance,
          valueKey: const ValueKey('cardSummaryStatementBalance'),
        ),
        _CardSummaryRow(
          label: l10n.financeCardRemainingDue,
          value: remainingDue,
          valueKey: const ValueKey('cardSummaryPaymentDue'),
          caption: dueStatus,
          captionKey: const ValueKey('cardSummaryDueStatus'),
          captionColor: dueColor,
        ),
        _CardSummaryRow(
          label: l10n.financeCardUnbilled,
          value: unbilled,
          valueKey: const ValueKey('cardSummaryUnbilled'),
        ),
        if (availableMinor != null)
          _CardSummaryRow(
            label: l10n.financeCardAvailable,
            value: Money(availableMinor, currency).format(),
            valueKey: const ValueKey('cardSummaryAvailable'),
            amountBelow: limitLine,
            amountBelowKey: const ValueKey('cardSummaryLimitLine'),
          ),
      ],
    );
  }
}

class _CardSummaryRow extends StatelessWidget {
  const _CardSummaryRow({
    required this.label,
    required this.value,
    required this.valueKey,
    this.caption,
    this.captionKey,
    this.captionColor,
    this.amountBelow,
    this.amountBelowKey,
  });

  final String label;
  final String value;
  final Key valueKey;
  final String? caption;
  final Key? captionKey;
  final Color? captionColor;
  final String? amountBelow;
  final Key? amountBelowKey;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: SundialType.body(12.5, weight: FontWeight.w600, color: c.textSecondary),
                ),
                if (caption != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    caption!,
                    key: captionKey,
                    style: SundialType.body(11.5, color: captionColor ?? c.textTertiary),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              FinanceAmountText(
                value,
                key: valueKey,
                style: SundialType.title(14, color: c.text),
              ),
              if (amountBelow != null) ...[
                const SizedBox(height: 2),
                FinanceAmountText(
                  amountBelow!,
                  key: amountBelowKey,
                  style: SundialType.body(11, color: c.textTertiary),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

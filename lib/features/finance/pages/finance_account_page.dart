import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sundial_core/sundial_core.dart';

import '../../../core/i18n/date_labels.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/sound/sound_service.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../models/finance.dart';
import '../../../state/providers.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_radii.dart';
import '../../../theme/app_typography.dart';
import '../widgets/account_editor_sheet.dart';
import '../widgets/account_visuals.dart';
import '../widgets/transaction_editor_sheet.dart';

/// Point lookup used only when the shared balance map has no row for the
/// account yet or at all. Keeps the header honest while the stream warms up.
final _accountBalanceFallbackProvider = FutureProvider.family<int, String>(
  (ref, accountId) => ref.watch(financeRepositoryProvider).accountBalance(accountId),
  isAutoDispose: true,
);

/// F-02: one account's header balance plus its ledger.
class FinanceAccountPage extends ConsumerWidget {
  const FinanceAccountPage({super.key, required this.accountId});

  final String accountId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final c = context.mc;
    final accounts = ref.watch(financeAccountsProvider).value;
    FinanceAccount? account;
    if (accounts != null) {
      for (final item in accounts) {
        if (item.id == accountId) {
          account = item;
          break;
        }
      }
    }
    if (account == null) {
      if (accounts == null) {
        return SundialPage(
          title: l10n.financeTab,
          child: const Center(child: CircularProgressIndicator()),
        );
      }
      return SundialPage(
        title: l10n.financeTab,
        child: AppEmptyState(
          icon: Icons.account_balance_wallet_outlined,
          title: l10n.financeAccountNotFound,
        ),
      );
    }

    final balances = ref.watch(financeBalancesProvider).value;
    int? balance = balances?[accountId];
    balance ??= ref.watch(_accountBalanceFallbackProvider(accountId)).value;
    final activeAccount = account;
    final transactionsState = ref.watch(financeTransactionsProvider(accountId));
    final transactions = transactionsState.value;
    final categories = ref.watch(financeCategoriesProvider).value ?? const <FinanceCategory>[];
    final categoryNames = {for (final category in categories) category.id: category.name};
    final kindLabel = financeKindLabel(context, activeAccount.kind);
    final shownBalance = balance == null ? null : financeDisplayBalance(activeAccount, balance);

    return SundialPage(
      title: activeAccount.name,
      subtitle: l10n.financeAccountMeta(kindLabel, activeAccount.currency),
      actions: [
        GlassIconButton(
          icon: Icons.edit_outlined,
          tooltip: l10n.financeEditAccount,
          size: 40,
          onTap: () async {
            final gone = await showAccountEditor(context, account: activeAccount);
            // Archiving or deleting removes the account from the active list;
            // close this detail page instead of stranding it on "not found".
            if (gone == true && context.mounted) Navigator.of(context).pop();
          },
        ),
      ],
      bottomBar: SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: () => showTransactionEditor(context, account: activeAccount),
          icon: const Icon(Icons.add, size: 19),
          label: Text(l10n.financeAddTransaction),
        ),
      ),
      child: ListView(
        padding: const EdgeInsets.only(bottom: 12),
        children: [
          SoftCard(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  activeAccount.isCard ? l10n.financeBalanceOwed : l10n.financeBalanceAvailable,
                  style: SundialType.label(11.5, color: c.textTertiary),
                ),
                const SizedBox(height: 4),
                Text(
                  shownBalance == null
                      ? '—'
                      : Money(shownBalance, activeAccount.currency).format(),
                  style: SundialType.headline(26, color: c.text),
                ),
                const SizedBox(height: 4),
                Text(activeAccount.currency, style: SundialType.body(12, color: c.textSecondary)),
                // Converted balance in the display currency, with its rate and
                // date, lands here once FX is ready (spec §6.4).
              ],
            ),
          ),
          const SizedBox(height: 18),
          SectionLabel(l10n.financeMovements),
          if (transactionsState.hasError)
            SundialNotice(text: l10n.financeCouldNotLoad('${transactionsState.error}')),
          if (transactions == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (transactions.isEmpty)
            AppEmptyState(
              icon: Icons.receipt_long_outlined,
              title: l10n.financeNoTransactions,
              message: l10n.financeNoTransactionsHint,
              compact: true,
            )
          else
            SoftCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              clip: true,
              child: Column(
                children: [
                  for (var index = 0; index < transactions.length; index++) ...[
                    if (index > 0) const Divider(height: 1, indent: 58),
                    _LedgerRow(
                      transaction: transactions[index],
                      categoryName:
                          categoryNames[transactions[index].categoryId] ?? l10n.financeCategoryNone,
                      onDelete: () => _confirmDelete(context, ref, transactions[index]),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref, FinanceTransaction transaction) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.financeDeleteTransactionQuestion),
        content: Text(l10n.financeDeleteTransactionBody),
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
    if (confirmed != true) return;
    try {
      await ref.read(financeRepositoryProvider).deleteTransaction(transaction.id);
      if (context.mounted) playUiSound(context, UiSound.remove);
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.financeCouldNotDelete('$error'))));
    }
  }
}

enum _LedgerAction { delete }

class _LedgerRow extends StatelessWidget {
  const _LedgerRow({
    required this.transaction,
    required this.categoryName,
    required this.onDelete,
  });

  final FinanceTransaction transaction;
  final String categoryName;
  final VoidCallback onDelete;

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
          Text(
            signed,
            style: SundialType.title(13.5, color: income ? c.success : c.danger),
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

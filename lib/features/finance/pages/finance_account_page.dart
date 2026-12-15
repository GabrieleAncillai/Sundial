import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sundial_core/sundial_core.dart';

import '../../../core/i18n/l10n.dart';
import '../../../core/sound/sound_service.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../models/finance.dart';
import '../../../state/providers.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_typography.dart';
import '../widgets/account_editor_sheet.dart';
import '../widgets/account_visuals.dart';
import '../widgets/card_summary.dart';
import '../widgets/converted_amount.dart';
import '../widgets/ledger_row.dart';
import '../widgets/sensitive_amount.dart';
import '../widgets/transaction_editor_sheet.dart';
import '../widgets/transfer_sheet.dart';
import 'transaction_detail_page.dart';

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
        child: AppEmptyState(icon: Icons.account_balance_wallet_outlined, title: l10n.financeAccountNotFound),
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
          key: const ValueKey('financeAccountTransfer'),
          icon: Icons.swap_horiz,
          tooltip: l10n.financeTransfer,
          size: 40,
          onTap: () => showTransferSheet(context, fromAccountId: activeAccount.id),
        ),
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
      bottomBar: activeAccount.isCard
          ? Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => showTransactionEditor(context, account: activeAccount),
                    icon: const Icon(Icons.add, size: 19),
                    label: Text(l10n.financeAddTransaction),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.tonalIcon(
                    key: const ValueKey('financePayCard'),
                    onPressed: () => showTransferSheet(
                      context,
                      toAccountId: activeAccount.id,
                      title: l10n.financeTransferPayCardTitle,
                    ),
                    icon: const Icon(Icons.credit_card, size: 19),
                    label: Text(l10n.financePayCard),
                  ),
                ),
              ],
            )
          : SizedBox(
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
                FinanceAmountText(
                  shownBalance == null ? '—' : Money(shownBalance, activeAccount.currency).format(),
                  style: SundialType.headline(26, color: c.text),
                ),
                const SizedBox(height: 4),
                Text(activeAccount.currency, style: SundialType.body(12, color: c.textSecondary)),
                FinanceConvertedLine(amountMinor: shownBalance ?? 0, fromCurrency: activeAccount.currency),
                if (activeAccount.isCrypto &&
                    (activeAccount.walletNetwork != null || activeAccount.walletAddress != null)) ...[
                  const SizedBox(height: 14),
                  Divider(height: 1, color: c.border),
                  const SizedBox(height: 10),
                  _WalletDetails(account: activeAccount),
                ],
                if (activeAccount.isCard && activeAccount.cardSchedule != null) ...[
                  const SizedBox(height: 14),
                  Divider(height: 1, color: c.border),
                  const SizedBox(height: 10),
                  CardSummaryCard(account: activeAccount),
                ],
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
                    LedgerRow(
                      transaction: transactions[index],
                      categoryName: categoryNames[transactions[index].categoryId] ?? l10n.financeCategoryNone,
                      onDelete: () => _confirmDelete(context, ref, transactions[index]),
                      onTap: () {
                        playUiSound(context, UiSound.open);
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => TransactionDetailPage(transactionId: transactions[index].id),
                          ),
                        );
                      },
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
      final repository = ref.read(financeRepositoryProvider);
      final groupId = transaction.transferGroupId;
      if (groupId != null) {
        await repository.deleteTransfer(groupId);
      } else {
        await repository.deleteTransaction(transaction.id);
      }
      if (context.mounted) playUiSound(context, UiSound.remove);
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.financeCouldNotDelete('$error'))));
    }
  }
}

class _WalletDetails extends StatelessWidget {
  const _WalletDetails({required this.account});

  final FinanceAccount account;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.mc;
    final network = account.walletNetwork;
    final address = account.walletAddress;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (network != null) ...[
          Text(l10n.financeWalletNetwork, style: SundialType.label(11.5, color: c.textTertiary)),
          const SizedBox(height: 2),
          Text(network, style: SundialType.body(14, color: c.text)),
        ],
        if (network != null && address != null) const SizedBox(height: 10),
        if (address != null) ...[
          Text(l10n.financeWalletAddressLabel, style: SundialType.label(11.5, color: c.textTertiary)),
          const SizedBox(height: 2),
          Row(
            children: [
              Expanded(
                child: Text(
                  address,
                  key: const ValueKey('walletAddress'),
                  style: SundialType.body(13, color: c.text),
                ),
              ),
              IconButton(
                key: const ValueKey('walletAddressCopy'),
                tooltip: l10n.copy,
                icon: const Icon(Icons.copy_rounded, size: 18),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: address));
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.copied)));
                },
              ),
            ],
          ),
        ],
      ],
    );
  }
}

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sundial_core/sundial_core.dart';

import '../../../core/i18n/l10n.dart';
import '../../../core/sound/sound_service.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../models/finance.dart';
import '../../../models/finance_recurring.dart';
import '../../../state/providers.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_radii.dart';
import '../../../theme/app_typography.dart';
import '../widgets/account_editor_sheet.dart';
import '../widgets/account_visuals.dart';
import '../widgets/record_payment_sheet.dart';
import 'finance_account_page.dart';
import 'finance_recurring_page.dart';

/// F-01: the Finance hub. Native balances only until the FX work lands; the
/// per-currency totals sit in one card without pretending a conversion exists.
class FinanceHubPage extends ConsumerWidget {
  const FinanceHubPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final c = context.mc;
    // Idempotent category seed and occurrence/auto-post maintenance fire once
    // per container, off the first frame.
    ref.watch(financeSeedProvider);
    ref.watch(financeMaintenanceProvider);
    final accountsState = ref.watch(financeAccountsProvider);
    final balances = ref.watch(financeBalancesProvider).value ?? const <String, int>{};
    final accounts = accountsState.value;
    final templates = ref.watch(financeRecurringProvider).value ?? const <FinanceRecurring>[];
    final upcoming = ref.watch(financeUpcomingOccurrencesProvider).value ?? const <FinanceOccurrence>[];
    final templateById = {for (final template in templates) template.id: template};
    final comingUp = <({FinanceOccurrence occurrence, FinanceRecurring template})>[];
    for (final occurrence in upcoming) {
      final template = templateById[occurrence.recurringId];
      if (template == null || !template.active) continue;
      comingUp.add((occurrence: occurrence, template: template));
      if (comingUp.length == 5) break;
    }
    final topInset = MediaQuery.paddingOf(context).top;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(financeAccountsProvider);
        ref.invalidate(financeBalancesProvider);
      },
      child: ListView(
        padding: EdgeInsets.fromLTRB(20, 14 + topInset, 20, 28 + bottomInset),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.financeTab, style: SundialType.headline(28, color: c.text)),
                    if (accounts != null && accounts.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        l10n.financeAccountsCount(accounts.length),
                        style: SundialType.body(12.5, color: c.textSecondary),
                      ),
                    ],
                  ],
                ),
              ),
              SundialAddButton(
                tooltip: l10n.financeAddAccount,
                size: 46,
                onTap: () => showAccountEditor(context),
              ),
            ],
          ),
          if (accountsState.hasError) SundialNotice(text: l10n.financeCouldNotLoad('${accountsState.error}')),
          const SizedBox(height: 14),
          if (accounts == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (accounts.isEmpty)
            AppEmptyState(
              icon: Icons.account_balance_wallet_outlined,
              title: l10n.financeEmptyTitle,
              message: l10n.financeEmptyMessage,
              action: FilledButton.tonalIcon(
                onPressed: () => showAccountEditor(context),
                icon: const Icon(Icons.add, size: 18),
                label: Text(l10n.financeAddAccount),
              ),
            )
          else ...[
            _TotalsCard(accounts: accounts, balances: balances),
            const SizedBox(height: 18),
            SectionLabel(l10n.financeAccounts),
            for (var index = 0; index < accounts.length; index++) ...[
              if (index > 0) const SizedBox(height: 8),
              _AccountCard(
                account: accounts[index],
                balance: balances[accounts[index].id] ?? accounts[index].openingBalanceMinor,
                onTap: () {
                  playUiSound(context, UiSound.open);
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => FinanceAccountPage(accountId: accounts[index].id),
                    ),
                  );
                },
              ),
            ],
            const SizedBox(height: 18),
            SectionLabel(
              l10n.financeComingUp,
              trailing: Pressable(
                onTap: () {
                  playUiSound(context, UiSound.open);
                  Navigator.of(context)
                      .push(MaterialPageRoute<void>(builder: (_) => const FinanceRecurringPage()));
                },
                semanticLabel: l10n.financeManage,
                semanticButton: true,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  child: Text(l10n.financeManage, style: SundialType.label(12, color: c.accent)),
                ),
              ),
            ),
            if (comingUp.isEmpty)
              SoftCard(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Text(l10n.financeNoUpcoming, style: SundialType.body(12.5, color: c.textSecondary)),
              )
            else
              SoftCard(
                padding: const EdgeInsets.symmetric(vertical: 2),
                clip: true,
                child: Column(
                  children: [
                    for (var index = 0; index < comingUp.length; index++) ...[
                      if (index > 0) const Divider(height: 1, indent: 14, endIndent: 14),
                      _ComingUpRow(
                        occurrence: comingUp[index].occurrence,
                        template: comingUp[index].template,
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

enum _ComingUpAction { skip }

class _ComingUpRow extends ConsumerWidget {
  const _ComingUpRow({required this.occurrence, required this.template});

  final FinanceOccurrence occurrence;
  final FinanceRecurring template;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final c = context.mc;
    final manual = template.posting == FinancePosting.manual;
    final income = template.direction == FinanceDirection.income;
    final content = Padding(
      padding: const EdgeInsets.fromLTRB(14, 11, 4, 11),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: income ? c.successSoft : c.dangerSoft,
              borderRadius: BorderRadius.circular(SundialRadii.sm),
            ),
            child: Icon(
              income ? Icons.south_west_rounded : Icons.north_east_rounded,
              size: 16,
              color: income ? c.success : c.danger,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        template.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: SundialType.body(13.5, weight: FontWeight.w700, color: c.text),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      financeOccurrenceAmountLabel(context, occurrence, template),
                      style: SundialType.title(13.5, color: c.text),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        financeOccurrenceRangeText(context, occurrence),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: SundialType.body(11.5, color: c.textTertiary),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FinancePostingChip(posting: template.posting),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return Row(
      children: [
        Expanded(
          child: Pressable(
            onTap: manual
                ? () => showRecordPaymentSheet(context, occurrence: occurrence, template: template)
                : null,
            semanticLabel: template.name,
            semanticButton: manual,
            child: content,
          ),
        ),
        SundialMenuButton<_ComingUpAction>(
          actions: [
            SundialMenuAction(
              value: _ComingUpAction.skip,
              label: l10n.financeSkipThisMonth,
              icon: Icons.skip_next_outlined,
            ),
          ],
          onSelected: (_) => _skip(context, ref),
          tooltip: l10n.financeMoreActions,
          iconSize: 20,
        ),
      ],
    );
  }

  Future<void> _skip(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    try {
      await ref.read(financeRepositoryProvider).skipOccurrence(occurrence.id);
    } catch (error) {
      if (!context.mounted) return;
      playUiSound(context, UiSound.error);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.financeCouldNotSkip('$error'))));
      return;
    }
    if (!context.mounted) return;
    playUiSound(context, UiSound.remove);
  }
}

class _TotalsCard extends StatelessWidget {
  const _TotalsCard({required this.accounts, required this.balances});

  final List<FinanceAccount> accounts;
  final Map<String, int> balances;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.mc;
    // Without FX there is no honest single total across currencies, so each
    // currency keeps its own row. A card's debt counts negative in its own pot.
    final totals = <String, int>{};
    for (final account in accounts) {
      final balance = financeDisplayBalance(account, balances[account.id] ?? account.openingBalanceMinor);
      totals[account.currency] = (totals[account.currency] ?? 0) + balance;
    }
    final currencies = totals.keys.toList()..sort();
    return SoftCard(
      color: c.accent,
      borderColor: c.accent,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var index = 0; index < currencies.length; index++) ...[
            if (index > 0) const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Text(
                    l10n.financeTotal(currencies[index]),
                    style: SundialType.label(11, color: c.onAccent.withValues(alpha: 0.75)),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  Money(totals[currencies[index]]!, currencies[index]).format(),
                  style: SundialType.title(currencies.length == 1 ? 24 : 17, color: c.onAccent),
                ),
              ],
            ),
          ],
          // Converted display-currency line with rate and date lands here once
          // the FX work from spec §6.4 is wired.
        ],
      ),
    );
  }
}

class _AccountCard extends StatelessWidget {
  const _AccountCard({required this.account, required this.balance, required this.onTap});

  final FinanceAccount account;
  final int balance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.mc;
    final kindLabel = financeKindLabel(context, account.kind);
    final meta = account.isCard
        ? l10n.financeAccountMetaOwed(kindLabel, account.currency)
        : l10n.financeAccountMeta(kindLabel, account.currency);
    final shown = financeDisplayBalance(account, balance);
    return SoftCard(
      padding: EdgeInsets.zero,
      clip: true,
      child: Pressable(
        onTap: onTap,
        semanticLabel: account.name,
        semanticButton: true,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
          child: Row(
            children: [
              FinanceAccountAvatar(kind: account.kind, size: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            account.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: SundialType.body(14.5, weight: FontWeight.w700, color: c.text),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          Money(shown, account.currency).format(),
                          style: SundialType.title(15, color: shown < 0 ? c.danger : c.text),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(meta, style: SundialType.body(11.5, color: c.textTertiary)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

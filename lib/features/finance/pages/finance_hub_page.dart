import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sundial_core/sundial_core.dart';

import '../../../core/i18n/date_labels.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/sound/sound_service.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../models/finance.dart';
import '../../../models/finance_recurring.dart';
import '../../../state/providers.dart';
import '../../../state/settings_controller.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_radii.dart';
import '../../../theme/app_typography.dart';
import '../widgets/account_editor_sheet.dart';
import '../widgets/account_visuals.dart';
import '../widgets/converted_amount.dart';
import '../widgets/month_summary_sheet.dart';
import '../widgets/sensitive_amount.dart';
import '../widgets/record_payment_sheet.dart';
import '../widgets/recurring_editor_sheet.dart';
import 'finance_account_page.dart';
import 'finance_recurring_page.dart';
import 'capture_spending_page.dart';

/// F-01: the Finance hub. Native balances first; when exchange rates are on,
/// the converted lines and the display-currency total sit under them, and a
/// missing rate falls back to per-currency rows instead of a partial sum.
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
    final today = localDateAt(ref.watch(nowProvider), ref.watch(deviceTimeZoneProvider));
    final monthStart = LocalDate(today.year, today.month, 1);
    final monthEnd = LocalDate(today.year, today.month, today.daysInMonth);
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
                key: const ValueKey('financeAddMenu'),
                icon: Icons.add,
                tooltip: l10n.financeAddMenu,
                size: 46,
                onTap: () => _openAddMenu(context),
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
            const SizedBox(height: 12),
            _MonthCard(monthStart: monthStart, monthEnd: monthEnd),
            const SizedBox(height: 18),
            SectionLabel(l10n.financeAccounts),
            for (var index = 0; index < accounts.length; index++) ...[
              if (index > 0) const SizedBox(height: 8),
              _AccountCard(
                account: accounts[index],
                balance: balances[accounts[index].id] ?? accounts[index].openingBalanceMinor,
                today: today,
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

enum _HubAddAction { account, invoice, recurring }

Future<void> _openAddMenu(BuildContext context) async {
  final l10n = context.l10n;
  final action = await showAppSheet<_HubAddAction>(
    context: context,
    builder: (sheetContext) => AppSheet(
      title: l10n.financeAddMenu,
      scroll: false,
      children: [
        SheetAction(
          key: const ValueKey('hubAddAccount'),
          icon: Icons.account_balance_wallet_outlined,
          label: l10n.financeNewAccount,
          onTap: () => Navigator.of(sheetContext).pop(_HubAddAction.account),
        ),
        SheetAction(
          key: const ValueKey('hubAddInvoice'),
          icon: Icons.receipt_long_outlined,
          label: l10n.financeNewInvoice,
          onTap: () => Navigator.of(sheetContext).pop(_HubAddAction.invoice),
        ),
        SheetAction(
          key: const ValueKey('hubAddRecurring'),
          icon: Icons.event_repeat_outlined,
          label: l10n.financeRecurringNew,
          onTap: () => Navigator.of(sheetContext).pop(_HubAddAction.recurring),
        ),
      ],
    ),
  );
  if (action == null || !context.mounted) return;
  playUiSound(context, UiSound.open);
  if (action == _HubAddAction.account) {
    await showAccountEditor(context);
  } else if (action == _HubAddAction.invoice) {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const CaptureSpendingPage()));
  } else {
    await showRecurringEditor(context);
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
                    FinanceAmountText(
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

class _TotalsCard extends ConsumerWidget {
  const _TotalsCard({required this.accounts, required this.balances});

  final List<FinanceAccount> accounts;
  final Map<String, int> balances;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final c = context.mc;
    final settings = ref.watch(settingsProvider);
    final today = localDateAt(ref.watch(nowProvider), ref.watch(deviceTimeZoneProvider));
    final display = settings.financeDisplayCurrency;
    final fxOn = settings.financeFxEnabled && settings.onlineEnabled;
    // Without FX there is no honest single total across currencies, so each
    // currency keeps its own row. A card's debt counts negative in its own pot.
    final totals = <String, int>{};
    for (final account in accounts) {
      final balance = financeDisplayBalance(account, balances[account.id] ?? account.openingBalanceMinor);
      totals[account.currency] = (totals[account.currency] ?? 0) + balance;
    }
    final currencies = totals.keys.toList()..sort();

    // With FX on and every used currency resolved, the display-currency total
    // becomes the headline; a single missing rate drops back to per-currency
    // rows rather than showing a partial sum.
    int? convertedTotal;
    if (fxOn && currencies.any((currency) => currency != display)) {
      var sum = totals[display] ?? 0;
      var resolved = true;
      for (final currency in currencies) {
        if (currency == display) continue;
        final resolution = ref
            .watch(fxResolutionProvider((base: currency, quote: display, date: today)))
            .value;
        if (resolution == null) {
          resolved = false;
          continue;
        }
        sum += ExchangeRate.parse(resolution.rateText)
            .convert(totals[currency]!, fromCurrency: currency, toCurrency: display);
      }
      if (resolved) convertedTotal = sum;
    }

    // The headline already sums every pot in the display currency, so the
    // native display-currency row would repeat the same label with a different
    // number; keep only the other currencies as the breakdown.
    final breakdownCurrencies = convertedTotal == null
        ? currencies
        : currencies.where((currency) => currency != display).toList();

    return SoftCard(
      color: c.accent,
      borderColor: c.accent,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (convertedTotal != null) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Text(
                    l10n.financeTotalDisplay(display),
                    style: SundialType.label(11, color: c.onAccent.withValues(alpha: 0.75)),
                  ),
                ),
                const SizedBox(width: 12),
                FinanceAmountText(
                  Money(convertedTotal, display).format(),
                  style: SundialType.title(24, color: c.onAccent),
                ),
              ],
            ),
            const SizedBox(height: 10),
          ],
          for (var index = 0; index < breakdownCurrencies.length; index++) ...[
            if (index > 0) const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Text(
                    l10n.financeTotal(breakdownCurrencies[index]),
                    style: SundialType.label(11, color: c.onAccent.withValues(alpha: 0.75)),
                  ),
                ),
                const SizedBox(width: 12),
                FinanceAmountText(
                  Money(totals[breakdownCurrencies[index]]!, breakdownCurrencies[index]).format(),
                  style: SundialType.title(
                    convertedTotal == null && currencies.length == 1 ? 24 : 17,
                    color: c.onAccent,
                  ),
                ),
              ],
            ),
            if (fxOn && breakdownCurrencies[index] != display)
              Align(
                alignment: Alignment.centerRight,
                child: FinanceConvertedLine(
                  amountMinor: totals[breakdownCurrencies[index]]!,
                  fromCurrency: breakdownCurrencies[index],
                  onAccent: true,
                  alignEnd: true,
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _MonthCard extends ConsumerWidget {
  const _MonthCard({required this.monthStart, required this.monthEnd});

  final LocalDate monthStart;
  final LocalDate monthEnd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final c = context.mc;
    final settings = ref.watch(settingsProvider);
    final today = localDateAt(ref.watch(nowProvider), ref.watch(deviceTimeZoneProvider));
    final display = settings.financeDisplayCurrency;
    final fxOn = settings.financeFxEnabled && settings.onlineEnabled;
    final totals = ref.watch(financeMonthTotalsProvider).value;
    final currencies = totals == null ? const <String>[] : (totals.currencies.keys.toList()..sort());

    int? convertedIn;
    int? convertedOut;
    if (totals != null) {
      if (currencies.isEmpty) {
        convertedIn = 0;
        convertedOut = 0;
      } else if (currencies.every((currency) => currency == display)) {
        // Everything is already in the display currency; no rate is needed.
        convertedIn = totals.currencies[display]!.inMinor;
        convertedOut = totals.currencies[display]!.outMinor;
      } else if (fxOn) {
        var sumIn = 0;
        var sumOut = 0;
        var resolved = true;
        for (final currency in currencies) {
          final bucket = totals.currencies[currency]!;
          if (currency == display) {
            sumIn += bucket.inMinor;
            sumOut += bucket.outMinor;
            continue;
          }
          final resolution = ref
              .watch(fxResolutionProvider((base: currency, quote: display, date: today)))
              .value;
          if (resolution == null) {
            resolved = false;
            continue;
          }
          final rate = ExchangeRate.parse(resolution.rateText);
          sumIn += rate.convert(bucket.inMinor, fromCurrency: currency, toCurrency: display);
          sumOut += rate.convert(bucket.outMinor, fromCurrency: currency, toCurrency: display);
        }
        if (resolved) {
          convertedIn = sumIn;
          convertedOut = sumOut;
        }
      }
    }

    return SoftCard(
      padding: EdgeInsets.zero,
      clip: true,
      child: Pressable(
        onTap: () {
          playUiSound(context, UiSound.open);
          showAppSheet<void>(
            context: context,
            builder: (_) => MonthSummarySheet(monthStart: monthStart, monthEnd: monthEnd),
          );
        },
        semanticLabel: l10n.financeMonthSummary,
        semanticButton: true,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 13, 12, 13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(l10n.financeThisMonth, style: SundialType.label(11.5, color: c.textTertiary)),
                  ),
                  Icon(Icons.chevron_right, size: 19, color: c.textTertiary),
                ],
              ),
              const SizedBox(height: 8),
              if (totals == null)
                const Align(
                  alignment: Alignment.centerLeft,
                  child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                )
              else if (convertedIn != null && convertedOut != null) ...[
                _MonthRow(
                  label: l10n.financeMonthIn,
                  value: Money(convertedIn, display).format(),
                  color: c.success,
                ),
                _MonthRow(
                  label: l10n.financeMonthOut,
                  value: Money(convertedOut, display).format(),
                  color: c.danger,
                ),
                _MonthRow(
                  label: l10n.financeMonthNet,
                  value: Money(convertedIn - convertedOut, display).format(),
                  color: convertedIn - convertedOut < 0 ? c.danger : c.success,
                ),
              ] else
                for (var index = 0; index < currencies.length; index++) ...[
                  if (index > 0) const SizedBox(height: 8),
                  Text(currencies[index], style: SundialType.label(10.5, color: c.textTertiary)),
                  const SizedBox(height: 3),
                  _MonthRow(
                    label: l10n.financeMonthIn,
                    value: Money(totals.currencies[currencies[index]]!.inMinor, currencies[index]).format(),
                    color: c.success,
                  ),
                  _MonthRow(
                    label: l10n.financeMonthOut,
                    value: Money(totals.currencies[currencies[index]]!.outMinor, currencies[index]).format(),
                    color: c.danger,
                  ),
                  _MonthRow(
                    label: l10n.financeMonthNet,
                    value: Money(totals.currencies[currencies[index]]!.netMinor, currencies[index]).format(),
                    color: totals.currencies[currencies[index]]!.netMinor < 0 ? c.danger : c.success,
                  ),
                ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MonthRow extends StatelessWidget {
  const _MonthRow({required this.label, required this.value, required this.color});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: SundialType.body(12.5, color: c.textSecondary)),
          ),
          FinanceAmountText(value, style: SundialType.title(13.5, color: color)),
        ],
      ),
    );
  }
}

class _AccountCard extends ConsumerWidget {
  const _AccountCard({
    required this.account,
    required this.balance,
    required this.today,
    required this.onTap,
  });

  final FinanceAccount account;
  final int balance;
  final LocalDate today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final c = context.mc;
    final kindLabel = financeKindLabel(context, account.kind);
    var meta = account.isCard
        ? l10n.financeAccountMetaOwed(kindLabel, account.currency)
        : l10n.financeAccountMeta(kindLabel, account.currency);
    final schedule = account.cardSchedule;
    if (schedule != null) {
      var due = schedule.dueDateForCut(schedule.lastCutOnOrBefore(today));
      if (today.isAfter(due)) {
        due = schedule.dueDateForCut(schedule.nextCutAfter(today));
      }
      meta = '$meta · ${l10n.financeCardDueShort(formatShortDate(context, due.toDateTime()))}';
    }
    final shown = financeDisplayBalance(account, balance);
    final limit = account.creditLimitMinor;
    String? availableLine;
    if (limit != null) {
      final owed = balance < 0 ? -balance : 0;
      var available = limit - owed;
      if (available < 0) available = 0;
      availableLine = '${l10n.financeCardAvailable} · ${Money(available, account.currency).format()}';
    }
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
                        FinanceAmountText(
                          Money(shown, account.currency).format(),
                          style: SundialType.title(15, color: shown < 0 ? c.danger : c.text),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(meta, style: SundialType.body(11.5, color: c.textTertiary)),
                    if (availableLine != null) ...[
                      const SizedBox(height: 2),
                      FinanceAmountText(availableLine, style: SundialType.body(11.5, color: c.textSecondary)),
                    ],
                    FinanceConvertedLine(amountMinor: shown, fromCurrency: account.currency),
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

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sundial_core/sundial_core.dart';

import '../../../core/i18n/l10n.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../models/finance.dart';
import '../../../state/providers.dart';
import '../../../state/settings_controller.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_typography.dart';
import 'sensitive_amount.dart';

/// Per-category breakdown of one month's non-transfer movements.
///
/// When exchange rates are on and every used currency resolves to the display
/// currency, rows and totals are converted and merged. Otherwise each currency
/// keeps its own category rows and subtotals rather than showing a partial sum.
class MonthSummarySheet extends ConsumerStatefulWidget {
  const MonthSummarySheet({super.key, required this.monthStart, required this.monthEnd});

  final LocalDate monthStart;
  final LocalDate monthEnd;

  @override
  ConsumerState<MonthSummarySheet> createState() => _MonthSummarySheetState();
}

class _MonthSummarySheetState extends ConsumerState<MonthSummarySheet> {
  late final Future<_SummaryData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_SummaryData> _load() async {
    final repository = ref.read(financeRepositoryProvider);
    final transactionsFuture = repository.readTransactions(start: widget.monthStart, end: widget.monthEnd);
    final categoriesFuture = repository.readCategories(includeArchived: true);
    final transactions = await transactionsFuture;
    final categories = await categoriesFuture;
    return _SummaryData(
      transactions: [
        for (final transaction in transactions)
          if (!transaction.isTransfer) transaction,
      ],
      categoryNames: {for (final category in categories) category.id: category.name},
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return FutureBuilder<_SummaryData>(
      future: _future,
      builder: (context, snapshot) {
        final data = snapshot.data;
        if (snapshot.hasError) {
          return AppSheet(
            title: l10n.financeMonthSummary,
            subtitle: l10n.financeMonthSummarySubtitle,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  '${snapshot.error}',
                  style: SundialType.body(13, color: context.mc.textSecondary),
                ),
              ),
            ],
          );
        }
        if (data == null) {
          return AppSheet(
            title: l10n.financeMonthSummary,
            subtitle: l10n.financeMonthSummarySubtitle,
            children: const [
              Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(child: CircularProgressIndicator()),
              ),
            ],
          );
        }
        if (data.transactions.isEmpty) {
          return AppSheet(
            title: l10n.financeMonthSummary,
            subtitle: l10n.financeMonthSummarySubtitle,
            children: [
              AppEmptyState(icon: Icons.insights_outlined, title: l10n.financeMonthEmpty, compact: true),
            ],
          );
        }
        return AppSheet(
          title: l10n.financeMonthSummary,
          subtitle: l10n.financeMonthSummarySubtitle,
          children: _breakdown(context, ref, data, l10n),
        );
      },
    );
  }

  List<Widget> _breakdown(BuildContext context, WidgetRef ref, _SummaryData data, AppLocalizations l10n) {
    final c = context.mc;
    final settings = ref.watch(settingsProvider);
    final today = localDateAt(ref.watch(nowProvider), ref.watch(deviceTimeZoneProvider));
    final display = settings.financeDisplayCurrency;
    final fxOn = settings.financeFxEnabled && settings.onlineEnabled;

    final buckets = <String, _CurrencyBucket>{};
    for (final transaction in data.transactions) {
      final bucket = buckets.putIfAbsent(transaction.currency, _CurrencyBucket.new);
      final amount = transaction.amountMinor;
      if (transaction.direction == FinanceDirection.income) {
        bucket.income[transaction.categoryId] = (bucket.income[transaction.categoryId] ?? 0) + amount;
        bucket.inMinor += amount;
      } else {
        bucket.expense[transaction.categoryId] = (bucket.expense[transaction.categoryId] ?? 0) + amount;
        bucket.outMinor += amount;
      }
    }
    final currencies = buckets.keys.toList()..sort();

    final rates = <String, ExchangeRate>{};
    var allResolved = true;
    for (final currency in currencies) {
      if (currency == display) continue;
      if (!fxOn) {
        allResolved = false;
        continue;
      }
      final resolution = ref.watch(fxResolutionProvider((base: currency, quote: display, date: today))).value;
      if (resolution == null) {
        allResolved = false;
        continue;
      }
      rates[currency] = ExchangeRate.parse(resolution.rateText);
    }

    int convert(int amountMinor, String currency) {
      if (currency == display) return amountMinor;
      final rate = rates[currency];
      if (rate == null) return 0;
      return rate.convert(amountMinor, fromCurrency: currency, toCurrency: display);
    }

    final children = <Widget>[];
    if (allResolved) {
      final expenses = <String?, int>{};
      final incomes = <String?, int>{};
      var inTotal = 0;
      var outTotal = 0;
      for (final currency in currencies) {
        final bucket = buckets[currency]!;
        for (final entry in bucket.expense.entries) {
          expenses[entry.key] = (expenses[entry.key] ?? 0) + convert(entry.value, currency);
        }
        for (final entry in bucket.income.entries) {
          incomes[entry.key] = (incomes[entry.key] ?? 0) + convert(entry.value, currency);
        }
        inTotal += convert(bucket.inMinor, currency);
        outTotal += convert(bucket.outMinor, currency);
      }
      if (expenses.isNotEmpty) {
        children
          ..add(SectionLabel(l10n.financeDirectionExpense))
          ..add(_CategoryCard(amounts: expenses, currency: display, names: data.categoryNames));
      }
      if (incomes.isNotEmpty) {
        if (children.isNotEmpty) children.add(const SizedBox(height: 14));
        children
          ..add(SectionLabel(l10n.financeDirectionIncome))
          ..add(_CategoryCard(amounts: incomes, currency: display, names: data.categoryNames));
      }
      children
        ..add(const SizedBox(height: 14))
        ..add(
          SoftCard(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: _TotalsBlock(inMinor: inTotal, outMinor: outTotal, currency: display),
          ),
        );
      return children;
    }

    for (var index = 0; index < currencies.length; index++) {
      final currency = currencies[index];
      final bucket = buckets[currency]!;
      if (index > 0) children.add(const SizedBox(height: 14));
      children.add(SectionLabel(currency));
      children.add(
        SoftCard(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (bucket.expense.isNotEmpty) ...[
                Text(l10n.financeDirectionExpense, style: SundialType.label(11, color: c.textTertiary)),
                const SizedBox(height: 4),
                ..._categoryRows(bucket.expense, currency, data.categoryNames, l10n),
                const SizedBox(height: 10),
              ],
              if (bucket.income.isNotEmpty) ...[
                Text(l10n.financeDirectionIncome, style: SundialType.label(11, color: c.textTertiary)),
                const SizedBox(height: 4),
                ..._categoryRows(bucket.income, currency, data.categoryNames, l10n),
                const SizedBox(height: 10),
              ],
              const Divider(height: 1),
              const SizedBox(height: 8),
              _TotalsBlock(inMinor: bucket.inMinor, outMinor: bucket.outMinor, currency: currency),
            ],
          ),
        ),
      );
    }
    return children;
  }

  List<Widget> _categoryRows(
    Map<String?, int> amounts,
    String currency,
    Map<String, String> names,
    AppLocalizations l10n,
  ) {
    final entries = amounts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return [
      for (final entry in entries)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  entry.key == null ? l10n.uncategorized : (names[entry.key] ?? l10n.financeCategoryNone),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: SundialType.body(13, color: context.mc.text),
                ),
              ),
              const SizedBox(width: 10),
              FinanceAmountText(
                Money(entry.value, currency).format(),
                style: SundialType.title(13, color: context.mc.text),
              ),
            ],
          ),
        ),
    ];
  }
}

class _SummaryData {
  const _SummaryData({required this.transactions, required this.categoryNames});

  final List<FinanceTransaction> transactions;
  final Map<String, String> categoryNames;
}

class _CurrencyBucket {
  final Map<String?, int> expense = {};
  final Map<String?, int> income = {};
  int inMinor = 0;
  int outMinor = 0;
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({required this.amounts, required this.currency, required this.names});

  final Map<String?, int> amounts;
  final String currency;
  final Map<String, String> names;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.mc;
    final entries = amounts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return SoftCard(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
      child: Column(
        children: [
          for (final entry in entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      entry.key == null ? l10n.uncategorized : (names[entry.key] ?? l10n.financeCategoryNone),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: SundialType.body(13, color: c.text),
                    ),
                  ),
                  const SizedBox(width: 10),
                  FinanceAmountText(
                    Money(entry.value, currency).format(),
                    style: SundialType.title(13, color: c.text),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _TotalsBlock extends StatelessWidget {
  const _TotalsBlock({required this.inMinor, required this.outMinor, required this.currency});

  final int inMinor;
  final int outMinor;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.mc;
    final net = inMinor - outMinor;
    return Column(
      children: [
        _TotalRow(label: l10n.financeMonthIn, value: Money(inMinor, currency).format(), color: c.success),
        const SizedBox(height: 6),
        _TotalRow(label: l10n.financeMonthOut, value: Money(outMinor, currency).format(), color: c.danger),
        const SizedBox(height: 6),
        _TotalRow(
          label: l10n.financeMonthNet,
          value: Money(net, currency).format(),
          color: net < 0 ? c.danger : c.success,
        ),
      ],
    );
  }
}

class _TotalRow extends StatelessWidget {
  const _TotalRow({required this.label, required this.value, required this.color});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: SundialType.body(13, weight: FontWeight.w700, color: c.text),
          ),
        ),
        FinanceAmountText(value, style: SundialType.title(14, color: color)),
      ],
    );
  }
}

import 'dart:io';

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
import '../capture/receipt_store.dart';
import '../widgets/sensitive_amount.dart';
import '../widgets/transaction_editor_sheet.dart';

/// Watches one ledger row by id across every account, so a detail page can
/// show an older movement than the account page's capped list and still react
/// to edits and deletes.
final _transactionByIdProvider = StreamProvider.family<FinanceTransaction?, String>((ref, id) {
  final repository = ref.watch(financeRepositoryProvider);
  return repository.watchTransactions().map((rows) {
    for (final row in rows) {
      if (row.id == id) return row;
    }
    return null;
  });
}, isAutoDispose: true);

/// F-09: one transaction's full record.
///
/// The historical FX line has three states from docs/finance §6.4: an
/// immutable snapshot saved with the row, a lookup for that date marked as
/// looked up later, or unavailable when no rate exists at all. With exchange
/// rates off the secondary lines disappear without leaving a gap.
class TransactionDetailPage extends ConsumerWidget {
  const TransactionDetailPage({super.key, required this.transactionId, this.receiptStore});

  final String transactionId;

  /// Test seam: the default store resolves its root through path_provider,
  /// which is unavailable in plain widget tests.
  final ReceiptStore? receiptStore;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final async = ref.watch(_transactionByIdProvider(transactionId));
    final transaction = async.value;
    if (transaction == null) {
      if (async.isLoading && !async.hasValue) {
        return SundialPage(
          title: l10n.financeTransactionDetail,
          child: const Center(child: CircularProgressIndicator()),
        );
      }
      return SundialPage(
        title: l10n.financeTransactionDetail,
        child: AppEmptyState(icon: Icons.receipt_long_outlined, title: l10n.financeTransactionNotFound),
      );
    }

    final c = context.mc;
    final accounts = ref.watch(financeAccountsProvider).value ?? const <FinanceAccount>[];
    FinanceAccount? matchedAccount;
    for (final item in accounts) {
      if (item.id == transaction.accountId) {
        matchedAccount = item;
        break;
      }
    }
    final account = matchedAccount;
    final categories = ref.watch(financeCategoriesProvider).value ?? const <FinanceCategory>[];
    String? categoryName;
    for (final category in categories) {
      if (category.id == transaction.categoryId) categoryName = category.name;
    }
    String? recurringName;
    if (transaction.recurringId != null) {
      final recurring = ref.watch(financeRecurringProvider).value ?? const <FinanceRecurring>[];
      for (final template in recurring) {
        if (template.id == transaction.recurringId) recurringName = template.name;
      }
    }

    final income = transaction.direction == FinanceDirection.income;
    final payee = transaction.payee.trim();
    final title = transaction.isTransfer
        ? l10n.financeTransfer
        : payee.isEmpty
        ? l10n.financeMovement
        : payee;
    final signedAmount =
        '${income ? '+' : '-'}${Money(transaction.amountMinor, transaction.currency).format()}';
    final dateText = formatFullDate(context, transaction.date.toDateTime());
    final subtitle = account == null ? dateText : '$dateText · ${account.name}';

    return SundialPage(
      title: l10n.financeTransactionDetail,
      subtitle: subtitle,
      actions: [
        if (!transaction.isTransfer && account != null)
          GlassIconButton(
            key: const ValueKey('financeTransactionEdit'),
            icon: Icons.edit_outlined,
            tooltip: l10n.financeEditTransaction,
            size: 40,
            onTap: () => _edit(context, account, transaction),
          ),
      ],
      child: ListView(
        padding: const EdgeInsets.only(bottom: 12),
        children: [
          const SizedBox(height: 6),
          Center(
            child: Column(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: c.accentSoft,
                    borderRadius: BorderRadius.circular(SundialRadii.md),
                  ),
                  child: Icon(
                    transaction.attachmentMediaId != null
                        ? Icons.receipt_long_outlined
                        : income
                        ? Icons.south_west_rounded
                        : Icons.north_east_rounded,
                    size: 24,
                    color: c.accent,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: SundialType.title(15, weight: FontWeight.w800, color: c.text),
                ),
                const SizedBox(height: 4),
                FinanceAmountText(
                  signedAmount,
                  textAlign: TextAlign.center,
                  style: SundialType.headline(30, color: c.text),
                ),
                const SizedBox(height: 2),
                _DetailConvertedLine(transaction: transaction),
              ],
            ),
          ),
          _DetailFxCard(transaction: transaction),
          const SizedBox(height: 14),
          SoftCard(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _DetailField(
                  label: l10n.financeAccount,
                  value: account == null ? transaction.currency : '${account.name} · ${account.currency}',
                ),
                const Divider(height: 1),
                _DetailField(label: l10n.financeCategory, value: categoryName ?? l10n.financeCategoryNone),
                if (transaction.recurringId != null) ...[
                  const Divider(height: 1),
                  _DetailField(
                    label: l10n.financeLinkedRecurring,
                    value: recurringName ?? transaction.recurringId!,
                  ),
                ],
                if (transaction.notes.trim().isNotEmpty) ...[
                  const Divider(height: 1),
                  _DetailField(label: l10n.financeNotes, value: transaction.notes.trim()),
                ],
                if (transaction.attachmentMediaId != null) ...[
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: _ReceiptSection(
                      receiptId: transaction.attachmentMediaId!,
                      receiptStore: receiptStore,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          Center(
            child: TextButton.icon(
              key: const ValueKey('financeTransactionDelete'),
              onPressed: () => _delete(context, ref, transaction),
              style: TextButton.styleFrom(foregroundColor: c.danger),
              icon: Icon(Icons.delete_outline, size: 18, color: c.danger),
              label: Text(l10n.financeDeleteMovement),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _edit(BuildContext context, FinanceAccount account, FinanceTransaction transaction) async {
    final l10n = context.l10n;
    final saved = await showTransactionEditor(context, account: account, transaction: transaction);
    if (saved != true || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.financeTransactionSaved)));
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, FinanceTransaction transaction) async {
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
    if (confirmed != true || !context.mounted) return;
    try {
      final repository = ref.read(financeRepositoryProvider);
      final groupId = transaction.transferGroupId;
      if (groupId != null) {
        await repository.deleteTransfer(groupId);
      } else {
        await repository.deleteTransaction(transaction.id);
      }
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.financeCouldNotDelete('$error'))));
      return;
    }
    if (!context.mounted) return;
    playUiSound(context, UiSound.remove);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.financeTransactionDeleted)));
    final navigator = Navigator.of(context);
    if (navigator.canPop()) navigator.pop(true);
  }
}

class _DetailField extends StatelessWidget {
  const _DetailField({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: SundialType.label(11, color: c.textTertiary)),
          const SizedBox(height: 3),
          Text(
            value,
            style: SundialType.body(13.5, weight: FontWeight.w600, color: c.text),
          ),
        ],
      ),
    );
  }
}

class _DetailConvertedLine extends ConsumerWidget {
  const _DetailConvertedLine({required this.transaction});

  final FinanceTransaction transaction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    if (!settings.financeFxEnabled || !settings.onlineEnabled) return const SizedBox.shrink();
    final c = context.mc;
    final income = transaction.direction == FinanceDirection.income;
    final sign = income ? '+' : '-';
    final style = SundialType.body(14, color: c.textSecondary);
    final snapshot = transaction.fx;
    if (snapshot != null) {
      if (snapshot.displayCurrency.toUpperCase() == transaction.currency.toUpperCase()) {
        return const SizedBox.shrink();
      }
      return Padding(
        padding: const EdgeInsets.only(top: 2),
        child: FinanceAmountText(
          '≈ $sign${Money(snapshot.convertedMinor.abs(), snapshot.displayCurrency).format()}',
          textAlign: TextAlign.center,
          style: style,
        ),
      );
    }
    final display = settings.financeDisplayCurrency;
    if (display.toUpperCase() == transaction.currency.toUpperCase()) return const SizedBox.shrink();
    final async = ref.watch(
      fxResolutionProvider((base: transaction.currency, quote: display, date: transaction.date)),
    );
    if (async.isLoading && !async.hasValue) return const SizedBox.shrink();
    final resolution = async.value;
    if (resolution == null) {
      return Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Text('≈ —', textAlign: TextAlign.center, style: style),
      );
    }
    final converted = ExchangeRate.parse(resolution.rateText)
        .convert(transaction.amountMinor, fromCurrency: transaction.currency, toCurrency: display);
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: FinanceAmountText(
        '≈ $sign${Money(converted.abs(), display).format()}',
        textAlign: TextAlign.center,
        style: style,
      ),
    );
  }
}

class _DetailFxCard extends ConsumerWidget {
  const _DetailFxCard({required this.transaction});

  final FinanceTransaction transaction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    if (!settings.financeFxEnabled || !settings.onlineEnabled) return const SizedBox.shrink();
    final l10n = context.l10n;
    final snapshot = transaction.fx;
    if (snapshot != null) {
      if (snapshot.displayCurrency.toUpperCase() == transaction.currency.toUpperCase()) {
        return const SizedBox.shrink();
      }
      final rateDate = snapshot.rateDate ?? transaction.date;
      final line = l10n.financeRateSnapshotLine(
        snapshot.rateText,
        formatShortDate(context, rateDate.toDateTime()),
      );
      return _card(context, line);
    }
    final display = settings.financeDisplayCurrency;
    if (display.toUpperCase() == transaction.currency.toUpperCase()) return const SizedBox.shrink();
    final async = ref.watch(
      fxResolutionProvider((base: transaction.currency, quote: display, date: transaction.date)),
    );
    if (async.isLoading && !async.hasValue) return const SizedBox.shrink();
    final resolution = async.value;
    if (resolution == null) return _card(context, l10n.financeRateUnavailableLine);
    final line = l10n.financeRateLookupLine(
      resolution.rateText,
      formatShortDate(context, resolution.actualDate.toDateTime()),
    );
    return _card(context, line);
  }

  Widget _card(BuildContext context, String line) {
    final c = context.mc;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: SoftCard(
        color: c.info.withValues(alpha: 0.10),
        borderColor: c.info.withValues(alpha: 0.25),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.currency_exchange_rounded, size: 18, color: c.info),
            const SizedBox(width: 10),
            Expanded(
              child: Text(line, style: SundialType.body(12.5, color: c.text)),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReceiptSection extends StatefulWidget {
  const _ReceiptSection({required this.receiptId, this.receiptStore});

  final String receiptId;
  final ReceiptStore? receiptStore;

  @override
  State<_ReceiptSection> createState() => _ReceiptSectionState();
}

class _ReceiptSectionState extends State<_ReceiptSection> {
  late final Future<File?> _file;

  @override
  void initState() {
    super.initState();
    final store = widget.receiptStore ?? ReceiptStore();
    _file = store.fileFor(widget.receiptId);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.mc;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.financeCaptureReceipt, style: SundialType.label(11, color: c.textTertiary)),
        const SizedBox(height: 6),
        FutureBuilder<File?>(
          future: _file,
          builder: (context, snapshot) {
            final file = snapshot.data;
            final name = file == null ? '—' : file.uri.pathSegments.last;
            return Row(
              children: [
                Container(
                  width: 44,
                  height: 56,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: c.surfaceAlt,
                    borderRadius: BorderRadius.circular(SundialRadii.xs),
                  ),
                  child: file != null
                      ? Image.file(
                          file,
                          width: 44,
                          height: 56,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Icon(Icons.receipt_long_outlined, color: c.textTertiary),
                        )
                      : Icon(Icons.receipt_long_outlined, color: c.textTertiary),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: SundialType.body(12.5, color: c.textSecondary),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

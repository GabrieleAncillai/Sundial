import 'package:material_ui/material_ui.dart';

import '../../../core/i18n/l10n.dart';
import '../../../models/finance.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_radii.dart';

/// Localised name for an account kind, shared by the hub, the detail header
/// and the editor's segmented control.
String financeKindLabel(BuildContext context, FinanceAccountKind kind) => switch (kind) {
  FinanceAccountKind.bank => context.l10n.financeKindBank,
  FinanceAccountKind.cash => context.l10n.financeKindCash,
  FinanceAccountKind.savings => context.l10n.financeKindSavings,
  FinanceAccountKind.card => context.l10n.financeKindCard,
  FinanceAccountKind.crypto => context.l10n.financeKindCrypto,
  FinanceAccountKind.other => context.l10n.financeKindOther,
};

IconData financeKindIcon(FinanceAccountKind kind) => switch (kind) {
  FinanceAccountKind.bank => Icons.account_balance_outlined,
  FinanceAccountKind.cash => Icons.payments_outlined,
  FinanceAccountKind.savings => Icons.savings_outlined,
  FinanceAccountKind.card => Icons.credit_card,
  FinanceAccountKind.crypto => Icons.currency_bitcoin,
  FinanceAccountKind.other => Icons.wallet_outlined,
};

/// A card's balance is money owed. A negative ledger balance displays as
/// negative owed; a positive balance means the card is overpaid, so nothing is
/// owed (the statement card shows the credit separately).
int financeDisplayBalance(FinanceAccount account, int balance) =>
    account.isCard ? (balance < 0 ? balance : 0) : balance;

/// The rounded kind tile used on account cards and rows. Every colour comes
/// from the context palette, so light, dark and Aero stay in step.
class FinanceAccountAvatar extends StatelessWidget {
  const FinanceAccountAvatar({super.key, required this.kind, this.size = 42});

  final FinanceAccountKind kind;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final (color, soft) = switch (kind) {
      FinanceAccountKind.bank => (c.accent, c.accentSoft),
      FinanceAccountKind.cash => (c.success, c.successSoft),
      FinanceAccountKind.savings => (c.info, c.workSoft),
      FinanceAccountKind.card => (c.warning, c.warningSoft),
      FinanceAccountKind.crypto => (c.info, c.workSoft),
      FinanceAccountKind.other => (c.textSecondary, c.surfaceAlt),
    };
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: soft, borderRadius: BorderRadius.circular(SundialRadii.sm)),
      child: Icon(financeKindIcon(kind), size: size * 0.5, color: color),
    );
  }
}

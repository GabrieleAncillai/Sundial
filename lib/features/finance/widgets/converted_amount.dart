import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sundial_core/sundial_core.dart';

import '../../../core/i18n/date_labels.dart';
import '../../../core/i18n/l10n.dart';
import '../../../state/providers.dart';
import '../../../state/settings_controller.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_typography.dart';
import '../../../services/app_database.dart' show FxFreshness;
import 'sensitive_amount.dart';

/// The secondary line under an amount: "≈ USD 2,400.53 · rate 3,507.56 · 13 Dec".
///
/// Renders nothing while exchange rates are off or the amount is already in the
/// display currency. A resolved rate marks its age: fresh plain, recent dimmed
/// to tertiary, stale in the warning colour. When no rate is available at all
/// it shows an em dash — never a guessed number (docs/finance §6.2/§6.4).
class FinanceConvertedLine extends ConsumerWidget {
  const FinanceConvertedLine({
    super.key,
    required this.amountMinor,
    required this.fromCurrency,
    this.onAccent = false,
    this.alignEnd = false,
  });

  final int amountMinor;
  final String fromCurrency;

  /// On the accent total card the line inherits the card's foreground colour.
  final bool onAccent;
  final bool alignEnd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    if (!settings.financeFxEnabled || !settings.onlineEnabled) return const SizedBox.shrink();
    final display = settings.financeDisplayCurrency;
    if (display.toUpperCase() == fromCurrency.toUpperCase()) return const SizedBox.shrink();

    final l10n = context.l10n;
    final c = context.mc;
    final today = localDateAt(ref.watch(nowProvider), ref.watch(deviceTimeZoneProvider));
    final async = ref.watch(fxResolutionProvider((base: fromCurrency, quote: display, date: today)));
    if (async.isLoading && !async.hasValue) return const SizedBox.shrink();

    final resolution = async.value;
    final baseStyle = SundialType.body(
      11.5,
      color: onAccent ? c.onAccent.withValues(alpha: 0.8) : c.textTertiary,
    );
    final textAlign = alignEnd ? TextAlign.end : TextAlign.start;
    if (resolution == null) {
      return Text('≈ —', textAlign: textAlign, style: baseStyle);
    }

    final converted = ExchangeRate.parse(resolution.rateText)
        .convert(amountMinor, fromCurrency: fromCurrency, toCurrency: display);
    final rateDate = DateTime(
      resolution.actualDate.year,
      resolution.actualDate.month,
      resolution.actualDate.day,
    );
    final stale = resolution.freshness == FxFreshness.stale;
    final recent = resolution.freshness == FxFreshness.recent;
    final label = l10n.financeRateLine(resolution.rateText, formatShortDate(context, rateDate));
    final suffix = stale ? ' · ${l10n.financeRateStale}' : '';
    final style = baseStyle.copyWith(
      color: onAccent
          ? c.onAccent.withValues(alpha: recent ? 0.6 : 0.8)
          : (stale ? c.warning : (recent ? c.textTertiary.withValues(alpha: 0.75) : c.textTertiary)),
    );
    return FinanceAmountText(
      '≈ ${Money(converted, display).format()} · $label$suffix',
      textAlign: textAlign,
      style: style,
    );
  }
}

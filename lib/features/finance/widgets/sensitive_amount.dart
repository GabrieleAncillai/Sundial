import 'dart:ui' show ImageFilter;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/i18n/l10n.dart';
import '../../../state/settings_controller.dart';

/// Session-scoped reveal for hidden balances. Deliberately not persisted: a
/// fresh launch hides every amount again (docs/finance §5 Privacy).
class FinanceAmountsRevealed extends Notifier<bool> {
  @override
  bool build() => false;

  void reveal() => state = true;
}

final financeAmountsRevealedProvider = NotifierProvider<FinanceAmountsRevealed, bool>(
  FinanceAmountsRevealed.new,
);

/// The one place a finance amount becomes text.
///
/// While the hide-balances setting is on and nothing has been tapped this
/// session, the amount renders blurred and tapping it reveals every amount
/// until the app restarts. With the setting off this is a plain [Text], so
/// layouts and finders keep working unchanged.
class FinanceAmountText extends ConsumerWidget {
  const FinanceAmountText(this.text, {super.key, this.style, this.textAlign, this.maxLines, this.overflow});

  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hide = ref.watch(settingsProvider.select((settings) => settings.financeHideBalances));
    final revealed = ref.watch(financeAmountsRevealedProvider);
    if (!hide || revealed) {
      return Text(text, style: style, textAlign: textAlign, maxLines: maxLines, overflow: overflow);
    }
    return Semantics(
      button: true,
      label: context.l10n.financeTapToReveal,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => ref.read(financeAmountsRevealedProvider.notifier).reveal(),
        child: ExcludeSemantics(
          child: ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 7, sigmaY: 7),
            child: Text(text, style: style, textAlign: textAlign, maxLines: maxLines, overflow: overflow),
          ),
        ),
      ),
    );
  }
}

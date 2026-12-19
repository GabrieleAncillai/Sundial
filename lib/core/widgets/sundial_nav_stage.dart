import 'package:material_ui/material_ui.dart';

import 'sundial_nav_bar.dart';
import '../../theme/liquid_colors.dart';
import '../../theme/sundial_style.dart';

/// The phone shell stage: the page keeps the full height and runs behind the
/// floating header and navigation shelf.
///
/// Neither piece of chrome is part of the layout, so its occupancy is published
/// through [MediaQuery.padding] instead. A tab adds `MediaQuery.paddingOf(context)
/// .top` and `.bottom` to its own scroll padding, which keeps the first and last
/// rows reachable without clipping the page on a hard line under the chrome.
/// The chrome itself is frosted, so content stays readable through its blur.
class SundialNavStage extends StatelessWidget {
  const SundialNavStage({
    super.key,
    required this.child,
    required this.navBar,
    this.header,
    this.headerHeight = 0,
    this.sideGutter = 8,
  });

  final Widget child;
  final Widget navBar;

  /// Chrome pinned to the top edge. The page runs behind it; the header paints
  /// its own floating glass capsule over the content.
  final Widget? header;

  /// Total height of [header], including the safe-area inset it paints over.
  /// The header is pinned at the physical top edge; its blur starts there and
  /// the page's scroll clearance includes the inset.
  final double headerHeight;

  /// Gap between the screen edge and the floating shelf.
  final double sideGutter;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final safeTop = media.padding.top;
    final safeBottom = media.padding.bottom;
    final topClearance = header == null ? safeTop : headerHeight;
    final clearance = SundialNavBar.height + SundialNavBar.bottomGap + safeBottom;
    final style = context.style;
    final tokens = LiquidTokens.of(style.brightness);
    return Stack(
      children: [
        Positioned.fill(
          child: MediaQuery(
            data: media.copyWith(
              padding: media.padding.copyWith(top: topClearance, bottom: clearance),
            ),
            child: child,
          ),
        ),
        if (style.isLiquid)
          // A soft foot fade behind the floating dock: scrolled cards dissolve
          // into the wallpaper before the shelf, so no card sliver peeks out
          // below it.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: clearance + 44,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      tokens.auroraBottom.withValues(alpha: 0),
                      tokens.auroraBottom.withValues(alpha: 0.38),
                      tokens.auroraBottom.withValues(alpha: 0.76),
                      tokens.auroraBottom.withValues(alpha: 0.95),
                    ],
                    stops: const <double>[0.0, 0.36, 0.72, 1.0],
                  ),
                ),
              ),
            ),
          ),
        if (header != null) Positioned(left: 0, right: 0, top: 0, child: header!),
        Positioned(
          left: sideGutter,
          right: sideGutter,
          bottom: SundialNavBar.bottomGap + safeBottom,
          child: navBar,
        ),
      ],
    );
  }
}

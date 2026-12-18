import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_radii.dart';
import '../../theme/sundial_style.dart';
import 'glass_kit.dart';
import 'sundial_shelf.dart';

typedef SundialNavItem = ({IconData icon, IconData selectedIcon, String label});

/// The floating bottom navigation from the reference shell. A soft lens slides
/// between destinations. Both styles draw a translucent glass shelf that
/// frosts the page running behind it; Aero adds a specular top highlight, a
/// cyan rim and a glossy selected pill.
///
/// The shelf surface comes from [SundialShelf], which the second-level Spaces
/// shelf reuses, so both bars stay the same material.
class SundialNavBar extends StatelessWidget {
  const SundialNavBar({
    super.key,
    required this.items,
    required this.index,
    required this.onSelected,
    this.dots = const {},
  });

  /// Fixed bar height. Tall enough for an icon and a label with real padding
  /// above and below, which six destinations need on a phone.
  static const double height = 72;

  /// Gap between the shelf edge and the tab slots. Without it the selected
  /// lens in the first and last slots spills past the shelf's rounded corners.
  static const double shelfPadding = 6;

  /// Space between the floating shelf and the bottom safe area.
  static const double bottomGap = 12;

  /// Below this slot width the bar drops labels and enlarges the icons.
  /// Six labelled tabs need about this much room; at 360 dp a six-tab slot is
  /// only ~55 dp and the longest Spanish label no longer fits its lens.
  static const double iconOnlySlotWidth = 60;

  static const double iconSize = 22;
  static const double iconOnlySize = 26;

  final List<SundialNavItem> items;
  final int index;
  final ValueChanged<int> onSelected;

  /// Optional state dots keyed by item index. The Spaces slot uses one to show
  /// which space is active while the label is hidden.
  final Map<int, Color> dots;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final style = context.style;
    final aero = style.hasChromeGradient;
    final reduced = style.performanceMode || MediaQuery.disableAnimationsOf(context);

    return SundialShelf(
      height: height,
      child: LayoutBuilder(
        builder: (context, box) {
          final slot = (box.maxWidth - shelfPadding * 2) / items.length;
          final iconOnly = slot < iconOnlySlotWidth;
          final lens = style.isLiquid
              ? GlassSpringValue(
                  value: shelfPadding + slot * index,
                  reduced: reduced,
                  builder: (context, left, _) => Positioned(
                    key: const ValueKey('nav-selected-lens'),
                    left: left,
                    top: 6,
                    width: slot,
                    height: height - 12,
                    child: const GlassCandyPill(radius: SundialRadii.lg),
                  ),
                )
              : AnimatedPositioned(
                  key: const ValueKey('nav-selected-lens'),
                  duration: reduced ? Duration.zero : const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  left: shelfPadding + slot * index,
                  top: 6,
                  width: slot,
                  height: height - 12,
                  child: DecoratedBox(
                    decoration: aero
                        ? BoxDecoration(
                            gradient: style.selectedGradient,
                            borderRadius: BorderRadius.circular(SundialRadii.lg),
                            border: Border.all(color: c.accent.withValues(alpha: 0.42)),
                            boxShadow: reduced
                                ? null
                                : [
                                    BoxShadow(
                                      color: c.accent.withValues(alpha: 0.18),
                                      blurRadius: 14,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                          )
                        : BoxDecoration(
                            // The shelf is glass now, so a translucent accentSoft
                            // pill would disappear over a card. Mix it over the
                            // solid surface to keep the selected state obvious.
                            color: Color.alphaBlend(c.accentSoft, c.surface),
                            borderRadius: BorderRadius.circular(SundialRadii.lg),
                            border: Border.all(color: c.accent.withValues(alpha: 0.30)),
                          ),
                    child: aero && style.gloss
                        ? DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(SundialRadii.lg),
                              gradient: style.glossGradient,
                            ),
                          )
                        : null,
                  ),
                );
          return Stack(
            children: [
              lens,
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: shelfPadding),
                child: Row(
                  children: [
                    for (var i = 0; i < items.length; i++)
                      Expanded(
                        child: SundialShelfItem(
                          icon: items[i].icon,
                          selectedIcon: items[i].selectedIcon,
                          label: items[i].label,
                          selected: i == index,
                          onTap: () => onSelected(i),
                          iconOnly: iconOnly,
                          iconSize: iconSize,
                          iconOnlySize: iconOnlySize,
                          dotColor: dots[i],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

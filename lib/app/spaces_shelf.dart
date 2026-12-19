import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:sundial_core/sundial_core.dart';

import '../core/widgets/sundial_nav_bar.dart';
import '../core/widgets/sundial_shelf.dart';
import '../theme/app_colors.dart';
import '../theme/app_radii.dart';
import '../theme/sundial_style.dart';
import '../core/widgets/glass_kit.dart';

/// The second-level shelf that pops above the bottom bar when the Spaces slot
/// is tapped.
///
/// It is the bottom bar's own surface ([SundialShelf]) three items wide, with
/// a caret pointing back at the Spaces slot. Picking a space reports the id
/// through [onSelected]; the shell closes the shelf.
class SpacesShelf extends StatelessWidget {
  const SpacesShelf({
    super.key,
    required this.spaces,
    required this.selectedSpaceId,
    required this.onSelected,
    required this.caretX,
  });

  /// The three spaces in display order.
  final List<Space> spaces;

  /// Id of the space currently shown behind the shelf.
  final String selectedSpaceId;

  /// Called with the chosen space id.
  final ValueChanged<String> onSelected;

  /// Centre of the Spaces slot in this widget's coordinates.
  final double caretX;

  /// Width of the shelf: three 76 dp items plus the 6 dp slot padding.
  static const double width = 240;

  /// Vertical gap between this shelf and the main bar.
  static const double gap = 8;

  /// Gap between the shelf edge and its items, matching [SundialNavBar].
  static const double itemPadding = SundialNavBar.shelfPadding;

  static const double _caretSize = 12;

  /// How far the caret dips below the shelf edge.
  static const double caretReach = 9;

  /// Total height including the caret overhang.
  static const double height = SundialNavBar.height + caretReach;

  static (IconData, IconData) _iconsFor(String spaceId) => switch (spaceId) {
    'home' => (Icons.home_outlined, Icons.home),
    'personal' => (Icons.people_outline, Icons.people),
    _ => (Icons.work_outline, Icons.work),
  };

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final style = context.style;
    final aero = style.hasChromeGradient;
    final reduced = style.performanceMode || MediaQuery.disableAnimationsOf(context);
    final items = spaces.take(3).toList(growable: false);
    final index = items.indexWhere((space) => space.id == selectedSpaceId);
    final slot = (width - itemPadding * 2) / math.max(items.length, 1);
    final activeColor = index >= 0
        ? (style.isLiquid ? c.forSpace(items[index].id) : Color(items[index].colorValue))
        : c.accent;
    final edge = style.isLiquid ? style.highlight.withValues(alpha: 0.55) : (aero ? style.rim : c.border);
    final edgeWidth = aero ? 1.4 : 1.0;

    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // The caret is tucked behind the shelf so only its lower point shows.
          Positioned(
            left: caretX - _caretSize / 2,
            top: SundialNavBar.height - _caretSize / 2,
            child: Transform.rotate(
              angle: math.pi / 4,
              child: Container(
                key: const ValueKey('spaces-shelf-caret'),
                width: _caretSize,
                height: _caretSize,
                decoration: BoxDecoration(
                  color: shelfEdgeColor(context),
                  border: Border(
                    right: BorderSide(color: edge, width: edgeWidth),
                    bottom: BorderSide(color: edge, width: edgeWidth),
                  ),
                  borderRadius: const BorderRadius.only(bottomRight: Radius.circular(3)),
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: SundialNavBar.height,
            child: SundialShelf(
              height: SundialNavBar.height,
              child: Stack(
                children: [
                  if (index >= 0)
                    if (style.isLiquid)
                      GlassSpringValue(
                        value: itemPadding + slot * index,
                        reduced: reduced,
                        builder: (context, left, _) => Positioned(
                          left: left + 3,
                          top: 10,
                          width: slot - 6,
                          height: SundialNavBar.height - 20,
                          child: GlassCandyPill(radius: 18, tint: activeColor),
                        ),
                      )
                    else
                      AnimatedPositioned(
                        duration: reduced ? Duration.zero : const Duration(milliseconds: 240),
                        curve: Curves.easeOutCubic,
                        left: itemPadding + slot * index,
                        top: 6,
                        width: slot,
                        height: SundialNavBar.height - 12,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: activeColor.withValues(alpha: 0.20),
                            borderRadius: BorderRadius.circular(SundialRadii.lg),
                            border: Border.all(color: activeColor.withValues(alpha: 0.45)),
                            boxShadow: reduced
                                ? null
                                : [
                                    BoxShadow(
                                      color: activeColor.withValues(alpha: 0.16),
                                      blurRadius: 14,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                          ),
                        ),
                      ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: itemPadding),
                    child: Row(
                      children: [
                        for (final space in items)
                          Expanded(
                            child: SundialShelfItem(
                              icon: _iconsFor(space.id).$1,
                              selectedIcon: _iconsFor(space.id).$2,
                              label: space.name,
                              selected: space.id == selectedSpaceId,
                              onTap: () => onSelected(space.id),
                              iconSize: SundialNavBar.iconSize,
                              iconOnlySize: SundialNavBar.iconOnlySize,
                              tint: Color(space.colorValue),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

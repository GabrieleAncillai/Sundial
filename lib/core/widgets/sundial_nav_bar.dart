import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_radii.dart';
import '../../theme/app_typography.dart';
import '../../theme/sundial_style.dart';
import '../icons/aero_glyph.dart';
import 'pressable.dart';

typedef SundialNavItem = ({IconData icon, IconData selectedIcon, String label});

/// The shelf material, with the style's opacity applied.
///
/// A translucent shelf lets the blurred page read through the floating bar
/// instead of hiding it. Returns the style's own gradient when it is opaque.
Gradient? navShelfGradient(SundialStyle style) =>
    _scaledGradient(style.chromeGradient, style.navSurfaceOpacity);

/// The shelf sheen follows the material, so a translucent bar does not turn
/// into a white pill once the style's highlight is strong (Aero light).
Gradient? _shelfGloss(SundialStyle style) => _scaledGradient(style.glossGradient, style.navSurfaceOpacity);

Gradient? _scaledGradient(Gradient? gradient, double opacity) {
  if (gradient is! LinearGradient || opacity >= 1) return gradient;
  return LinearGradient(
    begin: gradient.begin,
    end: gradient.end,
    colors: [for (final color in gradient.colors) color.withValues(alpha: color.a * opacity)],
    stops: gradient.stops,
    tileMode: gradient.tileMode,
    transform: gradient.transform,
  );
}

/// The floating bottom navigation from the reference shell. A soft lens slides
/// between destinations. Both styles draw a translucent glass shelf that
/// frosts the page running behind it; Aero adds a specular top highlight, a
/// cyan rim and a glossy selected pill.
class SundialNavBar extends StatelessWidget {
  const SundialNavBar({super.key, required this.items, required this.index, required this.onSelected});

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

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final style = context.style;
    final aero = style.hasChromeGradient;
    final shelf = navShelfGradient(style);
    final gloss = _shelfGloss(style);
    final reduced = style.performanceMode || MediaQuery.disableAnimationsOf(context);
    final shape = SundialShapes.rounded(
      radius: SundialRadii.xl,
      side: BorderSide(color: aero ? style.rim : c.border, width: aero ? 1.4 : 1),
    );

    Widget surface = DecoratedBox(
      decoration: ShapeDecoration(
        shape: shape,
        color: aero ? null : c.navBg.withValues(alpha: c.navBg.a * style.navSurfaceOpacity),
        gradient: aero ? shelf : null,
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final slot = (box.maxWidth - shelfPadding * 2) / items.length;
          final iconOnly = slot < iconOnlySlotWidth;
          return Stack(
            children: [
              if (aero && style.gloss)
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: gloss,
                        borderRadius: BorderRadius.circular(SundialRadii.xl),
                      ),
                    ),
                  ),
                ),
              AnimatedPositioned(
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
              ),
              if (aero)
                Positioned(
                  left: 18,
                  right: 18,
                  bottom: 0,
                  child: IgnorePointer(
                    child: Container(height: 1, color: style.highlight.withValues(alpha: 0.42)),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: shelfPadding),
                child: Row(
                  children: [
                    for (var i = 0; i < items.length; i++)
                      Expanded(
                        child: _NavItem(
                          item: items[i],
                          selected: i == index,
                          onTap: () => onSelected(i),
                          iconOnly: iconOnly,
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

    if (style.navBlur > 0) {
      surface = ClipPath(
        clipper: ShapeBorderClipper(shape: shape),
        child: BackdropFilter(
          // The shelf itself frosts the page running behind it. A strong radius
          // is what makes cards and text read as soft colour instead of noise.
          filter: ui.ImageFilter.blur(sigmaX: style.navBlur, sigmaY: style.navBlur),
          child: surface,
        ),
      );
    }

    final shadows = aero
        ? style.chromeShadows
        : [
            BoxShadow(color: c.shadow, blurRadius: 24, offset: const Offset(0, 10)),
            BoxShadow(color: c.shadow.withValues(alpha: 0.35), blurRadius: 4, offset: const Offset(0, 1)),
          ];

    return SizedBox(
      height: height,
      child: CustomPaint(
        // A shape shadow is painted behind the whole shape, so it would show
        // through a translucent shelf and muddy the frost. Clip it to the
        // outside of the shelf; the floating look survives, the glass stays
        // clean.
        painter: _ShelfShadowPainter(shape: shape, shadows: shadows),
        child: surface,
      ),
    );
  }
}

class _ShelfShadowPainter extends CustomPainter {
  const _ShelfShadowPainter({required this.shape, required this.shadows});

  final ShapeBorder shape;
  final List<BoxShadow> shadows;

  /// Enough room for the widest blur plus its offset; anything past this is
  /// clipped away and invisible anyway.
  static const double _reach = 96;

  @override
  void paint(Canvas canvas, Size size) {
    if (shadows.isEmpty || size.isEmpty) return;
    final rect = Offset.zero & size;
    final path = shape.getOuterPath(rect);
    final outside = Path.combine(PathOperation.difference, Path()..addRect(rect.inflate(_reach)), path);
    canvas.save();
    canvas.clipPath(outside);
    for (final shadow in shadows) {
      final paint = Paint()..color = shadow.color;
      if (shadow.blurRadius > 0) {
        paint.maskFilter = ui.MaskFilter.blur(ui.BlurStyle.normal, shadow.blurRadius * 0.57735 + 0.5);
      }
      canvas.drawPath(path.shift(shadow.offset), paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ShelfShadowPainter oldDelegate) =>
      oldDelegate.shape != shape || oldDelegate.shadows != shadows;
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.item, required this.selected, required this.onTap, required this.iconOnly});

  final SundialNavItem item;
  final bool selected;
  final VoidCallback onTap;
  final bool iconOnly;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    // The shelf is glass, so a muted secondary tint would sit on whatever card
    // happens to scroll behind it. Primary text with a little transparency
    // keeps the row legible without turning the bar opaque again; selection is
    // still carried by the accent colour and the lens.
    final tint = selected ? c.accent : c.text.withValues(alpha: 0.86);
    final pressable = Pressable(
      onTap: onTap,
      semanticButton: true,
      semanticLabel: item.label,
      scale: 0.94,
      child: SizedBox.expand(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AeroGlyph(
              icon: selected ? item.selectedIcon : item.icon,
              size: iconOnly ? SundialNavBar.iconOnlySize : SundialNavBar.iconSize,
              selected: selected,
              color: tint,
            ),
            // A narrow slot keeps the icon and drops the label; the pressable
            // still carries the label for screen readers and a tooltip.
            if (!iconOnly) ...[
              const SizedBox(height: 4),
              // Labels honour accessibility scaling up to a cap, then shrink to
              // the slot rather than truncating a long word such as
              // "Estadísticas" on a six-tab phone bar.
              MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.3,
                child: Padding(
                  // Keep the longest label inside the lens' bottom corners.
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      item.label,
                      maxLines: 1,
                      style: SundialType.label(
                        10.5,
                        color: tint,
                      ).copyWith(fontWeight: selected ? FontWeight.w800 : FontWeight.w700),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
    if (!iconOnly) return pressable;
    return Tooltip(message: item.label, excludeFromSemantics: true, child: pressable);
  }
}

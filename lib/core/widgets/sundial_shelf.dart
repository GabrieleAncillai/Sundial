import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_radii.dart';
import '../../theme/app_typography.dart';
import '../../theme/sundial_style.dart';
import '../icons/aero_glyph.dart';
import 'glass_kit.dart';
import 'pressable.dart';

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

/// The colour the shelf fades to along its bottom edge.
///
/// The Spaces caret is a rotated square tucked behind the shelf, so it has to
/// match whatever the shelf ends on rather than a fixed token.
Color shelfEdgeColor(BuildContext context) {
  final c = context.mc;
  final style = context.style;
  if (style.isLiquid) {
    final spec = style.glass ?? context.glassSpec;
    if (spec.solid) return spec.solidFill;
    return Color.alphaBlend(spec.dim, Color.alphaBlend(spec.wash, c.pageBg));
  }
  final gradient = navShelfGradient(style);
  if (gradient is LinearGradient && gradient.colors.isNotEmpty) return gradient.colors.last;
  return c.navBg.withValues(alpha: c.navBg.a * style.navSurfaceOpacity);
}

/// The floating glass surface shared by the bottom navigation and the
/// second-level Spaces shelf.
///
/// Both bars use this exact widget so the glass gradient, rim, blur, gloss and
/// shadow can never drift apart. Callers supply the slot layout as [child].
class SundialShelf extends StatelessWidget {
  const SundialShelf({super.key, required this.height, required this.child, this.radius = SundialRadii.xl});

  final double height;
  final double radius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final style = context.style;
    if (style.isLiquid) {
      final liquidRadius = radius == SundialRadii.xl ? SundialRadii.xxl : radius;
      return SizedBox(
        height: height,
        child: GlassSurface(
          spec: liquidGlassSpec(context, floating: true),
          radius: liquidRadius,
          blur: 18,
          child: child,
        ),
      );
    }
    final aero = style.hasChromeGradient;
    final shelf = navShelfGradient(style);
    final gloss = _shelfGloss(style);
    final shape = SundialShapes.rounded(
      radius: radius,
      side: BorderSide(color: aero ? style.rim : c.border, width: aero ? 1.4 : 1),
    );

    Widget surface = DecoratedBox(
      decoration: ShapeDecoration(
        shape: shape,
        color: aero ? null : c.navBg.withValues(alpha: c.navBg.a * style.navSurfaceOpacity),
        gradient: aero ? shelf : null,
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (aero && style.gloss)
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(gradient: gloss, borderRadius: BorderRadius.circular(radius)),
              ),
            ),
          child,
          if (aero)
            Positioned(
              left: 18,
              right: 18,
              bottom: 0,
              child: IgnorePointer(
                child: Container(height: 1, color: style.highlight.withValues(alpha: 0.42)),
              ),
            ),
        ],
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

/// One destination inside a shelf: glyph, optional label, optional state dot.
///
/// Shared by the bottom navigation and the Spaces shelf so the two bars read
/// as the same component. [tint] overrides the selected colour for shelves
/// that carry a per-item hue (the three spaces).
class SundialShelfItem extends StatelessWidget {
  const SundialShelfItem({
    super.key,
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.iconOnly = false,
    this.iconSize = 22,
    this.iconOnlySize = 26,
    this.tint,
    this.dotColor,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool iconOnly;
  final double iconSize;
  final double iconOnlySize;
  final Color? tint;
  final Color? dotColor;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final style = context.style;
    // The shelf is glass, so a muted secondary tint would sit on whatever card
    // happens to scroll behind it. Primary text with a little transparency
    // keeps the row legible without turning the bar opaque again; selection is
    // still carried by the accent colour and the lens.
    final base = style.isLiquid
        ? (selected ? c.onAccent : c.text.withValues(alpha: 0.86))
        : (selected ? (tint ?? c.accent) : c.text.withValues(alpha: 0.86));
    final pressable = Pressable(
      onTap: onTap,
      semanticButton: true,
      semanticLabel: label,
      scale: 0.94,
      child: SizedBox.expand(
        child: Stack(
          alignment: Alignment.center,
          children: [
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AeroGlyph(
                  icon: selected ? selectedIcon : icon,
                  size: iconOnly ? iconOnlySize : iconSize,
                  selected: selected,
                  color: base,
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
                          label,
                          maxLines: 1,
                          style: SundialType.label(
                            10.5,
                            color: base,
                          ).copyWith(fontWeight: selected ? FontWeight.w800 : FontWeight.w700),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            // A small dot marks the active space on the Spaces slot. It sits
            // under the content, inside the lens, so it never shifts the icon.
            if (dotColor != null)
              Positioned(
                // Kept clear of both the label and the lens' bottom rim: the
                // bar's slot is only 60 dp tall once the 6 dp lens insets are
                // taken out.
                bottom: iconOnly ? 11 : 9,
                child: Container(
                  key: const ValueKey('shelf-item-dot'),
                  width: 4,
                  height: 4,
                  decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
                ),
              ),
          ],
        ),
      ),
    );
    if (!iconOnly) return pressable;
    return Tooltip(message: label, excludeFromSemantics: true, child: pressable);
  }
}

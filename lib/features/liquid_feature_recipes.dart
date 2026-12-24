import 'package:material_ui/material_ui.dart';

import '../core/glass/glass_spec.dart';
import '../core/glass/glass_surface.dart';

/// Shared Liquid Glass recipes for feature widgets.
///
/// Call these only from a `context.style.isLiquid` branch; Classic and Aero
/// keep their existing pixel recipes untouched.

/// A candy tint over the card/glass wash (~0.16 alpha of [base]).
Color liquidCandyFill(Color base, {double alpha = 0.16}) => base.withValues(alpha: alpha);

/// The 1px tinted edge paired with [liquidCandyFill].
Color liquidCandyEdge(Color base, {double alpha = 0.42}) => base.withValues(alpha: alpha);

/// The translucent wash used for idle pills and chips on Liquid Glass.
///
/// Solid mode (reduce transparency, performance, Lite) falls back to the
/// spec's solid fill so idle pills stay opaque with the rest of the glass.
Color liquidGlassWash(BuildContext context) {
  final spec = context.glassSpec;
  return spec.solid ? spec.solidFill : spec.wash;
}

/// The hairline edge paired with [liquidGlassWash].
Color liquidGlassEdge(BuildContext context) => context.glassSpec.edge;

/// A Liquid Glass panel floating directly over the aurora.
///
/// Mirrors the container it replaces: content padding and margin are the same,
/// and the panel carries the glass wash, reading layer, optics and clip.
class LiquidGlassPanel extends StatelessWidget {
  const LiquidGlassPanel({
    super.key,
    required this.child,
    this.radius = 24,
    this.padding,
    this.margin,
    this.blur = 12,
    this.wash,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double blur;
  final Color? wash;

  @override
  Widget build(BuildContext context) =>
      GlassSurface(radius: radius, padding: padding, margin: margin, blur: blur, wash: wash, child: child);
}

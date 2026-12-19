import 'package:material_ui/material_ui.dart';

import '../core/widgets/glass_kit.dart';

/// Shared Liquid Glass recipes for feature widgets.
///
/// Call these only from a `context.style.isLiquid` branch; Classic and Aero
/// keep their existing pixel recipes untouched.

/// A soft category tint over a content card (~10–12% alpha of [base]).
Color liquidCandyFill(Color base, {double alpha = 0.12}) => base.withValues(alpha: alpha);

/// The hairline edge paired with [liquidCandyFill].
Color liquidCandyEdge(Color base, {double alpha = 0.32}) => base.withValues(alpha: alpha);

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

/// A Liquid Glass content panel: the soft card stock with optional tint,
/// padding and margin. Content sits on cards; chrome floats as glass.
class LiquidGlassPanel extends StatelessWidget {
  const LiquidGlassPanel({
    super.key,
    required this.child,
    this.radius = 22,
    this.padding,
    this.margin,
    this.blur = 12,
    this.wash,
    this.opaque = false,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;

  /// Kept for call-site compatibility (cards no longer run a backdrop pass).
  final double blur;

  /// Optional category tint mixed into the card stock.
  final Color? wash;

  /// Almost opaque stock for a sheet that covers other content.
  final bool opaque;

  @override
  Widget build(BuildContext context) =>
      LiquidCard(radius: radius, padding: padding, margin: margin, tint: wash, opaque: opaque, child: child);
}

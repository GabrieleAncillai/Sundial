import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_radii.dart';
import '../../theme/sundial_style.dart';
import '../glass/glass_motion.dart';
import '../glass/glass_spec.dart';
import '../glass/glass_surface.dart';

export '../glass/glass_motion.dart';
export '../glass/glass_spec.dart';
export '../glass/glass_surface.dart';

/// Resolves the Liquid Glass spec for a kit component.
///
/// Outside Liquid Glass it returns the theme fallback (`context.glassSpec`) so
/// callers can branch on `context.style.isLiquid` without importing the glass
/// layer directly. `floating: true` adds the drop shadow for bars, shelves,
/// sheets, menus and round buttons; `menu: true` turns on the heavier frost,
/// slight lift and removes the reading dim.
SundialGlassSpec liquidGlassSpec(BuildContext context, {bool floating = false, bool menu = false}) {
  final style = context.style;
  final base = style.glass;
  if (base == null) return context.glassSpec;
  if (!floating && !menu) return base;
  return SundialGlassSpec.resolve(
    style.glassPreset,
    style.brightness,
    performanceMode: style.performanceMode,
    reduceTransparency: style.reduceTransparency,
    floating: floating,
    menu: menu,
  );
}

/// A wash tinted relative to the card wash: darker over light glass, lighter
/// over dark glass, because the tint comes from the ink token. In solid mode
/// the result stays opaque so performance/reduce-transparency never regresses
/// into a translucent fill.
Color liquidTintedWash(SundialGlassSpec spec, Color tint, {double alpha = 0.05}) {
  final overlay = tint.withValues(alpha: alpha);
  if (spec.solid) return Color.alphaBlend(overlay, spec.solidFill);
  return Color.alphaBlend(overlay, spec.wash);
}

/// A candy accent pill used for selection lenses and illuminated controls.
///
/// The surface is the accent gradient (`style.selectedGradient`), with the
/// style's gloss over it and an accent glow unless motion/performance is off.
class GlassCandyPill extends StatelessWidget {
  const GlassCandyPill({super.key, this.radius = SundialRadii.lg, this.child});

  final double radius;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final style = context.style;
    final reduced = style.performanceMode || MediaQuery.disableAnimationsOf(context);
    final shape = BorderRadius.circular(radius);
    final gradient = style.selectedGradient ?? LinearGradient(colors: <Color>[c.accent, c.accent]);
    return Container(
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: shape,
        border: Border.all(color: style.highlight.withValues(alpha: 0.50)),
        boxShadow: reduced
            ? null
            : <BoxShadow>[
                BoxShadow(
                  color: c.accent.withValues(alpha: 0.22),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      foregroundDecoration: style.gloss && style.glossGradient != null
          ? BoxDecoration(borderRadius: shape, gradient: style.glossGradient)
          : null,
      child: child,
    );
  }
}

/// An inset glass well for inputs: a real [GlassSurface] with the backdrop
/// blur, a wash tinted against the card wash and the bevel optics, plus an
/// accent rim while focused.
class GlassWell extends StatelessWidget {
  const GlassWell({
    super.key,
    required this.child,
    this.radius = 16,
    this.focused = false,
    this.blur = 10,
    this.padding,
    this.margin,
    this.washTint,
    this.washAlpha = 0.05,
  });

  final Widget child;
  final double radius;
  final bool focused;
  final double blur;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Color? washTint;
  final double washAlpha;

  @override
  Widget build(BuildContext context) {
    final spec = liquidGlassSpec(context);
    final c = context.mc;
    final wash = liquidTintedWash(spec, washTint ?? c.text, alpha: washAlpha);
    final well = GlassSurface(
      spec: spec,
      radius: radius,
      blur: blur,
      wash: wash,
      dim: Colors.transparent,
      padding: padding,
      margin: margin,
      child: child,
    );
    return DecoratedBox(
      key: const ValueKey('glass-well-rim'),
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: focused ? c.accent : Colors.transparent, width: 1.6),
      ),
      child: well,
    );
  }
}

/// Animates a scalar with the Liquid snappy spring.
///
/// Used for sliding lenses, segmented thumbs and switch thumbs so the motion
/// vocabulary lives in one place. Honours [reduced] (performance mode) and the
/// platform's reduce-motion setting by jumping straight to the new value.
class GlassSpringValue extends StatefulWidget {
  const GlassSpringValue({
    super.key,
    required this.value,
    required this.builder,
    this.reduced = false,
    this.spring = GlassMotion.snappy,
  });

  final double value;
  final bool reduced;
  final SpringDescription spring;
  final Widget Function(BuildContext context, double value, Widget? child) builder;

  @override
  State<GlassSpringValue> createState() => _GlassSpringValueState();
}

class _GlassSpringValueState extends State<GlassSpringValue> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController.unbounded(
    vsync: this,
    value: widget.value,
  );

  bool get _reduced => widget.reduced || MediaQuery.disableAnimationsOf(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_reduced && _controller.value != widget.value) {
      _controller.value = widget.value;
    }
  }

  @override
  void didUpdateWidget(covariant GlassSpringValue oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value == oldWidget.value) return;
    if (_reduced) {
      _controller.value = widget.value;
      return;
    }
    final simulation = SpringSimulation(widget.spring, _controller.value, widget.value, _controller.velocity);
    _controller.animateWith(simulation);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) => widget.builder(context, _controller.value, child),
    );
  }
}

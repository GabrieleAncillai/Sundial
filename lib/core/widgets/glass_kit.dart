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
/// layer directly. `floating: true` adds the soft ambient shadow for bars,
/// shelves, sheets and round buttons; `menu: true` switches to the heavy frost
/// wash and a slight lift for menus, sheets and dialogs.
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

/// A wash tinted relative to the card wash: a tint of [tint] mixed over the
/// glass (or the solid fill when transparency is reduced), so a selected chip
/// or field stays legible. In solid mode the result stays opaque.
Color liquidTintedWash(SundialGlassSpec spec, Color tint, {double alpha = 0.08}) {
  final overlay = tint.withValues(alpha: alpha);
  if (spec.solid) return Color.alphaBlend(overlay, spec.solidFill);
  return Color.alphaBlend(overlay, spec.surfaceWash);
}

/// The content card on Liquid Glass: a real glass surface like chrome —
/// backdrop blur + lens refraction, a wash tinted with the optional [tint]
/// (space/category colour), the reading dim and the specular rim — so cards
/// read as translucent glass over the aurora. Two variants paint flat stock
/// without a backdrop pass: [opaque] (a panel that covers content, such as the
/// Plan month sheet folded over the timeline) and [fill] (a solid hero card).
class LiquidCard extends StatelessWidget {
  const LiquidCard({
    super.key,
    required this.child,
    this.radius = SundialRadii.lg,
    this.padding,
    this.margin,
    this.tint,
    this.borderColor,
    this.clip = false,
    this.opaque = false,
    this.fill,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;

  /// Category/space colour mixed into the card tint.
  final Color? tint;

  /// Overrides the hairline colour.
  final Color? borderColor;

  final bool clip;

  /// Draws opaque card stock (for a panel that covers other content, such as
  /// the Plan month sheet folded over the timeline).
  final bool opaque;

  /// An explicit solid colour (a hero card, a soft info panel): painted flat
  /// with the same sheen and hairline as the other cards.
  final Color? fill;

  @override
  Widget build(BuildContext context) {
    final spec = context.style.glass ?? context.glassSpec;
    if (!opaque && fill == null) {
      Color wash;
      if (spec.solid) {
        wash = tint == null ? spec.solidFill : liquidTintedWash(spec, tint!, alpha: 0.10);
      } else {
        wash = spec.surfaceWash;
        if (tint != null) {
          final strength = spec.isDark ? 0.10 : 0.06;
          wash = Color.alphaBlend(tint!.withValues(alpha: strength), wash);
        }
      }
      return GlassSurface(
        spec: spec,
        radius: radius,
        margin: margin,
        padding: padding,
        blur: 8,
        wash: wash,
        borderColor: borderColor,
        // No drop shadow on inline glass: the backdrop pass samples what is
        // painted behind the pane, so the card's own shadow would be visible
        // through the glass as a dark smudge along the bottom edge. The rim
        // optics carry the separation instead (as in Artefact).
        child: child,
      );
    }
    final shape = BorderRadius.circular(radius);
    var colors = fill != null
        ? <Color>[fill!, Color.lerp(fill!, Colors.black, 0.04)!]
        : (spec.isDark
              ? const <Color>[Color(0xFF191A38), Color(0xFF141531)]
              : const <Color>[Color(0xFFF7FAFF), Color(0xFFECF2FC)]);
    Color edge = fill != null || opaque
        ? (spec.isDark ? const Color(0x33FFFFFF) : const Color(0xCCFFFFFF))
        : spec.cardEdge;
    if (tint != null) {
      final strength = spec.solid ? 0.10 : (spec.isDark ? 0.14 : 0.08);
      final base = colors;
      colors = <Color>[
        for (var i = 0; i < base.length; i++)
          Color.alphaBlend(tint!.withValues(alpha: strength * (i == 0 ? 1.0 : 0.78)), base[i]),
      ];
      edge = borderColor ?? spec.cardEdge;
    } else if (borderColor != null) {
      edge = borderColor!;
    }
    final body = Container(
      margin: margin,
      padding: padding,
      clipBehavior: clip ? Clip.antiAlias : Clip.none,
      decoration: BoxDecoration(
        borderRadius: shape,
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors),
        border: Border.all(color: edge, width: 1),
      ),
      foregroundDecoration: spec.cardSheen.a <= 0
          ? null
          : BoxDecoration(
              borderRadius: shape,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[spec.cardSheen, spec.cardSheen.withValues(alpha: 0)],
                stops: const <double>[0.0, 0.46],
              ),
            ),
      child: child,
    );
    return body;
  }
}

/// A candy accent pill used for selection lenses and filled controls.
///
/// The surface is the accent gradient (`style.selectedGradient`), flat and
/// crisp: no drop glow, no glass gloss. It reads as the one saturated object
/// on a calm screen.
class GlassCandyPill extends StatelessWidget {
  const GlassCandyPill({super.key, this.radius = SundialRadii.lg, this.tint, this.child});

  final double radius;

  /// Optional candy colour (the Spaces shelf tints its lens with the space's
  /// own palette colour). Defaults to the global accent gradient.
  final Color? tint;

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final style = context.style;
    final shape = BorderRadius.circular(radius);
    final base = tint ?? c.accent;
    final gradient = tint == null
        ? (style.selectedGradient ?? LinearGradient(colors: <Color>[base, base]))
        : LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              Color.lerp(base, Colors.white, style.brightness == Brightness.dark ? 0.14 : 0.10)!,
              base,
            ],
          );
    return Container(
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: shape,
        border: Border.all(color: style.highlight.withValues(alpha: 0.34)),
      ),
      child: child,
    );
  }
}

/// An inset glass well for inputs: a real [GlassSurface] with the backdrop
/// blur, a light wash tinted against the card, the thin rim, and an accent
/// outline while focused.
class GlassWell extends StatelessWidget {
  const GlassWell({
    super.key,
    required this.child,
    this.radius = 16,
    this.focused = false,
    this.blur = 8,
    this.padding,
    this.margin,
    this.washTint,
    this.washAlpha = 0.06,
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
    final wash = liquidTintedWash(spec, washTint ?? c.surface, alpha: washAlpha);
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

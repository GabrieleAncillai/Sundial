import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'glass_programs.dart';
import 'glass_spec.dart';

/// The liquid glass material.
///
/// Paints, bottom to top:
///
/// 1. optional drop shadow (floating chrome only);
/// 2. a backdrop pass: blur + saturation/brightness of everything behind;
/// 3. the wash, then the reading layer that keeps text legible;
/// 4. the child;
/// 5. the optics: specular rim, inner bevel and prismatic corner fringe.
///
/// With `spec.solid` (reduce transparency, performance mode, the Lite preset)
/// it degrades to a flat fill and the hairline edge: no filter, no optics.
class GlassSurface extends StatefulWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.spec,
    this.radius,
    this.borderRadius,
    this.padding,
    this.margin,
    this.blur = 12,
    this.wash,
    this.dim,
    this.shadows,
    this.optics = true,
    this.grouped = false,
  });

  final Widget child;

  /// Resolved spec; defaults to the theme's (`context.glassSpec`).
  final SundialGlassSpec? spec;

  /// Corner radius; overrides the spec's radius when given.
  final double? radius;
  final BorderRadius? borderRadius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;

  /// Blur the surface asks for, before the preset's multiplier.
  final double blur;

  /// Overrides the spec's wash (the child sits on top either way).
  final Color? wash;

  /// Overrides the reading layer.
  final Color? dim;

  /// Overrides the spec's shadows.
  final List<BoxShadow>? shadows;

  /// Paint the rim/bevel/prism optics.
  final bool optics;

  /// Join the nearest `BackdropGroup`'s shared capture. Only for surfaces
  /// that do not overlap each other.
  final bool grouped;

  @override
  State<GlassSurface> createState() => _GlassSurfaceState();
}

class _GlassSurfaceState extends State<GlassSurface> {
  ui.FragmentShader? _shader;

  @override
  void initState() {
    super.initState();
    _shader = GlassPrograms.optics.value;
    GlassPrograms.optics.addListener(_onProgram);
  }

  void _onProgram() {
    if (!mounted) return;
    if (identical(GlassPrograms.optics.value, _shader)) return;
    setState(() => _shader = GlassPrograms.optics.value);
  }

  @override
  void dispose() {
    GlassPrograms.optics.removeListener(_onProgram);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final spec = widget.spec ?? context.glassSpec;
    final radius = widget.radius ?? spec.radius;
    final borderRadius = widget.borderRadius ?? BorderRadius.circular(radius);
    final shadows = widget.shadows ?? spec.shadow;

    final padded = widget.padding == null
        ? widget.child
        : Padding(padding: widget.padding!, child: widget.child);

    Widget body;
    if (spec.solid) {
      body = DecoratedBox(
        decoration: BoxDecoration(
          color: widget.wash ?? spec.solidFill,
          borderRadius: borderRadius,
          border: Border.all(color: spec.edge, width: 0.8),
        ),
        child: padded,
      );
    } else {
      final filtered = Stack(
        children: <Widget>[
          Positioned.fill(child: ColoredBox(color: widget.wash ?? spec.wash)),
          if ((widget.dim ?? spec.dim).a > 0)
            Positioned.fill(child: ColoredBox(color: widget.dim ?? spec.dim)),
          padded,
          if (widget.optics)
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: CustomPaint(painter: GlassOpticsPainter(spec: spec, radius: radius, shader: _shader)),
                ),
              ),
            ),
        ],
      );
      final filter = spec.backdropFilter(widget.blur);
      body = ClipRRect(
        borderRadius: borderRadius,
        child: widget.grouped
            ? BackdropFilter.grouped(filter: filter, child: filtered)
            : BackdropFilter(filter: filter, child: filtered),
      );
    }

    if (widget.margin != null) body = Padding(padding: widget.margin!, child: body);

    if (shadows.isEmpty) return body;
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: borderRadius, boxShadow: shadows),
      child: body,
    );
  }
}

/// Paints the glass optics for a rounded rectangle: a specular rim lit from the
/// top-left, a bevel on the shadow side of the edge and a prismatic fringe in
/// the corners.
///
/// Uses `assets/shaders/glass_optics.frag` when a compiled shader is available
/// and a gradient approximation otherwise (widget tests, first frame).
class GlassOpticsPainter extends CustomPainter {
  GlassOpticsPainter({required this.spec, required this.radius, this.shader});

  final SundialGlassSpec spec;
  final double radius;
  final ui.FragmentShader? shader;

  /// Width of the rim band in logical pixels.
  static const double rimStroke = 1.6;

  /// Depth of the inner bevel band in logical pixels.
  static const double bevelWidth = 12;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final shader = this.shader;
    if (shader == null) {
      _paintFallback(canvas, size);
      return;
    }
    final rim = spec.rim;
    final dark = spec.brightness == Brightness.dark;
    shader
      ..getUniformVec2('uSize').set(size.width, size.height)
      ..getUniformFloat('uRadius').set(radius)
      ..getUniformFloat('uAngle').set(spec.tokens.glassRimAngle)
      ..getUniformFloat('uFalloff').set(spec.tokens.rimFalloff)
      ..getUniformFloat('uStroke').set(rimStroke)
      ..getUniformFloat('uBevelWidth').set(bevelWidth)
      ..getUniformFloat('uRim').set(dark ? 1.0 : 0.92)
      ..getUniformFloat('uBevel').set(dark ? 0.46 : 0.30)
      ..getUniformFloat('uPrism').set(spec.prism)
      ..getUniformVec4('uRimColor').set(rim.r, rim.g, rim.b, rim.a)
      ..getUniformVec4('uBevelColor').set(spec.bevel.r, spec.bevel.g, spec.bevel.b, 1.0)
      ..getUniformVec4('uPrismA').set(spec.prismA.r, spec.prismA.g, spec.prismA.b, 1.0)
      ..getUniformVec4('uPrismB').set(spec.prismB.r, spec.prismB.g, spec.prismB.b, 1.0);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = shader
        ..isAntiAlias = true,
    );
  }

  void _paintFallback(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    final light = spec.rim;
    final angle = spec.tokens.glassRimAngle;
    final begin = Alignment(-0.9 * 1.0, -0.9);
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = rimStroke
      ..isAntiAlias = true
      ..shader = LinearGradient(
        begin: begin,
        end: -begin,
        colors: <Color>[light, light.withValues(alpha: light.a * 0.28), light.withValues(alpha: light.a * 0.08)],
        stops: const <double>[0.0, 0.45, 1.0],
        transform: GradientRotation(angle - 0.785398),
      ).createShader(rect);
    canvas.drawRRect(rrect.deflate(rimStroke / 2), rimPaint);

    final bevel = spec.bevel;
    final bevelPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = bevelWidth
      ..isAntiAlias = true
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5)
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[bevel.withValues(alpha: 0), bevel, bevel],
        stops: const <double>[0.25, 0.85, 1.0],
      ).createShader(rect);
    canvas.drawRRect(rrect.deflate(bevelWidth / 2), bevelPaint);
  }

  @override
  bool shouldRepaint(covariant GlassOpticsPainter oldDelegate) =>
      oldDelegate.spec != spec || oldDelegate.radius != radius || !identical(oldDelegate.shader, shader);
}

import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'glass_programs.dart';
import 'glass_spec.dart';

/// The liquid glass material.
///
/// Paints, bottom to top:
///
/// 1. optional soft ambient shadow (floating chrome only);
/// 2. a backdrop pass: blur + saturation/brightness of everything behind;
/// 3. the wash (a subtle vertical gradient), then a reading layer if a caller
///    asked for one;
/// 4. the child;
/// 5. the optics: a directional specular rim, a soft top sheen and, for the
///    Crystal preset, a prismatic corner fringe.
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

  /// Paint the rim/sheen optics.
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
      final wash = widget.wash ?? spec.surfaceWash;
      final dim = widget.dim ?? spec.dim;
      final top = wash.withValues(alpha: (wash.a * 1.10).clamp(0.0, 1.0));
      final bottom = wash.withValues(alpha: (wash.a * 0.86).clamp(0.0, 1.0));
      final filtered = Stack(
        children: <Widget>[
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: borderRadius,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[top, bottom],
                ),
              ),
            ),
          ),
          if (dim.a > 0) Positioned.fill(child: ColoredBox(color: dim)),
          padded,
          if (widget.optics)
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: GlassOpticsPainter(spec: spec, radius: radius, shader: _shader),
                  ),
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

/// Paints the glass optics for a rounded rectangle: a crisp specular rim lit
/// from the top-left, a soft sheen across the top edge and, for the Crystal
/// preset, a faint prismatic fringe in the corners.
///
/// Uses `assets/shaders/glass_optics.frag` when a compiled shader is available
/// and a gradient approximation otherwise (widget tests, first frame).
class GlassOpticsPainter extends CustomPainter {
  GlassOpticsPainter({required this.spec, required this.radius, this.shader});

  final SundialGlassSpec spec;
  final double radius;
  final ui.FragmentShader? shader;

  /// Width of the rim band in logical pixels.
  static const double rimStroke = 1.2;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final shader = this.shader;
    if (shader == null) {
      _paintFallback(canvas, size);
      return;
    }
    final rim = spec.rim;
    final soft = spec.rimSoft;
    final prismA = spec.prismA;
    final prismB = spec.prismB;
    shader
      ..getUniformVec2('uSize').set(size.width, size.height)
      ..getUniformFloat('uRadius').set(radius)
      ..getUniformFloat('uStroke').set(rimStroke)
      ..getUniformFloat('uPrism').set(spec.prism)
      ..getUniformVec4('uRim').set(rim.r, rim.g, rim.b, rim.a)
      ..getUniformVec4('uRimSoft').set(soft.r, soft.g, soft.b, soft.a)
      ..getUniformVec4('uPrismA').set(prismA.r, prismA.g, prismA.b, prismA.a)
      ..getUniformVec4('uPrismB').set(prismB.r, prismB.g, prismB.b, prismB.a);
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
    final rim = spec.rim;
    final soft = spec.rimSoft;

    // Soft sheen falling from the top edge.
    final sheenAlpha = rim.a * 0.30;
    if (sheenAlpha > 0.002) {
      canvas.save();
      canvas.clipRRect(rrect);
      final sheenRect = Rect.fromLTWH(0, 0, size.width, size.height * 0.42);
      canvas.drawRect(
        sheenRect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              rim.withValues(alpha: sheenAlpha),
              rim.withValues(alpha: 0),
            ],
          ).createShader(sheenRect),
      );
      canvas.restore();
    }

    // Directional hairline rim: bright at the top-left, transparent at the
    // shadow side.
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = rimStroke
      ..isAntiAlias = true
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[rim, soft],
        stops: const <double>[0.0, 1.0],
      ).createShader(rect);
    final inset = rimStroke / 2;
    canvas.drawRRect(rrect.deflate(inset), rimPaint);

    // Crystal's prismatic corner fringe.
    if (spec.prism > 0) {
      final prismPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = rimStroke
        ..isAntiAlias = true
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            spec.prismA.withValues(alpha: spec.prismA.a * 0.8),
            Colors.transparent,
            spec.prismB.withValues(alpha: spec.prismB.a * 0.8),
          ],
          stops: const <double>[0.0, 0.5, 1.0],
        ).createShader(rect);
      canvas.drawRRect(rrect.deflate(inset), prismPaint);
    }
  }

  @override
  bool shouldRepaint(covariant GlassOpticsPainter oldDelegate) =>
      oldDelegate.spec != spec || oldDelegate.radius != radius || !identical(oldDelegate.shader, shader);
}

import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import 'glass_programs.dart';
import 'glass_spec.dart';

/// The liquid glass material.
///
/// Paints, bottom to top:
///
/// 1. optional soft ambient shadow (floating chrome only);
/// 2. a backdrop pass inside the rounded shape: `BackdropFilter` with
///    vibrancy/brightness + Gaussian blur, and — when Impeller's shader image
///    filter is available — the lens refraction shader on top, which bends the
///    blurred backdrop near the outline like thick glass;
/// 3. the wash (a subtle vertical gradient) and the reading dim;
/// 4. the child, vertically centred in the surface;
/// 5. the optics: a directional specular rim with an inner glow and top sheen,
///    drawn in `BlendMode.plus` (Crystal adds a faint prismatic corner tint).
///
/// With `spec.solid` (reduce transparency, performance mode) it degrades to a
/// flat fill and the hairline edge: no filter, no optics. Lite glass
/// (`spec.unfiltered`) paints the wash and optics over the scene without a
/// backdrop pass.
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
    this.borderColor,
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

  /// Paint the specular rim/sheen optics.
  final bool optics;

  /// Join the nearest `BackdropGroup`'s shared capture. Only for surfaces
  /// that do not overlap each other.
  final bool grouped;

  /// Optional hairline drawn over the whole surface (e.g. an urgent task card).
  final Color? borderColor;

  @override
  State<GlassSurface> createState() => _GlassSurfaceState();
}

class _GlassSurfaceState extends State<GlassSurface> {
  ui.FragmentProgram? _opticsProgram;
  ui.FragmentProgram? _lensProgram;
  ui.FragmentShader? _opticsShader;
  ui.FragmentShader? _lensShader;
  String _lensKey = '';

  @override
  void initState() {
    super.initState();
    _opticsProgram = GlassPrograms.opticsProgram.value;
    _lensProgram = GlassPrograms.lensProgram.value;
    _opticsShader = _opticsProgram?.fragmentShader();
    GlassPrograms.opticsProgram.addListener(_onPrograms);
    GlassPrograms.lensProgram.addListener(_onPrograms);
  }

  void _onPrograms() {
    if (!mounted) return;
    final optics = GlassPrograms.opticsProgram.value;
    final lens = GlassPrograms.lensProgram.value;
    if (identical(optics, _opticsProgram) && identical(lens, _lensProgram)) return;
    setState(() {
      if (!identical(optics, _opticsProgram)) {
        _opticsProgram = optics;
        _opticsShader?.dispose();
        _opticsShader = optics?.fragmentShader();
      }
      if (!identical(lens, _lensProgram)) {
        _lensProgram = lens;
        _lensShader?.dispose();
        _lensShader = null;
        _lensKey = '';
      }
    });
  }

  @override
  void dispose() {
    GlassPrograms.opticsProgram.removeListener(_onPrograms);
    GlassPrograms.lensProgram.removeListener(_onPrograms);
    _opticsShader?.dispose();
    _lensShader?.dispose();
    super.dispose();
  }

  /// Returns a lens shader whose uniforms match the current surface, creating
  /// it when the preset, radius or device pixel ratio changed.
  ui.FragmentShader? _resolveLensShader(SundialGlassSpec spec, double radius, double dpr) {
    final program = _lensProgram;
    if (program == null) return null;
    final key =
        '${identityHashCode(program)}|$radius|$dpr|${spec.lensHeight}|${spec.lensAmount}|'
        '${spec.depthEffect}|${spec.chromaticAberration}';
    if (_lensShader != null && _lensKey == key) return _lensShader;
    _lensShader?.dispose();
    final shader = program.fragmentShader();
    // The first vec2 (uSize) and the sampler are filled by the engine.
    // Declared order after it: uRect (2,3), uRectSize (4,5), uRadius (6),
    // uBand (7), uAmount (8), uDepth (9), uDispersion (10). The rect is filled
    // in from the render object at paint time (_LensRectScope).
    shader
      ..setFloat(2, 0)
      ..setFloat(3, 0)
      ..setFloat(4, 0)
      ..setFloat(5, 0)
      ..setFloat(6, radius * dpr)
      ..setFloat(7, spec.lensHeight * dpr)
      ..setFloat(8, spec.lensAmount * dpr)
      ..setFloat(9, spec.depthEffect ? 1 : 0)
      ..setFloat(10, spec.chromaticAberration);
    _lensShader = shader;
    _lensKey = key;
    return shader;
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
          border: Border.all(color: widget.borderColor ?? spec.edge, width: 0.8),
        ),
        child: padded,
      );
    } else {
      final wash = widget.wash ?? spec.surfaceWash;
      final dim = widget.dim ?? spec.dim;
      final top = wash.withValues(alpha: (wash.a * 1.10).clamp(0.0, 1.0));
      final bottom = wash.withValues(alpha: (wash.a * 0.86).clamp(0.0, 1.0));
      final filtered = Stack(
        // Centre the child when the surface is given a fixed height larger than
        // its content (the mobile header pill is the case that matters).
        alignment: Alignment.center,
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
                    painter: GlassOpticsPainter(spec: spec, radius: radius, shader: _opticsShader),
                  ),
                ),
              ),
            ),
          if (widget.borderColor != null)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: borderRadius,
                    border: Border.all(color: widget.borderColor!, width: 1.2),
                  ),
                ),
              ),
            ),
        ],
      );

      Widget shaped;
      if (spec.unfiltered) {
        shaped = ClipRRect(borderRadius: borderRadius, child: filtered);
      } else {
        final dpr = MediaQuery.devicePixelRatioOf(context);
        final lensShader = spec.hasLens && ui.ImageFilter.isShaderFilterSupported
            ? _resolveLensShader(spec, radius, dpr)
            : null;
        ui.ImageFilter filter = spec.backdropFilter(widget.blur);
        if (lensShader != null) {
          // The engine drops a FragmentShader filter when it is the outer
          // half of a composed filter, so the lens sits inside the blur pass
          // (compose(outer: blur, inner: shader)). The scope writes the
          // surface rect into the lens shader's uniforms right before the
          // layer paints.
          filter = ui.ImageFilter.compose(
            outer: filter,
            inner: ui.ImageFilter.shader(lensShader, filterQuality: ui.FilterQuality.low),
          );
        }
        Widget backdrop = widget.grouped
            ? BackdropFilter.grouped(filter: filter, child: filtered)
            : BackdropFilter(filter: filter, child: filtered);
        if (lensShader != null) {
          backdrop = _LensUniformScope(shader: lensShader, dpr: dpr, child: backdrop);
        }
        shaped = ClipRRect(borderRadius: borderRadius, child: backdrop);
      }
      body = shaped;
    }

    if (widget.margin != null) body = Padding(padding: widget.margin!, child: body);

    if (shadows.isEmpty) return body;
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: borderRadius, boxShadow: shadows),
      child: body,
    );
  }
}

/// Writes the surface's rectangle into the lens shader's `uRect` /
/// `uRectSize` uniforms at paint time (the engine gives image-filter shaders
/// the whole backdrop texture and global fragment coordinates, so the bevel
/// cannot be derived from the texture size).
class _LensUniformScope extends SingleChildRenderObjectWidget {
  const _LensUniformScope({required this.shader, required this.dpr, super.child});

  final ui.FragmentShader shader;
  final double dpr;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderLensUniformScope(shader, dpr);

  @override
  void updateRenderObject(BuildContext context, covariant _RenderLensUniformScope renderObject) {
    renderObject
      ..shader = shader
      ..dpr = dpr;
  }
}

class _RenderLensUniformScope extends RenderProxyBox {
  _RenderLensUniformScope(this._shader, this._dpr);

  ui.FragmentShader _shader;
  double _dpr;

  set shader(ui.FragmentShader value) {
    if (identical(value, _shader)) return;
    _shader = value;
    markNeedsPaint();
  }

  set dpr(double value) {
    if (value == _dpr) return;
    _dpr = value;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (hasSize) {
      final origin = localToGlobal(Offset.zero);
      _shader
        ..setFloat(2, origin.dx * _dpr)
        ..setFloat(3, origin.dy * _dpr)
        ..setFloat(4, size.width * _dpr)
        ..setFloat(5, size.height * _dpr);
    }
    super.paint(context, offset);
  }
}

/// Paints the glass optics for a rounded rectangle over the child: a
/// directional specular rim (bright crescents where the rounded-rect SDF normal
/// faces the light, as in Artefact's Highlight shader), an inner glow and a
/// faint top sheen, added with [BlendMode.plus].
///
/// Uses `assets/shaders/glass_optics.frag` when a compiled shader is available
/// and a gradient approximation otherwise (widget tests, first frame).
class GlassOpticsPainter extends CustomPainter {
  GlassOpticsPainter({required this.spec, required this.radius, this.shader});

  final SundialGlassSpec spec;
  final double radius;
  final ui.FragmentShader? shader;

  /// Width of the crisp rim in logical pixels.
  static const double rimStroke = 1.5;

  /// Strength of the short glow falling inward from the lit rim.
  static const double glow = 0.35;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final shader = this.shader;
    if (shader == null) {
      _paintFallback(canvas, size);
      return;
    }
    final rim = spec.rim;
    final prismA = spec.prismA;
    final prismB = spec.prismB;
    shader
      ..getUniformVec2('uSize').set(size.width, size.height)
      ..getUniformFloat('uRadius').set(radius)
      ..getUniformFloat('uStroke').set(rimStroke)
      ..getUniformFloat('uAngle').set(spec.rimAngle)
      ..getUniformFloat('uFalloff').set(spec.rimFalloff)
      ..getUniformFloat('uGlow').set(glow)
      ..getUniformFloat('uPrism').set(spec.prism)
      ..getUniformVec4('uColor').set(rim.r, rim.g, rim.b, rim.a)
      ..getUniformVec4('uPrismA').set(prismA.r, prismA.g, prismA.b, 1)
      ..getUniformVec4('uPrismB').set(prismB.r, prismB.g, prismB.b, 1);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = shader
        ..blendMode = BlendMode.plus
        ..isAntiAlias = true,
    );
  }

  void _paintFallback(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    final rim = spec.rim;
    final soft = spec.rimSoft;

    // Soft sheen falling from the top edge.
    final sheenAlpha = rim.a * 0.14;
    if (sheenAlpha > 0.002) {
      canvas.save();
      canvas.clipRRect(rrect);
      final sheenRect = Rect.fromLTWH(0, 0, size.width, size.height * 0.42);
      canvas.drawRect(
        sheenRect,
        Paint()
          ..blendMode = BlendMode.plus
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

    // Directional specular rim: bright at the top-left and bottom-right corners
    // (where the rounded-rect normal faces the 45° light), a soft hairline on
    // the other two.
    final inset = rimStroke / 2;
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = rimStroke
      ..blendMode = BlendMode.plus
      ..isAntiAlias = true
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[
          rim,
          Color.lerp(rim, soft, 0.55)!,
          rim.withValues(alpha: rim.a * 0.82),
          Color.lerp(rim, soft, 0.55)!,
          rim,
        ],
        stops: const <double>[0.0, 0.28, 0.5, 0.72, 1.0],
      ).createShader(rect);
    canvas.drawRRect(rrect.deflate(inset), rimPaint);

    // Soft inner glow following the rim.
    final glowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = rimStroke * 4
      ..blendMode = BlendMode.plus
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4)
      ..color = rim.withValues(alpha: rim.a * 0.20);
    canvas.drawRRect(rrect.deflate(rimStroke * 3), glowPaint);

    // Crystal's prismatic corner tint.
    if (spec.prism > 0) {
      final prismPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = rimStroke
        ..blendMode = BlendMode.plus
        ..isAntiAlias = true
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            spec.prismA.withValues(alpha: spec.prismA.a * spec.prism),
            Colors.transparent,
            spec.prismB.withValues(alpha: spec.prismB.a * spec.prism),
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

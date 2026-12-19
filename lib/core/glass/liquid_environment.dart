import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../theme/liquid_colors.dart';

/// The Liquid Glass environment: a liquid-light wallpaper with soft fog pools
/// and five organic loops of neon (or pastel, in daylight) whose glowing bands
/// cross the screen. This is what gives the glass surfaces something to bend:
/// without colour structure behind the pane a lens has nothing to refract.
///
/// One custom paint layer in a `RepaintBoundary`. The composition is static —
/// the glass needs a stable field to refract and a phone should not repaint a
/// full-screen blurred wallpaper every frame. [animate] is kept for call-site
/// compatibility and ignored.
class LiquidEnvironment extends StatelessWidget {
  const LiquidEnvironment({super.key, required this.tokens, this.animate = false});

  final LiquidTokens tokens;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        painter: _LiquidWallpaperPainter(tokens: tokens),
        size: Size.infinite,
      ),
    );
  }
}

class _LoopSpec {
  const _LoopSpec({
    required this.cx,
    required this.cy,
    required this.rx,
    required this.ry,
    required this.width,
    required this.seed,
    required this.colors,
    required this.speed,
  });

  final double cx;
  final double cy;
  final double rx;
  final double ry;
  final double width;
  final double seed;

  /// Indices into `tokens.blobs` (azure, violet, magenta, blue, light).
  final List<int> colors;
  final double speed;
}

class _LiquidWallpaperPainter extends CustomPainter {
  _LiquidWallpaperPainter({required this.tokens});

  final LiquidTokens tokens;
  static const double phase = 0;

  bool get _dark => tokens.brightness == Brightness.dark;

  /// The five liquid loops: upper-left, top-right (cropped), the small bean,
  /// the large lower-right loop and the lower-left loop running off the edge.
  /// They are placed so their glowing bands cross the header, the content
  /// cards and the dock rather than sitting in the empty gaps.
  static const List<_LoopSpec> _darkLoops = <_LoopSpec>[
    _LoopSpec(
      cx: 0.0,
      cy: 0.36,
      rx: 0.21,
      ry: 0.165,
      width: 0.055,
      seed: 0.7,
      colors: <int>[0, 3, 1, 2, 1],
      speed: 1.0,
    ),
    _LoopSpec(
      cx: 1.0,
      cy: 0.04,
      rx: 0.24,
      ry: 0.16,
      width: 0.060,
      seed: 2.1,
      colors: <int>[1, 0, 3, 1, 2],
      speed: -0.7,
    ),
    _LoopSpec(
      cx: 0.79,
      cy: 0.44,
      rx: 0.125,
      ry: 0.09,
      width: 0.042,
      seed: 4.3,
      colors: <int>[1, 2, 1, 0, 3],
      speed: 0.55,
    ),
    _LoopSpec(
      cx: 0.82,
      cy: 0.72,
      rx: 0.235,
      ry: 0.17,
      width: 0.060,
      seed: 5.9,
      colors: <int>[1, 3, 0, 3, 1],
      speed: -0.85,
    ),
    _LoopSpec(
      cx: 0.06,
      cy: 0.82,
      rx: 0.22,
      ry: 0.165,
      width: 0.058,
      seed: 3.4,
      colors: <int>[3, 0, 1, 0, 3],
      speed: 0.4,
    ),
  ];

  static const List<_LoopSpec> _lightLoops = <_LoopSpec>[
    _LoopSpec(
      cx: 0.0,
      cy: 0.36,
      rx: 0.21,
      ry: 0.165,
      width: 0.070,
      seed: 0.7,
      colors: <int>[0, 4, 1, 4, 0],
      speed: 1.0,
    ),
    _LoopSpec(
      cx: 0.94,
      cy: 0.06,
      rx: 0.25,
      ry: 0.17,
      width: 0.076,
      seed: 2.1,
      colors: <int>[1, 4, 2, 4, 1],
      speed: -0.7,
    ),
    _LoopSpec(
      cx: 0.79,
      cy: 0.44,
      rx: 0.125,
      ry: 0.09,
      width: 0.052,
      seed: 4.3,
      colors: <int>[2, 4, 0, 4, 2],
      speed: 0.55,
    ),
    _LoopSpec(
      cx: 0.82,
      cy: 0.72,
      rx: 0.235,
      ry: 0.17,
      width: 0.076,
      seed: 5.9,
      colors: <int>[3, 4, 0, 4, 3],
      speed: -0.85,
    ),
    _LoopSpec(
      cx: 0.06,
      cy: 0.82,
      rx: 0.22,
      ry: 0.165,
      width: 0.074,
      seed: 3.4,
      colors: <int>[1, 4, 3, 4, 1],
      speed: 0.4,
    ),
  ];

  // Fog pools behind the loops: anchors as fractions of the screen in
  // `tokens.blobs` order (azure, violet, magenta, blue, light).
  static const List<Offset> _fogAnchors = <Offset>[
    Offset(0.50, 0.02),
    Offset(0.02, 0.50),
    Offset(0.98, 0.42),
    Offset(0.32, 0.98),
    Offset(0.50, 0.5),
  ];
  static const List<double> _fogRadii = <double>[0.52, 0.50, 0.48, 0.55, 0.50];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[tokens.auroraTop, tokens.auroraMid, tokens.auroraBottom],
          stops: const <double>[0.0, 0.5, 1.0],
        ).createShader(rect),
    );

    final longest = math.max(size.width, size.height);

    // Fog: very wide, low-strength pools of colour hanging behind the loops.
    for (var i = 0; i < tokens.blobs.length; i++) {
      final strength =
          (i < tokens.blobStrengths.length ? tokens.blobStrengths[i] : 0.25) * (_dark ? 0.85 : 1.0);
      if (strength <= 0.005) continue;
      final t = phase * 2 * math.pi * (i.isEven ? 1 : -0.8) + i * 1.7;
      final anchor = _fogAnchors[i % _fogAnchors.length];
      final center = Offset(
        (anchor.dx + math.sin(t) * 0.025) * size.width,
        (anchor.dy + math.cos(t * 1.13) * 0.03) * size.height,
      );
      final radius = longest * _fogRadii[i % _fogRadii.length];
      final color = tokens.blobs[i];
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: <Color>[
              color.withValues(alpha: strength),
              color.withValues(alpha: strength * 0.45),
              color.withValues(alpha: 0),
            ],
            stops: const <double>[0.0, 0.55, 1.0],
          ).createShader(Rect.fromCircle(center: center, radius: radius)),
      );
    }

    // The single soft light source, pooled in the top-left corner.
    if (tokens.bloomStrength > 0.004) {
      final bloomCenter = Offset(size.width * 0.02, 0);
      final bloomRadius = longest * 0.5;
      canvas.drawCircle(
        bloomCenter,
        bloomRadius,
        Paint()
          ..shader = RadialGradient(
            colors: <Color>[
              tokens.bloom.withValues(alpha: tokens.bloomStrength),
              tokens.bloom.withValues(alpha: tokens.bloomStrength * 0.3),
              tokens.bloom.withValues(alpha: 0),
            ],
            stops: const <double>[0.0, 0.5, 1.0],
          ).createShader(Rect.fromCircle(center: bloomCenter, radius: bloomRadius)),
      );
    }

    final loops = _dark ? _darkLoops : _lightLoops;
    for (final loop in loops) {
      _paintLoop(canvas, size, loop);
    }
  }

  void _paintLoop(Canvas canvas, Size size, _LoopSpec spec) {
    final t = 0.0;
    // On wide desktop windows keep the loop proportions of the phone canvas
    // instead of stretching ribbons across the full width.
    final unit = math.min(size.width, size.height * 0.62);
    final bandUnit = math.min(size.width, 520.0);
    final path = _loopPath(size, spec, t, unit);
    final center = Offset(spec.cx * size.width, spec.cy * size.height);
    final width = spec.width * bandUnit;
    final colors = <Color>[for (final i in spec.colors) tokens.blobs[i % tokens.blobs.length]];

    Shader sweep(double alpha, {double lift = 0}) {
      return SweepGradient(
        center: Alignment(spec.cx * 2 - 1, spec.cy * 2 - 1),
        startAngle: spec.seed,
        endAngle: spec.seed + 2 * math.pi,
        colors: <Color>[
          for (final c in <Color>[...colors, colors.first])
            Color.lerp(c, Colors.white, lift)!.withValues(alpha: alpha),
        ],
        stops: const <double>[0.0, 0.2, 0.4, 0.6, 0.8, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: width * 4));
    }

    if (_dark) {
      // Halo: the wide airbrushed bloom around the tube.
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round
          ..strokeWidth = width * 2.0
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, width * 0.55)
          ..blendMode = BlendMode.plus
          ..shader = sweep(0.22),
      );
      // Body: the saturated neon tube itself, a soft but defined band.
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round
          ..strokeWidth = width * 0.9
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, width * 0.07)
          ..blendMode = BlendMode.plus
          ..shader = sweep(0.86),
      );
      // Core: a crisp lifted filament running inside the tube — this is the
      // high-contrast line the glass lens visibly bends.
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round
          ..strokeWidth = width * 0.2
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, width * 0.04)
          ..blendMode = BlendMode.plus
          ..shader = sweep(0.55, lift: 0.16),
      );
    } else {
      // Daylight: watercolour ribbons — a wide milky halo, a soft body and a
      // white core, painted normally over the pastel sky.
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round
          ..strokeWidth = width * 2.0
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, width * 0.55)
          ..shader = sweep(0.22),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round
          ..strokeWidth = width
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, width * 0.10)
          ..shader = sweep(0.56),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round
          ..strokeWidth = width * 0.30
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, width * 0.05)
          ..shader = sweep(0.46, lift: 0.4),
      );
    }
  }

  /// A closed organic bean: an ellipse modulated by low radial harmonics and
  /// smoothed with quadratic segments through the sample midpoints.
  Path _loopPath(Size size, _LoopSpec spec, double t, double unit) {
    const count = 96;
    final pts = <Offset>[];
    for (var i = 0; i < count; i++) {
      final th = 2 * math.pi * i / count;
      final r =
          1.0 +
          0.10 * math.cos(2 * th + spec.seed * 1.7) +
          0.075 * math.cos(3 * th + spec.seed * 2.3 + 0.6) +
          0.045 * math.cos(4 * th + spec.seed * 3.1 + 1.2) +
          0.028 * math.cos(5 * th - spec.seed * 0.9);
      pts.add(
        Offset(
          spec.cx * size.width + math.cos(th) * spec.rx * r * unit,
          spec.cy * size.height + math.sin(th) * spec.ry * r * unit,
        ),
      );
    }
    final path = Path();
    final start = Offset.lerp(pts.last, pts.first, 0.5)!;
    path.moveTo(start.dx, start.dy);
    for (var i = 0; i < count; i++) {
      final cur = pts[i];
      final next = pts[(i + 1) % count];
      final mid = Offset.lerp(cur, next, 0.5)!;
      path.quadraticBezierTo(cur.dx, cur.dy, mid.dx, mid.dy);
    }
    path.close();
    return path;
  }

  @override
  bool shouldRepaint(covariant _LiquidWallpaperPainter oldDelegate) => oldDelegate.tokens != tokens;
}

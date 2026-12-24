import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../theme/liquid_colors.dart';

/// The Liquid Glass environment: the midnight (or daylight) sky with five slow
/// blooms of light pooled on it, the way a soft wallpaper does in a liquid
/// glass app. No dots, no grid: the glass needs a calm field to refract.
///
/// One custom paint layer in a `RepaintBoundary`. It stops moving entirely in
/// performance mode or when the platform asks for reduced motion; the static
/// frame is the same composition at t = 0.
class LiquidEnvironment extends StatefulWidget {
  const LiquidEnvironment({super.key, required this.tokens, required this.animate});

  final LiquidTokens tokens;
  final bool animate;

  @override
  State<LiquidEnvironment> createState() => _LiquidEnvironmentState();
}

class _LiquidEnvironmentState extends State<LiquidEnvironment> with SingleTickerProviderStateMixin {
  late final AnimationController _drift = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 56),
  );
  bool _running = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(covariant LiquidEnvironment oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final animate = widget.animate && !(MediaQuery.maybeOf(context)?.disableAnimations ?? false);
    if (animate == _running) return;
    _running = animate;
    if (animate) {
      _drift.repeat();
    } else {
      _drift.stop();
      _drift.value = 0;
    }
  }

  @override
  void dispose() {
    _drift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _drift,
        builder: (context, _) => CustomPaint(
          painter: _AuroraPainter(tokens: widget.tokens, phase: _drift.value),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _AuroraPainter extends CustomPainter {
  _AuroraPainter({required this.tokens, required this.phase});

  final LiquidTokens tokens;
  final double phase;

  // Bloom anchors, as fractions of the screen, in `tokens.blobs` order: aqua,
  // lilac, pink, periwinkle, haze. Pooled around the edges so the centre stays
  // calm under the content.
  static const List<Offset> _anchors = <Offset>[
    Offset(0.0, 0.35),
    Offset(0.9, 0.60),
    Offset(0.95, 0.15),
    Offset(0.3, 1.05),
    Offset(0.5, 0.0),
  ];
  static const List<double> _radii = <double>[0.66, 0.68, 0.52, 0.70, 0.58];
  static const List<double> _driftX = <double>[0.03, 0.035, 0.03, 0.03, 0.02];
  static const List<double> _driftY = <double>[0.035, 0.03, 0.03, 0.04, 0.03];
  static const List<double> _speeds = <double>[1.0, -0.7, 0.55, -0.85, 0.4];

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
          stops: const <double>[0.0, 0.55, 1.0],
        ).createShader(rect),
    );

    final longest = math.max(size.width, size.height);
    for (var i = 0; i < tokens.blobs.length; i++) {
      final strength = i < tokens.blobStrengths.length ? tokens.blobStrengths[i] : 0.3;
      final t = phase * 2 * math.pi * _speeds[i % _speeds.length] + i * 1.7;
      final anchor = _anchors[i % _anchors.length];
      final center = Offset(
        (anchor.dx + math.sin(t) * _driftX[i % _driftX.length]) * size.width,
        (anchor.dy + math.cos(t * 1.13) * _driftY[i % _driftY.length]) * size.height,
      );
      final radius = longest * _radii[i % _radii.length] * (1 + 0.04 * math.sin(t * 0.7));
      if (radius <= 1) continue;
      final color = tokens.blobs[i];
      final paint = Paint()
        ..isAntiAlias = true
        ..shader = RadialGradient(
          colors: <Color>[
            color.withValues(alpha: strength),
            color.withValues(alpha: strength * 0.55),
            color.withValues(alpha: strength * 0.18),
            color.withValues(alpha: 0),
          ],
          stops: const <double>[0.0, 0.42, 0.78, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: radius));
      canvas.drawCircle(center, radius, paint);
    }

    // The single soft light source, pooled in the top-left corner.
    if (tokens.bloomStrength > 0) {
      final bloomCenter = Offset(size.width * 0.02, size.height * 0.0);
      final bloomRadius = longest * 0.55;
      canvas.drawCircle(
        bloomCenter,
        bloomRadius,
        Paint()
          ..shader = RadialGradient(
            colors: <Color>[
              tokens.bloom.withValues(alpha: tokens.bloomStrength),
              tokens.bloom.withValues(alpha: tokens.bloomStrength * 0.35),
              tokens.bloom.withValues(alpha: 0),
            ],
            stops: const <double>[0.0, 0.5, 1.0],
          ).createShader(Rect.fromCircle(center: bloomCenter, radius: bloomRadius)),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _AuroraPainter oldDelegate) =>
      oldDelegate.phase != phase || oldDelegate.tokens != tokens;
}

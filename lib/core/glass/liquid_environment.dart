import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../theme/liquid_colors.dart';

/// The Liquid Glass environment: a soft aurora gradient with five slow colour
/// blobs and one light bloom in the top-left corner.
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
  late final AnimationController _drift = AnimationController(vsync: this, duration: const Duration(seconds: 48));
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

  // Blob anchors (fractions of the canvas), radii (fractions of the short
  // side), drift origins and speeds. Fixed numbers so the composition is the
  // same on every screen size.
  static const List<Offset> _anchors = <Offset>[
    Offset(0.14, 0.16),
    Offset(0.88, 0.24),
    Offset(0.70, 0.74),
    Offset(0.18, 0.82),
    Offset(0.50, 0.46),
  ];
  static const List<double> _radii = <double>[0.68, 0.60, 0.74, 0.58, 0.46];
  static const List<double> _driftX = <double>[0.06, 0.05, 0.07, 0.05, 0.04];
  static const List<double> _driftY = <double>[0.05, 0.07, 0.04, 0.06, 0.05];
  static const List<double> _speeds = <double>[1.0, -0.7, 0.55, -0.85, 0.4];
  static const List<double> _alphas = <double>[0.62, 0.5, 0.5, 0.42, 0.36];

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
          colors: <Color>[tokens.auroraTop, tokens.auroraBottom],
        ).createShader(rect),
    );

    final short = math.min(size.width, size.height);
    final baseAlpha = tokens.brightness == Brightness.dark ? 0.70 : 0.62;
    for (var i = 0; i < _anchors.length; i++) {
      final t = phase * 2 * math.pi * _speeds[i] + i * 1.7;
      final center = Offset(
        (_anchors[i].dx + math.sin(t) * _driftX[i]) * size.width,
        (_anchors[i].dy + math.cos(t * 1.13) * _driftY[i]) * size.height,
      );
      final radius = _radii[i] * short * (1 + 0.05 * math.sin(t * 0.7));
      final color = tokens.blobs[i % tokens.blobs.length];
      final paint = Paint()
        ..isAntiAlias = true
        ..shader = RadialGradient(
          colors: <Color>[
            color.withValues(alpha: _alphas[i] * baseAlpha),
            color.withValues(alpha: _alphas[i] * baseAlpha * 0.45),
            color.withValues(alpha: 0),
          ],
          stops: const <double>[0.0, 0.55, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: radius));
      canvas.drawCircle(center, radius, paint);
    }

    // The single light source, top-left.
    final bloomCenter = Offset(size.width * 0.06, size.height * 0.02);
    final bloomRadius = math.max(size.width, size.height) * 0.55;
    canvas.drawCircle(
      bloomCenter,
      bloomRadius,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[tokens.bloom, tokens.bloom.withValues(alpha: 0)],
          stops: const <double>[0.0, 1.0],
        ).createShader(Rect.fromCircle(center: bloomCenter, radius: bloomRadius)),
    );
  }

  @override
  bool shouldRepaint(covariant _AuroraPainter oldDelegate) =>
      oldDelegate.phase != phase || oldDelegate.tokens != tokens;
}

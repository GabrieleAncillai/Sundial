import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'app_background.dart';

/// Softens one edge of the phone stage.
///
/// Adapted from GymMane's `EdgeBlur` (`lib/widgets/glass.dart`) and Streak's
/// shell. The page keeps the full stage height and runs behind the floating
/// header and navigation shelf, so the content edge is never clipped on a
/// straight line: a backdrop blur ramps from full strength at the screen edge
/// to nothing further in, and a gradient of the page colour fades over it.
class EdgeBlur extends StatefulWidget {
  const EdgeBlur({
    super.key,
    required this.height,
    this.top = true,
    this.sigma = 16,
    this.shade = 1,
    this.blur = true,
  });

  /// Thickness of the frosted band.
  final double height;

  /// Which edge the band hugs.
  final bool top;

  /// Backdrop blur radius at the outer edge.
  final double sigma;

  /// Strength of the page-colour shade. Zero leaves only the blur.
  final double shade;

  /// Performance mode keeps the shade and skips the backdrop filter. The shade
  /// alone still hides the clipped edge, which is the expensive part's whole
  /// job at the top of the page.
  final bool blur;

  @override
  State<EdgeBlur> createState() => _EdgeBlurState();
}

class _EdgeBlurState extends State<EdgeBlur> {
  static Future<ui.FragmentProgram>? _loading;
  static ui.FragmentProgram? _program;

  final _shaders = <ui.FragmentShader>[];
  List<ui.ImageFilter>? _filters;
  Object? _filtersFor;

  @override
  void initState() {
    super.initState();
    if (!widget.blur || _program != null || !ui.ImageFilter.isShaderFilterSupported) return;
    (_loading ??= ui.FragmentProgram.fromAsset('assets/shaders/edge_fade.frag')).then((program) {
      _program = program;
      if (mounted) setState(() {});
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _dropShaders();
    super.dispose();
  }

  void _dropShaders() {
    for (final shader in _shaders) {
      shader.dispose();
    }
    _shaders.clear();
  }

  List<ui.ImageFilter> _layers(ui.FragmentProgram program, double ratio) {
    final key = (widget.height, widget.top, widget.sigma, ratio);
    if (_filters != null && _filtersFor == key) return _filters!;
    _dropShaders();
    ui.ImageFilter layer(double sigma, double from, double to) {
      // The shader filter fills uSize itself; these are uReach, uFrom, uTo, uTop.
      final shader = program.fragmentShader()
        ..setFloat(2, widget.height * ratio)
        ..setFloat(3, from)
        ..setFloat(4, to)
        ..setFloat(5, widget.top ? 1 : 0);
      _shaders.add(shader);
      return ui.ImageFilter.compose(
        outer: ui.ImageFilter.shader(shader),
        inner: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma, tileMode: TileMode.clamp),
      );
    }

    _filtersFor = key;
    // Two stacked layers, as in GymMane before its single-layer simplification
    // and in Streak today. One layer only cross-fades a single radius, which
    // reads as a frosted bar; the light layer keeps the far end soft while the
    // strong layer drops out earlier, so the blur itself ramps away.
    return _filters = [layer(widget.sigma * 0.35, 0.2, 1), layer(widget.sigma, 0.08, 0.66)];
  }

  @override
  Widget build(BuildContext context) {
    final program = _program;
    return IgnorePointer(
      child: SizedBox(
        height: widget.height,
        child: Stack(
          children: [
            if (!widget.blur)
              const SizedBox.shrink()
            else if (program != null)
              for (final filter in _layers(program, MediaQuery.devicePixelRatioOf(context)))
                Positioned.fill(
                  child: ClipRect(
                    child: BackdropFilter(filter: filter, child: const SizedBox.expand()),
                  ),
                )
            else
              ..._fallbackLayers(),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: widget.top ? Alignment.topCenter : Alignment.bottomCenter,
                    end: widget.top ? Alignment.bottomCenter : Alignment.topCenter,
                    colors: [
                      for (final alpha in const [0.82, 0.62, 0.38, 0.17, 0.05, 0.0])
                        AppBackground.resolveBaseColor(context).withValues(alpha: alpha * widget.shade),
                    ],
                    stops: const [0, 0.2, 0.42, 0.64, 0.84, 1],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Fallback for backends without shader filters (Skia on Linux and Android,
  /// and widget tests).
  ///
  /// [ui.ImageFilter.shader] is Impeller-only, so the same ramp is built from
  /// overlapping backdrop blurs instead of hard-edged strips. Each layer
  /// reaches further into the band than the one before, and its sigma carries
  /// the variance the target `(1 - k)^2` ramp loses at that boundary. Stacked
  /// blurs add variance, so the cumulative radius ramps from [sigma] at the
  /// edge to zero. A final layer covers the whole band with a near-zero sigma,
  /// which removes the visible end line the old fixed strips had.
  List<Widget> _fallbackLayers() {
    const count = 8;
    final target = widget.sigma * widget.sigma;
    double varianceAt(int index) {
      if (index >= count) return 0;
      final remaining = 1 - (index + 0.5) / count;
      return target * remaining * remaining;
    }

    final layers = <Widget>[];
    for (var i = 0; i < count; i++) {
      final variance = varianceAt(i) - varianceAt(i + 1);
      if (variance <= 0.01) continue;
      final sigma = math.sqrt(variance);
      layers.add(
        Positioned(
          left: 0,
          right: 0,
          top: widget.top ? 0 : null,
          bottom: widget.top ? null : 0,
          height: widget.height * (i + 1) / count,
          child: ClipRect(
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma, tileMode: TileMode.clamp),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      );
    }
    return layers;
  }
}

import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/sundial_style.dart';
import 'glass_kit.dart';

/// A progress track with the Aero material: an inset pearl groove and one
/// glossy aqua fill. Classic keeps the flat accent fill; Liquid Glass uses a
/// glass track with a candy accent fill.
class SundialProgressBar extends StatelessWidget {
  const SundialProgressBar({super.key, required this.value, this.height = 8, this.color});

  final double value;
  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final style = context.style;
    final fill = color ?? c.accent;
    final progress = value.clamp(0.0, 1.0);
    final radius = BorderRadius.circular(height / 2);

    if (style.isLiquid) {
      final spec = liquidGlassSpec(context);
      final trackWash = liquidTintedWash(spec, c.text, alpha: 0.06);
      final highlight = Color.lerp(fill, spec.tokens.glassRim, 0.32)!;
      return GlassSurface(
        key: const ValueKey('progress-glass-track'),
        spec: spec,
        radius: height / 2,
        blur: 8,
        wash: trackWash,
        dim: Colors.transparent,
        child: SizedBox(
          height: height,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: progress,
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[highlight, fill],
                      ),
                      borderRadius: radius,
                    ),
                    child: style.gloss && style.glossGradient != null
                        ? DecoratedBox(
                            decoration: BoxDecoration(borderRadius: radius, gradient: style.glossGradient),
                          )
                        : null,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final aero = style.hasControlGradient;
    return ClipRRect(
      borderRadius: radius,
      child: SizedBox(
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: aero ? null : c.surfaceHigh,
                gradient: aero
                    ? LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [c.surfaceHigh, c.surfaceAlt],
                      )
                    : null,
                borderRadius: radius,
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: progress,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: aero ? null : fill,
                    gradient: aero
                        ? LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color.lerp(fill, Colors.white, 0.30)!, fill],
                          )
                        : null,
                    borderRadius: radius,
                  ),
                  child: aero && style.gloss
                      ? DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: radius,
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.white.withValues(alpha: 0.48),
                                Colors.white.withValues(alpha: 0),
                              ],
                              stops: const [0, 0.62],
                            ),
                          ),
                        )
                      : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

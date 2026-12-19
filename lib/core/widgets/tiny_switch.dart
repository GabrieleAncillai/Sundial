import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_radii.dart';
import '../../theme/sundial_style.dart';
import '../sound/sound_service.dart';
import 'glass_kit.dart';

/// The reference switch: a small track with a sliding thumb, not a Material
/// switch. Aero adds a glossy aqua track and a pearl thumb with a specular
/// highlight; Liquid Glass uses a glass track, a white thumb on the snappy
/// spring and an accent fill when on.
class TinySwitch extends StatelessWidget {
  const TinySwitch({super.key, required this.value, this.onChanged, this.semanticLabel});

  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final style = context.style;
    final enabled = onChanged != null;
    final shape = BorderRadius.circular(SundialRadii.pill);

    final Widget control;
    if (style.isLiquid) {
      final spec = liquidGlassSpec(context);
      final reduced = style.performanceMode || MediaQuery.disableAnimationsOf(context);
      final trackColor = value
          ? c.accent
          : (spec.isDark ? Colors.white.withValues(alpha: 0.14) : c.text.withValues(alpha: 0.12));
      final thumbColor = Colors.white;
      control = Container(
        key: const ValueKey('tiny-switch-track'),
        width: 44,
        height: 26,
        decoration: BoxDecoration(
          color: trackColor,
          borderRadius: shape,
          border: Border.all(
            color: value ? style.highlight.withValues(alpha: 0.28) : c.border.withValues(alpha: 0.55),
          ),
        ),
        child: Stack(
          children: [
            GlassSpringValue(
              value: value ? 1 : 0,
              reduced: reduced,
              builder: (context, t, _) => Positioned(
                left: 3 + 18 * t,
                top: 3,
                child: Container(
                  key: const ValueKey('tiny-switch-thumb'),
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: thumbColor,
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: Colors.black.withValues(alpha: spec.isDark ? 0.35 : 0.18),
                        blurRadius: 4,
                        offset: const Offset(0, 1.5),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    } else {
      final aero = style.hasControlGradient;
      control = AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 44,
        height: 26,
        padding: const EdgeInsets.all(3),
        alignment: value ? Alignment.centerRight : Alignment.centerLeft,
        decoration: BoxDecoration(
          color: value ? (aero ? null : c.accent) : c.surfaceHigh,
          gradient: aero && value ? style.controlGradient : null,
          borderRadius: shape,
          border: Border.all(
            color: value
                ? (aero ? c.accent.withValues(alpha: 0.55) : c.accent)
                : (aero ? style.rim : c.border),
          ),
          boxShadow: aero && value && !style.performanceMode
              ? [
                  BoxShadow(
                    color: c.accent.withValues(alpha: 0.20),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        foregroundDecoration: aero && style.gloss
            ? BoxDecoration(borderRadius: shape, gradient: style.glossGradient)
            : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: aero ? null : (value ? c.onAccent : c.textTertiary),
            gradient: aero
                ? RadialGradient(
                    center: const Alignment(-0.38, -0.48),
                    colors: [Colors.white, Color.lerp(style.colors.surface, style.colors.accentSoft, 0.35)!],
                    stops: const [0, 1],
                  )
                : null,
            border: aero ? Border.all(color: Colors.white.withValues(alpha: 0.72)) : null,
            boxShadow: aero
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: style.brightness == Brightness.dark ? 0.35 : 0.16,
                      ),
                      blurRadius: 5,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
        ),
      );
    }

    return Semantics(
      toggled: value,
      enabled: enabled,
      label: semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled
            ? () {
                playUiSound(context, value ? UiSound.toggleOff : UiSound.toggleOn);
                onChanged!(!value);
              }
            : null,
        child: Opacity(opacity: enabled ? 1 : 0.45, child: control),
      ),
    );
  }
}

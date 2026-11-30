import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_radii.dart';
import '../../theme/app_typography.dart';
import '../../theme/sundial_style.dart';
import '../sound/sound_service.dart';

class SundialSegment<T> {
  const SundialSegment({required this.value, required this.label, this.icon});

  final T value;
  final String label;
  final IconData? icon;
}

/// The reference pill segmented control. It keeps the selected state readable
/// without the heavy Material segment border. Aero gives the thumb a glossy
/// white-to-blue finish and the track a translucent glass tint.
class SundialSegmented<T> extends StatelessWidget {
  const SundialSegmented({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
    this.compact = false,
    this.silent = false,
  });

  final List<SundialSegment<T>> segments;
  final T selected;
  final ValueChanged<T> onChanged;
  final bool compact;

  /// Suppresses the selection cue when the caller previews its own sound, such
  /// as the sound-pack and alarm pickers.
  final bool silent;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final style = context.style;
    final aero = style.hasSelectedGradient;
    final reduced = style.performanceMode;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: aero ? null : c.surfaceAlt,
        gradient: aero ? style.chromeGradient : null,
        borderRadius: BorderRadius.circular(SundialRadii.pill),
        border: Border.all(color: aero ? style.rim : c.border),
        boxShadow: aero && !reduced ? style.chromeShadows.take(1).toList() : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final segment in segments)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (!silent && segment.value != selected) playUiSound(context, UiSound.select);
                onChanged(segment.value);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 170),
                curve: Curves.easeOutCubic,
                padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 16, vertical: compact ? 7 : 9),
                decoration: BoxDecoration(
                  color: segment.value == selected && !aero ? c.surface : Colors.transparent,
                  gradient: segment.value == selected && aero ? style.selectedGradient : null,
                  borderRadius: BorderRadius.circular(SundialRadii.pill),
                  boxShadow: segment.value == selected
                      ? [
                          BoxShadow(color: c.shadow, blurRadius: 8, offset: const Offset(0, 2)),
                          if (aero && !reduced)
                            BoxShadow(color: c.accent.withValues(alpha: 0.12), blurRadius: 10),
                        ]
                      : null,
                ),
                // Border and inner highlight live in the foreground so they
                // never add decoration padding or shift the label.
                foregroundDecoration: segment.value == selected && aero
                    ? BoxDecoration(
                        borderRadius: BorderRadius.circular(SundialRadii.pill),
                        border: Border.all(color: c.accent.withValues(alpha: 0.38)),
                        gradient: style.glossGradient,
                      )
                    : null,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (segment.icon != null) ...[
                      Icon(
                        segment.icon,
                        size: 15,
                        color: segment.value == selected ? c.accent : c.textSecondary,
                      ),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      segment.label,
                      style: SundialType.label(
                        compact ? 11.5 : 12.5,
                        color: segment.value == selected ? c.text : c.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

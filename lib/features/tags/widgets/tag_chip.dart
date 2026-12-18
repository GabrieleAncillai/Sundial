import 'package:material_ui/material_ui.dart';
import 'package:sundial_core/sundial_core.dart';

import '../../../core/sound/sound_service.dart';
import '../../../core/widgets/pressable.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_radii.dart';
import '../../../theme/app_typography.dart';
import '../../../theme/sundial_style.dart';
import '../../liquid_feature_recipes.dart';
import 'tag_avatar.dart';

/// The one tappable tag chip in the app.
///
/// Selected and unselected states must be readable at a glance on both the
/// Classic and the Aero surface: an unselected chip is a flat pill with the
/// tag's icon, a selected one fills with the tag colour, gains a 1.5 px rim
/// and swaps the icon for a check on a solid plate, so the state is obvious
/// without changing the chip's size or reflowing the row.
class TagChip extends StatelessWidget {
  const TagChip({
    super.key,
    required this.tag,
    required this.selected,
    required this.onTap,
    this.semanticLabel,
  });

  final Tag tag;
  final bool selected;
  final VoidCallback onTap;

  /// Overrides the accessibility label when the chip is used as a filter, for
  /// example “Filter by health”.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final style = context.style;
    final aero = style.hasSurfaceGradient;
    final liquid = style.isLiquid;
    final color = Color(tag.colorValue);
    final radius = BorderRadius.circular(aero || liquid ? SundialRadii.pill : SundialRadii.xs);
    final fill = liquid
        ? (selected ? liquidCandyFill(color) : liquidGlassWash(context))
        : selected
        ? (aero ? null : Color.alphaBlend(color.withValues(alpha: 0.16), c.surface))
        : (aero ? null : c.surfaceAlt);
    return Pressable(
      onTap: () {
        playUiSound(context, UiSound.select);
        onTap();
      },
      semanticButton: true,
      semanticSelected: selected,
      semanticLabel: semanticLabel ?? tag.name,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.fromLTRB(7, 5, 11, 5),
        decoration: BoxDecoration(
          color: fill,
          gradient: !liquid && aero ? (selected ? style.selectedGradient : style.chromeGradient) : null,
          borderRadius: radius,
          border: Border.all(
            color: liquid
                ? (selected ? liquidCandyEdge(color, alpha: 0.85) : liquidGlassEdge(context))
                : selected
                ? color
                : (aero ? style.rim : c.border),
            width: selected ? (liquid ? 1.2 : 1.5) : 1,
          ),
          boxShadow: selected && !aero && !liquid
              ? [BoxShadow(color: color.withValues(alpha: 0.18), blurRadius: 8, offset: const Offset(0, 2))]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (selected)
              _CheckedAvatar(color: color)
            else
              TagAvatar(icon: tag.icon, colorValue: tag.colorValue, size: 16),
            const SizedBox(width: 6),
            Text(tag.name, style: SundialType.label(11.5, color: selected ? c.text : c.textSecondary)),
          ],
        ),
      ),
    );
  }
}

/// The selected chip's icon slot: same 16 px footprint as [TagAvatar], filled
/// with the tag colour and carrying a contrasting check.
class _CheckedAvatar extends StatelessWidget {
  const _CheckedAvatar({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    final onColor = ThemeData.estimateBrightnessForColor(color) == Brightness.dark
        ? Colors.white
        : Colors.black;
    return Container(
      width: 16,
      height: 16,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      child: Icon(Icons.check_rounded, size: 11, color: onColor),
    );
  }
}

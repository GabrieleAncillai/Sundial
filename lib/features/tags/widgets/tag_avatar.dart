import 'package:material_ui/material_ui.dart';

import '../../../core/icons/sundial_icons.dart';
import '../../../theme/app_radii.dart';
import '../tag_colors.dart';

/// The single visual for a tag: its chosen icon on a plate tinted with its
/// chosen colour.
///
/// Every surface that shows a tag uses this so the icon and the colour stay
/// together instead of degrading to a bare colour dot.
class TagAvatar extends StatelessWidget {
  const TagAvatar({
    super.key,
    required this.icon,
    required this.colorValue,
    this.size = 24,
    this.circular = true,
  });

  final String icon;
  final int colorValue;
  final double size;

  /// Chips use a circle; list rows use the app's rounded icon tile.
  final bool circular;

  @override
  Widget build(BuildContext context) {
    final color = tagColor(colorValue);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        shape: circular ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circular ? null : BorderRadius.circular(SundialRadii.xs),
      ),
      child: Icon(SundialIcons.resolve(icon), size: size * 0.55, color: color),
    );
  }
}

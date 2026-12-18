import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_radii.dart';
import '../../theme/app_typography.dart';
import '../../theme/sundial_style.dart';
import '../icons/aero_glyph.dart';
import 'glass_kit.dart';

/// A calm empty state with a soft halo, a title, one supporting line and an
/// optional action. The reference uses the same shape for every "nothing here
/// yet" surface; Liquid Glass sets it on a glass panel.
class AppEmptyState extends StatelessWidget {
  const AppEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
    this.compact = false,
    this.panel = true,
  });

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;
  final bool compact;

  /// Whether Liquid Glass draws its own glass panel behind the content.
  /// Pass false inside a card that is already glass (SoftCard, sheet panel).
  final bool panel;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final style = context.style;
    final halo = compact ? 68.0 : 96.0;
    final column = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (style.iconTreatment == SundialIconTreatment.glossy)
          AeroGlyph(icon: icon, size: compact ? 30 : 40, tile: true)
        else
          Container(
            width: halo,
            height: halo,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [c.accent.withValues(alpha: 0.16), c.accent.withValues(alpha: 0.02)],
              ),
            ),
            child: Icon(icon, size: compact ? 30 : 40, color: c.accent),
          ),
        SizedBox(height: compact ? 14 : 22),
        Text(
          title,
          textAlign: TextAlign.center,
          style: SundialType.headline(compact ? 16 : 19, color: c.text),
        ),
        if (message != null) ...[
          const SizedBox(height: 8),
          Text(
            message!,
            textAlign: TextAlign.center,
            style: SundialType.body(compact ? 13 : 14, color: c.textSecondary),
          ),
        ],
        if (action != null) ...[SizedBox(height: compact ? 18 : 24), action!],
      ],
    );
    if (style.isLiquid && panel) {
      return Center(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: compact ? 16 : 36, vertical: compact ? 16 : 36),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: SizedBox(
              width: double.infinity,
              child: GlassSurface(
                spec: liquidGlassSpec(context),
                radius: SundialRadii.lg,
                blur: 14,
                padding: EdgeInsets.symmetric(horizontal: compact ? 20 : 28, vertical: compact ? 20 : 28),
                child: Align(heightFactor: 1, child: column),
              ),
            ),
          ),
        ),
      );
    }
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 36, vertical: compact ? 24 : 36),
        child: column,
      ),
    );
  }
}

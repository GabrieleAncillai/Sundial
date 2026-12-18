import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_radii.dart';
import '../../theme/app_typography.dart';
import '../../theme/sundial_style.dart';
import 'glass_kit.dart';

enum SundialNoticeTone { info, warning, danger }

/// Inline message used for load errors and soft warnings. It is deliberately
/// quieter than a snack bar so a failed background query does not cover the
/// plan. Liquid Glass renders it as a floating glass toast capsule.
class SundialNotice extends StatelessWidget {
  const SundialNotice({super.key, required this.text, this.tone = SundialNoticeTone.danger, this.icon});

  final String text;
  final SundialNoticeTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final style = context.style;
    final (color, soft) = switch (tone) {
      SundialNoticeTone.danger => (c.danger, c.dangerSoft),
      SundialNoticeTone.warning => (c.warning, c.warningSoft),
      SundialNoticeTone.info => (c.info, c.accentSoft),
    };
    final row = Row(
      children: [
        Icon(
          icon ?? (tone == SundialNoticeTone.danger ? Icons.error_outline : Icons.info_outline),
          size: 18,
          color: color,
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Text(text, style: SundialType.body(12.5, color: color)),
        ),
      ],
    );
    if (style.isLiquid) {
      final spec = liquidGlassSpec(context, floating: true);
      return GlassSurface(
        spec: spec,
        radius: SundialRadii.pill,
        blur: 12,
        margin: const EdgeInsets.only(top: 8, bottom: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        wash: liquidTintedWash(spec, color, alpha: 0.12),
        dim: Colors.transparent,
        child: row,
      );
    }
    return Container(
      margin: const EdgeInsets.only(top: 8, bottom: 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: soft,
        borderRadius: BorderRadius.circular(SundialRadii.md),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: row,
    );
  }
}

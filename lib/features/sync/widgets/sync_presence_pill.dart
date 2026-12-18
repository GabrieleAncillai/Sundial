import 'package:material_ui/material_ui.dart';

import '../../../core/i18n/l10n.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_typography.dart';
import '../../../theme/sundial_style.dart';
import '../../liquid_feature_recipes.dart';
import '../sync_service.dart';

/// Compact connection state shared by the Devices page and its detail sheet.
class SyncPresencePill extends StatelessWidget {
  const SyncPresencePill({super.key, required this.presence, this.checking = false});

  final PeerPresence presence;

  /// A presence probe is in flight and may override the last known state.
  final bool checking;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.mc;
    final liquid = context.style.isLiquid;
    final (label, color, background) = checking
        ? (l10n.syncChecking, c.accent, c.accentSoft)
        : switch (presence) {
            PeerPresence.online => (l10n.syncOnline, c.success, c.successSoft),
            PeerPresence.offline => (l10n.syncOffline, c.warning, c.warningSoft),
            PeerPresence.unknown => (l10n.syncUnknownStatus, c.textTertiary, c.glass),
          };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: liquid ? liquidCandyFill(color) : background,
        borderRadius: BorderRadius.circular(999),
        border: liquid ? Border.all(color: liquidCandyEdge(color)) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(label, style: SundialType.label(10, color: color)),
        ],
      ),
    );
  }
}

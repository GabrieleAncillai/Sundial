import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/i18n/l10n.dart';
import '../../../core/sound/sound_service.dart';
import '../../../state/settings_controller.dart';
import '../../stats/pages/stats_page.dart';
import 'settings_rows.dart';

/// Settings section that owns access to Statistics and its mobile-tab toggle.
///
/// The two rows stay together on every layout: opening the screen first and
/// the bottom-bar switch directly below it.
class StatsSettingsSection extends ConsumerWidget {
  const StatsSettingsSection({super.key, this.highlight});

  final String? highlight;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    return SettingsSection(
      highlight: highlight,
      title: l10n.stats,
      children: [
        SettingsNavRow(
          icon: Icons.insights_outlined,
          title: l10n.statsOpen,
          subtitle: l10n.statsOpenSubtitle,
          onTap: () {
            playUiSound(context, UiSound.open);
            Navigator.of(context)
                .push(MaterialPageRoute<void>(builder: (_) => const StatsPage(standalone: true)));
          },
        ),
        SettingsSwitchRow(
          icon: Icons.insights,
          title: l10n.statsInMobileTabs,
          subtitle: l10n.statsInMobileTabsSubtitle,
          value: settings.statsInMobileTabs,
          onChanged: controller.setStatsInMobileTabs,
        ),
      ],
    );
  }
}

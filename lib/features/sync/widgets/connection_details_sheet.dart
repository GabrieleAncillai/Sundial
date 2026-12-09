import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../../core/i18n/date_labels.dart';
import '../../../core/i18n/l10n.dart';
import '../../../models/paired_device.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_typography.dart';
import '../sync_service.dart';
import 'sync_presence_pill.dart';

/// Read-only diagnostics for one paired peer: what was discovered, when it was
/// last reached, and which address the next request will use.
class SyncConnectionDetailsSheet extends StatelessWidget {
  const SyncConnectionDetailsSheet({
    super.key,
    required this.device,
    required this.peer,
    required this.discoveryAvailable,
    required this.onCheckNow,
  });

  final PairedDevice device;
  final PeerSyncState peer;
  final bool discoveryAvailable;
  final VoidCallback onCheckNow;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.mc;
    final address = device.host.isEmpty || device.port <= 0 ? l10n.syncNone : '${device.host}:${device.port}';
    String stamp(DateTime? at) => at == null ? l10n.syncNever : _stamp(context, at);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.syncConnectionDetails, style: SundialType.label(10.5, color: c.textTertiary)),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    device.name,
                    style: SundialType.title(18, color: c.text),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                SyncPresencePill(presence: peer.presence, checking: peer.checking),
              ],
            ),
            const SizedBox(height: 3),
            Text('${device.username} · $address', style: SundialType.body(12, color: c.textSecondary)),
            const SizedBox(height: 14),
            _DetailRow(
              label: l10n.syncDetailStatus,
              child: SyncPresencePill(presence: peer.presence),
            ),
            _DetailRow(label: l10n.syncDetailAddress, value: address),
            _DetailRow(label: l10n.syncDetailDiscovered, value: stamp(peer.lastDiscoveredAt)),
            _DetailRow(label: l10n.syncDetailContact, value: stamp(peer.lastContactAt)),
            _DetailRow(label: l10n.syncDetailProbe, value: stamp(peer.lastProbeAt)),
            _DetailRow(label: l10n.syncDetailSync, value: stamp(peer.lastPullAt)),
            _DetailRow(label: l10n.syncDetailError, value: peer.lastError ?? l10n.syncNone),
            _DetailRow(
              label: l10n.syncDiscoveryState,
              value: discoveryAvailable ? l10n.syncDiscoveryAvailable : l10n.syncDiscoveryUnavailable,
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonal(onPressed: onCheckNow, child: Text(l10n.syncCheckNow)),
                ),
                const SizedBox(width: 8),
                TextButton(onPressed: () => Navigator.of(context).maybePop(), child: Text(l10n.close)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _stamp(BuildContext context, DateTime at) {
    final local = at.toLocal();
    final locale = Localizations.localeOf(context).toLanguageTag();
    return '${formatFullDate(context, local)} ${DateFormat.Hm(locale).format(local)}';
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, this.value, this.child});

  final String label;
  final String? value;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 150,
            child: Text(label, style: SundialType.body(12, color: c.textSecondary)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: child ?? Text(value ?? '', style: SundialType.body(12, color: c.text)),
          ),
        ],
      ),
    );
  }
}

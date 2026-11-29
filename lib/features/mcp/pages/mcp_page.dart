import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/i18n/l10n.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../../state/providers.dart';
import '../../../state/settings_controller.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_typography.dart';
import '../../settings/widgets/settings_rows.dart';
import '../../sync/pages/devices_page.dart';
import '../mcp_server.dart';

enum McpEndpointStatus { running, stopped, failed }

/// The page reports what the server is actually doing, not what the switch
/// intends. A bind failure leaves [McpServer.boundPort] at zero.
McpEndpointStatus mcpEndpointStatus(McpServer server) {
  if (server.boundPort > 0) return McpEndpointStatus.running;
  if (server.lastError != null) return McpEndpointStatus.failed;
  return McpEndpointStatus.stopped;
}

class McpPage extends ConsumerStatefulWidget {
  const McpPage({super.key});

  @override
  ConsumerState<McpPage> createState() => _McpPageState();
}

class _McpPageState extends ConsumerState<McpPage> {
  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    final identity = ref.watch(identityProvider).value;
    final server = ref.watch(mcpServerProvider);
    final status = mcpEndpointStatus(server);
    final runningPort = server.boundPort;
    final endpointPort = runningPort > 0 ? runningPort : settings.mcpPort;
    final statusText = switch (status) {
      McpEndpointStatus.running => l10n.mcpRunning(runningPort),
      McpEndpointStatus.failed => l10n.mcpStartFailed(server.lastError ?? ''),
      McpEndpointStatus.stopped => l10n.mcpStopped,
    };
    final statusColor = switch (status) {
      McpEndpointStatus.running => context.mc.success,
      McpEndpointStatus.failed => context.mc.danger,
      McpEndpointStatus.stopped => context.mc.textSecondary,
    };

    return SundialPage(
      title: l10n.mcpEndpoint,
      subtitle: l10n.mcpEndpointSubtitle,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 20),
        children: [
          if (identity == null)
            SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.identityRequired),
                  const SizedBox(height: 12),
                  FilledButton.tonal(
                    onPressed: () => Navigator.of(
                      context,
                    ).push(MaterialPageRoute<void>(builder: (_) => const DevicesPage())),
                    child: Text(l10n.pairingIdentity),
                  ),
                ],
              ),
            )
          else ...[
            SettingsSection(
              title: l10n.mcpEndpoint,
              children: [
                SettingsSwitchRow(
                  icon: Icons.terminal,
                  title: l10n.mcpEndpoint,
                  subtitle: l10n.mcpEndpointSubtitle,
                  value: settings.mcpEnabled,
                  onChanged: (value) async {
                    await controller.setMcpEnabled(value);
                    await ref.read(serviceCoordinatorProvider).apply(ref.read(settingsProvider));
                    final error = ref.read(mcpServerProvider).lastError;
                    if (value && error != null) {
                      // A busy or invalid port must not leave the switch on.
                      await controller.setMcpEnabled(false);
                      await ref.read(serviceCoordinatorProvider).apply(ref.read(settingsProvider));
                      if (context.mounted) {
                        ScaffoldMessenger.of(
                          context,
                        ).showSnackBar(SnackBar(content: Text(context.l10n.mcpStartFailed(error))));
                      }
                    }
                    _refreshStatus();
                  },
                ),
                SettingsSwitchRow(
                  icon: Icons.edit_outlined,
                  title: l10n.mcpWriteTools,
                  subtitle: l10n.mcpWriteToolsSubtitle,
                  value: settings.mcpWritesEnabled,
                  onChanged: settings.mcpEnabled
                      ? (value) async {
                          await controller.setMcpWritesEnabled(value);
                          await ref.read(serviceCoordinatorProvider).apply(ref.read(settingsProvider));
                          _refreshStatus();
                        }
                      : null,
                ),
                SettingsNavRow(
                  icon: Icons.settings_ethernet,
                  title: l10n.mcpPort,
                  subtitle: l10n.mcpPortHint,
                  value: '${settings.mcpPort}',
                  onTap: () => _editPort(context, settings.mcpPort),
                ),
              ],
            ),
            SettingsSection(
              title: l10n.mcpToken,
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SelectableText(
                        'http://127.0.0.1:$endpointPort${McpServer.path}',
                        style: SundialType.body(13, weight: FontWeight.w700, color: context.mc.text),
                      ),
                      const SizedBox(height: 4),
                      Text(statusText, style: SundialType.body(11.5, color: statusColor)),
                      const SizedBox(height: 12),
                      SelectableText(
                        identity.mcpToken,
                        style: SundialType.body(
                          11.5,
                          color: context.mc.textSecondary,
                        ).copyWith(fontFamily: 'monospace'),
                      ),
                      const SizedBox(height: 6),
                      Text(l10n.mcpTokenHint, style: SundialType.body(11.5, color: context.mc.textSecondary)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () async {
                              await Clipboard.setData(ClipboardData(text: identity.mcpToken));
                              if (context.mounted) {
                                ScaffoldMessenger.of(
                                  context,
                                ).showSnackBar(SnackBar(content: Text(l10n.copied)));
                              }
                            },
                            icon: const Icon(Icons.copy, size: 18),
                            label: Text(l10n.copy),
                          ),
                          TextButton.icon(
                            onPressed: () async {
                              final coordinator = ref.read(serviceCoordinatorProvider);
                              final wasActive = ref.read(settingsProvider);
                              await ref.read(identityServiceProvider).rotateMcpToken(identity);
                              ref.invalidate(identityProvider);
                              await coordinator.apply(ref.read(settingsProvider));
                              final error = ref.read(mcpServerProvider).lastError;
                              final bindFailed =
                                  wasActive.onlineEnabled &&
                                  wasActive.mcpEnabled &&
                                  error != null &&
                                  ref.read(mcpServerProvider).boundPort == 0;
                              if (bindFailed) {
                                // The rotated token is already persisted, so the
                                // safe fallback is to disable the endpoint.
                                await controller.setMcpEnabled(false);
                                await coordinator.apply(ref.read(settingsProvider));
                                if (context.mounted) {
                                  ScaffoldMessenger.of(
                                    context,
                                  ).showSnackBar(SnackBar(content: Text(l10n.mcpStartFailed(error))));
                                }
                              }
                              _refreshStatus();
                            },
                            icon: const Icon(Icons.autorenew, size: 18),
                            label: Text(l10n.rotateToken),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        l10n.mcpLoopbackHint,
                        style: SundialType.body(11.5, color: context.mc.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SettingsSection(
              title: l10n.mcpTools,
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (server.toolNames.isNotEmpty) ...[
                        SelectableText(
                          server.toolNames.join('\n'),
                          style: SundialType.body(
                            11.5,
                            color: context.mc.textSecondary,
                          ).copyWith(fontFamily: 'monospace', height: 1.5),
                        ),
                        const SizedBox(height: 8),
                      ],
                      Text(l10n.mcpToolsHint, style: SundialType.body(11.5, color: context.mc.textSecondary)),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  void _refreshStatus() {
    if (mounted) setState(() {});
  }

  Future<void> _editPort(BuildContext context, int current) async {
    final l10n = context.l10n;
    final textController = TextEditingController(text: '$current');
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.mcpPort),
        content: TextField(
          controller: textController,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: l10n.mcpPort, helperText: l10n.mcpPortHint),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: Text(l10n.cancel)),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(textController.text),
            child: Text(l10n.applyPort),
          ),
        ],
      ),
    );
    textController.dispose();
    final parsed = int.tryParse(result?.trim() ?? '');
    if (parsed == null || parsed < 1024 || parsed > 65535) return;
    final settingsController = ref.read(settingsProvider.notifier);
    final coordinator = ref.read(serviceCoordinatorProvider);
    final previous = ref.read(settingsProvider).mcpPort;
    await settingsController.setMcpPort(parsed);
    await coordinator.apply(ref.read(settingsProvider));
    final server = ref.read(mcpServerProvider);
    final active = ref.read(settingsProvider);
    final attempted = active.onlineEnabled && active.mcpEnabled;
    if (attempted && server.lastError != null && server.boundPort == 0) {
      await settingsController.setMcpPort(previous);
      await coordinator.apply(ref.read(settingsProvider));
      _refreshStatus();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.mcpPortUnavailable(parsed))));
      return;
    }
    _refreshStatus();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.portSaved(parsed))));
  }
}

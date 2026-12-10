import 'package:material_ui/material_ui.dart';

import '../../../core/i18n/l10n.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_radii.dart';
import '../../../theme/app_typography.dart';

/// The answer to "finish and complete, or finish and leave it open?".
class FinishDecision {
  const FinishDecision({required this.complete, required this.remember});

  final bool complete;
  final bool remember;
}

/// Asks what finishing the running session means for [title].
Future<FinishDecision?> showFinishDecisionSheet(BuildContext context, {required String title}) {
  return showAppSheet<FinishDecision>(
    context: context,
    builder: (_) => _FinishDecisionSheet(title: title),
  );
}

class _FinishDecisionSheet extends StatefulWidget {
  const _FinishDecisionSheet({required this.title});

  final String title;

  @override
  State<_FinishDecisionSheet> createState() => _FinishDecisionSheetState();
}

class _FinishDecisionSheetState extends State<_FinishDecisionSheet> {
  bool _remember = false;

  void _choose(bool complete) {
    Navigator.of(context).pop(FinishDecision(complete: complete, remember: _remember));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = context.mc;
    return AppSheet(
      title: l10n.finishDecisionTitle(widget.title),
      subtitle: l10n.finishDecisionBody,
      children: [
        FilledButton.icon(
          onPressed: () => _choose(true),
          icon: const Icon(Icons.task_alt, size: 20),
          label: Text(l10n.finishAndComplete),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => _choose(false),
          icon: const Icon(Icons.pause_circle_outline, size: 20),
          label: Text(l10n.finishKeepOpen),
        ),
        const SizedBox(height: 6),
        InkWell(
          onTap: () => setState(() => _remember = !_remember),
          borderRadius: BorderRadius.circular(SundialRadii.md),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Row(
              children: [
                Checkbox(
                  value: _remember,
                  onChanged: (value) => setState(() => _remember = value ?? false),
                  visualDensity: VisualDensity.compact,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(l10n.finishRemember, style: SundialType.body(13, color: c.textSecondary)),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

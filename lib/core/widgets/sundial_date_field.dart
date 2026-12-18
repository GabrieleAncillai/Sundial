import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_radii.dart';
import '../../theme/app_typography.dart';
import '../../theme/sundial_style.dart';
import 'glass_kit.dart';
import 'sundial_field_clear.dart';
import 'sundial_field_label.dart';

/// A tappable date value with the shared input decoration.
///
/// The clear action lives in the decoration's suffix slot, so the field keeps
/// its width and the control stays inside the rounded frame. [onClear] is
/// optional: required dates simply omit it.
class SundialDateField extends StatefulWidget {
  const SundialDateField({
    super.key,
    required this.label,
    required this.valueLabel,
    required this.onTap,
    this.icon = Icons.event_outlined,
    this.onClear,
    this.clearTooltip,
  });

  final String label;
  final String valueLabel;
  final VoidCallback onTap;
  final IconData icon;
  final VoidCallback? onClear;
  final String? clearTooltip;

  @override
  State<SundialDateField> createState() => _SundialDateFieldState();
}

class _SundialDateFieldState extends State<SundialDateField> {
  final _focus = FocusNode();
  bool _focused = false;

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _handleTap() {
    if (_focus.canRequestFocus && !_focus.hasFocus) _focus.requestFocus();
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final style = context.style;
    if (style.isLiquid) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SundialFieldLabel(widget.label),
          Semantics(
            label: widget.label,
            value: widget.valueLabel,
            button: true,
            onTap: widget.onTap,
            excludeSemantics: true,
            child: InkWell(
              onTap: _handleTap,
              focusNode: _focus,
              onFocusChange: (focused) {
                if (focused != _focused && mounted) setState(() => _focused = focused);
              },
              borderRadius: BorderRadius.circular(16),
              child: GlassWell(
                radius: 16,
                focused: _focused,
                padding: const EdgeInsets.fromLTRB(16, 13, 10, 13),
                child: Row(
                  children: [
                    Icon(widget.icon, size: 20, color: c.textSecondary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        widget.valueLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: SundialType.body(14, weight: FontWeight.w700, color: c.text),
                      ),
                    ),
                    SundialFieldClearSlot(
                      visible: widget.onClear != null,
                      onPressed: widget.onClear,
                      tooltip: widget.clearTooltip,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SundialFieldLabel(widget.label),
        Semantics(
          label: widget.label,
          value: widget.valueLabel,
          button: true,
          onTap: widget.onTap,
          excludeSemantics: true,
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(SundialRadii.md),
            child: InputDecorator(
              decoration: InputDecoration(
                prefixIcon: Icon(widget.icon, size: 20),
                suffixIcon: Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: SundialFieldClearSlot(
                    visible: widget.onClear != null,
                    onPressed: widget.onClear,
                    tooltip: widget.clearTooltip,
                  ),
                ),
                suffixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
              ),
              child: Text(
                widget.valueLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: SundialType.body(14, weight: FontWeight.w700),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

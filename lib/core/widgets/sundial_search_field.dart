import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_radii.dart';
import '../../theme/app_typography.dart';
import '../../theme/sundial_style.dart';
import '../icons/aero_glyph.dart';
import 'glass_kit.dart';
import 'pressable.dart';
import 'sundial_field_clear.dart';

class SundialSearchField extends StatefulWidget {
  const SundialSearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
    this.autofocus = false,
    this.focusNode,
    this.onSubmitted,
    this.trailing,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  final bool autofocus;
  final FocusNode? focusNode;
  final ValueChanged<String>? onSubmitted;
  final Widget? trailing;

  @override
  State<SundialSearchField> createState() => _SundialSearchFieldState();
}

class _SundialSearchFieldState extends State<SundialSearchField> {
  late FocusNode _focus;
  bool _ownsFocus = false;

  @override
  void initState() {
    super.initState();
    _attachFocusNode();
  }

  void _attachFocusNode() {
    _ownsFocus = widget.focusNode == null;
    _focus = widget.focusNode ?? FocusNode();
    _focus.addListener(_handleFocusChange);
  }

  void _detachFocusNode() {
    _focus.removeListener(_handleFocusChange);
    if (_ownsFocus) _focus.dispose();
  }

  @override
  void didUpdateWidget(covariant SundialSearchField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.focusNode != oldWidget.focusNode) {
      _detachFocusNode();
      _attachFocusNode();
    }
  }

  @override
  void dispose() {
    _detachFocusNode();
    super.dispose();
  }

  void _handleFocusChange() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final style = context.style;
    final shape = BorderRadius.circular(style.isLiquid ? 16 : SundialRadii.pill);
    final row = Row(
      children: [
        AeroGlyph(icon: Icons.search, size: 18, color: c.textTertiary),
        const SizedBox(width: 10),
        Expanded(
          child: TextField(
            controller: widget.controller,
            focusNode: style.isLiquid ? _focus : widget.focusNode,
            autofocus: widget.autofocus,
            onChanged: widget.onChanged,
            onSubmitted: widget.onSubmitted,
            textInputAction: TextInputAction.search,
            style: SundialType.body(14, color: c.text),
            cursorColor: c.accent,
            decoration: InputDecoration(
              isCollapsed: true,
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              hintText: widget.hint,
              hintStyle: SundialType.body(14, color: c.textTertiary),
            ),
          ),
        ),
        SundialTextClear(
          controller: widget.controller,
          tooltip: MaterialLocalizations.of(context).deleteButtonTooltip,
          onCleared: () => widget.onChanged(''),
          padding: EdgeInsets.zero,
        ),
        if (widget.trailing != null) ...[const SizedBox(width: 4), widget.trailing!],
      ],
    );
    if (style.isLiquid) {
      return GlassWell(
        radius: 16,
        focused: _focus.hasFocus,
        padding: const EdgeInsets.only(left: 16, right: 6),
        child: SizedBox(height: 50, child: row),
      );
    }
    return Container(
      height: 50,
      padding: const EdgeInsets.only(left: 16, right: 6),
      decoration: BoxDecoration(
        color: style.hasFieldGradient ? null : c.surface,
        gradient: style.fieldGradient,
        borderRadius: shape,
        border: Border.all(color: style.hasFieldGradient ? style.rim : c.border),
        boxShadow: style.hasFieldGradient ? style.chromeShadows.take(1).toList() : null,
      ),
      foregroundDecoration: style.hasFieldGradient && style.gloss
          ? BoxDecoration(borderRadius: shape, gradient: style.glossGradient)
          : null,
      child: row,
    );
  }
}

/// A round action for the trailing edge of a [SundialSearchField].
///
/// Unlike [GlassIconButton], this action stays flat inside the field's frame so
/// the search stays one control instead of a field with a second raised button
/// stuck to it. [selected] marks an active filter; [badge] carries its count.
class SundialSearchAction extends StatelessWidget {
  const SundialSearchAction({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.selected = false,
    this.badge,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool selected;
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final style = context.style;
    final aero = style.hasFieldGradient;
    final liquid = style.isLiquid;
    return Tooltip(
      message: tooltip,
      child: Pressable(
        onTap: onTap,
        semanticButton: true,
        semanticLabel: tooltip,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: selected
                ? (style.hasSelectedGradient ? null : c.accentSoft)
                : (liquid
                      ? c.surface.withValues(alpha: 0.42)
                      : (aero ? c.surfaceHigh.withValues(alpha: 0.55) : c.surface)),
            gradient: selected ? style.selectedGradient : null,
            border: Border.all(
              color: selected
                  ? c.accent.withValues(alpha: 0.45)
                  : (aero ? c.border.withValues(alpha: 0.7) : c.border),
            ),
          ),
          foregroundDecoration: selected && style.hasSelectedGradient && style.gloss
              ? BoxDecoration(shape: BoxShape.circle, gradient: style.glossGradient)
              : null,
          child: Stack(
            alignment: Alignment.center,
            children: [
              AeroGlyph(
                icon: icon,
                size: 18,
                color: liquid && selected ? c.onAccent : (selected ? c.accent : c.textSecondary),
              ),
              if (badge != null) Positioned(top: 2, right: 2, child: badge!),
            ],
          ),
        ),
      ),
    );
  }
}

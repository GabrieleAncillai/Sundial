import 'package:material_ui/material_ui.dart';

import '../../theme/sundial_style.dart';
import 'glass_kit.dart';
import 'sundial_field_label.dart';

/// A text input with the same caption-above-control idiom as
/// [SundialSelectField]. The label stays outside the input, so a filled field
/// on a same-coloured surface never shows a punched-out floating-label notch.
class SundialTextField extends StatefulWidget {
  const SundialTextField({
    super.key,
    required this.label,
    this.controller,
    this.initialValue,
    this.hintText,
    this.helperText,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
    this.textInputAction,
    this.validator,
    this.onChanged,
    this.autofocus = false,
    this.enabled = true,
  }) : assert(controller == null || initialValue == null, 'Use either controller or initialValue.');

  final String label;
  final TextEditingController? controller;
  final String? initialValue;
  final String? hintText;
  final String? helperText;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final TextInputAction? textInputAction;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onChanged;
  final bool autofocus;
  final bool enabled;

  @override
  State<SundialTextField> createState() => _SundialTextFieldState();
}

class _SundialTextFieldState extends State<SundialTextField> {
  final _focus = FocusNode();
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_handleFocusChange);
  }

  @override
  void dispose() {
    _focus.removeListener(_handleFocusChange);
    _focus.dispose();
    super.dispose();
  }

  void _handleFocusChange() {
    final focused = _focus.hasFocus;
    if (focused != _focused && mounted) setState(() => _focused = focused);
  }

  @override
  Widget build(BuildContext context) {
    final style = context.style;
    final liquid = style.isLiquid;
    final field = TextFormField(
      controller: widget.controller,
      initialValue: widget.initialValue,
      autofocus: widget.autofocus,
      enabled: widget.enabled,
      keyboardType: widget.keyboardType,
      textCapitalization: widget.textCapitalization,
      textInputAction: widget.textInputAction,
      validator: widget.validator,
      onChanged: widget.onChanged,
      focusNode: liquid ? _focus : null,
      decoration: liquid
          ? InputDecoration(
              hintText: widget.hintText,
              helperText: widget.helperText,
              isDense: true,
              filled: false,
              contentPadding: EdgeInsets.zero,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              disabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              errorBorder: InputBorder.none,
              focusedErrorBorder: InputBorder.none,
            )
          : InputDecoration(hintText: widget.hintText, helperText: widget.helperText),
    );
    final content = liquid
        ? Semantics(
            label: widget.label,
            child: GlassWell(
              radius: 16,
              focused: _focused,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: field,
            ),
          )
        : Semantics(label: widget.label, child: field);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [SundialFieldLabel(widget.label), content],
    );
  }
}

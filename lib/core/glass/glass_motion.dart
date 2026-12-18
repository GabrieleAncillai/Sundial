import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

/// Motion vocabulary for Liquid Glass.
///
/// Named specs, never ad-hoc springs: leaving is faster than arriving and never
/// bounces, pressing is a quick settle, opening a panel is a soft overshoot.
class GlassMotion {
  GlassMotion._();

  /// A fingertip settle: fast, almost no overshoot.
  static const SpringDescription snappy = SpringDescription(mass: 1, stiffness: 640, damping: 38);

  /// A release: soft, slightly bouncy return.
  static const SpringDescription settle = SpringDescription(mass: 1, stiffness: 420, damping: 26);

  /// A panel or menu arriving with a little life.
  static const SpringDescription pop = SpringDescription(mass: 1, stiffness: 380, damping: 22);

  /// Artifact's jelly press depth.
  static const double pressScale = 0.945;

  static const Duration pressIn = Duration(milliseconds: 90);
  static const Duration pressOut = Duration(milliseconds: 340);

  /// A menu or popover opening.
  static const Duration unfold = Duration(milliseconds: 240);

  /// Folding away is faster than unfolding, and never bounces.
  static const Duration fold = Duration(milliseconds: 160);

  /// A sheet arriving.
  static const Duration sheetOpen = Duration(milliseconds: 320);
  static const Duration sheetClose = Duration(milliseconds: 220);

  /// Selection sliding between destinations.
  static const Duration slide = Duration(milliseconds: 280);

  static const Curve arrive = Curves.easeOutCubic;
  static const Curve leave = Curves.easeInCubic;

  /// Honour both performance mode and the platform's reduce-motion flag.
  static bool reduced(BuildContext context, {bool performanceMode = false}) =>
      performanceMode || MediaQuery.disableAnimationsOf(context);
}

/// A pressable whose press is a spring scale: it sinks under the finger and
/// eases back with a small overshoot, with one light haptic. No ripple.
class GlassPress extends StatefulWidget {
  const GlassPress({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scale = GlassMotion.pressScale,
    this.haptic = true,
    this.semanticLabel,
    this.semanticButton = true,
    this.semanticSelected,
    this.behavior = HitTestBehavior.opaque,
    this.enabled = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;
  final bool haptic;
  final String? semanticLabel;
  final bool semanticButton;
  final bool? semanticSelected;
  final HitTestBehavior behavior;
  final bool enabled;

  @override
  State<GlassPress> createState() => _GlassPressState();
}

class _GlassPressState extends State<GlassPress> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: GlassMotion.pressIn,
    value: 0,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _setPressed(bool pressed) {
    if (!widget.enabled) return;
    if (GlassMotion.reduced(context)) {
      _controller.value = pressed ? 1 : 0;
      return;
    }
    if (pressed) {
      _controller.animateTo(1, duration: GlassMotion.pressIn, curve: Curves.easeOut);
    } else {
      _controller.animateBack(0, duration: GlassMotion.pressOut, curve: Curves.easeOutBack);
    }
  }

  void _handleTap() {
    if (widget.haptic) HapticFeedback.lightImpact();
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    Widget child = AnimatedBuilder(
      animation: _controller,
      builder: (context, child) => Transform.scale(
        scale: 1 - (1 - widget.scale) * _controller.value,
        child: child,
      ),
      child: widget.child,
    );
    child = GestureDetector(
      behavior: widget.behavior,
      onTap: widget.enabled ? _handleTap : null,
      onTapDown: widget.enabled && widget.onTap != null ? (_) => _setPressed(true) : null,
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      onLongPress: widget.onLongPress == null
          ? null
          : () {
              if (widget.haptic) HapticFeedback.mediumImpact();
              _setPressed(false);
              widget.onLongPress!.call();
            },
      child: child,
    );
    final label = widget.semanticLabel;
    if (!widget.semanticButton && label == null) return child;
    return Semantics(
      button: widget.semanticButton,
      label: label,
      selected: widget.semanticSelected,
      enabled: widget.enabled,
      onTap: widget.onTap,
      child: ExcludeSemantics(excluding: label != null, child: child),
    );
  }
}

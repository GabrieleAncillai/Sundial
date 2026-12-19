import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/sundial_style.dart';
import '../icons/aero_glyph.dart';
import 'glass_kit.dart';

/// A tap target that responds like the reference rows: a small scale on press,
/// fast in and soft out.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scale = 0.965,
    this.semanticLabel,
    this.semanticButton = false,
    this.semanticSelected,
    this.behavior = HitTestBehavior.opaque,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;
  final String? semanticLabel;
  final bool semanticButton;
  final bool? semanticSelected;
  final HitTestBehavior behavior;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool value) {
    if (_down != value && mounted) setState(() => _down = value);
  }

  @override
  Widget build(BuildContext context) {
    if (context.style.isLiquid) {
      final scale = widget.scale == 0.965 ? GlassMotion.pressScale : widget.scale;
      return GlassPress(
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        scale: scale,
        semanticLabel: widget.semanticLabel,
        semanticButton: widget.semanticButton,
        semanticSelected: widget.semanticSelected,
        behavior: widget.behavior,
        child: widget.child,
      );
    }
    final reduce = MediaQuery.disableAnimationsOf(context);
    Widget child = AnimatedScale(
      scale: reduce ? 1 : (_down ? widget.scale : 1),
      duration: Duration(milliseconds: _down ? 90 : 260),
      curve: _down ? Curves.easeOut : Curves.easeOutBack,
      child: widget.child,
    );
    child = GestureDetector(
      behavior: widget.behavior,
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      onTapDown: widget.onTap == null ? null : (_) => _set(true),
      onTapUp: (_) => _set(false),
      onTapCancel: () => _set(false),
      child: child,
    );
    final label = widget.semanticLabel;
    if (label == null && !widget.semanticButton) return child;
    return Semantics(
      button: widget.semanticButton,
      label: label,
      selected: widget.semanticSelected,
      onTap: widget.onTap,
      child: ExcludeSemantics(excluding: label != null, child: child),
    );
  }
}

class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.tooltip,
    this.size = 40,
    this.badge,
    this.flat = false,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;
  final double size;
  final Widget? badge;

  /// Draws just the ink glyph with a 40 dp hit target, for buttons that live
  /// inside an already-glass bar (a glass circle inside glass is a bubble).
  final bool flat;

  @override
  Widget build(BuildContext context) {
    final button = context.style.isLiquid
        ? (flat ? _buildLiquidFlat(context) : _buildLiquid(context))
        : _buildFlat(context);
    final tip = tooltip;
    return tip == null ? button : Tooltip(message: tip, child: button);
  }

  Widget _buildLiquidFlat(BuildContext context) {
    final c = context.mc;
    return GlassPress(
      onTap: onTap,
      semanticLabel: tooltip,
      semanticButton: true,
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            AeroGlyph(
              icon: icon,
              size: size * 0.48,
              color: onTap == null ? c.textTertiary : c.text.withValues(alpha: 0.82),
            ),
            if (badge != null) Positioned(top: 2, right: 2, child: badge!),
          ],
        ),
      ),
    );
  }

  Widget _buildLiquid(BuildContext context) {
    final c = context.mc;
    final button = GlassPress(
      onTap: onTap,
      semanticLabel: tooltip,
      semanticButton: true,
      child: GlassSurface(
        spec: liquidGlassSpec(context, floating: true),
        radius: size / 2,
        blur: 10,
        child: SizedBox(
          width: size,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              AeroGlyph(icon: icon, size: size * 0.46, color: onTap == null ? c.textTertiary : c.text),
              if (badge != null) Positioned(top: 2, right: 2, child: badge!),
            ],
          ),
        ),
      ),
    );
    return button;
  }

  Widget _buildFlat(BuildContext context) {
    final c = context.mc;
    final style = context.style;
    final aero = style.hasChromeGradient;
    final button = Pressable(
      onTap: onTap,
      semanticLabel: tooltip,
      semanticButton: true,
      child: Container(
        width: size,
        height: size,
        decoration: aero
            ? BoxDecoration(
                shape: BoxShape.circle,
                gradient: style.chromeGradient,
                border: Border.all(color: style.rim),
                boxShadow: style.chromeShadows,
              )
            : BoxDecoration(
                shape: BoxShape.circle,
                color: c.surface,
                border: Border.all(color: c.border),
                boxShadow: [BoxShadow(color: c.shadow, blurRadius: 12, offset: const Offset(0, 4))],
              ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (aero && style.gloss)
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(shape: BoxShape.circle, gradient: style.glossGradient),
                  ),
                ),
              ),
            AeroGlyph(icon: icon, size: size * 0.46, color: onTap == null ? c.textTertiary : c.text),
            if (badge != null) Positioned(top: 2, right: 2, child: badge!),
          ],
        ),
      ),
    );
    return button;
  }
}

/// A compact pill button for filters and secondary actions.
class GlassPill extends StatelessWidget {
  const GlassPill({
    super.key,
    required this.child,
    required this.onTap,
    this.selected = false,
    this.height = 38,
    this.padding = const EdgeInsets.symmetric(horizontal: 14),
  });

  final Widget child;
  final VoidCallback onTap;
  final bool selected;
  final double height;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final style = context.style;
    final shape = BorderRadius.circular(height / 2);
    if (style.isLiquid) {
      final spec = liquidGlassSpec(context);
      final selectedWash = liquidTintedWash(spec, c.accent, alpha: 0.82);
      final restingWash = liquidTintedWash(spec, c.text, alpha: 0.05);
      return Pressable(
        onTap: onTap,
        semanticButton: true,
        child: GlassSurface(
          spec: spec,
          radius: height / 2,
          blur: 10,
          wash: selected ? selectedWash : restingWash,
          dim: Colors.transparent,
          child: SizedBox(
            height: height,
            child: Padding(
              padding: padding,
              child: Center(widthFactor: 1, heightFactor: 1, child: child),
            ),
          ),
        ),
      );
    }
    return Pressable(
      onTap: onTap,
      semanticButton: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        height: height,
        padding: padding,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected && !style.hasSelectedGradient
              ? c.accentSoft
              : (style.hasChromeGradient ? null : c.surface),
          gradient: selected ? style.selectedGradient : null,
          borderRadius: shape,
          border: Border.all(
            color: selected
                ? c.accent.withValues(alpha: style.hasSelectedGradient ? 0.46 : 0.5)
                : (style.hasSelectedGradient ? style.rim : c.border),
          ),
          boxShadow: selected && style.hasSelectedGradient && !style.performanceMode
              ? [
                  BoxShadow(
                    color: c.accent.withValues(alpha: 0.14),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        foregroundDecoration: selected && style.hasSelectedGradient && style.gloss
            ? BoxDecoration(borderRadius: shape, gradient: style.glossGradient)
            : null,
        child: child,
      ),
    );
  }
}

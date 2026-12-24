import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_radii.dart';
import '../../theme/app_typography.dart';
import '../../theme/sundial_style.dart';
import '../sound/sound_service.dart';
import 'glass_kit.dart';

class SundialSegment<T> {
  const SundialSegment({required this.value, required this.label, this.icon});

  final T value;
  final String label;
  final IconData? icon;
}

/// The reference pill segmented control. It keeps the selected state readable
/// without the heavy Material segment border. Aero gives the thumb a glossy
/// white-to-blue finish and the track a translucent glass tint; Liquid Glass
/// uses a glass track with a candy thumb sliding on the snappy spring.
class SundialSegmented<T> extends StatelessWidget {
  const SundialSegmented({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
    this.compact = false,
    this.silent = false,
  });

  final List<SundialSegment<T>> segments;
  final T selected;
  final ValueChanged<T> onChanged;
  final bool compact;

  /// Suppresses the selection cue when the caller previews its own sound, such
  /// as the sound-pack and alarm pickers.
  final bool silent;

  @override
  Widget build(BuildContext context) {
    if (context.style.isLiquid) {
      return _LiquidSegmented<T>(
        segments: segments,
        selected: selected,
        onChanged: onChanged,
        compact: compact,
        silent: silent,
      );
    }
    final c = context.mc;
    final style = context.style;
    final aero = style.hasSelectedGradient;
    final reduced = style.performanceMode;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: aero ? null : c.surfaceAlt,
        gradient: aero ? style.chromeGradient : null,
        borderRadius: BorderRadius.circular(SundialRadii.pill),
        border: Border.all(color: aero ? style.rim : c.border),
        boxShadow: aero && !reduced ? style.chromeShadows.take(1).toList() : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final segment in segments)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (!silent && segment.value != selected) playUiSound(context, UiSound.select);
                onChanged(segment.value);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 170),
                curve: Curves.easeOutCubic,
                padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 16, vertical: compact ? 7 : 9),
                decoration: BoxDecoration(
                  color: segment.value == selected && !aero ? c.surface : Colors.transparent,
                  gradient: segment.value == selected && aero ? style.selectedGradient : null,
                  borderRadius: BorderRadius.circular(SundialRadii.pill),
                  boxShadow: segment.value == selected
                      ? [
                          BoxShadow(color: c.shadow, blurRadius: 8, offset: const Offset(0, 2)),
                          if (aero && !reduced)
                            BoxShadow(color: c.accent.withValues(alpha: 0.12), blurRadius: 10),
                        ]
                      : null,
                ),
                // Border and inner highlight live in the foreground so they
                // never add decoration padding or shift the label.
                foregroundDecoration: segment.value == selected && aero
                    ? BoxDecoration(
                        borderRadius: BorderRadius.circular(SundialRadii.pill),
                        border: Border.all(color: c.accent.withValues(alpha: 0.38)),
                        gradient: style.glossGradient,
                      )
                    : null,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (segment.icon != null) ...[
                      Icon(
                        segment.icon,
                        size: 15,
                        color: segment.value == selected ? c.accent : c.textSecondary,
                      ),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      segment.label,
                      style: SundialType.label(
                        compact ? 11.5 : 12.5,
                        color: segment.value == selected ? c.text : c.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _LiquidSegmented<T> extends StatefulWidget {
  const _LiquidSegmented({
    required this.segments,
    required this.selected,
    required this.onChanged,
    required this.compact,
    required this.silent,
  });

  final List<SundialSegment<T>> segments;
  final T selected;
  final ValueChanged<T> onChanged;
  final bool compact;
  final bool silent;

  @override
  State<_LiquidSegmented<T>> createState() => _LiquidSegmentedState<T>();
}

class _LiquidSegmentedState<T> extends State<_LiquidSegmented<T>> {
  final _stackKey = GlobalKey();
  late List<GlobalKey> _keys = List<GlobalKey>.generate(
    widget.segments.length,
    (index) => GlobalKey(debugLabel: 'segment-$index'),
  );
  List<Rect> _rects = const <Rect>[];

  @override
  void didUpdateWidget(covariant _LiquidSegmented<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.segments.length != widget.segments.length) {
      _keys = List<GlobalKey>.generate(
        widget.segments.length,
        (index) => GlobalKey(debugLabel: 'segment-$index'),
      );
      _rects = const <Rect>[];
    }
  }

  void _scheduleMeasure() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final stackBox = _stackKey.currentContext?.findRenderObject() as RenderBox?;
      if (stackBox == null) return;
      final rects = <Rect>[];
      for (final key in _keys) {
        final box = key.currentContext?.findRenderObject() as RenderBox?;
        if (box == null) return;
        final offset = box.localToGlobal(Offset.zero, ancestor: stackBox);
        rects.add(offset & box.size);
      }
      if (_sameRects(rects, _rects)) return;
      setState(() => _rects = rects);
    });
  }

  bool _sameRects(List<Rect> a, List<Rect> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if ((a[i].left - b[i].left).abs() > 0.01 ||
          (a[i].top - b[i].top).abs() > 0.01 ||
          (a[i].width - b[i].width).abs() > 0.01 ||
          (a[i].height - b[i].height).abs() > 0.01) {
        return false;
      }
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final style = context.style;
    final spec = liquidGlassSpec(context);
    final reduced = style.performanceMode || MediaQuery.disableAnimationsOf(context);
    final insetWash = liquidTintedWash(spec, c.text, alpha: 0.05);
    final selectedIndex = widget.segments.indexWhere((segment) => segment.value == widget.selected);
    final rect = selectedIndex >= 0 && selectedIndex < _rects.length ? _rects[selectedIndex] : null;
    final shape = BorderRadius.circular(SundialRadii.pill);
    final thumb = rect == null
        ? null
        : GlassSpringValue(
            value: rect.left,
            reduced: reduced,
            builder: (context, left, _) => GlassSpringValue(
              value: rect.width,
              reduced: reduced,
              builder: (context, width, _) => Positioned(
                left: left,
                top: rect.top,
                width: width,
                height: rect.height,
                child: Container(
                  key: const ValueKey('segmented-thumb'),
                  decoration: BoxDecoration(
                    gradient: style.selectedGradient ?? LinearGradient(colors: <Color>[c.accent, c.accent]),
                    borderRadius: shape,
                    border: Border.all(color: style.highlight.withValues(alpha: 0.50)),
                    boxShadow: reduced
                        ? null
                        : <BoxShadow>[
                            BoxShadow(
                              color: c.accent.withValues(alpha: 0.20),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                  ),
                  foregroundDecoration: style.gloss && style.glossGradient != null
                      ? BoxDecoration(borderRadius: shape, gradient: style.glossGradient)
                      : null,
                ),
              ),
            ),
          );
    _scheduleMeasure();
    return GlassSurface(
      spec: spec,
      radius: SundialRadii.pill,
      blur: 10,
      wash: insetWash,
      dim: Colors.transparent,
      padding: const EdgeInsets.all(3),
      child: Stack(
        key: _stackKey,
        children: [
          ?thumb,
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < widget.segments.length; i++)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    final segment = widget.segments[i];
                    if (!widget.silent && segment.value != widget.selected) {
                      playUiSound(context, UiSound.select);
                    }
                    widget.onChanged(segment.value);
                  },
                  child: Container(
                    key: _keys[i],
                    padding: EdgeInsets.symmetric(
                      horizontal: widget.compact ? 12 : 16,
                      vertical: widget.compact ? 7 : 9,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // ignore: use_null_aware_elements
                        if (widget.segments[i].icon != null) ...[
                          Icon(
                            widget.segments[i].icon,
                            size: 15,
                            color: selectedIndex == i ? c.onAccent : c.textSecondary,
                          ),
                          const SizedBox(width: 6),
                        ],
                        Text(
                          widget.segments[i].label,
                          style: SundialType.label(
                            widget.compact ? 11.5 : 12.5,
                            color: selectedIndex == i ? c.onAccent : c.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sundial_core/sundial_core.dart';

import '../../../theme/sundial_style.dart';
import 'all_day_chip.dart';

/// A single-row horizontal shelf of all-day chips above the Plan day lane.
///
/// The vertical drum this replaces was readable, but it reserved a large fixed
/// stage on a phone and could hard-cut into the hour lane. One row of the old
/// quiet chips gives that height back. After a direct drag or fling the shelf
/// settles onto the nearest chip edge, so it always comes to rest with a whole
/// chip at the leading edge; a wheel is left where it lands. The end fade
/// grows out of the scroll position instead of blinking on.
///
/// The caller keys this widget by the selected day, so a day change starts at
/// the leading edge with a fresh entrance instead of inheriting the previous
/// day's offset.
class AllDayRail extends StatefulWidget {
  const AllDayRail({super.key, required this.entries, required this.spaces, this.onOpen})
    : assert(entries.length > 0);

  final List<EntryOccurrence> entries;
  final List<Space> spaces;

  /// Opens a chip. Null renders the rail read-only.
  final ValueChanged<EntryOccurrence>? onOpen;

  @override
  State<AllDayRail> createState() => _AllDayRailState();
}

class _AllDayRailState extends State<AllDayRail> with SingleTickerProviderStateMixin {
  static const _gap = 7.0;
  static const _fadeWidth = 18.0;
  static const _fadeRamp = 12.0;
  static const _settleDuration = Duration(milliseconds: 210);
  static const _entranceDuration = Duration(milliseconds: 280);
  static const _stagger = 0.06;
  static const _chipTravel = 8.0;

  final _scroll = ScrollController();
  final _viewportKey = GlobalKey();
  final _chipKeys = <String, GlobalKey>{};

  late final AnimationController _enter;
  final _pointers = <int>{};
  bool _entered = false;
  bool _measuring = false;
  bool _dragScroll = false;
  bool _settleScheduled = false;
  double _maxExtent = 0;
  List<double> _boundaries = const [];

  bool get _pointerDown => _pointers.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _enter = AnimationController(vsync: this, duration: _entranceDuration);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_entered) return;
    _entered = true;
    if (context.reducedEffects) {
      _enter.value = 1;
    } else {
      _enter.forward(from: 0);
    }
  }

  @override
  void didUpdateWidget(covariant AllDayRail oldWidget) {
    super.didUpdateWidget(oldWidget);
    final keys = {for (final entry in widget.entries) allDayOccurrenceKey(entry)};
    _chipKeys.removeWhere((key, _) => !keys.contains(key));
  }

  @override
  void dispose() {
    _scroll.dispose();
    _enter.dispose();
    super.dispose();
  }

  void _scheduleMeasure() {
    if (_measuring) return;
    _measuring = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _measuring = false;
      if (!mounted || !_scroll.hasClients) return;
      final next = _scroll.position.maxScrollExtent;
      final viewport = _viewportKey.currentContext?.findRenderObject();
      final boundaries = <double>[];
      if (viewport is RenderBox && viewport.hasSize) {
        for (var index = 0; index < widget.entries.length; index++) {
          final entry = widget.entries[index];
          final box = _chipKeys[allDayOccurrenceKey(entry)]?.currentContext?.findRenderObject();
          if (box is! RenderBox || !box.attached || !box.hasSize) continue;
          final dx = box.localToGlobal(Offset.zero, ancestor: viewport).dx;
          boundaries.add(dx + _scroll.offset + (index == 0 ? 0 : _gap));
        }
        boundaries.sort();
      }
      final extentChanged = (next - _maxExtent).abs() >= 0.5;
      final boundariesChanged = !_sameBoundaries(boundaries, _boundaries);
      if (!extentChanged && !boundariesChanged) return;
      setState(() {
        _maxExtent = next;
        _boundaries = boundaries;
      });
    });
  }

  bool _sameBoundaries(List<double> a, List<double> b) {
    if (a.length != b.length) return false;
    for (var index = 0; index < a.length; index++) {
      if ((a[index] - b[index]).abs() >= 0.5) return false;
    }
    return true;
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    // Horizontal trackpad/mouse input already reaches the scroll view.
    if (event.scrollDelta.dx != 0) return;
    final delta = event.scrollDelta.dy;
    if (delta == 0 || !_scroll.hasClients || _maxExtent <= 0.5) return;
    // Scrollable flips the axis itself for Shift+wheel; claiming it here would
    // move the shelf twice.
    if (HardwareKeyboard.instance.isShiftPressed) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (event) {
      (event as PointerScrollEvent).respond(allowPlatformDefault: false);
      if (!_scroll.hasClients) return;
      _scroll.position.pointerScroll(delta);
    });
  }

  bool _onScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    if (notification is ScrollStartNotification && notification.dragDetails != null) {
      _dragScroll = true;
    } else if (notification is ScrollEndNotification) {
      final fromDrag = _dragScroll;
      _dragScroll = false;
      if (fromDrag) _queueSettle();
    }
    return false;
  }

  /// A ScrollEnd is dispatched from inside `beginActivity`, so starting the
  /// settle there would be overwritten by the activity that is already
  /// ending. Defer it one microtask.
  void _queueSettle() {
    if (_settleScheduled) return;
    _settleScheduled = true;
    scheduleMicrotask(() {
      _settleScheduled = false;
      _settle();
    });
  }

  /// Pulls a resting drag onto the nearest chip edge. Chips are capped below
  /// the rail width, so the aligned chip is whole; wheel input never reaches
  /// here and keeps its free position.
  void _settle() {
    if (!mounted || !_scroll.hasClients || _pointerDown || _enter.isAnimating) return;
    final position = _scroll.position;
    if (position.isScrollingNotifier.value) return;
    final max = position.maxScrollExtent;
    if (max <= 0.5 || _boundaries.isEmpty) return;

    final offset = position.pixels;
    double? target;
    var best = double.infinity;

    void consider(double boundary) {
      final clamped = boundary.clamp(0.0, max);
      final distance = (clamped - offset).abs();
      if (distance < best) {
        best = distance;
        target = clamped;
      }
    }

    consider(0);
    consider(max);
    for (final boundary in _boundaries) {
      consider(boundary);
    }

    final destination = target;
    if (destination == null || (destination - offset).abs() < 0.5) return;
    if (context.reducedEffects) {
      position.jumpTo(destination);
      return;
    }
    _scroll.animateTo(destination, duration: _settleDuration, curve: Curves.easeOutCubic);
  }

  GlobalKey _chipKey(EntryOccurrence entry) =>
      _chipKeys.putIfAbsent(allDayOccurrenceKey(entry), () => GlobalKey());

  String? _spaceName(EntryOccurrence entry) {
    for (final space in widget.spaces) {
      if (space.id == entry.entry.spaceId) return space.name;
    }
    return null;
  }

  Widget _slot(int index, double maxChipWidth) {
    final entry = widget.entries[index];
    final occurrenceKey = allDayOccurrenceKey(entry);
    return Padding(
      key: _chipKey(entry),
      padding: EdgeInsets.only(left: index == 0 ? 0 : _gap),
      child: _enterChip(
        index,
        AllDayChip(
          key: ValueKey('day-all-day-$occurrenceKey'),
          occurrence: entry,
          spaceName: _spaceName(entry),
          maxWidth: maxChipWidth,
          onTap: widget.onOpen == null ? null : () => widget.onOpen!(entry),
        ),
      ),
    );
  }

  Widget _enterChip(int index, Widget child) {
    if (context.reducedEffects || _enter.isCompleted) return child;
    final start = math.min(index * _stagger, 0.42);
    const span = 0.58;
    return AnimatedBuilder(
      animation: _enter,
      child: child,
      builder: (context, child) {
        final t = ((_enter.value - start) / span).clamp(0.0, 1.0);
        final eased = Curves.easeOutCubic.transform(t);
        return Opacity(
          opacity: eased,
          child: Transform.translate(offset: Offset((1 - eased) * _chipTravel, 0), child: child),
        );
      },
    );
  }

  Widget _endFade(Widget child) {
    if (_maxExtent <= 0.5) return child;
    final offset = _scroll.hasClients ? _scroll.offset : 0.0;
    var nearestEdge = double.infinity;
    for (final boundary in _boundaries) {
      final distance = (boundary - offset).abs();
      if (distance < nearestEdge) nearestEdge = distance;
    }
    // Keep the aligned chip readable at rest; fade the left only while the
    // leading edge is cutting through a chip. The 1 dp dead band absorbs
    // rounding between the measured edge and the settled offset.
    final left = ((nearestEdge - 1) / 7).clamp(0.0, 1.0);
    final right = ((_maxExtent - offset) / _fadeRamp).clamp(0.0, 1.0);
    return ShaderMask(
      key: const ValueKey('all-day-rail-fade'),
      blendMode: BlendMode.dstIn,
      shaderCallback: (rect) {
        if (rect.width <= 0) {
          return const LinearGradient(colors: [Colors.white, Colors.white]).createShader(rect);
        }
        final edge = math.min(_fadeWidth / rect.width, 0.22);
        final leftStop = left <= 0 ? 0.0001 : edge * left;
        final rightStop = right <= 0 ? 0.9999 : 1 - edge * right;
        return LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: const [Colors.transparent, Colors.white, Colors.white, Colors.transparent],
          stops: [0, leftStop, rightStop, 1],
        ).createShader(rect);
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.entries.isEmpty) return const SizedBox.shrink();
    _scheduleMeasure();

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite ? constraints.maxWidth : 320.0;
        final maxChipWidth = math.min(width * 0.78, 440.0);
        final rail = SizedBox(
          key: _viewportKey,
          width: width,
          child: Listener(
            onPointerDown: (event) => _pointers.add(event.pointer),
            onPointerUp: (event) => _pointers.remove(event.pointer),
            onPointerCancel: (event) => _pointers.remove(event.pointer),
            onPointerSignal: _onPointerSignal,
            child: NotificationListener<ScrollNotification>(
              onNotification: _onScrollNotification,
              child: SingleChildScrollView(
                key: const ValueKey('all-day-rail-scroll'),
                controller: _scroll,
                scrollDirection: Axis.horizontal,
                physics: _maxExtent > 0.5
                    ? const ClampingScrollPhysics()
                    : const NeverScrollableScrollPhysics(),
                child: Row(
                  children: [
                    for (var index = 0; index < widget.entries.length; index++) _slot(index, maxChipWidth),
                  ],
                ),
              ),
            ),
          ),
        );

        return MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: SizedBox(
            key: const ValueKey('all-day-rail'),
            width: width,
            child: AnimatedBuilder(
              animation: _scroll,
              child: rail,
              builder: (context, child) => _endFade(child!),
            ),
          ),
        );
      },
    );
  }
}

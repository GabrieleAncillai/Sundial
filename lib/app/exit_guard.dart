import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show AppExitResponse, FrameTiming, PlatformDispatcher;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Holds a Linux process exit until the last frame has been rasterized.
///
/// The Linux embedder returns from `g_application_run` and lets libc run the
/// GL driver's exit handlers while the raster thread can still be inside the
/// driver. Mesa occasionally crashes in that race when the window closes.
/// Stopping every ticker and waiting for `FrameTiming` to report the last
/// produced frame removes the in-flight GL work before the exit proceeds.
///
/// See flutter/flutter#132404 and flutter/flutter#189379. Other platforms
/// pass straight through.
class SundialExitGuard extends StatefulWidget {
  const SundialExitGuard({super.key, required this.child});

  final Widget child;

  @override
  State<SundialExitGuard> createState() => _SundialExitGuardState();
}

class _SundialExitGuardState extends State<SundialExitGuard> {
  // Matches the bounded wait measured in flutter/flutter#132404. Waiting is
  // only necessary while something is animating; an idle app exits at once.
  static const _budget = Duration(milliseconds: 1100);

  AppLifecycleListener? _listener;
  Completer<void>? _timings;
  int _lastRasterized = -1;
  bool _exiting = false;

  bool get _isLinux => defaultTargetPlatform == TargetPlatform.linux;

  @override
  void initState() {
    super.initState();
    if (!_isLinux) return;
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
    _listener = AppLifecycleListener(onExitRequested: _onExitRequested);
  }

  @override
  void dispose() {
    _listener?.dispose();
    if (_isLinux) SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    super.dispose();
  }

  void _onTimings(List<FrameTiming> timings) {
    for (final timing in timings) {
      _lastRasterized = math.max(_lastRasterized, timing.frameNumber);
    }
    final waiter = _timings;
    _timings = null;
    waiter?.complete();
  }

  Future<AppExitResponse> _onExitRequested() async {
    final binding = SchedulerBinding.instance;
    if (binding.transientCallbackCount == 0 && !binding.hasScheduledFrame) {
      return AppExitResponse.exit;
    }

    final watch = Stopwatch()..start();
    if (mounted && !_exiting) setState(() => _exiting = true);

    try {
      // Stop every ticker first; the next frame is the one that drains the
      // raster work still queued from the animations that were running.
      await binding.endOfFrame.timeout(_remaining(watch));
      while (PlatformDispatcher.instance.frameData.frameNumber > _lastRasterized) {
        final remaining = _remaining(watch);
        if (remaining == Duration.zero) break;
        final waiter = _timings ??= Completer<void>();
        await waiter.future.timeout(remaining);
      }
    } on TimeoutException {
      // The budget bounds the wait. A slow frame must delay the close, but it
      // must never hang it.
    }
    return AppExitResponse.exit;
  }

  Duration _remaining(Stopwatch watch) {
    final left = _budget - watch.elapsed;
    return left.isNegative ? Duration.zero : left;
  }

  @override
  Widget build(BuildContext context) => TickerMode(enabled: !_exiting, child: widget.child);
}

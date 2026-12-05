import 'dart:ui' show AppExitResponse, FrameTiming;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/app/exit_guard.dart';

FrameTiming _timing(int frameNumber) => FrameTiming(
  vsyncStart: 0,
  buildStart: 0,
  buildFinish: 0,
  rasterStart: 0,
  rasterFinish: 0,
  rasterFinishWallTime: 0,
  frameNumber: frameNumber,
);

void main() {
  testWidgets('Linux exit stops tickers and waits for the last rasterized frame', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: SundialExitGuard(child: SizedBox.expand()),
      ),
    );

    // Make the guard believe a frame is in flight, as it is when the window is
    // closed during the Aero background animation.
    tester.binding.scheduleFrame();
    final exit = WidgetsBinding.instance.handleRequestAppExit();
    await tester.pump();

    expect(find.byWidgetPredicate((widget) => widget is TickerMode && !widget.enabled), findsOneWidget);

    final frameNumber = tester.binding.platformDispatcher.frameData.frameNumber;
    tester.binding.platformDispatcher.onReportTimings!([_timing(frameNumber)]);

    expect(await exit, AppExitResponse.exit);
  });

  testWidgets('an idle Linux app exits immediately', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: SundialExitGuard(child: SizedBox.expand()),
      ),
    );

    expect(await WidgetsBinding.instance.handleRequestAppExit(), AppExitResponse.exit);
  });

  testWidgets('other platforms pass the exit through without muting', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: SundialExitGuard(child: SizedBox.expand()),
      ),
    );
    tester.binding.scheduleFrame();

    expect(await WidgetsBinding.instance.handleRequestAppExit(), AppExitResponse.exit);
    expect(find.byWidgetPredicate((widget) => widget is TickerMode && !widget.enabled), findsNothing);
  });
}

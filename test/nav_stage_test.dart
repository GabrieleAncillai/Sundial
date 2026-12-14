import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/core/widgets/sundial_nav_bar.dart';
import 'package:sundial/core/widgets/sundial_shelf.dart';
import 'package:sundial/core/widgets/sundial_nav_stage.dart';
import 'package:sundial/theme/app_theme.dart';
import 'package:sundial/theme/sundial_style.dart';

void main() {
  const items = <SundialNavItem>[
    (icon: Icons.today_outlined, selectedIcon: Icons.today, label: 'Today'),
    (icon: Icons.work_outline, selectedIcon: Icons.work, label: 'Work'),
  ];

  Widget host({
    required Widget child,
    SundialVisualStyle visualStyle = SundialVisualStyle.aero,
    Brightness brightness = Brightness.dark,
    double top = 0,
  }) => MaterialApp(
    theme: SundialTheme.forStyle(visualStyle, brightness),
    home: MediaQuery(
      data: MediaQueryData(padding: EdgeInsets.only(top: top, bottom: 24)),
      child: Scaffold(body: child),
    ),
  );

  testWidgets('the phone stage runs the page behind the shelf and clears it through padding', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    double? published;
    await tester.pumpWidget(
      host(
        child: SundialNavStage(
          navBar: SundialNavBar(index: 0, onSelected: (_) {}, items: items),
          child: Builder(
            builder: (context) {
              published = MediaQuery.paddingOf(context).bottom;
              return const SizedBox.expand(key: Key('page'));
            },
          ),
        ),
      ),
    );

    // Tabs add this to their own bottom padding, so the last row never sticks
    // under the floating shelf.
    expect(published, SundialNavBar.height + SundialNavBar.bottomGap + 24);

    // The page keeps the full stage height instead of stopping on a hard line.
    expect(tester.getRect(find.byKey(const Key('page'))).bottom, 800);

    final bar = tester.getRect(find.byType(SundialNavBar));
    expect(bar.bottom, 800 - SundialNavBar.bottomGap - 24);
    expect(bar.top, 800 - published!);
  });

  testWidgets('the phone stage publishes the header height and floats the header', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    EdgeInsets? published;
    await tester.pumpWidget(
      host(
        top: 24,
        child: SundialNavStage(
          header: const SizedBox(height: 88, key: Key('header')),
          headerHeight: 88,
          navBar: SundialNavBar(index: 0, onSelected: (_) {}, items: items),
          child: Builder(
            builder: (context) {
              published = MediaQuery.paddingOf(context);
              return const SizedBox.expand(key: Key('page'));
            },
          ),
        ),
      ),
    );

    // The header owns the status-bar inset and starts at the physical top, so
    // its blur can run under the status bar. Tabs add the published top
    // padding to their scroll padding, keeping the first row clear while the
    // page itself still runs to the top edge.
    expect(published!.top, 88);
    expect(tester.getRect(find.byKey(const Key('page'))).top, 0);
    expect(tester.getRect(find.byKey(const Key('page'))).bottom, 800);

    final header = tester.getRect(find.byKey(const Key('header')));
    expect(header.top, 0);
    expect(header.height, 88);
  });

  testWidgets('both styles frost the shelf, performance mode keeps it solid', (tester) async {
    for (final visualStyle in SundialVisualStyle.values) {
      await tester.pumpWidget(
        host(
          visualStyle: visualStyle,
          child: SundialNavBar(index: 0, onSelected: (_) {}, items: items),
        ),
      );
      // MaterialApp animates between themes, and the style extension changes at
      // the midpoint; let it settle before reading the material.
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: find.byType(SundialNavBar), matching: find.byType(BackdropFilter)),
        findsOneWidget,
        reason: '${visualStyle.name} shelf frosts the page behind it',
      );
    }

    await tester.pumpWidget(
      MaterialApp(
        theme: SundialTheme.forStyle(SundialVisualStyle.aero, Brightness.dark, performanceMode: true),
        home: Scaffold(
          body: SundialNavBar(index: 0, onSelected: (_) {}, items: items),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(BackdropFilter), findsNothing);
  });

  testWidgets('taps fall through the page edge but not through the shelf', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    var taps = 0;
    var barTaps = 0;
    await tester.pumpWidget(
      host(
        child: SundialNavStage(
          navBar: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => barTaps++,
            child: const SizedBox(height: SundialNavBar.height),
          ),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => taps++,
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );

    // Just above the shelf the page still receives the tap.
    await tester.tapAt(const Offset(180, 680));
    await tester.pump();
    expect(taps, 1);
    expect(barTaps, 0);

    // The shelf itself stays on top of the page.
    await tester.tapAt(const Offset(180, 800 - SundialNavBar.bottomGap - 24 - SundialNavBar.height / 2));
    await tester.pump();
    expect(taps, 1);
    expect(barTaps, 1);
  });

  test('the shelves are translucent, performance mode is solid', () {
    final aeroShelf = navShelfGradient(SundialStyle.aero(Brightness.dark));
    expect(aeroShelf, isA<LinearGradient>());
    expect((aeroShelf! as LinearGradient).colors.every((color) => color.a < 0.5), isTrue);

    // Classic paints a colour instead of a gradient, but it is translucent too.
    final classic = SundialStyle.classic(Brightness.dark);
    expect(classic.navSurfaceOpacity, lessThan(1));
    expect(navShelfGradient(classic), isNull);

    final aeroReduced = SundialStyle.aero(Brightness.dark, performanceMode: true);
    expect(aeroReduced.navSurfaceOpacity, 1);
    expect(aeroReduced.navBlur, 0);
    expect(SundialStyle.classic(Brightness.dark, performanceMode: true).navBlur, 0);
  });
}

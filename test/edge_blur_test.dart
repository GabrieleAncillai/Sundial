import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/core/settings_scope.dart';
import 'package:sundial/core/widgets/edge_blur.dart';
import 'package:sundial/models/app_settings.dart';
import 'package:sundial/theme/app_theme.dart';
import 'package:sundial/theme/sundial_style.dart';

void main() {
  Widget host(
    Widget child, {
    SundialVisualStyle visualStyle = SundialVisualStyle.aero,
    AppSettings settings = const AppSettings(),
  }) => AppSettingsScope(
    settings: settings,
    child: MaterialApp(
      theme: SundialTheme.forStyle(visualStyle, Brightness.dark),
      home: Scaffold(body: child),
    ),
  );

  BoxDecoration shadeOf(WidgetTester tester) {
    final box = tester.widget<DecoratedBox>(
      find.descendant(of: find.byType(EdgeBlur), matching: find.byType(DecoratedBox)).last,
    );
    return box.decoration as BoxDecoration;
  }

  testWidgets('the band shades the edge and lets taps and scrolls through', (tester) async {
    tester.view.physicalSize = const Size(360, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    var taps = 0;
    await tester.pumpWidget(
      host(
        Stack(
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => taps++,
              child: const SizedBox.expand(key: Key('page')),
            ),
            const Align(alignment: Alignment.topCenter, child: EdgeBlur(height: 64, sigma: 14)),
          ],
        ),
      ),
    );

    final gradient = shadeOf(tester).gradient! as LinearGradient;
    expect(gradient.begin, Alignment.topCenter);
    expect(gradient.end, Alignment.bottomCenter);
    expect(gradient.colors.first.a, closeTo(0.82, 0.001));
    expect(gradient.colors.last.a, 0);

    // Chrome floats over the page: the band must not eat a tap.
    await tester.tapAt(const Offset(180, 4));
    await tester.pump();
    expect(taps, 1);
  });

  testWidgets('a bottom band mirrors the fade', (tester) async {
    await tester.pumpWidget(host(const Align(child: EdgeBlur(top: false, height: 48))));

    final gradient = shadeOf(tester).gradient! as LinearGradient;
    expect(gradient.begin, Alignment.bottomCenter);
    expect(gradient.end, Alignment.topCenter);
    expect(gradient.colors.first.a, closeTo(0.82, 0.001));
  });

  testWidgets('every visual style resolves the page colour, including OLED and custom', (tester) async {
    for (final visualStyle in SundialVisualStyle.values) {
      await tester.pumpWidget(host(const EdgeBlur(height: 64), visualStyle: visualStyle));
      await tester.pumpAndSettle();
      expect(
        shadeOf(tester).gradient!.colors.first.a,
        greaterThan(0.5),
        reason: '${visualStyle.name} hides the clipped edge',
      );
    }

    final cases = <(AppSettings, Color)>[
      (const AppSettings(backgroundStyle: SundialBackgroundStyle.oled), Colors.black),
      (
        const AppSettings(backgroundStyle: SundialBackgroundStyle.custom, backgroundCustomColor: 0xFF123456),
        const Color(0xFF123456),
      ),
    ];
    for (final (settings, expected) in cases) {
      await tester.pumpWidget(host(const EdgeBlur(height: 64), settings: settings));
      await tester.pumpAndSettle();
      expect(shadeOf(tester).gradient!.colors.first, expected.withValues(alpha: 0.82));
    }
  });

  testWidgets('performance mode keeps the shade and skips the backdrop filter', (tester) async {
    await tester.pumpWidget(host(const EdgeBlur(height: 64)));
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byType(EdgeBlur), matching: find.byType(BackdropFilter)), findsWidgets);

    await tester.pumpWidget(host(const EdgeBlur(height: 64, blur: false)));
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byType(EdgeBlur), matching: find.byType(BackdropFilter)), findsNothing);
    expect(shadeOf(tester).gradient, isNotNull);
  });
}

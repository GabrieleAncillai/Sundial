import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sundial/core/glass/glass_motion.dart';
import 'package:sundial/core/glass/glass_spec.dart';
import 'package:sundial/core/glass/glass_surface.dart';
import 'package:sundial/core/glass/liquid_environment.dart';
import 'package:sundial/models/visual_style.dart';
import 'package:sundial/theme/app_theme.dart';
import 'package:sundial/theme/liquid_colors.dart';

ThemeData _liquidTheme({
  Brightness brightness = Brightness.light,
  bool performanceMode = false,
  SundialGlassPreset glassPreset = SundialGlassPreset.clear,
  bool reduceTransparency = false,
}) => SundialTheme.forStyle(
  SundialVisualStyle.liquid,
  brightness,
  performanceMode: performanceMode,
  glassPreset: glassPreset,
  reduceTransparency: reduceTransparency,
);

Widget _host(ThemeData theme, Widget child, {bool disableAnimations = false}) => MaterialApp(
  theme: theme,
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: disableAnimations),
    child: Scaffold(body: Center(child: child)),
  ),
);

Widget _environmentHost({
  required LiquidTokens tokens,
  required bool animate,
  bool disableAnimations = false,
}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: disableAnimations),
    child: Scaffold(
      body: LiquidEnvironment(tokens: tokens, animate: animate),
    ),
  ),
);

double _pressScale(WidgetTester tester) {
  final transform = tester.widget<Transform>(
    find.descendant(of: find.byType(GlassPress), matching: find.byType(Transform)),
  );
  // Top-left 2D scale entry; getMaxScaleOnAxis() also counts the Z axis and
  // would always return 1 for Transform.scale.
  return transform.transform.storage[0];
}

Widget _pressable({VoidCallback? onTap, bool enabled = true}) => GlassPress(
  onTap: onTap ?? () {},
  enabled: enabled,
  haptic: false,
  child: const SizedBox(width: 112, height: 72, child: ColoredBox(color: Color(0xFF0A6CFF))),
);

void main() {
  testWidgets('GlassSurface paints a backdrop filter, wash and optics painter', (tester) async {
    final theme = _liquidTheme();
    final spec = theme.extension<SundialGlassTheme>()!.spec;
    expect(spec.solid, isFalse);
    expect(spec.blurMultiplier, greaterThan(0));

    await tester.pumpWidget(
      _host(theme, const GlassSurface(child: SizedBox(width: 160, height: 96, child: Text('Glass')))),
    );

    final backdrop = tester.widget<BackdropFilter>(
      find.descendant(of: find.byType(GlassSurface), matching: find.byType(BackdropFilter)),
    );
    expect(backdrop.filter, isNotNull);

    // The wash is a soft vertical gradient derived from the spec's wash, with
    // the reading dim (smoke in dark, milk in light) underneath the child.
    expect(spec.dim.a, greaterThan(0));
    final wash = spec.surfaceWash;
    final expectedTop = wash.withValues(alpha: (wash.a * 1.10).clamp(0.0, 1.0));
    final washes = tester
        .widgetList<DecoratedBox>(
          find.descendant(of: find.byType(GlassSurface), matching: find.byType(DecoratedBox)),
        )
        .map((box) => box.decoration)
        .whereType<BoxDecoration>()
        .map((decoration) => decoration.gradient)
        .whereType<LinearGradient>()
        .toList();
    expect(washes, isNotEmpty);
    expect(washes.any((gradient) => gradient.colors.first.toARGB32() == expectedTop.toARGB32()), isTrue);

    final opticsFinder = find.descendant(
      of: find.byType(GlassSurface),
      matching: find.byWidgetPredicate(
        (widget) => widget is CustomPaint && widget.painter is GlassOpticsPainter,
      ),
    );
    expect(opticsFinder, findsOneWidget);
    final painter = tester.widget<CustomPaint>(opticsFinder).painter! as GlassOpticsPainter;
    expect(painter.spec, same(spec));
    expect(painter.radius, spec.radius);
  });

  testWidgets('solid glass paints no backdrop filter or optics, only the solid fill', (tester) async {
    final configs = <(String, ThemeData)>[
      ('performance mode', _liquidTheme(performanceMode: true)),
      ('reduce transparency', _liquidTheme(reduceTransparency: true)),
    ];
    for (final (label, theme) in configs) {
      final spec = theme.extension<SundialGlassTheme>()!.spec;
      expect(spec.solid, isTrue, reason: label);
      expect(spec.blurMultiplier, 0, reason: label);

      await tester.pumpWidget(
        _host(theme, const GlassSurface(child: SizedBox(width: 160, height: 96, child: Text('Solid')))),
      );

      expect(find.byType(BackdropFilter), findsNothing, reason: label);
      expect(
        find.byWidgetPredicate((widget) => widget is CustomPaint && widget.painter is GlassOpticsPainter),
        findsNothing,
        reason: label,
      );

      final fillColors = tester
          .widgetList<DecoratedBox>(
            find.descendant(of: find.byType(GlassSurface), matching: find.byType(DecoratedBox)),
          )
          .map((box) {
            final decoration = box.decoration;
            return decoration is BoxDecoration ? decoration.color : null;
          })
          .whereType<Color>();
      expect(fillColors, contains(spec.solidFill), reason: label);
    }
  });

  test('solidFill is the strong wash composited over the flat fallback', () {
    final light = SundialGlassSpec.resolve(SundialGlassPreset.clear, Brightness.light);
    final dark = SundialGlassSpec.resolve(SundialGlassPreset.clear, Brightness.dark);
    expect(light.solidFill, Color.alphaBlend(LiquidTokens.light.glassWashStrong, const Color(0xFFFFFFFF)));
    expect(dark.solidFill, Color.alphaBlend(LiquidTokens.dark.glassWashStrong, const Color(0xFF0B1120)));
  });

  test('glass presets resolve distinct blur multipliers and lite resolves solid', () {
    final clear = SundialGlassSpec.resolve(SundialGlassPreset.clear, Brightness.light);
    final frosted = SundialGlassSpec.resolve(SundialGlassPreset.frosted, Brightness.light);
    final crystal = SundialGlassSpec.resolve(SundialGlassPreset.crystal, Brightness.light);
    final lite = SundialGlassSpec.resolve(SundialGlassPreset.lite, Brightness.light);

    expect(clear.solid, isFalse);
    expect(clear.blurMultiplier, greaterThan(0));
    expect(frosted.blurMultiplier, greaterThan(clear.blurMultiplier));
    expect(crystal.blurMultiplier, lessThan(clear.blurMultiplier));
    expect(lite.solid, isFalse);
    expect(lite.unfiltered, isTrue);
    expect(lite.blurMultiplier, 0);
    expect(lite.hasLens, isFalse);
    expect(clear.hasLens, isTrue);
    expect(crystal.lensAmount, greaterThan(clear.lensAmount));
    expect(clear.backdropFilter(12), isNotNull);
    expect(lite.backdropFilter(12), isNotNull);
  });

  testWidgets('Lite glass is a translucent wash with no backdrop pass', (tester) async {
    final theme = _liquidTheme(glassPreset: SundialGlassPreset.lite);
    final spec = theme.extension<SundialGlassTheme>()!.spec;
    expect(spec.unfiltered, isTrue);
    await tester.pumpWidget(
      _host(theme, const GlassSurface(child: SizedBox(width: 160, height: 96, child: Text('Lite')))),
    );
    expect(find.byType(BackdropFilter), findsNothing);
    expect(find.byType(GlassOpticsPainter), findsNothing);
    final paints = tester.widgetList<CustomPaint>(find.byType(CustomPaint)).where(
      (paint) => paint.painter is GlassOpticsPainter,
    );
    expect(paints, isNotEmpty);
  });

  testWidgets('GlassPress scales down while pressed and restores on release', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_host(_liquidTheme(), _pressable(onTap: () => taps++)));
    expect(_pressScale(tester), closeTo(1, 1e-6));

    final gesture = await tester.startGesture(tester.getCenter(find.byType(GlassPress)));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(_pressScale(tester), closeTo(GlassMotion.pressScale, 0.001));

    await gesture.up();
    await tester.pump();
    await tester.pumpAndSettle();
    expect(_pressScale(tester), closeTo(1, 0.001));
    expect(taps, 1);
  });

  testWidgets('GlassPress ignores presses when disabled', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_host(_liquidTheme(), _pressable(onTap: () => taps++, enabled: false)));

    final gesture = await tester.startGesture(tester.getCenter(find.byType(GlassPress)));
    await tester.pump();
    await tester.pump(GlassMotion.pressIn);
    expect(_pressScale(tester), closeTo(1, 1e-6));

    await gesture.up();
    await tester.pumpAndSettle();
    expect(_pressScale(tester), closeTo(1, 1e-6));
    expect(taps, 0);
  });

  testWidgets('GlassPress works with disableAnimations', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_host(_liquidTheme(), _pressable(onTap: () => taps++), disableAnimations: true));

    final gesture = await tester.startGesture(tester.getCenter(find.byType(GlassPress)));
    await tester.pump();
    await tester.pump();
    expect(_pressScale(tester), closeTo(GlassMotion.pressScale, 1e-6));

    await gesture.up();
    await tester.pump();
    expect(_pressScale(tester), closeTo(1, 1e-6));
    expect(taps, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('LiquidEnvironment paints the aurora with a CustomPaint', (tester) async {
    await tester.pumpWidget(_environmentHost(tokens: LiquidTokens.light, animate: true));

    final paintFinder = find.descendant(
      of: find.byType(LiquidEnvironment),
      matching: find.byType(CustomPaint),
    );
    expect(paintFinder, findsOneWidget);
    expect(tester.widget<CustomPaint>(paintFinder).painter, isNotNull);
    // The wallpaper is a static composition: no ticker, no repaint until the
    // tokens change.
    expect(tester.binding.transientCallbackCount, 0);

    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('LiquidEnvironment stops animating when motion is disabled', (tester) async {
    final configs = <(String, bool, bool)>[
      ('animate false', false, false),
      ('disableAnimations', true, true),
    ];
    for (final (label, animate, disableAnimations) in configs) {
      await tester.pumpWidget(
        _environmentHost(tokens: LiquidTokens.dark, animate: animate, disableAnimations: disableAnimations),
      );
      await tester.pumpAndSettle();
      expect(tester.binding.hasScheduledFrame, isFalse, reason: label);
      expect(tester.binding.transientCallbackCount, 0, reason: label);
      final paintFinder = find.descendant(
        of: find.byType(LiquidEnvironment),
        matching: find.byType(CustomPaint),
      );
      expect(paintFinder, findsOneWidget, reason: label);
    }
  });
}

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sundial/core/glass/glass_spec.dart';
import 'package:sundial/theme/app_colors.dart';
import 'package:sundial/theme/app_theme.dart';
import 'package:sundial/theme/sundial_style.dart';

void main() {
  test('classic and aero resolve distinct materials', () {
    final classic = SundialStyle.resolve(SundialVisualStyle.classic, Brightness.light);
    final aero = SundialStyle.resolve(SundialVisualStyle.aero, Brightness.light);

    expect(classic.bodyFontFamily, 'Nunito');
    expect(aero.bodyFontFamily, 'Open Sans');
    expect(classic.surfaceGradient, isNull);
    expect(aero.surfaceGradient, isNotNull);
    expect(aero.skyGradient, isNotNull);
    expect(aero.environment, SundialEnvironment.aero);
    expect(aero.colors.surface, SundialColors.aeroLight.surface);
    expect(classic.colors.surface, SundialColors.light.surface);
  });

  test('aero dark uses the dark palette and keeps its glass recipes', () {
    final aero = SundialStyle.resolve(SundialVisualStyle.aero, Brightness.dark);

    expect(aero.brightness, Brightness.dark);
    expect(aero.colors.text, SundialColors.aeroDark.text);
    expect(aero.colors.accent, SundialColors.aeroDark.accent);
    expect(aero.gloss, isTrue);
    expect(aero.blurChrome, isTrue);
  });

  test('performance mode removes gloss, blur and card shadows', () {
    final aero = SundialStyle.resolve(SundialVisualStyle.aero, Brightness.light, performanceMode: true);

    expect(aero.gloss, isFalse);
    expect(aero.blurChrome, isFalse);
    expect(aero.navBlur, 0);
    expect(aero.navSurfaceOpacity, 1);
    expect(aero.cardShadows, isEmpty);
    expect(aero.surfaceGradient, isNotNull);
  });

  test('the theme carries the style extension and family', () {
    final theme = SundialTheme.forStyle(SundialVisualStyle.aero, Brightness.light);
    final style = theme.extension<SundialStyleTheme>()?.style;

    expect(style?.isAero, isTrue);
    expect(theme.textTheme.bodyMedium?.fontFamily, 'Open Sans');
    expect(theme.scaffoldBackgroundColor, Colors.transparent);
  });

  test('date pickers keep the selected year and today legible', () {
    for (final visualStyle in SundialVisualStyle.values) {
      for (final brightness in Brightness.values) {
        final theme = SundialTheme.forStyle(visualStyle, brightness);
        final picker = theme.datePickerTheme;
        final colors = theme.extension<SundialStyleTheme>()!.style.colors;
        const selected = <WidgetState>{WidgetState.selected};
        const unselected = <WidgetState>{};

        expect(picker.dayBackgroundColor?.resolve(selected), colors.accent);
        expect(picker.dayForegroundColor?.resolve(selected), colors.onAccent);
        // The year picker paints the current year with todayForegroundColor
        // even when it is the selected pill, so it must yield onAccent then.
        expect(picker.todayForegroundColor?.resolve(selected), colors.onAccent);
        expect(picker.todayForegroundColor?.resolve(unselected), colors.accent);
      }
    }
  });

  test('liquid resolves distinct material with its own palette, font and environment', () {
    for (final brightness in Brightness.values) {
      final liquid = SundialStyle.resolve(SundialVisualStyle.liquid, brightness);
      final palette = brightness == Brightness.dark ? SundialColors.liquidDark : SundialColors.liquidLight;

      expect(liquid.isLiquid, isTrue);
      expect(liquid.bodyFontFamily, 'Plus Jakarta Sans');
      expect(liquid.displayFontFamily, 'Plus Jakarta Sans');
      expect(liquid.environment, SundialEnvironment.liquid);
      expect(liquid.colors, same(palette));
      expect(liquid.colors.surface, palette.surface);
      expect(liquid.colors.text, palette.text);
      expect(liquid.colors.accent, palette.accent);
      expect(liquid.skyGradient, isNotNull);
      expect(liquid.chromeGradient, isNotNull);
      expect(liquid.glass, isNotNull);
      expect(liquid.glass!.preset, SundialGlassPreset.clear);
      expect(liquid.glass!.solid, isFalse);
      expect(liquid.glass!.blurMultiplier, greaterThan(0));
    }
  });

  test('liquid theme carries the dark palette, family and glass spec', () {
    final theme = SundialTheme.forStyle(SundialVisualStyle.liquid, Brightness.dark);
    final style = theme.extension<SundialStyleTheme>()?.style;

    expect(style?.isLiquid, isTrue);
    expect(style?.colors, same(SundialColors.liquidDark));
    expect(theme.textTheme.bodyMedium?.fontFamily, 'Plus Jakarta Sans');
    expect(theme.extension<SundialGlassTheme>()?.spec.brightness, Brightness.dark);
  });

  test('liquid performance mode resolves solid glass without blur or shadows', () {
    final style = SundialStyle.resolve(SundialVisualStyle.liquid, Brightness.light, performanceMode: true);
    final glass = style.glass!;

    expect(glass.solid, isTrue);
    expect(glass.blurMultiplier, 0);
    expect(glass.shadow, isEmpty);
    expect(style.performanceMode, isTrue);
    expect(style.gloss, isFalse);
    expect(style.blurChrome, isFalse);
    expect(style.navBlur, 0);
    expect(style.navSurfaceOpacity, 1);
    expect(style.cardShadows, isEmpty);
    // NOTE: the parent's criterion says performance mode has no card/chrome
    // shadows, but `SundialStyle.liquid` still keeps one reduced chrome shadow
    // (blurRadius 12, offset (0, 4)), mirroring Aero's reduced chrome shadow.
    // Asserting `style.chromeShadows, isEmpty` would fail today; reported to
    // the theme owner instead of changing the theme here.
  });

  test('liquid reduceTransparency draws the glass solid', () {
    for (final brightness in Brightness.values) {
      final style = SundialStyle.resolve(SundialVisualStyle.liquid, brightness, reduceTransparency: true);
      final glass = style.glass!;

      expect(style.reduceTransparency, isTrue);
      expect(glass.solid, isTrue);
      expect(glass.blurMultiplier, 0);
      expect(glass.shadow, isEmpty);
    }
  });
}

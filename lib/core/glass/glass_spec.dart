import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../theme/liquid_colors.dart';
import '../../models/visual_style.dart';

export '../../models/visual_style.dart' show SundialGlassPreset;

/// The resolved material recipe for every Liquid Glass surface.
///
/// A spec is immutable data: the preset multipliers applied to the tokens of
/// the active brightness. Components never branch on the preset; they read the
/// spec through `context.liquidGlass`.
///
/// Mirrors Artefact's `GlassStyle` presets: the effects stack is vibrancy →
/// blur → lens (refraction), plus the wash and the reading dim under the child,
/// and the directional specular highlight drawn over it.
@immutable
class SundialGlassSpec {
  const SundialGlassSpec({
    required this.preset,
    required this.brightness,
    required this.tokens,
    required this.blurMultiplier,
    required this.saturation,
    required this.brightnessOffset,
    required this.tint,
    required this.prism,
    required this.rimAlpha,
    required this.dimAlpha,
    required this.lensHeight,
    required this.lensAmount,
    required this.depthEffect,
    required this.chromaticAberration,
    required this.solid,
    required this.floating,
    required this.menu,
    required this.radius,
  });

  final SundialGlassPreset preset;
  final Brightness brightness;
  final LiquidTokens tokens;

  /// Multiplies the blur a component asks for (Artefact's `style.blur`).
  final double blurMultiplier;

  /// Vibrancy applied to the backdrop before the blur.
  final double saturation;

  /// Brightness offset applied to the backdrop (-1..1, 0 = unchanged).
  final double brightnessOffset;

  /// Multiplies the wash alpha (Artefact's `style.tint`).
  final double tint;

  /// Prismatic corner tint strength 0..1 (Crystal).
  final double prism;

  /// Multiplies the rim alpha (0 disables the highlight).
  final double rimAlpha;

  /// Multiplies the reading layer alpha (the wash carries the rest).
  final double dimAlpha;

  /// Height of the lens refraction band at the edge, logical pixels.
  final double lensHeight;

  /// Displacement of the backdrop at the edge, logical pixels. 0 = no lens.
  final double lensAmount;

  /// Adds a radial depth pull to the lens (Crystal).
  final bool depthEffect;

  /// Chromatic dispersion strength 0..1: the prismatic rim (Crystal).
  final double chromaticAberration;

  /// Every surface is drawn solid: reduce transparency, performance mode.
  final bool solid;

  /// Floating chrome (bars, shelves, menus, sheets) gets the soft ambient
  /// shadow.
  final bool floating;

  /// A frost panel: a menu, sheet, dialog or dense text panel. Heavier wash,
  /// slight lift and no lens (what sits under a menu should stay a soft shape).
  final bool menu;

  /// Default corner radius for the material.
  final double radius;

  bool get isDark => brightness == Brightness.dark;

  /// No backdrop pass at all: Lite glass, a clear wash over what is behind.
  bool get unfiltered => !solid && blurMultiplier <= 0.001 && lensAmount <= 0.001;

  /// Lens is active for this spec.
  bool get hasLens => !solid && lensAmount > 0.001 && lensHeight > 0.001;

  /// The light wash a glass surface lays over its blurred backdrop.
  Color get wash => tokens.glassWash.withValues(alpha: (tokens.glassWash.a * tint).clamp(0.0, 1.0));

  /// The frost wash for panels that carry words.
  Color get washStrong =>
      tokens.glassWashStrong.withValues(alpha: (tokens.glassWashStrong.a * tint).clamp(0.0, 1.0));

  /// The wash a surface uses by default: frost for menus/sheets, glass for
  /// chrome and controls.
  Color get surfaceWash => menu ? washStrong : wash;

  /// Reading layer painted between the wash and the content: smoke in dark,
  /// milk in light. Keeps words legible over the busy aurora while the glass
  /// stays clear.
  Color get dim => tokens.glassDim.withValues(alpha: (tokens.glassDim.a * dimAlpha).clamp(0.0, 1.0));

  Color get rim => tokens.glassRim.withValues(alpha: (tokens.glassRim.a * rimAlpha).clamp(0.0, 1.0));
  Color get rimSoft =>
      tokens.glassRimSoft.withValues(alpha: (tokens.glassRimSoft.a * rimAlpha).clamp(0.0, 1.0));

  /// Light direction of the specular highlight, radians.
  double get rimAngle => tokens.glassRimAngle;

  /// Highlight falloff exponent.
  double get rimFalloff => tokens.rimFalloff;

  Color get edge => tokens.glassEdge;
  Color get bevel => tokens.bevel;
  Color get prismA => tokens.prismA;
  Color get prismB => tokens.prismB;

  /// Flat fill used when [solid] is on (reduce transparency / performance).
  Color get solidFill => switch (brightness) {
    Brightness.light => Color.alphaBlend(tokens.glassWashStrong, const Color(0xFFFFFFFF)),
    Brightness.dark => Color.alphaBlend(tokens.glassWashStrong, const Color(0xFF0B1120)),
  };

  /// The soft content-card gradient for cards that are not glass (an opaque
  /// panel that covers the timeline, a flat hero card).
  List<Color> get cardGradient => solid
      ? <Color>[solidFill, solidFill]
      : isDark
      ? <Color>[tokens.blobs.last.withValues(alpha: 0.11), tokens.blobs.last.withValues(alpha: 0.065)]
      : <Color>[const Color(0x9EFFFFFF), const Color(0x78FFFFFF)];

  /// The hairline around a content card.
  Color get cardEdge => solid
      ? tokens.glassEdge
      : isDark
      ? const Color(0x24FFFFFF)
      : const Color(0xA6FFFFFF);

  /// The faint top sheen painted inside a content card.
  Color get cardSheen => solid
      ? Colors.transparent
      : isDark
      ? const Color(0x0FFFFFFF)
      : const Color(0x66FFFFFF);

  /// The soft ambient shadow for floating glass; empty for inline cards.
  List<BoxShadow> get shadow {
    if (solid || !floating) return const <BoxShadow>[];
    final color = tokens.glassShadow;
    return <BoxShadow>[BoxShadow(color: color, blurRadius: 24, offset: const Offset(0, 8))];
  }

  /// The composed colour filter: saturation, then brightness.
  ColorFilter get colorFilter => ColorFilter.matrix(_colorMatrix(saturation, brightnessOffset));

  /// The backdrop filter for a surface that asks for [blur] logical pixels:
  /// vibrancy and brightness, then blur. Compose the lens shader on the outside
  /// (GlassSurface does) for the refraction pass.
  ui.ImageFilter backdropFilter(double blur) {
    final sigma = blur * blurMultiplier;
    final color = colorFilter;
    if (sigma <= 0.01) return color;
    return ui.ImageFilter.compose(
      outer: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma, tileMode: TileMode.clamp),
      inner: color,
    );
  }

  SundialGlassSpec copyWith({
    SundialGlassPreset? preset,
    double? blurMultiplier,
    double? saturation,
    double? brightnessOffset,
    double? tint,
    double? prism,
    double? rimAlpha,
    double? dimAlpha,
    double? lensHeight,
    double? lensAmount,
    bool? depthEffect,
    double? chromaticAberration,
    bool? solid,
    bool? floating,
    bool? menu,
    double? radius,
  }) => SundialGlassSpec(
    preset: preset ?? this.preset,
    brightness: brightness,
    tokens: tokens,
    blurMultiplier: blurMultiplier ?? this.blurMultiplier,
    saturation: saturation ?? this.saturation,
    brightnessOffset: brightnessOffset ?? this.brightnessOffset,
    tint: tint ?? this.tint,
    prism: prism ?? this.prism,
    rimAlpha: rimAlpha ?? this.rimAlpha,
    dimAlpha: dimAlpha ?? this.dimAlpha,
    lensHeight: lensHeight ?? this.lensHeight,
    lensAmount: lensAmount ?? this.lensAmount,
    depthEffect: depthEffect ?? this.depthEffect,
    chromaticAberration: chromaticAberration ?? this.chromaticAberration,
    solid: solid ?? this.solid,
    floating: floating ?? this.floating,
    menu: menu ?? this.menu,
    radius: radius ?? this.radius,
  );

  /// Design lens for a standard glass surface: a 14 dp bend band with 24 dp of
  /// displacement at the edge (Artefact's `glass()` numbers).
  static const double designLensHeight = 18;

  /// Resolves a preset for [brightness].
  ///
  /// Multipliers mirror the reference `GlassStyle` presets:
  /// * Clear — balanced frost, full lens and highlight;
  /// * Frosted — heavier frost and wash, gentler lens;
  /// * Crystal — thin, very clear glass with a stronger lens, depth pull and
  ///   chromatic dispersion;
  /// * Lite — translucent wash only: no blur, no lens.
  static SundialGlassSpec resolve(
    SundialGlassPreset preset,
    Brightness brightness, {
    bool performanceMode = false,
    bool reduceTransparency = false,
    bool floating = false,
    bool menu = false,
  }) {
    final tokens = LiquidTokens.of(brightness);
    final solid = performanceMode || reduceTransparency;
    final (blur, saturation, tint, lensH, lensA, depth, dispersion, prism) = switch (preset) {
      SundialGlassPreset.clear => (0.65, 1.5, 1.0, 1.0, 1.0, false, 0.0, 0.0),
      SundialGlassPreset.frosted => (1.7, 1.35, 1.8, 1.0, 0.7, false, 0.0, 0.0),
      SundialGlassPreset.crystal => (0.28, 1.7, 0.75, 1.35, 1.4, true, 0.55, 0.20),
      SundialGlassPreset.lite => (0.0, 1.0, 1.4, 0.0, 0.0, false, 0.0, 0.0),
    };
    final resolvedLift = menu ? (brightness == Brightness.dark ? -0.14 : 0.03) : 0.0;
    final lensOff = solid || menu || preset == SundialGlassPreset.lite;
    final chrome = floating && !menu && !solid && preset != SundialGlassPreset.lite;
    return SundialGlassSpec(
      preset: preset,
      brightness: brightness,
      tokens: tokens,
      // Frost panels (menus/sheets) are their own style: a broad 1.5x blur
      // with no lens, whatever the preset (Artefact's MenuFrost). Floating
      // chrome (bars, shelves, sidebar) never drops below a healthy frost so
      // text scrolling behind it reads as soft light, not ghosted words —
      // content cards keep the preset's clear glass.
      blurMultiplier: solid
          ? 0
          : (menu
                ? 1.5
                : (floating && preset != SundialGlassPreset.lite ? (blur < 0.85 ? 0.85 : blur) : blur)),
      saturation: menu ? 1.25 : saturation,
      brightnessOffset: solid ? 0 : resolvedLift,
      tint: menu ? 1.0 : (chrome ? tint * 1.3 : tint),
      // Prismatic colour belongs to dark Crystal; in daylight the same fringe
      // reads as a scratchy rainbow on pale glass, so sunlight keeps only the
      // clean thick-glass bend and specular rim.
      prism: brightness == Brightness.dark ? prism : 0.0,
      rimAlpha: 1.0,
      dimAlpha: chrome ? 1.2 : 1.0,
      lensHeight: lensOff ? 0 : designLensHeight * lensH,
      lensAmount: lensOff ? 0 : 16.0 * lensA,
      depthEffect: solid ? false : depth,
      chromaticAberration: solid ? 0 : (brightness == Brightness.dark ? dispersion : 0.0),
      solid: solid,
      floating: floating,
      menu: menu,
      radius: 24,
    );
  }

  /// The 5x4 colour matrix for saturation and brightness.
  static List<double> _colorMatrix(double saturation, double brightnessOffset) {
    const lr = 0.2126, lg = 0.7152, lb = 0.0722;
    final s = saturation;
    final inv = 1 - s;
    final sr = inv * lr, sg = inv * lg, sb = inv * lb;
    final b = brightnessOffset * 255.0;
    return <double>[sr + s, sg, sb, 0, b, sr, sg + s, sb, 0, b, sr, sg, sb + s, 0, b, 0, 0, 0, 1, 0];
  }
}

/// Reads the resolved glass spec for the active theme.
extension SundialGlassContext on BuildContext {
  SundialGlassSpec? get liquidGlass => Theme.of(this).extension<SundialGlassTheme>()?.spec;

  /// The spec, or the clear preset of the current brightness when no Liquid
  /// Glass theme is mounted (tests, previews).
  SundialGlassSpec get glassSpec =>
      liquidGlass ?? SundialGlassSpec.resolve(SundialGlassPreset.clear, Theme.of(this).brightness);
}

/// Carries the resolved [SundialGlassSpec] with `ThemeData`.
@immutable
class SundialGlassTheme extends ThemeExtension<SundialGlassTheme> {
  const SundialGlassTheme(this.spec);

  final SundialGlassSpec spec;

  @override
  SundialGlassTheme copyWith({SundialGlassSpec? spec}) => SundialGlassTheme(spec ?? this.spec);

  @override
  SundialGlassTheme lerp(SundialGlassTheme? other, double t) {
    if (other == null || t < 0.5) return this;
    return other;
  }
}

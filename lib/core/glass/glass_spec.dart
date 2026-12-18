import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../theme/liquid_colors.dart';
import '../../models/visual_style.dart';

export '../../models/visual_style.dart' show SundialGlassPreset;

/// The resolved material recipe for every Liquid Glass surface.
///
/// A spec is immutable data: the preset multipliers (blur, saturation, tint,
/// prism) applied to the tokens of the active brightness. Components never
/// branch on the preset; they read the spec through `context.liquidGlass`.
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

  /// Chromatic edge strength 0..1.
  final double prism;

  /// Multiplies the rim alpha (0 disables the rim).
  final double rimAlpha;

  /// Multiplies the reading layer alpha under text (0 disables).
  final double dimAlpha;

  /// Every surface is drawn solid: reduce transparency, performance mode.
  final bool solid;

  /// Floating chrome (bars, shelves, menus, sheets) gets the drop shadow.
  final bool floating;

  /// A menu or popover: heavier frost, no dim, slight lift.
  final bool menu;

  /// Default corner radius for the material.
  final double radius;

  bool get isDark => brightness == Brightness.dark;

  /// The wash a surface lays over its blurred backdrop.
  Color get wash => tokens.glassWash.withValues(alpha: (tokens.glassWash.a * tint).clamp(0.0, 1.0));

  /// The heavier wash for panels that carry body text.
  Color get washStrong =>
      tokens.glassWashStrong.withValues(alpha: (tokens.glassWashStrong.a * tint).clamp(0.0, 1.0));

  /// Reading layer painted under text.
  Color get dim =>
      menu ? Colors.transparent : tokens.glassDim.withValues(alpha: (tokens.glassDim.a * dimAlpha).clamp(0.0, 1.0));

  Color get rim => tokens.glassRim.withValues(alpha: (tokens.glassRim.a * rimAlpha).clamp(0.0, 1.0));

  Color get edge => tokens.glassEdge;
  Color get bevel => tokens.bevel;
  Color get prismA => tokens.prismA.withValues(alpha: tokens.prismA.a * prism);
  Color get prismB => tokens.prismB.withValues(alpha: tokens.prismB.a * prism);

  /// Flat fill used when [solid] is on (reduce transparency / performance).
  Color get solidFill => switch (brightness) {
    Brightness.light => Color.alphaBlend(tokens.glassWashStrong, const Color(0xFFFFFFFF)),
    Brightness.dark => Color.alphaBlend(tokens.glassWashStrong, const Color(0xFF0B1120)),
  };

  /// The drop shadow for floating glass; empty for inline cards.
  List<BoxShadow> get shadow {
    if (solid || !floating) return const <BoxShadow>[];
    final color = tokens.glassShadow;
    return <BoxShadow>[
      BoxShadow(color: color, blurRadius: 30, offset: const Offset(0, 12)),
      BoxShadow(color: color.withValues(alpha: color.a * 0.45), blurRadius: 8, offset: const Offset(0, 2)),
    ];
  }

  /// The composed colour filter: saturation, then brightness.
  ColorFilter get colorFilter => ColorFilter.matrix(_colorMatrix(saturation, brightnessOffset));

  /// The backdrop filter for a surface that asks for [blur] logical pixels.
  ui.ImageFilter backdropFilter(double blur) {
    final sigma = blur * blurMultiplier;
    final color = colorFilter;
    if (sigma <= 0.01) return color;
    return ui.ImageFilter.compose(
      outer: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma, tileMode: TileMode.decal),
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
    solid: solid ?? this.solid,
    floating: floating ?? this.floating,
    menu: menu ?? this.menu,
    radius: radius ?? this.radius,
  );

  /// Resolves a preset for [brightness].
  ///
  /// Multipliers mirror the reference `GlassStyle` presets: Frosted doubles the
  /// frost and the wash, Crystal thins the frost and turns the prism edge on,
  /// Lite drops the backdrop pass entirely.
  static SundialGlassSpec resolve(
    SundialGlassPreset preset,
    Brightness brightness, {
    bool performanceMode = false,
    bool reduceTransparency = false,
    bool floating = false,
    bool menu = false,
  }) {
    final tokens = LiquidTokens.of(brightness);
    final solid = performanceMode || reduceTransparency || preset == SundialGlassPreset.lite;
    final (blur, saturation, tint, prism) = switch (preset) {
      SundialGlassPreset.clear => (1.0, 1.5, 1.0, 0.0),
      SundialGlassPreset.frosted => (2.1, 1.3, 1.7, 0.0),
      SundialGlassPreset.crystal => (0.45, 1.7, 0.72, 1.0),
      SundialGlassPreset.lite => (0.0, 1.0, 1.35, 0.0),
    };
    final resolvedBlur = menu ? (blur * 1.4).clamp(0.6, 2.6) : blur;
    final resolvedLift = menu ? (brightness == Brightness.dark ? -0.28 : 0.07) : 0.0;
    return SundialGlassSpec(
      preset: preset,
      brightness: brightness,
      tokens: tokens,
      blurMultiplier: solid ? 0 : resolvedBlur,
      saturation: saturation,
      brightnessOffset: solid ? 0 : resolvedLift,
      tint: tint,
      prism: prism,
      rimAlpha: 1.0,
      dimAlpha: menu ? 0.0 : (floating ? 0.85 : 1.0),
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
    return <double>[
      sr + s, sg, sb, 0, b,
      sr, sg + s, sb, 0, b,
      sr, sg, sb + s, 0, b,
      0, 0, 0, 1, 0,
    ];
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

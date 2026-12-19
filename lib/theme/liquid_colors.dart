import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Liquid Glass design tokens.
///
/// The palette is the "aurora" family: a soft sky that shifts between blue and
/// lilac with five slow colour blooms behind it, and a clear glass material
/// that lets the sky read through. Light and dark are the same material at
/// different hours, not two unrelated themes.
///
/// Screens read these through `context.mc` and `context.style`; the tokens
/// exist for the glass recipes, the environment painter and the contrast tests.
@immutable
class LiquidTokens {
  const LiquidTokens({
    required this.brightness,
    required this.auroraTop,
    required this.auroraMid,
    required this.auroraBottom,
    required this.blobs,
    required this.blobStrengths,
    required this.bloom,
    required this.bloomStrength,
    required this.glassWash,
    required this.glassWashStrong,
    required this.glassRim,
    required this.glassRimSoft,
    required this.glassEdge,
    required this.glassShadow,
    required this.glassDim,
    required this.bevel,
    required this.prismA,
    required this.prismB,
    required this.glassRimAngle,
    required this.rimFalloff,
    required this.ink,
    required this.inkSoft,
    required this.inkFaint,
  });

  final Brightness brightness;

  /// The environment gradient behind everything (top, middle, bottom stops).
  final Color auroraTop;
  final Color auroraMid;
  final Color auroraBottom;

  /// Five aurora blooms, painted by `LiquidEnvironment` at their own strength.
  final List<Color> blobs;
  final List<double> blobStrengths;

  /// The soft light pooled in the top-left corner, and how strong it is.
  final Color bloom;
  final double bloomStrength;

  /// The wash a glass surface lays over its blurred backdrop (~13–30% alpha).
  final Color glassWash;

  /// The frost wash for panels that carry words: sheets, menus, fields, dialog
  /// cards. Heavier than [glassWash] so text stays legible over any backdrop.
  final Color glassWashStrong;

  /// Specular rim colour, lit from the top-left.
  final Color glassRim;

  /// The dimmer rim on the shadow side (bottom-right), so the edge closes
  /// without a dark inner bevel.
  final Color glassRimSoft;

  /// Subtle hairline edge.
  final Color glassEdge;

  /// Soft ambient shadow under floating glass (bars, sheets, menus).
  final Color glassShadow;

  /// A reading layer under dense text panels (transparent by default: the
  /// wash and the frost already carry legibility).
  final Color glassDim;

  /// Inner thickness shading colour (reserved; the optics no longer paint a
  /// dark bevel).
  final Color bevel;

  /// Chromatic fringe pair on the edge, used by the Crystal preset.
  final Color prismA;
  final Color prismB;

  /// Angle of the light source, in radians (top-left).
  final double glassRimAngle;

  /// Sharpness of the rim falloff.
  final double rimFalloff;

  final Color ink;
  final Color inkSoft;
  final Color inkFaint;

  static const light = LiquidTokens(
    brightness: Brightness.light,
    auroraTop: Color(0xFFC4D3F2),
    auroraMid: Color(0xFFE4EAFC),
    auroraBottom: Color(0xFFB6C9EE),
    blobs: <Color>[
      Color(0xFF9FE0EA),
      Color(0xFFC0A9F0),
      Color(0xFFFFCBBA),
      Color(0xFF93ABE6),
      Color(0xFFFFFFFF),
    ],
    blobStrengths: <double>[0.50, 0.46, 0.40, 0.32, 0.28],
    bloom: Color(0xFFFFFFFF),
    bloomStrength: 0.24,
    glassWash: Color(0x4DFFFFFF),
    glassWashStrong: Color(0xDBF3F6FC),
    glassRim: Color(0xD9FFFFFF),
    glassRimSoft: Color(0x40FFFFFF),
    glassEdge: Color(0x8CFFFFFF),
    glassShadow: Color(0x1A172033),
    glassDim: Color(0x30FFFFFF),
    bevel: Color(0x00000000),
    prismA: Color(0x33FF5FA2),
    prismB: Color(0x3300B8FF),
    glassRimAngle: 0.7854,
    rimFalloff: 1.0,
    ink: Color(0xFF172033),
    inkSoft: Color(0xFF34425A),
    inkFaint: Color(0xFF4A5A74),
  );

  static const dark = LiquidTokens(
    brightness: Brightness.dark,
    auroraTop: Color(0xFF04050F),
    auroraMid: Color(0xFF0A0B26),
    auroraBottom: Color(0xFF05061A),
    blobs: <Color>[
      Color(0xFF3D8BFF),
      Color(0xFF7C3AED),
      Color(0xFFB03BE0),
      Color(0xFF2B4BFF),
      Color(0xFFA5B4FF),
    ],
    blobStrengths: <double>[0.28, 0.30, 0.16, 0.24, 0.04],
    bloom: Color(0xFFA5B4FF),
    bloomStrength: 0.06,
    glassWash: Color(0x1FC9D2FF),
    glassWashStrong: Color(0xDB1A1B3C),
    glassRim: Color(0xB8FFFFFF),
    glassRimSoft: Color(0x1AFFFFFF),
    glassEdge: Color(0x24FFFFFF),
    glassShadow: Color(0x59000000),
    glassDim: Color(0x5C0B0F1A),
    bevel: Color(0x00000000),
    prismA: Color(0x2EFF5FA2),
    prismB: Color(0x2E00B8FF),
    glassRimAngle: 0.7854,
    rimFalloff: 2.0,
    ink: Color(0xFFEEF1FF),
    inkSoft: Color(0xFFCED4EC),
    inkFaint: Color(0xFFB6C0DD),
  );

  static LiquidTokens of(Brightness brightness) => brightness == Brightness.dark ? dark : light;

  /// WCAG 2.1 relative luminance.
  static double luminance(Color color) {
    double channel(double value) =>
        value <= 0.03928 ? value / 12.92 : math.pow((value + 0.055) / 1.055, 2.4).toDouble();
    return 0.2126 * channel(color.r) + 0.7152 * channel(color.g) + 0.0722 * channel(color.b);
  }

  /// WCAG contrast ratio between two opaque colours.
  static double contrast(Color foreground, Color background) {
    final a = luminance(foreground);
    final b = luminance(background);
    final lighter = a > b ? a : b;
    final darker = a > b ? b : a;
    return (lighter + 0.05) / (darker + 0.05);
  }
}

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
    auroraTop: Color(0xFF9AB4DC),
    auroraMid: Color(0xFFB3C5E8),
    auroraBottom: Color(0xFFA8BEE3),
    blobs: <Color>[
      Color(0xFFD6F5F6),
      Color(0xFFDCC8F6),
      Color(0xFFF8C6E2),
      Color(0xFF8AA4D7),
      Color(0xFFFFFFFF),
    ],
    blobStrengths: <double>[0.46, 0.42, 0.24, 0.20, 0.12],
    bloom: Color(0xFFFFFFFF),
    bloomStrength: 0.16,
    glassWash: Color(0x52FFFFFF),
    glassWashStrong: Color(0xDBF3F6FC),
    glassRim: Color(0xB8FFFFFF),
    glassRimSoft: Color(0x38FFFFFF),
    glassEdge: Color(0x8CFFFFFF),
    glassShadow: Color(0x1A172033),
    glassDim: Color(0x00000000),
    bevel: Color(0x00000000),
    prismA: Color(0x33FF5FA2),
    prismB: Color(0x3300B8FF),
    glassRimAngle: 0.7854,
    rimFalloff: 1.4,
    ink: Color(0xFF172033),
    inkSoft: Color(0xFF3D4B63),
    inkFaint: Color(0xFF50607A),
  );

  static const dark = LiquidTokens(
    brightness: Brightness.dark,
    auroraTop: Color(0xFF0A0B1E),
    auroraMid: Color(0xFF12112E),
    auroraBottom: Color(0xFF0B0E28),
    blobs: <Color>[
      Color(0xFF1E6FD9),
      Color(0xFF7C3AED),
      Color(0xFFD62C86),
      Color(0xFF3B4FD8),
      Color(0xFFA5B4FF),
    ],
    blobStrengths: <double>[0.34, 0.36, 0.14, 0.28, 0.05],
    bloom: Color(0xFFA5B4FF),
    bloomStrength: 0.05,
    glassWash: Color(0x1FC9D2FF),
    glassWashStrong: Color(0xDB1A1B3C),
    glassRim: Color(0x47FFFFFF),
    glassRimSoft: Color(0x0DFFFFFF),
    glassEdge: Color(0x1FFFFFFF),
    glassShadow: Color(0x59000000),
    glassDim: Color(0x00000000),
    bevel: Color(0x00000000),
    prismA: Color(0x2EFF5FA2),
    prismB: Color(0x2E00B8FF),
    glassRimAngle: 0.7854,
    rimFalloff: 1.4,
    ink: Color(0xFFEEF1FF),
    inkSoft: Color(0xFFC3CAE6),
    inkFaint: Color(0xFF99A3C4),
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

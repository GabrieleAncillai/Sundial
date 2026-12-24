import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Liquid Glass design tokens.
///
/// The palette is the "aurora" family: a soft sky that shifts between blue and
/// lilac with five slow colour blobs behind it, and a glass material that is
/// mostly clear liquid over that sky. Light and dark are the same material at
/// different hours, not two unrelated themes.
///
/// Screens read these through `context.mc` and `context.style`; the tokens
/// exist for the glass recipes, the environment painter and the contrast tests.
@immutable
class LiquidTokens {
  const LiquidTokens({
    required this.brightness,
    required this.auroraTop,
    required this.auroraBottom,
    required this.blobs,
    required this.bloom,
    required this.glassWash,
    required this.glassWashStrong,
    required this.glassRim,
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

  /// The environment gradient behind everything.
  final Color auroraTop;
  final Color auroraBottom;

  /// Five aurora blobs, painted by `LiquidEnvironment`.
  final List<Color> blobs;

  /// The single light bloom in the top-left corner.
  final Color bloom;

  /// The wash a glass surface lays over its blurred backdrop.
  final Color glassWash;

  /// The heavier wash for panels that carry body text.
  final Color glassWashStrong;

  /// Specular rim colour.
  final Color glassRim;

  /// One pixel hairline edge.
  final Color glassEdge;

  /// Drop shadow for floating glass (bars, sheets, menus).
  final Color glassShadow;

  /// The reading layer painted under text on glass.
  final Color glassDim;

  /// Inner thickness shading (the glass's edge thickness).
  final Color bevel;

  /// Chromatic fringe pair on the edge.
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
    auroraTop: Color(0xFFDCEAFF),
    auroraBottom: Color(0xFFEFE5FF),
    blobs: <Color>[
      Color(0xFF7FCBFF),
      Color(0xFF8FEED0),
      Color(0xFFCDBEFF),
      Color(0xFFFFD2B5),
      Color(0xFFFFE9B5),
    ],
    bloom: Color(0xCCFFFFFF),
    glassWash: Color(0x54FFFFFF),
    glassWashStrong: Color(0x80FFFFFF),
    glassRim: Color(0xF2FFFFFF),
    glassEdge: Color(0x99FFFFFF),
    glassShadow: Color(0x1F101830),
    glassDim: Color(0x29FFFFFF),
    bevel: Color(0x14101830),
    prismA: Color(0x33FF5FA2),
    prismB: Color(0x3300C2FF),
    glassRimAngle: 0.7854,
    rimFalloff: 1.0,
    ink: Color(0xFF0E1320),
    inkSoft: Color(0xFF3A4A61),
    inkFaint: Color(0xFF55647A),
  );

  static const dark = LiquidTokens(
    brightness: Brightness.dark,
    auroraTop: Color(0xFF05070D),
    auroraBottom: Color(0xFF0B1120),
    blobs: <Color>[
      Color(0xFF1B5CFF),
      Color(0xFF0C7F6C),
      Color(0xFF6A3DFF),
      Color(0xFFB36B00),
      Color(0xFF3A56A8),
    ],
    bloom: Color(0x33162B52),
    glassWash: Color(0x730C1526),
    glassWashStrong: Color(0x990C1526),
    glassRim: Color(0x4DFFFFFF),
    glassEdge: Color(0x24FFFFFF),
    glassShadow: Color(0x80000000),
    glassDim: Color(0x59050912),
    bevel: Color(0x33000000),
    prismA: Color(0x26FF5FA2),
    prismB: Color(0x2600C2FF),
    glassRimAngle: 0.7854,
    rimFalloff: 1.0,
    ink: Color(0xFFF2F6FF),
    inkSoft: Color(0xFFC2CFE3),
    inkFaint: Color(0xFF97A7BF),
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

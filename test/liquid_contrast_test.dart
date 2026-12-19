import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sundial/theme/app_colors.dart';
import 'package:sundial/theme/liquid_colors.dart';

/// One worst-case glass surface: a wash composited over an aurora backdrop.
class _GlassSurface {
  const _GlassSurface(this.backdrop, this.wash, this.color);

  final String backdrop;
  final String wash;
  final Color color;

  String get label => '$backdrop / $wash';
}

class _Role {
  const _Role(this.name, this.color, this.minimum);

  final String name;
  final Color color;
  final double minimum;
}

String _hex(Color color) =>
    '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// The worst-case glass surfaces for [tokens]:
///
/// * every wall stop;
/// * every bloom painted at its designed strength over the top and bottom
///   stops (what the environment can actually put behind glass);
/// * the top-left bloom.
///
/// Each backdrop is composited with both `glassWash` and `glassWashStrong`.
List<_GlassSurface> _glassSurfaces(LiquidTokens tokens) {
  final backdrops = <(String, Color)>[
    ('auroraTop', tokens.auroraTop),
    ('auroraMid', tokens.auroraMid),
    ('auroraBottom', tokens.auroraBottom),
  ];
  for (var i = 0; i < tokens.blobs.length; i++) {
    final strength = i < tokens.blobStrengths.length ? tokens.blobStrengths[i] : 0.3;
    final blob = tokens.blobs[i].withValues(alpha: strength);
    backdrops.add(('blob[$i] over top', Color.alphaBlend(blob, tokens.auroraTop)));
    backdrops.add(('blob[$i] over bottom', Color.alphaBlend(blob, tokens.auroraBottom)));
  }
  backdrops.add((
    'bloom',
    Color.alphaBlend(tokens.bloom.withValues(alpha: tokens.bloomStrength), tokens.auroraTop),
  ));

  final surfaces = <_GlassSurface>[];
  for (final (backdropName, backdrop) in backdrops) {
    surfaces
      ..add(_GlassSurface(backdropName, 'glassWash', Color.alphaBlend(tokens.glassWash, backdrop)))
      ..add(
        _GlassSurface(backdropName, 'glassWashStrong', Color.alphaBlend(tokens.glassWashStrong, backdrop)),
      );
  }
  return surfaces;
}

List<_Role> _roles(SundialColors colors) => <_Role>[
  _Role('text', colors.text, 4.5),
  _Role('textSecondary', colors.textSecondary, 4.5),
  _Role('accent', colors.accent, 4.5),
  _Role('danger', colors.danger, 4.5),
  _Role('warning', colors.warning, 4.5),
  _Role('success', colors.success, 4.5),
  _Role('textTertiary', colors.textTertiary, 3.0),
  // The accent also marks non-text affordances (rims, selected icons), where
  // WCAG 2.1 asks for 3:1 rather than 4.5:1.
  _Role('accentRim', colors.accent, 3.0),
  _Role('personal', colors.personal, 4.5),
  _Role('work', colors.work, 4.5),
  _Role('home', colors.home, 4.5),
];

/// Pairs that miss their WCAG floor with the current Liquid tokens. These are
/// token bugs for the theme owner to fix, not test exclusions: only these
/// exact combinations are tolerated, every other combination is still
/// asserted, and each ratio is printed so the gap stays visible. Once a token
/// is fixed the pair passes normally (and the line can be deleted).
const Set<String> _knownGaps = <String>{};

void main() {
  test('LiquidTokens ink matches the shipped Liquid palettes', () {
    const light = LiquidTokens.light;
    const dark = LiquidTokens.dark;
    expect(light.ink, SundialColors.liquidLight.text);
    expect(light.inkSoft, SundialColors.liquidLight.textSecondary);
    expect(light.inkFaint, SundialColors.liquidLight.textTertiary);
    expect(dark.ink, SundialColors.liquidDark.text);
    expect(dark.inkSoft, SundialColors.liquidDark.textSecondary);
    expect(dark.inkFaint, SundialColors.liquidDark.textTertiary);
  });

  for (final brightness in Brightness.values) {
    final name = brightness == Brightness.dark ? 'dark' : 'light';
    final tokens = LiquidTokens.of(brightness);
    final colors = brightness == Brightness.dark ? SundialColors.liquidDark : SundialColors.liquidLight;
    final surfaces = _glassSurfaces(tokens);
    final roles = _roles(colors);

    test('liquid $name text tokens meet WCAG AA over every worst-case glass surface', () {
      for (final surface in surfaces) {
        for (final role in roles) {
          final ratio = LiquidTokens.contrast(role.color, surface.color);
          final key = '$name|${surface.backdrop}|${surface.wash}|${role.name}';
          final label = '$name ${role.name} over ${surface.label} ${_hex(surface.color)}';
          final knownGap = ratio < role.minimum && _knownGaps.contains(key);
          // Printed so the measured table can be kept in the docs/report.
          // ignore: avoid_print
          print(
            '${knownGap ? 'KNOWN GAP ' : ''}$label: ${ratio.toStringAsFixed(2)}:1 (min ${role.minimum}:1)',
          );
          if (!knownGap) {
            expect(ratio, greaterThanOrEqualTo(role.minimum), reason: label);
          }
        }
      }
    });

    test('liquid $name onAccent is legible on accent', () {
      final ratio = LiquidTokens.contrast(colors.onAccent, colors.accent);
      // ignore: avoid_print
      print('$name onAccent / accent: ${ratio.toStringAsFixed(2)}:1 (min 4.5:1)');
      expect(ratio, greaterThanOrEqualTo(4.5));
    });

    test('liquid $name ink is legible on the flat solid fallback', () {
      final ratio = LiquidTokens.contrast(tokens.ink, colors.surface);
      // ignore: avoid_print
      print('$name ink / solid surface ${_hex(colors.surface)}: ${ratio.toStringAsFixed(2)}:1 (min 4.5:1)');
      expect(ratio, greaterThanOrEqualTo(4.5));
    });
  }
}

# Liquid Glass style

Status: **shipped on main (2026-12-17).** This document is the design contract,
the implementation manual and the record of what shipped for the third named
visual style: **Liquid Glass**.

The reference is [Artefact](https://github.com/ArtefactApp/Artefact) (Kotlin,
Jetpack Compose, Kyant's vendored backdrop library). Its `DESIGN.md`, its
`ui/glass/` package and its `backdrop/` effects are the quality bar. Sundial is
Flutter, so the *results* are ported, not the code.

## 1. What Artefact does, and what we port

| Artefact piece | What it is | Sundial (Flutter) |
|---|---|---|
| Backdrop = recorded layer under the glass | every glass surface blurs, saturates and **refracts** what is behind it | `BackdropFilter` blur + saturation matrix (`ImageFilter.compose`), `BackdropGroup`/`BackdropFilter.grouped` to share one capture |
| `lens()` AGSL shader | SDF rounded-rect refraction band at the edge, optional dispersion | **Not ported**: see "Engine constraint" below. Painted optics replace it |
| `Highlight` AGSL shader | angled specular rim: `pow(abs(dot(grad(sd), normal)), falloff)` | `assets/shaders/glass_optics.frag`, painted with a `FragmentShader` in a `CustomPainter` (paint-path shaders work on both targets) |
| `glass()` / `wash()` wash + dim layer | tinted wash over the blurred backdrop, heavier dim under text | `GlassSurface` wash + `glassDim` |
| `GlassStyle` presets | Default / Frosted / Crystal / Lite, user-tunable | `SundialGlassPreset` (clear / frosted / crystal / lite) in Settings ▸ Glass |
| `GlassCircle`, `GlassPill`, `GlassChip`, `glassBar()` | glass controls | `GlassIconButton`, `GlassPill`, `GlassChip`, floating shelves |
| `GlassCard`, `WashPanel`, `GlassListPanel` | frosted panels | `SoftCard`, `SundialShelf`, sheet/menu panels |
| `GlassSheet`, `GlassDialog`, `GlassMenu`, `GlassToast` | overlays | `AppSheet`, dialogs, `SundialMenuButton`, `SundialNotice` |
| `GlassTextField` | field on glass | `SundialTextField`, `SundialSearchField`, `SundialSelectField` |
| `GlassMotion` springs, `LiquidMorph` | spring specs, button→menu morph, press jelly | `lib/core/glass/glass_motion.dart`: `GlassMotion` named specs, `GlassPress`, `GlassMorph` |
| `Haptics` `Feel` | composition haptics | `HapticFeedback` mapping on Android; no-op elsewhere |
| `GlassSettings.adaptive` | adaptive ink from screen luminance | **Simplified**: ink comes from the style tokens; a contrast-safe dim keeps text legible on every backdrop (no per-frame PixelCopy) |
| Wallpaper Aurora | soft aurora behind the glass | `LiquidEnvironment` painter: slow aurora blobs + light bloom |
| `Candy` accents (Sky, Tomato, Lemon, Mint…) | fixed accent set | `LiquidTokens` accents (sky accent, tomato danger, lemon warning, mint success) |

### Engine constraint (verified on the device and the desktop)

`ui.ImageFilter.shader` is the only way Flutter lets a shader read the live
backdrop. On this Flutter (3.50.1, Impeller) a shader used that way does not
receive usable fragment coordinates or uniforms: a probe that renders a
checkerboard from `FlutterFragCoord()` comes out a flat colour on both the
Linux desktop (Impeller OpenGLESSDF) and the Huawei P10 (Android). The same
probe in the normal paint path renders the checkerboard correctly, with exact
uniform values.

So the liquid look is built from what is dependable on both targets:

1. a real **backdrop pass** (`ImageFilter.blur` + saturation/brightness colour
   matrix) — the part that makes glass read as glass over moving content;
2. a **painted optics pass** — the specular rim, the inner bevel, the prismatic
   edge and the drop shadow — run through `glass_optics.frag` in the paint
   path, which is where the Kyant highlight shader works;
3. the **aurora environment** behind everything, which is what gives the blur
   and the rim something to react to.

If `ImageFilter.shader` becomes reliable later, the lens band slots into the
same `SundialGlassSpec` (the `lensHeight` / `lensAmount` fields are kept).

## 2. Tokens

`lib/theme/liquid_colors.dart` — `LiquidTokens`, one const per brightness.
Screens read them through `context.mc` (`SundialColors`) like every other
style; the tokens only exist to fill those roles and the glass recipes.

| Token | Light | Dark | Use |
|---|---|---|---|---|
| `auroraTop` / `auroraBottom` | `#DCEAFF` / `#EFE5FF` | `#05070D` / `#0B1120` | Environment gradient |
| blobs A … E | `#7FCBFF`, `#8FEED0`, `#CDBEFF`, `#FFD2B5`, `#FFE9B5` | `#1B5CFF`, `#0C7F6C`, `#6A3DFF`, `#B36B00`, `#3A56A8` | Aurora blobs |
| `pageBg` | `#EDF2FB` | `#070A11` | Flat base (edge blur, fallbacks) |
| `surface` / `surfaceAlt` / `surfaceHigh` | `#FFFFFF` / `#F3F7FE` / `#E6EDF9` | `#111827` / `#161E2E` / `#1D2738` | Solid fallbacks |
| `ink` / `inkSoft` / `inkFaint` | `#0E1320` / `#3A4A61` / `#55647A` | `#F2F6FF` / `#C2CFE3` / `#97A7BF` | Text |
| `accent` / `accentSoft` / `onAccent` | `#0A52BE` / `#D6E6FF` / `#FFFFFF` | `#8CC5FF` / `#102544` / `#04121F` | Primary action, selection |
| `danger` / `dangerSoft` | `#A82019` / `#FFE1DE` | `#FFABA4` / `#3A1512` | Tomato |
| `warning` / `warningSoft` | `#7A4A00` / `#FFEBC2` | `#FFC46B` / `#3A2807` | Lemon |
| `success` / `successSoft` | `#0A6349` / `#C8F4E3` | `#5FE0B8` / `#0C2F27` | Mint |
| spaces `personal` / `work` / `home` | `#9C3616` / `#0A52BE` / `#0A6349` | `#FFB683` / `#8CC5FF` / `#5FE0B8` | Space accents |
| `glassWash` | `#FFFFFF` @ 0.33 | `#0C1526` @ 0.45 | Glass tint over the backdrop |
| `glassWashStrong` | `#FFFFFF` @ 0.50 | `#0C1526` @ 0.60 | Panels carrying body text |
| `glassRim` | `#FFFFFF` @ 0.95 | `#FFFFFF` @ 0.30 | Specular rim |
| `glassEdge` | `#FFFFFF` @ 0.60 | `#FFFFFF` @ 0.14 | Hairline edge |
| `glassShadow` | `rgba(16, 24, 48, 0.12)` | `rgba(0, 0, 0, 0.5)` | Drop shadow |
| `glassDim` | `#FFFFFF` @ 0.16 | `#050912` @ 0.35 | Reading layer under text |

The semantic colours were tuned until every role met its WCAG floor on the
worst-case wash-over-aurora surface (`test/liquid_contrast_test.dart` has no
excepted pairs): body and secondary text, accent, danger, warning, success and
the three space accents at 4.5:1; tertiary text and the accent rim at 3:1.

Type: **Plus Jakarta Sans** (SIL OFL, bundled with its OFL.txt), the same family
Artefact uses. Weights 400 / 500 / 600 / 700 plus italic 400 / 600, matching the
existing `Nunito` / `Open Sans` font declarations.

Contrast: `test/liquid_contrast_test.dart` checks ink/inkSoft/accent/danger/
warning/success against the wash colours composited over the brightest and
darkest aurora stops for both brightnesses (WCAG 2.1, 4.5:1 for body text).

## 3. Glass primitives (`lib/core/glass/`)

```dart
// glass_spec.dart
enum SundialGlassPreset { clear, frosted, crystal, lite }

@immutable
class SundialGlassSpec {
  final SundialGlassPreset preset;
  final double blurSigma;      // backdrop blur in logical px
  final double saturation;     // vibrancy 1.0 = unchanged
  final double brightness;     // 0 = unchanged, -0.3 darkens a dark menu
  final Color wash;            // tint over the blurred backdrop
  final Color dim;             // reading layer (panels that carry text)
  final Color rim;             // specular rim
  final double rimAngle;       // radians, 0.785 = top-left light
  final double rimFalloff;     // pow() sharpness of the rim
  final Color bevel;           // inner thickness shading
  final double prism;          // 0..1 chromatic edge strength
  final Color edge;            // 1px hairline
  final List<BoxShadow> shadow;   // floating chrome only
  final bool solid;            // reduce transparency / performance
  final Color solidFill;
  final double lensHeight;     // reserved (see engine constraint)
  final double lensAmount;     // reserved
  ...
  factory SundialGlassSpec.resolve(SundialGlassPreset preset, Brightness b,
      {bool solid = false, bool floating = false, bool menu = false});
}
```

```dart
// glass_surface.dart
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    required this.child,
    required this.spec,
    this.borderRadius = const BorderRadius.all(Radius.circular(SundialRadii.lg)),
    this.padding,
    this.margin,
    this.wash,            // override
    this.shadows,         // override
    this.optics = true,   // paint rim/bevel/prism
    this.clipBehavior = Clip.antiAlias,
  });
}
```

`GlassSurface` paints, bottom to top:

1. optional drop shadow (`BoxShadow`, floating chrome only);
2. `ClipRRect` → `BackdropFilter(filter: ImageFilter.compose(outer: blur,
   inner: ColorFilter.matrix(saturation/brightness matrix)))`;
3. the wash (a `ColoredBox`), then `dim` when `spec.dim.a > 0`;
4. the child;
5. `CustomPaint(foregroundPainter: GlassOpticsPainter(spec, radius))` — rim
   light (`glass_optics.frag`, `BlendMode.plus`), inner bevel, prism edge and
   hairline edge.

When `spec.solid` is true (reduce transparency or performance mode) it degrades
to a flat `DecoratedBox` with `solidFill` and the hairline edge — no filter.

`GlassOpticsPainter` needs the compiled shader. `GlassPrograms` (a tiny
`ValueNotifier<FragmentShader?>` filled by `GlassPrograms.load()` at app start,
provided through `GlassScope`) hands it over; when it is null (widget tests,
startup frames, a device where shaders fail to load) the painter draws the rim
with a painted gradient arc so every widget test and screenshot still renders.

```dart
// glass_motion.dart
class GlassMotion {
  static const snappy = SpringDescription(mass: 1, stiffness: 520, damping: 32);
  static const bouncy = SpringDescription(mass: 1, stiffness: 420, damping: 22);
  static const gentle = SpringDescription(mass: 1, stiffness: 300, damping: 30);
  static const pressScale = 0.94;      // Artefact's jelly press
  static const unfold = Duration(milliseconds: 260);
  static const fold = Duration(milliseconds: 180); // leaving is faster
}
```

`GlassPress` — pressable with a spring scale (no ripple), honours
`disableAnimations` and performance mode.
`GlassMorph` — animates shape (circle → rounded rect) and scale, used by the add
button and menus opening out of a round button.

```dart
// liquid_environment.dart
class LiquidEnvironment extends StatefulWidget; // aurora blobs + bloom
```

One `CustomPainter` in a `RepaintBoundary`, five slow drifting radial blobs
(24–60 s loops), static when `performanceMode` or reduce-motion is set.

## 4. Component recipes

| Component | Liquid recipe |
|---|---|
| `SoftCard` | `GlassSurface` (`clear` preset, radius 24), `dim` on, no shadow |
| `SundialShelf` (nav bar, dock, shelves) | floating `GlassSurface` (`floating: true`, radius 34) with shadow, blur 18 |
| `SundialSidebar` | floating rail: glass on the rail items, the rail itself keeps the background visible |
| `SundialNavBar` selected lens | candy pill: accent fill, white ink, inner gloss; slides with `GlassMotion.snappy` |
| `AppSheet` | glass sheet, radius 32 top, drag handle, scrim blur |
| `SundialMenuButton` | `menu` preset (blur ×1.5, slight brightness lift, no dim), radius 20, opens with `GlassMorph` |
| `SundialTextField` / search / select | inset glass well: wash + inner bevel, accent rim on focus |
| `SundialSegmented` | glass track, candy thumb sliding with `snappy` |
| `TinySwitch` | glass track, white thumb with spring |
| `SundialProgress` | glass track, candy fill |
| `GlassIconButton` / `Pressable` | `GlassPress` + circular glass at 40 dp |
| `AppEmptyState` / `SundialNotice` | glass panel / glass toast capsule |
| `SundialPage` header | floating glass round buttons (back, actions), title in ink |
| Calendar blocks, task cards, chips | tokens only: candy tint fills (`accent`, `personal`, `work`, `home`) at 0.16 alpha over the card wash + 1px tinted edge |
| Settings rows | glass sections (radius 24), rows flat on the glass, 28 px icons in candy tiles |

## 5. Sound pack — `SundialSoundPack.liquid`

Seventeen cues, procedurally synthesised by `tool/generate_sounds.dart`
(`_Pack(name: 'liquid', …)`), written to `assets/sounds/liquid/*.wav` and
`android/app/src/main/res/raw/sundial_liquid_*.wav`.

Character: **blown glass and water** — pure sine partials (1, 2.0, 3.0, 4.2)
with a fast exponential decay, a short downward pitch glide on the body
(60→0 cents over the first 40 ms) so a tap reads as a droplet rather than a
click, and a soft attack (3–6 ms) so nothing clips. Level peaks at 0.46.
`tap`, `check`, `uncheck` are tick-sized (< 90 ms); `complete`, `confirm`,
`finish` are 2–3 note glass chords; `error` is a dull double knock (no
sines above 900 Hz).

Selecting the Liquid style switches the sound pack to `liquid` (mirroring what
Aero does); the user can still pick any pack afterwards.

## 6. Settings

`Settings ▸ Appearance`:

- **Style**: Classic / Aero / Liquid (segmented, three segments).
- **Glass** (only while Liquid is selected): preset segmented
  Clear / Frosted / Crystal / Lite, and a **Reduce transparency** switch that
  draws every glass surface solid (also forced by Performance mode and by the
  platform's high-contrast / reduce-transparency accessibility flag).

`Settings ▸ Sounds`: the pack segmented gains **Liquid**.

New `AppSettings` fields: `glassPreset` (enum, default `clear`) and
`reduceTransparency` (bool, default false), both persisted as setting records
and therefore synced/backed up with the rest.

## 7. Tests and verification

Widget/unit (all in `flutter test`):

- `test/liquid_contrast_test.dart` — every text token against both wash
  composites over the brightest/darkest aurora stops, light and dark.
- `test/style_system_test.dart` — extended: `liquid` resolves with its own
  palette/font/environment, performance mode drops blur and shadows, and the
  existing date-picker legibility loop covers the new style.
- `test/liquid_glass_test.dart` — `GlassSurface` paints a `BackdropFilter` with
  the composed blur+colour filter, the wash and the optics painter; solid mode
  paints no filter; `GlassPress` scales on press and releases.
- `test/liquid_kit_test.dart` — kit widgets under the Liquid theme (card,
  shelf, sheet, menu, field, segmented, switch, progress) build and expose the
  expected glass pieces.
- `test/sound_assets_test.dart` — already iterates `SundialSoundPack.values`,
  so the new pack is covered by the generator + rename checks.
- `test/l10n_test.dart` — the new ARB keys exist in both locales.

On-device (Android MAR-LX3A + Linux desktop):

1. `flutter analyze`, `dart format --line-length 110 --set-exit-if-changed` on
   the touched files, full `flutter test`.
2. Build the debug APK, install, switch Settings ▸ Style ▸ Liquid, walk every
   tab and the main secondary pages in light and dark, capture screenshots,
   review them, fix what is off.
3. Run the Linux desktop build the same way for the wide layout.
4. Record the run in `docs/device-run-<date>.md`, `docs/device-checklist.md`
   and `docs/progress.md`.

## 8. File ownership (parallel waves)

| Area | Files |
|---|---|
| Core (parent) | `lib/core/glass/**`, `lib/theme/liquid_colors.dart`, `lib/theme/sundial_style.dart`, `lib/theme/app_theme.dart`, `lib/models/**`, `lib/state/settings_controller.dart`, `lib/l10n/*.arb`, `pubspec.yaml`, `assets/fonts/PlusJakartaSans/**`, `assets/shaders/glass_optics.frag`, `tool/generate_sounds.dart`, `lib/core/sound/sound_service.dart` |
| Kit agent | `lib/core/widgets/**`, `lib/app/**` |
| Features agent | `lib/features/**` except `lib/features/settings/**` |
| Settings agent | `lib/features/settings/**`, `test/liquid_settings_test.dart` |
| Tests agent | `test/style_system_test.dart`, `test/aero_contrast_test.dart`, new `test/liquid_*.dart`, `test/glass_*.dart` |
| Docs agent | `docs/liquid-glass.md` (final), `docs/progress.md`, `docs/device-checklist.md`, `CHANGELOG.md` |

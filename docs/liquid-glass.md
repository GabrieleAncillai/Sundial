# Liquid Glass style

Status: **shipped on main (2026-12-17), material pass 2026-12-18.** This document
is the design contract, the implementation manual and the record of what shipped
for the third named visual style: **Liquid Glass**.

The reference is [Artefact](https://github.com/ArtefactApp/Artefact) (Kotlin,
Jetpack Compose, Kyant's vendored backdrop library). Its `DESIGN.md`, its
`ui/glass/` package and its `backdrop/` effects are the quality bar. Sundial is
Flutter, so the *results* are ported, not the code.

## 1. What Artefact does, and what we port

| Artefact piece | What it is | Sundial (Flutter) |
|---|---|---|
| Backdrop = recorded layer under the glass | every glass surface blurs, saturates and **refracts** what is behind it | `BackdropFilter` blur + saturation matrix (`ImageFilter.compose`), `BackdropGroup`/`BackdropFilter.grouped` to share one capture |
| `lens()` AGSL shader | SDF rounded-rect refraction band at the edge, optional dispersion | **Not ported**: see "Engine constraint" below. Painted optics replace it |
| `Highlight` AGSL shader | angled specular rim | `assets/shaders/glass_optics.frag`: directional rim + top sheen (+ Crystal prism fringe), painted in a `CustomPainter` (paint-path shaders work on both targets) |
| `glass()` / `wash()` wash + dim layer | tinted wash over the blurred backdrop, heavier dim under text | `GlassSurface` wash gradient + optional dim (`glassDim` is off by default) |
| `GlassStyle` presets | Default / Frosted / Crystal / Lite, user-tunable | `SundialGlassPreset` (clear / frosted / crystal / lite) in Settings ▸ Glass |
| `GlassCircle`, `GlassPill`, `GlassChip`, `glassBar()` | glass controls | `GlassIconButton`, `GlassPill`, `GlassChip`, floating shelves |
| `GlassCard`, `WashPanel`, `GlassListPanel` | frosted panels | `LiquidCard` (card stock), `SundialShelf`, sheet/menu panels |
| `GlassSheet`, `GlassDialog`, `GlassMenu`, `GlassToast` | overlays | `AppSheet`, dialogs, `SundialMenuButton`, `SundialNotice` |
| `GlassTextField` | field on glass | `SundialTextField`, `SundialSearchField`, `SundialSelectField` |
| `GlassMotion` springs, `LiquidMorph` | spring specs, button→menu morph, press jelly | `lib/core/glass/glass_motion.dart`: `GlassMotion` named specs, `GlassPress`, `GlassMorph` |
| `Haptics` `Feel` | composition haptics | `HapticFeedback` mapping on Android; no-op elsewhere |
| `GlassSettings.adaptive` | adaptive ink from screen luminance | **Simplified**: ink comes from the style tokens; contrast-checked wash keeps text legible on every backdrop (no per-frame PixelCopy) |
| Wallpaper Aurora | soft aurora behind the glass | `LiquidEnvironment` painter: three-stop sky + five blooms, no dots or grid |
| `Candy` accents (Sky, Tomato, Lemon, Mint…) | fixed accent set | `LiquidTokens` accents (deep sky accent, tomato danger, amber warning, mint success) |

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
2. a **painted optics pass** — a crisp directional rim (top-left lit, shadow
   side soft), a soft top sheen and, for Crystal only, a faint prismatic corner
   fringe. No dark bevel: the earlier inner bevel read as moulded plastic;
3. the **aurora environment** behind everything: a calm three-stop wall with
   five soft blooms, no dots and no grid, which gives the blur and the rim
   something to react to;
4. a **material hierarchy**: real glass is for chrome that floats (header,
   dock, sidebar, sheets, menus, round buttons, fields, chips). Content sits on
   `LiquidCard` stock — a translucent soft gradient with a hairline and top
   sheen, no backdrop pass — so cards stay readable and scrolling stays cheap.

If `ImageFilter.shader` becomes reliable later, the lens band slots into the
same `SundialGlassSpec` (the `lensHeight` / `lensAmount` fields are kept).

## 2. Tokens

`lib/theme/liquid_colors.dart` — `LiquidTokens`, one const per brightness.
Screens read them through `context.mc` (`SundialColors`) like every other
style; the tokens only exist to fill those roles and the glass recipes.

| Token | Light | Dark | Use |
|---|---|---|---|
| `auroraTop` / `auroraMid` / `auroraBottom` | `#9AB4DC` / `#B3C5E8` / `#A8BEE3` | `#0A0B1E` / `#12112E` / `#0B0E28` | Environment gradient |
| blobs A … E | `#D6F5F6`, `#DCC8F6`, `#F8C6E2`, `#8AA4D7`, `#FFFFFF` | `#1E6FD9`, `#7C3AED`, `#D62C86`, `#3B4FD8`, `#A5B4FF` | Aurora blooms (painted at `blobStrengths`) |
| `bloom` | white @ 0.16 | `#A5B4FF` @ 0.05 | Top-left light bloom |
| `pageBg` | `#A9BFE4` | `#0A0B1E` | Flat base (fallbacks, edge fade) |
| `surface` / `surfaceAlt` / `surfaceHigh` | `#FFFFFF` / `#F3F7FE` / `#E6EDF9` | `#14122F` / `#191737` / `#221F47` | Solid fallbacks |
| `ink` / `inkSoft` / `inkFaint` | `#172033` / `#3D4B63` / `#50607A` | `#EEF1FF` / `#C3CAE6` / `#99A3C4` | Text |
| `accent` / `accentSoft` / `onAccent` | `#0A4AAE` / `#D6E6FB` / `#FFFFFF` | `#97CAFF` / `#162A52` / `#06121F` | Primary action, selection |
| `danger` / `dangerSoft` | `#9A1E18` / `#FFE1DE` | `#FFB8B2` / `#3A1512` | Tomato |
| `warning` / `warningSoft` | `#6B4100` / `#FFEBC2` | `#FFC46B` / `#3A2807` | Lemon |
| `success` / `successSoft` | `#085840` / `#C8F4E3` | `#5FE0B8` / `#0C2F27` | Mint |
| spaces `personal` / `work` / `home` | `#8E2F12` / `#0A4AAE` / `#085840` | `#FFB683` / `#97CAFF` / `#5FE0B8` | Space accents |
| `glassWash` | `#FFFFFF` @ 0.32 | `#C9D2FF` @ 0.12 | Glass tint over the blurred backdrop |
| `glassWashStrong` | `#F3F6FC` @ 0.86 | `#1A1B3C` @ 0.86 | Frost wash for sheets, menus, fields |
| `glassRim` / `glassRimSoft` | white @ 0.72 / white @ 0.22 | white @ 0.28 / white @ 0.05 | Specular rim, lit / shadow side |
| `glassEdge` | `#FFFFFF` @ 0.55 | `#FFFFFF` @ 0.12 | Hairline edge |
| `glassShadow` | `rgba(23,32,51,0.10)` | `rgba(0,0,0,0.35)` | Soft floating shadow (one layer) |
| `glassDim` | transparent | transparent | Reading layer (off: the wash carries legibility) |

Content cards are not `glassWash`: `SundialGlassSpec.cardGradient` is the card
stock (white 62→47% light, `#A5B4FF` 11→6.5% dark) with `cardEdge` and a top
`cardSheen`. An optional `tint` mixes a category/space colour into that stock.

The semantic colours were tuned until every role met its WCAG floor on the
worst-case glass surface: wall stops, each bloom composited over the top and
bottom stops at its designed strength, and the top-left bloom, each under
`glassWash` and `glassWashStrong` (`test/liquid_contrast_test.dart` has no
excepted pairs): body and secondary text, accent, danger, warning, success and
the three space accents at 4.5:1; tertiary text and the accent rim at 3:1.

Type: **Plus Jakarta Sans** (SIL OFL, bundled with its OFL.txt), the same family
Artefact uses. Weights 400 / 500 / 600 / 700 plus italic 400 / 600, matching the
existing `Nunito` / `Open Sans` font declarations.

## 3. Glass primitives (`lib/core/glass/`)

```dart
// glass_spec.dart
enum SundialGlassPreset { clear, frosted, crystal, lite }

@immutable
class SundialGlassSpec {
  final SundialGlassPreset preset;
  final double blurMultiplier;   // blur in logical px × this
  final double saturation;       // vibrancy 1.0 = unchanged
  final double brightnessOffset; // menu lift/dim
  final double tint;             // wash alpha multiplier
  final double prism;            // 0..1 chromatic corner fringe
  final bool solid;              // reduce transparency / performance / Lite
  ...                            // wash, washStrong, cardGradient, cardEdge,
                                 // rim, rimSoft, edge, shadow, surfaceWash
  factory SundialGlassSpec.resolve(SundialGlassPreset preset, Brightness b,
      {bool performanceMode = false, bool reduceTransparency = false,
      bool floating = false, bool menu = false});
}
```

```dart
// glass_surface.dart
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    required this.child,
    this.spec, this.radius, this.borderRadius, this.padding, this.margin,
    this.blur = 12, this.wash, this.dim, this.shadows, this.optics = true,
    this.grouped = false,
  });
}
```

`GlassSurface` paints, bottom to top:

1. optional soft ambient shadow (floating chrome only);
2. `ClipRRect` → `BackdropFilter(filter: ImageFilter.compose(outer: blur,
   inner: ColorFilter.matrix(saturation/brightness matrix)))`;
3. the wash — a subtle vertical gradient (top ×1.10 alpha → bottom ×0.86) of
   `spec.surfaceWash` (`menu` uses the frost wash, everything else the light
   glass wash) — then `dim` when a caller asked for one;
4. the child;
5. `CustomPaint(foregroundPainter: GlassOpticsPainter(spec, radius))` — the
   specular rim, the top sheen and the Crystal prism fringe.

When `spec.solid` is true (reduce transparency, performance mode or Lite) it
degrades to a flat `DecoratedBox` with `solidFill` and the hairline edge — no
filter, no optics.

`LiquidCard` (`lib/core/widgets/glass_kit.dart`) is the content surface: card
stock gradient, optional `tint` (category/space colour), `fill` for explicit
hero cards, `opaque` for a panel that covers other content (the Plan month
sheet), hairline + top sheen, no backdrop filter.

`GlassOpticsPainter` needs the compiled shader. `GlassPrograms` (a tiny
`ValueNotifier<FragmentShader?>` filled by `GlassPrograms.load()` at app start)
hands it over; when it is null (widget tests, startup frames, a device where
shaders fail to load) the painter draws the rim and sheen with gradients so
every widget test and screenshot still renders.

```dart
// glass_motion.dart
class GlassMotion {
  static const snappy = SpringDescription(mass: 1, stiffness: 640, damping: 38);
  static const pressScale = 0.945;
  static const unfold = Duration(milliseconds: 240);
  static const fold = Duration(milliseconds: 160);
}
```

`GlassPress` — pressable with a spring scale (no ripple), honours
`disableAnimations` and performance mode.
`GlassMorph` — animates shape (circle → rounded rect) and scale, used by the add
button and menus opening out of a round button.

```dart
// liquid_environment.dart
class LiquidEnvironment extends StatefulWidget; // aurora wall + 5 blooms
```

One `CustomPainter` in a `RepaintBoundary`: a three-stop wall gradient and five
slowly drifting blooms at their token strengths (56 s loop), static when
`performanceMode` or reduce-motion is set. `AppBackground` skips the dots/grid
pattern entirely in Liquid.

## 4. Component recipes

| Component | Liquid recipe |
|---|---|
| `SoftCard` / `LiquidCard` | content card stock, radius 24, optional tint/fill; no backdrop filter |
| `SoftCard(color:)` | opaque colour = `fill` hero card; translucent colour = tint |
| `SundialShelf` (nav bar, dock, shelves) | floating `GlassSurface`, radius 32, blur 20, one soft shadow |
| `SundialNavBar` selected lens | `GlassCandyPill`: accent gradient, 1.2 dp rim, no glow, 52 dp tall; outlined glyphs in `onAccent` |
| `SpacesShelf` | the same shelf + lens tinted with the active space colour |
| `SundialSidebar` (desktop) | floating glass rail; selected row uses the accent gradient and `onAccent` ink |
| Mobile header | one floating glass capsule (blur 16, radius 26); add button + flat ink icons |
| `AppSheet` / dialog / menus | `menu: true` frost glass (blur 26, `glassWashStrong`), radius 28–32 |
| `SundialTextField` / search / select / date | `GlassWell`: glass well, blur 8, hairline, accent focus rim |
| `SundialSegmented` | glass track (blur 10) + flat accent thumb sliding on `snappy` |
| `TinySwitch` | flat track (accent when on, ink/white 12–14% when off) + white thumb with spring |
| `SundialProgress` | flat track (ink/white 10–12%) + accent fill |
| `GlassIconButton` / `Pressable` | `GlassPress` + circular glass at 40 dp (`flat: true` inside glass bars) |
| `AppEmptyState` / `SundialNotice` | `LiquidCard` panel / floating glass toast capsule |
| `SundialPage` header | floating glass round buttons (back, actions), title in ink |
| Task cards | `LiquidCard(tint: space colour)`; urgent gets the danger hairline; no nested card |
| Calendar chips, tag chips | 12% candy tint + 32% tinted hairline (or card hairline when idle) |
| Plan month / timeline panels | `LiquidGlassPanel(opaque: true)` so a folded panel hides the timeline |
| Settings sections | `SoftCard` → `LiquidCard`, rows flat, 28 px icons in candy tiles |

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
- The Background row is hidden while Liquid is selected: Liquid always paints
  its aurora, never dots or the grid.

`Settings ▸ Sounds`: the pack segmented gains **Liquid**.

New `AppSettings` fields: `glassPreset` (enum, default `clear`) and
`reduceTransparency` (bool, default false), both persisted as setting records
and therefore synced/backed up with the rest.

## 7. Tests and verification

Widget/unit (all in `flutter test`):

- `test/liquid_contrast_test.dart` — every text token against every wall stop,
  each bloom at its designed strength, the bloom, both washes, light and dark.
- `test/style_system_test.dart` — extended: `liquid` resolves with its own
  palette/font/environment, performance mode drops blur and shadows, and the
  existing date-picker legibility loop covers the new style.
- `test/liquid_glass_test.dart` — `GlassSurface` paints a `BackdropFilter` with
  the composed blur+colour filter, the wash gradient and the optics painter;
  solid mode paints no filter; `GlassPress` scales on press and releases.
- `test/liquid_kit_test.dart` — kit widgets under the Liquid theme (card,
  shelf, sheet, menu, field, segmented, switch, progress) build and expose the
  expected pieces.
- `test/liquid_features_test.dart` — calendar/task/tag/journal/home/stats
  recipes use the liquid surfaces and tints.
- `test/liquid_settings_test.dart` — style segment, Glass section, sound pack.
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

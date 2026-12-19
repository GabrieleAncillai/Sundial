# Liquid Glass style

Status: **shipped on main (2026-12-17), material pass 2026-12-18, real-lens
pass 2026-12-19.** This document is the design contract, the implementation
manual and the record of what shipped for the third named visual style:
**Liquid Glass**.

The reference is [Artefact](https://github.com/ArtefactApp/Artefact) (Kotlin,
Jetpack Compose, Kyant's vendored backdrop library). Its `DESIGN.md`, its
`ui/glass/` package and its `backdrop/` effects are the quality bar. Sundial is
Flutter, so the *results* are ported, not the code.

## 1. What Artefact does, and what we port

| Artefact piece | What it is | Sundial (Flutter) |
|---|---|---|
| Backdrop = recorded layer under the glass | every glass surface blurs, saturates and **refracts** what is behind it | `BackdropFilter`: vibrancy/brightness colour matrix + blur, with the lens shader inside the same composed filter (below) |
| `lens()` AGSL shader | SDF rounded-rect refraction band at the edge, optional depth + chromatic dispersion | `assets/shaders/glass_lens.frag` via `ui.ImageFilter.shader` — real refraction, depth pull and dispersion (Crystal, dark), run inside the backdrop pass |
| `Highlight` AGSL shader | angled specular rim | `assets/shaders/glass_optics.frag`: directional rim (SDF-gradient dot light normal, falloff 2.3), inner glow, top sheen, Crystal prism tint; painted over the child in `BlendMode.plus` |
| `glass()` / `wash()` wash + dim layer | tinted wash over the blurred backdrop, heavier dim under text | `GlassSurface` wash gradient + reading dim (`glassDim`: smoke in dark, milk in light) |
| `GlassStyle` presets | Default / Frosted / Crystal / Lite | `SundialGlassPreset` (clear / frosted / crystal / lite) in Settings ▸ Appearance |
| `GlassCircle`, `GlassPill`, `GlassChip`, `glassBar()` | glass controls | `GlassIconButton`, `GlassPill`, `GlassChip`, floating shelves |
| `GlassCard`, `WashPanel`, `GlassListPanel` | frosted panels | `LiquidCard` (real glass card), `SundialShelf`, sheet/menu panels |
| `GlassSheet`, `GlassDialog`, `GlassMenu`, `GlassToast` | overlays | `AppSheet`, dialogs, `SundialMenuButton`, `SundialNotice` |
| `GlassTextField` | field on glass | `SundialTextField`, `SundialSearchField`, `SundialSelectField` |
| `GlassMotion` springs, `LiquidMorph` | spring specs, press jelly | `lib/core/glass/glass_motion.dart`: `GlassMotion`, `GlassPress`, `GlassMorph` |
| `GlassSettings.adaptive` | adaptive ink from screen luminance | **Simplified**: ink comes from contrast-checked tokens; no per-frame PixelCopy |
| Wallpaper Aurora / Liquid | soft aurora or liquid loops behind glass | `LiquidEnvironment`: static liquid-light wallpaper — five fog pools, five organic neon (or pastel) loops, top-left bloom |
| `Candy` accents | fixed accent set | `LiquidTokens` accents (deep sky accent, tomato danger, amber warning, mint success) |

### Impeller image-filter shader notes (verified on this engine build)

These are the hard-won rules; do not regress them:

1. **`ui.ImageFilter.shader` works** on Flutter 3.50.1 Impeller (Linux desktop
   `OpenGLESSDF`; the same shader compiles on Android). The earlier probe that
   concluded it was unusable fed it a paint-path shader without the image-filter
   contract (first uniform `vec2`, first sampler input).
2. **The shader receives the whole backdrop texture and global fragment
   coordinates.** The engine-set first uniform `uSize` is the backdrop texture
   size (full layer, not the widget). The lens therefore carries `uRect` and
   `uRectSize` written at paint time by `_LensUniformScope` (a `RenderProxyBox`
   that reads `localToGlobal` and `size`, × device pixel ratio). Geometry is
   computed in `coord - uRect`, texture taps divide by `uSize`.
3. **`ImageFilter.compose` drops the shader if it is the outer filter.** On this
   build `compose(outer: shaderFilter, inner: blurFilter)` renders as if the
   shader were absent. Compose with the shader **inside**:
   `compose(outer: blurAndColor, inner: ImageFilter.shader(...))`. The lens
   refracts the sharp backdrop and the blur runs after it; lowering the blur
   multipliers keeps the bend crisp.
4. **GLES sampling is y-flipped**: `tap()` flips `uv.y` under
   `IMPELLER_TARGET_OPENGLES`; geometry coordinates were top-left in the bare
   matrix space on the verified Linux Impeller target.
5. **No nested backdrop stacks to get a different order.** A second
   `BackdropFilter` inside the first changes the inner filter's input texture
   space, breaking the `uRect` contract. Use one layer.
6. **Do not rely on offscreen `RepaintBoundary.toImage` to judge glass.**
   Offscreen captures can ghost child content into the backdrop (dark smears in
   light mode) that are absent from the real X11 window. Verify optics on a real
   window capture (`GDK_BACKEND=x11` + ImageMagick `import -window`) or on device.
7. The old `EdgeBlur` also used an outer-shader compose, so its edge-fade shader
   is dropped on this engine. Liquid no longer uses it: the nav shelf paints a
   gradient foot fade instead, and the header is a floating glass capsule.

## 2. Tokens

`lib/theme/liquid_colors.dart` — `LiquidTokens`, one const per brightness.
Screens read them through `context.mc` (`SundialColors`); the tokens fill those
roles and the glass recipes.

| Token | Light | Dark | Use |
|---|---|---|---|
| `auroraTop` / `auroraMid` / `auroraBottom` | `#C4D3F2` / `#E4EAFC` / `#B6C9EE` | `#04050F` / `#0A0B26` / `#05061A` | Environment gradient, foot fade |
| blobs A … E | `#9FE0EA`, `#C0A9F0`, `#FFCBBA`, `#93ABE6`, `#FFFFFF` | `#3D8BFF`, `#7C3AED`, `#B03BE0`, `#2B4BFF`, `#A5B4FF` | Fog pools + loop colours |
| blob strengths | `0.50, 0.46, 0.40, 0.32, 0.28` | `0.28, 0.30, 0.16, 0.24, 0.04` | Fog pool opacity (×0.85 dark) |
| `bloom` / `bloomStrength` | white @ 0.24 | `#A5B4FF` @ 0.06 | Top-left light pool |
| `pageBg` | `#A9BFE4` | `#0A0B1E` | Flat base fallback |
| `surface` / `surfaceAlt` / `surfaceHigh` | `#FFFFFF` / `#F3F7FE` / `#E6EDF9` | `#14122F` / `#191737` / `#221F47` | Solid fallbacks |
| `ink` / `inkSoft` / `inkFaint` | `#172033` / `#34425A` / `#4A5A74` | `#EEF1FF` / `#CED4EC` / `#B6C0DD` | Text |
| `accent` / `accentSoft` / `onAccent` | `#0A4AAE` / `#D6E6FB` / `#FFFFFF` | `#97CAFF` / `#162A52` / `#06121F` | Primary action, selection |
| `danger` / `dangerSoft` | `#9A1E18` / `#FFE1DE` | `#FFB8B2` / `#3A1512` | Tomato |
| `warning` / `warningSoft` | `#6B4100` / `#FFEBC2` | `#FFC46B` / `#3A2807` | Lemon |
| `success` / `successSoft` | `#085840` / `#C8F4E3` | `#5FE0B8` / `#0C2F27` | Mint |
| spaces `personal` / `work` / `home` | `#8E2F12` / `#0A4AAE` / `#085840` | `#FFB683` / `#97CAFF` / `#5FE0B8` | Space accents |
| `glassWash` | white @ 0.30 | `#C9D2FF` @ 0.12 | Glass tint over the backdrop |
| `glassWashStrong` | `#F3F6FC` @ 0.86 | `#1A1B3C` @ 0.86 | Frost wash for sheets/menus |
| `glassDim` | white @ 0.19 | `#0B0F1A` @ 0.36 | Reading layer (smoke / milk) |
| `glassRim` / `glassRimSoft` | white @ 0.85 / white @ 0.25 | white @ 0.72 / white @ 0.10 | Specular rim |
| `glassEdge` | `#FFFFFF` @ 0.55 | `#FFFFFF` @ 0.14 | Hairline edge |
| `glassShadow` | `#172033` @ 0.10 | black @ 0.35 | Soft floating shadow (chrome only) |
| `glassRimAngle` / `rimFalloff` | 45° / 2.3 | 45° / 2.3 | Specular direction / falloff |

Content cards use the real glass wash (`spec.surfaceWash`) mixed with a 6% (light)
or 10% (dark) space tint — not the old flat card stock. The stock gradient
(`cardGradient`, `cardEdge`, `cardSheen`) remains only for `opaque` panels and
`fill` hero cards.

Contrast: `test/liquid_contrast_test.dart` checks every text role against wall
stops, each blob at its strength, and the bloom, under both washes, light and
dark; no exceptions. Floors: 4.5:1 for body/secondary/accent/danger/warning/
success/spaces, 3:1 for tertiary and the accent rim.

Type: **Plus Jakarta Sans** (SIL OFL, bundled with its OFL.txt).

## 3. Glass primitives (`lib/core/glass/`)

```dart
enum SundialGlassPreset { clear, frosted, crystal, lite }

class SundialGlassSpec {
  final double blurMultiplier;   // blur logical px × this
  final double saturation;       // vibrancy
  final double brightnessOffset; // menu lift/dim
  final double tint;             // wash alpha multiplier
  final double prism;            // 0..1 prism tint (dark Crystal)
  final double rimAlpha, dimAlpha;
  final double lensHeight;       // edge-bend band, logical px
  final double lensAmount;       // displacement at the edge, logical px
  final bool depthEffect;        // radial pull (Crystal)
  final double chromaticAberration; // dispersion 0..1 (dark Crystal)
  final bool solid;              // reduce transparency / performance
  final bool floating, menu;
  bool get unfiltered;           // Lite: no backdrop pass
  bool get hasLens;
  ...
  factory SundialGlassSpec.resolve(preset, brightness,
      {performanceMode, reduceTransparency, floating, menu});
}
```

Presets (multipliers over the component's requested blur / the 18 dp lens band
and 16 dp base displacement):

| Preset | Blur | Vibrancy | Wash tint | Lens band | Displacement | Extras |
|---|---|---|---|---|---|---|
| **clear** | ×0.65 | 1.5 | ×1.0 | 18 dp | 16 dp | — |
| **frosted** | ×1.7 | 1.35 | ×1.8 | 18 dp | 11.2 dp | — |
| **crystal** | ×0.28 | 1.7 | ×0.75 | 24.3 dp | 22.4 dp | depth pull; dark only: dispersion 0.55, prism 0.20 |
| **lite** | ×0 | 1.0 | ×1.4 | — | — | `unfiltered`: wash + optics only, no `BackdropFilter` |
| **menu** (sheets/menus) | ×1.5 | 1.25 | ×1.0 | none | none | frost wash, lift in dark |
| **floating chrome** (header, dock, sidebar) | floor ×0.85 | preset | preset ×1.3 | preset | preset | dim ×1.2; keeps text scrolling behind as soft light |

`GlassSurface` is a `StatefulWidget` (owns its shader instances). It paints,
bottom to top:

1. optional ambient shadow from `spec.shadow` (floating chrome only; inline
   glass cards draw **no** shadow — a shadow under a backdrop-filtered pane is
   visible through the glass as a dark smudge);
2. `ClipRRect` → `BackdropFilter` with
   `compose(outer: blur + vibrancy/brightness matrix, inner: ImageFilter.shader(glass_lens.frag))`
   — skipped entirely for `unfiltered` (Lite);
3. the wash gradient (top ×1.10 → bottom ×0.86 of `spec.surfaceWash`), then the
   reading dim;
4. the child, **centred** in the surface (`Stack(alignment: Alignment.center)`;
   this is what fixes the mobile header whose title/buttons sat at the top of
   the 56 dp pill);
5. the optics `CustomPaint` (directional rim + inner glow + top sheen + prism)
   drawn in `BlendMode.plus`, then an optional caller hairline (`borderColor`,
   used by urgent task cards).

Solid mode (`performanceMode`, `reduceTransparency`) paints a flat `solidFill`
+ edge and nothing else. Lite paints wash + optics over the scene with no
backdrop pass. If the shaders have not loaded, the optics painter uses a gradient
fallback so widget tests/screenshots still render; the lens is skipped when
`ImageFilter.isShaderFilterSupported` is false (Skia tests).

`glass_lens.frag`: SDF rounded-rect bevel. Band width `uBand` and edge
displacement `uAmount` are physical pixels (`logical × dpr`); the profile is
quadratic (`k²`, steepest at the rim) so the image is pulled inward near the
outline with no mid-band fold. Crystal adds a radial depth pull and (dark only)
3-tap/7-tap dispersion whose intensity peaks at corners. `tap()` clamps UVs and
flips y on `IMPELLER_TARGET_OPENGLES`.

`LiquidEnvironment`: a static liquid-light wallpaper — sky gradient, five fog
pools, five organic bean-shaped loops (stroke triple passes: halo / body /
crisp core) placed to cross behind the header, cards and dock, plus a top-left
bloom. Dark loops are saturated blue/violet/magenta neon with a low-luminance
palette so white ink stays legible; light loops are pastel watercolour ribbons.
Loop band width scales off `min(width, 520)` and loop radii use
`min(width, height×0.62)` so wide desktop windows keep phone-like proportions.
`animate` is kept for call-site compatibility; the composition is static (the
glass needs a stable field, and a phone should not repaint a full-screen blurred
wallpaper every frame).

`LiquidCard`: default is a real `GlassSurface` (`blur: 8`, wash mixed with the
space tint); `opaque` keeps the flat stock for the Plan month sheet folded over
the timeline; `fill` draws hero cards flat. `SoftCard` delegates to it.

`SundialNavStage`: the Liquid bottom shelf `EdgeBlur` was removed; a gradient
foot fade (`auroraBottom`, 0→0.95 over `clearance + 44`) dissolves scrolled
content before the dock so no card sliver peeks out below it. The header itself
is the floating glass capsule.

## 4. Component recipes

| Component | Liquid recipe |
|---|---|
| `SoftCard` / `LiquidCard` | real glass (`GlassSurface`, blur 8, radius 24, space tint, no shadow) |
| `SoftCard(color:)` | opaque colour = `fill` flat card; translucent colour = tint |
| `SundialShelf` (nav bar, dock, shelves) | floating `GlassSurface`, radius 32, blur 14, chrome floor/wash, one soft shadow |
| `SundialNavBar` selected pill | accent gradient, 1.2 dp rim, `onAccent` ink |
| `SpacesShelf` | the shelf + active space tint |
| `SundialSidebar` (desktop) | floating glass rail, blur 14, accent gradient selection |
| Mobile header | floating glass capsule, radius 26, blur 12, `EdgeInsets.fromLTRB(18, 0, 6, 0)`, fixed centred row |
| `AppSheet` / dialogs / menus | `menu: true` frost glass, blur 12 (×1.5 → 18 dp), radius 28–32 |
| `SundialTextField` / search / select / date | `GlassWell`: glass well, blur 8, hairline, accent focus |
| `SundialSegmented` | glass track (blur 10) + accent thumb sliding on `snappy` |
| `TinySwitch` | flat track + white thumb with spring |
| `SundialProgress` | flat track (white 26% dark / ink 18% light) + accent fill |
| `GlassIconButton` / `Pressable` | `GlassPress` + circular glass at 40 dp |
| `AppEmptyState` / `SundialNotice` | glass card / floating glass toast |
| `SundialPage` header | floating round glass actions, ink title |
| Task cards | `LiquidCard(tint: space colour)`; urgent gets danger hairline; priority/due chips get a dark/white backing + tinted hairline (glass-safe contrast) |
| Calendar / tag chips | tinted chip surfaces with hairline |
| Plan month / timeline panels | `LiquidGlassPanel(opaque: true)` hides the timeline |
| Settings sections | `SoftCard` → real glass cards, rows flat, 28 px icons in candy tiles |

## 5. Sound pack — `SundialSoundPack.liquid`

Seventeen cues, procedurally synthesised by `tool/generate_sounds.dart`, written
to `assets/sounds/liquid/*.wav` and `android/app/src/main/res/raw/sundial_liquid_*.wav`.
Character: **blown glass and water** — pure sine partials (1, 2.0, 3.0, 4.2)
with fast exponential decay, short downward pitch glide (60→0 cents over 40 ms),
soft 3–6 ms attack. `tap`, `check`, `uncheck` < 90 ms; `complete`, `confirm`,
`finish` are 2–3 note chords; `error` is a dull double knock. Selecting the
Liquid style switches the sound pack to `liquid`; the user can pick another.

## 6. Settings

`Settings ▸ Appearance`: **Style** Classic / Aero / Liquid; **Glass** (Liquid
only) Clear / Frosted / Crystal / Lite and **Reduce transparency** (solid every
surface; also forced by Performance mode and the platform reduce-transparency
flag). The Background row is hidden for Liquid (always the liquid wallpaper).

`Settings ▸ Sounds`: the pack segmented gains **Liquid**. New `AppSettings`
fields: `glassPreset` (default `clear`), `reduceTransparency` (default false),
persisted as setting records.

## 7. Tests and verification

Widget/unit (`flutter test`):

- `test/liquid_contrast_test.dart` — every ink role against every wall stop,
  each blob at its strength, bloom, both washes, light and dark; token/palette
  parity.
- `test/style_system_test.dart` — Liquid palette/font/environment, performance
  mode, date-picker legibility.
- `test/liquid_glass_test.dart` — `GlassSurface` backdrop filter composition,
  wash gradient, reading dim, optics painter, solid mode (performance/reduce
  transparency), Lite unfiltered path, presets (`hasLens`, lens amounts,
  `unfiltered`), environment wallpaper paints, `GlassPress`.
- `test/liquid_kit_test.dart` — kit widgets (glass card, shelf, sheet, menu,
  field, segmented, switch, progress) build with the expected pieces and blur
  values (shelf 14, sheet 12, menu 12).
- `test/liquid_features_test.dart` — calendar/task/tag/journal/home/stats use
  the glass surfaces and tints.
- `test/liquid_settings_test.dart` — style segment, Glass section, sound pack,
  360×640 fit.
- `test/sound_assets_test.dart`, `test/l10n_test.dart` — sound pack & strings.

Visual verification for the real-lens pass:

- Linux desktop Impeller (`OpenGLESSDF`) window captured over X11 with
  `GDK_BACKEND=x11` + ImageMagick `import -window` (real compositor output, not
  offscreen): desktop layout dark Crystal reviewed, including sidebar, header,
  task cards, overflow menu, light/dark switching.
- The real `AppShell` rendered through Impeller offscreen for the 390×720
  phone-width layout and reviewed for layout/contrast; **glass artifacts must be
  checked in a real window** (offscreen captures can ghost child text into the
  backdrop).
- Focused Liquid suites and the full `flutter test` suite are green; `dart
  analyze lib` is clean.

On-device checklist (when the phone is unlocked): install the debug APK, walk
Today/Spaces/Plan/Journal/Finance + Settings sheets in light/dark across the
four presets, confirm smooth scrolling with lens glass on cards, check text scale 1.3 for
overflow, and record the run in `docs/device-run-<date>.md`.

## 8. Files

| Area | Files |
|---|---|
| Shaders | `assets/shaders/glass_optics.frag` (rim/sheen/prism), `assets/shaders/glass_lens.frag` (lens + dispersion) |
| Core glass | `lib/core/glass/{glass_spec,glass_surface,glass_programs,glass_motion,liquid_environment}.dart` |
| Theme | `lib/theme/{liquid_colors,app_colors,sundial_style,app_theme,app_typography}.dart` |
| Components | `lib/core/widgets/{glass_kit,ui_kit,soft_card,sundial_*}.dart`, `lib/app/**` |
| Features | `lib/features/**` (cards, chips, calendar, settings) |
| Sounds | `assets/sounds/liquid/*.wav`, `android/app/src/main/res/raw/sundial_liquid_*.wav`, `tool/generate_sounds.dart` |
| Tests | `test/liquid_*.dart`, `test/style_system_test.dart`, `test/sound_assets_test.dart`, `test/l10n_test.dart` |

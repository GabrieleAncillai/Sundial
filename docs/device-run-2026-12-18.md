# Device run — 2026-12-18 (Liquid Glass material pass)

Second live pass over the Liquid Glass style, after a design review found the
first shipped build read as cheap glass: dot-grid wallpaper showing through
translucent cards, a dark inner bevel that looked moulded, frosted cards over
frosted cards, low-contrast light ink, the desktop sidebar selection rendering
dark-on-dark, and several layout clips on the 360 dp phone.

| | |
|---|---|
| Device | Huawei MAR-LX3A (Kirin 710, Mali-G51, Android 10 / API 29) |
| Build | `flutter build apk --debug --target-platform android-arm64`, `4.0.0+14`, debug key over the existing install (live data kept) |
| Data | live `files/sundial.sqlite` read through `run-as` (no schema change) |
| Settings at start | `visualStyle=liquid`, `glassPreset=clear`, `reduceTransparency=false`, `themeMode=system`, `soundPack=liquid` |
| Settings at end | same — brightness was toggled System → Light → Dark → System for the pass, presets Clear → Crystal → Frosted → Lite → Clear |

## Changes landed before this run

- New `LiquidTokens` family (light periwinkle aurora, dark midnight indigo) and
  a rebuilt `SundialGlassSpec` / `GlassSurface`: gradient wash, directional rim,
  top sheen, optional Crystal prism fringe, no bevel, dim off by default.
- `LiquidCard` card stock replaces `GlassSurface` for content cards (task cards,
  SoftCard, empty states, journal tiles); sheets, menus, header, dock, sidebar,
  buttons, fields and chips stay real backdrop-blurred glass.
- `LiquidEnvironment` is a calm three-stop sky with five soft blooms, no dots
  or grid; the dot/grid pattern is skipped in Liquid.
- Plus Jakarta Sans, `ThemeData` input/checkbox/switch tune-ups, new tests.

## Defects found and fixed during this pass

| Symptom | Cause | Fix |
|---|---|---|
| Desktop sidebar selected row dark text on dark navy (reported from the 2560×1600 render) | On this Flutter fork a `BoxDecoration` with a non-null `color` (even `Colors.transparent`) does not paint its `gradient`. Three call sites set `color: Colors.transparent` next to `gradient: selectedGradient` — sidebar row, Aero segmented thumb, Aero task checkbox | `color: null` whenever a gradient is supplied (`sundial_sidebar.dart`, `sundial_segmented.dart`, `task_card.dart`); the sidebar row now shows the accent gradient with `onAccent` ink in both themes |
| Plan month panel let the timeline ghost through (faint `6:00 PM` labels behind the grid) | `LiquidCard(opaque: true)` was 96–99 % alpha | Opaque card stock is now fully opaque (`0xFF…`) |
| Today empty-state card ran 50 dp under the floating dock; Jobs card touched it | Liquid empty state used the Classic 36/28 dp vertical padding | Compact liquid metrics (14/22 outer, 22 inner, halo 84) — card now ends 29 dp above the dock |
| Journal quick-capture hint clipped as “What happened tod…” leaving a gap before the sliders icon | Global `inputDecorationTheme` adds 16 dp horizontal content padding inside the field | `contentPadding: EdgeInsets.zero`, `hintMaxLines: 1`, compact tune `IconButton` (34 dp) — hint shows in full |
| Appearance selected app-icon card was a full bright accent slab in dark | `_IconChoice` used `selectedGradient` for the large tile | Liquid selected tile uses a 14 % accent tint card with accent hairline, label stays `text` |
| Dark unchecked checkbox rail nearly invisible on the filter sheet | `borderStrong` on the dark sheet | Liquid checkbox side uses `textTertiary` at 75 % |
| Header add button left a sooty halo above the capsule | `SundialAddButton` accent glow `blur 18 / offset (0,8) / 0.30` | `blur 12 / offset (0,4) / 0.26` |
| Light and dark secondary ink hard to read on frosted cards | Old palette text values on a light gray wash | New tokens contrast-checked by `liquid_contrast_test.dart` (no excepted pairs) |

## What was exercised on the device

| Step | Result |
|---|---|
| Launch over live data (cold start, slow JIT debug build) | ✔ Today renders, empty state card clears the dock |
| Tabs Today / Plan / Journal / Stats / Finance / Jobs / Settings in light and dark | ✔ all render the new material; no clipping in viewport |
| Plan (dark + light) | ✔ calendar panel opaque, no timeline ghost; selected day 18 legible |
| Journal quick capture (light) | ✔ placeholder “What happened today?” complete |
| Appearance (dark + light) | ✔ Style / App icon / Brightness / Text size / GLASS; Background row hidden; selected icon card calm; Glass section Material + Reduce transparency visible |
| Glass presets Crystal / Frosted / Lite (light) | ✔ distinct and legible; restored to Clear |
| Entry editor sheet (light, keyboard open and closed) | ✔ frosted menu surface, glass wells, candy tag chips, segmented Space/Type, priority + All day switch |
| Settings ▸ Online functionalities switches | ✔ Liquid track/thumb legible |
| Brightness System → Light → Dark → System | ✔ persisted; `themeMode=system` restored |
| Sound pack | `soundPack=liquid` still selected; no audio errors in logcat on taps |

Not exercised on device this pass: 2FA/LAN pairing, notifications, CSV import,
settings sub-pages other than Appearance (no code changes there), live desktop
window pixels (the desktop session's screen capture was not available; the
flatpak was rebuilt from this tree and launches on Impeller OpenGLESSDF, and
the wide layout was checked with the 2560×1600 harness renders).

## Known, existing behaviours (not regressions)

- Content scrolls under the floating dock; lists have bottom inset to scroll
  clear (`SundialNavStage` publishes nav height + 28 dp + safe area).
- The dot under the Spaces dock slot is the active-space colour marker.
- Journal's demo memory uses lorem ipsum text; Finance truncates long account
  names beside large amounts.
- System navigation bar is platform chrome and stays black.

## Files changed

`lib/theme/{liquid_colors,app_colors,sundial_style,app_theme}.dart`,
`lib/core/glass/{glass_spec,glass_surface,liquid_environment}.dart`,
`assets/shaders/glass_optics.frag`,
`lib/core/widgets/{glass_kit,ui_kit,sundial_progress,sundial_segmented,app_sheet,sundial_shelf,sundial_sidebar,sundial_page,app_empty_state}.dart`,
`lib/features/entries/widgets/task_card.dart`,
`lib/features/journal/pages/journal_page.dart`,
`lib/features/settings/widgets/app_icon_row.dart`,
`lib/features/liquid_feature_recipes.dart`,
`test/{liquid_glass,liquid_kit,liquid_features}_test.dart`,
`docs/liquid-glass.md`, `docs/screenshots/v4-liquid-*.png`.

# Device run — 2026-12-17 — Liquid Glass style

Live pass for the new **Liquid Glass** visual style on the Huawei MAR-LX3A.

| | |
|---|---|
| Device | Huawei MAR-LX3A (Kirin 710, Mali-G51, Android 10 / API 29) |
| Build | `flutter build apk --debug --target-platform android-arm64`, `4.0.0+14`, debug key (the installed build was debug-signed, so `adb install -r` kept the real plan data) |
| Data | live `files/sundial.sqlite` (read through `run-as`; no migration involved, schema unchanged) |
| Style | `visualStyle=liquid`, `glassPreset=clear`, `reduceTransparency=false`, `themeMode=system`, `soundPack=liquid` (checked in `setting_records` after the style switch) |

## What was exercised

| Step | Result | Evidence |
|---|---|---|
| Launch over existing data | ✔ | app opens, Today renders the real (empty) day |
| Settings ▸ Appearance ▸ Style | ✔ | three segments Classic / Aero / Liquid; tapping Liquid applied the style and persisted `visualStyle=liquid` |
| Sound pack follows the style | ✔ | `soundPack=liquid` in `setting_records` after the switch |
| Glass section visible only for Liquid | ✔ | GLASS section with Material (Clear/Frosted/Crystal/Lite) and Reduce transparency |
| Preset switch → Crystal | ✔ | card reads clearer, prismatic rim appears, Crystal highlighted |
| Reduce transparency on | ✔ | every card solid, switch on, no see-through; turned back off |
| Empty state on Today | ✖ → fixed | first build drew a card inside a card (SoftCard + the new glass panel); fixed in `today_screen.dart` (Liquid skips the outer SoftCard) and `AppEmptyState(panel: false)` at the four SoftCard call sites; re-checked: single glass card |
| Active nav pill in dark | ⚠ → tuned | selected pill blew out (accent → white gloss); `selectedGradient` top lifted 0.10 and the gloss alpha lowered in dark; re-checked clean |
| Tabs on device | ✔ | Today, Plan, Journal, Finance, Spaces, Settings in Liquid dark and light |
| Light fill (Brightness → Light) | ✔ | light aurora, glass top bar, dock, Finance hub cards all render cleanly; brightness restored to System |

## Known, pre-existing behaviours (not regressions)

- Content scrolls behind the floating dock and a sliver can show in the gap above
  the system bar; the dock is a floating shelf in every style.
- The small dot under the Spaces slot is the active-space marker.
- The Finance account row truncates long names beside large amounts.

## Open items

- `ImageFilter.shader` is unusable in this engine (see `docs/liquid-glass.md`
  §1), so the lens refraction band stays reserved on `SundialGlassSpec` and the
  optics are the painted rim/bevel/prism.
- A release-signature build was attempted locally: this toolchain's R8 step and
  the image_picker lint task fail on the ML Kit optional-class references
  (pre-existing, unrelated to this change); the device pass used a debug build.

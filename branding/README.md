# Sundial brand assets

Status: **shipped.** The launcher icon is an original sundial mark, designed in
Penpot and exported through `tool/generate_icons.py`. Android ships **01F Azure
Noon** and **03F Midnight Meridian** launcher entries and lets the user switch
between them in Settings → Appearance → App icon. Linux ships the Azure Noon
icon in hicolor sizes and can switch to Midnight Meridian at runtime.

## Source of truth

The design file is **Sundial Icons** in Penpot. It is not vendored here; the
checked-in PNG masters in `exports/` are the reproducible input for the asset
generator. Only the approved, shipped boards and their layers belong in the
repository. Concept explorations and rejected marks stay out of version
control. The live file contains:

- `01F / Azure Noon — Reference Fin` and
  `03F / Midnight Meridian — Reference Fin` — the approved 1024² masters.
- `01F / Azure Noon — Foreground` / `— Background`.
- `03F / Midnight Meridian — Foreground` / `— Background`.

The layer boards are derived from the masters. The foreground boards hide the
rounded background, vignette and rim; the background boards keep only the
gradient and ambient glows, with the rounded corners removed so the layer is
full-bleed. The Android 13 monochrome layer is a simplified dial/fin/sun glyph
drawn in `tool/generate_icons.py` rather than maintained as a separate Penpot
board.

The mark is a perspective sundial: a glass dial plate with thickness, engraved
hour lines, chapter ring, cardinal diamonds, a fin-shaped gnomon on a plinth
with rivets, a nodus bead, and a cast shadow. **Azure Noon** sets it in bright
azure daylight with a gold sun. **Midnight Meridian** sets it under a deep navy
sky with a luminous moon, stars and orbit rings. The fin geometry is shared;
only the light and material change.

## Why Penpot, not raw SVG or a raster generator

This is the decision record from the icon exploration:

- **Raw SVG authored by an LLM was rejected.** The result was stiff and hard to
  iterate. A design file with named layers and styles is the right abstraction.
- **Penpot + the official Penpot MCP was chosen.** It is FOSS (MPL-2.0), has a
  real design UI, and the AI can inspect and change layers through MCP. Penpot
  gradients are normalized (0..1), not pixels; drawing with pixel coordinates
  silently produces flat fills.
- **Blender was evaluated as a secondary tool.** It is the right choice for a
  glass/gold material hero render, but it is unnecessary for the final
  launcher; the glass pass is built from Penpot layers.
- **AI raster generators are not used for the mark.** They are useful for
  moodboards, not for a crisp 24–48 px icon.
- **Figma is not used.** The MCP workflow is mature, but the tool is
  proprietary and cloud-based.

## Shipped artwork

- Masters: `exports/penpot-azure-noon.png`,
  `exports/penpot-midnight-meridian.png` (1024²).
- Adaptive layers: `exports/export-azure-noon-{background,foreground}.png` and
  `exports/export-midnight-meridian-{background,foreground}.png`.
- Mask previews: `exports/adaptive-azure-noon-preview.png` and
  `exports/adaptive-midnight-meridian-preview.png`.
- In-app icons: `assets/icons/icon_azure_noon.png`,
  `assets/icons/icon_midnight_meridian.png` (256²). The launcher picker previews
  these and the shell logo renders the one selected for this device.
- The Android 13 monochrome layer is derived from the Azure Noon foreground in
  `tool/generate_icons.py`; no second hand-maintained board is needed.

`tool/penpot_export.py` re-exports the Penpot boards. It reads the Penpot token
from the Zed settings file and must never print or commit that token.

## Android

`tool/generate_icons.py` writes:

- `mipmap-{mdpi..xxxhdpi}/ic_launcher_{azure_noon,midnight_meridian}[_round].png`
  for API < 26.
- `drawable-{mdpi..xxxhdpi}/ic_launcher_{azure_noon,midnight_meridian}_{background,foreground}.png`.
- `drawable-{mdpi..xxxhdpi}/ic_launcher_monochrome.png`.
- `mipmap-anydpi-v26` adaptive XML and `mipmap-anydpi-v33` XML with
  `<monochrome>`.
- `assets/icons/linux/hicolor/{16..512}/apps/app.sundial.Sundial[.midnight].png`
  and the `.desktop` entry.

The adaptive foreground is scaled to **0.70** of the 108 dp canvas so the dial,
gnomon and sun/moon stay inside the circular safe zone. The launcher mask is
never baked into the foreground; the background is full-bleed.

### In-app switching

Android cannot change a launcher icon directly at runtime. The supported
mechanism is **activity aliases**:

1. `MainActivity` keeps no MAIN/LAUNCHER filter.
2. `.AzureNoonIcon` and `.MidnightMeridianIcon` are aliases that target
   `.MainActivity`, each with its own icon and round icon. Exactly one is
   enabled in the manifest.
3. A small Kotlin `MethodChannel` (`sundial/app_icon`) toggles the aliases with
   `COMPONENT_ENABLED_STATE_ENABLED/DISABLED` and `DONT_KILL_APP`.
4. The choice is stored as the device-local `appIconStyle` setting
   (`azureNoon` or `midnightMeridian`). The old `classic`/`aero` values are
   migrated on read. It is not synced and is stripped from backups by
   `BackupService.deviceLocalSettingKeys`.
5. `main()` re-applies the stored choice on every launch, because an install,
   update or restore can reset alias state.

Some launchers cache the old icon. Settings shows a restart hint; the alias
switch itself is correct once the launcher refreshes.

## Linux

Both hicolor sets ship in `assets/icons/linux/hicolor`:
`app.sundial.Sundial.png` (Azure Noon) and
`app.sundial.Sundial.midnight.png` (Midnight Meridian).
`linux/CMakeLists.txt` installs the tree into the bundle's `share/icons`, and
the `.desktop` entry uses `Icon=app.sundial.Sundial`.

The picker is available on Linux. The app writes the selected set to the user's
XDG data directory (`$XDG_DATA_HOME/icons/hicolor` or
`~/.local/share/icons/hicolor`) under the unchanged name
`app.sundial.Sundial.png`, so the existing desktop entry resolves the new icon.
It re-applies the stored choice on launch and only writes files that differ.

The desktop shell may cache the old icon. Settings states that a logout/login
is required; that refresh is the accepted trade-off for a reliable switch
without editing the `.desktop` file or inventing a second app identity. The
bundle's `share/` tree still supplies the fallback icon and the desktop entry;
a system package installs it under `/usr`, and a local bundle user can copy it
under `~/.local/share`.

Wayland ignores per-window icon hints and GNOME/KDE read the launcher icon from
the desktop entry/icon theme, which is why this uses a user-local icon-theme
override rather than a window icon. A strict Flatpak sandbox may deny writes to
the host XDG data directory; the current tarball/package targets do not. The
Flatpak always uses the bundled Azure Noon icon and hides the switch.

## Palette anchors

- Azure Noon sky: `#F4FDFF` → `#D6F5FF` → `#8FE1F5` → `#25A6C9` → `#0B6E8A`.
- Azure Noon sun: `#FFF`, `#FFE9A8`, `#FFB347`.
- Azure Noon glass and fin: `#EAFDFF`, `#B8F2FC`, `#6BD5E8`, `#54C6DE`,
  `#2BA3C0`.
- Midnight Meridian sky: `#020B16` → `#071A2B` → `#0B2C40` → `#06141F` →
  `#01050B`.
- Midnight Meridian moon and accents: `#F6FDFF`, `#B8E6F4`, `#8CE7FF`,
  `#4FBED8`, `#196A84`.

The icon is original work, bundled under the project's GPL-3.0-only terms. No
Microsoft Aero or other platform asset is copied.

## Verification

- `test/app_icon_test.dart` checks the parser and legacy migration, both
  platform paths, the settings row and every generated density/layer.
- Android real-device checks: switch Azure Noon ↔ Midnight Meridian, confirm the
  launcher entry is replaced (restart the launcher if cached), and confirm
  Android 13 themed icons use the monochrome layer.
- Linux real-device checks: switch Azure Noon ↔ Midnight Meridian, log out and
  back in, and confirm the dock/app-menu icon follows the choice. The app writes
  `$XDG_DATA_HOME/icons/hicolor` (default `~/.local/share/icons/hicolor`).
- Test 48, 32 and 24 px on light and dark home screens under circle, squircle
  and rounded-square masks.

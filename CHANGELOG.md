# Changelog

Sundial's public releases use integer versions. Decimal versions such as `1.43`
are internal builds and do not get a public entry.

## Sundial 4 — 2026-12-11

Planner, journal and time release. Existing databases migrate automatically on
first launch; as with every release, keep a backup before upgrading.

### Added

- **Memories**, a dated journal with places, amounts and tags, an *On This Day*
  callback and an Insights view with memory, tag and spending breakdowns.
- **Due dates** on entries, with overdue and due-today cues, a due-today count on
  Today and a clear action in the editor.
- **Time session editing**: add, correct or delete a tracked session from the
  session sheet. Finishing a running task now asks whether to complete it, keep
  it open or remember the answer; long-press finishes and completes, and a
  Reopen action restores the session.
- **Done today**: completed undated tasks collect in a collapsible section on
  Today with their completion time, context and tracked minutes. The entry
  detail shows when it was completed.
- **Session guards**: an optional warning when a session passes a configurable
  number of hours, an optional pause at midnight, and a 24-hour cap when
  correcting a session by hand.
- Plan day view replaces the all-day wheel with a compact rail, leaving room for
  the hour grid.
- LAN sync shows the peer's presence and recovers from a network rebind.
- English and Spanish interface strings.

### Changed

- Today orders incomplete work above completed work and groups by priority.
- `time.finish` accepts `complete`, resolves an omitted value from
  `settings.finishBehavior` and returns `needsDecision` instead of guessing;
  session updates and `at` timestamps follow the documented MCP schema.
- Linux plays interface sounds through `paplay` when the audio plugin is
  unavailable.

## Sundial 3 — 2026-12-05

Reliability fixes. No schema, backup or planner data changes; Android behavior
is otherwise unchanged and the APKs are rebuilt with versionName `3`.

### Fixed

- Closing the Linux app no longer segfaults. The Flutter 3.50.1 Linux embedder
  could exit while the raster thread was still inside Mesa's GL driver, and
  Mesa's own exit handler then crashed. Sundial now stops animations and waits
  for the final frame to rasterize before allowing the process to exit. A close
  while the Aero background is animating can take up to about one second.
- MCP streamable-HTTP clients now receive `application/json` for JSON-RPC
  replies instead of dart:io's default `text/plain`, so the endpoint connects.

## Sundial 2 — 2026-12-05

Linux notification reliability. Android behavior is unchanged; the APKs are
rebuilt with versionName `2`.

### Fixed

- Linux reminders now initialize and appear through the desktop notification
  service. The Linux plugin has no scheduler, so Sundial keeps in-app timers
  while it is running and rebuilds them on start, resume and plan changes.

## Sundial 1 — 2026-12-04

First stable release. Sundial is a local-first planner for commitments across
Personal, Work and Home, with no account, cloud or telemetry.

### Release preparation

- New launcher artwork: **01F Azure Noon** and **03F Midnight Meridian**
  replace Classic and Aero. Android activity aliases, Linux hicolor sets, the
  in-app logo and the settings previews follow the device-local choice. Existing
  `classic`/`aero` values migrate to the new pair.
- Toolchain: Flutter 3.50.1 / Dart 3.14.0, Gradle 9.5.0, AGP 9.3.1 and Kotlin
  2.4.20. Android keeps the temporary Kotlin/DSL bridge until the remaining
  plugins support AGP 9 built-in Kotlin.
- Fixed the Flutter 3.44 `ListTile` assertion in sheets and the shift checklist.
  No data or backup format changes.

### Planner

- Today, Plan and Calendar surfaces with month, week and day modes, drag-to-move
  and drag-to-create, a 24-hour timeline, shifts and entry markers.
- Personal, Work and Home spaces, with tags, jobs, projects, homes, people and
  habits; per-occurrence completion for recurring entries.
- Timezone-aware timed entries and shifts, all-day dates that never shift, and a
  soft sleep window.
- Flexible shift patterns: cycles longer than a week, multiple slots per day,
  overnight slots, date exceptions and per-shift checklists.
- Reminders, quiet/work hours, Android notification actions and an Android
  home-screen widget.
- Home inventory, shopping, low-stock and maintenance tracking.
- Global search, CSV export/import, ICS import/export, GymMane and companion
  imports, and versioned JSON backup with validated restore.
- Optional same-LAN replica sync between paired devices and a loopback MCP
  endpoint. Both are opt-in; the planner works fully without them.
- English and Spanish.

### Packaging and platforms

- Android split-per-ABI release APKs signed with the production keystore;
  Obtainium can follow the repository.
- Linux x86_64 AppImage built from the Flutter release bundle with pinned,
  checksum-verified tools and validated desktop/AppStream metadata.
- Flatpak manifest with limited sandbox permissions, built and smoke-tested
  locally. Flathub submission waits on vendored offline Flutter artifacts.
- Permanent application identity `app.sundial.Sundial` on Android and Linux.
  The old `io.github.sundial` debug install is a separate app: export a backup
  before switching, and recreate device pairing secrets because backups exclude
  them.

### Known limitations

- ICS import supports a documented RRULE subset; unsupported events are skipped.
- The GymMane import is read-only and uses a one-hour block for each routine.
- Reboot rescheduling is blocked on the tested EMUI device; launching the app
  rebuilds the queue.
- Flathub and optional Android stores are not yet available.

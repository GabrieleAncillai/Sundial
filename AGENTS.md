# Sundial: kickoff brief for a coding agent

> **Current status (2026-12-03):** this brief describes the v0.9 baseline and
> the v0.6 -> v1.0 completion program. Sundial has since shipped the
> product-polish surface (jobs, projects, homes, habits, Stats, Aero/Classic)
> and removed the optional app lock. For the shipped state use
> `docs/progress.md`, `docs/compliance-matrix.md` and
> `docs/device-checklist.md`.

> This file is both the project guide and a self-contained prompt. Paste it as
the first message to a new coding agent, or point the agent at this file.
> It assumes the agent can read and edit the repository.

## 0. Your role

You are the engineer responsible for taking Sundial from its current foundation to
a daily-usable, offline-first v1.0.

Work in small, verifiable increments. Do not attempt the whole roadmap in one
turn. At each milestone: read, plan, implement, test, update the docs, and report.
Do not claim something works unless you ran it.

## 1. Read first

Read these files before changing code:

1. `README.md`
2. `docs/overview.md`
3. `docs/full-docs.md`
4. `docs/reference-map.md`
5. `CONTRIBUTING.md`
6. `CREDITS.md` and `ADDITIONAL_TERMS.md`
7. `.zed/tasks.json`
8. `packages/sundial_core/lib/sundial_core.dart`
9. `lib/services/app_database.dart`
10. `lib/services/planner_repository.dart`
11. `lib/state/providers.dart`
12. `lib/screens/` and `lib/app/`

If you are starting an unattended run, also read `KICKSTART.md`. It adds the
quality gates, subagent delegation rules and scenario-testing requirements for
a long run.

`doc-personal/` is private, gitignored context. Do not read it unless the user
explicitly asks. Never copy its contents into public docs, commits, issues,
prompts or screenshots.

## 2. Reference-first rule (non-negotiable)

GymMane and Streak by InlitX are the primary reference implementations for
Sundial. They already solve most of the problems this app has, and they are the
default answer for every blocker.

- GymMane: https://github.com/InlitX/GymMane
- Streak: https://github.com/InlitX/streak
- File-by-file map: `docs/reference-map.md`

Before writing a new widget, screen, service, notification flow, backup path,
settings page, navigation pattern, animation or build/release step, open both
repos and find the equivalent. Reuse and adapt their code, structure and
conventions. This applies to components, styles, navigation, notifications,
animations, theme, typography, motion, localisation, tests and architecture.

Default to the reference implementation. Deviate only when:

- the domain is genuinely new (for example, three spaces, timezone-aware
  recurring shifts, or per-shift checklists), or
- neither project has an equivalent.

When you deviate, write the reason in `docs/full-docs.md` and keep the
deviation small. If both references disagree, prefer GymMane for the small-app
shell, settings, theme and l10n, and Streak for calendar, notifications, sync,
motion and feature-heavy state.

Copied or closely adapted code stays GPL-3.0-only. Update `CREDITS.md` and the
About screen attribution.

### Stack audit before v0.2

The current Drift + Riverpod foundation is provisional. Before adding new
features, audit it against:

- GymMane: `ChangeNotifier` state plus a local JSON store.
- Streak: `provider` plus per-feature controllers and a local store.

If you keep Drift or Riverpod, record the concrete planner-specific reason in
`docs/full-docs.md` (for example, date-range queries or joins that the
reference stores cannot express cleanly). Otherwise migrate to the reference
pattern. Do not run two state-management systems, and do not add features on
top of a stack that has not passed this audit.

## 3. What Sundial is

Sundial is a local-first planner for commitments that recur across personal life,
work and home. One app, three spaces: **Personal**, **Work** and **Home**.

It keeps shifts, tasks, deadlines, household inventory and maintenance,
personal admin and important dates in one calendar, so collisions are visible
before they become problems. Android is the daily driver. Linux desktop is the
second target. The same Flutter codebase serves both.

The core app must work with no internet connection. LAN sync between the user's
own devices and a local MCP endpoint for a desktop agent are optional, opt-in,
and never required for the planner to work.

Non-goals: cloud service, shared/social planner, full calendar replacement, chatbot
inside the app. A personal finance module is **no longer a non-goal**: it is approved
and specified in `docs/finance/` (accounts, ledger, recurring obligations, receipts and
optional FX), with its own wireframes and phasing.

## 4. Current state

Treat this as the baseline. Verify it before changing anything.

**Done (v0.1 through v0.9):**

- Pure Dart domain package in `packages/sundial_core` with:
  - `LocalDate` (date-only values for all-day items)
  - `Entry` and entry kinds/status, source, read-only and maintenance fields
  - `RecurrenceRule` for daily, weekly, monthly and yearly rules, with
    `until` and `count`
  - `ShiftPattern` with cycle days, anchor date and overnight slots
  - `computeSleepWindow` for the soft sleep hint
  - `Space` and `Tag`
- Drift schema v8 in `lib/services/app_database.dart`: `spaces`, `entries`,
  `reminders` (offset or custom time), `shift_patterns`, `shift_slots`,
  `shift_exceptions`, `shift_checklist_items`, `shift_checklist_completions`,
  `home_items`, `shopping_items`, `home_purchases`, `completions`, `settings`,
  `identity_records`, `paired_device_records` and read-only
  `remote_snapshot_records`. UUIDs, `updatedAt`, soft deletes. Pairing and
  app-lock secrets are excluded from backups.
- `PlannerRepository` as the single read/write seam.
- Riverpod providers in `lib/state/providers.dart`.
- Today screen, Week screen and entry editor.
- Per-occurrence completion for recurring entries.
- Shift patterns use `shift_slots` and `shift_exceptions`, with arbitrary cycle
  lengths, multiple slots per day and overnight slots.
- Timed entries and shifts are timezone-aware: wall-clock template fields in an
  IANA timezone plus resolved UTC anchor instants, expanded in the stored zone
  and displayed in the device zone.
- Personal, Work and Home are the three seeded spaces, with migrations v1→v8
  tested against real rows.
- Tags and entry tags with a manager, editor chips and a global filter.
- Per-occurrence completion, keyed by the occurrence date in the entry's stored
  timezone.
- Today, Week and Calendar tabs: month/week/day modes, markers, shift bars, a
  24-hour day timeline, day detail, navigation, jump to today and a stable
  selected date.
- Multi-day all-day and timed entries, recurrence skip dates, moved or
  time-changed occurrences, ordinal weekdays, negative month days and
  `BYSETPOS`.
- Shift-pattern editor with cycles, multiple slots, overnight slots, exceptions,
  preview, overlap validation, job tags, per-date checklists and per-pattern
  sleep buffers.
- Multiple reminders per entry, including absolute times, Android
  channels/permissions/exact alarms, a 90-day queue rebuilt on
  start/resume/timezone change, notification taps and snooze/complete actions.
- Settings for theme, English/Spanish, week start, hiding Work, work/quiet hours,
  defaults, sleep buffers, backup, sync/MCP switches and About.
- Versioned JSON backup with a validated, transactional import (schema v8),
  schema 3–15 upgrades, and automatic daily local copies with rotation.
- Home inventory, shopping list, low-stock flow, quick quantity adjustments,
  purchase history and interval maintenance with a dedicated due view.
- CSV export/import for entries, shopping and inventory.
- Read-only GymMane weekly schedule import with dedupe and an all-day fallback.
- Optional local PIN app lock over the existing PBKDF2 primitive, with a PIN pad
  adapted from Streak.
- Soft sleep window on Today with configurable commute, wind-down and wake
  buffers.
- Local-only ICS import with a documented RRULE subset, `EXDATE`,
  `RECURRENCE-ID`, TZID aliases, multi-day timed events and update-on-reimport;
  read-only ICS export.
- Local pairing identity with a PBKDF2 PIN hash, self-signed pinned TLS and a
  six-digit, five-minute pairing session. Shared keys and certificates are
  never included in backups.
- mDNS discovery through Bonsoir with a manual host/port fallback, signed
  HTTPS queries, a nonce replay cache and automatic refresh on launch, resume,
  discovery and a five-minute timer.
- Read-only snapshots on a Devices page, persisted across restarts; the local
  plan is never merged with a remote one and keeps working when a peer is
  offline. The snapshot payload carries spaces, tags, contexts, projects,
  habits, the next week of entries and shifts, inventory and shopping.
- In-app pairing requests (protocol 4): the initiating device sends a
  five-minute request with a one-time code, the peer approves locally with its
  PIN, and the final key exchange is bound to the approved request and a
  one-time token. A device-local dataset id and `hasUserData` flag travel with
  the request; full replica sync uses them for source selection.
- Local MCP endpoint on loopback with a bearer token: strict MCP 2025-06-18
  sessions and version headers, Origin/Host checks, rate limits, 70 tools
  (31 read, 36 gated writes), idempotent writes, structured JSON results and
  write tools behind a setting.
- Read-only companion JSON export import with a documented schema and dedupe.
- Work-hours visibility and quiet hours, custom reminder times, and Android
  snooze/complete notification actions.
- Global search over entry titles and notes, tag names and household items.
- Android home-screen widget with today's plan and the next shift.
- Accessibility basics: calendar and shift semantics, calendar text scaling,
  tooltips on icon actions and Ctrl+F/Ctrl+1..3 shortcuts.
- English/Spanish ARB coverage for shipped screens, enforced by a parity test
  and a widget-literal scanner.
- A tagged release workflow for signed split-per-ABI APKs, a Linux bundle and
  checksums, with the keystore documented as a user-provided step.
- Linux debug build and Android debug APK both pass.
- Sync rework Phase 2 and 3: schema v14 with a persisted HLC, local change feed,
  per-field versions, tombstones and peer cursors; stable sync ids on shift
  slots/exceptions; a field-group mapping and write capture in `AppDatabase`;
  per-row child writes; dependency-ordered snapshot pages, delta pages,
  transactional field-level apply and a pull engine; signed
  `/sync/snapshot` and `/sync/changes` endpoints; scheduled per-peer pulls,
  staged source replacement with backup/PIN/rollback, the Devices sync status
  and source-choice UI, an advisory roster, and reminder/`weekStart`/widget
  refresh after apply; mDNS advertises the bound IPv4 in the TXT record so an
  IPv6 link-local resolution cannot break a pairing request.
- Content-addressed media sync (Design B, protocol 4): schema v15 adds
  `image_media_id` to contexts/projects and the device-local
  `media_cache_records` index; the `image` merge group is atomic and
  `image_path` stays stripped from every payload; `POST /sundial/v1/sync/media`
  serves only registered `media/cache/<sha256>.png` files to paired devices,
  with 32-id, 4 MiB item and 8 MiB response limits; normal pulls retry missing
  images without blocking rows; source replacement verifies staged images or
  aborts; backup v15 carries ids and bytes and rebuilds the index.
- Dated journal (schema v18, protocol 5; the current schema is v20 with the
  tracked-session correction marker and the v19 optional entry due date): `journal_entry_records` and
  `journal_entry_tag_records` store a day-level memory with optional space,
  body, place, amount/currency and tags. The Journal tab has inline quick
  capture, month navigation, space/tag filters, “on this day”, a random memory,
  topic/spending/weekday/month insights and global-search results. Both journal
  entities participate in replica sync; backup schema 19 carries them. Eight
  `journal.*` MCP tools cover read, search, stats and gated writes.
- Calendar read path: schema v17 adds secondary indexes, `watchEntriesBetween`
  prunes to the padded visible window while keeping modified occurrences, and
  range-keyed Riverpod families are auto-disposed. A 5,000-entry week view
  dropped from ~330 ms to ~20 ms in the local probe. Long card lists render one
  page at a time through `SundialPagedList`.
- Tests: app/database/widget and 127 core tests, including real v1–v19 data
  migration tests, journal sync, DST/travel scenarios, backup round-trip, older-schema
  upgrade and rejection, calendar navigation and semantics, shift checklists,
  ICS parsing/import/export, GymMane import, CSV, home tracking, app lock,
  custom times, quiet/work suppression, MCP tools/sessions/protocol, sync snapshot
  persistence, pairing crypto, TLS pinning, replay rejection, MCP auth, search,
  widget data, the shift editor flow, HLC ordering/skew, field-group merges,
  delete/resurrection, idempotent apply, page rollback, source replacement,
  three/four-device mesh convergence, the missing-link rule, payload secrecy,
  media hashing/cache immutability, image add/replace/remove/retry, replacement
  media abort, the media endpoint security boundaries and v14→v15 media
  backfill.
- CI in `.github/workflows/build.yml`: format check, analyze, both test suites,
  a Linux debug build and a debug APK build.
- Zed tasks in `.zed/tasks.json` for deps, codegen, tests, lint, builds and
  device deploy.

**Known gaps:** the v0.9 baseline is functionally green; the v15 replica sync,
Phase 3 replacement/scheduling and media sync are in place. Remaining: the
real-device multi-device and image pass, removal of the transitional read-only
snapshot path, and the optional Phase 4 background pairing. The constraint audit
is in `docs/compliance-audit.md`.

- The Devices page no longer reads the old read-only snapshot card, but
  `/sundial/v1/query` and `remote_snapshot_records` remain for one release
  because the MCP adapter still shares `remote_payload.dart`. Removing them
  needs the MCP payload helpers moved first.
- Real-device replica sync has not yet been observed across two physical
  devices in this run; the mesh, replacement and transport are covered by
  automated tests, and the new Devices page/identity setup was exercised on the
  Android device. The two-device checklist still needs the user's pass.

- Real-device notification delivery, reboot, battery optimization and
  timezone-change behavior still need the user's Android device checklist.
- No dedicated Android `TIMEZONE_CHANGED` receiver; the queue rebuilds on
  resume and after the device zone is re-read.
- Backup import accepts schemas 3 through 15; versions 1–2 are rejected. Import
  replaces the local plan rather than merging.
- ICS import still does not support `BYHOUR`/`BYMINUTE`, multiple
  `BYMONTHDAY` values, `EXRULE`, or non-IANA zones outside the Windows alias
  table; unsupported events are reported as skipped.
- GymMane import reads the JSON payload (`gymmane.json`), ignores `planMoves`
  and uses a one-hour block because GymMane stores no duration.
- The app lock has no recovery code; clearing app data is the only reset. Its
  salt and hash never enter a backup.
- The MCP endpoint is loopback-only and implements 70 tools. It requires MCP
  2025-06-18 lifecycle/session/version headers, validates Origin/Host, rate
  limits calls, returns one JSON response per request, and leaves backup import,
  delete-all, pairing and device settings manual. The new surface still needs a
  real-device client smoke test.
- mDNS depends on the platform daemon (Avahi on Linux, NSD on Android) and still
  needs the user's real-device check. Pairing requests live in memory and are
  cancelled by an app restart.
- LAN snapshots are persisted read-only and restored after a restart; they are
  never merged. A companion app's ContentProvider is not integrated because no
  app and authority were specified; the documented JSON export is the v0.4 path
  and the GymMane JSON import is the v0.8 path.
- The Android home-screen widget updates when the app opens or resumes; it is
  Android-only and has no configuration screen.
- Accessibility is a solid first pass, not a certified audit. Screen-reader
  coverage on a real device and contrast checks against the final palette still
  need the user's review.
- Release signing is a user-provided keystore step. The repository workflow
  refuses to publish without the keystore secrets, but no production key ships
  here.

**Baseline check:**

```bash
flutter pub get
dart run build_runner build --force-jit
flutter analyze --no-fatal-infos
flutter test
(cd packages/sundial_core && dart test)
flutter build linux --debug
flutter build apk --debug
```

On this machine, Gradle 9.5 and AGP 9.3.1 build with the default JDK. The Zed
Android tasks only set `JAVA_HOME` when `/usr/lib/jvm/java-21-openjdk/bin/java`
exists; CI uses Temurin 21. A real Android device is
available for notification, reminder and timezone testing; real-device testing
is part of the work, not a blocker.

## 5. Non-negotiable constraints

1. **Offline core.** No internet dependency, no cloud call, no remote config and
   no telemetry in the core planner.
2. **No accounts.** No email, password reset, cloud identity or remote user data.
   Pairing in v0.4 is username + PIN, local only.
3. **Data ownership.** Everything lives in SQLite on the device. Export and
   backup to a file is a first-class feature.
4. **Optional network.** LAN sync and MCP are off by default, local/LAN only, and
   must never be required to open, edit or complete the plan.
5. **GPL-3.0-only, same as GymMane and Streak.** Keep `LICENSE`,
   `ADDITIONAL_TERMS.md`, `CREDITS.md` and the About screen attribution. The
   permanent package/application id is `app.sundial.Sundial`; do not change it or
   the license without explicit approval.
6. **Android + Linux.** Both must keep building. A feature that breaks either
   target is not done.
7. **No new dependency without a reason.** Prefer the reference projects'
   dependencies, the standard library, Flutter SDK and platform APIs. No
   analytics, ads, Firebase, Supabase or similar.
8. **Do not weaken tests or security** to make a build pass.
9. **Reference-first.** If GymMane or Streak already solves it, use their
   solution. Do not invent a parallel pattern.

## 6. Time model

This supersedes the earlier wall-clock rule.

- Timed entries and shifts are **timezone-aware**. Store an absolute instant
  (UTC `DateTime`) plus the IANA timezone in which the item was defined.
- Display timed items in the device's current timezone. If the device timezone
  changes, the displayed local time shifts. That is intended.
- Recurrence expands in the stored IANA timezone, then converts each occurrence
  to an absolute instant. Use the `timezone` package. Handle DST transitions
  with tests.
- Shift patterns store a workplace timezone and local slot times. Expand to
  instants the same way.
- All-day and date-only items remain `LocalDate` values. A birthday or a tax
  deadline is a date, not a midnight instant, and must not shift by a day.
- Notifications schedule against absolute instants and reschedule on timezone
  changes.
- Do not call `DateTime.now()` deep inside domain logic. Pass `now` and the
  device timezone into pure functions so tests are deterministic.
- Add a migration from the current `dateKey` + minutes fields to the timezone
  model before v0.2.

## 7. Architecture and conventions

The target layout follows Streak's feature-first split, with GymMane's naming
and small-app conventions:

```
lib/
├── app/          MaterialApp, shell and navigation
├── core/         shared widgets, extensions, i18n and routing
├── features/
│   ├── calendar/
│   ├── entries/
│   ├── shifts/
│   ├── tags/
│   ├── home_inventory/
│   ├── settings/
│   ├── backup/
│   ├── sync/
│   └── mcp/
├── models/       plain data classes that are not in sundial_core
├── services/     database, repository, platform side effects
├── state/        shared app state
├── theme/        SundialColors, light/dark ThemeData
└── l10n/         ARB files and generated strings
packages/
└── sundial_core/    pure Dart domain model, recurrence and shift rules
```

The current flat layout (`lib/screens`, `lib/widgets`) is a starting point.
When a screen grows into a feature, move it under `lib/features/<feature>/`
with `data/`, `state/`, `pages/` and `widgets/`, as Streak does. Do not create a
new flat screen if it belongs to a feature.

Rules:

- Domain rules belong in `packages/sundial_core`, with no Flutter imports.
- Screens call `PlannerRepository`, never Drift directly.
- The future LAN server and MCP adapter must call the same repository/service
  layer as the UI.
- One screen per file. Prefer small widgets and pure functions.
- Use `SundialColors` from `lib/theme/app_colors.dart`; do not scatter raw colors.
- Comments explain why, not what. Most code should need none.
- Format with `dart format --line-length 110`. Single quotes. Keep
  `flutter analyze --no-fatal-infos` clean.
- English is the source locale and Spanish is the first translation. Follow the
  ARB setup in GymMane and Streak (`l10n.yaml`, `lib/l10n/app_en.arb`,
  `lib/l10n/app_es.arb`). Do not leave user-facing literals in widgets once the
  ARB layer exists.
- Any schema change needs a Drift migration and a migration test. Do not edit
  `app_database.g.dart` by hand.
- Keep `LocalDate` for all-day dates. Use timezone-aware instants for timed
  entries and shifts.

## 8. Spaces and data model

### Three spaces

Seed and support exactly three default spaces:

- **Personal:** taxes, phone and utility bills, renewals, personal todos,
  friends' and family birthdays, yearly parties and personal dates.
- **Work:** everything work related. Tags separate each job or project.
- **Home:** house inventory, shopping and grocery lists, periodic maintenance,
  household obligations and home projects.

Spaces are database rows, not an enum. A user may add a fourth later, but the
defaults are the three above. Tags are the answer for jobs inside Work and for
people/groups inside Personal; do not add a second space for each job.

### Data model target

- **spaces**: id, name, color, position, timestamps, soft delete.
- **entries**: id, space, title, notes, kind (`task`, `event`, `obligation`,
  `deadline`), all-day date or timezone-aware start/end instants, timezone,
  status, recurrence JSON, source/external id, read-only flag, timestamps,
  soft delete.
- **completions**: entry id plus occurrence date or instant.
- **reminders**: entry id, offset, enabled. Multiple rows per entry.
- **shift_patterns**: id, space, name, timezone, cycle length, anchor date,
  enabled, timestamps, soft delete.
- **shift_slots**: pattern id, cycle day index, start and end local minutes,
  optional label. Allow zero, one or multiple slots per cycle day.
- **shift_exceptions**: pattern id, date, type (`free`, `override`, `extra`),
  start and end, note.
- **tags**: id, space id (nullable), name, color, position, timestamps, soft
  delete.
- **entry_tags**: entry id, tag id.
- **home_items**: id, name, category, location, quantity, unit, reorder level,
  notes, last purchased at, timestamps, soft delete.
- **shopping_items**: id, name, quantity, unit, checked, note, optional
  home_item link, timestamps, soft delete.
- **maintenance**: reuse entries with `lastCompletedAt` and
  `repeatAfterCompletionDays`, or a dedicated table if it keeps the model
  simpler.
- **settings**: key and value.

### Flexible shifts

A shift pattern must express any schedule the user can express in a calendar:

- Fixed weekly, rotating N-day cycles, and arbitrary cycle lengths.
- Per-day start and end times, including overnight shifts.
- Zero, one or multiple slots per day.
- Date-level exceptions: swap a Saturday, add an extra shift, mark a day free.
- A 14-day cycle or exceptions must express: Mon-Fri 15:00-22:00, Saturday
  10:00-23:00, Sunday free; next week Mon-Fri 15:00-22:00, Saturday free,
  Sunday 10:00-22:00.
- The editor must preview the next N days and validate overlaps.

Do not force the user into a fixed weekly template. Do not encode shifts as
hundreds of one-off entries.

## 9. Feature areas

### 9.1 Work

- Work space with one entry per commitment.
- Tags for jobs and projects.
- Shifts as background blocks, never tasks to check off.
- Flexible shift patterns and per-shift checklists.
- Calendar view that shows shifts and entries together.
- ICS import first; provider OAuth only if ICS is not enough. No chat or
  issue-tracker integration in v1.

### 9.2 Home

- Inventory items with quantity, unit, location and reorder level.
- Shopping and grocery lists, checked off as bought.
- Periodic maintenance and interval-after-completion tasks.
- Household obligations and one-off repairs.
- Keep it lightweight. Sundial is not a full inventory-management or accounting
  system.

### 9.3 Personal

- Taxes, bills, renewals and admin deadlines with lead-time reminders.
- Personal todos and project blocks.
- Birthdays, anniversaries, parties and yearly dates.
- Tags for people and groups. This is not a CRM.
- A note field for portal links or account references.

### 9.4 Health and sleep

- Gym times from a companion app, read-only, or manual entries.
- A soft sleep window computed from the last and first commitments of the day.
- A warning when a plan eats into the window, not a lecture.

## 10. Offline, identity, sync and MCP

### 10.1 Offline by default

The core app has no internet dependency. Everything is in SQLite on the device.
Export and backup to a file is a first-class feature. If sync is never turned
on, the app is complete.

### 10.2 Identity is pairing, not an account

Username plus PIN, no server, no email, no password reset. The PIN is hashed
locally with a vetted password-hashing package and never sent anywhere. It
exists to pair devices the user owns, not to identify the user to a service.

Pairing flow: one device shows a short code, the other enters it, both store a
shared key. Use a standard pairing pattern; do not invent cryptography.

### 10.3 LAN sync is a pull-only replica

> Updated 2026-11-21: the replica-sync decision supersedes the earlier
> query-only rule. Phase 2 through Phase 5 shipped the v14 replica schema, the
> store/engine, signed snapshot/changes/media endpoints, scheduled pulls,
> staged source replacement, the Devices sync UI, protocol 4
> content-addressed images (schema v15) and the schema-v18 journal entities
> (protocol 5). The old read-only snapshot endpoint/table are kept for one
> release and are no longer read by the UI.
> The target is a full replica on every paired device with a field-level LWW
> map and tombstones, a 2–4 device pairwise mesh, and an explicit source
> replacement on first pairing. There is still no cloud, relay, account or
> conflict dialog.

Each device owns a full copy of the planner rows. A peer only serves its own
snapshot, change feed and registered media cache; it never writes into the
caller's database. The schema is sync-ready: UUIDs, `updatedAt`, soft deletes
and, from v14, HLC field versions, a local change feed and tombstones. Only
`weekStart` is a synced setting; pairing keys, identity secrets, MCP tokens,
app-lock data, sync cursors and image paths stay device-local. Context/project
images sync by SHA-256 `image_media_id`; `image_path` and the image files never
leave the device. The media cache is an index, not a synced table.

Sync is **automatic when possible**:

- A single opt-in master switch.
- When both paired devices are reachable on the same LAN, discover and query
  automatically on app start, app resume and network change.
- Manual refresh is always available.
- No cloud relay, no background traffic when the devices are not on the same
  network.
- If a device is offline, the local copy still works.

Discovery over mDNS/DNS-SD, transport over HTTPS or WebSocket with a pinned
self-signed certificate. Bind to the LAN only.

### 10.4 MCP is optional and local

The MCP server is a thin adapter over the same repository/service layer the UI
uses. It runs on the desktop, binds to loopback or the LAN, and is off by
default. It can read and, behind a setting, write. Tools are namespaced by
space, for example `personal.today`, `work.next_shifts`, `home.shopping`,
`plan.create`.

No internet, no external server, no account. The agent is outside the app. Sundial
is not a chatbot host.

### 10.5 Companion apps

When another app already owns a domain, the integration is read-only and local.
On Android, a ContentProvider or a small export is a better fit than a network
listener: no internet permission, no port, no server. Sundial must work without the
companion app; manual entry is always available.

## 11. Screens

Target screens:

- **Today.** Today's shifts, entries and completions, grouped by space.
- **Week.** Seven-day timeline with shift blocks and entries.
- **Calendar.** Month and week modes, month navigation, jump to today, week
  start from settings, entry/shift indicators, tap a day for detail, add from
  the day. Reference: Streak's `activity_calendar.dart`,
  `express_month.dart` and `day_timeline_page.dart`.
- **Entry editor.** Title, space, type, date/time or all-day, timezone,
  recurrence, reminder offsets, tags, notes, delete.
- **Shift pattern editor.** Cycle, anchor, timezone, per-day slots, exceptions,
  preview and overlap validation.
- **Tags manager.**
- **Home inventory and shopping list.**
- **Settings.** Theme, locale, week start, work hours, default reminder lead
  times, data folder, backup, sync and MCP switches, About.
- **Backup and import.**
- **Search.**

The current app has Today, Week and the entry editor. Everything else is later.

## 12. Reference projects and documentation

Reference projects:

- GymMane: https://github.com/InlitX/GymMane
- Streak: https://github.com/InlitX/streak
- InlitX projects overview: https://info.inlitx.xyz

Platform and libraries:

- Flutter: https://docs.flutter.dev
- Dart: https://dart.dev
- Drift: https://drift.simonbinder.eu
- Drift migrations: https://drift.simonbinder.eu/Migrations/
- Riverpod: https://riverpod.dev
- Provider: https://pub.dev/packages/provider
- Material 3: https://m3.material.io
- `timezone`: https://pub.dev/packages/timezone
- `flutter_timezone`: https://pub.dev/packages/flutter_timezone
- Flutter internationalization: https://docs.flutter.dev/ui/accessibility-and-localization/internationalization
- Zed tasks: https://zed.dev/docs/tasks

Features:

- iCalendar / RFC 5545: https://datatracker.ietf.org/doc/html/rfc5545
- mDNS / RFC 6762: https://datatracker.ietf.org/doc/html/rfc6762
- DNS-SD / RFC 6763: https://datatracker.ietf.org/doc/html/rfc6763
- MCP specification: https://modelcontextprotocol.io/specification
- Android notifications:
  https://developer.android.com/develop/ui/views/notifications
- `flutter_local_notifications`:
  https://pub.dev/packages/flutter_local_notifications
- Android ContentProvider:
  https://developer.android.com/guide/topics/providers/content-providers
- Android exact alarms:
  https://developer.android.com/about/versions/12/behavior-changes-12#exact-alarm-permission

## 13. Roadmap and acceptance criteria

Work in this order. Do not start a later milestone before the previous one is
usable, tested and documented.

### v0.1 Foundations (done)

See section 4. Keep the existing tests green.

### v0.1.5 Timezone, three spaces and flexible shifts (prerequisite) (done)

- [x] Replace the wall-clock timed model with timezone-aware instants and an IANA
  timezone on entries and shift patterns.
- [x] Keep `LocalDate` for all-day items.
- [x] Add the Personal space and migrate the Home/Work seed to Personal/Work/Home.
- [x] Replace one-slot shift patterns with `shift_slots` and `shift_exceptions`.
- [x] Allow multiple slots per day, overnight slots and cycle lengths beyond 7.
- [x] Add migration tests and timezone/DST tests.
- [x] Update the domain, schema, repository, providers and UI.

**Exit criteria:** changing the device timezone shifts timed items and leaves
all-day dates alone; a 14-day shift cycle with per-day times and exceptions
expands correctly; all tests and both builds pass.

### v0.2 Daily use (done)

**Calendar and navigation**

- [x] Month and week calendar views, modelled on Streak.
- [x] Previous/next month and week, jump to today, selected-day detail.
- [x] Week start setting.
- [x] Keep the selected date stable while editing.

**Notifications and reminders**

- [x] Local notifications with `flutter_local_notifications` and `timezone`, using
  Streak's notification and reminder files as the reference.
- [x] Request the Android notification permission on 13+.
- [x] Handle exact alarms and Android 12+ permission behavior.
- [x] Reschedule pending reminders after reboot and timezone changes.
- [x] Multiple reminders per entry.
- [x] Reminder editor in the entry sheet.

**Shift-pattern editor**

- [x] Create, edit and delete patterns.
- [x] Cycle length, anchor date, timezone, one or more slots per day, overnight
  slots, date exceptions.
- [x] Preview the next N days.
- [x] Validate cycles and overlapping shifts.

**Tags**

- [x] `tags` and `entry_tags` tables, with migration and tests.
- [x] Create/edit/delete tags, assign them to entries, filter by tag.
- [x] Tags separate jobs inside Work and people/groups inside Personal.

**Settings**

- [x] Theme mode (system/light/dark).
- [x] Language (English/Spanish) and week start.
- [x] Work-hours visibility or work-space hiding.
- [x] Default reminder lead times.
- [x] Data/backup location and export entry point.
- [x] Sync and MCP switches, both off by default.
- [x] About screen with GPL-3.0 and upstream inspiration credit.

**Backup**

- [x] Versioned JSON export of all user data.
- [x] Import with validation, schema-version checks and a transactional write.
- [x] Preserve UUIDs, timestamps, timezones and soft deletes.
- [x] Round-trip test: export, clear, import, compare.

**Localization foundation**

- [x] Add the ARB layer following GymMane and Streak.
- [x] English source, Spanish translation.
- [x] No new user-facing literals in widgets.

**Exit criteria:** the app can be used daily without a terminal; calendar and
reminders work; backup restores; all tests pass; Linux and Android debug builds
pass; the user confirms real-device daily use before v0.3.

**Real-device note:** the user still needs to confirm notification delivery,
reboot, battery optimization and timezone-change behavior on the Android
device. The manifest includes the plugin boot receiver; the queue is rebuilt on
app resume, but a dedicated `TIMEZONE_CHANGED` receiver is not implemented.

### v0.3 Home and maintenance (done)

**Home inventory and shopping**

- [x] `home_items` and `shopping_items` with migration and tests.
- [x] Add, edit, archive items; quantity, unit, location, reorder level.
- [x] Shopping/grocery list with check-off.
- [x] Low-stock and "to buy" views that stay lightweight.

**ICS import**

- [x] Pick a local `.ics` file. No network.
- [x] Parse at least `VEVENT`, `DTSTART`, `DTEND`/`DURATION`, `SUMMARY`,
  `DESCRIPTION`, all-day events and a documented RRULE subset.
- [x] Use `TZID` when present; convert to absolute instants and keep the source
  timezone.
- [x] Store imported events as read-only entries with a source/external id.
- [x] Deduplicate on re-import.
- [x] Test with fixture files. Document unsupported features (EXDATE,
  RECURRENCE-ID, complex time zones) instead of pretending they work.
- [x] Do not build Google/Microsoft OAuth: ICS covers the v0.3 need.

**Interval after completion**

- [x] Add `lastCompletedAt` and `repeatAfterCompletionDays` with a migration.
- [x] Compute the next due date in `sundial_core`, with tests.
- [x] Completing the task updates `lastCompletedAt` and schedules the next one.
- [x] Show overdue/soon states without turning the app into a notification storm.

**Sleep window**

- [x] Configurable commute, wind-down and wake buffer.
- [x] Compute a soft sleep window from tomorrow's first commitment and today's
  last commitment.
- [x] Show it as a background block, not a task.
- [x] Warn when a plan eats into it.
- [x] Pure calculation in `sundial_core` with tests.

**Shift checklist**

- [x] Checklist items attached to a shift pattern.
- [x] Completions keyed by pattern + date + item, so each shift occurrence is
  independent.
- [x] Editor and per-shift checklist UI.
- [x] Tests for independence across occurrences.

### v0.4 Sync and MCP (done)

**Pairing**

- [x] Username + PIN. Hash locally with a vetted password-hashing package.
- [x] Never send the PIN anywhere. No email, no reset, no server.
- [x] Standard short-code pairing: one device shows a code, the other enters
  it, both store a shared key.
- [x] Constant-time comparisons and no secrets in logs.

**LAN discovery and automatic query**

- [x] mDNS/DNS-SD discovery, with manual host/port fallback.
- [x] Query only. No database replication, no merge, no CRDT.
- [x] HTTPS with a pinned self-signed certificate.
- [x] Pairing required. Bind to LAN only. No cloud relay.
- [x] Automatic when both paired devices are on the same LAN, with manual
  refresh.
- [x] If a device is offline, the local copy still works.

**Companion-app integration**

- [x] Read-only integration through a documented local JSON export, with a
  space choice and dedupe.
- [x] Sundial works without the companion app; manual entry is the fallback.
- [x] No network server is required from the companion app.

**MCP**

- [x] Thin adapter over the same repository/service layer. No direct SQL.
- [x] Off by default. Loopback only. Bearer-token auth.
- [x] Tools namespaced by space: `personal.today`, `work.next_shifts`,
  `home.shopping`, `plan.create` and `plan.complete`.
- [x] Read-only by default; write tools behind an explicit setting.
- [x] Test tool schemas, permission checks and failure cases.

**Shipped in v0.4:** schema v5 with local identity and paired-device tables
(excluded from backups); PBKDF2 PIN hashing; pinned self-signed TLS; six-digit
pairing bound to both certificate fingerprints; signed queries with timestamp
and nonce replay checks; Bonsoir mDNS with manual fallback; automatic and manual
refresh; Devices and MCP pages; loopback JSON-RPC MCP with read and gated write
tools; and a read-only companion export import. See the v0.4 notes in
`docs/full-docs.md` for the limitations.

### v0.5 Polish and release (done)

- [x] Search across titles, notes, tags and home items.
- [x] Home-screen widgets where the platform supports them (Android).
- [x] Better empty states, loading states and error states.
- [x] Accessibility: semantics, text scaling, touch targets, keyboard
  navigation on desktop.
- [x] Complete English and Spanish ARB coverage. No user-facing literals left in
  widgets. Add tests that enforce it.
- [x] Performance pass on large calendars and long recurring ranges.
- [x] Optional CSV import/export: skipped as optional. JSON backup remains the
  canonical format, and ICS plus the companion export cover local imports.
- [x] Release workflow mirroring the reference projects: split-per-ABI APKs,
  GitHub Releases/Obtainium, optional F-Droid/IzzyOnDroid/OpenAPK, Linux
  release artifacts, user-provided signing keystore.

**Shipped in v0.5:** global search; an Android `home_widget` provider; calendar
and week error banners; semantics and text scaling; ARB parity and literal
scanners; an O(1) count-rule ordinal; `.github/workflows/release.yml` and
`docs/release.md`. The v0.5 surface is complete, but v1.0 has a wider scope.

### v0.6 Visual foundation and truth pass (done)

- [x] Bundle the reference font family and a real type scale.
- [x] Apply `SundialColors` through `context.mc` and add component themes.
- [x] Port the shared UI kit (cards, sheets, section labels, pressables, glass,
  empty state, page motion).
- [x] Replace the stock app bar/nav bar/FAB shell with the reference-style shell.
- [x] Sweep every shipped screen to use the kit.
- [x] Add shell/component golden or widget smoke tests.
- [x] Correct the reference map and screenshots to match reality.

### v0.7 Calendar, recurrence and shift completeness (done)

- [x] Day timeline with shift background blocks.
- [x] Multi-day all-day and timed entries.
- [x] Recurrence skip dates, modified occurrences and ordinal rules.
- [x] Tagged shift patterns and shift-aware tag filtering.
- [x] Per-slot shift checklist keys (schema migration + test).
- [x] Read-only ICS export.
- [x] Per-pattern commute/wind-down overrides for the sleep window.
- [x] ICS hardening: `EXDATE`, `RECURRENCE-ID`, Windows `TZID` aliases,
  multi-day timed events and update-on-reimport.

### v0.8 Data interchange, home tracking and privacy (done)

- [x] Read-only GymMane schedule import (`weeklyPlan`, `routines`, `trainAt`).
- [x] Automatic local backups with rotation and older-schema upgrade.
- [x] CSV export/import for entries, shopping and inventory.
- [x] Inventory adjustments/dashboard, shopping grouping and a maintenance view.
- [x] Optional local PIN app lock.

### v0.9 MCP, LAN sync and notification reliability (done)

- [x] Full MCP tool set (search, range lists, update/delete/uncomplete, shifts,
  home, shopping, tags, sleep) with writes behind the existing switch.
- [x] Streamable HTTP session handling for MCP clients.
- [x] Persistent read-only LAN snapshots and a richer query payload.
- [x] Work-hours visibility and quiet hours, including notification suppression.
- [x] Custom reminder times and notification actions where supported.
- [x] Document timezone-safe absolute scheduling and rebuild on resume/boot.

### v1.0 finish line

Sundial is v1.0 when:

- v0.1.5 through v0.9 are complete and documented, with the acceptance criteria
  in `docs/completion-plan.md`.
- The app is daily-usable offline on Android and Linux.
- Every generalized scenario in `docs/completion-plan.md` passes.
- The visual layer follows the GymMane/Streak references or documents a
  deliberate deviation.
- Calendar, flexible shifts, reminders, tags, settings, home inventory and
  backup are complete.
- Backup and restore are proven by tests.
- Reminders are reliable across reboot, time-zone changes and battery
  optimization on the user's real device.
- LAN sync and MCP are optional, automatic when possible, documented and tested
  for their security boundaries.
- English and Spanish are complete.
- `flutter analyze` is clean, app and core tests pass, and both platform builds
  succeed.
- `README.md`, `docs/full-docs.md` and the roadmap reflect the shipped state.
- There are no known P0/P1 data-loss, notification or security bugs.
- Release signing is documented as a user-provided step. Do not call a
  debug-signed build a production release.
- The About screen shows GPL-3.0 and the upstream InlitX inspiration credit.

**Status:** v0.5 is shipped and tested; v0.6 through v1.0 are the active
completion program. The old "only the device checklist remains" statement was
incorrect. See `docs/completion-plan.md` and `docs/progress.md`.

## 14. Working method

1. **Baseline:** run the commands in section 4 before touching code.
2. **Reference audit:** open the mapped GymMane/Streak files before designing a
   solution. Write down which one you follow.
3. **Plan:** list the files you will change and identify schema/domain/UI
   impact. Ask only blocking questions.
4. **Implement:** one coherent change at a time. Keep unrelated refactors out.
5. **Test:** add or update tests with every behavior change. Domain changes need
   core tests; schema changes need migration tests; critical flows need widget
   tests; timezone changes need DST/travel tests.
6. **Validate:** run analyze, both test suites and the relevant build.
7. **Document:** tick the roadmap boxes and update `docs/full-docs.md`,
   `README.md`, `docs/reference-map.md` and `CONTRIBUTING.md` when the shipped
   state changes.
8. **Commit:** one topic per commit. Subject under 50 characters; explain why in
   the body. Do not push unless a remote and permission exist.
9. **Report:** files changed, behavior changed, tests run, builds run, open
   questions and the next milestone.

Use `.zed/tasks.json` for `deps`, `codegen`, `test: all`, `lint: analyze`,
`lint: format`, Linux/Android builds and the APK deploy task.

Stop at milestone boundaries when a decision needs the user. Otherwise continue
to the next milestone.

### Definition of done for a change

- [ ] Domain rules have tests in `packages/sundial_core`.
- [ ] Schema changes have a Drift migration and a migration test.
- [ ] Timezone behavior has DST/travel tests.
- [ ] Critical UI flows have a widget test, or documented manual steps.
- [ ] `flutter analyze --no-fatal-infos` is clean.
- [ ] `flutter test` and `(cd packages/sundial_core && dart test)` pass.
- [ ] The format check in the Zed tasks or CI passes.
- [ ] Linux debug and Android debug builds pass.
- [ ] Visual changes show the reference style or document the deviation, with a
      screenshot or golden test.
- [ ] `docs/full-docs.md`, `docs/completion-plan.md` and the roadmap checkboxes
      are updated.
- [ ] The solution follows a GymMane/Streak reference, or the deviation is
      documented.
- [ ] No new account, cloud, telemetry or unnecessary network dependency.
- [ ] No secrets or personal data in code, docs, commits or screenshots.
- [ ] English/Spanish strings stay in ARB once localization lands.
- [ ] Visual changes include a screenshot in the report.

## 15. Known pitfalls

- **Timezones.** Timed items are instants; all-day items are dates. Test DST
  spring-forward, fall-back and a device timezone change.
- **Recurrence.** `until` is inclusive; `count` includes the anchor; monthly
  days clamp to the month length; Feb 29 falls back to Feb 28 in normal years.
  Expand in the stored IANA timezone, then convert to instants.
- **Shift complexity.** Overnight shifts cross midnight; cycles can be longer
  than a week; a day can have zero, one or multiple slots; exceptions override
  the pattern.
- **Per-occurrence state.** Completion is keyed by entry + occurrence. Shift
  checklist completion is keyed by pattern + date + item. Do not collapse them.
- **Android reminders.** Battery optimization, exact-alarm permission, reboot,
  timezone changes and notification permission on Android 13+ are the usual
  failures. Test on the real device.
- **ICS reality.** Time zones, floating times, all-day events and recurrence
  exceptions are messy. Support a documented subset and fail gracefully.
- **Sync scope.** Do not build replication, merge or CRDT. Query the owner of
  the data. The schema is sync-ready; the UI is not.
- **MCP security.** No internet, no unauthenticated bind, no direct database
  access, no write tools on by default.
- **Backup safety.** Validate before writing. Never partially import a corrupt
  file. Keep a schema version and preserve timezones.
- **Home inventory scope.** Keep it a lightweight list, not an ERP.
- **Scope creep.** Calendar, reminders and daily use come before sync/MCP.

## 16. What not to do

- Do not rewrite the app from scratch or fork another project.
- Do not invent a new component, navigation or notification pattern when
  GymMane or Streak already has one.
- Do not keep a custom stack when the reference projects already solve the
  problem; document any justified deviation.
- Do not run two state-management systems.
- Do not add accounts, cloud sync, analytics, ads or remote config.
- Do not add demo or fake personal data beyond the three seed spaces.
- Do not edit `doc-personal/` or publish its contents.
- Do not hand-edit generated `.g.dart` files.
- Do not change the GPL-3.0-only license, package id or visible credits.
- Do not mark a roadmap item done without tests, a build and updated docs.

## 17. Decisions already made

These are settled. Do not reopen them without the user asking.

1. **Shifts:** any configuration the user can express in a calendar. Fixed,
   rotating, per-day times, multiple slots, overnight and date exceptions.
2. **Spaces:** three defaults: Personal, Work and Home. Tags separate jobs and
   people/groups.
3. **Sync:** automatic when both paired devices are on the same LAN, with a
   manual refresh fallback. Opt-in master switch.
4. **Languages:** English source and Spanish first. Follow GymMane/Streak's ARB
   setup.
5. **Distribution:** same as GymMane/Streak. GitHub Releases/Obtainium first,
   optional F-Droid/IzzyOnDroid/OpenAPK, local APKs for testing. User-provided
   signing keystore.
6. **License:** GPL-3.0-only with Section 7(b) attribution, same as the
   reference projects.
7. **Real-device testing:** the user has an Android device and will test
   reminders, notifications, reboot and timezone behavior.
8. **Visual language:** GymMane for the shell, settings and type; Streak for the
   calendar, sheets and motion. On 2026-11-23 the user explicitly approved Aero
   2.0 as a second, first-class visual style. Classic remains the GymMane/Streak
   reference language; Aero is the Frutiger-Aero-inspired style pack. Both are
   data-driven through `SundialStyle` in `lib/theme/sundial_style.dart`. Do not
   add per-screen style-name branches; add a generic style field or feature
   getter instead. See `docs/aero-2.md`.

Remaining implementation choices (decide, document, keep moving): default week
start, default reminder lead times, exact home-inventory fields, and the first
MCP tool set.

## 18. First actions

Do these in order:

1. Run the baseline commands from section 4.
2. Read `docs/reference-map.md` and open the corresponding GymMane/Streak files.
3. Read `docs/full-docs.md` and `CONTRIBUTING.md` completely.
4. Summarize the current state in five bullets and state which reference
   implementation you will follow for each area.
5. Propose a file-level plan for v0.1.5: timezone-aware entries/shifts, the
   Personal space, and `shift_slots`/`shift_exceptions`.
6. Ask only blocking questions. If none, start v0.1.5.
7. Implement v0.1.5 with migrations and DST/travel tests.
8. Then start v0.2 with the calendar view and week navigation, followed by
   notifications, the shift editor, tags, settings and backup.
9. Validate, update the docs, and continue through the roadmap.

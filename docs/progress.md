# Progress log

Keep this file current. A fresh context window should be able to resume from it.

## 2026-12-17 — Liquid Glass style

Added a third named visual style, **Liquid Glass** (`SundialVisualStyle.liquid`),
with the same kind of data-driven style pack as Aero: `SundialStyle.liquid` in
`lib/theme/sundial_style.dart`, `LiquidTokens` in `lib/theme/liquid_colors.dart`
(day and night aurora palettes, contrast-checked), Plus Jakarta Sans, and a
`SundialGlassSpec` resolved per brightness and preset.

The material lives in `lib/core/glass/`: `GlassSurface` (backdrop blur +
saturation/brightness, wash, reading dim, optics), `assets/shaders/glass_optics.frag`
(specular rim lit from the top-left, inner bevel on the shadow side, prismatic
corner fringe), `GlassMotion`/`GlassPress` (spring press, no ripple),
`LiquidEnvironment` (slow aurora blobs), `GlassPrograms` (shader loader with a
gradient fallback). `ui.ImageFilter.shader` was probed on the phone and the
Desktop and does not receive usable coordinates/uniforms in this engine, so the
lens refraction band is reserved on the spec and the optics are painted in the
paint path instead; see `docs/liquid-glass.md` §1.

The shared kit (cards, sheets, menus, shelves, nav bar, sidebar, fields,
segmented, switch, progress, page header, toasts) and the feature recipes
(calendar, task cards, journal, tags, stats, plan, spaces, inventory, sync) read
Liquid recipes through `context.mc`, `context.style` and `context.glassSpec`;
Classic and Aero recipes are unchanged.

Settings ▸ Appearance gains the Liquid style segment and a Glass section
(material preset Clear/Frosted/Crystal/Lite and a Reduce transparency switch,
which draws every surface solid); Settings ▸ Sound gains a **Liquid** sound pack,
17 newly synthesised glass cues in `assets/sounds/liquid/` and the Android raw
resources. Selecting Liquid switches the sound pack to it, mirroring Aero.

Tests: `test/liquid_contrast_test.dart` (WCAG matrix, no gaps),
`test/liquid_glass_test.dart`, `test/liquid_kit_test.dart`,
`test/liquid_features_test.dart`, `test/liquid_settings_test.dart`, extended
`test/style_system_test.dart`, and four Liquid renders in the screenshot
harness (`v4-liquid-*.png`).

## Current milestone

Sundials 1 and 2 are published. Sundial 3 (`3.0.0+13`) is the current release:
it fixes the Linux close crash and the MCP response media type, and rebuilds the
Android and Linux artifacts. FlatPark is re-pinned to the v3 AppImage in
flatpark/flatpark#1845; the package also moved to appimage-tools v3 because the
v2 prebuilt release was removed. The local system-install unpack check passes;
the PR checks await maintainer approval. The remaining work is the real-device
checklist, the FlatPark and OpenAPK submissions, Obtainium verification, and
Flathub's offline-source vendoring (deferred).

The sync rework shipped Phase 0 through Phase 5 on 2026-11-21, including
content-addressed media sync. Its remaining work is the real-device multi-device
and image pass and the optional Phase 4 background listener. The transitional
read-only snapshot path (`/sundial/v1/query` and `remote_snapshot_records`) was
removed in schema v24. The 2026-12-07 device pass added live
connection status and queued-change catch-up, and fixed two real-data sync
defects; a true SSID A → B switch remains on the checklist.

Aero 2.0 shipped on 2026-11-23 as a first-class, brightness-aware style system;
see the new entry below and `docs/aero-2.md`. The earlier “stop gate” notes are
historical. The dated journal shipped on 2026-12-08 (schema v18, protocol 5)
with eight `journal.*` MCP tools. The current schema is v24, which simplifies a
memory to one free-form text plus photos and drops its space/amount fields on top
of the v20 correction marker and the v19 optional entry due date; both paired
devices must run the current build before journal rows can cross the LAN.

A full pre-distribution sanity pass ran on 2026-11-26. It added 23 fixes with
regression tests and an interactive device sweep. The MCP endpoint was hardened
on 2026-11-29 and the planner gained windowed calendar reads and secondary
indexes; the current gate is 604 app tests and 124 core tests. See
`docs/device-run-2026-11-26.md` for the earlier PASS/FAIL table and the
remaining caveats.

The permanent Android and Linux identity migrated to `app.sundial.Sundial` on
2026-11-27, before the first public release. Versioning, release-workflow
hardening, AppImage packaging and the Flatpak sandbox pass followed on
2026-11-28; Flathub offline-source vendoring remains deferred. See
`docs/distribution.md`.

## 2026-12-14 Finance module P1–P4 completed

Finance shipped end to end at schema v22: accounts, ledger, transfers,
recurring payments and Today obligations (P1); Frankfurter v2 exchange rates
off by default behind Online, display-currency lines with per-currency
fallback, manual rates page and immutable FX snapshots on transactions (P2);
invoice capture with bundled ML Kit, receipt store, review screen and telemetry
stripped (P3); finances CSV export, month summary sheet, receipt storage usage,
delete-all finance data and the 12 `finance.*` MCP tools (P4).

Also closed the gaps found in review: F-09 transaction detail with
snapshot / looked-up / unavailable FX states and transaction editing, per-row
converted amounts, hub month in/out card, hide-balances privacy blur
(session-scoped reveal), and receipt photos now travel through the shared
content-addressed media store — JPEG accepted alongside PNG, registered on
capture, fetched by the LAN media step (`financeTransaction.attachment_media_id`)
and carried by backup/restore; delete-all finance drops the receipt cache rows
and files.

Device pass (part 1) on the MAR-LX3A: OCR probe, capture prefills, save and the
telemetry wire check passed. The device run found two real parser shapes —
label/amount on separate lines and two-column OCR ordering — fixed with tests.
The 20-real-receipt accuracy gate needs the user's receipts.
App suite: 852 tests; core package: 180 tests; analyzer clean. Details in
[device-run-2026-12-14.md](device-run-2026-12-14.md).

## 2026-12-13 Journal simplification (schema v21)

- **One memory, one field.** The editor is now a single auto-growing multi-line
  text field plus date, tag chips and photos. Space, place, amount and currency
  are gone from the model, the sheet, the filters, the insights and the MCP
  surface. The migration folds the old columns into `text` as paragraphs
  (title, body, place, then `€12.50`) instead of dropping them, so no note is
  lost; `_migrateToV21` rebuilds the table through Drift's `TableMigration` and
  adds `journal_image_records`.
- **Consistent tag affordance.** `TagChip` is now the one tappable tag: flat
  pill with a 16 px icon when unselected, tag-colour fill + 1.5 px rim + a check
  on a solid plate when selected. It is used by the journal picker, the filter
  row and the entry editor, and the list card uses the same 16 px plate, so icon
  size no longer varies between screens. The global chip theme uses an opaque
  accent tint so Material chips elsewhere (priority, weekdays, targets) show
  selection too.
- **Photos.** `media/journal/` holds full-size picked images, linked by
  `journal_image_records(entry_id, path, position)`. The sheet shows thumbnails
  with a remove badge, unsaved copies are cleaned up when the sheet is
  dismissed, and backups carry the files. Photos stay out of the live sync feed:
  the LAN media endpoint only moves small PNG stickers, so memories sync their
  text and tags but not their images.
- **Insights** drop the recorded/average amount cards and the spending-by-tag
  section; they now report memories, active days, top tags, photo-including tag
  counts, and the weekday/month histograms.
- **Compatibility.** Backup schema 21 exports `journalImages` and still imports
  a pre-v21 payload by folding title/body/place/amount. The sync store now
  ignores a merge group a peer build no longer carries (the journal's
  `classification`/`amount` groups), so a mixed-version mesh degrades to a
  partial row instead of failing whole pages.
- **Verification:** `dart run build_runner build --delete-conflicting-outputs`,
  `flutter gen-l10n`, `flutter analyze --no-fatal-infos` clean, `flutter test`
  (722 passed, including new chip-state, v20→v21 fold, photo round-trip and
  legacy-sync tests), and `dart format --line-length 110` clean on hand-written
  files.

## 2026-12-11 Sundial 4 published

- **Release:** https://github.com/GabrieleAncillai/Sundial/releases/tag/v4 — CI run
  `48719630807` passed. Assets: three split APKs, `Sundial-4-x86_64.AppImage`,
  `.zsync` and `SHA256SUMS`.
- **Verified after download:** arm64 APK is `versionName=4`, code `2014`, signed
  with `6D:E6:…:41:44`; APK and AppImage match `SHA256SUMS`; the AppImage's
  metainfo carries six screenshots and the v4 release entry.
- **FlatPark:** the registry copies the metainfo, so the listing needed its own
  change. A branch with six screenshots and the v4 release is pushed to
  `GabrieleAncillai/flatpark:sundial-v4-screenshots`; the PR is pending.

## 2026-12-10 v4 release preparation

- **The ten-case v4 device suite passes 10/10** on the MAR-LX3A (1:00), including
  Done today and the finish-decision flow. Report:
  `docs/device-run-2026-12-10.md`.
- **Version bumped to Sundial 4** (`4.0.0+14`); `lib/app_version.dart` regenerated
  and checked with `tool/release_version.dart`.
- **CHANGELOG and metainfo** carry the v4 entry; `docs/release.md` lists Sundial 4
  as current stable and `v4` as the tag.
- **Six desktop screenshots** for the store listing: Today (due/overdue, running
  timer), Plan week, Memories, Journal insights, Stats and Plan month. They are
  committed under `docs/screenshots/v4-*.png`; the metainfo references six images
  with captions. The screenshot seed now covers due dates, undated completions,
  cross-space tracked sessions and journal memories so the listing is not empty.
- The metainfo validates with `appstreamcli validate`.
- Full suite: 684 tests pass; analyzer and formatter clean; debug APK builds.

## 2026-12-09 Timer finishing, Done today and session guard

- **Both issue reports are implemented.** `time.finish` takes `complete`;
  `settings.finishBehavior` (`ask`/`complete`/`keepOpen`) resolves an omitted
  value, and `ask` returns `needsDecision` and writes nothing. The finish control
  opens a decision sheet (with "remember my choice"), a long-press finishes and
  completes, and the completion snackbar offers "Reopen" without deleting the
  tracked session. Recurring entries complete the occurrence only. Completion
  and the session close share one repository transaction and accept an explicit
  completion instant.
- **Undated completions now have a home.** Today shows a collapsible "Done
  today" section with completion time, context and tracked minutes, and the
  entry detail renders `completedAt`. No schema change: the section reads the
  existing `completed_at` and the preferences live in `setting_records`.
- **Guardrails.** `TimeSessionGuard` fires one notification when a session
  crosses `runawayWarnHours` (0 disables) and optionally pauses every running
  session at the local day boundary (`autoPauseAtMidnight`). Settings → Time
  tracking exposes both, plus the finish behaviour.
- **Tests.** New coverage in `mcp_plan_tools_test.dart`, `finish_decision_test.dart`,
  `undated_completion_test.dart`, `time_session_guard_test.dart`,
  `sync_engine_test.dart`, `settings_test.dart` and `backup_test.dart`; full app
  suite 684 tests pass, analyzer and formatter clean. Two integration cases for
  "Done today" and the finish decision were added but not run on hardware (the
  phone was disconnected); the previous eight device flows still stand.

## 2026-12-09 Issue audit: time tracking and undated completion

- **`sundial-issue-time-tracking.md` is implemented in v4.** `at` on
  `time.start`/`stop`/`finish` with the 2-minute skew and 24-hour cap, session
  `add`/`update`/`delete`, the session editor with shared validation, the v20
  `edited_at` migration, backup round-trip and the `timeEntry` sync field groups
  are all in place and tested. Gaps: no runaway warning, no midnight auto-pause,
  the UI edit path takes more than three taps, and no sync test covers a
  corrected session.
- **`sundial-issue-undated-completion.md` is mostly unimplemented.** The
  completion refresh works on the current tree (the 3.0.0+13 staleness does not
  reproduce), but there is no "Done today" surface, `completedAt` is never
  rendered, and `time.finish` has no `complete`/`needsDecision` with no
  `finishBehavior` setting or finish sheet. Audit:
  `docs/issue-audit-2026-12-09.md`.

## 2026-12-09 v4 device certification

- **Every v4 surface passed on the physical MAR-LX3A.** The new
  `integration_test/v4_device_test.dart` runs eight real widget flows on the
  phone's engine (journal capture/editor/navigation/insights, due-date
  add/clear/count, priority order, tracked-session edit/delete, all-day rail,
  completed entries in Week and Day, backup round-trip) and passes 8/8. The
  seeded live app covered the real sqlite file at schema v20, the 70-tool MCP
  endpoint (`journal.*`, `time.*`, `plan.*`, `spaceId`, title/notes) and LAN
  presence/rebind against the Fedora peer. Report:
  `docs/device-run-2026-12-09.md`; captures under `build/device-tests/v4`.
- **Harness corrections.** The suite now overrides
  `notificationServiceProvider` (an uninitialised service no-ops scheduling and
  stubs permissions), taps the `IconButton` enclosing a field's clear tooltip
  instead of the zero-size tooltip surrogate, and scrolls sheet targets into the
  clipped viewport with the title field unfocused. Without these the due-date
  flow failed after the row had already been written.
- **Validation.** 668 app tests and 127 core tests pass; analyzer and formatter
  clean on the new file. The EMUI `flutter test` launch flake (`log reader
  stopped unexpectedly`) reproduced twice in five launches and is documented in
  the report.
- **Still pending for the release:** the 4.0.0 version bump, CHANGELOG section
  and `v4` tag; the true Wi-Fi A → B SSID switch remains the router-level check.

## 2026-12-09 Time tracking corrections (schema v20)

- **Runaway sessions are correctable.** `time.start`, `time.stop` and
  `time.finish` accept an explicit ISO-8601 `at`. A finish with `at` before the
  running session's start or beyond two minutes in the future is rejected, and a
  session older than 24 hours cannot be closed without an explicit end. The
  silent 17-hour timer incident that motivated the report can now be corrected
  with `time.finish(entryId, at: <start + 30 minutes>)`.
- **Session CRUD.** Three new MCP tools: `time.session.add` records work done
  while the timer was off, `time.session.update` corrects start, end or note, and
  `time.session.delete` removes a session and its minutes. The entry and the
  occurrence key stay immutable on update. The surface is now 70 tools (31 read,
  39 gated writes).
- **Visible corrections.** Schema v20 adds nullable `time_entry_records.edited_at`.
  Explicit starts/stops and every session update set it; live clock events leave
  it null so stats can separate measured from corrected time. The field is synced
  in its own `edit` merge group, exported in backup schema 20, and a v19→v20
  migration test covers a real session row. The entry card's tracked chip opens a
  session list with edit and delete actions.
- **MCP schema truth.** `plan.update` now advertises `spaceId`, which its handler
  already accepted, so an entry can move between spaces without delete + create.
- **Validation.** `flutter analyze --no-fatal-infos` clean; app and core tests
  pass, including new MCP time-correction, backup round-trip, migration and widget
  tests.

## 2026-12-08 Journal, schema v19 and protocol 5

- **Journal.** A new first-class tab for dated memories. Quick capture saves a
  one-line memory for today with Enter or the arrow; the editor adds a longer
  note, place, space, tags, amount and currency. The timeline navigates months,
  filters by space and tag, shows “on this day” from earlier years and can open a
  random memory. Insights compute entry/active-day counts, top tags, amount
  totals and averages by currency, and weekday/month histograms. Global search
  now includes journal titles, bodies, places and tag names.
- **Schema and sync.** Schema v18 adds `journal_entry_records` and
  `journal_entry_tag_records` with a v17→v18 migration (and a real v1→v19
  migration test). Both are sync entities (`journalEntry`, `journalEntryTag`) with
  field groups for content, classification, date and amount. Schema v19 adds the
  optional entry due date on top. Protocol moves to 5; a mixed-version mesh
  cannot apply journal pages, so both devices must be updated before journal
  sync. Backup schema is 19 and round-trips both journal tables.
- **Entry due dates.** Schema v19 adds `entry_records.due_date_key`, kept
  independent of the planned `date_key`. The editor exposes an optional Due
  date field with a clear action; all-day items no longer imply urgency. A
  due-today or overdue card gets a danger rail, a flag badge and a raised
  effective priority; the Today progress card counts due items, and a future
  due date reads `Due tomorrow` or `Due <date>`. Recurring series keep the due
  date as an offset from each occurrence. Backup 19, CSV and MCP carry the new
  field, and the v18→v19 migration preserves existing rows with no due date.
- **MCP.** Eight new tools: `journal.list`, `journal.get`,
  `journal.on_this_day`, `journal.random`, `journal.stats`, `journal.create`,
  `journal.update` and `journal.delete`. The endpoint now exposes 67 tools (31
  read, 36 gated writes).
- **Validation.** `flutter analyze --no-fatal-infos` clean; 660 app tests and
  127 core tests pass; `flutter build linux --debug` and
  `flutter build apk --debug` pass.

**Deviation:** neither GymMane nor Streak has a journal or memory log. The
feature is a documented new domain and follows the existing date-only, tagged
row conventions and the shared UI kit instead of reusing the calendar entry
model.

## 2026-12-07 LAN presence, reconnect and physical device pass

- **Online status.** Every paired card now carries an Online / Offline / Not
  detected pill plus a connection-details sheet. A lightweight presence probe
  (`GET /sundial/v1/info` over pinned TLS) runs every 20 seconds unless a pull
  just proved the peer reachable; a failed probe or 60 seconds without contact
  flips the pill to Offline. A successful probe after an offline period pulls
  immediately, so changes queued during a network drop arrive without a manual
  refresh. The local device card shows its bound LAN address and port,
  “Waiting for a LAN address” while only loopback is bound, “Reconnecting after
  a network change”, or Offline when sync is off.
- **Reliable rediscovery.** Discovery now reports lost and updated services,
  removes lost peers from the nearby list, ignores port-less answers that
  cannot be dialled, and bypasses the 20-second pull throttle when a resolved
  host or port differs from the stored one. While a recently reachable peer is
  offline, the mDNS browser is re-queried at most once a minute; the watchdog
  stops after ten minutes without contact. The interface check went from 30 to
  15 seconds, and a rebind probes every peer at once after restarting discovery.
- **Found in the pass, fixed.**
  - Source replacement failed on real data because a soft-deleted entry can
    leave live reminders behind; the parent arrived as a tombstone, so the
    reminder insert hit a foreign key and aborted the transaction. A child row
    whose parent is missing is now skipped as an orphan instead of failing the
    page. Native databases run in a background isolate, so the block also
    unwraps Drift's isolate error.
  - A successful pull kept the stale “Different plan” source choice because
    the success path preserved `needsSource`. It now clears on a matching pull.
- **Files.** `lib/features/sync/sync_service.dart`, `peer_discovery.dart`,
  `lan_client.dart`, `sync_store.dart`, `pages/devices_page.dart`, the new
  `widgets/sync_presence_pill.dart` and
  `widgets/connection_details_sheet.dart`; ARB strings in both locales;
  `tool/device_peer` gained discovery, bind-address, env identity and
  replacement steps for future runs.
- **Automated gate.** Analyzer clean; format check clean; 639 app tests and 124
  core tests; Linux debug and Android debug builds pass. New coverage: presence
  online/offline/recovery, a peer moving to a discovered address with catch-up
  sync, discovery lost, the mDNS watchdog, the source-choice clear and the
  orphan-reminder replacement.
- **Real-device pass (HUAWEI MAR-LX3A, Android 10 + Fedora host).** The phone
  and host were both on `172.16.20.0/24`. The phone's Nearby list resolved
  `FedoraPeer` at `172.16.20.53:46000`; the phone initiated pairing and the
  headless peer approved it. Both plans then matched through a source
  replacement and the card showed Online, a fresh last-seen and last-synced
  time, and the queued peer entries. With Wi-Fi disabled, the local card showed
  “Waiting for a LAN address” and the peer pill flipped to Offline within 30
  seconds. The peer created “Created while the phone was offline”; after Wi-Fi
  returned, the local card returned to Online, the peer pill returned to
  Online, and the queued entry appeared on Today without tapping Refresh. The
  connection-details sheet showed the address, last contact, last check, last
  sync, error state and discovery availability. Captures:
  `build/device-tests/43-online-local.png` through `51-today-recovered.png`.
  A true Wi-Fi A → B SSID switch remains for the user's router-level pass; the
  off/on transition exercised the same rebind path with a real socket move.

## 2026-12-07 Plan day all-day rail (supersedes the drum)

- **Shape.** The Plan day's all-day surface is now one horizontal row of the
  quiet chips, not the vertical 3D card drum. On the MAR-LX3A the stage height
  drops from 111 dp to about 32 dp, so the hour lane gets the height back. Long
  titles stay on one line and ellipsize at 78% of the row; the full title
  remains in the editor and in the accessibility label.
- **Motion.** Chips enter with a 280 ms staggered fade/slide on the first build
  and on a day change. A drag or fling uses the platform's momentum, then eases
  onto the nearest chip edge; a wheel keeps its free position. The leading fade
  appears only while the edge is cutting through a chip, and the trailing fade
  tracks the remaining scroll. Reduced motion skips the entrance and jumps the
  settle. A vertical wheel scrolls the row on desktop; Shift+wheel keeps the
  platform's axis flip.
- **State.** Open items stay first; completed items stay last with a 13 dp check
  and a struck-through title. Every chip stays tappable and opens the editor.
  Today and Calendar keep the old wrapped chips through the shared
  `AllDayChip`. Widget and measurement keys use the entry id plus the
  completion anchor, so two occurrences of one multi-day span on a day cannot
  collide.
- **Files.** `lib/features/calendar/widgets/all_day_rail.dart` and
  `all_day_chip.dart`, wired from `day_timeline.dart`; `all_day_wheel.dart` is
  gone. `test/day_timeline_test.dart` covers the row height, the chip set, the
  edge fade, a fling and a boundary settle; `test/plan_page_test.dart` covers
  the real Plan page ordering, completion and open flow. The wheel entries
  below are historical.
- **Device check (MAR-LX3A, Android 10, Aero dark).** The rail renders as one
  32 dp row. The first view shows a whole leading chip, the next chip peeking
  under the right fade, and about five hours of the evening in the lane; the
  wheel showed 3.9 h. A fling settles on a chip edge (a whole chip at the
  leading edge, or the last chip at the end), a short slow drag returns to the
  nearest edge, and tapping the leading chip opens the right entry. Completing
  the Agente task from Today sank its chip to the end; the done chips keep the
  check and the struck-through title. Dec 8 (no all-day items) gives the lane
  the full panel, and returning to Dec 7 resets the rail to the leading edge.
  Captures: `build/device-tests/44-plan-day-rail.png`,
  `49-rail-settled-after-fling.png`, `51-rail-chip-opens.png`,
  `57-plan-after-complete.png`, `58-rail-end-done.png`,
  `59-next-day-empty.png`, `60-return-day-reset.png`.
- **Validation.** Analyze clean and the touched files format clean; 637 app
  tests and 124 core tests pass; Linux debug and Android debug builds pass.

## 2026-12-06 LAN rebind after a network switch

- **Fixed.** The LAN server bound one private IPv4 at startup and kept that
  socket and its mDNS TXT `ip4` after the device moved networks, so paired
  devices dialled an address that no longer existed. `LanServer` now reports a
  stale binding when the bound private address disappears, or when loopback is
  bound while a LAN address is available again.
- **Recovery.** `SyncService` checks the binding on app resume (`start`), on
  every manual/periodic refresh, and on a 30-second interface check. A rebind
  reuses the previous port where possible, restarts mDNS advertisement and
  clears the peer pull throttle so the rediscovered address is used at once.
  Pairing state survives; only the transport restarts. A failed rebind keeps
  the service enabled and retries on the next check. Loopback is no longer
  advertised as TXT `ip4`.
- **Validation.** `test/lan_rebind_test.dart` covers the address transition
  matrix and `test/sync_service_test.dart` covers rebinding through refresh and
  resume, port reuse, discovery restart and the no-churn case. Analyzer clean;
  38 focused LAN/sync tests pass, plus the full 621-test app suite and both
  debug builds.
- **Real-device pass (HUAWEI MAR-LX3A, Android 10).** With online on and the
  app in the foreground, disabling Wi-Fi removed the only private IPv4. The
  same process (PID 2232) moved its listener from `192.168.0.101:45071` to
  `127.0.0.1:45071` within one 30-second check, and mDNS re-registered with no
  `ip4` attribute. Re-enabling Wi-Fi moved the listener back to
  `192.168.0.101:45071`, re-advertised `ip4=192.168.0.101`, and
  `GET /sundial/v1/info` returned 200 without a restart. A cold start with
  online already on also bound the same port and answered `/info` within 25
  seconds. The online switch was returned to off. No paired peer was involved,
  so two-device sync across a network switch remains on the device checklist.

## 2026-12-07 Plan day wheel: reference drum proportions

- **Geometry.** The card wheel now follows the reference drum: 22° of fold per
  card, a 1.18× card-height pitch (about 9 dp of daylight), a 2.6-pitch stage
  and a 20%/80% edge fade. The focus sits on a subtle raised band; cards fall
  off at 0.26 opacity per step. Cards are 36–40 dp tall (36.1 dp at the 306 dp
  phone width), so the focused card and both neighbours stay visible.
- **Compact card.** The kicker and the time/repeat/counter share one top row and
  the 10 sp title gets the lower two lines; completed cards put a 9 dp check in
  that row and strike the title. This keeps the title and meta inside the short
  card without a third row.
- **Space.** The plan-header gap (10 → 6), panel padding (10/8 → 8/6), wheel
  gaps (8/10 → 4/6) and week-strip height (46 → 42) were trimmed alongside the
  shorter stage. On the MAR-LX3A the hour-lane viewport is 213 dp (~3.9 hours at
  54 dp/hour), up from 130 dp (~2.4 hours) in the first reference pass and close
  to the old 220 dp (~4 hours). Keep `_visiblePitches` at 2.6 or higher; below
  that the neighbour's second title line clips.
- **Files.** `lib/features/calendar/widgets/all_day_wheel.dart`; device captures
  `build/device-tests/36-compact-first.png`,
  `37-compact-middle.png` and `38-compact-done.png`.
- **Device check (MAR-LX3A).** The first view shows the neighbour below and a
  four-hour lane (1–4 AM); a swipe rolled 01/07 → 02/07 with the previous,
  focused and next cards visible, and the done card at 07/07 keeps the check and
  strike-through.

## 2026-12-06 Plan day all-day wheel (supersedes the strip cap)

- **Replaced.** The capped, scrollable all-day strip reviewed after the first
  device pass was a hard cut. The Plan day now uses a fixed-height 3D card
  wheel: a sine-projected drum with perspective, rotation, edge fade, spring
  snap and a live counter. The focused card shows the full task; adjacent
  cards are clean tinted edges. Drag, flick, trackpad scroll or tap a side
  card to move it; tap the focused card to open it.
- **State.** Open cards stay first, completed cards stay last with a corner
  check, a muted title and a strike-through. The wheel preserves the selected
  card when a completion moves it, resets when the day changes, and honours
  reduced motion. The non-fill Today/Calendar chip wrap is unchanged.
- **Files.** `lib/features/calendar/widgets/all_day_wheel.dart`, wired from
  `day_timeline.dart`; `PlanPage` supplies the open callback. The cap
  assertions in `test/day_timeline_test.dart` were replaced with wheel
  assertions.
- **Device check (MAR-LX3A).** The full-width compact wheel uses a 64 dp card
  and an 84 dp stage, leaving about four hours of timeline visible (8–11 PM at
  the test time). A real swipe rolled the counter from 01/10 to 02/10 with the
  previous and next cards visible, and tapping the focused card opened its
  editor. The counter lives in the focused card, so there is no separate header
  eating height.

## 2026-12-06 Physical device pass

- **Scope.** A debug build of the current tree ran on the HUAWEI MAR-LX3A
  (Android 10) with an isolated seeded plan, plus the Linux debug bundle under
  Xwayland. The old `io.github.sundial` v0.9.0 install and its data were not
  touched. See `docs/device-run-2026-12-06.md` for the matrix and evidence.
- **UI fixes.** Verified the Today priority merge, the completed sink and its
  persistence, the Plan-day all-day surface (the wheel replaced the interim
  cap after the pass), the completed rows in Week/Day, and the Week reveal and
  manual-scroll guard.
- **v3 fixes.** MCP `initialize` and `tools/list` return
  `application/json; charset=utf-8` over an adb-forwarded loopback endpoint;
  create/get/delete with title and notes works on the device repository. The
  Linux close guard exited cleanly three times after a real `WM_DELETE_WINDOW`.
- **Found and fixed.** The first Week reveal could run before the week stream
  arrived, leaving the agenda on Thursday. The agenda now re-aligns on data
  changes and reserves end padding for the last card.
- **Gate.** Analyzer clean; 616 app and 124 core tests; Linux and Android debug
  builds pass.

## 2026-12-06 Plan day all-day strip cap

- **Fixed.** The phone Day view rendered every all-day task in an unbounded
  `Wrap` above the hour lane, so a handful of long tasks squeezed the timeline
  into a sliver. Fill mode now keeps the strip in a capped, scrollable lane
  (`DayTimeline._allDayStripMaxHeight`); every item stays reachable and the
  timeline keeps the rest of the panel.
- **Completed state.** All-day items sort open first, and a completed item now
  carries a check, a muted title and a strike-through, matching the Today list
  and the reference day timeline. Task cards and the all-day strip now agree
  on what is done.
- **Validation.** New `test/day_timeline_test.dart` covers the capped strip and
  the completed ordering. `test/plan_page_test.dart` reproduces the busy day on
  a 360x800 phone, completes a recurring bill with
  `setOccurrenceCompleted`, and checks that it moves last and renders done.
  `flutter analyze --no-fatal-infos` is clean; `flutter test` passes 616 tests,
  including the week-agenda regression added by the device pass.

## 2026-12-05 Linux sound player fallback

- **Fixed.** Linux playback called only `aplay`, which the Flatpak Freedesktop
  runtime does not ship, so the FlatPark review found sounds silently disabled
  in the sandbox. `SoundController` now tries `aplay` (ALSA) and falls back to
  `paplay` (PulseAudio/PipeWire), remembers the first player that works and
  disables Linux audio only after every candidate fails. The process runner is
  injectable for tests.
- **Also fixed.** `_cachedAssetPath`'s `whenComplete` callback returned the
  removed pending future, so the first materialization future never completed.
  Preload masked it in production; the new Linux test exposed it.
- **Validation.** `flutter test test/sound_service_test.dart` covers aplay
  preference, the paplay fallback, player caching and the all-failed path.
  `flutter analyze --no-fatal-infos` is clean and the full suite passes.

## 2026-12-05 Today priority ordering

- **Fixed.** Today's list merged dated occurrences (ordered by time) ahead of
  undated and overdue entries (ordered by priority), so a Medium dated card
  could sit above a High undated one. Each space's merged cards are now bucketed
  by effective priority, preserving the existing order within a priority.
- **Validation.** `flutter analyze --no-fatal-infos` is clean and `flutter test`
  passes 608 tests, including a new ordering regression test in
  `test/today_layout_test.dart`.

## 2026-12-05 Phone week view reveals today

- **Behavior.** Selecting Week on a phone now scrolls the agenda to the card
  for today instead of leaving the view at Monday. Returning from Month shows
  today again, a week that does not contain today starts at its first day, and
  reduced-motion settings skip the scroll animation.
- **Implementation.** `WeekAgenda` now owns its scroll view and a controller,
  measures each day via a `GlobalKey` and calls `Scrollable.ensureVisible` from
  a post-frame callback. `PlanPage` passes whether the week is the visible
  surface so a week kept mounted behind the month panel reveals today again.
- **Device-found fix.** The first reveal could run before the week's entry
  stream arrived; the earlier day cards then grew and today ended up below the
  fold. The agenda now re-runs the reveal when the entry or shift count changes,
  ignores data updates after a manual scroll, and reserves a viewport of end
  padding so the last card can reach the top. Covered by
  `the week agenda re-aligns after the week entries arrive`.
- **Validation.** `flutter analyze --no-fatal-infos` is clean; `flutter test`
  passes 607 tests and `(cd packages/sundial_core && dart test)` passes 124.
  The new layout assertions fail (872 vs a 699.5 viewport bottom) when the
  reveal is disabled.

## 2026-12-05 Screenshot set cleanup

- **Removed.** Six duplicate or unreferenced captures: the two About shots,
  `v2-aero-settings-desktop.png` (same Appearance rows as the mobile capture),
  `v2-aero-dark-context-menu-mobile.png` (same menu as the Aero capture), and
  the two header-frost shots (the nav-frost pair already shows the seam).
- **Result.** `docs/screenshots/` drops from 22 files and 8.8 MB to 16 files
  and 5.7 MB. Every remaining file is referenced by `README.md`, the Aero style
  guide or the docs, and every reference resolves.
- **Harness and docs.** `tool/screenshots/screenshot_test.dart` no longer emits
  the removed names, and `docs/aero-2.md`, `docs/full-docs.md` and this log
  list only the remaining set. `flutter analyze --no-fatal-infos` is clean.

## 2026-12-05 Sundial 3 release

- **Version.** `3.0.0+13`, public tag `v3`; `lib/app_version.dart` displays 3.
- **Contents.** The Linux close guard and the MCP `application/json` fix. No
  schema, backup or planner data changes; existing backups remain compatible.
  Android behavior is otherwise unchanged.
- **Docs.** `CHANGELOG.md`, `README.md`, the release and distribution docs, the
  device-checklist build line and the Flatpak manifest pin are updated. The
  manifest now points at `v3`. FlatPark is re-pinned in
  flatpark/flatpark#1845 and migrated to appimage-tools v3.
- **Validation.** 604 app tests, 124 core tests, `flutter analyze --fatal-infos`,
  the format check, and the Linux and Android debug builds. The tagged workflow
  builds the signed APKs and the AppImage.

## 2026-12-05 Linux close crash fix

- **Symptom.** Closing the installed Flatpak crashed with SIGSEGV nearly every
  time. `coredumpctl` had two 12–16 MB cores from the stable Flatpak and an
  earlier debug bundle; all were killed while the app was shutting down.
- **Root cause.** Flutter 3.50.1's Linux embedder returns from `main()` while
  the raster thread can still be inside Mesa's GL driver. The core dumps show
  the main thread in `exit()` → `__run_exit_handlers` → libgallium's
  `util_queue_kill_threads`, while the crashing thread is still in
  `libgallium`. The race is more likely while an animation is producing frames.
  It is a Mesa teardown race rather than an Impeller render pass, so switching
  renderers is not a fix. It is tracked upstream as flutter/flutter#132404 and
  flutter/flutter#189379.
- **Fix.** `lib/app/exit_guard.dart` wraps the navigator. On a Linux
  `onExitRequested`, it stops every ticker with `TickerMode`, waits for
  `SchedulerBinding.endOfFrame`, then waits until `FrameTiming` reports the last
  produced frame as rasterized. The wait is bounded to 1.1 s, matching the
  mitigation measured in the upstream report (5/200 → 0/200 crashes). Other
  platforms pass straight through. An idle app exits immediately; a close with
  the Aero animation running takes up to about one second.
- **Tests.** `test/exit_guard_test.dart` covers the wait, the idle fast path and
  the non-Linux pass-through. The full suite is 604 app tests and 124 core
  tests; `flutter analyze` and format are clean.
- **Verification.** Rebuilt and installed the Flatpak master from this tree;
  three consecutive `LD_PRELOAD` closes after 65 s each exited 0, and
  `coredumpctl` recorded no new core after the rebuild (the earlier 65 s run
  crashed with 139). A local instrumented release run confirmed the guard waited
  926 ms and the last frame number matched the rasterized number. Sundial 3
  ships this fix; FlatPark must be re-pinned to the v3 AppImage.
- **Remaining.** The upstream bug is open. The guard confirms the raster thread
  finished, not that the GPU fence completed, and it cannot stop frames the
  embedder itself triggers during window teardown. Above the guard, the clock
  timer can still invalidate a provider while the exit is waiting; the bounded
  budget covers it.

## 2026-12-05 Sundial 2 Linux notification fix

- **Root cause.** `flutter_local_notifications` does not implement
  `getNotificationAppLaunchDetails()` or `zonedSchedule()` on Linux. The first
  threw during initialization and left the service unready; the second has no
  scheduler at all.
- **Fix.** Linux skips launch details, uses in-app timers with the implemented
  `show()` path, and cancels timers on cancel/reschedule. Reminders fire while
  the app is running; the queue rebuilds on start, resume and plan changes.
- **Tests.** 600 app tests and 124 core tests; `flutter analyze` and format are
  clean. New regression tests cover Linux initialization and timer scheduling,
  including a snooze surviving a queue rebuild.
- **Verification.** A real D-Bus smoke test captured
  `org.freedesktop.Notifications.Notify`; the Linux release bundle builds.
  Local AppImage packaging needs `zsyncmake`; CI installs it.
- **Release.** `pubspec.yaml` is `2.0.0+11` and the tag is `v2`. FlatPark will
  be re-pinned to the v2 AppImage after the release assets are published.

## 2026-12-03 Launcher icon replacement

- **New artwork.** The launcher icon is now the Penpot **01F Azure Noon** and
  **03F Midnight Meridian** pair. The shared sundial geometry remains; Azure
  Noon is the bright daytime treatment and Midnight Meridian is the navy night
  treatment with a moon, stars and orbit rings.
- **Adaptive layers.** Penpot now carries a foreground and a full-bleed
  background board for each style. The foreground is scaled to 0.70 of the
  108 dp adaptive canvas; Android 13 monochrome is a simplified dial/fin/sun
  glyph generated by `tool/generate_icons.py`.
- **Code and resources.** `AppIconStyle` uses `azureNoon`/`midnightMeridian`
  with legacy `classic`/`aero` migration. Android aliases are
  `.AzureNoonIcon`/`.MidnightMeridianIcon`, Linux icons are
  `app.sundial.Sundial.png` and `app.sundial.Sundial.midnight.png`, and the
  in-app shell logo follows the selected launcher icon.
- **Verification.** The full app suite (595) and core suite (124) pass on
  Flutter 3.50.1; analyzer is clean and both debug builds succeed. The branding
  README, release docs and device checklist are updated. Real-device launcher
  refresh and themed-icon checks remain.
- **Distribution.** Signed split release APKs (production fingerprint
  `6de64e…b24144`, version `1`, codes 1010/2010/4010) and
  `Sundial-1-x86_64.AppImage` were built locally from `1.0.0+10` and staged in
  `build/release` with `SHA256SUMS`. No tag or push was performed; that remains
  the user's release step.

## 2026-11-29 Flutter 3.50.1 toolchain upgrade

- **SDK.** Flutter 3.50.1 / Dart 3.14.0 replaced 3.38.7 / 3.10.7. CI
  (`build.yml`, `release.yml`) and the Flatpak Flutter tag pin 3.50.1.
- **Android.** Gradle 9.5.0, AGP 9.3.1 and Kotlin 2.4.20. The app no longer
  applies `kotlin-android`; it uses the `kotlin.compilerOptions` DSL. The
  temporary `android.builtInKotlin=false` and `android.newDsl=false` bridges
  remain until `bonsoir_android`, `file_picker` and `home_widget` support
  built-in Kotlin.
- **Framework fixes.** Flutter 3.44's `ListTile`-inside-a-colored-box assertion
  required a transparent `Material` in `AppSheet` and around the shift
  checklist tiles. No schema, backup or data migration was needed.
- **Design packages.** Flutter 3.50 moved the Material/Cupertino widgets into
  `material_ui`/`cupertino_ui`. Added both as direct dependencies and migrated
  every affected import (139 files). `l10n.yaml` carries a temporary
  `header:` ignore for generated localizations until the deprecated `MaterialApp`
  APIs they reference are regenerated upstream (flutter issue #191072).
- **Validation.** `flutter analyze --fatal-infos` is clean, with the five Drift
  `TableMigration` uses scoped to `experimental_member_use`. 595 app tests and
  124 core tests pass. Linux debug and Android debug builds pass. Both
  workflows and the Zed `deps: pub get` task now resolve `packages/sundial_core`
  separately, which the fresh-checkout analyzer needs. A real-device
  notification/widget/sync pass remains.
- **Formatting.** Dart 3.14 reformatted 31 files; the format gate is clean.

## 2026-11-29 MCP production hardening

- **Transport.** Rebuilt the endpoint against MCP 2025-06-18: strict
  `initialize` → `notifications/initialized`, session and version headers,
  Origin/Host checks, JSON-RPC envelope validation, DELETE semantics, JSON
  responses, one-hour/64-session cap, 1 MiB body limit, 120-request token bucket,
  eight concurrent requests and a 30-second read timeout.
- **Lifecycle.** Start/stop/token rotation are serialized; stop waits for
  in-flight writes; writes recheck the token and generation; toggling writes
  invalidates sessions; double stop is idempotent.
- **Integrity.** Added atomic entry/tag/reminder/status writes through
  `PlannerRepository.saveEntryChanges`. Recurring completion now validates real
  occurrences, keeps the anchor fixed, supports occurrence overrides and skip
  dates, and never commits a partial title when a status transition fails.
- **Defaults and side effects.** MCP creation uses the planning timezone and
  default reminders. Every write rebuilds reminders and the Android widget.
- **Tools.** Expanded to 59 tools (26 read, 33 gated writes) across planner/time,
  Home/maintenance, contexts/projects/tags/habits, shifts/checklists, sleep,
  stats and read-only CSV/ICS export. Lists are paginated; results include
  `structuredContent`; writes accept `idempotencyKey`; errors and local paths are
  sanitized.
- **UI.** The MCP page reports the actual bound port and server error, renders
  the live tool catalog, reverts a busy port and disables the endpoint if token
  rotation cannot rebind.
- **Docs.** Updated `docs/full-docs.md`, `docs/completion-plan.md`,
  `docs/reference-map.md`, `docs/compliance-audit.md`, `AGENTS.md` and the
  device checklist to the 59-tool surface and new handshake.
- **Gate.** Format clean across 299 files; analyzer clean; 588 app tests and 124
  core tests pass; Linux debug and Android debug builds pass.
- **Not run.** The new protocol and expanded tool surface still need a
  real-device/official-client smoke pass. Backup import, delete-all, pairing and
  device settings remain deliberately manual.

## 2026-11-29 Distribution hardening: P1 and P2

- **Bounded lists.** `SundialPagedList` caps a card at its first page and
  reveals the rest on request. Search, both shopping groups, maintenance and
  inventory variants use it, so a 500-row result cannot build 500 widgets up
  front. Search still reaches every match; it just builds one page at a time.
- **Settings split.** The 505-line `SettingsDetailPage.build` is now 37 lines
  with five section methods. The widget tree is unchanged.
- **MCP schema.** The four copies of the pagination schema became one
  `mcpPaginationProperties` constant.
- **Stricter gate.** `strict-casts`, `strict-inference`, `strict-raw-types` and
  `unawaited_futures` are enabled and clean. CI and the release workflow use
  `flutter analyze --fatal-infos`; CI publishes `coverage/lcov.info`.
- **Dependency plan.** `docs/dependency-refresh.md` orders the Drift, sqlite3,
  file_picker, bonsoir and notification upgrades and explains why R8 waits for
  a release APK and the notification device pass. The Riverpod minor landed
  with the Flutter 3.50.1 upgrade (3.5.0); `intl` also moved to 0.20.3.
- **Deferred.** The 378-line entry-editor `build` still needs the same section
  split. The dead `CalendarPage`/`MonthGrid`/`WeekStrip`/`DayDetail` subtree is
  test-only and is the next cleanup; it was not removed in this change because
  its nine widget tests cover those widgets and need a PlanPage equivalent
  first.

## 2026-11-29 Calendar query pruning and indexes (schema v17)

- **Query.** `watchEntriesBetween`/`loadEntriesBetween` now keep only rows that
  can contribute an occurrence to the visible window: recurring series anchored
  at or before the two-day padded end, one-offs overlapping the padded window,
  and any row with a modified occurrence (an override can move an occurrence
  before the anchor). Null-dated rows stay in the set for the open-task view.
- **Indexes.** Schema v17 adds eight secondary indexes for the calendar, import
  dedupe, tracking, reminders, purchase history, maintenance history and shift
  checklists. v17 is index-only: no row shape, merge group or backup payload
  changes, so backups stay at schema 16.
- **Providers.** Range-, date- and row-keyed families are auto-disposed. A
  keep-alive family retained one Drift subscription and one expanded list per
  visited month, and every write refreshed all of them.
- **Measured.** A 5,000-entry, 10,000-completion database serves a one-week view
  in ~20 ms (previously ~330 ms after warm-up and 8.8 s on the first call); the
  query plan uses `entry_live_date`.
- **Cleanup.** Removed the unused `lib/screens/week_screen.dart` and the empty
  `lib/ui/` directory.
- **Tests.** 593 app tests and 124 core tests, including a real v16 → v17 index
  migration and calendar-window edge cases (moved occurrence, viewer-timezone
  shift, overnight tail and multi-day overlap).

## 2026-11-28 Signed release candidate and workflow corrections

- **Signed build.** With a local `android/key.properties` (mode 600),
  `flutter build apk --release --split-per-abi --build-name=1 --build-number=10`
  produced all three split APKs.
- **Verification.** `apksigner` reports the v2 scheme true and certificate
  SHA-256 `6de64eec…` (`CN=Sundial`) on every APK. `aapt2` reports
  `app.sundial.Sundial`, versionName `1` and versionCodes `1010`, `2010` and
  `4010`.
- **Fingerprint correction.** The recorded fingerprint and checksum started
  with `D6` instead of `6D`. `keytool` on the production keystore confirms
  `6D:E6:4E:EC…`; the release workflow and `docs/release.md` now carry the
  corrected value, guarded by a test.
- **Release-workflow fixes.** The APK check expected the bare build number, but
  Flutter offsets split-APK version codes per ABI (+1000/+2000/+4000). It also
  grepped `Signer #1 certificate …`, while `apksigner` prints
  `V2 Signer: certificate …`. Both checks now match the real output and require
  a v2 or v3 signature.
- **Gradle signing.** `key.properties` may quote values and may use `~/` in
  `storeFile`; the loader strips quotes and expands the home prefix.
- **Not run.** No Android device was attached, so the signed APK is not
  installed and the device smoke test remains open.

## 2026-11-28 Linux Flatpak packaging and sandbox pass

- **Manifest.** `linux/flatpak/app.sundial.Sundial.yml` targets the Freedesktop
  26.08 runtime/SDK with the llvm22 extension, the permanent app id, `command:
  sundial` and the existing desktop/AppStream metadata. `build-local.sh` swaps
  the release-tag source for the current working tree, skips `.git`, `build`,
  `.dart_tool` and `doc-personal`, and keeps state under
  `~/.cache/sundial/flatpak`.
- **Permissions.** IPC, Wayland/X11, DRI, network (local replica sync and
  loopback MCP), desktop notifications and the system Avahi bus. No home or host
  filesystem access; import/export use the XDG desktop portal.
- **Metadata.** The AppStream file gained a reverse-DNS developer id, the
  `sundial` binary provides entry, an OARS content rating and the Sundial 1
  release. `desktop-file-validate` and `appstreamcli validate` pass.
- **Launcher icon.** `AppIconService` detects `FLATPAK_ID` and hides the launcher
  override inside the sandbox, where the private `XDG_DATA_HOME` is invisible to
  the host shell. Azure Noon is the Flatpak icon. Covered by tests.
- **Result.** `flatpak-builder` built and installed `app.sundial.Sundial`; the app
  launched, stayed up, created
  `~/.var/app/app.sundial.Sundial/data/app.sundial.Sundial/sundial.sqlite` and
  seeded Personal, Work and Home. `flatpak info --show-permissions` shows the
  intended limited set.
- **Gate.** Analyzer clean; 496 app tests (8 new) and 115 core tests pass; format
  check clean; Linux debug and Android debug builds pass. Flatpak metadata
  validates.
- **Not run.** Flathub does not yet get a submission: the build still passes
  `--share=network` so Flutter can fetch its Dart SDK and engine artifacts, and
  Flathub builds offline. Those artifacts and the pub cache need vendoring as
  pinned sources. Portal import/export, notifications, LAN sync and MCP were not
  manually exercised inside the sandbox yet; the permissions are present.

## 2026-11-28 Release versioning, signing safeguards and Linux AppImage

- **Versioning.** Public stable releases use integer tags (`v1`, `v2`); decimal
  versions are internal/nightly only. `pubspec.yaml` is the source of truth and
  `tool/release_version.dart` generates the About version. The release candidate
  baseline is `1.0.0+10`, displayed as Sundial 1.
- **Android workflow.** The release job is tag-only, uses the `release`
  environment, requires all four signing secrets, checks the production
  certificate fingerprint, and verifies every APK's package, version and
  signature before publication. Generated-file and format gates run first.
- **Linux AppImage.** `linux/package.sh` wraps the Flutter release bundle with
  pinned, checksum-verified AppImage tools, validates desktop/AppStream metadata,
  and produces `Sundial-1-x86_64.AppImage`. CI also installs `zsync` and attaches
  the delta-update sidecar. No public tarball is produced.
- **Metadata and attribution.** Added AppStream metadata and the Streak packaging
  attribution to `CREDITS.md` and the English/Spanish About screen.
- **Gate.** Analyzer clean; 488 app tests and 115 core tests pass; format check
  covers 277 files with no changes; Linux and Android debug builds pass. The
  clean Linux release build uses the 33 MB release engine and produces a 20 MB
  AppImage. The packaged app launched and created its database under an isolated
  `XDG_DATA_HOME`.
- **Not run.** No tag was pushed, no release was published, and the production-
  signed CI path has not executed yet. The local AppImage has no zsync sidecar
  because `zsyncmake` is not installed locally; CI installs it.

## 2026-11-27 Application identity migration

- **Identity.** Android `applicationId`/namespace and Kotlin packages, the Linux
  GTK application id, desktop entry, hicolor icon names and Linux window channel
  now use `app.sundial.Sundial`. `lib/app_identity.dart` is the Dart source of
  truth.
- **Assets and metadata.** Renamed both hicolor sets at every size, moved the
  Kotlin sources, renamed the `.desktop` file and updated `tool/generate_icons.py`.
  Historical device-run records keep the identity of the build they tested.
- **Regression coverage.** `test/app_identity_test.dart` checks Android, Linux,
  desktop/icon metadata, the platform channel and the absence of the old id in
  active identity sources. `test/app_icon_test.dart` covers the renamed icon
  write path.
- **Gate.** Analyzer clean; 476 app tests and 115 core tests pass; format check
  covers 270 files with no changes; Linux and Android debug builds pass. APK
  badging/XML inspection confirms the new package, activity aliases and widget
  provider; the Linux bundle contains only the new desktop/icon names.

## 2026-11-26 Pre-distribution sanity pass

- **Code audit.** Reviewed the domain, database, repository, providers, editor,
  calendar, shifts, stats, backup, sync, MCP, imports, settings and home
  features against the shipped behaviour, then fixed every reachable defect
  found with a test: reminder bases and multi-day duplicates, reminder taps on
  recurring entries, completion refresh, recurring list completion, occurrence
  scoping, backup pre-write validation, stale sync peers, LAN port persistence,
  delete-all notifications, purchase history, recurrence JSON, drag duration,
  habit delete, media ids, multi-day stats, tag filtering, ICS import,
  tracked-time refresh, UTC backups and local-date filenames.
- **Device sweep.** Exercised entry create/edit/delete, recurring overrides,
  jobs, projects, homes, habits, tags and the global filter, shifts and
  checklists, inventory, shopping and restock, gadgets, search, stats and CSV
  export, month/week/day calendar modes, ICS/CSV/GymMane/companion imports, ICS
  export, backup export/delete-all/restore, Devices unpair, MCP over a live
  loopback call, theme/style/language/week-start/sound settings, reminder
  delivery plus tap/complete/snooze actions, and a device timezone change and
  restore.
- **Gate.** `flutter analyze` clean; 471 app tests and 115 core tests pass; the
  format check covers 268 files; Linux and Android debug builds pass.
- **Known caveat.** One manual backup export produced a 0-byte file while the
  app reported success. `file_picker`'s Android save path can return success
  without a writable stream; two later exports were correct. Verify the file
  size before relying on an export. Recorded in `docs/device-run-2026-11-26.md`.

## 2026-11-25 Time zone flags

- **Problem.** The searchable zone list named cities and offsets but gave no
  visual anchor, so finding a familiar country meant reading every row.
- **Fix.** `timezone_country_codes.dart` maps the bundled IANA zones to their
  ISO country code (multi-country zones use the primary, most populous country
  from `zone1970.tab`). `timeZoneFlagEmoji` turns that code into a
  regional-indicator flag. The picker shows the flag on every row, including
  the device row, and a globe icon for country-less zones such as `UTC` and
  `Etc/*`.
- **Evidence.** `test/timezone_flags_test.dart` covers the lookup, absent
  flags and ISO code shape; `test/timezone_picker_test.dart` checks the flags
  in the sheet.

## 2026-11-24 Tag icons across the app

- **Problem.** Tags carried an icon, but only the manager and the tag editor
  rendered it. Entry-editor chips, shift-pattern chips and the filter sheet
  showed a bare colour dot, so the icon looked vestigial.
- **Fix.** `TagAvatar` is now the one tag visual: the chosen icon on a plate
  tinted with the tag colour. The manager, editor preview, filter sheet, entry
  editor and shift-pattern editor all use it. Tag `FilterChip`s drop the
  Material checkmark, which would paint over the avatar when selected; the chip
  fill still shows selection.
- **Evidence.** `test/tag_avatar_test.dart` covers the avatar and the manager,
  filter sheet and editor surfaces. `flutter analyze --no-fatal-infos` is clean,
  the app suite (440 tests) and core suite (113 tests) pass. Screenshots:
  `docs/screenshots/v2-tag-filter-mobile.png` and
  `docs/screenshots/v2-entry-editor-tags-mobile.png`.

## 2026-11-24 Unattended device verification

- **Baseline.** Debug `0.9.0+9` installed on the HUAWEI MAR-LX3A (Android 10 /
  API 29). Analyzer clean; 432 app tests and 113 core tests pass; Linux and
  Android builds remain green.
- **Passed on hardware.** Relative reminder delivery at 19:47:00 on the chime
  channel, notification tap into the editor, clean protocol-4
  phone-initiated pairing, source replacement with a pre-replacement backup and
  identity/pairing survival, peer→phone and phone→peer deltas, tombstone
  propagation, and the context/project image add, replace, remove, fallback and
  re-fetch cycle by SHA-256.
- **Findings.** A stale paired peer that moved networks leaves the Devices card
  in `Syncing…`, which disables its refresh and Unpair controls indefinitely;
  the run removed those rows out-of-band. The phone also binds a new LAN port
  on every launch (33147 → 35985 → 39801 → 35209), so a peer without discovery
  keeps the old endpoint and cannot pull the phone. The 2026-11-26 pass fixed
  the stale-peer controls and persisted the server port.
- **Blocked.** Reboot: the 20:35 alarm was queued, but after `adb reboot` the
  launch activity was reported missing and the device left USB; three retries
  over 60 s found no device. The reminder result is unknown.
- **Deferred.** Timezone, Doze, airplane mode, quiet hours, absolute reminder
  observation, snooze/complete, process-death alarm survival, desktop-initiated
  pairing, unpair/re-pair, the three-device mesh and payload-secrecy inspection.
- **Harness.** `tool/device_peer/main.dart` boots the real database, identity,
  LAN server, sync store and media store against `/tmp/device-run/peer-data`,
  executes a JSON step script and prints one JSON line per step. It is a test
  tool and is not shipped.

## 2026-11-24 Launcher icons and in-app icon switch

- **Artwork.** Two original 1024 px sundial boards in Penpot replaced the
  rejected S monogram: Classic in cream, sage and brass, and Aero in sky,
  glass, chrome and gold. The dial has a beveled rim, engraved hour lines, a
  chapter ring, cardinal diamonds, a plinth with rivets, a nodus bead and a cast
  shadow along a real hour line. The approved boards and adaptive layers are in
  `branding/exports/`; the decision record is `branding/README.md`.
- **Android assets.** `tool/generate_icons.py` writes the legacy mipmaps, the
  adaptive background and foreground layers, the Android 13 monochrome layer,
  the v26/v33 XML and the 256 px in-app previews. The foreground is scaled to
  0.78 of the 108 dp canvas so the sun stays inside the circular mask.
- **Switch.** `MainActivity` lost its launcher filter; the then-current
  `.ClassicIcon`/`.AeroIcon` aliases (now
  `.AzureNoonIcon`/`.MidnightMeridianIcon`) target it and exactly one is
  enabled. A `sundial/app_icon` channel toggles them with `DONT_KILL_APP`. The
  device-local `appIconStyle` setting is re-applied in `main()` on every launch
  and stripped from backups.
- **Settings.** Appearance gained an App icon row with the real launcher
  previews, a selected ring and check, an Aero-aware surface and a
  launcher-cache hint. It is available on Android and Linux; Linux explains
  that a logout/login refreshes the desktop icon and confirms the write with a
  snackbar. The settings search index includes the row.
- **Linux.** Both hicolor 16–512 px sets live in `assets/icons/linux/hicolor`
  and install into the bundle's `share/` tree. On selection, `AppIconService`
  copies the chosen set to `$XDG_DATA_HOME/icons/hicolor` (default
  `~/.local/share/icons/hicolor`) under the desktop entry's unchanged
  `io.github.sundial.png` name. It re-applies on launch and only writes files
  that differ. GNOME/KDE may cache the old icon until logout/login; that is the
  documented trade-off. Wayland ignores per-window hints, so the user-local
  icon-theme override is the reliable path.
- **Tests.** `test/app_icon_test.dart` covers parsing, the Android channel, the
  no-op outside Android/Linux, the Linux hicolor write and switch-back, the
  picker callback, both hints, persistence through the appearance page, every
  density/layer/XML, and the two-alias manifest. Backup and settings tests
  cover exclusion and persistence.
- **Verification.** `flutter analyze --no-fatal-infos` is clean; the app suite
  passes (435 tests) and the core suite passes (113 tests); Linux debug and
  Android debug APK builds pass. A real Linux launch with a temporary
  `XDG_DATA_HOME` wrote the eight Classic hicolor files, confirming the startup
  path loads the bundled sets and writes the user override. The
  `v2-aero-appearance-mobile.png` shot was regenerated with the picker. The
  screenshot harness now precaches bundled images so screenshots show real
  artwork.
- **Remaining device checks.** Switch aliases on the physical Android device,
  confirm the launcher refresh and Android 13 monochrome themed icon. On Linux,
  switch Classic ↔ Aero, log out/in, and confirm the dock/app-menu icon. See
  `docs/device-checklist.md` and `branding/README.md`.

## 2026-11-24 Search filter action

- **Placement.** The desktop rail's tag filter is now the trailing action of
  the search field instead of a bare `IconButton` beside it. The bare glyph
  read as a floating control that did not match the round buttons elsewhere.
- **Treatment.** `SundialSearchAction` keeps the action flat inside the field
  frame: a soft disc when idle, the style's selected gradient and an accent
  glyph when filters are active, plus the same count badge as the phone header.
  The phone header's badge now comes from the shared `_FilterBadge` widget.
- **Evidence.** `test/visual_kit_test.dart` checks that the action stays inside
  the field, shows its badge, changes to the selected gradient and reports a
  tap. Screenshot: `docs/screenshots/v2-aero-plan-desktop.png`.

## 2026-11-24 Monthly habit quotas (schema v16)

- **Domain.** `Habit` gained `targetPeriod` (`week` or `month`) and a generic
  `targetCount`; `HabitCompletions` is now a date-to-count map. Monthly
  progress sums the calendar month, monthly streaks count consecutive
  qualifying months, and `targetForRange` scales a target to the visible stats
  range. `LocalDate.addMonths` clamps to the destination month length.
- **Data.** Schema v16 adds `habit_records.target_period` (default `week`) and
  `habit_completion_records.check_in_count` (default 1). The v15 upgrade adds
  both columns before any row mapper reads them, including after the v10 draft
  repair can rename the completion table, then seeds the new sync field group.
  Existing rows keep their weekly target and one check-in per day.
- **Sync and backup.** The habit `schedule` group includes `target_period` and
  the completion row gains a `count` group. Backup schema 16 writes
  `targetCount`, `targetPeriod` and `checkInCount`; schema 3-15 imports still
  default to weekly and one check-in per day. Older peers ignore the new
  period/delta fields without losing the habit.
- **UI and MCP.** The habit editor switches between week and month, weekly
  targets stay at 1-7, monthly targets go to 31, and the card logs/undoes
  several same-day check-ins with a month progress bar. The history page shows
  twelve months for monthly habits. `habits.list` exposes target period/count
  and current-period progress; `habits.check` accepts `completed`, `count` or
  `delta`.
- **Tests.** Core month progress/streak/range tests, a real v15 to v16
  migration, backup round-trip plus v15 fallback, MCP monthly and delta flows,
  a monthly card widget test, and a two-device sync test for the period and
  same-day count. Full app suite passes (422 tests); core suite passes (113
  tests).

## 2026-11-24 Sync debug log

- **Gate.** Settings gained a device-local **Developer** section with an
  **Enable developer options** switch. The sync log row only exists while the
  switch is on; the setting is stored as `developerOptions`, never synced and
  off by default.
- **Data.** `SyncStore.readDebugSnapshot` reads the existing replica
  bookkeeping instead of adding a second log: the local change feed newest
  first with the HLC of every changed merge group, accepted field versions,
  tombstones and peer cursors. `watchDebugSnapshot` watches the five sync tables
  and debounces bursts from one pull. Lists are capped (200 changes, 300 field
  versions, 200 tombstones) while the header shows real totals.
- **Screen.** `SyncDebugPage` has Changes, Fields, Tombstones and Peers views,
  a filter and a copy-log action. A change expands to show each field group's
  compact and raw HLC, a pretty-printed row payload and a per-change copy. The
  page is read-only and states that remote applies update field versions rather
  than appending to the local feed.
- **Evidence.** `test/sync_debug_test.dart` covers the created/updated/deleted
  feed rows, HLC parsing, tombstones, peer cursors, caps and the initial watch
  event. `test/sync_debug_page_test.dart` covers the settings gate and renders
  a local change. English and Spanish strings are in the ARB layer.
- **Verification.** `flutter analyze --no-fatal-infos` clean; the new tests and
  the full app/core suites pass; Linux debug and Android debug builds pass.
  Screenshot: `docs/screenshots/v2-sync-debug-mobile.png`.

## 2026-11-24 Semantic sound design

- **Cue set.** `UiSound` grew from six cues to seventeen semantic actions:
  tap, tab change, open, back, select, toggle on/off, task complete/reopen,
  checklist/shopping tick/untick, save, delete, timer start/pause/finish and
  error. Completion uses its own reward motif instead of a switch blip.
- **Packs.** Both Aero and Soft receive a new original WAV for every cue.
  `tool/generate_sounds.dart` synthesises them deterministically and writes the
  Android `res/raw` mirrors; Aero is bright and glassy at 44.1 kHz, Soft is
  quieter, low-passed and 22.05 kHz.
- **Playback.** Android `SoundPool` now exposes `preload`; the selected pack is
  warmed on startup, when sounds are enabled and when the pack changes, so the
  first interaction is not late. Repeated identical cues within 35 ms are
  coalesced, which also prevents nested tap targets from double-firing. Linux
  still uses `aplay`, with system sounds as fallback.
- **Wiring.** Task cards, calendar entry rows, shift checklists, habits,
  shopping, inventory quantity/archive, home and maintenance sheets, timers,
  entry save/delete, tab changes, sheets, page back, switches and segmented
  controls all play the matching cue. Background sync, MCP writes and imports
  stay silent.
- **Settings.** Sound → Sound library previews every cue, grouped by
  navigation, toggles, completion, timers and feedback. English and Spanish
  strings are in the ARB layer; the sound-pack and alarm pickers preview their
  own choice instead of double-firing a selection cue.
- **Evidence.** `test/sound_assets_test.dart` checks every cue in both packs and
  the Android raw resources (valid 16-bit mono WAV, audible, under 0.5 s).
  `test/sound_service_test.dart` covers pack dispatch, the off switch, forced
  previews, coalescing and Android preload.
- **Verification.** `flutter analyze --no-fatal-infos` clean; 405 app tests
  pass; Linux debug and Android debug APKs build. Real-device audio remains on
  `docs/device-checklist.md`.

## 2026-11-24 Shared context menu kit

- **Menus.** Added `SundialMenuButton`/`SundialMenuAction` in
  `lib/core/widgets/sundial_menu.dart`. Menu rows carry a tinted icon tile, a
  context header with title and caption, hairline section dividers, disabled
  and checkable states, and a danger treatment for destructive actions. The
  stock Material popup keeps focus, keyboard, dismissal and semantics; only the
  item recipe and the popup theme changed.
- **Call sites.** Tags, shift patterns, shift checklists, inventory products and
  sizes, shopping rows, reference rows, maintenance gadgets, the item palette
  menu and the stats export menu all use the shared component. Each list menu
  names the row it was opened from.
- **Aero surface.** Classic keeps the stock `PopupMenuButton` route. Aero uses a
  `MenuAnchor` panel so the popup can paint the chrome gradient, top gloss,
  cyan accent rim and tinted shadow from the style pack instead of a flat
  Material colour. The panel is content-sized between 216 and 288 dp, matching
  the compact width of the stock popup, and opens below its trigger. A 20 dp
  transparent edge inset keeps the rim and glow inside the screen when
  `MenuAnchor` clamps the menu against an edge. The dark screenshot caught the
  earlier flush-right clip; the width pass restored the narrower menu while
  keeping the accented rim.
- **Theme.** Popup menus now use the card radius, a border in both styles, the
  shared shadow token, a stronger elevation and balanced vertical padding.
- **Evidence.** `test/sundial_menu_test.dart` covers the header, icons, section
  divider, danger colour, disabled action, optional leading action and Aero.
  Screenshots: `docs/screenshots/v2-context-menu-mobile.png` and
  `docs/screenshots/v2-aero-context-menu-mobile.png`.
- **Verification.** `flutter analyze --no-fatal-infos` clean; 397 app tests pass
  (including the five menu tests, with the Aero surface, back handling and
  danger treatment covered); the context-menu screenshot tests render;
  Linux debug and Android debug APKs build.

## 2026-11-23 Aero 2.0 style system shipped

- **Architecture.** Added `SundialStyle` / `SundialStyleTheme` and the
  `SundialVisualStyle { classic, aero }` enum. Brightness is now `themeMode`;
  the legacy `themeVariant = aero` row migrates to `visualStyle = aero` with
  light brightness. Components branch on feature getters such as
  `hasSurfaceGradient`, not on a style name, so a future Cyberpunk pack is a
  data change plus one environment painter.
- **Palette and type.** Aero light/dark palettes derived from the checked
  tokens; Open Sans (OFL) for Aero, Nunito for Classic. All component text
  styles carry the resolved family.
- **Environment and components.** Procedural sky, horizon, water bands and
  drifting bokeh; glass rail/nav/sheets/fields; glossy cards, task rows,
  calendar blocks, month/week date cells, switches, segmented controls,
  progress and add button; original sundial orb mark and glossy glyphs.
- **Settings.** Separate Style and Brightness rows, Aero light and dark, legacy
  migration, updated English/Spanish ARB strings and search keywords.
- **Evidence.** `test/style_system_test.dart`, expanded
  `test/aero_contrast_test.dart`, updated `test/aero_widgets_test.dart`, and
  four real-app screenshots (`v2-aero-today-dark.png`,
  `v2-aero-plan-desktop.png`, `v2-aero-settings-mobile.png`,
  `v2-aero-appearance-mobile.png`).
- **Verification.** `flutter analyze` clean; 388 app tests and 107 core tests
  pass; Linux debug and Android debug APKs build.
- **Follow-up (2026-11-23).** The ambient loop now completes whole motion cycles
  over a 256 s loop (`AeroMotion`), removing the visible cut at the repeat seam.
  The bottom tab row is inset so the selected lens stays inside the shelf's
  rounded corners; the lens uses the 24 dp card radius, spans its slot and fits
  the longest Spanish label. Below a 60 dp slot the six-tab bar drops labels and
  grows the icons from 22 to 26 dp, keeping the name in semantics and a tooltip.
  The docs screenshot harness now captures with production shadow blur
  (`debugDisableShadows = false`), because Flutter's test binding otherwise
  removes the blur and makes shadows look harder than the running app.
  `test/aero_background_test.dart`, the nav-lens geometry test and the compact
  nav test cover the fixes; 392 app tests pass.
- **Open.** The user's real-device visual and blur-performance pass is in
  `docs/device-checklist.md`. The Aero sound pack is unchanged.

## 2026-11-21 Device verification and tree cleanup

- **Phone pass.** HUAWEI MAR-LX3A, Android 10, debug 0.9.0 at 360 dp. Verified
  the P1 and P2 layouts, the Spanish six-tab bar, the phone Month/Week/Day
  switch, the job-page task action, the Devices copy, manual host/port entry,
  the non-localhost identity and Spanish Devices/pairing screens at 360 dp.
- **One regression found and fixed.** The first Spanish search hint still
  ellipsized on the device. It is now `Busca entradas, etiquetas` and was
  re-checked on the phone. `test/l10n_test.dart` follows the new string.
- **Replica sync.** Phone and desktop (protocol 4) converged. A probe entry
  created on the phone arrived on the desktop through the scheduled pull; the
  status change and then the soft delete plus tombstone also arrived without
  opening Devices. The phone shows the desktop's “Huevos” inventory row.
- **Desktop pass.** The Linux debug bundle starts and syncs on the same LAN.
  Wayland blocks the available screenshot tools, so the desktop check is
  launch, logs and database verification, not a visual pass.
- **Not run.** Clean-pair approval/rejection, source replacement, IPv6-only
  endpoint display, image sync and the notification/reboot/battery/widget
  checklist remain open.
- **Validation.** `flutter analyze --no-fatal-infos` clean; 379 app tests and
  107 core tests pass; format check clean; Linux debug and Android debug builds
  pass.

## 2026-11-21 Walkthrough P3 product decisions

- **Phone Week view.** Plan now offers Month, Week and Day on phones. Week uses
  the new `WeekAgenda`, a vertical seven-day list extracted from the old Week
  screen, instead of squeezing the desktop grid into 360 dp. Below 520 dp the
  view switch moves to its own toolbar row so all three segments fit.
- **Space pages.** The empty state leads with “Add a task” (prefilled to that
  space) and keeps “Create the first one” as the secondary action. The Home hint
  now says inventory and shopping work without a home context.
- **Docs.** `README.md` describes the phone week agenda. The P3 entries are
  marked fixed in this log.
- **Validation.** `flutter analyze --no-fatal-infos` clean; 379 app tests and
  107 core tests pass; format check clean; Linux debug and Android debug
  builds pass. New coverage in `test/plan_agenda_test.dart`.

## 2026-11-21 Walkthrough P2 fixes

- **Stats.** The BY DAY card shows “No data in this range.” when every bar is
  zero instead of painting three-pixel bars that disappear into the card.
- **Terminology.** The tag manager, tag editor and entry chips now use the
  existing Tags strings (`tagsManager`, `addTag`, `editTag`, `tagName`,
  `noTags`) instead of the inventory category strings.
- **Bottom navigation.** Spanish uses “Datos”; labels honor text scaling up to
  1.3× and then shrink to the slot, so a six-tab bar no longer ellipsizes.
- **Settings rows.** `SettingsNavRow` gained `valueBelow`; the time-zone row
  puts the zone id under the title, leaving the subtitle its full two lines.
- **Page subtitles and search.** `SundialPageHeader` subtitles wrap to two
  lines, and the search hint is shortened in both languages.
- **Shift editor header.** Added a check action with the `savePattern`
  tooltip; it shares `_save` with the bottom button.
- **Validation.** `flutter analyze --no-fatal-infos` clean; 377 app tests and
  107 core tests pass; format check clean; Linux debug and Android debug
  builds pass. New coverage in `test/responsive_layout_test.dart`, plus the
  header-save case in `test/shift_editor_test.dart`.

## 2026-11-21 Walkthrough P1 fixes

- **Today header.** Below 420 dp the List/Timeline switch moves to its own row,
  so the weekday keeps its display size instead of wrapping mid-word.
- **Today empty state.** The progress card is hidden when there are no tasks and
  the list/timeline fallbacks were removed, leaving one empty-state card.
- **Search.** The prompt is scrollable and goes compact when the keyboard
  shrinks the viewport, so it no longer overflows above the keyboard.
- **Reminders.** English and Spanish ARBs use ICU plurals for minutes, hours
  and days; “1 hour before” is now singular.
- **Shift editor fields.** Added `SundialFieldLabel` and `SundialTextField`, moved
  `SundialDateField` to the caption-above-control idiom, and applied it to the
  pattern name, anchor date, slot label and checklist label. The form has a top
  inset so the first label is not clipped.
- **Validation.** `flutter analyze --no-fatal-infos` clean; 370 app tests and
  107 core tests pass; format check clean; Linux debug and Android debug
  builds pass. New coverage in `test/today_layout_test.dart`,
  `test/l10n_test.dart` and `test/shift_editor_test.dart`.

## 2026-11-21 Content-addressed media sync (Design B)

- **Identity and cache.** Context/project images are identified by the lowercase
  SHA-256 of their PNG bytes. Schema v15 adds `image_media_id` to both tables and
  a device-local `media_cache_records` index. `MediaStore` keeps immutable files
  at `.../media/cache/<sha256>.png`; editor deletion refuses cache paths so a
  shared file survives.
- **Merge and payloads.** `image` is an atomic merge group on contexts and
  projects. `image_path` remains device-local and is stripped from snapshots,
  changes, media requests and media responses. Local display paths follow the
  merged id: a cache path when the bytes arrived, null while pending.
- **Protocol 4.** Added signed, paired-only `POST /sundial/v1/sync/media`.
  Requests carry 1–32 hashes (`^[0-9a-f]{64}$`); responses carry base64 PNG data
  or `missing`. The server serves only registered cache files, verifies the hash,
  caps items at 4 MiB and responses at 8 MiB, and never accepts a path. Pairing
  now refuses protocol-3 peers.
- **Pull and replacement.** After a normal pull the engine fetches missing ids,
  verifies and installs them, and links rows to a local path. A fetch failure is
  a per-peer media error; the ids stay pending and are retried on the next pull.
  Source replacement stages and verifies every image before the target is
  cleared, and aborts untouched if any image cannot be verified. Replacement
  keeps the local media cache.
- **Backups.** Schema 15. Context/project JSON carries `imageMediaId`; the media
  map carries display bytes or cache bytes when the display copy is gone. Import
  rebuilds `media_cache_records`; v14 backups compute ids from restored bytes.
- **Migration.** The real v14→v15 test rewinds a file, keeps real display files
  and verifies backfill, cache files and image field versions. Missing and
  corrupt files leave ids null without failing the upgrade.
- **Validation.** `flutter analyze --no-fatal-infos` clean; 365 app tests and 107
  core tests pass; Linux debug bundle and Android debug APK build. New coverage:
  `test/media_store_test.dart`, image add/replace/remove/retry in
  `test/sync_engine_test.dart`, replacement with images and abort in
  `test/sync_replacement_test.dart`, mesh convergence/no-relay in
  `test/sync_mesh_test.dart`, endpoint security in `test/lan_test.dart`, backup
  v15/v14 in `test/backup_test.dart`, and v14→v15 in `test/migration_test.dart`.
- **Remaining.** The physical-device image checklist in
  `docs/device-checklist.md` still needs the user's run.

## 2026-11-21 Sync rework Phase 3: replacement, scheduling and status UI

- **Scheduled replica pulls.** `SyncService` now pulls each paired peer on
  start, resume, discovery, the five-minute timer and manual refresh. Pulls are
  serialized per device, one peer never blocks another, and a failed peer keeps
  its own error and cursor.
- **Source replacement.** A paired peer can replace this device after the local
  PIN is entered. The source snapshot is staged page by page in memory and
  validated; a backup is written first when this device has user data and its
  failure aborts the replacement. The clear-and-apply runs in one transaction,
  adopts the source dataset and `weekStart`, generates a new node id and epoch,
  moves the HLC past the source and records the source cursor. Identity,
  pairing records, MCP token and device-local settings survive. A malformed
  stage leaves the target untouched.
- **Devices page.** The read-only snapshot card is replaced by per-peer sync
  status: last pull, syncing, error, a “different plan” source choice with the
  PIN-gated replace action, and a “replace this device from …” action. Devices
  learned from peers but not directly paired appear in a roster section with a
  pair action.
- **Side effects.** The app shell listens to `SyncService.applyEvents` and
  rebuilds the reminder queue, reloads `weekStart` and refreshes the Android
  home widget after a remote apply.
- **Mesh coverage.** Tests cover three- and four-device convergence, the
  missing-link rule (a peer never relays another device's changes), replacement
  cursor continuation, backup abort, rollback, PIN rejection and
  identity/pairing preservation.
- **Discovery hardening.** mDNS now advertises the server's bound IPv4 in a
  TXT `ip4` attribute and clients prefer it over the resolved host. Avahi on
  Linux was returning an IPv6 link-local address that the IPv4-only listener
  could not answer, which surfaced as “Could not reach the device”. The Linux
  broadcast no longer sets an Avahi host override.
- **Discovery feedback.** The Nearby devices screen now shows an animated
  search state while mDNS is looking, a bounded four-second search card with a
  manual-address hint, a spinner on the refresh action, and a clear
  no-results/fallback card. Verified on the Android device with the desktop
  stopped and running.
- **Validation.** `flutter analyze --no-fatal-infos` clean; 332 app tests and
  107 core tests pass; the Linux debug bundle and Android debug APK build. The
  updated debug APK was installed on the MAR-LX3A, the new Devices page and
  identity setup were exercised, and the on-device DB is schema v14. Nearby
  discovery now resolves the desktop over IPv4 and a pairing request reaches
  the desktop's approval card. A two-physical-device sync pass is still
  required.
- **Transitional.** The old `/sundial/v1/query` snapshot endpoint and
  `remote_snapshot_records` are kept for one release because the MCP adapter
  still shares `remote_payload.dart`. The Devices UI no longer reads them; the
  service only refreshes the preview when a peer serves a different dataset.
  Removing them is a follow-up once the MCP payload helpers move.

## 2026-11-21 Sync rework Phase 2: v14 replica foundation

- **Schema v14.** Added `sync_device_state_records` (node id, dataset id,
  epoch, persisted HLC), `sync_change_records` (local edit feed),
  `sync_field_version_records`, `sync_tombstone_records` and
  `sync_peer_state_records`. Shift slots and exceptions gained stable `sync_id`
  UUIDs, backfilled during the migration. Existing soft-deleted rows get
  tombstones; existing rows get one base field version.
- **Merge mapping.** `sync_field_groups.dart` splits every synced table into
  atomic merge groups (for example `entry.timing` and `homeItem.stock`),
  serializes Drift values to JSON-safe primitives and produces canonical row
  keys. Only `weekStart` is included from settings; context/project image paths
  are stripped from payloads.
- **Write capture.** `AppDatabase` records one HLC version per changed group
  and appends a local change row inside the same transaction. It covers the
  mutating paths added so far, including home side effects and time entries.
  Remote applies, migrations, seeds and imports do not record.
- **Per-row child writes.** Entry tags, reminders, shift slots/exceptions/
  pattern tags and checklist items are added, updated or removed individually.
  The `removedIds`/`previousIds` path stops a stale editor from deleting a
  concurrent addition; a caller that predates sync ids falls back to the old
  replace-all behavior instead of leaving stale rows.
- **Store and engine.** `SyncStore` produces dependency-ordered snapshot pages
  and delta pages, then applies a page in one transaction with per-field HLC
  comparison, tombstones, resurrection, `createdAt` preservation and
  `updatedAt` max. `SyncEngine` pulls a snapshot when needed, follows deltas,
  and falls back to a fresh snapshot when a peer epoch changes.
- **Transport.** Protocol 3 adds signed `POST /sundial/v1/sync/snapshot` and
  `POST /sundial/v1/sync/changes`. Requests sign the body as well as the path;
  the existing pinning, private-address bind, nonce cache and pair-only access
  still apply. `LanClient` implements the transport.
- **Validation.** `flutter analyze --no-fatal-infos` clean; 319 app tests and
  107 core tests pass. New coverage is in `test/sync_clock_test.dart`,
  `test/sync_store_test.dart`, `test/sync_engine_test.dart`, the v13→v14 case
  in `test/migration_test.dart`, and the signed snapshot/changes case in
  `test/lan_test.dart`. Linux and Android builds have not been rerun since the
  Phase 2 edits.
- **Not in this increment.** Source replacement and source selection, wiring
  the engine into the five-minute scheduler, the Devices status UI,
  notification/widget refresh after apply, and the 3/4-device mesh. The
  read-only snapshot card is unchanged until Phase 3.

## 2026-11-21 Sync rework: pairing requests and snapshot enrichment

- **Pairing request flow (protocol 3).** The initiator picks a discovered
  device or enters a manual host/port and sends a request carrying a one-time
  code; the peer shows an in-app approval card with the device name, username,
  fingerprint, code and plan status. Approval requires the peer's own PIN and
  must match the local PIN hash; the PIN never leaves the device. Requests
  expire after five minutes, only one is active at a time and the endpoint is
  rate-limited. The old code-display/code-entry tabs are gone.
- **Plan handshake.** A device-local `syncDatasetId` setting and `hasUserData`
  detection travel in the request and the final pairing response. The approval
  card warns when two devices hold different plans; full sync will ask for a
  source before replacing one. `syncDatasetId` is excluded from backups so a
  restore starts a new dataset. `hasUserData` ignores the seeded spaces,
  default tags and home reference rows.
- **Snapshot card.** The read-only LAN payload now also carries contexts,
  projects and habits, and the Devices card shows context and inventory
  counts. The misleading “discovery unavailable” empty state was replaced.
- **Transport hardening.** `/sundial/v1/pair/request` and
  `/sundial/v1/pair/request/{id}` are new; the final `/sundial/v1/pair` is
  bound to the approved request and a one-time token. The server still binds to
  a private address, the client still pins the certificate, and the query
  replay cache and five-minute clock window are unchanged.
- **Validation.** `flutter analyze --no-fatal-infos` clean; `flutter test`
  (292 tests) and `(cd packages/sundial_core && dart test)` (107 tests) pass;
  the Linux debug bundle and Android debug APK build; the ARB parity and
  widget-literal scanners pass. New coverage is in `test/lan_test.dart`
  (approval, rejection, expiry, one-at-a-time, rate limit, dataset handshake,
  username mismatch), `test/sync_service_test.dart` (polling and completion),
  `test/app_database_test.dart` (dataset id and user-data detection),
  `test/backup_test.dart` (dataset exclusion) and `test/l10n_test.dart`.
- **Next.** Phase 2: schema v14 (`sync_device_state`, change feed, field
  versions, tombstones, peer cursors), HLC and merge-field mapping, write
  capture in `AppDatabase`, per-row child writes, and the snapshot/delta
  endpoints with transactional apply.

## 2026-11-17 Home inventory, shopping and gadgets rework

- **Inventory is product + stock variants.** `home_item_records` gained
  `groupId`; one card groups every size of the same product. Three 5-gallon
  water bottles and four 5-litre bottles are one product with two variants,
  each with its own unit, pack size, quantity, minimum, expiry and locations.
  The editor adds another size without re-entering the product and accepts
  multiple locations per variant.
- **Reference data replaces free text.** New `home_category_records`,
  `home_location_records`, `home_unit_records` and
  `home_item_location_records` tables, seeded through
  `homeReferenceSeeded`. Categories and locations carry an icon and colour;
  units carry a symbol and kind. `HomeReferencePage` creates, renames,
  recolours and deletes them with duplicate-name and delete guards. Existing
  rows are backfilled by name, and deleted rows are not resurrected by text.
- **Household catalog.** `lib/data/household_catalog.dart` ships 124 common
  household goods across 12 categories with EN/ES names and descriptions,
  icons, colours and default category/unit/pack/minimum/shelf life.
  `HouseholdCatalogPage` searches by localized text, shows what is already in
  inventory, reuses an existing product group for another size and still
  accepts a custom item. The catalog pattern adapts GymMane's nutrition
  library; the data and UI are original (see `CREDITS.md`).
- **Shopping is inventory-aware.** Low, empty and expired stock produces a
  suggestion card with per-item and add-all actions. Shopping lines can link to
  an exact variant; checking one restocks that variant, stamps the purchase and
  writes history. Unchecking reverses the quantity recorded at check time,
  even if the line was edited or relinked. Removing a variant unlinks its
  lines. One-off purchases remain a first-class path.
- **Gadgets support the real maintenance loop.** Interval presets, a next due
  date that starts after the actual service, manual rescheduling, a service log
  with note and duration, and an optional completed calendar event with a
  start/end block. Service dates are read in the entry zone (UTC for all-day
  rows), so timezone travel cannot shift an all-day service by a day. Delete
  actions confirm first.
- **Fixes from the quality review.** Quantity labels read `3 Bottle · 5 gal`
  instead of multiplying the pack. Clearing a category or unit persists the
  clear. Linked shopping lines lock the fields the inventory owns. The
  inventory, shopping and gadget pages show a load-error notice instead of
  looking empty. Checkboxes and switches carry semantic labels and 48 dp
  targets. Shopping unit names are localized. Inventory search matches
  localized catalog names, descriptions, units and categories. Removal dialogs
  say “Remove” rather than “Delete”.
- **Schema and data path.** Schema v13 (from v12), with a real v12 fixture
  migration test. Backup, auto-backup, CSV, LAN payload, MCP shopping add and
  global search understand the new fields and reference rows. `clearAllData`
  deletes maintenance logs before entries and reseeds reference data.
- **Docs and captures.** `docs/full-docs.md` section 4.2 and the data model are
  updated; `docs/reference-map.md`, `README.md` and `CREDITS.md` describe the
  rework and the GymMane catalog inspiration. New screenshots:
  `v1.6-home-inventory-mobile.png`, `v1.6-home-catalog-mobile.png`,
  `v1.6-home-shopping-mobile.png` and `v1.6-home-gadgets-mobile.png`.
- **Validation.** `flutter analyze --no-fatal-infos` clean; 271 app tests pass;
  95 core tests pass; the CI format check is clean; Linux debug and Android
  debug APK builds pass; the screenshot suite renders 26 captures. New and
  updated coverage is in `test/home_inventory_v2_test.dart` (19 tests),
  `test/migration_test.dart`, `test/backup_test.dart`,
  `test/csv_interchange_test.dart` and `test/home_tracking_test.dart`.

Open follow-ups: expose manual section ordering (positions are stored), use the
unit kind for purchase rounding, include maintenance logs in the read-only LAN
snapshot, and add widget tests for the reference manager and the log/reschedule
sheets.

## Product-polish baseline

The `feat/product-polish` branch reworks the product surface after v0.9. These
parts are in place and green:

- Responsive shell: bottom navigation on phones, a configurable left/right side
  rail on desktop.
- Today list/timeline switch with progress and friendly task cards.
- Work/Home/Personal space overviews with jobs, homes, people, projects and
  habits. Context detail screens expose shifts, per-day checklists, inventory,
  gadgets, projects and habits.
- Plan page with a full-surface month calendar that folds into the desktop
  week grid or the phone selected-day timeline; the week grid keeps
  drag-to-move, resize and drag-to-create.
- Stats dashboard with PDF summary/detailed reports and CSV export.
- Sectioned settings with search, Aero/light/dark/system themes, background
  styles, text size, date format, navigation side and a performance mode. App
  lock is removed from the product surface.
- V2 delta: Aero now treats shared surfaces as glossy frosted glass and selects
  the Aero interaction-sound pack. Preferences add an opt-in Sound section
  (interaction pack, preview, alarm sound) and a searchable IANA time zone
  picker for new timed entries.
- V2 delta: the entry editor infers scheduled / clock-in / deadline / anytime
  from clearable start and end fields, and uses a Streak-style repeat sheet plus
  repeat-after-completion. Clocking out pauses; the same entry resumes on a
  later day with a second session.
- V2 delta: `showAppSheet` is a bottom sheet on phones and a blurred floating
  dialog on desktop; a shared searchable selector replaces the stock dropdowns
  in the main forms.
- Online master switch gates Devices & Sync and MCP; the MCP port is
  configurable and pairing is discovery-first.
- Schema v9 adds contexts, projects, habits, habit completions, time sessions,
  entry context/project/priority/completedAt and per-day shift checklists,
  with a v8 migration test and a backup round-trip. Schema v10 repairs
  databases written by the earlier draft-v9 build (space units, task sessions
  and integer priorities) and keeps their rows.

Still open: real-device visual pass, Android tablet/desktop layout review,
weekly-grid interaction polish, manual testing of the sticker editor and
report save dialogs on both platforms, and a real-device audio check for the
SoundPool bridge, `aplay` fallback and per-sound notification channels. The old app-lock feature and its tests
are deleted; legacy settings rows are ignored and still excluded from backups.

## 2026-11-16 shared reading pane

- Wide windows now give page bodies the same centred 760 px column that the
  Settings master-detail pane already used. Lists, forms and dashboards keep
  equal gutters instead of stretching cards to the window edge.
- `SundialContentPane` in `lib/core/widgets/sundial_content_pane.dart` wraps the
  shell tabs and every `SundialPage`, so pushed screens inherit the treatment
  without per-page layout code. The settings pane now uses the same widget.
- The Plan page opts out because the month and week grids are canvases that
  need the full width. The shared width lives in `kContentMaxWidth`.
- Validation: analyze clean, 249 app tests, 95 core tests.

## 2026-11-16 plan month surface and fold

- The Plan page opens on a full-surface month calendar: one stretched cell per
  day, event and shift chips in their space/job colour, a today marker and a
  "+N" overflow count. The fixed-width month sidebar is gone.
- The month folds upward with a clipped-height animation into the full-width
  week time grid on desktop and the selected-day timeline on phones. Phones
  keep a seven-day strip for the selected week above the day lane, so tapping a
  day or stepping across a week boundary keeps the week in view. The bottom bar
  carries the expand/collapse chevrons (a single toggle on phones), Today, and
  a Month/Week or Month/Day switch. Reduced motion snaps without the animation.
- `month_calendar.dart` is the full month widget, `week_day_strip.dart` keeps
  the selected week above the phone day lane, `day_timeline.dart` gains a fill
  mode for that lane, and `plan_page.dart` owns the fold controller and the
  separate month/timeline data ranges.
- The week grid keeps its drag-to-move, resize and drag-to-create gestures and
  gives the all-day row room for three chips. The phone chips drop the clock
  label on narrow cells so the title keeps the space.
- `plan_page_test.dart` covers the month-to-week and month-to-day folds,
  including a mid-animation height assertion.
- Validation: analyze clean, 248 app tests, 95 core tests, Linux debug and
  Android debug APK pass.

## 2026-11-16 appearance palettes and picker

- Space and tag palettes now offer 30+ colours while the original defaults keep
  their order. The context avatar opens the icon picker directly, so the editor
  no longer needs a separate icon row.
- The paper dot pattern is denser and stronger so the background reads on both
  light and dark surfaces.
- The desktop rail search uses the shared full-height pill with a short hint,
  so it no longer clips on the narrow rail.
- `space_editor_test.dart` covers the palette size and the avatar picker.
- Validation: analyze clean, 247 app tests, 95 core tests, Linux debug and
  Android debug APK pass.

## 2026-11-15 overlapping shifts blend

- The desktop week grid and the day timeline no longer split colliding shifts
  into side-by-side lanes. Each shift keeps the full column width, and a shift
  that starts later paints its translucent fill over the one beneath it. The
  shared minutes read as a deeper blended tint with no vertical seam, no step
  and no danger outline.
- Labels that would land on the same pixels stack downward instead of being
  clipped into narrow lanes, so two shifts starting together both stay
  readable.
- `shift_block_layout.dart` orders the blocks for painting and places the
  labels; `shift_block_painter.dart` draws the blend. Unit tests cover the
  ordering, dropped spans and label stacking, and the week-grid and day-timeline
  widget tests assert full-width blocks.
- Entries with a start time and no end render as open-ended blocks in the day
  timeline and week grid instead of zero-height events.
- Week-grid drag and resize previews are pointer-device aware: mouse drags move
  immediately, touch and pen hold first, and trackpad pans scroll without
  creating or moving an entry.
- Cross-pattern overlaps stay allowed and intentional; the editor still blocks
  overlaps inside one pattern.
- Validation: analyze clean, 245 app tests, 95 core tests, Linux debug and
  Android debug APK pass.

## 2026-11-13 compliance v2

`feat/compliance-v2` was built from the preserved v1.2 snapshot. The first
compliance wave fixed the data-integrity defects found by the audit:

- Entry edits preserve the four timing shapes and imported provenance; the
  editor no longer invents 09:00/10:00 times. Add-from-unit passes space/unit.
- Read-only imports are guarded in the editor, task cards, repository and
  database. Re-import uses a separate importer write path.
- Schema v10 repairs the draft context/time-entry tables in place and moves
  legacy non-Work shift patterns to Work.
- The online master switch is authoritative; MCP token rotation and port changes
  rebind the running endpoint and reject the old token.
- Completion has one repository path, stops running sessions, scopes recurring
  occurrences and advances maintenance dates.
- Backups accept schema 3–12, embed media as base64 and restore over a populated
  database. Delete-all removes media and automatic backups in a foreign-key-safe
  order.
- LAN binds a private IPv4 interface and the unauthenticated info endpoint no
  longer leaks username/device ID.
- Per-day checklists refresh on date changes; cycle changes clamp stale day
  indexes. Plan uses the 1024 px week-grid breakpoint and aligns the all-day
  gutter. Today's list renders the shift checklist, not only the timeline.
- Stats resolves tracked sessions outside the selected occurrence range, so
  totals and breakdowns reconcile.
- Context/project deletion detaches tasks and hides owned rows; shifts outside
  Work are rejected. Multi-home shopping keeps its home and clear-bought is
  scoped. Low-stock lines keep their home.
- Weekly habit streaks count the current week and consecutive qualifying weeks.
  Habits now carry a weekday schedule (schema v11) and a 12-week history page;
  weekly targets are clamped to the scheduled days and off-days never break a
  day streak.
- Desktop sidebar search is a persistent field with a filter badge; settings
  search indexes individual rows and now scrolls to the matching row with a
  short highlight.
- Desktop time fields share one typed picker with 15-minute snaps, exact minutes
  and keyboard submit; phones keep the platform sheet.
- Reports export a summary CSV as well as the detailed one, both reconciling
  with the tracked total.
- Delete-all reports a partial wipe instead of claiming success; backup media is
  written before the database commit and only media the replaced plan referenced
  is pruned. Import validates enum names, timezones and recurrence JSON before
  writing.
- Draft-v9 gadgets migrate to Home maintenance entries, the v10 repair also runs
  for files a broken v1.2 build already stamped as v10, and mDNS advertises the
  certificate fingerprint plus the device name, never the username or device ID.
- Editing a recurring occurrence writes an override instead of the series, and
  Plan drag/resize keeps an existing override's text.

Validation: analyze clean, 215 app tests, 95 core tests, Linux debug and Android
debug APK all pass. `docs/compliance-matrix.md` records the row-by-row status,
including what is still open.

Aero 2.0 is a stop gate. `docs/aero-2.md` now carries the token candidate in
`lib/theme/aero_colors.dart` and a WCAG contrast table enforced by
`test/aero_contrast_test.dart`. The concept renderer and its captures were
removed during the 2026-11-24 docs cleanup; the shipped style and its curated
captures are documented in `docs/aero-2.md`. The shipped Aero surface was frozen
until the user approved the direction.

Screenshot evidence is rendered by `tool/screenshots/screenshot_test.dart` into
the curated `docs/screenshots/` set. That pass fixed narrow desktop entry blocks,
clipped all-day chips, scheduled tasks shown as deadlines, and the day timeline
opening at midnight; it now self-scrolls near the current hour and draws a
separate due marker for deadlines.

The v1.0 device/accessibility/release items from the earlier program remain in
`docs/completion-plan.md`.

## 2026-11-14 shift editor and job colours

- Shift surfaces (Today list, Today/Plan timelines, the desktop week grid and
  the month/week markers) now use the job context colour of each shift pattern
  instead of the generic Work blue. Patterns without a context keep the Work
  colour.
- The desktop time dialog focuses its text field on open and selects the
  prefilled value, so typing replaces the time immediately.
- Leaving the shift editor with unsaved edits asks before discarding them. The
  prompt is skipped when nothing changed, and saving or deleting still closes
  the page without a second confirmation.
- Validation: analyze clean, 219 app tests, 95 core tests, Linux debug and
  Android debug APK pass.

## 2026-11-14 overlapping shift lanes

- The desktop week grid and the day timeline now split overlapping shifts into
  side-by-side lanes only for the shared slice. The rest of each shift stays
  full width, so a partially overlapping block steps back to full width when
  the collision ends.
- Direct collisions get a single danger outline around the union of their
  slices, so neither shift can disappear.
- The slicing helper lives in `shift_lane_layout.dart` and the stepped painter
  in `shift_lane_painter.dart`, with unit tests and widget coverage for both
  layouts.
- Cross-pattern overlaps stay allowed (they can be temporary or intentional),
  but the calendar now shows the collision rather than silently stacking it.
- Validation: analyze clean, 231 app tests, 95 core tests.

## 2026-11-14 desktop settings master-detail

- On windows at the 900 px shell breakpoint and wider, Settings now keeps the
  section menu and search in a left card and renders the selected panel on the
  right. Phones keep the existing list-to-subpage flow unchanged.
- The desktop menu covers Appearance, Preferences, Data and backup, Online
  functionalities and About. Settings search still indexes individual rows and
  opens the matching section with the row highlighted.
- Appearance, Preferences, Data and About reuse the existing page bodies through
  an embedded mode, so there is one implementation of every setting.
- Validation: analyze clean, 230 app tests, 95 core tests.

## Reference notes

- Timezone resolution: Streak `lib/services/notification_service.dart`.
- Notifications, channels, exact alarms, boot receiver: Streak
  `lib/services/notification_service.dart`, `lib/services/reminder_schedule.dart`
  and `android/app/src/main/AndroidManifest.xml`.
- Backup shape and validation: Streak `lib/services/backup_service.dart`,
  GymMane `lib/services/backup_zip.dart` and `lib/state/fit_state.dart` for the
  validate-then-rollback idea.
- Settings shell and row kit: Streak
  `features/settings/pages/settings_page.dart`,
  `features/settings/widgets/settings_rows.dart`, `features/settings/pages/about_page.dart`.
- Localization: both projects use the same `l10n.yaml`; Sundial follows Streak's
  `context.l10n` extension and explicit `en`/`es` supported locales.
- Calendar: Streak `timeline_week_strip.dart`, `activity_calendar.dart`,
  `express_month.dart`. Sundial keeps the month maths and selection model, but
  replaces habit cells with per-space markers and shift bars, and taps navigate
  to a day detail instead of toggling completion.
- Home inventory, shopping, ICS import, interval maintenance, sleep window and
  shift checklists have no equivalent in GymMane or Streak. They are
  planner-specific, implemented in `sundial_core` and the `home_inventory`,
  `import`, `shifts` and `sleep` feature folders. The settings rows, theme and
  localization still follow the reference patterns.
- LAN pairing, query and MCP have no equivalent. Streak's `auto_sync.dart` and
  `folder_sync.dart` exchange backup files through a shared folder; they do not
  discover peers, pin TLS certificates or expose tools. Sundial implements the
  v0.4 transport in `lib/features/sync` and `lib/features/mcp` with standard
  PBKDF2, HMAC, AES-GCM and TLS pinning.

## Decisions

- Keep Drift + Riverpod. The reason is in `docs/full-docs.md`.
- Settings live in the existing `setting_records` table. Keys:
  `themeMode`, `locale`, `weekStart`, `hideWorkSpace`,
  `defaultReminderOffsets`, `syncEnabled`, `mcpEnabled`, `mcpWritesEnabled`,
  `sleepEnabled`, `sleepCommuteMinutes`, `sleepWindDownMinutes`,
  `sleepWakeBufferMinutes`.
- Default week start is Monday. Default reminder offsets are 10 and 60 minutes.
  All-day reminders count from 09:00 in the device timezone.
- Default sleep buffers are 30 minutes commute, 60 minutes wind-down and
  30 minutes wake buffer. The sleep window follows the visible plan and is off
  only when the user turns it off.
- Calendar month grid is six weeks from the week containing the 1st. Week start
  comes from settings. Tapping a day selects it; a second tap is not needed.
- Tags are rows with an optional space. Deleting a tag removes its entry links
  in one transaction. Entry tag links are saved with the entry in a transaction.
- Reminders are offsets stored per entry, with deterministic ids
  (`entryId:offsetMinutes`). The notification queue is rebuilt on start,
  resume, timezone change, and after entry/reminder edits. The horizon is 90
  days with a 500-notification cap.
- Backup is a versioned JSON document (`app: sundial`, `schemaVersion: 5`) with
  every user table, timestamps, IANA zones, recurrence JSON and soft deletes.
  Import validates the envelope before the transaction and rolls back on any bad
  row. `identity_records` and `paired_device_records` are deliberately excluded.
- Localization uses `lib/l10n/app_en.arb` and `app_es.arb`, generated into
  `lib/l10n/app_localizations*.dart`.
- ICS import stores read-only entries with `source = 'ics'`. The external id is
  `uid:<UID>` when present, otherwise a stable
  `fallback:<date>:<startMinute>:<summary>` string. Re-import deduplicates but
  does not update changed events.
- Companion import stores read-only entries with `source = 'companion'` and a
  documented JSON export shape. It also deduplicates but does not update.
- Shift checklist items belong to a pattern and keep their ids across edits.
  Completions are keyed by item id and the shift date in the pattern's timezone.
  Removing an item deletes its completions; renaming it preserves them.
- Pairing identity is one local row: device id/name, username, PBKDF2-SHA256
  PIN hash (210k iterations, 16-byte salt), self-signed RSA-2048 certificate and
  private key, and the MCP token. It is device-local security material.
- Pairing uses a six-digit code valid for five minutes with at most five
  attempts. The code plus both certificate fingerprints derive a PBKDF2 key
  (150k iterations). A random 32-byte shared key is wrapped in AES-256-GCM and
  acknowledged with an HMAC. Queries are signed over method, path, timestamp,
  nonce and body hash; the server keeps a five-minute nonce cache.
- MCP is loopback-only (`127.0.0.1:8765/mcp`), off by default, and requires the
  device bearer token. `initialize`, `ping`, `tools/list` and `tools/call` are
  implemented. Write tools appear only when `mcpWritesEnabled` is on.
- Snapshots from paired devices are display-only and stay in memory. Sundial never
  merges a remote plan into the local one.
- Search reads only non-deleted entries and home items. It matches titles,
  notes, tag names, and home name/category/location/notes; results are grouped
  in the UI.
- The Android home widget uses `home_widget` plus a Kotlin provider. It is
  updated when the app starts or resumes; Android's own minimum refresh period
  is 30 minutes, and the widget is Android-only.
- Accessibility is a first pass: semantics, text scaling in the calendar,
  tooltips and desktop shortcuts. It is not a certified screen-reader audit.
- Release signing is user-provided. The workflow refuses to publish without
  keystore secrets; a local release build without them uses the debug key.

## Work completed

### v0.1.5

- Timezone-aware entries and shifts, Personal/Work/Home, flexible slots and
  exceptions, v1→v2 migration, DST/travel tests.

### v0.2

- Month/week calendar with markers, shift bars, month/week navigation, jump to
  today, selected-day detail and a selected date that survives edits.
- Week navigation and the week-start setting.
- Tags: schema v3, entry links, manager, editor chips and an app-wide tag
  filter.
- Shift-pattern editor: cycles, multiple slots per day, overnight slots,
  free/override/extra exceptions, conflict validation and a 28-day preview.
- Settings: theme, language (system/en/es), week start, hide Work, default
  reminders, tags, shift patterns, backup, sync/MCP switches and About.
- Reminders: multiple per entry, editor chips, Android notification permission
  and exact-alarm handling, stable IDs, a pure schedule planner, rescheduling on
  start/resume/timezone change, and notification taps that open the entry.
- Backup: versioned JSON export, validated transactional import, file picker,
  round-trip test and rejection tests.
- Localization foundation and English/Spanish strings for all shipped screens.

### v0.3

- Schema v4: home items, shopping items, shift checklist items and completions,
  plus entry source/read-only/maintenance columns.
- Home inventory, shopping list, low-stock flow and linked quantity updates.
- Interval maintenance that advances from the actual completion date.
- Sleep window on Today with configurable buffers.
- Per-shift checklists in the editor and day detail, independent per date.
- Local-only ICS import with a documented RRULE subset and dedupe.
- Backup schema v4 and real v3 migration test.

### v0.4

- Schema v5: `identity_records` and `paired_device_records`, with a real v4
  fixture and migration test. Both tables are excluded from backups.
- Local identity setup: username, device name, PIN with PBKDF2 hashing,
  self-signed certificate, MCP token, profile edit and PIN change.
- Pairing: host code sheet with PIN unlock and five-minute expiry; guest sheet
  with discovered peers and manual host/port; fingerprint-bound HMAC, AES-GCM
  key wrapping and an HMAC acknowledgement.
- LAN server: pinned HTTPS; `info`, `pair` and `query` endpoints; signed
  requests with timestamp window and nonce replay cache; read-only resources for
  summary, entries, shifts, spaces, tags, home and shopping.
- LAN client: certificate capture and pinning, pairing, signed queries and
  friendly errors for stale pairing, offline peers and wrong certificates.
- Bonsoir mDNS advertisement and browsing with manual fallback.
- Sync service: start/stop, discovery updates, presence, snapshots, automatic
  refresh on launch, resume, discovery and a five-minute timer, manual refresh
  and per-device errors. Local plan untouched when a peer is offline.
- Devices page: identity setup, identity card, paired devices with snapshots,
  refresh, unpair and pair flows. MCP page: endpoint, token, copy, rotate and
  write-tool switch.
- MCP server: loopback HTTP, bearer token, JSON-RPC initialize/ping/tools,
  `personal.today`, `work.next_shifts`, `home.shopping`, and gated `plan.create`
  and `plan.complete`.
- Companion JSON export import with fixtures, dedupe, read-only rows and a space
  choice.
- Android permissions for LAN and multicast; MCP remains loopback-only.

### v0.5

- Global search over entry titles/notes, tag names and home name, category,
  location and notes, with grouped results and a debounced screen.
- Android home-screen widget: `home_widget` bridge, Kotlin provider, layout,
  widget info and manifest receiver. It shows today's plan, the next shift and
  the update time.
- Error banners on Calendar and Week; the search screen has prompt, loading,
  error and no-results states.
- Semantics for shift tiles and week days, scaled calendar cell heights,
  Ctrl+F search and Ctrl+1..3 tab shortcuts.
- English/Spanish ARB parity and a scanner that rejects new user-facing string
  literals in widgets.
- Recurrence count ordinals are constant-time; a year of a long-running daily
  rule expands under a regression threshold.
- Release workflow and `docs/release.md`: keystore secrets, split-per-ABI APKs,
  Linux bundle, checksums and GitHub release.
- Tests: 85 app/database/widget tests and 71 core tests.

### v0.6

- Completion program and compliance audit added: `docs/completion-plan.md`,
  `docs/compliance-audit.md`.
- Android cloud backup and device transfer disabled for the app's data, with a
  data-extraction rule. User-exported JSON remains the only backup path.
- CI now checks formatting and builds a Linux debug bundle; Zed has a
  `verify: all` task and a format-check task.
- Documentation truth pass: v1.0 scope, known gaps and reference-map claims now
  match the code.
- Bundled Nunito (the GymMane face) with a display/headline/title/body/label
  scale in `lib/theme/app_typography.dart`.
- Rewrote `SundialColors` as the single palette (space, state, glass, nav and
  shadow tokens) and rebuilt `SundialTheme` with app bar, card, sheet, dialog,
  snack bar, navigation bar, button, input, chip, switch, date and time picker
  themes. Screens read `context.mc`, not generated Material roles.
- Added the shared UI kit under `lib/core/widgets`: `SoftCard`, `AppSheet`,
  `SectionLabel`, `Pressable`, `GlassIconButton`, `GlassPill`, `TinySwitch`,
  `GlassSurface`, `AppEmptyState`, `SundialNotice`, `FadeThrough`, `SundialPage`,
  `SundialAddButton`, `SundialNavBar`, `SundialSegmented`, `SundialSearchField` and the
  dotted `AppBackground`.
- Replaced the stock shell with a transparent scaffold, paper background, custom
  header, floating nav and companion add button. Ctrl+1..3 and the tag filter
  still work.
- Swept Today, Week, Calendar, Settings, Tags, Shift patterns, Home inventory,
  Shopping, Devices, pairing, MCP, Search and About onto the kit. Entry, shift,
  tag, reminder and household sheets use `showAppSheet`.
- Added `test/visual_kit_test.dart` (theme tokens, kit behaviour, nav selection,
  custom page header, sheet handle) and rendered reference screenshots to
  `docs/screenshots/`.
- Validation: format clean, analyze clean, 90 app tests and 71 core tests pass,
  Linux debug and Android debug APK build.

### v0.7

- Day timeline: 24-hour view in Calendar's Day mode, shifts drawn behind
  entries, all-day chips above it, a now line and per-shift checklists.
- Multi-day timed entries: `endDate` is now valid for timed rows, end instants
  resolve on the end date, and the expander emits each displayed day (including
  overnight tails).
- Recurrence: `skipDates`, `RecurrenceOverride` (moved or time-changed
  occurrences), ordinal weekdays (`1MO`, `-1FR`), negative `BYMONTHDAY` and
  `BYSETPOS`, with JSON round-trip and DST-safe expansion.
- Entry editor: optional end date, skip-this-occurrence toggle and an
  only-this-occurrence mode that writes a recurrence override.
- Shift patterns carry tags and optional commute/wind-down minutes. The global
  tag filter now filters shifts as well as entries. The editor exposes both.
- Per-slot checklists: schema v6 adds `slot_key` to completions, the real v5
  fixture is migrated by assigning legacy ticks to the first slot, and two slots
  on one date keep independent ticks.
- ICS export in `features/export`: read-only VCALENDAR for entries (with RRULE,
  EXDATE and RECURRENCE-ID), multi-day dates and concrete shift blocks.
- ICS import hardening: `EXDATE`, `RECURRENCE-ID` cancellations and moves,
  Windows TZID aliases, vendor-prefixed TZIDs, multi-day timed events and
  update-on-reimport.
- Schema v6 adds `shift_pattern_tag_records`, `commute_minutes`,
  `wind_down_minutes` and the per-slot key. Backup schema 6 exports the new
  fields and table.
- Tests: 98 app/database/widget tests and 82 core tests.
- Validation: format clean, analyze clean, both suites pass, Linux debug and
  Android debug APK build.

### v0.8

- Schema v7 adds `shopping_item_records.position` and `home_purchase_records`,
  with a real v6 fixture (`test/fixtures/schema_v6.sql`) migrated to the current
  schema. Purchase history is written by linked shopping check-offs and manual
  stock increases; unchecking reverses the quantity and removes that history
  row.
- GymMane import in `features/import/gymmane_import.dart`: reads `weeklyPlan`,
  `routines` and `trainAt`, writes read-only weekly Personal blocks, skips
  archived and unknown routines, deduplicates by routine/weekday, and falls back
  to all-day blocks when `trainAt` is missing. The documented input is the JSON
  payload (`gymmane.json`).
- Automatic backups in `features/backup/auto_backup_service.dart`: one JSON copy
  per local day under the app support `backups` folder, rotation to the
  configured count, and manual export unchanged as the canonical path. Wired to
  app start and resume.
- Backup import accepts schema versions 3–8. Missing tables and fields in older
  payloads become empty defaults. App-lock settings (salt, hash, misses,
  blocked-until) are excluded from export, so a restored install starts
  unlocked.
- CSV in `features/export/csv_interchange.dart`: entry export/import with space,
  kind, all-day or timed values, end date, timezone, status, recurrence JSON,
  tags and notes; shopping and inventory export/import with dedupe. Shopping
  groups by the linked home item's category/location, clears bought lines and
  supports move up/down.
- Home tracking: inventory quick ±1 adjustment and a purchase-history sheet;
  a dedicated maintenance page with due/upcoming groups and one-tap completion;
  the low-stock card now states the count as well as the names.
- App lock in `features/app_lock`: PBKDF2 salt/hash in device settings, a PIN pad
  adapted from Streak's `pin_pad.dart`, a two-step setup page, a 30-second
  resume grace and a 30-second lockout after five misses. The About/data
  section documents that the lock is optional and has no recovery code.

- Tests: 121 app/database/widget tests and 82 core tests.
- Validation: format check clean, analyze clean, both suites pass, Linux debug
  and Android debug APK build.

### v0.9

- Schema v8 adds `reminder_records.time_minute` and `remote_snapshot_records`,
  with a real v7 fixture (`test/fixtures/schema_v7.sql`) migrated to the current
  schema. LAN snapshots store the raw read-only payload, are restored on start
  and are pruned for unpaired devices.
- MCP adapter: `plan.range`, `plan.search`, `plan.get`, `work.shifts`,
  `home.inventory`, `tags.list`, `sleep.window`, plus gated `plan.update`,
  `plan.uncomplete`, `plan.delete`, `home.shopping_add` and
  `home.shopping_check`. `initialize` returns `Mcp-Session-Id`; sessions expire
  after an hour, `DELETE /mcp` closes one, and `text/event-stream` clients get
  one SSE message per call. The MCP page lists the surface.
- LAN: the `snapshot` resource returns the compact summary plus spaces, tags,
  the next week of entries and shifts, inventory and shopping. The Devices page
  keeps the last snapshot after a restart and while the peer is offline.
- Work hours and quiet hours: settings, time pickers, aggregate-screen Work
  filtering (deadlines stay visible), and reminder-planner suppression at each
  notification's local fire time. Custom reminder times are stored as
  `time_minute`; the editor and reminder sheet support offsets and times.
- Android notification actions: snooze (10 minutes) and complete. The payload
  carries the occurrence date, so completing one recurring occurrence is
  correct; cold-start actions are handled at bootstrap.

- Tests: 131 app/database/widget tests and 85 core tests.
- Validation: format check clean, analyze clean, both suites pass, Linux debug
  and Android debug APK build.

### v1.0 device verification (in progress)

- 2026-11-09: HUAWEI MAR-LX3A, Android 10 / API 29, debug 0.9.0+9. Full log is
  in git history; the current gate is `docs/device-checklist.md`.
- Fixed: the app-lock gate moved into `MaterialApp.builder`, above the Navigator,
  so Settings and other pushed routes cannot cover the PIN pad. A regression
  test locks, pushes a route, resumes and asserts the gate still covers it.
- Fixed: notification actions use the foreground path (`showsUserInterface`),
  and a resume rebuild cancels only planner-owned IDs so a one-off snooze
  survives. Timezone lookup uses `timeZoneLocation()` and scheduling errors are
  logged.
- Fixed: CSV entry import now uses `hasEntryLike(...)`, matching any live entry
  by title, space, date, all-day flag and minutes, not only earlier CSV rows.
  The same CSV re-imported on the phone reported 0 imported, 7 duplicates and
  left 7 entries.
- Passed on the device: first launch/About, notifications on API 29 (delivery,
  grouping, taps, edit time, custom time, quiet/work suppression, snooze,
  complete), timezone travel, LAN pairing with manual host/port, MCP including
  session `DELETE` and linked inventory, JSON backup/import, and app lock.
- Blocked or failed: the widget needs the user's launcher; OEM battery needs the
  EMUI path; reboot fails because EMUI does not deliver `BOOT_COMPLETED` even
  with the app whitelisted and auto-launch enabled. Opening Sundial rebuilt the
  queue without duplicates.
- Tests: 135 app/database/widget tests and 85 core tests.
- Validation: format check clean (144 files), analyze clean, both suites pass,
  Linux debug and Android debug APK build.

## Known limitations

- The 2026-11-09 real-device run passed install, notifications on API 29,
  timezone, LAN, MCP, backup/CSV and app lock. The Android 13 permission and
  Android 12 exact-alarm paths are N/A on that API 29 phone and are covered by
  the Pixel 9 emulator baseline. The widget and OEM battery checks still need
  the user.
- Reboot rescheduling fails on EMUI 10: the queued alarms are persisted in
  `scheduled_notifications.xml`, but `BOOT_COMPLETED` does not reach the plugin
  receiver after a reboot. A manual launch rebuilds the queue without
  duplicates. This is documented as an OEM limitation, not a pass.
- Automatic backup rotation is implemented and unit-tested; pruning older copies
  was not forced on the device by changing the clock.
- The Android manifest has the plugin boot receiver. A separate
  `TIMEZONE_CHANGED` receiver is not implemented; the app rebuilds the queue on
  resume and after the device zone is re-read.
- The notification channel name is English at the OS level; in-app strings are
  localized.
- Backup import accepts schema versions 3 through 8. Versions 1–2 are rejected
  because they predate timezone-aware entries. Import still replaces the local
  plan rather than merging it.
- Automatic backups run on app start/resume, once per local day. A long-running
  foreground session without a resume does not trigger a new copy.
- GymMane import reads the JSON payload, not the zip container; `planMoves`
  per-date overrides are ignored, and a timed block is one hour because GymMane
  stores no duration.
- Linux file export depends on zenity/kdialog through `file_picker`.
- ICS import still does not support `BYHOUR`/`BYMINUTE`, multiple
  `BYMONTHDAY` values, `EXRULE`, floating time without a TZID default that the
  user can control, or non-IANA zones outside the built-in Windows alias table.
  Unsupported events are reported as skipped.
- Multi-day recurring timed entries have a single end offset; moving one
  occurrence with `RECURRENCE-ID` carries the moved date but not a changed end
  date.
- Shift checklist completions are now keyed by pattern, date and slot. Legacy
  pre-v6 ticks are assigned to the first slot of that date.
- The visual layer follows the references: Nunito, tokens, component themes,
  the shared kit and the floating shell.
- ICS export is shipped. GymMane schedule import is shipped as a read-only
  JSON adapter in v0.8.
- MCP is loopback-only and exposes the full v0.9 tool set behind the write
  switch. Streamable HTTP is one SSE message per call; sessions are in memory
  and `GET /mcp` is rejected.
- LAN snapshots are persisted read-only and restored after a restart; they are
  never merged into the local plan. A companion app's ContentProvider is not
  integrated because no app and authority were specified; the documented JSON
  export is the v0.4 path and the GymMane JSON import is the v0.8 path.
- mDNS depends on the platform daemon (Avahi on Linux, NSD on Android). The
  phone reports "Network discovery is unavailable", so manual host/port is the
  verified fallback. Pairing sessions live in memory and are cancelled by an app
  restart.
- The Android home-screen widget refreshes when the app starts or resumes; it
  is Android-only and has no configuration screen.
- Accessibility is a first pass, not a certified screen-reader or contrast
  audit.
- The app lock has no recovery code; clearing app data is the only reset. The
  lock hash is deliberately absent from backups.
- Work-hours hiding applies to Today, Week and Calendar outside the window.
  Work deadlines stay visible; search and opened entries are never filtered.
- Quiet hours and work hours suppress notifications when the queue is rebuilt;
  Settings rebuilds it immediately. A reminder scheduled before an external
  change can still fire until the next launch/resume rebuild.
- MCP sessions live in memory and expire after one hour. Streamable HTTP is one
  SSE message per call, not a long-lived bidirectional stream; `GET /mcp` is
  rejected.
- Android notification action labels are English at the OS level; buttons are
  Android-only.
- Remote snapshots are display data only and are never merged into the local
  plan. They are pruned when a device is unpaired.
- Release signing is a user-provided keystore step; local release builds fall
  back to the debug key and are not production releases.

## Next three steps

1. Add the Sundial widget on the phone and finish the OEM battery, lock-screen
   and TalkBack passes in `docs/device-checklist.md`.
2. Run the release-signed build sanity check from the same checklist.
3. Tag v1.0 only when the checklist passes and the signed CI release succeeds.

## Commands and results

- `flutter pub get` — ok.
- `dart run build_runner build --force-jit` — ok.
- `flutter gen-l10n` — ok.
- `dart format --line-length 110 --output=none --set-exit-if-changed` — clean
  (143 hand-written Dart files; generated `.g.dart` and ARB outputs excluded,
  matching CI).
- `flutter analyze --no-fatal-infos` — no issues.
- `flutter test` — 135 passed (database, migrations v1→v8, timezone, calendar,
  tags, reminders and custom times, backup and pairing-secret exclusion, shift
  editor and checklists, home inventory and purchase history, shopping grouping,
  app lock and the pushed-route regression, ICS, CSV including same-plan
  dedupe, GymMane import, companion import, pairing crypto, certificates, TLS
  pinning, replay rejection, MCP tools/sessions/SSE, sync orchestration and
  snapshot persistence, search, widget data, notification actions, l10n
  enforcement and widget flows).
- `(cd packages/sundial_core && dart test)` — 85 passed (recurrence including
  constant-time ordinals, expansion, shifts, timezones, local windows, sleep).
- `flutter build linux --debug` — ok, including the Bonsoir plugin.
- `flutter build linux --release` — ok.
- `flutter build apk --debug` — ok with Java 21 and core library desugaring.
- `flutter build apk --release --split-per-abi` — ok for armeabi-v7a, arm64-v8a
  and x86_64 with the local debug-key fallback; CI requires the real keystore.
- Linux launch with isolated `XDG_DATA_HOME` — starts and stays up.
- Pixel 9 emulator (debug 0.5.0): app launch, entry creation, notification
  permission, exact-alarm access, two grouped reminders delivered, timezone
  travel moved 9:00 AM Bogota to 3:00 PM Madrid, reboot kept the entry and
  rescheduled both reminders; the 10-minute reminder fired after advancing the
  clock. `dumpsys alarm` showed exact alarms after reboot.
- Huawei MAR-LX3A (debug 0.9.0+9, Android 10): the 2026-11-09 result table and
  fixed defects are in git history. The final APK was rebuilt and reinstalled;
  the preserved plan launched normally.

- Finance v2 (2026-12-14): full 200-asset catalog (161 fiat / 35 crypto / 4 metals from
  Frankfurter v2) with per-asset exponents (COP 0 decimals), live grouped currency
  inputs, kind-aware account editor (card terms + crypto wallet metadata), credit-card
  statement summary and Pay card transfer sheet, crypto wallet detail card, hub "+"
  action chooser, Manage exchange rates page (animated refresh, stored rates, clear,
  manual rates), fixed Frankfurter single-object response parsing. Schema v23; app
  tests 921 passed, core 192 passed; device pass recorded in `docs/device-run-2026-12-14.md`.

- Security audit remediation and cleanup (2026-12-15): pairing protocol 6 with
  verification codes and mutual TLS, inbound sync setting allowlist and row/clock
  validation, backup/import resource limits with auto-backup plan-only fallback,
  complete delete-all wipe, private-IPv4 discovery probing, per-feature sync
  switch, localized notification/sync/import errors, and removal of the legacy
  `/sundial/v1/query` endpoint and `remote_snapshot_records` table (schema v24).
  App tests 949 passed, core 192 passed, analyzer/format clean.


- Liquid Glass material pass (2026-12-18): design-review rework of the shipped
  style. New light periwinkle / dark midnight `LiquidTokens` (contrast-checked,
  no excepted pairs), rebuilt `SundialGlassSpec` + `GlassSurface` (gradient wash,
  directional rim, top sheen, Crystal prism fringe, no dark bevel, dim off),
  calm aurora environment with no dot grid, `LiquidCard` card stock for content
  (task cards, SoftCard, empty states, journal tiles), glass kept for chrome
  (header, dock, sidebar, sheets, menus, buttons, fields, chips). Fixed the
  Flutter-fork `BoxDecoration` color-over-gradient quirk that hid the sidebar
  selection and Aero segments, Plan month opacity ghosting, empty states and
  Journal quick-capture clipping, dark checkbox rail, app-icon tile contrast and
  the header glow. Tests updated; analyzer clean; app tests 1000 passed (one
  unrelated identity timeout under load, passes alone); device pass in
  `docs/device-run-2026-12-18.md`; desktop flatpak rebuilt from the tree and
  launched on Impeller OpenGLESSDF, wide layout checked in the 2560×1600
  renders.

- Statistics settings and filtered reports (2026-12-19): Stats removed from the
  main navigation, Settings owns the direct "Open statistics" row and the
  persistent "Show stats in the mobile bottom bar" toggle (five phone slots by
  default, six with Stats before Finance). `ReportFilter` + `ReportBuilder`
  unify the Stats screen and PDF/CSV writers: reports include every activity
  occurrence plus undated completions and tracked sessions, filtered by
  Spaces / Jobs / People / Home / Projects (OR inside a dimension, AND across
  them). Detailed PDF/CSV list all activities with status; the summary group
  counts reconcile including undated completions. Host suite 1008 passed (two
  environment-only Linux audio-player tests fail); new on-device integration
  `reporting_device_test.dart` 3/3 and live MAR-LX3A pass in
  `docs/device-run-2026-12-19.md`, including real Downloads PDF/CSV export,
  restart persistence, toggle-off reset and original phone data restore.

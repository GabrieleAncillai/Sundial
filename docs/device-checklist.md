# Android device checklist

**Latest verification:** 2026-12-24 — Sundial 5 release QA on MAR-LX3A with a
debug build of the v5 tree: Finance integration suite 10/10, app sanity suite
6/6, Linux desktop 16/16, unit 1001 and core 192 passed, plus an upgrade-data
check over the existing v24 database. Details in
`docs/device-run-2026-12-24.md`.

This is the release gate. Run it on the real Android device with a debug or
signed release build, and record the date, build version, result and one line of
evidence for each item.

Target: HUAWEI MAR-LX3A, Android 10 / API 29 (EMUI). API 29 predates the Android
12 exact-alarm and Android 13 notification runtime permissions, so those two
matrix items are **N/A** on this phone, not passes. The Pixel 9 emulator
baseline at the end of this file covers those paths.

The current build under test is `3.0.0+13` with application id
`app.sundial.Sundial`. The 2026-11-26 interactive pass was on the v1 build; the
release-signed v3 build still needs the checks below.

## Latest verification

**Pending device check (2026-12-30):** run
`integration_test/receipt_ocr_device_test.dart` on a device for the PaddleOCR
PP-OCRv6 replacement and then the 20-receipt gate. The ML Kit smoke recorded on
2026-12-14 below is historical.

2026-12-24: Sundial 5 release QA. Finance integration suite 10/10 (hub, ledger,
transfers, credit card, recurring, Today obligations, FX, capture, hide
balances), app sanity 6/6 (phone shell and Spaces shelf, Stats toggle and
desktop rail, Appearance without Liquid Glass, journal v2, midnight rollover,
backup round-trip and delete-all finance), Linux desktop 16/16, unit 1001 and
core 192 passed, analyzer clean. Existing v24 phone data opened cleanly on the
v5 build. Details in [device-run-2026-12-24.md](device-run-2026-12-24.md).

2026-12-19: Stats moved from the main navigation into Settings, with a direct
open row and a toggle that restores the optional mobile bottom-bar slot on any
layout. Reports now list every completed activity (including undated
completions) and tracked sessions under Spaces / Jobs / People / Home / Projects
filters, with one builder feeding the screen and PDF/CSV exports. Host suite
1008 passed (two pre-existing Linux audio-player tests fail in this
environment); on-device integration `reporting_device_test.dart` 3/3 and live
MAR-LX3A pass including real Downloads export, toggle persistence and data
restore. Details in [device-run-2026-12-19.md](device-run-2026-12-19.md).

2026-12-14: Finance capture on the HUAWEI device — on-device ML Kit OCR, review prefills, save to the ledger and the telemetry wire check (no Google endpoints during OCR) all passed on the debug build; the 20-real-receipt accuracy gate awaits the user's receipts. Details are in [device-run-2026-12-14.md](device-run-2026-12-14.md). A same-day v2 pass also verified the v23 migration over existing data, the hub "+" chooser, crypto wallet creation and conversion, Manage exchange rates with the refresh spinner, COP→USD totals, and the credit-card statement summary.

2026-12-10: the full ten-case v4 suite passed on the HUAWEI device (1:00),
including the new Done-today and finish-decision flows. Details are in
[device-run-2026-12-10.md](device-run-2026-12-10.md).

2026-12-09: full v4 certification on the HUAWEI device. The integration suite
`integration_test/v4_device_test.dart` passed 8/8 on the phone (journal, due
dates, tracked sessions, all-day rail, completed entries, priority order,
backup), and the seeded live app covered schema v20, the MCP endpoint (70 tools,
journal/time/plan writes) and LAN presence/rebind against a Fedora peer. Details
are in [device-run-2026-12-09.md](device-run-2026-12-09.md).

2026-12-07: LAN presence and reconnect pass on the HUAWEI device with a
Fedora host peer. mDNS resolved the peer in Nearby, pairing completed, the
connection pill followed online/offline state, and an entry created on the peer
while the phone's Wi-Fi was off arrived automatically when Wi-Fi returned. A
true Wi-Fi A → B SSID switch is still open. Details and captures are in
`docs/progress.md` (`build/device-tests/43`–`51`).

2026-11-26: full interactive pass on the HUAWEI device, plus the code fixes and
regression tests listed in
[device-run-2026-11-26.md](device-run-2026-11-26.md). The pass covered entries,
time tracking, shifts, jobs, projects, homes, habits, tags, inventory, shopping,
gadgets, search, stats, calendar, ICS, CSV, GymMane and companion import,
backup/restore, delete-all, Devices, MCP, settings, notification delivery/actions
and timezone travel. It did not repeat the two-device sync pass, configure the
widget, or run the OEM battery, Doze, lock-screen, TalkBack or reboot checks.

Earlier runs (2026-11-09 and 2026-11-24) are in git history. Their open findings
are carried forward below; do not treat an old PASS as a current one.

## Install and first launch

- [ ] Install the arm64 APK (or `flutter install` for a debug build).
- [ ] The app opens offline, with Personal, Work and Home and no sample entries.
- [ ] The About screen shows the build version, GPL-3.0-only and the InlitX
      attribution.
- [ ] The backup directory and the Settings → Data rows point at a writable
      location on the device.

## Notifications

- [x] Create an entry 10 minutes in the future with a 5-minute reminder. Lock
      the screen. The reminder arrives on time. (2026-11-26)
- [x] Create a second reminder on the same entry and verify both arrive.
- [x] Tap the notification while the app is closed; the entry editor opens.
- [x] Tap the notification while the app is open; no duplicate screen stack.
- [x] Edit the entry time, then verify the old alarm is gone and the new time is
      scheduled.
- [x] Add an "at a time" reminder and verify it fires on the occurrence day at
      that local time.
- [x] Enable quiet hours around the reminder time and verify it is suppressed
      after the next queue rebuild.
- [x] Enable work hours and create a Work reminder outside them; verify it is
      suppressed while the task remains visible as a deadline if it is.
- [x] Use the notification's Snooze action; it fires again about ten minutes
      later. Use Complete and verify the entry or one occurrence is done.
      (2026-11-26)
- [ ] Android 13+: grant the notification permission after a fresh install, and
      deny it once to confirm the app explains the consequence. The emulator
      baseline covers this.
- [ ] Android 12+: exercise the exact-alarm special access flow. The emulator
      baseline covers this.

## Reboot

- [ ] **FAIL on EMUI 10; decision needed.** With reminders queued, reboot
      without opening the app. The queued alarms remain in
      `scheduled_notifications.xml`, but the process does not start, no alarm is
      registered and no reminder fires. EMUI does not deliver `BOOT_COMPLETED`
      to the app. Choose one:
      - (a) accept the limitation and document "open the app once after a
        reboot";
      - (b) schedule a manufacturer-agnostic bootstrap (WorkManager or a
        first-launch rebuild) before v1.0.
- [x] Open the app after reboot and confirm the queue rebuilds without
      duplicates.

## Timezone change

- [x] Create a timed entry anchored in `Europe/Madrid`, and an all-day birthday
      on the same date.
- [x] Change the device timezone to `America/New_York`. Open or resume Sundial.
- [x] The timed entry moves by the expected offset; the all-day birthday stays
      on the same date.
- [x] Change the timezone back and verify the timed entry returns.
- [x] Schedule a reminder, change the timezone, resume the app, and confirm the
      reminder is still scheduled for the same absolute moment.
- [x] Enable work and quiet hours, then repeat the timezone change. The windows
      are evaluated in the new device zone after the resume rebuild.

## Backup and import

- [x] Export a backup, change or delete an entry, import the backup, and verify
      the original state returns.
- [x] Pair the devices, export a backup, and import it into a fresh install.
      The pairing is not restored and both devices still open normally.
- [x] Enable automatic local backups, background and resume Sundial, and confirm
      a `sundial-auto-*.json` file exists in the app support `backups` folder
      (use `adb shell run-as` on a debug build).
- [ ] Change the copy count, let several days pass or adjust the clock, and
      confirm older copies are removed. Not forced yet.
- [x] Import a GymMane `gymmane.json` backup and confirm the weekly blocks are
      read-only. A backup without `trainAt` must produce all-day blocks.
- [x] Export and re-import entries CSV without duplicating rows. Shopping and
      inventory CSV are covered by the unit round-trip test; they were not
      re-run on the device.
- [ ] Verify the exported file is non-zero before relying on it. One manual
      export wrote a 0-byte file while reporting success; the next exports were
      correct. This is an upstream `file_picker`/SAF limitation.

## LAN discovery, pairing and replica sync

Use two physical devices, or one device plus the Linux desktop. Manual host/port
is the supported fallback when the phone reports "Network discovery is
unavailable".

- [x] Both devices run the same protocol (currently 5) and the same username.
- [x] Nearby devices shows an animated search state and resolves the desktop
      over IPv4, not the IPv6 link-local address. (2026-12-07: the phone
      resolved `FedoraPeer` at `172.16.20.53:46000`.)
- [x] A pairing request from the phone reaches the desktop's approval card.
- [ ] Approve the request on the desktop with the desktop PIN and verify the
      six-digit code matches on both screens.
- [ ] On B, choose "Use A's plan", enter B's PIN. B reports that a backup was
      written, identity/pairing/device-local settings are intact, and A's
      entries, shifts and home rows appear in B's normal screens.
- [x] A's plan is unchanged by the replacement. (2026-12-07: the Fedora
      peer adopted the phone's plan through the headless replacement path; the
      phone's entries and pairing stayed intact.)
- [ ] Create an entry on B and pull on A; it appears. Edit different fields on
      both while offline, then pull both ways; both edits survive.
- [ ] Delete a row on A and pull on B; it disappears. Edit that row on B before
      pulling the delete; the newer edit restores it on both.
- [ ] Complete the same occurrence on both devices; one completion row remains
      and both show it done.
- [ ] Close B, add data on A, reopen B; B catches up on start. Turn A off; B
      still opens and edits, and its Devices card shows A's error.
- [ ] Try "Replace this device from A" with the wrong PIN; it is refused and B's
      plan is unchanged.
- [ ] With three devices, pair A–B, A–C and B–C. A change on A reaches C only
      after A–C is paired; B does not relay it. The Devices page lists the
      known-but-not-paired device with a pair action.
- [ ] Unpair one link and verify the missing-link behavior; pair again and
      verify the device catches up.
- [x] With online on and the app open, disable Wi-Fi so no private IPv4
      remains. Within one 15-second check the LAN endpoint moves to the same
      port on loopback, and mDNS stops advertising an `ip4`. Re-enable Wi-Fi;
      the endpoint returns to the LAN address, mDNS advertises it again, and
      `/sundial/v1/info` answers without a restart. A cold start with online
      already on also binds the same port (verified 2026-12-06 on the MAR-LX3A;
      see `docs/progress.md`).
- [x] The paired card shows **Online** while the peer is reachable, flips to
      **Offline** within about a minute after the peer goes away, and returns
      to Online within about 30 seconds of it coming back. (2026-12-07: Offline
      and “Waiting for a LAN address” within 30 seconds of Wi-Fi disable;
      Online within 45 seconds of re-enable.)
- [x] The connection-details sheet shows the peer address, a recent “last
      found on this network” and “last connection check”, and updates while it
      is open. (2026-12-07: the sheet showed Online, address, last contact,
      last check, last sync, error state and discovery availability.)
- [ ] Keep both devices open and switch one from Wi-Fi A to Wi-Fi B (or a
      phone hotspot) without restarting the app. The moved device shows
      “Reconnecting after a network change”; both Devices pages return to
      Online without a manual refresh. A change made on either device arrives
      within a minute, and the stale address is replaced by the discovered one.
      Switch back and confirm the same.
- [x] Turn Wi-Fi off on the phone, create an entry on the desktop peer, then
      turn Wi-Fi on. Within about 30 seconds of the card returning to Online,
      the phone has the new entry without tapping Refresh. (2026-12-07: the
      queued `Created while the phone was offline` entry appeared on Today.)

The old `/sundial/v1/query` snapshot endpoint and `remote_snapshot_records` table
were removed in schema v24; sync uses replica pages only.

## Context and project images

Prerequisite: both devices run the same build. A protocol-3 peer is refused with
the "needs a Sundial update" message. Use the existing context/project editor;
there is no new picker.

- [ ] Add or change a context image on the desktop, then pull on the phone. The
      image appears in the phone's context card and detail page, sourced from
      the phone's own `media/cache/<sha256>.png`, not the desktop path.
- [ ] Do the same for a project image.
- [ ] Replace the image on the desktop and pull on the phone. The phone shows
      the new picture; while the fetch is pending the card shows the icon
      fallback, never the old picture.
- [ ] Remove the image on the desktop and pull on the phone. The phone falls
      back to icon and color; the old cache file may remain on disk.
- [ ] Turn the phone's Wi-Fi off, change or remove the image on the desktop,
      turn Wi-Fi on, and pull. The phone converges without user action.
- [ ] Stop the desktop while the phone still needs an image. The row is already
      editable and the phone shows the icon fallback; a later pull retries and
      fetches the image. The Devices card may show a media error until then.
- [ ] On the phone, open Devices and replace its plan from the desktop after
      choosing a PIN. Context and project images are present after the
      replacement, and identity/pairing still work.
- [ ] Repeat the replacement with the desktop's media cache removed. The
      replacement aborts before clearing the phone and the phone's plan is
      unchanged.
- [ ] Delete all data on the phone and confirm contexts/projects and
      `media/cache` are gone, then restore a v15 backup and confirm images and
      ids return.
- [ ] Import a v14 backup (no `imageMediaId`) and confirm ids are computed and
      images still show and sync.

## MCP

- [ ] Enable the MCP endpoint and allow write tools.
- [ ] From the same machine, complete `initialize`, send
      `notifications/initialized`, then call `tools/list` with the bearer token,
      `Mcp-Session-Id` and `MCP-Protocol-Version: 2025-06-18`.
- [ ] Confirm invalid/missing session and protocol headers are rejected,
      `DELETE /mcp` terminates the session, and the next call returns 404.
- [ ] Confirm a hostile `Origin` is rejected and a request without the token is
      rejected.
- [ ] Exercise `plan.today`, `plan.range`, `plan.search`, `work.next_shifts`,
      `home.inventory`, `stats.summary` and `data.export`.
- [ ] `plan.create` honors the planning timezone and default reminders and is
      visible in the app; `plan.update` with `scope=occurrence` completes one
      date without moving the series anchor.
- [ ] `home.shopping_add` then `home.shopping_check` updates the linked
      inventory variant; an unknown id fails instead of reporting success.
- [ ] Disable the endpoint and verify the port is closed.

## Human-only checks

These cannot be completed by an agent on the device. Record the result even when
the result is "accepted limitation".

### OEM battery killer over a real idle window

- [ ] Settings > Battery > App launch > Sundial > Manage manually, with
      auto-launch, secondary launch and run in background all ON.
- [ ] Create a reminder 90 minutes out, unplug, lock the screen and leave the
      phone untouched for two hours. The notification arrives within 60 seconds
      of its scheduled time.
- [ ] Optionally repeat with the three toggles OFF and record the result as
      information, not a failure.

### Reboot

- [ ] Record the decision from the Reboot section above in
      [full-docs.md](full-docs.md) and the progress log.

### Real network transitions

- [ ] While paired and synced, walk out of range for five minutes and return.
- [ ] Sync a change made in the meantime on the desktop; confirm it arrives
      without opening the Devices page.
- [ ] On a foreign network (hotel or guest Wi-Fi with client isolation), confirm
      the app still opens and edits locally, and that Devices reports the peer as
      unreachable rather than crashing or retrying forever.
- [ ] Move between two home/office networks where the peer is reachable on
      both. Sync recovers without reopening the app or toggling the online
      switch.

### Linux desktop close

- [ ] With the Aero background animating, close the Flatpak or AppImage with the
      title-bar X. The app exits with status 0, and `coredumpctl list` shows no
      new SIGSEGV entry for `sundial`. The close may pause for up to about 1 s
      while the last frame is rasterized by `SundialExitGuard`.
- [ ] Repeat with the Classic style and with a settings route open. Both close
      cleanly.

### Lock screen and heads-up presentation

- [ ] With the screen locked, trigger a task reminder and a shift reminder.
- [ ] Observe presence on the lock screen, title/body truncation, grouping when
      two are pending, sound and vibration, and whether tapping opens the right
      entry.
- [ ] Trigger one during quiet hours to confirm silence, and one outside them.

### TalkBack usability

- [ ] Settings > Accessibility > TalkBack on.
- [ ] Navigate Today, Plan, Calendar month, open and save an entry, complete a
      task and open a shift checklist.
- [ ] Record anywhere focus order, labels or custom actions are wrong.

### Home-screen widget

- [ ] Long-press the home screen, add the Sundial widget, and resize it small
      and large. It shows today's plan and the next shift.
- [ ] Tap the widget; Sundial opens.
- [ ] Change today's plan in the app, resume, and confirm the widget updates.
- [ ] Reboot and confirm what the widget shows before the app is opened (expect
      stale or blank, consistent with the reboot limitation).

### Release-signed build sanity

- [ ] Export a backup from the debug build and copy it off the phone.
- [ ] Uninstall, install the release-signed APK, restore the backup.
- [ ] Confirm the restore is complete, then spot-check reminders and LAN
      pairing.
- [ ] Until this passes, do not call the APK a production release.

### Post-run data review

- [ ] Compare the phone's plan with the backup the run wrote.
- [ ] Restore your own backup if you would rather not keep the test plan.
- [ ] Confirm identity and pairing records still behave as expected.

## Appearance and Aero 2.0

- [ ] Open Settings → Appearance and confirm the separate **Style**
      (Classic/Aero) and **Brightness** (System/Light/Dark) rows.
- [ ] Switch Classic → Aero in light and dark. Confirm the sky, glass chrome,
      glossy cards, nav pill, progress and original sundial mark render.
- [ ] On a 360 dp phone, confirm the six-tab bar drops its labels, shows the
      larger icons, and keeps the selected lens inside the glass shelf at Today
      and the last tab. Long-press a tab and confirm its tooltip label appears.
- [ ] On a 430 dp phone (or resize a desktop window above the 60 dp slot
      breakpoint), confirm labels return and "Estadísticas" stays inside the
      selected lens.
- [ ] Leave the Aero background running for several minutes and confirm the sky
      and bokeh loop does not visibly jump.
- [ ] Scroll a long Today list and the month/week Plan at 360 dp. Check the Aero
      text remains readable over the environment.
- [ ] Turn Performance mode on. Confirm blur, bubbles and gloss transitions
      stop while selected states remain visible.
- [ ] Select OLED black with Aero. Confirm the app resolves to the dark Aero
      surface and stays readable.
- [ ] Rotate or reopen the app and confirm the selected style and brightness
      survive a restart.

## Launcher icon

- [ ] Settings → Appearance shows the **App icon** row with Azure Noon and
      Midnight Meridian previews. Confirm the selected card has the accent ring
      and check badge.
- [ ] Switch Azure Noon → Midnight Meridian and back. Confirm the launcher entry
      is replaced with the matching icon and the app still opens. If the
      launcher caches the old icon, restart the launcher and check again.
- [ ] Force-stop and reopen the app. Confirm the stored choice is re-applied.
- [ ] On Android 13+, enable themed icons and confirm the monochrome sundial
      layer is used instead of the colour icon.
- [ ] Back up, clear app data and restore. Confirm the backup does not carry the
      launcher choice and the default Azure Noon alias comes back.
- [ ] Place the icon at 48, 32 and 24 px on light and dark home screens under a
      circle and a rounded-square mask. Confirm the sun stays inside the mask
      and the gnomon remains readable.

## Interaction sounds

- [ ] Settings → Sound: turn interaction sounds on and confirm the switch cues.
- [ ] Switch between Soft and Aero and confirm each pack previews after the
      change.
- [ ] Open Sound library and preview every group. Confirm each cue is distinct
      and the Soft pack is noticeably quieter.
- [ ] Complete a task on Today and reopen it. Confirm the completion and undo
      cues differ from the toggle cues.
- [ ] Tick a shift checklist item, a habit, and a shopping line. Confirm the
      check cue, then the uncheck cue when each is reversed.
- [ ] Start, pause and finish a tracked task. Confirm the three timer cues
      differ.
- [ ] Switch tabs, open and close a sheet, change a segmented control and use a
      page back button. Confirm the navigation, open, back and select cues.
- [ ] Relaunch the app with sounds already on and tap immediately. Confirm the
      first cue is not delayed by loading.
- [ ] Enable silent mode / Do Not Disturb and confirm interaction cues follow the
      device's sonification policy.

## Emulator baseline (already verified)

On 2026-11-09, on a Pixel 9 emulator (Google Play image) with a debug build of
0.5.0:

- The app launched and persisted Personal/Work/Home data.
- Creating an entry requested the Android 13+ notification permission and then
  opened the exact-alarm special access screen. Enabling it made the reminders
  exact.
- Two default reminders (1 hour and 10 minutes before) were delivered as a
  grouped notification at the scheduled minute.
- Changing the device timezone from America/Bogota to Europe/Madrid moved the
  timed entry from 9:00 AM to 3:00 PM. All-day dates are covered by the widget
  and unit tests; the emulator run had no all-day entry.
- Rebooting the emulator kept the entry, and the app rebuilt the reminder queue:
  both reminders were present in `dumpsys alarm` after boot, and the 10-minute
  reminder fired after the clock was advanced.
- The release APK also builds split per ABI and the Linux release bundle builds.

## Report

Record for each failure:

- device model and Android version;
- build version and whether it is debug or signed release;
- exact steps;
- expected and actual behavior;
- whether the failure reproduces after a cold start.

Do not tag v1.0 until every notification, reboot, battery, timezone and release
item has a result, even if the result is "not reliable in this OEM's battery
saver".

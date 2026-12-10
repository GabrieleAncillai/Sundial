# Device run — 2026-12-09: v4 certification

Physical-device certification of every feature and fix landed after the Sundial 3
tag (`v3..HEAD` at `d51095e`). The pass has two halves: an integration suite of
real Flutter widget flows rendered by the phone's own engine, and a live-app run
against the real sqlite file with the MCP endpoint and a LAN peer.

**Result: every v4 item passes on the device.** No application defects were
found in the v4 surface. The only failures were in the test harness itself and
are fixed here.

## Device and build

| Item | Value |
|---|---|
| Android device | HUAWEI MAR-LX3A (P30 Lite), EMUI 10 |
| Android | 10 / API 29 |
| Build | `3.0.0+13` debug, application id `app.sundial.Sundial` |
| Tree | `main` at `d51095e`, plus the uncommitted `integration_test/v4_device_test.dart` and its `integration_test` dev dependency |
| Plan | Seeded by `tool/device_seed/main.dart` for the live pass; the integration suite uses a fresh in-memory database per test |
| MCP | Loopback `:8765`, reached from the host through `adb forward` |
| LAN peer | Fedora 44 host, headless `tool/device_peer` (`FedoraV4`), same build |

The version constant still reads 3 and the About screen says "Version 3"; the v4
version bump and CHANGELOG entry are release work that has not been done yet.

## What v4 adds (v3..HEAD)

| Area | Change | Commit |
|---|---|---|
| Journal | Dated memories tab: quick capture, editor with body/place/space/tags/amount/currency, month timeline, "on this day", filters, random memory, insights, global search, 8 `journal.*` MCP tools, schema v18 | `3c7b138`, `f4c6cda`, `2beb9a7` |
| Due dates | Optional entry due date (schema v19): editor field and clear action, due-today/overdue cues, Today due count, recurring offset, backup/CSV/MCP | `bef8316`, `f4c6cda`, `f6e6d5e` |
| Time tracking | Correctable sessions (schema v20): `edited_at`, session list with edit/delete, `time.start`/`stop`/`finish` with explicit `at`, `time.session.add`/`update`/`delete`, `plan.update` advertises `spaceId` | `f4c6cda` |
| Plan day | All-day wheel replaced by a single-row chip rail; completed chips sort last | `d452728` |
| Week/Day | Completed entries remain visible, struck through, with a check | `f14a101` |
| Today | Merged list ordered by effective priority; completed tasks sink | `37c975f` |
| LAN sync | Peer presence pills, connection-details sheet, discovery rebind after a network change, queued catch-up | `6fd0a0a` |
| MCP | `plan.create`/`plan.update` accept `title` and `notes` | `f6e6d5e` |
| About | Real app logo instead of the placeholder | `2fba82d` |
| Linux | UI sounds fall back to `paplay` when `aplay` is absent (Flatpak) | `fce4a32` |
| Locales | New strings for every surface above (EN/ES) | `2beb9a7` |

## Integration suite on the device

`flutter test integration_test/v4_device_test.dart -d AGT4C19927008848`

```
00:57 +8: All tests passed!
```

> **Follow-up:** two more cases were added after this run — "Done today lists an
> undated completion with its time" and "finishing a running task asks, completes
> and keeps the session". The full ten-case suite passed on the same phone on
> 2026-12-10; see [device-run-2026-12-10.md](device-run-2026-12-10.md). The eight
> flows below were all executed on the MAR-LX3A.

| Test | Flow exercised | Result |
|---|---|---|
| `journal quick capture, on this day, insights and month navigation` | Quick capture writes a row; ON THIS DAY pulls last year; space and tag filters; month back/forward and Jump to today; insights totals; random memory opens the editor | PASS |
| `journal editor stores date, place, amount, space and tags` | Add, edit, delete a memory; Yesterday; place, amount, currency, body, space, tag | PASS |
| `due dates surface, count and clear from Today` | Due today/Overdue/Due tomorrow labels and count; clear the due date in the editor and persist null; add a date through the picker (Dec 20) | PASS |
| `Today orders priorities and sinks completed tasks` | High undated above Medium dated above Low; done task last | PASS |
| `tracked sessions correct a note and delete` | Timer chip opens the session sheet; edit note sets `editedAt`; delete removes the row; empty state returns | PASS |
| `the Plan day all-day rail stays one row and opens chips` | No wheel; one row under 50 dp; six chips plus a completed chip last; chip opens the entry; horizontal fling | PASS |
| `completed entries stay visible in Week and Day` | Completed all-day and timed entries appear in both modes; timed block is struck through | PASS |
| `backup round-trips journal, due dates and corrected sessions` | Backup JSON carries `journalEntries`, `dueDate` and the session note/`editedAt`; restore into a fresh database | PASS |

### Harness fixes made during this pass

- The suite did not override `notificationServiceProvider`, which throws unless
  overridden. Any save path that reschedules reminders wrote the row and then
  failed with a "could not save" snackbar, leaving the editor open. The harness
  now supplies an uninitialised `NotificationService` (all schedule calls no-op)
  with `ensurePermissions` stubbed.
- `find.byTooltip` anchors on a zero-size layout surrogate, so taps landed on
  the sheet instead of the clear button. The harness now taps the enclosing
  `IconButton` and scrolls targets into the sheet's clipped viewport, unfocusing
  the title field first (it auto-focuses, so the IME clips the bottom of the
  sheet).

## Live app: real sqlite, MCP and LAN

Seeded build, real `files/sundial.sqlite`:

| Check | Evidence | Result |
|---|---|---|
| Schema | `pragma user_version` = 20 on the live file; `journal_entry_records`, `journal_entry_tag_records` present | PASS |
| Upgrade from the v3 plan | The v4 build opened the existing 18-task plan (`02-migrated-today.png`); no migration error, no reset | PASS |
| Journal UI | `journal.create` over MCP appeared in the tab with body, place and amount (`86`/live capture `Certified on the phone`, €4.25, Living room); quick capture, on-this-day and insights exercised earlier in `04`–`24` | PASS |
| Insights | Tag bars, per-currency spending (USD 65.00 / €20.50), weekday and month histograms (`13`, `14`) | PASS |
| Due dates | `plan.create` with `dueDate` 2026-12-12 returned it on `plan.get`; the card shows High, Due Dec 12 and the red Overdue rail on the overdue row (`27`, `42`) | PASS |
| Tracked sessions | `time.start`/`time.stop` with explicit `at` recorded 1800 s with `edited_at` set; `time.session.add` created a manual 45-minute session, `time.session.update` changed the note, `time.session.delete` removed it; the card chip reads `00:30:00` | PASS |
| Plan day rail | Six long all-day chips in one row, hour lane visible; completed chip last with strike (`47`–`50`) | PASS |
| Week/Day completed | Completed timed block visible and struck through (`55b`); Week card shows completed rows (`51`) | PASS |
| Priority order | High undated above Medium dated above Low, done last (`03`, `42`) | PASS |
| MCP surface | `initialize` → `tools/list` = 70 tools (31 read, 39 writes) with `application/json`; 8 `journal.*` and 7 `time.*` tools present | PASS |
| MCP title/notes | `plan.create` with notes → `plan.get` returned them; `plan.update` rewrote title and notes; `plan.delete` removed the row | PASS |
| MCP `spaceId` | `plan.update` moved the entry from Home to Personal; `plan.today` and sqlite show `space_id = personal` | PASS |
| LAN presence | `FedoraV4` Online with last seen/last synced; flipped Offline with the sync error while the peer was down, then back Online and synced on recovery (`74`, `80`, `81`) | PASS |
| Network rebind | With Wi-Fi off the local card shows "Waiting for a LAN address" and the peer Offline (`83`); with Wi-Fi on the address returns at `172.16.20.38:37063` and the peer is Online, last synced 19:18 (`84`, `85`) | PASS |
| Replica sync | Headless peer pulled 42 → 43 entries; the source replacement dialog, completion and post-replacement Devices page are captured (`76`–`79`) | PASS |
| About | Real sun logo, "Version 3", GPL-3.0-only, InlitX attribution (`86-about-v4.png`) | PASS |
| Sounds | Android cues exercised through the UI; the Linux `paplay` fallback is covered by `test/sound_service_test.dart` (12 tests) | PASS (Linux path by test only) |

### Automated gates re-run

- `flutter test test/` → 668 tests pass.
- `dart test` in `packages/sundial_core` → 127 tests pass.
- `dart analyze integration_test/v4_device_test.dart` clean; formatter clean.

## Notes and open items

- **EMUI launch flake.** `flutter test` intermittently aborts with
  `Error waiting for a debug connection: The log reader stopped unexpectedly`
  right after installing the APK. The app itself starts fine; retrying the same
  command succeeds. It hit 2 of 5 launches in this pass.
- **Version.** `pubspec.yaml`, the generated version constant, the CHANGELOG and
  the tag are still at Sundial 3. v4 needs `4.0.0+<build>`, a CHANGELOG section
  and a `v4` tag before release.
- **True SSID switch.** The rebind was exercised with a real Wi-Fi off/on socket
  move. Switching between two Wi-Fi networks without restarting the app remains
  the user's router-level check.
- **Human-only checks** (OEM battery, lock screen, TalkBack, widget, reboot)
  remain on `docs/device-checklist.md`; nothing in this pass changes them.
- Evidence captures: `build/device-tests/v4/*.png` (numbered) plus
  `86-about-v4.png` from this run.

## Report standard

Each failure in a future run must record device model, Android version, build
version and debug/release, exact steps, expected vs actual behavior, and whether
it reproduces after a cold start.

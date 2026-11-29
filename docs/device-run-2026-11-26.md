# Device run and pre-distribution sanity pass — 2026-11-26

Full interactive pass over the shipped feature surface on a physical Android
device, plus the code audit and regression tests behind it. The goal was to
find real bugs before the distribution step, not to re-prove the automated
suite. Test data was disposable; a schema-16 backup was exported before the
destructive checks and restored afterwards.

## Device and build

| Item | Value |
|---|---|
| Device | HUAWEI MAR-LX3A (P30 Lite), EMUI 10 |
| Android | 10 / API 29 |
| Build | `0.9.0+9`, debug APK, `io.github.sundial` |
| Timezone | `America/Caracas` (changed to `Europe/Madrid` and back during the run) |
| Network | USB; MCP was exercised over an adb-forwarded loopback only. No network feature was required for any planner action |
| Data at the end | Restored from a 58.1 kB schema-16 backup: 30 entry rows (including tombstones), 8 tag rows, 3 spaces, 3 contexts, 2 projects, 2 shift patterns, 1 checklist item, 2 home items, 2 clock sessions, 19 settings rows; no pairing identity, which delete-all removed and the plan restore deliberately does not recreate |
| Backup artifacts | `/sdcard/Download/sundial-backup-20261126.json` kept as the restore point; temporary audit exports removed |

## Gate results after the pass

| Gate | Result |
|---|---|
| `flutter analyze --no-fatal-infos` | Pass, no issues |
| `flutter test` | Pass, 471 tests |
| `(cd packages/sundial_core && dart test)` | Pass, 115 tests |
| Format check (CI command, generated files excluded) | Pass, 268 files, 0 changed |
| `flutter build linux --debug` | Pass |
| `flutter build apk --debug` | Pass |

## On-device results

| Area | Check | Result | Evidence |
|---|---|---|---|
| Today | List / Timeline switch | PASS | Both layouts render; timeline draws the time grid and Anytime section |
| Entries | Create a timed task (title, space, time) | PASS | `09:00 – 10:00`, progress counter updated |
| Entries | Edit title and save | PASS | Editor is prefilled; card updates after save |
| Entries | Complete / reopen | PASS | Counter changes, checkbox becomes `Reopen task` and back |
| Entries | Delete with confirmation | PASS | `Delete this entry?` dialog; card disappears |
| Entries | Recurring daily entry | PASS | Next occurrence appears in Plan |
| Entries | Edit the whole series | PASS | Series title changes; next day follows |
| Entries | Occurrence-only edit | PASS | Today keeps the override; tomorrow keeps the series title |
| Entries | Clock-in task shape | PASS | `Clear end` changes the hint to clock-in mode |
| Time tracking | Start / pause session | PASS | Running state, tracked session stored; card shows minutes |
| Today | Shift block | PASS | `09:00 – 17:00` from the saved pattern |
| Shifts | Create pattern from a job | PASS | 7-day cycle, 9–5 slot, timezone saved |
| Shifts | Overlap validation | PASS | Duplicate slot refused with the conflict message |
| Shifts | Checklist item + check/uncheck | PASS | 0 of 1 → 1 of 1 → 0 of 1; completion row is per shift date/slot |
| Shifts | Preview and date exceptions section | PASS | Next 28 days listed; no-overlap state reported |
| Jobs | Create, edit, delete | PASS | Job row and Work header update |
| Projects | Create + link to a job | PASS | Job shows `1 project` |
| Projects | Edit and delete + confirm | PASS | Task-safe delete dialog; job returns to empty state |
| Homes | Create home | PASS | Household section appears for the home |
| Habits | Add, check, uncheck | PASS | Streak and `n/7` update |
| Habits | Delete with confirmation | PASS | Confirmation text includes check-in history |
| Tags | Create, edit, delete | PASS | Manager list updates; delete confirm explains entry removal |
| Tags | Global filter from Today | PASS | Filter sheet selects PeerTag; `Clear filters` appears |
| Tags | Filter applies to open tasks | PASS (after fix) | Untagged open tasks are hidden too |
| Inventory | Add custom item with quantity/minimum | PASS | Low-stock badge and stock suggestion |
| Inventory | Increase / decrease quantity | PASS | 2 → 3 → 2 |
| Inventory | Low-stock and Expiring filters | PASS | Low shows the item; Expiring shows an empty state |
| Shopping | Add all from stock suggestions | PASS | Suggestion switches to `On the list` |
| Shopping | Check / uncheck | PASS | Moves between TO BUY and BOUGHT, counter follows |
| Shopping | Restock inventory | PASS | Checking raised stock 1 → 2 and cleared low-stock |
| Shopping | Uncheck a mistaken purchase | PASS | Stock and low-stock state revert |
| Shopping | Clear bought + confirmation | PASS | Empty state returns |
| Gadgets | Add, log service, reschedule | PASS | Next due moves; history shows the logged service |
| Gadgets | Delete | PASS | Entry delete dialog; empty state returns |
| Search | Titles, notes, tags, household items | PASS | Entry and home-item sections; completion from the result works |
| Stats | Week / Month / Quarter / Year ranges | PASS | Ranges and shift hours recalculate |
| Stats | Total tracked after clock sessions | PASS (after fix) | `0:01` with two sessions on device; `timing_data_test` proves the stream emits on start/stop |
| Stats | Summary CSV export | PASS | Save dialog wrote a 91-byte file |
| Calendar | Month / Week / Day modes | PASS | Each mode has its own header and timeline |
| Calendar | Previous / next and jump to today | PASS | Day moved Thu → Fri → Wed → Thu |
| ICS | Import fixture | PASS (after fix) | 6 read-only entries; unsupported/cancelled skipped |
| ICS | Re-import dedupe | PASS | Still 6 rows |
| ICS | Export | PASS | 82 VEVENTs, no secrets; filename uses the local date |
| CSV | Entries import | PASS | 5 new rows tagged with `source=csv` (14 entries at the time) |
| GymMane | Timed schedule import | PASS | `Leg day`, `Push day` with `source=gymmane` |
| Companion | JSON export import | PASS | 4 entries; the bad-time row skipped |
| Backup | Manual export | PASS | 58.1 kB schema-16 file; valid JSON |
| Backup | Import after delete-all | PASS (after fix) | 30 entry rows, 8 tag rows, 2 patterns, 2 sessions and 19 settings restored |
| Backup | Delete all data | PASS | Plan cleared, notification queue empty, exported files untouched |
| Devices | Stale peer card | PASS (after fix) | Offline peer shows the error, Refresh and Unpair stay enabled |
| Devices | Unpair with confirmation | PASS | Peer removed; local identity kept |
| MCP | Enable / disable | PASS | Status text and tool list change |
| MCP | Live protocol round-trip | PASS | `initialize`, `tools/list`, `personal.today` over adb-forwarded loopback |
| Settings | Theme, visual style, text size | PASS | Aero/Light and Classic/Dark both render; restored |
| Settings | Language English/Spanish | PASS | Full page translated; restored |
| Settings | Week start Sunday/Monday | PASS | Plan columns start on the chosen day; restored |
| Settings | Work hours / quiet hours | PASS | Defaults, windows and toggles persist |
| Settings | Default reminders | PASS | 2 → 3 → 2 selected |
| Settings | Interaction sounds + packs | PASS | Toggle, Aero pack and Bright alarm selected; restored |
| Settings | Automatic backups | PASS | Toggle on, restart, new `sundial-auto-...json` written |
| Notifications | Relative reminder delivery | PASS | Fired at the scheduled second on the selected channel |
| Notifications | Tap opens the occurrence editor | PASS | Correct entry title in the editor |
| Notifications | Mark complete action | PASS | Entry became `done`, notification cleared |
| Notifications | Snooze action | PASS | Original cleared; new alarm exactly +10 minutes |
| Timezone | Timed entry shifts on device zone change | PASS | 09:00 Caracas → 14:00 Madrid after resume |
| Timezone | All-day date does not shift | PASS | Date field stayed on its stored date |
| Timezone | Restore device zone | PASS | Display returned to 09:00 |

## Bugs found and fixed in this pass

All fixes have regression coverage. The app suite grew from 454 to 471 tests
and the core suite from 113 to 115 across the audit.

| # | Bug | Fix | Coverage |
|---|---|---|---|
| 1 | Overnight shifts were not drawn on the following day | `ShiftOccurrence` is emitted per covered viewer day | core shift test, `timing_data_test` |
| 2 | Deadline reminders counted back from 09:00 instead of the due time | Reminder base uses `startAt ?? endAt ?? 09:00` | `reminder_planner_test` |
| 3 | Timed multi-day entries fired duplicate reminders per display day | Only the start day is planned | `reminder_planner_test` |
| 4 | Tapping a reminder on a recurring entry opened the series anchor | Pending notification carries the occurrence date | notification tests |
| 5 | Completing a task did not reschedule notifications | Both completion paths call `reschedule()` | widget tests |
| 6 | List completion of a recurring task could write an invisible date | Uses `nextOnOrAfter(today)`; hides when the next occurrence is done | `task_card_recurring_test` |
| 7 | Editing a custom occurrence silently deleted or rewrote the series | Scoped editor locks series fields and removes the override cleanly | `entry_editor_v2_test` |
| 8 | A plausible but invalid entry could be committed after clearing data | Semantic validation before any write | `backup_test` |
| 9 | A stale peer stayed `Syncing…` and disabled Refresh/Unpair forever | Pull clears the busy flags on error | `sync_service_test` |
| 10 | The LAN server changed port on every launch | Persisted `syncServerPort`, excluded from backups | `sync_service_test`, `backup_test` |
| 11 | Delete-all left OS notifications queued | `cancelAll()` before the wipe | verified on device |
| 12 | Unchecking a mistaken purchase kept `lastPurchasedAt` | Recomputes from remaining purchases | `home_inventory_v2_test` |
| 13 | Recurrence JSON could assert/crash on crafted fields | `fromJson` throws `FormatException` | core recurrence test |
| 14 | Dragging a recurring override reset a custom duration | `movedEndMinute()` preserves the override duration | `plan_page_test` |
| 15 | Habit delete had no confirmation and dropped fields | Confirmation + fields preserved | `habit_widgets` test |
| 16 | Saving a context/project cleared `imageMediaId` when the display file was missing | Preserve the id when the path is unchanged | `media_reference_test` |
| 17 | A multi-day occurrence was counted once per day in Stats | `uniqueTaskOccurrences()` | `product_polish_widget_test` |
| 18 | The global tag filter did not filter open tasks | `openEntriesProvider` applies the same filter | `settings_test` |
| 19 | Android greyed out `.ics` files in the import picker | Android uses the real `text/calendar` MIME filter | device verification; import path test exists |
| 20 | Stats kept showing cached tracked time after clocking out | `watchTimeEntriesBetween` stream powers the provider | `timing_data_test`, device check |
| 21 | A backup containing a `UTC` entry was rejected as invalid | `UTC`/`GMT` accepted as known zones | core time test, `backup_test` |
| 22 | Manual backup and ICS filenames used the UTC date | Local date, matching automatic backups | device verification |
| 23 | A restore cleared device-local settings (LAN port, dataset id, launcher icon) | Preserve them across import | `backup_test` |

## Observations and known caveats

- **One 0-byte manual export.** The first manual backup export created a
  0-byte file while the app reported success; the next two exports wrote 34 kB
  and 58 kB correctly. `file_picker`'s Android `saveFile` opens a provider
  stream, but returns a Downloads path and reports success even when that
  stream is null. The app cannot see the real URI, so it cannot reliably detect
  this failure. Verify the exported file has a non-zero size before relying on
  it. This is an upstream/SAF limitation, not reproduced again.
- **Delete-all also clears the pairing identity.** The plan restore does not
  bring identity or pairing secrets back, by design; the device ends with no
  pairing identity and the Devices page offers `Create identity`. Re-pairing
  and identity creation were covered by the 2026-11-24 run.
- **App lock is not in the product.** The settings keys remain reserved so old
  backups cannot leak a PIN hash, but `docs/full-docs.md` records the feature
  as removed. There is no UI to test.
- **Real two-device sync was not repeated.** The previous 2026-11-24 run
  covered pairing, source replacement, deltas, tombstones and image sync. This
  pass re-verified the stale-peer and port fixes, the Devices UI and unpair.
  Pairing needs a second running peer and is left to the user's two-device
  checklist.
- **The home-screen widget was not configured.** The Android provider and data
  builder are covered by tests; no widget instance was added to the launcher.
- **PDF report export was not saved.** The menu offers Summary/Detailed
  PDF/CSV; the summary CSV save path was exercised end to end.
- **Runtime permissions are N/A on API 29.** Notification and exact-alarm
  runtime prompts are Android 12/13 behavior; the channel and alarm paths were
  verified instead.
- **Reboot and Doze were not repeated.** Covered by the 2026-11-24 checklist;
  this pass focused on the interactive feature surface.

## Device cleanup

The 0-byte and older duplicate backup exports, the report CSV, the exported ICS
and the pushed ICS/companion fixtures were removed from Downloads. The valid
58.1 kB backup and the pre-existing GymMane fixtures were kept. The device was
returned to `America/Caracas`, with the plan restored and the work/quiet-hours
and sound settings back at their defaults.

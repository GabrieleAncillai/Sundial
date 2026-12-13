# Compliance v2 matrix

Status: 2026-11-13, revalidated 2026-12-08 after the journal release.
This matrix records what was verified in this pass. It deliberately marks
unfinished work as open instead of treating product claims as proof.

## Gate results

| Gate | Result |
|---|---|
| `flutter analyze --no-fatal-infos` | Pass, no issues |
| Format check, CI command (generated files excluded) | Pass, 0 changed |
| `flutter test` | Pass, 660 tests |
| `(cd packages/sundial_core && dart test)` | Pass, 127 tests |
| `dart run tool/release_version.dart check-public-tag v1` | Pass |
| `flutter build linux --debug` | Pass |
| `flutter build apk --debug` | Pass with JDK 24; APK package and launcher components use `app.sundial.Sundial` |
| `flutter build linux --release` + `bash linux/package.sh 1` | Pass; 20 MB AppImage, release engine, AppStream metadata validated |
| AppImage smoke run | Pass; packaged binary created its database under an isolated `XDG_DATA_HOME` |

Revalidated on 2026-12-03 before distribution. The Android and Linux identity
is now `app.sundial.Sundial`; `test/app_identity_test.dart` checks the native
configuration, desktop metadata, icon assets and Linux platform channel. The APK
manifest and Linux bundle were inspected after the debug builds. The production-
signed CI release path has not run yet; no tag or release was published. The earlier
interactive device sweep is in `docs/device-run-2026-11-26.md`: entry, job,
project, home, habit, tag, shift, inventory, shopping, gadget, search, stats,
calendar, import/export, backup, Devices, MCP, settings, notification-action and
timezone checks all passed. Its code pass fixed the remaining open gaps it could
reproduce:

- the global tag filter now also filters open tasks, spaces and stats;
- Android accepts `.ics` files in the import picker (real `text/calendar` MIME);
- Stats reads tracked sessions as a live stream instead of a cached future;
- backups containing `UTC` entries validate again, and manual backup/ICS
  filenames use the local date.

## Responsive shell and navigation

| Requirement | Status | Evidence |
|---|---|---|
| Phone bottom navigation; desktop side rail; rail side setting | Met (existing, revalidated) | `lib/app/app_shell.dart`, `settings_test.dart` |
| Today, Work, Home, Personal, Plan, Journal, Stats destinations | Met | `app_shell.dart` |
| Settings top-level action and bottom of rail | Met (existing) | `app_shell.dart`, `settings_page.dart` |
| Desktop persistent sidebar search field and tag filter with count | Met | `_SideRail` now owns a `TextField` and badge filter; header search/filter hidden on desktop |
| `Ctrl+F` focuses desktop search | Met | `_openSearch` focuses `_sideSearchFocus` at >= 900 px |
| Mobile keeps global search | Met | Search icon remains in the phone header |
| Selected dates, scroll positions and view modes survive tab changes | Met (existing) | `IndexedStack`, `_selected` in Plan |

## Today

| Requirement | Status | Evidence |
|---|---|---|
| Friendly list grouped by space, completion circles, priority, context/project chips, clock controls | Met (existing) | `today_screen.dart`, `task_card.dart` |
| List / Timeline switch | Met (existing) | `product_polish_widget_test.dart` |
| Four task shapes render | Met | timing expansion tests; `TaskCard` reads `Entry.timing` |
| Clock-in tasks do not disappear | Met | `timing_data_test.dart`, `task_clock_test.dart` |
| Deadline due marker | Met (existing) | `TaskCard`, `DayTimeline` |
| Explicit day due date independent of the planned date | Met | `Entry.dueDate`, the entry editor Due date field, the TaskCard danger rail/flag badge and the Today due count; `timing_test.dart`, `entry_editor_v2_test.dart`, `task_card_recurring_test.dart` |
| A planned date without a due date stays non-urgent | Met | `Entry.dueDayFor` returns null, effective priority is unchanged and the card reads the neutral date; `timing_test.dart`, `task_card_recurring_test.dart` |
| Shift checklists reachable from the list view | Met | `ShiftChecklistSection` is rendered under the shift tiles in Today list, and in the timeline's own checklist card |
| Sleep hint remains | Met (existing) | `SleepWindowCard` |

## Work

| Requirement | Status | Evidence |
|---|---|---|
| Jobs are DB rows with name, icon, colour, optional image | Met (existing) | contexts schema/editor |
| Searchable icon gallery with job defaults | Met (existing) | `SundialIcons`, `space_controls.dart` |
| Work overview works with 1–2 and 5–10+ jobs | Met (existing) | responsive wrap in `space_overview_page.dart` |
| Job screen: shifts, per-day checklists, projects, tasks | Met | `context_detail_page.dart` |
| Checklist items reorderable | Met (existing) | shift editor |
| Different checklist items per cycle day | Met | editor day dropdown; cycle shrink clamps stale indexes; `shift_editor_test.dart` |
| Project form and project assignment | Met (existing) | `project_editor.dart`, entry editor |
| Home/Personal must not have shifts | Met | DB rejects non-Work patterns; queries filter to Work; legacy migration moves patterns to Work; `timing_data_test.dart` |

## Home

| Requirement | Status | Evidence |
|---|---|---|
| Multiple homes with name, icon, colour, optional image | Met (existing) | contexts |
| Dedicated home screen with inventory, shopping, gadgets, projects | Met (existing) | `context_detail_page.dart` home branch |
| Inventory quantity, unit, location, reorder level | Met (existing) | `home_item.dart` |
| Low-stock creates a shopping line in the correct home | Met | `low_stock.dart` now copies `contextId` |
| “Clear bought” only clears the current home | Met | `clearCheckedShopping({contextId})`; `timing_data_test.dart` |
| Gadgets have interval days and advance from completion | Met (existing) | `Entry.repeatAfterCompletionDays`, `completeMaintenanceEntry` |
| Gadgets have name, icon, interval days, last serviced, notes and a due date | Met | dedicated gadget sheet stores an entry `icon`, `lastCompletedAt`, interval and notes; the due date is derived with `nextMaintenanceDue` (`gadget_sheet.dart`, `timing_test.dart`) |
| Global inventory/shopping create rows with a home | Met | aggregate pages resolve a home first (`home_scope.dart`) |
| No shifts for Home | Met | same shift restriction |

## Personal

| Requirement | Status | Evidence |
|---|---|---|
| People/groups are contexts, projects separate them | Met (existing) | contexts + projects |
| Habits: weekly target, current-week progress, streak, history, per-day completion | Met | target, weekday schedule, per-day checks, day/week streak and a 12-week history page (`habit_history_page.dart`); `timing_test.dart`, `migration_test.dart` |
| No shifts or gadgets | Met | shift restriction; Personal branch renders habits/projects only |
| Personal detail does not show household inventory, shopping or gadgets | Met | `product_polish_widget_test.dart` |

## Journal

| Requirement | Status | Evidence |
|---|---|---|
| Dated memory with one free-form text field, tags and photos | Met | `journal_entry.dart`, schema v21 migration, `journal_database_test.dart` |
| One-line quick capture defaults to today and saves on Enter/arrow | Met | `journal_page.dart` quick-capture card, `journal_page_test.dart` |
| Editor: auto-growing multi-line field, date, tag chips, photo picker and delete | Met | `journal_entry_sheet.dart`, `test/tag_chip_test.dart` |
| Tag chips carry an obvious selected state across picker, filter row and list | Met | `tag_chip.dart`, `journal_page_test.dart`, `test/tag_chip_test.dart` |
| Timeline month navigation and text/tag filters | Met | `journal_page.dart`; tags reuse the planner taxonomy |
| “On this day” and random recall | Met | `readJournalOnThisDay`, `readRandomJournalEntry`, `journal_page_test.dart` |
| Insights: entry/active-day/photo counts, top tags, weekday/month histograms | Met | `journal_stats.dart`, `journal_page_test.dart`, `journal_database_test.dart` |
| Global search includes memory text and tag names | Met | `AppDatabase.search`, `search_page.dart`, `journal_database_test.dart` |
| Journal entries and tag links sync with field-level LWW and tombstones | Met | schema v21 sync spec, `journal_sync_test.dart` |
| Backup schema 21 round-trips memories, photos and tag links | Met | `backup_test.dart` |
| Eight `journal.*` MCP tools; writes behind the shared switch | Met | `mcp_journal_tools.dart`, `mcp_journal_tools_test.dart` |

## Plan

| Requirement | Status | Evidence |
|---|---|---|
| Full-surface month calendar on open | Met | `month_calendar.dart` stretches the grid across the content area with event and shift chips |
| Collapsible month switch that folds into the timeline | Met | `plan_page.dart` clips the month height with an `AnimationController`; `plan_page_test.dart` checks the mid-animation height |
| Content below calendar never clips through navigation | Met (existing) | `Expanded` layout |
| Phone selected-day timeline | Met | `day_timeline.dart` fill mode plus the `week_day_strip.dart` seven-day strip for the selected week |
| Desktop week time grid at 1024 px | Met | breakpoint is now 1024 window px, so a 1024 px window gets the rail plus the week grid |
| Drag to move, bottom-edge resize, drag empty space to create, 15-minute snap | Met (existing) | `week_time_grid.dart` |
| Shifts are background blocks and not draggable | Met (existing) | grid guards |
| Recurring occurrence drag changes only that occurrence | Met (existing) | recurrence override model |
| No title/notes corruption on overridden occurrences | Met (editor), Met by inspection (Plan) | the editor saves overrides against the stored series (`entry_editor_v2_test.dart`); Plan drag/resize reads the stored series and preserves an existing override's text, with no dedicated widget test |
| Cross-timezone drag keeps the end date | Met (existing) | override date handling |
| All-day row aligns with day columns | Met | gutter added to the all-day row |
| Current-time line only on today | Met (existing) | `_DayColumn` |
| Wide touch screens can scroll the grid | Met (existing) | grid scroll view |

## Stats and reports

| Requirement | Status | Evidence |
|---|---|---|
| Dashboard with range selector and cards | Met (existing) | `stats_page.dart` |
| Breakdowns per space, project, day, habits | Met (existing) | stats page |
| Tracked time totals reconcile with breakdowns | Met | `trackedEntriesProvider` resolves sessions outside the occurrence range; `timing_data_test.dart` |
| Shift time included or documented | Met | a Shift hours card sums scheduled shift durations and states that it is not tracked time |
| Clockify-style summary and detailed PDF | Met (existing) | `report_writer.dart`, `report_writer_test.dart` |
| Summary and detailed CSV | Met | `ReportWriter.summaryCsv` and `ReportWriter.csv`; menu exports all four formats; `report_writer_test.dart` reconciles rows, shares and total |
| No billing/rate columns | Met | writer has no money columns |
| Compare against the reference reports | Partial | structure matches; the billing PDFs stay local and are not committed, so a final pixel/data comparison remains a manual review |

## Settings

| Requirement | Status | Evidence |
|---|---|---|
| Root settings menu with search field | Met (existing) | `settings_page.dart` |
| Search finds individual settings | Met | row-level index; the matching row is scrolled into view and flashed (`settings_section_test.dart`) |
| Style Classic/Aero + Brightness System/Light/Dark | Met | `AppSettings.visualStyle`/`themeMode`, settings rows and legacy `themeVariant` migration (`settings_test.dart`) |
| Aero 2.0 light/dark, glass, type and original iconography | Met | `lib/theme/sundial_style.dart`, `aero_colors.dart`, `aero_glyph.dart`, shared kit; `docs/aero-2.md` |
| Background dots/grid/OLED/custom/plain | Met (existing) | `AppBackground` |
| OLED is readable in light mode | Met | OLED forces the dark palette, including when Aero is selected (`settings_test.dart`) |
| Text size | Met (existing) | `textScale` |
| Language English/Spanish | Met (existing) | ARB parity tests |
| Interaction sounds off by default, two packs, seventeen cues, per-cue previews | Met | `lib/core/sound/sound_service.dart`, `tool/generate_sounds.dart`, Settings → Sound → Sound library; `test/sound_assets_test.dart`, `test/sound_service_test.dart` |
| Alarm sound picker used by notifications | Partial | Android channels exist; Linux uses the desktop sound; device check pending |
| Date format applied app-wide | Met (first pass) | full dates, month/year, calendar headers, shift preview and report labels use the preference |
| Searchable IANA zone with flag, offset and local time | Met (existing) | `timezone_picker.dart`, `timezone_flags.dart` |
| Week start | Met (existing) | settings |
| Performance mode reduces blur/motion | Met (existing) | background and sheet motion |
| Reminder defaults, work/quiet hours, sleep buffers | Met (existing) | settings + reminder planner |
| Desktop time fields | Met | shared `SundialTimeField` opens a typed 15-minute-snap dialog on wide layouts and the platform sheet on phones; used by editor, shifts, reminders and hours |
| Export/import backup | Met | backup service |
| Automatic local backups with rotation | Met (existing) | auto backup service |
| Import/export calendar | Met (existing) | ICS |
| Companion import | Met (existing) | GymMane import |
| Export/import CSV | Met (existing) | CSV interchange |
| Backups include media files | Met | base64 media map; restore writes files under the media folder (`backup_test.dart`) |
| Restore over a populated database | Met | `backup_test.dart` |
| Delete all removes plan data, media and automatic backups | Met | `clearAllData` deletes purchase rows before shopping lines (FK-safe) and is atomic; media and automatic copies follow, and a failure is reported as a partial wipe (`dataDeleteIncomplete`); `timing_data_test.dart` clears a checked-off purchase |
| One online master switch, off by default | Met | master switch is authoritative over legacy rows (`settings_test.dart`) |
| Only when on show Devices & Sync and MCP | Met (existing) | settings page |
| Devices & Sync discovery-first, no IP entry as primary flow | Met (existing) | mDNS/peer discovery |
| Pairing survives IP/network changes | Met | paired device data + discovery; the LAN server rebinds when the bound private IPv4 disappears or a LAN returns, then re-advertises (`lan_server.dart`, `sync_service.dart`, `lan_rebind_test.dart`, `sync_service_test.dart`). Verified on the MAR-LX3A across Wi-Fi off/on with the process and port preserved (2026-12-06) |
| LAN binds private interfaces only | Met | private IPv4 bind + remote-address guard; loopback fallback |
| HTTP info endpoint does not leak identity | Met | `/sundial/v1/info` returns app/version/protocol/fingerprint only (`lan_test.dart`) |
| Discovery does not leak username or device ID | Met | mDNS advertises the certificate fingerprint and the user-chosen device name, never the username or device ID; peers match on the fingerprint after an address change (`peer_discovery.dart`, `sync_service_test.dart`) |
| MCP enable/writes/port, rebind, busy-port error, token rotation | Met | `McpServer.start` stops/rebinds on identity or port change, exposes `lastError` on a busy port and the switch reverts; `mcp_test.dart` |
| MCP tools expose the full model | Met (read) | reads cover spaces/contexts/projects, habits and time sessions; writes cover plan, shopping, habits and clock sessions. Context/project creation is not a write tool (`mcp_test.dart`) |
| About GPL-3.0-only and InlitX inspiration credit | Met (existing) | About page |

## Entry editor and task lifecycle

| Requirement | Status | Evidence |
|---|---|---|
| Editor order and inferred timing | Met | title, notes, space, context, project, categories, priority, timing fields, repeat, reminders |
| Existing task shape survives edit | Met | editor, MCP update, CSV round-trip and Plan move/resize preserve the shape; `entry_editor_v2_test.dart`, `mcp_test.dart`, `csv_interchange_test.dart` |
| Title-only task visible everywhere | Met (existing) | fallback open-entry expansion |
| Clear start/end, clear both | Met | editor clear buttons |
| Clearing end = clock-in; clearing start = deadline; both = anytime | Met | `entry_editor_v2_test.dart` |
| Pausing does not write entry end | Met (existing) | `task_clock_test.dart` |
| Explicit finish writes end | Met (existing) | `finishTracked` |
| Completion stops a running session | Met | `setEntryStatus`/`setOccurrenceCompleted` stop sessions; `timing_data_test.dart` |
| Resume on another day keeps separate sessions | Met (existing) | `task_clock_test.dart` |
| Recurring sessions keyed by occurrence | Met (existing) | occurrence key |
| Completing a recurring task affects one occurrence | Met | `repository.setCompletion`; `timing_data_test.dart` |
| Maintenance advances from completion date | Met | task cards use today for maintenance; `completeMaintenanceEntry` advances from the completion date |
| Read-only imports cannot be edited, completed or deleted | Met | editor sheet, TaskCard lock, repository/DB guards; `entry_editor_v2_test.dart`, `timing_data_test.dart` |
| Add task from a job/home defaults to that unit | Met | `initialSpaceId`/`initialUnitId`; `entry_editor_v2_test.dart` |
| Multiple reminders, offsets and absolute times | Met (existing) | reminder editor |
| Deadline reminders count from the due time | Met (existing) | reminder planner |
| Disabled reminders preserved; read failure cannot wipe them | Met | editor keeps disabled rows and skips the reminder write after a failed load |
| Categories with Streak defaults and filtering | Met (existing) | tags + icon seed + filter |
| Media crop/outline editor and backup | Met (existing) | sticker editor; backup embeds media |

## Repository, schema and recovery

| Requirement | Status | Evidence |
|---|---|---|
| v10 draft repair leaves writable tables | Met | the repair now runs for v9, v10 and v11 files, rebuilds context/time-entry tables, converts draft gadgets and drops the draft table; `migration_test.dart` covers a broken v1.2 file stamped as v10 |
| Legacy non-Work shifts repaired | Met | migration moves them to Work |
| Deleting a project detaches tasks | Met | `softDeleteProject`; `timing_data_test.dart` |
| Deleting a context detaches tasks and hides owned rows | Met | `softDeleteContext`; `timing_data_test.dart` |
| Backup accepts schema 3–12 | Met | `backup_test.dart` covers v3, v4 and a v9 payload; the v9 fixture is a current export relabelled, so a true v9 fixture is still missing |
| Backup validation is transactional | Met | rollback tests plus semantic validation of enum names, timezones and recurrence JSON before any write (`backup_test.dart`) |
| Delete-all removes media and automatic backups | Met | settings action; purchase rows are removed before shopping lines (`timing_data_test.dart`) |
| Read-only import provenance preserved on re-import | Met | ICS re-import uses `saveImportedEntry` and `copyWith` |

## Known open items

These are not claimed as met:

1. Aero 2.0 is implemented and covered by token, contrast, widget and real-app
   screenshot tests. The remaining item is the user's real-device visual and
   blur-performance pass, recorded in `docs/device-checklist.md`.
2. Habit history is a 12-week read-only view; there is no infinite archive or
   per-habit export.
3. Real-device notification, reboot, battery, LAN, MCP, sound and widget checks
   remain the user's device checklist.
4. The Settings search index covers the shipped rows but not every sub-field.
5. Plan drag/resize now converts the dropped device-zone minutes into the
   entry's stored zone and preserves the end date, but it has no dedicated
   widget test; the matrix relies on code inspection plus the editor's override
   test.

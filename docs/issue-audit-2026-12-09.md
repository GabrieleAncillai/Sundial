# Issue audit — time tracking and undated completion

Audit of the two issue reports against the v4 tree (`8317fe2`, schema v20,
`app.sundial.Sundial` 3.0.0+13 debug). Row wording follows each report's own
acceptance criteria.

**Verdict**

- **`sundial-issue-time-tracking.md` — implemented, compliant, two gaps.**
  A (explicit timestamps), B (session CRUD) and C (UI correction) are in the
  v4 tree with tests, migration, backup and sync coverage. D is only partly
  done: the 24 h finish cap exists, the runaway warning and the midnight
  auto-pause do not. The UI criterion (≤ 3 taps) is met for delete, not for
  editing start/end.
- **`sundial-issue-undated-completion.md` — mostly not implemented.** A
  (refresh) works on the current tree and the reported staleness does not
  reproduce; B (a home for completed undated work), C (`completedAt` rendered)
  and D (finish behaviour, `complete`, `needsDecision`, undo) are absent. The
  setting and the finish decision do not exist anywhere in `lib/`.

## Time tracking

| AC | Status | Evidence |
|---|---|---|
| 1. `time.finish` accepts `at`; duration reflects it | PASS | Schema `at` in `mcp_plan_tools.dart:154`; validation `:1125-1146`; test `time.finish accepts an explicit end…` (`test/mcp_plan_tools_test.dart:675`) asserts 30 min and that exact `endedAt`; live device run recorded a 1800 s session |
| 2. `at` before start → `invalidParams`, nothing changes | PASS | `mcp_plan_tools.dart:1134`; test `:704` also asserts the session is still open |
| 3. Future `at` (beyond 2 min) → `invalidParams` | PASS | `timeSessionClockSkew = 2 min` (`models/time_entry.dart:39`), `mcp_plan_tools.dart:1304`; test `:713` |
| 4. `time.session.update` changes start/end/note; totals follow | PASS | DB `updateTimeEntry` (`app_database.dart:1496`) rewrites only the timestamps, note and `edited_at`; test `:755` checks 60 → 120 min and the note |
| 5. `time.session.delete` removes minutes | PASS | Handler `:1234`; test `:784` deletes and lists empty; delete is idempotent (`deleted: false` on retry) |
| 6. One warning per runaway-threshold crossing | **FAIL** | No threshold, notification or "still working" code in `lib/`; grep for runaway/long-session/8 h is empty |
| 7. Backup round-trips `edited_at` and corrected durations | PASS | Export `backup_service.dart:312`, import `:1107`; test `backup_test.dart:296-310` (30 min + non-null `editedAt`) and the v19-without-marker case `:313-322` |
| 8. UI edit start/end and delete in ≤ 3 taps with the same validation | **PARTIAL** | `tracked_sessions_sheet.dart`: chip → row → editor; delete is 3 taps (`:306`), editing start/end adds a date picker and a time picker per field (`:222-263`), so an edit is 5+ taps. Validation is shared via `validateTimeSession` (`:277`) |

Supporting compliance:

- **Data model / migration** — `edited_at` added by the v20 migration
  (`app_database.dart:4945`); a real v19→v20 migration test exists
  (`migration_test.dart:1664`) and proves the marker is null for old rows.
- **Sync** — `timeEntry` is a synced entity with a `session` field group and a
  separate `edit` group for `edited_at` (`app_database_sync.dart:259-269`), so a
  correction wins on the edit group. **Test gap:** no sync test exercises a
  corrected time entry; grep finds `timeEntry` only in the spec, not in
  `test/sync_*.dart`.
- **Writes** — session mutations sit behind the same write gate and
  `idempotencyKey`/`invalidParams` handling as the rest of the plan tools.
- **Appendix defects** — `plan.create`/`plan.update` now advertise `notes` and
  `title`, and `plan.update` advertises `spaceId`; all three were exercised on
  the device through MCP. No generic "every key the handler reads" schema test
  was added; the per-tool property assertions only cover required/annotations.

## Undated completion

| AC | Status | Evidence |
|---|---|---|
| 1. Completing an undated task removes it from Today within one frame | PASS on the current tree | `watchOpenEntries` excludes `done`/`cancelled` (`app_database.dart:1714-1722`) and `openEntriesProvider` watches it (`providers.dart:112`). A stream probe and a widget probe both saw the row disappear after the completion write (0 matches after the write + a few frames). The 3.0.0+13 staleness did not reproduce |
| 2. Completed undated task findable by title **with its completion timestamp visible** | **PARTIAL** | Search includes done entries (no status filter, `app_database.dart:3466-3554`) and strikes them through (`search_page.dart:177`), but no surface renders `completedAt` |
| 3. `completedAt` rendered in the entry detail | **FAIL** | `completedAt` appears only in data layers, MCP JSON and backup; the entry editor has no completion block |
| 4. `time.finish` accepts `complete`; atomic close + complete | **FAIL** | `_timeMutationProperties` has `entryId`, `occurrenceDate`, `date`, `at` only (`mcp_plan_tools.dart:150-155`); `finishTracked` closes the session and never sets `done` |
| 5. `finishBehavior = ask` → `needsDecision` / sheet | **FAIL** | No `finishBehavior`, `needsDecision` or finish sheet anywhere |
| 6. "Dejarla abierta" keeps the task open with its minutes | PARTIAL | `time.stop`/`clockOut` already do this; there is no decision UI, so it is the only path |
| 7. Completion through finish is undoable, session kept | **FAIL** | No such flow |
| 8. Preference survives restart and backup | **FAIL** | No setting exists |

Also absent: a "Done today" section on Today, a completed filter in Plan, and
any label that distinguishes open from completed in the entry detail. Today
only counts completed **dated** occurrences (`today_screen.dart:67`), so an
undated completion leaves the list entirely.

## What would close the undated issue

1. `finishBehavior` in `AppSettings` (`ask`/`complete`/`keepOpen`) plus backup
   round-trip — no schema change, settings already travel in backups.
2. `complete` on `time.finish` with the atomic session close + `setCompletion`
   in one repository transaction; `needsDecision` when the setting is `ask`.
3. Finish sheet in the task card; long-press "Terminar y completar"; undo that
   reopens the entry without touching the session.
4. Completed metadata: `completedAt` line in the entry editor and a
   "Done today" group at the bottom of Today (or a Completed filter), showing
   title + time + tracked minutes.

The refresh half (A) needs no code change; it only needs the regression test the
issue asks for (`setCompletion` notifies `watchOpenEntries` and
`watchEntriesBetween`), which is currently missing from `test/`.

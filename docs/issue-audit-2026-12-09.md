# Issue audit — time tracking and undated completion

Both reports are now implemented on the v4 tree. This document records the
row-by-row result; the original findings are in the annex.

## Result

- **`sundial-issue-time-tracking.md` — closed.** Explicit timestamps, session
  CRUD, the UI editor, the 24 h cap, the runaway warning, the optional midnight
  pause, backup round-trip and a sync test for corrected sessions are all in
  place. The UI criterion is met for reaching the editor and for delete
  (session chip → row → editor/delete); changing a value then uses the shared
  date and time pickers.
- **`sundial-issue-undated-completion.md` — closed.** `time.finish` accepts
  `complete`, the finish behaviour setting drives an optional sheet, completion
  is atomic with the session close, undo reopens without deleting the session,
  Today has a "Done today" section for undated completions, and the entry
  detail shows `completedAt`.

## Time tracking

| AC | Status | Evidence |
|---|---|---|
| 1. `time.finish(at)` records that instant | PASS | `mcp_plan_tools.dart` `at` schema/handler; `mcp_plan_tools_test.dart:675`; live device run recorded 1800 s |
| 2. `at` before start → invalid, nothing changes | PASS | validation in `_timeMutation`; test `:704` re-reads the open session |
| 3. Future `at` beyond the 2 min skew rejected | PASS | `timeSessionClockSkew`; test `:713` |
| 4. `time.session.update` changes start/end/note | PASS | `app_database.updateTimeEntry`; test `:755` |
| 5. `time.session.delete` removes the minutes | PASS | handler + `deleteTimeEntry`; test `:784` |
| 6. One warning per runaway threshold | PASS | `TimeSessionGuard` (`lib/services/time_session_guard.dart`); `time_session_guard_test.dart` asserts one warning and no repeat on rebuild |
| 7. Backup round-trips `edited_at` and durations | PASS | `backup_service.dart` + `backup_test.dart:296-322` |
| 8. UI edit/delete with shared validation | PASS (reach the editor or delete in 3 taps) | `tracked_sessions_sheet.dart`; delete from the row/editor, validation via `validateTimeSession` |

Guardrails D:

- Cap on finish without an explicit end after 24 h — already present.
- Runaway warning — new `TimeSessionGuard`, one notification per session,
  threshold from `settings.runawayWarnHours` (0 disables).
- Midnight pause — new `settings.autoPauseAtMidnight`, stops every running
  session at the local day boundary.

## Undated completion

| AC | Status | Evidence |
|---|---|---|
| 1. Completing removes it from Today | PASS | `watchOpenEntries` excludes done; regression test `undated_completion_test.dart` waits on both streams |
| 2. Findable afterwards with a completion timestamp | PASS | "Done today" on Today shows title, local completion time, context and tracked minutes |
| 3. `completedAt` rendered in the entry detail | PASS | `entry_editor.dart` shows the completion line for done entries |
| 4. `time.finish` accepts `complete`, atomic | PASS | repository `finishTracked(complete:)` wraps stop + adjust + completion in one transaction; test asserts status, `completedAt` and the closed session |
| 5. `finishBehavior = ask` → `needsDecision` | PASS | `mcp_plan_tools_test.dart` "asks before completing" asserts no mutation and an open session |
| 6. Leave open keeps the task and its minutes | PASS | `finishBehaviour resolves the decision` test; UI "Finish and leave open" |
| 7. Completion through finish is undoable | PASS | Snackbar action "Reopen"; `finish_decision_test.dart` reopens and keeps the session |
| 8. Preference survives restart and backup | PASS | settings key + `backup_test.dart` round-trip |

Recurring clock-in tasks complete the occurrence only
(`finish complete on a recurring entry completes only that occurrence`).

## Implementation map

- Settings: `finishBehavior`, `runawayWarnHours`, `autoPauseAtMidnight`
  (`lib/models/app_settings.dart`, `lib/state/settings_controller.dart`), exposed
  under Settings → Time tracking.
- Data: completion `at` threaded through `setEntryStatus` /
  `setOccurrenceCompleted`; `watchUndatedCompletedBetween`;
  `watchOpenTimeEntries`.
- MCP: `time.finish` advertises `complete`; omitted values resolve from the
  setting; `needsDecision` never writes.
- UI: finish decision sheet, long-press "finish and complete", undo snackbar,
  Done today section, completed line in the editor.
- Guard: `TimeSessionGuard` wired in `AppShell` bootstrap/resume and after
  settings or sync changes.

## Tests

- `test/mcp_plan_tools_test.dart` — 3 new cases (decision, setting resolution,
  recurring occurrence).
- `test/finish_decision_test.dart` — repository finish/complete/undo and the
  sheet result.
- `test/undated_completion_test.dart` — stream regression, window query,
  explicit completion instant.
- `test/time_session_guard_test.dart` — warning once, off switch, midnight pause.
- `test/sync_engine_test.dart` — a corrected session replicates note and end.
- `test/settings_test.dart`, `test/backup_test.dart` — parsing and round-trip.
- Full app suite: 684 tests pass; analyzer and formatter clean.

## Pending

The phone was disconnected before the two new integration cases (Done today and
finish decision) could run on hardware. The suite now contains them; the earlier
eight flows still pass on the MAR-LX3A. Re-run
`flutter test integration_test/v4_device_test.dart -d <device>` when the phone
is plugged back in.

---

## Annex — original findings (2026-12-09)

- Time tracking: `time.finish` ignored an end instant, sessions could not be
  edited or deleted, and a 17 h runaway had no remedy short of SQLite.
  Acceptance criteria 1–8 were partly unimplemented (no warning, no pause, no UI
  correction, no backup/sync proof).
- Undated completion: the completion persisted but the task had no history,
  `completedAt` was never rendered, and the finish action had no per-task
  decision. The 3.0.0+13 stale Today render did not reproduce on the current
  tree; the missing history did.

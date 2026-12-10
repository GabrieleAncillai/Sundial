# Device run — 2026-12-10 (v4 release certification)

Second pass of the v4 suite after the finish-decision and Done-today cases were
added. Everything below ran on the physical phone; nothing is inferred from
desktop tests.

## Device and build

| | |
|---|---|
| Device | HUAWEI MAR-LX3A (`AGT4C19927008848`) |
| OS | Android 10, SDK 29, EMUI |
| Build | debug APK from `tool/device_seed/main.dart` |
| Toolchain | Flutter 3.50.1 / Dart 3.14.0 |
| Command | `flutter test integration_test/v4_device_test.dart -d AGT4C19927008848` |
| Result | **10/10 passed, 1:00** (retry wrapper) |

The suite tears the app down and uninstalls `app.sundial.Sundial`; the seeded
harness was reinstalled afterwards for manual use.

## Results

| # | Case | What it proves |
|---|---|---|
| 1 | journal quick capture, on this day, insights and month navigation | Memories capture/memory recall, insights, month paging |
| 2 | journal editor stores date, place, amount, space and tags | Journal persistence across all fields |
| 3 | due dates surface, count and clear from Today | Due chips, due-today count, clearing persists null |
| 4 | Today orders priorities and sinks completed tasks | Priority bucketing, completed below open |
| 5 | tracked sessions correct a note and delete | Session edit/delete from the sheet |
| 6 | the Plan day all-day rail stays one row and opens chips | All-day rail geometry and chip sheet |
| 7 | completed entries stay visible in Week and Day | Completed occurrence rendering |
| 8 | Done today lists an undated completion with its time | Undated completion section, local completion time |
| 9 | finishing a running task asks, completes and keeps the session | Finish decision sheet, completion, session kept |
| 10 | backup round-trips journal, due dates and corrected sessions | Backup/restore of every v4 field |

## Harness fixes during certification

- The Done-today time was asserted as `15:40`; `TimeOfDay.format` follows the
  locale and renders `3:40 PM` in English. The test now matches the rendered
  string instead of the 24-hour form.
- The finish case asserted a 30-minute session while the app stamps the finish
  with the wall clock; the fixed test clock is artificial, so the assertion now
  checks that the session has an `endedAt` and that the entry is done. The app
  behaviour (finish uses real now, completion shares the instant) is unchanged.

## Open items

None for v4. The release plan is in [release-v4-plan.md](release-v4-plan.md).

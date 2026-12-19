# Device run — 2026-12-19

Device: HUAWEI MAR-LX3A (Android 10 / API 29), build `4.0.0+14` debug
(`app.sundial.Sundial`, Android Debug certificate), Liquid light/dark theme,
device timezone `America/Caracas`.

Scope: Statistics moved into Settings (direct access + optional mobile bottom
bar slot), filtered reports with all activities, PDF/CSV exports, and a
regression pass over the phone shell.

## Results

| Area | Result | Evidence |
| --- | --- | --- |
| Settings ▸ STATS section | PASS | Mobile Settings lists **Open statistics** first and **Show stats in the mobile bottom bar** directly below it, toggle off by default. Desktop pane uses the same section widget. |
| Open statistics | PASS | Tapping the row pushes the standalone Stats page with back control, export button, range controls, Report filters and empty/loaded data states. |
| Mobile tab toggle | PASS | Turning the switch on rebuilds the bottom bar from five to six icon slots (Stats inserted before Finance); tapping the Stats slot renders the Overview page inside the shell. Persists after `am force-stop` + relaunch. Turning it off while on the Stats tab returns to Today and restores five labelled tabs. |
| Filtered reports | PASS | Seeded fixture: 7 activities, 6 completed, 0:30 tracked, 86 %. Selecting Jobs **BDA + Sofka** gives 3 completed, 75 %, 0:30 and the filter bar reports `Jobs: BDA, Sofka · 2 selected`. Clearing and selecting project **EOS Cloud Bridge** gives 1 completed, 100 %. |
| Activity list + exports | PASS | Export menu shows Summary report, Detailed report (PDF), Summary CSV and Detailed CSV. Detailed PDF saved to `Download/sundial-detailed-20261219.pdf` (5.6 kB); extracted text lists only the four BDA/Sofka activities with scope header. Detailed CSV saved to `Download/sundial-detailed-20261219.csv` (RFC 4180, matching four rows and 0:30 tracked). Snackbar shows "Report saved." |
| Integration suite | PASS 3/3 | `flutter test integration_test/reporting_device_test.dart -d AGT4C19927008848` — settings/toggle, filtered-stats metrics and actions, and phone bottom-bar slot tests passed (01:06). |
| Data safety | PASS | The phone's sqlite/media were backed up with `run-as` tar before the synthetic fixture; original `files/` restored byte-identical (`sundial.sqlite` SHA-256 prefix `d05ea00d8a2e9e14`, 1 journal memory, 0 entries, 11 settings, receipts and journal photo present). App icon setting (`midnightMeridian`) and original empty Today plan verified after restoring. |

## Harness notes

- With the phone's app icon set to a non-default alias (**Midnight Meridian**),
  Flutter's integration runner launches the manifest default `.AzureNoonIcon`
  alias, which the app has disabled; `am start` fails with result `-92` and the
  log reader reports "stopped unexpectedly". Back up `files/` first, uninstall,
  let `flutter test` install fresh, then reinstall the normal debug APK and
  restore the backup.
- Tap `FilterChip` widgets via `find.widgetWithText(FilterChip, label)`; tapping
  the label `Text` hits the chip surface and logs a missed-hit warning.
- The custom Stats back button has no tooltip in the Liquid page header; use
  `tester.binding.handlePopRoute()` to pop it in integration tests.
- First `screencap` after a cold start can be black; wait for `Displayed` in
  logcat (or ~10–20 s after an icon-alias switch) and capture again.

## Open items

None for this change. The phone's original plan data was restored and the
updated debug APK (`4.0.0+14`) is installed with the updated build.

# Device run — 2026-12-24

Device: HUAWEI MAR-LX3A (Android 10 / API 29), debug build of the Sundial 5
tree (`app.sundial.Sundial`, Android Debug certificate), device timezone
`America/Caracas`. Linux desktop (Fedora 45, x86_64) ran the same integration
suites at 360×800 and 1280×800 surfaces.

Scope: Sundial 5 release QA — Finance module (new in v5), Memories journal v2,
phone shell and Spaces shelf, Stats in Settings, midnight rollover, backup and
delete-all, plus the audit fixes landed for the release.

## Results

| Area | Result | Evidence |
| --- | --- | --- |
| Finance integration suite | PASS 10/10 | `flutter test integration_test/v5_finance_device_test.dart -d AGT4C19927008848` — hub add-menu and account validation, card/crypto hub cards, ledger add/edit/delete with running balance, same- and cross-currency transfers, credit-card statement summary, recurring editor previews and saves, Today obligations (mark paid, outside-window warning, skip, auto-post catch-up once), FX converted lines/gating/missing rate/snapshot detail, receipt capture OCR prefill and manual fallback, hide-balances blur. 05:04. |
| App sanity suite | PASS 6/6 | `flutter test integration_test/v5_app_sanity_device_test.dart -d AGT4C19927008848` — five-slot phone bar with Spaces shelf open/select/back and 393 dp labels, Stats toggle adds a sixth slot and desktop rail opens Finance, Appearance offers only Classic and Aero (no Liquid Glass), journal v2 quick capture/multiline/tags/insights/delete, Plan follows the current day across midnight, backup round-trip keeps v24 rows and finance survives while delete-all clears only finance. 01:23. |
| Linux desktop suites | PASS 16/16 | Same two files on `-d linux`: Finance 10/10 (02:40) and sanity 6/6 (00:41) after the audit fixes. |
| Unit and core suites | PASS | `flutter test` 1001 passed; `(cd packages/sundial_core && dart test)` 192 passed; `flutter analyze --fatal-infos` clean. |
| Upgrade data check | PASS | Restored the phone's existing v24 database (with stale `visualStyle=liquid` / `soundPack=liquid` rows from the pre-release build) into the v5 debug build: app opened on Today, Journal showed the existing memory with its photo, Finance loaded the existing accounts, no crash or migration error. |
| Manual phone tour | PASS | Today, Journal (memory + photo), Finance hub with accounts and converted totals rendered on the device; no overflow or error dialogs. |
| Published release v5 | PASS | Release workflow run 51538181424 succeeded. Downloaded all assets from the release: `sha256sum -c SHA256SUMS` OK for three APKs, AppImage and `.zsync`; `aapt2` shows package `app.sundial.Sundial` versionName `5` with codes 1015/2015/4015; `apksigner` shows the production certificate `6D:E6:…:41:44`; extracted AppImage metainfo carries release 5 (2026-12-24), the supports block and six v5 screenshots; the AppImage smoke-ran against an isolated `XDG_DATA_HOME` and created its own database. |

## Audit fixes verified in this run

The v5 audit produced 30 findings across Finance, sync/backup, journal and
stats; all were fixed and covered by unit/widget tests before this device pass.
Highlights exercised on device: recurring templates materialise on save and
reconcile edits, deleting a paid movement reopens its occurrence, cross-currency
transfers keep their rate, hide-balances covers recurring/Coming up/Today and
the payment hint, journal photo strip fits 360 dp, tag filters stay clearable,
backup text limits cover base64 media, and plan replacement survives journal
photos.

## Harness notes

- `flutter test integration_test/... -d <phone>` builds a test-entrypoint APK
  and uninstalls the app at teardown. To leave the normal app on the phone,
  rebuild with `flutter build apk --debug` and reinstall it; installing the
  leftover test APK shows a black screen because it waits for the test runner.
- With the app icon set to a non-default alias, a fresh install + raw data
  restore can leave the saved `appIconStyle` disagreeing with the enabled
  alias. Startup now re-applies the stored icon after the first frame
  (`lib/main.dart`): Android finishes the window hosted by the old alias while
  switching, and the next launch from the updated icon opens normally. Verified
  on the phone: launching Azure Noon with stored Midnight Meridian switched the
  alias, then Midnight Meridian opened Today with the restored data (previously
  the pre-frame switch left a black window).
- The first frame on the Huawei can take 10–15 s after a cold start with
  restored data; wait for `Displayed` in logcat before capturing.
- Hide-balances assertions must target `ImageFiltered` widgets whose filter is a
  blur; the Aero background also uses an `ImageFilter.shader` on the phone.
- The release APK build needed `android/app/proguard-rules.pro` with `-dontwarn`
  for the ML Kit optional script option classes (`chinese`, `devanagari`,
  `japanese`, `korean`); without them R8 fails on the plugin's references even
  though only the Latin recognizer ships. Local Gradle pins JDK 17, which makes
  AGP 9.3's release lint crash; override it to a JDK 21/24 for local release
  builds.

## Open items

- The 20-real-receipt OCR accuracy gate still needs the user's own receipts
  (unchanged from v4).

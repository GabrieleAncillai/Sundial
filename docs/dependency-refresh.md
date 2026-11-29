# Dependency and release-size refresh

This is the ordered plan for the dependencies that are behind or end-of-life at
the v1 distribution point. Do one row at a time, run the full gate, and keep the
Android device checklist in the same change. A native or notification upgrade is
not done until it has run on the real device.

## Current pins

`pubspec.yaml` pins Drift, `drift_dev`, `build_runner`, `sqlite3` and `image`
exactly. The exact pins are deliberate: Drift and its generator must match, and
`pdf` 3.11 needs `archive <4.1`, which is why `image` is held at 4.8.0. The
release workflow uses `flutter pub get --enforce-lockfile`, so the lockfile is
the build input; a fresh checkout never floats these packages on its own.

## Order

**Prerequisite: the Flutter/Dart pin.** Both workflows set
`FLUTTER_VERSION: 3.38.7` (Dart 3.10.7). Riverpod 3.4.1 and later require Dart
3.12, so step 1 cannot resolve until Flutter is upgraded and the CI pin is
bumped with it. Every row below assumes that prerequisite is settled first.

| Step | Package | Current | Target | Risk | Why this order |
|---|---|---|---|---|---|
| 0 | Flutter / Dart | 3.38.7 / 3.10.7 | Dart >= 3.12 | High | Raise the SDK and the two CI pins together. Re-run all builds and the device checklist before touching a package. |
| 1 | `flutter_riverpod` / `riverpod` | 3.3.2 | 3.5.0 | Low | Currently blocked: `flutter_riverpod >=3.4.1` requires Dart >=3.12.0. Do this immediately after step 0. |
| 2 | `intl` | 0.20.2 | 0.20.3 | Low | Patch release used only for formatting. |
| 3 | `drift` + `drift_dev` | 2.31.0 | 2.35.4 | Medium | Regenerate with `build_runner --force-jit`, run every migration test, then a v16 file upgrade on the device. |
| 4 | `sqlite3` + `sqlite3_flutter_libs` | 2.9.4 / 0.5.42 | 3.x / remove | High | `sqlite3_flutter_libs` is end-of-life after `sqlite3` 3.x. Follow `UPGRADING_TO_V3.md`; verify the Linux bundle and Android ABI packaging, not just `flutter test`. |
| 5 | `file_picker` | 10.3.10 | 13.4.1 | High | Three majors. Exercise backup import/export, CSV import/export and ICS import on both platforms. |
| 6 | `bonsoir` | 6.0.3 | 7.1.6 | High | mDNS is needed for pairing. Test discovery, manual fallback and a real two-device request. |
| 7 | `flutter_local_notifications` | 22.3.3 | 23.0.4 | High | Reminder delivery, actions, boot and timezone behaviour are the release gate. Test on the real device before and after. |
| 8 | `pdf` / `image` / `archive` | 3.12.0 / 4.8.0 / 4.0.9 | latest compatible set | Medium | Upgrade together and re-run the report tests; keep the archive constraint in sync. |

Do not batch steps 3–7 into one commit. If step 4 fails, the app must still be
able to return to the step-3 lockfile without losing the earlier fixes.

## Release-size step (R8)

`android/app/build.gradle.kts` currently leaves `isMinifyEnabled` and
`isShrinkResources` off, so release APKs keep more Java/Kotlin code than needed.
Enable them only with keep rules and a real-device pass:

1. Add `isMinifyEnabled = true`, `isShrinkResources = true` and
   `proguardFiles(getDefaultProguardFile('proguard-android-optimize.txt'),
   'proguard-rules.pro')` to the `release` build type.
2. Keep the reflection/entry points used by the notification plugin
   (`com.dexterous.flutterlocalnotifications.**`), `home_widget`, `bonsoir` and
   the Flutter engine's generated registrant.
3. Build `flutter build apk --release`, then run the notification checklist:
   schedule, exact alarm, reboot, timezone change, snooze, complete, widget.
4. Compare installed size against the previous APK and record it in
   `docs/release.md`.

R8 is deliberately not enabled in this change: the Android build could not run
in the current environment (no JDK) and minification cannot be signed off
without the device pass. Do not ship it as "done" from a compile alone.

## Gate for every row

```bash
flutter pub get
dart run build_runner build --force-jit
flutter analyze --fatal-infos
flutter test
(cd packages/sundial_core && dart test)
flutter build linux --debug
flutter build apk --debug
```

Add the affected device checklist rows to the same commit. If the row touches
notifications, sync or storage, a green unit suite is not enough.

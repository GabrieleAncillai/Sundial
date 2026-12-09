# Device run — 2026-12-06: post-v3 fixes

Physical Android and Linux pass over the fixes made after the v3 release and
the two v3 release fixes. The Android run used an isolated test plan, so the
existing `io.github.sundial` v0.9.0 install and its data were untouched.

> **Superseded:** the 2026-12-07 all-day rail replaced the fixed-height wheel
described below. The rest of this recorded pass still stands.

## Device and build

| Item | Value |
|---|---|
| Android device | HUAWEI MAR-LX3A (P30 Lite), EMUI 10 |
| Android | 10 / API 29 |
| Build | `3.0.0+13`, debug APK, application id `app.sundial.Sundial` |
| UI | Aero, dark, English, week starts Monday |
| Test data | Seeded by `tool/device_seed/main.dart`; 15 dated entries including six long all-day tasks, a recurring monthly bill and one done timed block |
| Old install | `io.github.sundial` `0.9.0` left installed and unchanged |
| MCP | Loopback `:8765`, reached from the host through `adb forward` |
| Linux | Fedora 44, debug bundle under Xwayland (`GDK_BACKEND=x11`) |

Build and install:

```bash
flutter build apk --debug --target=tool/device_seed/main.dart
adb install -r build/app/outputs/flutter-apk/app-debug.apk
```

The harness seeds only when `dev-condo` is absent, so completions and manual
edits survive reinstalls and restarts.

## Results

| Area | Fix under test | Result | Evidence |
|---|---|---|---|
| Today | Merged High undated task sorts above Medium dated task | PASS | High card above Medium, Medium above Low in the Personal group |
| Today | Completed task sinks below open tasks | PASS | Tapping Medium's check moved it below open Low and struck it through; progress went 3 → 4 of 15 |
| Today | Completion survives reinstall/restart | PASS | After `adb install -r` and a cold launch the Medium task is still done and ordered last |
| Plan day | All-day surface no longer squeezes the hour lane | PASS (interim cap) | With six long all-day tasks the interim cap kept 5–8 PM visible; the reviewed design replaces it with the fixed-height wheel |
| Plan day | Completed all-day items sort last with a check and strike | PASS (interim cap) | The interim strip showed Done high, Medium dated, Pago de condominio checked and struck; the wheel keeps the same order and cues |
| Plan week | Opening Week reveals today | PASS after fix | Sunday `SUN 6` card at the top, completed rows checked and struck |
| Plan week | Manual scroll is respected | PASS | Scrolling back to Thursday–Saturday stays there |
| Plan week | Returning to Week reveals today again | PASS | Day → Week returned to the Sunday card |
| Today | Timeline tab | PASS | Anytime section, all-day chips and the 24-hour lane render |
| MCP (v3) | JSON responses use `application/json` | PASS | `initialize` returned `content-type: application/json; charset=utf-8`; `tools/list` repeated it |
| MCP | Read and write tools on the real repository | PASS | `plan.today` returned 12 entries; `plan.create` with title/notes, `plan.get` returned the notes, `plan.delete` soft-deleted the row |
| MCP | Title and notes accepted by plan tools | PASS | Created `Device MCP note test` with `hello from device`; read it back unchanged |
| Linux (v3) | Close guard exits without the GL race | PASS | Three launches closed with a real `WM_DELETE_WINDOW`; all exited with code 0, no crash text in the logs. One close waited on in-flight frames before exiting |

## Found during the pass

The first Week reveal ran before the week's entry stream arrived. The earlier
day cards then grew, pushing Sunday below the fold and leaving the agenda on
Thursday. The agenda now re-runs the reveal when the entry or shift count
changes and does not fight a manual scroll. It also reserves a viewport of end
padding so the last card can reach the top, which was previously impossible.
Covered by `the week agenda re-aligns after the week entries arrive` in
`test/plan_agenda_test.dart`.

## Network-change rebind (follow-up)

Same phone, normal `lib/main.dart` debug build, online enabled. The app stayed
in the foreground and the process was not restarted between steps. The LAN port
was `45071` throughout.

| Step | Observed |
|---|---|
| Baseline on Wi-Fi | PID 2232 listening on `192.168.0.101:45071`; mDNS TXT `ip4=192.168.0.101`; `GET /sundial/v1/info` returned 200 |
| `svc wifi disable`, wait past the 30 s check | Same PID; no private IPv4 remained; listener moved to `127.0.0.1:45071`; mDNS re-registered with no `ip4` attribute |
| `svc wifi enable`, wait past the check | Same PID; listener moved back to `192.168.0.101:45071`; mDNS TXT `ip4=192.168.0.101` again; `/info` returned 200 without a restart |
| Cold start with online already on | New PID bound `192.168.0.101:45071` and answered `/info` within 25 s |
| Cleanup | Online switched off again; setting persisted as `false`; listener closed |

A background `tool/device_seed` build was rebuilding and reinstalling the APK
during the first attempt, which killed the process and invalidated the
measurement. It was stopped before the clean run above. The two-device data
exchange after a network switch still needs a paired peer.

## Not covered

- Linux `paplay` fallback: the host has `aplay` but no `paplay`; the Flatpak
  Freedesktop sandbox is the environment this fix targets. The aplay success
  path and paplay fallback remain covered by `test/sound_service_test.dart`.
- Notification delivery, reboot, battery optimization and timezone travel, and
  the two-device sync pass. These are unrelated to this change set and remain
  on `docs/device-checklist.md`.
- No destructive migration or backup/restore run; the isolated profile had no
  data to preserve.

## Gate

| Gate | Result |
|---|---|
| `flutter analyze --no-fatal-infos` | Pass, no issues |
| `flutter test` | Pass, 616 tests |
| `(cd packages/sundial_core && dart test)` | Pass, 124 tests |
| Format check (`dart format --line-length 110`) | Pass |
| `flutter build linux --debug` | Pass |
| `flutter build apk --debug` | Pass |

Local captures are in `build/device-tests/` (`01-today.png` through
`11-today-timeline.png`, the MCP JSON responses, and `linux-close-*.log`).
That directory is gitignored; it is not part of the docs screenshot set.

The test app remains installed as `app.sundial.Sundial` with the seeded plan.
Remove it with `adb uninstall app.sundial.Sundial`; the old `io.github.sundial`
install is unaffected.

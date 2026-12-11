# Sundial 4 release plan — 2026-12-11

> **Result:** published 2026-12-11. Workflow run
> [48719630807](https://github.com/GabrieleAncillai/Sundial/actions/runs/48719630807)
> passed; release <https://github.com/GabrieleAncillai/Sundial/releases/tag/v4>
> carries the three APKs, AppImage, zsync and SHA256SUMS. The arm64 APK and
> AppImage checksums were verified after download, and the AppImage metainfo
> contains the six screenshots. FlatPark registry PR branch:
> `GabrieleAncillai/flatpark:sundial-v4-screenshots`.

Goal: publish **Sundial 4** today. Everything that can be prepared before the tag
is prepared; the tag is the only irreversible step and needs the user's go-ahead.

## State at planning time (18:30)

| Item | State |
|---|---|
| Code | Committed on `main` (finish decisions, Done today, guards, journal, due dates) |
| Version | `4.0.0+14`, `lib/app_version.dart` regenerated |
| CHANGELOG | `## Sundial 4 — 2026-12-10` written |
| Metainfo | v4 release entry + six captioned screenshots, `appstreamcli` valid |
| Unit/widget suite | 684 passing |
| Device suite | 10/10 on MAR-LX3A, 1:00 ([report](device-run-2026-12-10.md)) |
| Screenshots | six `docs/screenshots/v4-*.png` (2560×1600) |
| Release APKs | built locally: version `4`, codes 1014/2014/4014, production cert `6D:E6:…:41:44` |
| Phone | Sundial 4 release APK installed, launches to a clean Today |
| Push | **blocked**: `git@github.com` publickey rejected |
| Tag / CI | not started (waits on push) |

## Gate 1 — pre-flight (2 min)

```bash
cd ~/Documents/Projects/SampleMane
git status --short                      # must be clean
dart run tool/release_version.dart check
dart format --output=none --set-exit-if-changed $(git diff --name-only HEAD~1 | grep '\.dart$')
flutter analyze
flutter test test/                      # 684 pass
```

Stop if any of these fails. Do not tag a red tree.

## Gate 2 — Android build sanity (passed)

```bash
flutter build apk --release --split-per-abi \
  --build-name="$(dart run tool/release_version.dart display)" \
  --build-number="$(dart run tool/release_version.dart build)" \
  --split-debug-info=build/symbols
```

Ran on 2026-12-10: all three splits carry `versionName=4` and codes
1014/2014/4014, and `apksigner` reports the production certificate
`6D:E6:4E:EC:…:41:44` on every one. The arm64 build is installed on the phone.
The CI rebuild remains the publishing authority.

## Gate 3 — tag and push (the release trigger)

Requires a working GitHub credential. The shell currently has no usable key:

```bash
ssh -T git@github.com            # expect "Hi GabrieleAncillai!"
git push git@github.com:GabrieleAncillai/Sundial.git main
git tag -a v4 -m "Sundial 4"
git push git@github.com:GabrieleAncillai/Sundial.git v4
```

The workflow `.github/workflows/release.yml` runs only on `v*`. It validates the
tag (`check-public-tag v4`), regenerates and diffs generated sources, runs both
suites, builds signed split APKs, verifies package/version/certificate, builds
and validates the AppImage, and publishes APKs + AppImage + `.zsync` +
`SHA256SUMS`.

If the key is still unavailable at that point, everything up to the tag ships as
local commits; the release slips to the next push window rather than being
half-published.

## Gate 4 — verify the release (10 min after CI)

- Release page lists three APKs, `Sundial-4-x86_64.AppImage`, `.zsync`,
  `SHA256SUMS`.
- `apksigner verify --print-certs` matches fingerprint
  `6D:E6:…:41:44`.
- Install `arm64-v8a` on the phone; About shows **Sundial 4**; open Today, a
  journal memory and the finish sheet.
- Run the AppImage on Linux; About shows Sundial 4.

## Gate 5 — FlatPark and screenshots

FlatPark wraps the published AppImage; the package lives in `flatpark/flatpark`
and currently carries one screenshot. The metainfo now points at six:

1. `v4-today-desktop.png` — due dates, overdue work, running timer (default)
2. `v4-plan-week-desktop.png` — week of shifts, tasks, deadlines
3. `v4-journal-desktop.png` — Memories with On This Day
4. `v4-journal-insights-desktop.png` — tags, spending, activity
5. `v4-stats-desktop.png` — spaces, tracked time, overdue
6. `v4-plan-desktop.png` — month at a glance

The URLs point at `main`; they resolve once this commit is pushed. The images are
2560×1600 (16:10) to match the existing listing. Flathub proper asks for 16:9
(max 2560×1440); if the same set goes to Flathub later, re-render with a
1280×720 surface (`_desktop` in `tool/screenshots/screenshot_test.dart`) and keep
the 16:10 set for FlatPark.

After the release: bump the FlatPark manifest to the v4 AppImage and checksum,
open the PR, and confirm the listing shows six screenshots and the v4 release
notes.

## Rollback

- CI fails before anything is published: fix forward on `main`, then delete and
  re-push the tag (`git push --delete origin v4`) — safe only while no release
  exists.
- Release published with a bad APK: mark it pre-release, fix on `main`, and ship
  the next integer version (`5.0.0+15`, tag `v5`) with the user's approval. Never
  delete a published asset silently; Obtainium clients may already have it.

## Open decisions for the user

1. **GitHub credential**: load the SSH key (or provide a token) so the tag can be
   pushed. Without it the release cannot start.
2. **Flathub proper**: keep FlatPark-only for today, or also prepare the 16:9
   screenshot set?
3. **Release notes**: the CHANGELOG section is the release body. Say if you want
   it shorter or with a headline.

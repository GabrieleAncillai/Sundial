# Release

Sundial ships Android from GitHub Releases. Obtainium follows the repository for
updates. Linux distribution targets **AppImage and FlatPark**; no public tarball
is published. Flathub is deferred.

The release workflow is `.github/workflows/release.yml`. It runs only on a `v*`
tag, validates the tag against `pubspec.yaml`, verifies generated sources and
formatting, runs both test suites, builds signed split APKs, verifies every APK's
package/version and production certificate, builds and validates the Linux
AppImage, and publishes the APKs, AppImage, `.AppImage.zsync` sidecar and
`SHA256SUMS`.

The Linux deliverable is `Sundial-<version>-x86_64.AppImage`. No tarball is
published. The local Flatpak manifest is prepared and tested. FlatPark wraps the
published AppImage as a community Flatpak remote; Flathub is deferred because the
permanent id requires control of `sundial.app` (see below).

## Version

Public stable releases use integer product versions: **Sundial 1** through
**Sundial 4**, and so on. Internal or nightly builds use decimal versions such as
`3.1`, `3.2` and so on.

Flutter requires a semantic version in `pubspec.yaml`; that value is the internal
technical representation:

| Release | Public name | `pubspec.yaml` | Tag |
|---|---|---|---|
| Previous stable | Sundial 2 | `2.0.0+11` | `v2` |
| Previous stable | Sundial 3 | `3.0.0+13` | `v3` |
| Current stable | Sundial 4 | `4.0.0+14` | `v4` |
| Nightly | 4.1 | `4.1.0+<next>` | Internal artifacts only |

The Android build number after `+` must increase for every release. Decimal
versions are internal/nightly only and are rejected by the public release
workflow; integer tags are stable public releases.

`pubspec.yaml` is the source of truth. After changing it, regenerate the About
version and validate the result:

```bash
dart run tool/release_version.dart write
dart run tool/release_version.dart check
dart run tool/release_version.dart check-public-tag v4
```

`lib/app_version.dart` is generated and must not be edited by hand.

## Android signing

Release signing is user-provided. The repository ships no key and no password. A
debug-signed build is not a production release.

The production keystore uses alias `sundial`. Its public certificate SHA-256
fingerprint is:

```text
6D:E6:4E:EC:C0:5A:8C:75:DC:28:96:B9:E2:F6:DA:12:25:9D:AB:3B:1B:7B:C8:C7:A8:82:34:8D:BF:B2:41:44
```

Keep the keystore outside the repository and make an encrypted off-machine
backup. Store the passwords separately in a password manager.

`android/key.properties` is gitignored. For a local signed release build:

```properties
storePassword=...
keyPassword=...
keyAlias=sundial
storeFile=/home/you/keys/sundial-release.jks
```

Quoted values are accepted, and `storeFile` may use `~/`. Restrict the file to
your user with `chmod 600 android/key.properties`.

The Gradle file uses this file when it exists and falls back to the debug key
otherwise, so local release builds stay runnable during development. Never
publish that fallback build.

For CI, the release job uses the GitHub environment `release`. Add these as
environment secrets under **Settings → Environments → release**:

- `ANDROID_KEYSTORE_BASE64`: `base64 -w0 ~/keys/sundial-release.jks`
- `ANDROID_STORE_PASSWORD`
- `ANDROID_KEY_ALIAS` — exactly `sundial`
- `ANDROID_KEY_PASSWORD`

The workflow refuses to build unless all four secrets are present, checks the
keystore fingerprint before building, and verifies every APK with `apksigner`
afterward. Environment reviewers and deployment branch/tag rules are optional
and configured in GitHub; they apply only while the job references `release`.

## Local commands

Set the public Android version name explicitly; Flutter's pubspec version remains
the technical semver value:

```bash
VERSION="$(dart run tool/release_version.dart display)"
BUILD="$(dart run tool/release_version.dart build)"
flutter build apk --release --split-per-abi \
  --build-name="$VERSION" \
  --build-number="$BUILD" \
  --split-debug-info=build/symbols
flutter build linux --release
bash linux/package.sh
sha256sum build/app/outputs/flutter-apk/app-*-release.apk \
  build/linux/package/Sundial-*.AppImage
```

APK outputs:

- `app-armeabi-v7a-release.apk`
- `app-arm64-v8a-release.apk`
- `app-x86_64-release.apk`

Flutter adds the ABI offset to each split APK's `versionCode`: +1000 for
armeabi-v7a, +2000 for arm64-v8a and +4000 for x86_64. With build number 10 the
three APKs carry 1010, 2010 and 4010. The release workflow checks these per-ABI
codes, not the bare build number.

Verify a signed APK before installing or publishing it:

```bash
apksigner verify --verbose --print-certs \
  build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

The signer digest must match the production fingerprint above.

### Linux AppImage

Build the x86_64 AppImage with:

```bash
flutter build linux --release
bash linux/package.sh
```

The script requires `curl`, `sha256sum`, `desktop-file-validate`,
`appstreamcli` and `zsyncmake` (from the `zsync` package). It downloads pinned,
checksum-verified AppImage tools, validates the desktop/AppStream metadata and
writes:

```text
build/linux/package/Sundial-3-x86_64.AppImage
build/linux/package/Sundial-3-x86_64.AppImage.zsync
```

`zsyncmake` is required, not optional; install it with `sudo dnf install zsync`
or `sudo apt-get install zsync`. The AppImage embeds GitHub Releases update
information (`gh-releases-zsync`) pointing at the `latest` release, and the
script writes the `.AppImage.zsync` sidecar next to it. CI publishes that
sidecar with the AppImage so `zsync` clients can apply delta updates. No Linux
tarball is produced.
To run the result:

```bash
chmod +x build/linux/package/Sundial-3-x86_64.AppImage
./build/linux/package/Sundial-3-x86_64.AppImage
```

### Linux desktop integration

The Linux release bundle is `build/linux/x64/release/bundle/`. It carries
`share/applications/app.sundial.Sundial.desktop` and both hicolor sets
(`app.sundial.Sundial.png` for Azure Noon and `app.sundial.Sundial.midnight.png`
for Midnight Meridian). AppImage packaging reuses this tree and adds AppStream
metadata from `linux/packaging/app.sundial.Sundial.metainfo.xml`.

For a local bundle check:

```bash
mkdir -p ~/.local/bin ~/.local/share/applications ~/.local/share/icons
install -m 755 build/linux/x64/release/bundle/sundial ~/.local/bin/sundial
cp -r build/linux/x64/release/bundle/share/icons/hicolor ~/.local/share/icons/
cp build/linux/x64/release/bundle/share/applications/app.sundial.Sundial.desktop \
  ~/.local/share/applications/
update-desktop-database ~/.local/share/applications 2>/dev/null || true
gtk-update-icon-cache ~/.local/share/icons/hicolor 2>/dev/null || true
```

The entry uses `Exec=sundial`, so `~/.local/bin` must be on `PATH`. It uses
`Icon=app.sundial.Sundial`; the in-app picker writes the chosen set to
`$XDG_DATA_HOME/icons/hicolor` (default `~/.local/share/icons/hicolor`) under
that name, so the entry does not need editing. The app re-applies the choice on
launch. Log out and back in if the shell keeps the old icon; GNOME/KDE cache
app icons across sessions. The Flatpak sandbox has a private `XDG_DATA_HOME`, so
the icon switch is hidden there and the Flatpak always uses Azure Noon.

### Linux Flatpak

The Flathub-shaped manifest is `linux/flatpak/app.sundial.Sundial.yml`. It uses
the Freedesktop 26.08 runtime and SDK, the llvm22 extension, the permanent app id
and the same desktop/AppStream metadata as the AppImage. Permissions are limited
to Wayland/X11, DRI, IPC, the network (same-LAN replica sync and loopback MCP),
desktop notifications and the system Avahi service for mDNS discovery. It asks
for no home or host filesystem access; import and export use the XDG desktop
portal through `file_picker`.

Build and install the current working tree:

```bash
bash linux/flatpak/build-local.sh
flatpak run app.sundial.Sundial
```

The script swaps the release-tag source for a local directory source and keeps
the build directory outside the checkout. It needs `flatpak-builder` plus the
runtime, SDK and llvm22 extension:

```bash
flatpak install --user flathub \
  org.freedesktop.Platform//26.08 org.freedesktop.Sdk//26.08 \
  org.freedesktop.Sdk.Extension.llvm22//26.08
```

Pass `--install-deps-from=flathub` to `build-local.sh` to let flatpak-builder
install anything missing instead.

The Flatpak keeps its database under `~/.var/app/app.sundial.Sundial/data/`, so
it is separate from a bundle or AppImage install. The launcher-icon switch is
hidden inside the sandbox: writing the selected hicolor set to the private
`XDG_DATA_HOME` has no effect on the host desktop. Azure Noon is the Flatpak icon.

**Flathub status.** Flathub is deferred for the current id: `app.sundial.Sundial`
derives from `sundial.app`, which the project does not own, and Flathub requires
domain control or a code-hosting id. If it is revisited, the manifest passes
`--share=network` to the build so Flutter can fetch its Dart SDK and engine
artifacts; those artifacts and the pub cache must be vendored as pinned sources
and the build argument removed. Runtime, extension, permissions, desktop entry
and AppStream metadata are already in their submission shape.

### FlatPark

FlatPark is a separate, signed community Flatpak remote. It does not build from
source: it pins the official AppImage by checksum and size and wraps it as an
`extra-data` Flatpak. `release.yml` pings FlatPark's `publish-action` after the
release is published, so a `v*` tag re-pins and publishes the Flatpak without a
manual step. The ping has to live in that workflow: an `on: release` workflow
would never fire, because `softprops/action-gh-release` creates the release with
the default `GITHUB_TOKEN`. It does not require Flathub's domain verification or
AI/manifest policy. The `app.sundial.Sundial` package is being prepared from the
v4 AppImage in `flatpark/flatpark`; once listed:

```bash
flatpak --user remote-add --if-not-exists flatpark https://dl.flatpark.org/flatpak.flatpakrepo
flatpak --user install flatpark app.sundial.Sundial
```

The AppImage `.zsync` is for direct AppImage updates; FlatPark checks upstream
releases itself.

## Tag and publish

Sundials 1 through 4 are published. For the next release, replace the version
and tag accordingly:

```bash
git tag -a v5 -m "Sundial 5"
git push origin v5
```

For internal/nightly builds, use a decimal version such as `4.1`. Do not publish
it with a public `v*` release tag; the release workflow rejects decimal versions.
Do not use `v5.0.0`; the public stable tag is the integer `v5`.

The workflow publishes the three APKs, the Linux AppImage, its
`.AppImage.zsync` sidecar and `SHA256SUMS`. Check the release page, install the
arm64 APK on the device, verify the production certificate, and confirm the About
screen shows **Sundial 5**. Download and run the AppImage on Linux. FlatPark is
notified by the release workflow and re-pins this AppImage on its own; Flathub is
deferred.

## Obtainium

Point Obtainium at the GitHub repository and use the release assets. Prefer the
`arm64-v8a` APK for modern phones. The version code comes from the `+N` build
number in `pubspec.yaml`; the displayed version name is the integer or decimal
product version.

## F-Droid and other stores

No F-Droid metadata ships yet. F-Droid's inclusion policy requires active
development for at least 6 months unless the app has proven users or the author
maintains other F-Droid apps; the first commit is 2026-11-08, so the rule clears
around 2027-05-08 (the proven-users exception can be argued with release
downloads). The fastlane/fdroiddata recipe is also not prepared; the ML Kit
dependency was replaced with PaddleOCR PP-OCRv6 on 2026-12-30, so the FOSS
dependency gate is clear. F-Droid signs with its own key, so users cannot update
from the GitHub APK without reinstalling. Plan F-Droid after the 6-month point,
not for the current release.

IzzyOnDroid is not planned: its inclusion policy rejects apps created in whole or
in part with generative AI tools, which applies to this codebase. OpenAPK is the
optional Android index; it links to the GitHub release and needs no account.

- License: GPL-3.0-only, with the attribution terms in `ADDITIONAL_TERMS.md`.
- No accounts, ads, tracking, telemetry or non-free dependencies.
- The package id is `app.sundial.Sundial` and must not change.

## Release checklist

- [ ] `dart run tool/release_version.dart check-public-tag <tag>` passes.
- [ ] `flutter analyze --fatal-infos` is clean.
- [ ] `flutter test` and `(cd packages/sundial_core && dart test)` pass.
- [ ] Generated sources and formatting are clean.
- [ ] Both debug builds pass before the release build.
- [ ] Version and build number are bumped.
- [ ] The release APK is signed with the production fingerprint, not the debug key.
- [ ] APK package id, version name and per-ABI version code match the tag.
- [ ] `SHA256SUMS` matches the uploaded files.
- [ ] The About screen shows the license and upstream attribution.
- [ ] Linux AppImage metadata validates and the packaged app smoke-runs.
- [ ] The Flatpak builds, launches and seeds its own database in the sandbox.
- [ ] The Flatpak requests no home filesystem access and hides the icon switch.
- [ ] `.AppImage.zsync` is attached; `zsyncmake` is a hard packaging requirement.
- [ ] FlatPark package tested in the sandbox and PR opened.
- [ ] Backup export/import was tried on the release build.
- [ ] The real-device notification checklist was run.

#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root"

bundle=build/linux/x64/release/bundle
out=build/linux/package
tools=build/linux/package-tools
version="${1:-$(dart run tool/release_version.dart display)}"
output="$out/Sundial-${version}-x86_64.AppImage"

appimagetool_version=1.9.0
appimagetool_sha256=46fdd785094c7f6e545b61afcfb0f3d98d8eab243f644b4b17698c01d06083d1
runtime_version=20251108
runtime_sha256=2fca8b443c92510f1483a883f60061ad09b46b978b2631c807cd873a47ec260d

if [[ ! "$version" =~ ^[0-9]+(\.[0-9]+)?$ ]]; then
  echo "Invalid AppImage version: $version" >&2
  exit 1
fi
if [ "$(uname -m)" != x86_64 ]; then
  echo "Sundial AppImages are currently built for x86_64 only." >&2
  exit 1
fi
for command in curl sha256sum desktop-file-validate appstreamcli zsyncmake; do
  if ! command -v "$command" >/dev/null 2>&1; then
    echo "Required packaging command not found: $command" >&2
    if [ "$command" = zsyncmake ]; then
      echo 'Install zsync (Fedora: sudo dnf install zsync; Debian/Ubuntu: sudo apt-get install zsync).' >&2
    fi
    exit 1
  fi
done
for file in \
  "$bundle/sundial" \
  "$bundle/lib/libapp.so" \
  "$bundle/data/flutter_assets/AssetManifest.bin" \
  "$bundle/share/applications/app.sundial.Sundial.desktop" \
  "$bundle/share/icons/hicolor/512x512/apps/app.sundial.Sundial.png" \
  "$bundle/share/metainfo/app.sundial.Sundial.metainfo.xml"; do
  if [ ! -f "$file" ]; then
    echo "Missing Linux release bundle file: $file" >&2
    echo "Run flutter build linux --release first." >&2
    exit 1
  fi
done

download() {
  local target="$1"
  local url="$2"
  local expected="$3"
  if [ ! -f "$target" ] || ! printf '%s  %s\n' "$expected" "$target" | sha256sum --check --status; then
    curl -fL --retry 3 --retry-delay 2 -o "$target" "$url"
  fi
  printf '%s  %s\n' "$expected" "$target" | sha256sum --check
}

rm -rf "$out"
mkdir -p "$out/AppDir/usr/bin" "$out/AppDir/usr/share/doc/sundial" "$tools"

cp -a "$bundle/sundial" "$bundle/data" "$bundle/lib" "$out/AppDir/usr/bin/"
mkdir -p "$out/AppDir/usr/share/applications" "$out/AppDir/usr/share/icons" "$out/AppDir/usr/share/metainfo"
cp -a "$bundle/share/applications/." "$out/AppDir/usr/share/applications/"
cp -a "$bundle/share/icons/." "$out/AppDir/usr/share/icons/"
cp -a "$bundle/share/metainfo/." "$out/AppDir/usr/share/metainfo/"
cp "$out/AppDir/usr/share/metainfo/app.sundial.Sundial.metainfo.xml" \
  "$out/AppDir/usr/share/metainfo/app.sundial.Sundial.appdata.xml"
cp "$bundle/share/applications/app.sundial.Sundial.desktop" "$out/AppDir/"
cp "$bundle/share/icons/hicolor/512x512/apps/app.sundial.Sundial.png" "$out/AppDir/"
ln -s app.sundial.Sundial.png "$out/AppDir/.DirIcon"
ln -s usr/bin/sundial "$out/AppDir/AppRun"
cp LICENSE ADDITIONAL_TERMS.md CREDITS.md "$out/AppDir/usr/share/doc/sundial/"

appimagetool="$tools/appimagetool-$appimagetool_version-x86_64.AppImage"
runtime="$tools/runtime-$runtime_version-x86_64"
download "$appimagetool" \
  "https://github.com/AppImage/appimagetool/releases/download/$appimagetool_version/appimagetool-x86_64.AppImage" \
  "$appimagetool_sha256"
download "$runtime" \
  "https://github.com/AppImage/type2-runtime/releases/download/$runtime_version/runtime-x86_64" \
  "$runtime_sha256"
chmod +x "$appimagetool"

desktop-file-validate "$out/AppDir/app.sundial.Sundial.desktop"
appstreamcli validate "$out/AppDir/usr/share/metainfo/app.sundial.Sundial.metainfo.xml"
# appimagetool 1.9.0 runs its own zsyncmake into the working directory; run it
# from the output directory so that sidecar lands next to the AppImage.
(
  cd "$out"
  ARCH=x86_64 "$root/$appimagetool" --appimage-extract-and-run --runtime-file "$root/$runtime" \
    -u 'gh-releases-zsync|GabrieleAncillai|Sundial|latest|Sundial-*-x86_64.AppImage.zsync' \
    "$root/$out/AppDir" "$root/$output"
)
test -s "$output"
zsyncmake \
  -u "https://github.com/GabrieleAncillai/Sundial/releases/latest/download/$(basename "$output")" \
  -o "$output.zsync" "$output"
test -s "$output.zsync"
printf 'Built %s and %s\n' "$output" "$output.zsync"

#!/usr/bin/env bash
# Build and install the Flatpak from the current working tree.
#
# The committed manifest pulls the release tag from GitHub. This script swaps
# that source for a local directory so unreleased changes can be tested.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
manifest="$root/linux/flatpak/app.sundial.Sundial.yml"
cache="${XDG_CACHE_HOME:-$HOME/.cache}/sundial/flatpak"
local_manifest="$cache/app.sundial.Sundial.yml"

for command in flatpak flatpak-builder; do
  if ! command -v "$command" >/dev/null 2>&1; then
    echo "Required packaging command not found: $command" >&2
    exit 1
  fi
done

mkdir -p "$cache"
awk -v root="$root" '
  /# BEGIN SUNDIAL SOURCE/ {
    print "      - type: dir"
    print "        path: \"" root "\""
    print "        skip:"
    print "          - .git"
    print "          - .dart_tool"
    print "          - build"
    print "          - doc-personal"
    skip = 1
    next
  }
  /# END SUNDIAL SOURCE/ { skip = 0; next }
  !skip { print }
' "$manifest" > "$local_manifest"

# The build directory must live outside the source tree; flatpak-builder copies
# the source and would otherwise recurse into its own working files.
install_args=(--user --force-clean --state-dir="$cache/state" "$cache/build" "$local_manifest")
if [ "${SUNDIAL_FLATPAK_NO_INSTALL:-0}" != 1 ]; then
  install_args=(--install "${install_args[@]}")
fi
flatpak-builder "${install_args[@]}" "$@"

if [ "${SUNDIAL_FLATPAK_NO_INSTALL:-0}" != 1 ]; then
  echo 'Installed app.sundial.Sundial. Run it with:'
  echo '  flatpak run app.sundial.Sundial'
fi

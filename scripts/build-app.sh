#!/usr/bin/env bash
# Builds build/OpenUnikey.app (release by default) and signs it with the
# identity from scripts/signing-identity.sh. With the "OpenUnikey Dev"
# certificate (see README) the Accessibility permission survives rebuilds;
# with the ad-hoc fallback macOS asks for it again after each build.
#
#   scripts/build-app.sh [--imk] [release|debug]
#
# By default the app types through its event tap. --imk (or OPENUNIKEY_IMK=1)
# builds it for the InputMethodKit flow instead: the input method installed by
# scripts/build-input-method.sh types, and the app only switches input sources.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
if [[ "${1:-}" == "--imk" ]]; then export OPENUNIKEY_IMK=1; shift; fi
CONFIG="${1:-release}"
if [[ $# -gt 1 || ( "$CONFIG" != "release" && "$CONFIG" != "debug" ) ]]; then
  echo "Usage: $0 [--imk] [release|debug]" >&2
  exit 2
fi
FLOW="event tap"
if [[ "${OPENUNIKEY_IMK:-}" == "1" ]]; then FLOW="InputMethodKit"; fi
APP="$ROOT/build/OpenUnikey.app"

IDENTITY="$("$ROOT/scripts/signing-identity.sh")" # fails without the certificate

cd "$ROOT"
swift build -c "$CONFIG" --product OpenUnikey
BIN_DIR="$(swift build -c "$CONFIG" --show-bin-path)"

# Never swap the bundle under a running, trusted tap.
if pkill -x OpenUnikey; then
  echo "Stopped the running OpenUnikey; open it again after the build."
fi
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/OpenUnikey" "$APP/Contents/MacOS/OpenUnikey"
cp "$ROOT/Packaging/Info.plist" "$APP/Contents/Info.plist"

codesign --force --sign "$IDENTITY" "$APP"
echo "Built $APP for the $FLOW flow (signed with: $IDENTITY)"

for dir in "$HOME/Library/Input Methods" "/Library/Input Methods"; do
  if [[ "$FLOW" == "event tap" && -e "$dir/OpenUnikeyIM.app" ]]; then
    echo "Note: $dir/OpenUnikeyIM.app is still installed. This build does not use it"
    echo "and leaves its input source whenever it gets selected; remove it with"
    echo "scripts/build-input-method.sh --uninstall"
  fi
done
if [[ "$FLOW" == "InputMethodKit" ]]; then
  echo "Install the input method too: scripts/build-input-method.sh"
fi

#!/bin/bash
# Builds LiveIsland.app into ./build without needing Xcode, then installs it: it replaces the
# installed copy (in ~/Documents/App if that folder exists, else /Applications or
# ~/Applications, wherever it is) and opens it.
# INSTALL=0 only builds; releases and CI never install.
set -euo pipefail
cd "$(dirname "$0")/.."

# 1. The now-playing adapter (vendored, BSD-3), built once and reused. It's built for macOS 14
#    like the app: left to CMake, it would only load on the SDK's own macOS version.
ADAPTER_SRC="ThirdParty/mediaremote-adapter"
ADAPTER_BUILD=".build/mediaremote-adapter-macos14"
ADAPTER_FRAMEWORK="$ADAPTER_BUILD/MediaRemoteAdapter.framework"
if [ ! -d "$ADAPTER_FRAMEWORK" ]; then
    command -v cmake >/dev/null || { echo "cmake is required to build the media adapter (brew install cmake)"; exit 1; }
    cmake -S "$ADAPTER_SRC" -B "$ADAPTER_BUILD" -DCMAKE_BUILD_TYPE=Release -DCMAKE_OSX_DEPLOYMENT_TARGET=14.0 >/dev/null
    cmake --build "$ADAPTER_BUILD" --target MediaRemoteAdapter -j 8 >/dev/null
fi

# 2. The app. UNIVERSAL=1 builds for Intel Macs too (releases do).
ARCHS=()
[ "${UNIVERSAL:-0}" = 1 ] && ARCHS=(--arch arm64 --arch x86_64)
# ${ARCHS[@]+…}: macOS's bash 3.2 calls an empty array unbound under `set -u`.
swift build -c release ${ARCHS[@]+"${ARCHS[@]}"}
BIN="$(swift build -c release ${ARCHS[@]+"${ARCHS[@]}"} --show-bin-path)/LiveIsland"

APP="build/LiveIsland.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/LiveIsland"
cp Resources/Info.plist "$APP/Contents/Info.plist"
[ -f Resources/AppIcon.icns ] && cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp -R "$ADAPTER_FRAMEWORK" "$APP/Contents/Resources/"
cp "$ADAPTER_SRC/bin/mediaremote-adapter.pl" "$APP/Contents/Resources/"
cp "$ADAPTER_SRC/LICENSE" "$APP/Contents/Resources/MediaRemoteAdapter-LICENSE.txt"

# Local installs are signed with the Mac's Apple Development identity when it has one, so
# privacy grants (Full Disk Access, Accessibility, Calendar…) survive rebuilds: macOS ties them
# to the signature, and an ad-hoc one changes with every build. Releases and CI stay ad hoc
# (RELEASE.sh re-signs with a Developer ID when given one). Set SIGN_ID to override.
SIGN="${SIGN_ID:-}"
if [ -z "$SIGN" ] && [ "${INSTALL:-1}" = 1 ] && [ -z "${CI:-}" ]; then
    SIGN=$(security find-identity -v -p codesigning 2>/dev/null | awk '/"Apple Development/ {print $2; exit}')
fi
SIGN="${SIGN:--}"
codesign --force --sign "$SIGN" "$APP/Contents/Resources/MediaRemoteAdapter.framework" >/dev/null
codesign --force --options runtime --entitlements Resources/LiveIsland.entitlements --sign "$SIGN" "$APP" >/dev/null
echo "Built $(pwd)/$APP"

# 3. Install. The old copy stays until the new one is in place, so a failed copy loses nothing.
[ "${INSTALL:-1}" = 1 ] && [ -z "${CI:-}" ] || exit 0
# The author keeps the apps they run in ~/Documents/App; everyone else gets /Applications.
if [ -d "$HOME/Documents/App" ]; then
    DEST="$HOME/Documents/App/LiveIsland.app"
else
    DEST="/Applications/LiveIsland.app"
    [ ! -d "$DEST" ] && [ -d "$HOME/Applications/LiveIsland.app" ] && DEST="$HOME/Applications/LiveIsland.app"
fi
if pgrep -x LiveIsland >/dev/null; then
    pkill -x LiveIsland || true   # quits cleanly: it handles SIGTERM and stops the media adapter
    for _ in $(seq 50); do pgrep -x LiveIsland >/dev/null || break; sleep 0.1; done
fi
NEW="$DEST.new"
rm -rf "$NEW"
ditto "$APP" "$NEW"
rm -rf "$DEST"
mv "$NEW" "$DEST"
open "$DEST"
echo "Installed $DEST"

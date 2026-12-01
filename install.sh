#!/bin/bash
# Build Better Space (Release) and install it into /Applications.
#
#   ./install.sh
#
# Quits the running copy, replaces /Applications/Better Space.app, removes the
# old "Better Space Debug.app", and launches the new build. The build is signed
# ad hoc, so macOS asks for the Accessibility permission again after each install.
set -euo pipefail

cd "$(dirname "$0")"

APP_NAME="Better Space"
BUNDLE_ID="pro.betterspace.BetterSpace"
BUILD_DIR="build/install"
DEST="/Applications/${APP_NAME}.app"

mkdir -p "$BUILD_DIR"
echo "==> Building ${APP_NAME} (Release)…"
if ! xcodebuild -project BetterCmdTab.xcodeproj -scheme "BetterCmdTab" -configuration Release \
    -derivedDataPath "$BUILD_DIR" \
    CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= \
    build > "$BUILD_DIR.log" 2>&1; then
  echo "❌ Build failed. Errors:"
  grep -A3 "error:" "$BUILD_DIR.log" || tail -30 "$BUILD_DIR.log"
  exit 1
fi

BUILT="${BUILD_DIR}/Build/Products/Release/${APP_NAME}.app"
[ -d "$BUILT" ] || { echo "❌ Built app not found at $BUILT"; exit 1; }

echo "==> Quitting the running copy…"
osascript -e "quit app id \"${BUNDLE_ID}\"" 2>/dev/null || true
osascript -e "quit app id \"${BUNDLE_ID}.debug\"" 2>/dev/null || true
sleep 1
pkill -x "$APP_NAME" 2>/dev/null || true
pkill -x "${APP_NAME} Debug" 2>/dev/null || true

echo "==> Installing to ${DEST}…"
rm -rf "$DEST" "/Applications/${APP_NAME} Debug.app"
cp -R "$BUILT" "$DEST"

# A new ad hoc signature makes the old Accessibility entry stale: clear it so
# macOS asks again cleanly.
tccutil reset Accessibility "$BUNDLE_ID" >/dev/null 2>&1 || true

echo "==> Launching…"
open "$DEST"
echo "✅ Done. Grant Accessibility to ${APP_NAME} when asked."

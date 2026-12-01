#!/bin/bash
# Build Better Space (Release) and install it into /Applications.
#
#   ./install.sh
#
# Quits the running copy, replaces /Applications/Better Space.app, removes the
# old "Better Space Debug.app", and launches the new build.
#
# The app is signed with a local self-signed certificate ("Better Space Local"),
# created in your login keychain the first time. Because the signature stays the
# same across builds, macOS keeps the Accessibility permission after updates.
set -euo pipefail

cd "$(dirname "$0")"

APP_NAME="Better Space"
BUNDLE_ID="pro.betterspace.BetterSpace"
BUILD_DIR="build/install"
DEST="/Applications/${APP_NAME}.app"
SIGN_ID="Better Space Local"
ENTITLEMENTS="BetterCmdTab/BetterCmdTab.entitlements"
FIRST_SIGNING=0

ensure_signing_identity() {
  if security find-certificate -c "$SIGN_ID" >/dev/null 2>&1; then
    return
  fi
  echo "==> Creating the signing certificate \"$SIGN_ID\" (one time only)…"
  FIRST_SIGNING=1
  local tmp
  tmp=$(mktemp -d)
  cat > "$tmp/cert.cnf" <<CNF
[req]
distinguished_name = dn
x509_extensions = ext
prompt = no
[dn]
CN = $SIGN_ID
[ext]
basicConstraints = critical,CA:false
keyUsage = critical,digitalSignature
extendedKeyUsage = critical,codeSigning
CNF
  /usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 3650 \
    -config "$tmp/cert.cnf" -keyout "$tmp/key.pem" -out "$tmp/cert.pem" >/dev/null 2>&1
  /usr/bin/openssl pkcs12 -export -inkey "$tmp/key.pem" -in "$tmp/cert.pem" \
    -name "$SIGN_ID" -out "$tmp/id.p12" -passout pass:betterspace >/dev/null 2>&1
  security import "$tmp/id.p12" -k "$HOME/Library/Keychains/login.keychain-db" \
    -P betterspace -T /usr/bin/codesign >/dev/null
  echo "   macOS may ask for your password to trust the certificate for code signing."
  security add-trusted-cert -r trustRoot -p codeSign \
    -k "$HOME/Library/Keychains/login.keychain-db" "$tmp/cert.pem"
  rm -rf "$tmp"
}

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

ensure_signing_identity

echo "==> Signing with \"$SIGN_ID\"…"
if [ -d "$BUILT/Contents/Frameworks" ]; then
  for nested in "$BUILT"/Contents/Frameworks/*; do
    codesign --force --options runtime --sign "$SIGN_ID" "$nested"
  done
fi
codesign --force --options runtime --entitlements "$ENTITLEMENTS" --sign "$SIGN_ID" "$BUILT"
codesign --verify --strict "$BUILT"

echo "==> Quitting the running copy…"
osascript -e "quit app id \"${BUNDLE_ID}\"" 2>/dev/null || true
osascript -e "quit app id \"${BUNDLE_ID}.debug\"" 2>/dev/null || true
sleep 1
pkill -x "$APP_NAME" 2>/dev/null || true
pkill -x "${APP_NAME} Debug" 2>/dev/null || true

echo "==> Installing to ${DEST}…"
rm -rf "$DEST" "/Applications/${APP_NAME} Debug.app"
cp -R "$BUILT" "$DEST"

# The first install with the new certificate replaces the old ad hoc
# signature: clear that stale Accessibility entry once so macOS asks cleanly.
# Later installs keep the same signature, so the permission stays.
if [ "$FIRST_SIGNING" = 1 ]; then
  tccutil reset Accessibility "$BUNDLE_ID" >/dev/null 2>&1 || true
fi

echo "==> Launching…"
open "$DEST"
if [ "$FIRST_SIGNING" = 1 ]; then
  echo "✅ Done. Grant Accessibility to ${APP_NAME} one last time; later updates keep it."
else
  echo "✅ Done."
fi

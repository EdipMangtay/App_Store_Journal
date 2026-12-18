#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="${1:-$(tr -d '[:space:]' < VERSION)}"
PROJECT_BUILD="$(xcodebuild -project LiquidityEdge.xcodeproj -scheme LiquidityEdge -configuration Release -showBuildSettings 2>/dev/null | awk -F ' = ' '/^[[:space:]]*CURRENT_PROJECT_VERSION =/{print $2; exit}' | tr -d '[:space:]')"
if [[ -z "$PROJECT_BUILD" ]]; then
  echo "ERROR: Could not read CURRENT_PROJECT_VERSION from LiquidityEdge.xcodeproj." >&2
  exit 1
fi
EXPECTED_BUILD="${BUILD_NUMBER:-$PROJECT_BUILD}"
ARCHIVE_PATH="${ARCHIVE_OUTPUT_PATH:-$PWD/build/appstore/Journivex-$VERSION.xcarchive}"
APP_BUNDLE="$ARCHIVE_PATH/Products/Applications/Journivex.app"
ENTITLEMENTS="$PWD/LiquidityEdge/Resources/LiquidityEdge.entitlements"

rm -rf "$ARCHIVE_PATH"
mkdir -p "$(dirname "$ARCHIVE_PATH")"

SIGN_ARGS=()
EXPECTED_APPLE_DIST=0
if [[ -n "${DEVELOPMENT_TEAM:-}" ]]; then
  echo "Archiving Mac App Store build for Team: $DEVELOPMENT_TEAM (Version $VERSION, Build $EXPECTED_BUILD)"
  SIGN_ARGS=(
    DEVELOPMENT_TEAM="$DEVELOPMENT_TEAM"
    CODE_SIGN_STYLE=Automatic
    CODE_SIGN_IDENTITY="Apple Distribution"
  )
  EXPECTED_APPLE_DIST=1
else
  echo "No DEVELOPMENT_TEAM set; creating local ad-hoc sandboxed archive for structural pre-submission validation (Version $VERSION, Build $EXPECTED_BUILD)."
  SIGN_ARGS=(
    CODE_SIGN_IDENTITY="-"
    CODE_SIGN_STYLE=Manual
    DEVELOPMENT_TEAM=""
    CODE_SIGNING_ALLOWED=YES
  )
fi

xcodebuild -quiet archive \
  -project LiquidityEdge.xcodeproj \
  -scheme LiquidityEdge \
  -configuration Release \
  -archivePath "$ARCHIVE_PATH" \
  ARCHS='arm64 x86_64' \
  ONLY_ACTIVE_ARCH=NO \
  ENABLE_APP_SANDBOX=YES \
  ENABLE_HARDENED_RUNTIME=YES \
  CODE_SIGN_ENTITLEMENTS="$ENTITLEMENTS" \
  MARKETING_VERSION="$VERSION" \
  CURRENT_PROJECT_VERSION="$EXPECTED_BUILD" \
  "${SIGN_ARGS[@]}"

echo "=== Verifying Mac App Store Bundle Requirements ==="
plutil -lint "$APP_BUNDLE/Contents/Info.plist"
plutil -lint "$APP_BUNDLE/Contents/Resources/PrivacyInfo.xcprivacy"

PLIST="$APP_BUNDLE/Contents/Info.plist"
ACTUAL_BUNDLE_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$PLIST")"
ACTUAL_DISPLAY_NAME="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleDisplayName' "$PLIST")"
ACTUAL_VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$PLIST")"
ACTUAL_BUILD="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$PLIST")"
ACTUAL_MIN_OS="$(/usr/libexec/PlistBuddy -c 'Print :LSMinimumSystemVersion' "$PLIST")"

test "$ACTUAL_BUNDLE_ID" = "com.liquidityedge.journal"
test "$ACTUAL_DISPLAY_NAME" = "Journivex"
test "$ACTUAL_VERSION" = "$VERSION"
test "$ACTUAL_BUILD" = "$EXPECTED_BUILD"
test "$(/usr/libexec/PlistBuddy -c 'Print :ITSAppUsesNonExemptEncryption' "$PLIST")" = "false"
test "$(/usr/libexec/PlistBuddy -c 'Print :LSApplicationCategoryType' "$PLIST")" = "public.app-category.finance"
test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleDevelopmentRegion' "$PLIST")" = "tr"
test "$ACTUAL_MIN_OS" = "14.0"

ARCHS="$(lipo -archs "$APP_BUNDLE/Contents/MacOS/Journivex")"
[[ " $ARCHS " == *' arm64 '* && " $ARCHS " == *' x86_64 '* ]] || {
  echo "Universal binary check failed: $ARCHS" >&2
  exit 1
}

ENT_XML="$(mktemp -t journivex-entitlements.XXXXXX.plist)"
trap 'rm -f "$ENT_XML"' EXIT
codesign -d --entitlements - --xml "$APP_BUNDLE" > "$ENT_XML" 2>/dev/null
plutil -lint "$ENT_XML" >/dev/null
test "$(/usr/libexec/PlistBuddy -c 'Print :com.apple.security.app-sandbox' "$ENT_XML")" = "true"
test "$(/usr/libexec/PlistBuddy -c 'Print :com.apple.security.files.user-selected.read-write' "$ENT_XML")" = "true"
if /usr/libexec/PlistBuddy -c 'Print :com.apple.security.network.client' "$ENT_XML" >/dev/null 2>&1; then
  echo "Unexpected network client entitlement detected!" >&2
  exit 1
fi
codesign --verify --deep --strict "$APP_BUNDLE"

SIGN_INFO="$(codesign -dvv "$APP_BUNDLE" 2>&1 || true)"
if grep -q "Signature=adhoc" <<< "$SIGN_INFO"; then
  SIGN_CLASS="AD-HOC LOCAL ONLY (not signed with Apple Distribution; valid for local structural validation only)"
  if [[ "$EXPECTED_APPLE_DIST" == "1" ]]; then
    echo "ERROR: DEVELOPMENT_TEAM was provided but archive fell back to ad-hoc signing." >&2
    exit 1
  fi
elif grep -q "Authority=Apple Distribution:" <<< "$SIGN_INFO"; then
  SIGN_CLASS="APPLE DISTRIBUTION SIGNED ($(grep -m1 '^Authority=' <<< "$SIGN_INFO"))"
else
  SIGN_CLASS="CUSTOM CERTIFICATE ($(grep -m1 '^Authority=' <<< "$SIGN_INFO" || echo 'Unknown'))"
fi

echo "PASS: Mac App Store archive structurally verified at $ARCHIVE_PATH"
echo "  Display Name: $ACTUAL_DISPLAY_NAME"
echo "  Bundle ID: $ACTUAL_BUNDLE_ID"
echo "  Version / Build: $ACTUAL_VERSION ($ACTUAL_BUILD — matched configured project build $EXPECTED_BUILD)"
echo "  Minimum macOS: $ACTUAL_MIN_OS"
echo "  Universal archs: $ARCHS"
echo "  Sandbox: enabled (com.apple.security.app-sandbox = true, user-selected.read-write = true, zero network entitlement)"
echo "  Signing: $SIGN_CLASS"
echo "  PrivacyInfo.xcprivacy: bundled & valid"
echo "  ITSAppUsesNonExemptEncryption: false"
echo "  Copyright: $(/usr/libexec/PlistBuddy -c 'Print :NSHumanReadableCopyright' "$PLIST")"

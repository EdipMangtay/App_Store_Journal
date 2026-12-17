#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="${1:-$(tr -d '[:space:]' < VERSION)}"
ARCHIVE_PATH="$PWD/build/appstore/Journivex-$VERSION.xcarchive"
APP_BUNDLE="$ARCHIVE_PATH/Products/Applications/Journivex.app"
ENTITLEMENTS="$PWD/LiquidityEdge/Resources/LiquidityEdge.entitlements"

rm -rf "$ARCHIVE_PATH"
mkdir -p "$(dirname "$ARCHIVE_PATH")"

SIGN_ARGS=()
if [[ -n "${DEVELOPMENT_TEAM:-}" ]]; then
  echo "Archiving signed Mac App Store build for Team: $DEVELOPMENT_TEAM"
  SIGN_ARGS=(
    DEVELOPMENT_TEAM="$DEVELOPMENT_TEAM"
    CODE_SIGN_STYLE=Automatic
    CODE_SIGN_IDENTITY="Apple Distribution"
  )
else
  echo "No DEVELOPMENT_TEAM set; creating local sandboxed archive for pre-submission validation."
  SIGN_ARGS=(
    CODE_SIGN_IDENTITY="-"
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
  "${SIGN_ARGS[@]}"

echo "=== Verifying Mac App Store Bundle Requirements ==="
plutil -lint "$APP_BUNDLE/Contents/Info.plist"
plutil -lint "$APP_BUNDLE/Contents/Resources/PrivacyInfo.xcprivacy"

PLIST="$APP_BUNDLE/Contents/Info.plist"
test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$PLIST")" = "com.liquidityedge.journal"
test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleDisplayName' "$PLIST")" = "Journivex"
test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$PLIST")" = "$VERSION"
test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$PLIST")" = "700"
test "$(/usr/libexec/PlistBuddy -c 'Print :ITSAppUsesNonExemptEncryption' "$PLIST")" = "false"
test "$(/usr/libexec/PlistBuddy -c 'Print :LSApplicationCategoryType' "$PLIST")" = "public.app-category.finance"
test "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleDevelopmentRegion' "$PLIST")" = "tr"
test "$(/usr/libexec/PlistBuddy -c 'Print :LSMinimumSystemVersion' "$PLIST")" = "14.0"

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
  SIGN_CLASS="AD-HOC LOCAL ONLY (not signed with Apple Distribution; valid for local validation only)"
else
  SIGN_CLASS="$(grep -m1 '^Authority=' <<< "$SIGN_INFO" || echo 'Custom certificate')"
fi

echo "PASS: Mac App Store archive verified at $ARCHIVE_PATH"
echo "  Display Name: $(/usr/libexec/PlistBuddy -c 'Print :CFBundleDisplayName' "$PLIST")"
echo "  Bundle ID: $(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$PLIST")"
echo "  Version / Build: $(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$PLIST") ($(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$PLIST"))"
echo "  Universal archs: $ARCHS"
echo "  Sandbox: enabled (com.apple.security.app-sandbox = true, user-selected.read-write = true, zero network entitlement)"
echo "  Signing: $SIGN_CLASS"
echo "  PrivacyInfo.xcprivacy: bundled & valid"
echo "  ITSAppUsesNonExemptEncryption: false"
echo "  Copyright: $(/usr/libexec/PlistBuddy -c 'Print :NSHumanReadableCopyright' "$PLIST")"

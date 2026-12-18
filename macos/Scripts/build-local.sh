#!/bin/bash
# Build native host-CPU-optimized Release app (e.g., Apple M3 Pro with -target-cpu apple-m3 + ThinLTO + WMO + CMO).
set -euo pipefail
cd "$(dirname "$0")/.."
TASK_DEVELOPER_DIR=/Library/Developer/CommandLineTools
TASK_APP_DIR="$PWD/build/local/Logverna.app"
mkdir -p "$TASK_APP_DIR/Contents/MacOS" "$TASK_APP_DIR/Contents/Resources"
TASK_SOURCES=()
while IFS= read -r source; do TASK_SOURCES+=("$source"); done < <(find Logverna -name '*.swift' -print | sort)

# Auto-detect exact host Apple Silicon microarchitecture for native instruction scheduling & fusion
HOST_ARCH="$(uname -m)"
HOST_BRAND="$(sysctl -n machdep.cpu.brand_string 2>/dev/null || echo "")"
CPU_FLAGS=()
if [[ "$HOST_ARCH" == "arm64" ]]; then
    case "$HOST_BRAND" in
        *"M4"*) CPU_FLAGS=(-target-cpu apple-m4 -Xcc -mcpu=apple-m4) ;;
        *"M3"*) CPU_FLAGS=(-target-cpu apple-m3 -Xcc -mcpu=apple-m3) ;;
        *"M2"*) CPU_FLAGS=(-target-cpu apple-m2 -Xcc -mcpu=apple-m2) ;;
        *"M1"*) CPU_FLAGS=(-target-cpu apple-m1 -Xcc -mcpu=apple-m1) ;;
    esac
fi

echo "Building native Release binary for: ${HOST_BRAND:-$HOST_ARCH} (${CPU_FLAGS[*]:-generic})"

DEVELOPER_DIR="$TASK_DEVELOPER_DIR" "$TASK_DEVELOPER_DIR/usr/bin/swiftc" \
    -swift-version 5 \
    -target "${HOST_ARCH}-apple-macosx14.0" \
    -sdk "$TASK_DEVELOPER_DIR/SDKs/MacOSX.sdk" \
    -plugin-path /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/usr/lib/swift/host/plugins \
    -parse-as-library \
    -O \
    -whole-module-optimization \
    -cross-module-optimization \
    -lto=llvm-thin \
    "${CPU_FLAGS[@]}" \
    -Xlinker -dead_strip \
    -module-name LiquidityEdge \
    -emit-executable \
    "${TASK_SOURCES[@]}" \
    -o "$TASK_APP_DIR/Contents/MacOS/Logverna"

# Strip non-global local symbols for tighter L1i instruction cache footprint (128 KB L1i on M3 Pro)
strip -x "$TASK_APP_DIR/Contents/MacOS/Logverna" 2>/dev/null || true

TASK_VERSION="$(tr -d '[:space:]' < VERSION)"
TASK_BUILD_NUM="$(xcodebuild -project Logverna.xcodeproj -scheme Logverna -configuration Release -showBuildSettings 2>/dev/null | awk -F ' = ' '/^[[:space:]]*CURRENT_PROJECT_VERSION =/{print $2; exit}' | tr -d '[:space:]')"
TASK_BUILD_NUM="${TASK_BUILD_NUM:-701}"
cat > "$TASK_APP_DIR/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd"><plist version="1.0"><dict><key>CFBundleDisplayName</key><string>Logverna</string><key>CFBundleExecutable</key><string>Logverna</string><key>CFBundleIdentifier</key><string>com.liquidityedge.journal</string><key>CFBundleName</key><string>Logverna</string><key>CFBundlePackageType</key><string>APPL</string><key>CFBundleShortVersionString</key><string>${TASK_VERSION}</string><key>CFBundleVersion</key><string>${TASK_BUILD_NUM}</string><key>LSMinimumSystemVersion</key><string>14.0</string><key>NSHighResolutionCapable</key><true/></dict></plist>
PLIST
TASK_ICONSET="$PWD/build/local/AppIcon.iconset"
mkdir -p "$TASK_ICONSET"
for icon in Logverna/Resources/Assets.xcassets/AppIcon.appiconset/*.png; do
    filename="$(basename "$icon")"
    cp "$icon" "$TASK_ICONSET/${filename/@1x/}"
done
/usr/bin/iconutil -c icns "$TASK_ICONSET" -o "$TASK_APP_DIR/Contents/Resources/AppIcon.icns"
/usr/libexec/PlistBuddy -c 'Add :CFBundleIconFile string AppIcon' "$TASK_APP_DIR/Contents/Info.plist"
codesign --force --sign - "$TASK_APP_DIR"
echo "Built: $TASK_APP_DIR"

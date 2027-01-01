#!/bin/bash
# Usage: ./build.sh [install]   (install copies the app to /Applications)
set -euo pipefail
cd "$(dirname "$0")"
APP=build/Kalends.app
MIN=$(/usr/libexec/PlistBuddy -c 'Print LSMinimumSystemVersion' Info.plist)
rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
swiftc -O -swift-version 5 -target "arm64-apple-macos$MIN" Sources/*.swift -o "$APP/Contents/MacOS/Kalends"
cp Info.plist "$APP/Contents/Info.plist"
ICONS=build/AppIcon.iconset
rm -rf "$ICONS"; mkdir -p "$ICONS"
for SIZE in 16 32 128 256 512; do
  sips -z $SIZE $SIZE assets/AppIcon.png --out "$ICONS/icon_${SIZE}x${SIZE}.png" >/dev/null
  sips -z $((SIZE * 2)) $((SIZE * 2)) assets/AppIcon.png --out "$ICONS/icon_${SIZE}x${SIZE}@2x.png" >/dev/null
done
iconutil -c icns "$ICONS" -o "$APP/Contents/Resources/AppIcon.icns"
ID=$(security find-identity -v -p codesigning | grep "Developer ID Application" | head -1 | awk '{print $2}' || true)
# Sandboxed from the start, because the App Store requires it.
codesign --force --sign "${ID:--}" --options runtime --entitlements Kalends.entitlements "$APP"
echo "built $APP"
if [ "${1:-}" = "install" ]; then
  # Not ~/Applications: on macOS 27, menu bar managers such as Hidden Bar can't keep an icon visible from there.
  rm -rf /Applications/Kalends.app
  cp -R "$APP" /Applications/ && echo "installed /Applications/Kalends.app"
fi

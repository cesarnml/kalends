#!/bin/bash
# Usage: ./build.sh [install]   (install copies the app to /Applications)
#        ./build.sh --store     (for the App Store: no Sparkle, in build/store)
# Fetches Sparkle (the update framework) once into build/, checked against a pinned hash.
set -euo pipefail
cd "$(dirname "$0")"
STORE=; [ "${1:-}" != --store ] || STORE=1
APP=build/Kalends.app; [ -z "$STORE" ] || APP=build/store/Kalends.app
MIN=$(/usr/libexec/PlistBuddy -c 'Print LSMinimumSystemVersion' Info.plist)
SPARKLE_VERSION=2.11.0
SPARKLE_SHA256=34940e60a4f8a0b1c3bcbb8a6ecc15a0708b55d0b667e9a3bfc732df354bb89e
SPARKLE=build/Sparkle-$SPARKLE_VERSION

if [ -z "$STORE" ] && [ ! -d "$SPARKLE" ]; then
  mkdir -p build
  curl -fsSL -o "$SPARKLE.tar.xz" \
    "https://github.com/sparkle-project/Sparkle/releases/download/$SPARKLE_VERSION/Sparkle-$SPARKLE_VERSION.tar.xz"
  echo "$SPARKLE_SHA256  $SPARKLE.tar.xz" | shasum -a 256 -c - >/dev/null
  rm -rf "$SPARKLE.tmp"; mkdir "$SPARKLE.tmp"
  tar -xJf "$SPARKLE.tar.xz" -C "$SPARKLE.tmp"
  mv "$SPARKLE.tmp" "$SPARKLE"; rm "$SPARKLE.tar.xz"
fi

rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
LINK=(); [ -n "$STORE" ] || LINK=(-F "$SPARKLE" -framework Sparkle -Xlinker -rpath -Xlinker @executable_path/../Frameworks)
# Sources/Updates.swift leaves Sparkle out when it can't be found.
swiftc -O -swift-version 5 -target "arm64-apple-macos$MIN" ${LINK[@]+"${LINK[@]}"} Sources/*.swift -o "$APP/Contents/MacOS/Kalends"
cp Info.plist "$APP/Contents/Info.plist"
ICONS=build/AppIcon.iconset
rm -rf "$ICONS"; mkdir -p "$ICONS"
for SIZE in 16 32 128 256 512; do
  sips -z $SIZE $SIZE assets/AppIcon.png --out "$ICONS/icon_${SIZE}x${SIZE}.png" >/dev/null
  sips -z $((SIZE * 2)) $((SIZE * 2)) assets/AppIcon.png --out "$ICONS/icon_${SIZE}x${SIZE}@2x.png" >/dev/null
done
iconutil -c icns "$ICONS" -o "$APP/Contents/Resources/AppIcon.icns"

ID=$(security find-identity -v -p codesigning | grep "Developer ID Application" | head -1 | awk '{print $2}' || true)
# Hardened runtime needs a team ID to load Sparkle, so ad-hoc builds go without it.
SIGN=(codesign --force --sign "${ID:--}"); [ -z "$ID" ] || SIGN+=(--options runtime)
ENTITLEMENTS=build/Kalends.entitlements
cp Kalends.entitlements "$ENTITLEMENTS"
if [ -n "$STORE" ]; then
  for KEY in SUFeedURL SUPublicEDKey SUEnableAutomaticChecks SUAllowsAutomaticUpdates SUScheduledCheckInterval SUEnableInstallerLauncherService; do
    /usr/libexec/PlistBuddy -c "Delete $KEY" "$APP/Contents/Info.plist"
  done
else
  FW="$APP/Contents/Frameworks/Sparkle.framework"
  mkdir -p "$APP/Contents/Frameworks"
  ditto "$SPARKLE/Sparkle.framework" "$FW"
  # Installer.xpc installs the update from outside the sandbox. Downloader.xpc is only for apps that can't go online themselves.
  rm -rf "$FW/Versions/B/XPCServices/Downloader.xpc"
  # Lets the sandboxed app talk to that installer.
  LOOKUP="com.apple.security.temporary-exception.mach-lookup.global-name" BUNDLE=$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' Info.plist)
  /usr/libexec/PlistBuddy -c "Add $LOOKUP array" -c "Add $LOOKUP: string $BUNDLE-spks" -c "Add $LOOKUP: string $BUNDLE-spki" "$ENTITLEMENTS"
  # Inside out; Sparkle's docs say not to use --deep.
  "${SIGN[@]}" "$FW/Versions/B/XPCServices/Installer.xpc"
  "${SIGN[@]}" "$FW/Versions/B/Autoupdate"
  "${SIGN[@]}" "$FW/Versions/B/Updater.app"
  "${SIGN[@]}" "$FW"
fi
# Sandboxed from the start, because the App Store requires it.
"${SIGN[@]}" --entitlements "$ENTITLEMENTS" "$APP"
echo "built $APP"
if [ "${1:-}" = "install" ]; then
  # Not ~/Applications: on macOS 27, menu bar managers such as Hidden Bar can't keep an icon visible from there.
  rm -rf /Applications/Kalends.app
  cp -R "$APP" /Applications/ && echo "installed /Applications/Kalends.app"
fi

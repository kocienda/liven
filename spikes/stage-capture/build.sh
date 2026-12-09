#!/bin/sh
# Build StageSpike.app and install it in ~/Applications, signed with the Developer ID identity,
# hardened runtime on, no entitlements: the posture the Liven stage agent would ship with.
#
# It is installed, not left beside the source, because an app LaunchServices has no record of
# cannot be listed for a Screen Recording grant (notes.md, "Where the app lives").
set -eu
HERE=$(cd "$(dirname "$0")" && pwd)
WORK=$(mktemp -d)
APP="$WORK/StageSpike.app"
mkdir -p "$APP/Contents/MacOS"
cp "$HERE/Info.plist" "$APP/Contents/Info.plist"
swiftc -swift-version 5 -O -o "$APP/Contents/MacOS/StageSpike" "$HERE/main.swift"
IDENTITY=$(security find-identity -v -p codesigning | awk '/Developer ID Application:/ {print $2; exit}')
codesign --force --options runtime --timestamp=none --sign "$IDENTITY" "$APP"
mkdir -p "$HOME/Applications"
rm -rf "$HOME/Applications/StageSpike.app"
mv "$APP" "$HOME/Applications/StageSpike.app"
rmdir "$WORK"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$HOME/Applications/StageSpike.app"
codesign -dv "$HOME/Applications/StageSpike.app" 2>&1 | grep -E 'Identifier|flags|TeamIdentifier'

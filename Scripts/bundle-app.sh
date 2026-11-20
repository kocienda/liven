#!/bin/sh
# Build the app with SwiftPM and wrap it as Liven.app (ad hoc signed), so it launches with `open Liven.app`. Pass
# --debug for a debug build. The Info.plist and the icon are the same ones the Xcode project uses (App/).
#
#   Scripts/bundle-app.sh [--debug] [--out /path/to/Liven.app]
set -e
cd "$(dirname "$0")/.."
CONFIG=release
OUT="$PWD/Liven.app"
while [ $# -gt 0 ]; do
  case "$1" in
    --debug) CONFIG=debug ;;
    --out) OUT="$2"; shift ;;
    *) echo "usage: Scripts/bundle-app.sh [--debug] [--out /path/to/Liven.app]" >&2; exit 2 ;;
  esac
  shift
done
swift build -c "$CONFIG" --product LivenApp
BIN="$(swift build -c "$CONFIG" --show-bin-path)"
rm -rf "$OUT"
mkdir -p "$OUT/Contents/MacOS" "$OUT/Contents/Resources"
cp "$BIN/LivenApp" "$OUT/Contents/MacOS/Liven"
cp App/AppIcon.icns "$OUT/Contents/Resources/"
sed -e 's/\$(PRODUCT_BUNDLE_IDENTIFIER)/com.kocienda.liven/' -e 's/\$(EXECUTABLE_NAME)/Liven/' \
    App/Info.plist > "$OUT/Contents/Info.plist"
codesign --force --deep --sign - "$OUT" >/dev/null 2>&1
echo "$OUT"

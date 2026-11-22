#!/bin/sh
# Build the app with SwiftPM and wrap it as Liven.app, so it launches with `open Liven.app`, then quit the Liven
# running from that bundle, if one is, and open the new one; --no-launch skips that. Pass --debug for a debug build.
# The Info.plist and the icon are the same ones the Xcode project uses (App/). The bundle
# also carries what the AI reads and runs, the reference, docs/liven.md, and the liven command, and the presets the
# app installs into a library, App/Presets, all in Contents/Resources.
#
# Signing: with a Developer ID Application certificate in the keychain the bundle is signed with it, inside out, as
# Tug's is. That gives every build the same designated requirement, so what macOS has let Liven reach, the Desktop,
# Documents and the like, holds across rebuilds; an ad hoc signature is new each build and macOS asks again. With no
# such certificate it signs ad hoc.
#
#   Scripts/bundle-app.sh [--debug] [--out /path/to/Liven.app] [--no-launch]
set -e
cd "$(dirname "$0")/.."
CONFIG=release
OUT="$PWD/Liven.app"
LAUNCH=1
while [ $# -gt 0 ]; do
  case "$1" in
    --debug) CONFIG=debug ;;
    --out) OUT="$2"; shift ;;
    --no-launch) LAUNCH=0 ;;
    *) echo "usage: Scripts/bundle-app.sh [--debug] [--out /path/to/Liven.app] [--no-launch]" >&2; exit 2 ;;
  esac
  shift
done
swift build -c "$CONFIG" --product LivenApp
swift build -c "$CONFIG" --product liven
BIN="$(swift build -c "$CONFIG" --show-bin-path)"
IDENTITY="$(security find-identity -v -p codesigning 2>/dev/null | awk -F'"' '/Developer ID Application:/ {print $2; exit}')"
[ -n "$IDENTITY" ] || IDENTITY=-
# The Liven running from this bundle, if any: quit before the bundle is replaced, so no window goes on running a
# build that is no longer on disk. It is found by the folder it runs from (`-ef`), since one folder has several paths
# here (/u is a link to the Mounts folder), and its own file may be gone already, replaced by an earlier build.
ours() {
  for pid in $(pgrep -x Liven 2>/dev/null); do
    exe="$(ps -o comm= -p "$pid" 2>/dev/null)"
    [ -n "$exe" ] && [ "$(dirname "$exe")" -ef "$OUT/Contents/MacOS" ] && return 0
  done
  return 1
}
RUNNING=0
if [ "$LAUNCH" = 1 ] && ours; then
  RUNNING=1
  osascript -e 'tell application id "com.kocienda.liven" to quit' >/dev/null 2>&1 || true
  for _ in 1 2 3 4 5 6 7 8 9 10; do ours || break; sleep 0.5; done
fi
rm -rf "$OUT"
mkdir -p "$OUT/Contents/MacOS" "$OUT/Contents/Resources"
cp "$BIN/LivenApp" "$OUT/Contents/MacOS/Liven"
cp App/AppIcon.icns "$OUT/Contents/Resources/"
cp docs/liven.md "$OUT/Contents/Resources/"
cp -R App/Presets "$OUT/Contents/Resources/Presets"
cp "$BIN/liven" "$OUT/Contents/Resources/liven"
sed -e 's/\$(PRODUCT_BUNDLE_IDENTIFIER)/com.kocienda.liven/' -e 's/\$(EXECUTABLE_NAME)/Liven/' \
    App/Info.plist > "$OUT/Contents/Info.plist"
# Inside out: the command it carries, then the bundle.
codesign --force --sign "$IDENTITY" "$OUT/Contents/Resources/liven"
codesign --force --sign "$IDENTITY" "$OUT"
[ "$IDENTITY" = - ] && echo "note: no Developer ID Application certificate; signed ad hoc, so macOS will ask for folder access again after each build" >&2
echo "$OUT"
if [ "$LAUNCH" = 1 ] && [ "$RUNNING" = 1 ]; then open "$OUT"; fi

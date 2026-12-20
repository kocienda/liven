#!/bin/sh
# Draw Liven's icon, Liven Dev's icon and the scene files' document icon with Liven itself (frame 0 of
# App/icon.toml, App/icon-dev.toml and App/document.toml) and pack them as App/AppIcon.icns,
# App/AppIcon-dev.icns and App/DocumentIcon.icns, which the bundle script and the Xcode project both ship.
#
#   Scripts/make-icon.sh
set -e
cd "$(dirname "$0")/.."
# shellcheck disable=SC2046
swift build $(Scripts/build-config.sh optimized args) --product liven >/dev/null
LIVEN="$(Scripts/build-config.sh optimized link)/liven"

# pack <scene> <icns>: draw the scene's frame 0 at 1024 px and pack it with every smaller size.
pack() {
  SET="$(mktemp -d)/icon.iconset"
  mkdir -p "$SET"
  "$LIVEN" still "$1" --out "$SET/icon_512x512@2x.png" >/dev/null
  for px in 16 32 128 256 512; do
    sips -z $px $px "$SET/icon_512x512@2x.png" --out "$SET/icon_${px}x${px}.png" >/dev/null
    d=$((px * 2))
    [ $px -lt 512 ] && sips -z $d $d "$SET/icon_512x512@2x.png" --out "$SET/icon_${px}x${px}@2x.png" >/dev/null
  done
  iconutil -c icns "$SET" -o "$2"
  rm -rf "$(dirname "$SET")"
  echo "$2"
}

pack App/icon.toml App/AppIcon.icns
pack App/icon-dev.toml App/AppIcon-dev.icns
pack App/document.toml App/DocumentIcon.icns

#!/bin/sh
# Which app a Liven build is: the one place that says what each is called. `build` and the Justfile ask here and spell
# no bundle id, product name or icon name of their own.
#
#   Scripts/build-identity.sh <profile>           every field, one `<field> <value>` a line
#   Scripts/build-identity.sh <profile> <field>   one field's value
#
#   profile   bundle-id                product-name   icon-name
#   liven     com.kocienda.liven       Liven          AppIcon
#   dev       com.kocienda.liven.dev   Liven Dev      AppIcon-dev
#
# Liven is the app the user works in, and the one that owns the `.liven` type. Liven Dev is a second app with its own
# settings and its own folders under Application Support, for trying a build without disturbing Liven. Which app a
# build is says nothing of how it is compiled: that is Scripts/build-config.sh's, and either app can be built either
# way.
#
# The product name is the app's name, its bundle's (`<product-name>.app`) and its executable's; the icon name is the
# icon file in App/, less `.icns`. The profile alone chooses: a worktree's build takes the identity of its profile.
set -e
usage() { echo "usage: $0 <liven|dev> [bundle-id|product-name|icon-name]" >&2; exit 2; }
[ $# -ge 1 ] && [ $# -le 2 ] || usage

case "$1" in
  liven) ID=com.kocienda.liven; NAME=Liven; ICON=AppIcon ;;
  dev) ID=com.kocienda.liven.dev; NAME="Liven Dev"; ICON=AppIcon-dev ;;
  *) echo "build-identity: unknown profile '$1'" >&2; usage ;;
esac

case "${2-}" in
  "") printf 'bundle-id %s\nproduct-name %s\nicon-name %s\n' "$ID" "$NAME" "$ICON" ;;
  bundle-id) echo "$ID" ;;
  product-name) echo "$NAME" ;;
  icon-name) echo "$ICON" ;;
  *) echo "build-identity: unknown field '$2'" >&2; usage ;;
esac

#!/bin/sh
# The identity of a Liven build: the one place that says what each variant is called. `build` and the Justfile ask
# here and spell no bundle id, product name or icon name of their own.
#
#   Scripts/build-identity.sh <profile>           every field, one `<field> <value>` a line
#   Scripts/build-identity.sh <profile> <field>   one field's value
#
#   profile   bundle-id                  product-name   icon-name
#   release   com.kocienda.liven         Liven          AppIcon
#   debug     com.kocienda.liven.debug   Liven-debug    AppIcon-debug
#
# The product name is the app's name, its bundle's (`<product-name>.app`) and its executable's; the icon name is the
# icon file in App/, less `.icns`. The profile alone chooses: a worktree's build takes the identity of its profile.
set -e
usage() { echo "usage: $0 <debug|release> [bundle-id|product-name|icon-name]" >&2; exit 2; }
[ $# -ge 1 ] && [ $# -le 2 ] || usage

case "$1" in
  release) ID=com.kocienda.liven; NAME=Liven; ICON=AppIcon ;;
  debug) ID=com.kocienda.liven.debug; NAME=Liven-debug; ICON=AppIcon-debug ;;
  *) echo "build-identity: unknown profile '$1'" >&2; usage ;;
esac

case "${2-}" in
  "") printf 'bundle-id %s\nproduct-name %s\nicon-name %s\n' "$ID" "$NAME" "$ICON" ;;
  bundle-id) echo "$ID" ;;
  product-name) echo "$NAME" ;;
  icon-name) echo "$ICON" ;;
  *) echo "build-identity: unknown field '$2'" >&2; usage ;;
esac

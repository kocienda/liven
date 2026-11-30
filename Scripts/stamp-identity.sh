#!/bin/sh
# Write the Info.plist of one build identity: the profile's plist from App/, with its placeholders filled by what
# Scripts/build-identity.sh answers for the profile.
#
#   Scripts/stamp-identity.sh <profile> <Info.plist to write>
#
# The placeholders are Xcode's own names, so the project builds from the same files: $(PRODUCT_BUNDLE_IDENTIFIER),
# $(PRODUCT_NAME) (the app's name, twice), $(EXECUTABLE_NAME), which is the product name, and $(LIVEN_APP_ICON).
#
# The release app is App/Info.plist and the debug app App/Info-debug.plist, which differ in one thing: only the
# release app exports and owns the scene type. Two apps that both exported `com.kocienda.liven-scene` and claimed it
# as Owner would leave it to LaunchServices which one a double-clicked scene opens in, and whose icon the Finder
# shows for it. So the debug app declares the type as imported and claims it at rank Alternate: it still opens a
# `.liven` file, and Liven stays the one a double-click reaches.
set -e
[ $# -eq 2 ] || { echo "usage: $0 <debug|release> <Info.plist to write>" >&2; exit 2; }
PROFILE="$1"
HERE="$(dirname "$0")"
ID="$("$HERE/build-identity.sh" "$PROFILE" bundle-id)"
NAME="$("$HERE/build-identity.sh" "$PROFILE" product-name)"
ICON="$("$HERE/build-identity.sh" "$PROFILE" icon-name)"
if [ "$PROFILE" = debug ]; then FROM="$HERE/../App/Info-debug.plist"; else FROM="$HERE/../App/Info.plist"; fi

sed -e "s/\$(PRODUCT_BUNDLE_IDENTIFIER)/$ID/" -e "s/\$(PRODUCT_NAME)/$NAME/" -e "s/\$(EXECUTABLE_NAME)/$NAME/" \
    -e "s/\$(LIVEN_APP_ICON)/$ICON/" "$FROM" > "$2"
if grep -q '\$(' "$2"; then
  echo "stamp-identity: a placeholder was left unfilled in $2:" >&2
  grep '\$(' "$2" >&2
  exit 1
fi

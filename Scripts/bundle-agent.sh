#!/bin/sh
# Put Liven's agent inside a Liven.app, sign it, and register it with LaunchServices.
#
#   Scripts/bundle-agent.sh <bin> <app> <identity>
#
# <bin> is the SwiftPM bin folder holding the built LivenAgent, <app> the Liven.app being bundled, and <identity> the
# signing identity, or - to sign ad hoc. The agent goes to <app>/Contents/Helpers/LivenAgent.app with App/Agent-Info.plist,
# whose bundle id, com.kocienda.liven.agent, is the same for every build: a grant is keyed to it, so the debug app, the
# release app and a worktree's build share one. It is signed with the hardened runtime and no entitlements, before the app
# around it is signed. It never runs from there, since macOS charges a Screen Recording request from an app nested in
# another to the outer app: the app's bundled liven installs it at ~/Library/Application Support/Liven/Agent/ and
# registers it there, as `liven grants` does whenever the installed one differs, so LaunchServices has a record of it
# and macOS can list it for the grant. `build` and the Xcode project's bundling phase both call this, after the bundled
# liven is in place.
set -e
[ $# -eq 3 ] || { echo "usage: $0 <bin> <app> <identity>" >&2; exit 2; }
BIN=$1
APP=$2
IDENTITY=$3
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
[ -x "$BIN/LivenAgent" ] || { echo "bundle-agent: no LivenAgent in $BIN" >&2; exit 1; }

AGENT="$APP/Contents/Helpers/LivenAgent.app"
rm -rf "$AGENT"
mkdir -p "$AGENT/Contents/MacOS"
cp "$ROOT/App/Agent-Info.plist" "$AGENT/Contents/Info.plist"
cp "$BIN/LivenAgent" "$AGENT/Contents/MacOS/LivenAgent"
codesign --force --options runtime --sign "$IDENTITY" "$AGENT"
"$APP/Contents/Resources/liven" grants --install

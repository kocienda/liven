#!/bin/sh
# The PreToolUse hook of the parts chain (.claude/settings.json): refuses a hand edit of a baton's state line, which
# only `just parts state` moves. Passes everything where the tool is not built, so a fresh checkout is never blocked.
root=$(cd "$(dirname "$0")/.." && pwd)
tool="$root/Tools/parts/.build/release/parts"
[ -x "$tool" ] || exit 0
exec "$tool" hook

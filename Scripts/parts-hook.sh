#!/bin/sh
# The PreToolUse hook of the parts chain (.claude/settings.json): refuses an edit of a subject's ledger,
# `parts/<subject>.ledger`, which only `just parts` writes, and of the tool, `Tools/parts/`, outside a subject's Close
# (`Hook` in Tools/parts). Passes everything where the tool is not built, so a fresh checkout is never blocked.
root=$(cd "$(dirname "$0")/.." && pwd)
tool="$root/Tools/parts/.build/release/parts"
[ -x "$tool" ] || exit 0
exec "$tool" hook "$root"

#!/bin/sh
# The UserPromptSubmit hook of the parts chain (.claude/settings.json): records the user's word, a prompt that starts
# `/part <subject> approved`, `/part <subject> faults: …` or `/part <subject> raw: …`, into the subject's ledger
# (`UserWord` in Tools/parts). Only the user's own prompt reaches this hook, so the word it records is theirs. Passes
# everything where the tool is not built, so a fresh checkout is never blocked; the session's commands for the word
# refuse either way, so an unrecorded word is never taken as given.
root=$(cd "$(dirname "$0")/.." && pwd)
tool="$root/Tools/parts/.build/release/parts"
[ -x "$tool" ] || exit 0
exec "$tool" word "$root"

#!/bin/sh
# The UserPromptSubmit hook of the parts chain (.claude/settings.json): records the user's word, a prompt that starts
# `/part <subject> approved`, `/part <subject> faults: …` or `/part <subject> raw: …`, into the subject's ledger
# (`UserWord` in Tools/parts). Only the user's own prompt reaches this hook, so the word it records is theirs.
#
# It runs the tool only where the tool is the source's: built, and stamped by `just parts` with the digest
# `Scripts/parts-digest.sh` gives of the source as it stands. Otherwise a prompt that starts `/part` is blocked, with the
# reason shown to the user, until `just parts` builds it again, so a word is never lost to a tool that does not know it;
# any other prompt passes, so a checkout that never uses the chain is never blocked.
root=$(cd "$(dirname "$0")/.." && pwd)
tool="$root/Tools/parts/.build/release/parts"
if [ -x "$tool" ] && [ "$(cat "$tool.source" 2>/dev/null)" = "$("$root/Scripts/parts-digest.sh" "$root")" ]; then
    exec "$tool" word "$root"
fi

prompt=$(plutil -extract prompt raw -o - - 2>/dev/null) || exit 0
prompt=${prompt#"${prompt%%[![:space:]]*}"}
case "$prompt" in
    /part|/part[[:space:]]*) ;;
    *) exit 0 ;;
esac
if [ -x "$tool" ]; then why="is stale: it was not built from the source as it stands"; else why="is not built"; fi
printf '%s' "{\"decision\":\"block\",\"reason\":\"parts: nothing was recorded. The parts tool, which judges the chain, $why. Run \`just parts\` in a terminal, then send the prompt again.\"}"
exit 0

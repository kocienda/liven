#!/bin/sh
# The PreToolUse hook of the parts chain (.claude/settings.json): refuses an edit of a subject's ledger,
# `parts/<subject>.ledger`, which only `just parts` writes, and of the tool, `Tools/parts/`, outside a subject's Close
# (`Hook` in Tools/parts).
#
# It runs the tool only where the tool is the source's: built, and stamped by `just parts` with the digest
# `Scripts/parts-digest.sh` gives of the source as it stands. Otherwise the judge is stale or absent, and a call that
# reaches the chain's pages, batons and ledgers under `parts/` is denied until `just parts` builds it again, while a call
# that touches none of them passes, so a checkout that never uses the chain is never blocked. An edit of the tool's own
# source is still handed to a stale tool, whose rule lets it through only at a subject's Close: that edit is what made
# it stale, and denying it would leave a Close unable to mend a source that does not build.
root=$(cd "$(dirname "$0")/.." && pwd)
tool="$root/Tools/parts/.build/release/parts"
if [ -x "$tool" ] && [ "$(cat "$tool.source" 2>/dev/null)" = "$("$root/Scripts/parts-digest.sh" "$root")" ]; then
    exec "$tool" hook "$root"
fi

event=$(cat)
field() { printf '%s' "$event" | plutil -extract "$1" raw -o - - 2>/dev/null; }
name=$(field tool_name)
case "$name" in
    Edit|MultiEdit|Write|NotebookEdit)
        path=$(field tool_input.file_path) || path=$(field tool_input.notebook_path) || exit 0
        case "$path" in /*) ;; *) path="$root/$path" ;; esac
        case "$path" in
            "$root/parts/"*) chain=yes ;;
            "$root/Tools/parts/"*) tool_source=yes ;;
        esac ;;
    Bash)
        command=$(field tool_input.command) || exit 0
        rest=$(printf '%s' "$command" | sed -e "s#$root/Tools/parts##g" -e 's#Tools/parts##g')
        if printf '%s' "$rest" | grep -Eq "(^|[[:space:]\"'=(<>|;&])(\./)?parts/|$root/parts/"; then
            chain=yes
        elif [ "$rest" != "$command" ]; then
            tool_source=yes
        fi ;;
esac

if [ -n "${tool_source:-}" ] && [ -x "$tool" ]; then
    printf '%s' "$event" | "$tool" hook "$root"
    exit $?
fi
if [ -n "${chain:-}${tool_source:-}" ]; then
    if [ -x "$tool" ]; then why="is stale: it was not built from the source as it stands"; else why="is not built"; fi
    printf '%s' "{\"hookSpecificOutput\":{\"hookEventName\":\"PreToolUse\",\"permissionDecision\":\"deny\",\"permissionDecisionReason\":\"The parts tool, which judges the chain, $why. Run \`just parts\` to build it, then try again.\"}}"
fi
exit 0

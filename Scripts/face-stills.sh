#!/bin/sh
# Draws every person of the carried casts, and the emoji `face`, at rest and 480 px, one PNG each, into a folder:
#
#   Scripts/face-stills.sh <out folder> [<liven>]
#
# With `--framed`, each is drawn as a sprite of a small movie on one fixed frame, which shows the person alone and
# not the frame a member drawn alone is fitted to; and with `--rev <commit>` after it, from the member's file as that
# commit had it, read by the engine as built now:
#
#   Scripts/face-stills.sh --framed [--rev <commit>] <out folder> [<liven>]
#
# for comparing a change to how a face is drawn: run it before and after into two folders and `cmp` each file,
# which `Scripts/face-stills.sh --compare <before> <after>` does, naming each file that differs with how many bytes.
# The cast is read from this tree's `Sources/LivenKit/Styles`, never from a built bundle, so an edited member is
# drawn as edited. `liven` is `.build/release/liven` unless given; build it first (`swift build -c release --product liven`).
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)

if [ "${1:-}" = "--compare" ]; then
    before=$2; after=$3; differ=0; count=0
    for f in "$before"/*.png; do
        name=$(basename "$f"); count=$((count + 1))
        if [ ! -f "$after/$name" ]; then echo "missing: $name"; differ=$((differ + 1)); continue; fi
        if ! cmp -s "$f" "$after/$name"; then
            echo "differs: $name ($(cmp -l "$f" "$after/$name" 2>/dev/null | wc -l | tr -d ' ') bytes of the files)"
            differ=$((differ + 1))
        fi
    done
    echo "$count stills, $differ differ"
    [ "$differ" -eq 0 ]
    exit
fi

framed=0; rev=
if [ "${1:-}" = "--framed" ]; then framed=1; shift; fi
if [ "${1:-}" = "--rev" ]; then rev=$2; shift 2; fi
out=${1:?usage: face-stills.sh [--framed [--rev <commit>]] <out folder> [<liven>]}
liven=${2:-$root/.build/release/liven}
styles=$root/Sources/LivenKit/Styles
[ -x "$liven" ] || { echo "face-stills: no liven at $liven; build it with: swift build -c release --product liven" >&2; exit 1; }
mkdir -p "$out"
export LIVEN_CARRIED_STYLES="$styles"
failed=0
for style in neomod tooled; do
    for file in "$styles/$style/props"/*.toml; do
        name=$(basename "$file" .toml)
        if [ "$name" != face ] && ! grep -q '^category = "people"' "$file"; then continue; fi
        if [ "$framed" -eq 1 ]; then
            work=$(mktemp -d); mkdir "$work/props"
            if [ -n "$rev" ]; then
                git -C "$root" show "$rev:Sources/LivenKit/Styles/$style/props/$name.toml" >"$work/props/$name.toml"
            else
                cp "$file" "$work/props/$name.toml"
            fi
            printf 'size = [720, 720]\nfps = 30\n\n[style]\nname = "%s"\n\n[[shape]]\ncast-member = "%s"\nat = [360, 360]\nsize = 480\n' "$style" "$name" >"$work/movie.toml"
            "$liven" still "$work/movie.toml" --out "$out/$style-$name.png" >/dev/null || { echo "face-stills: $style $name did not draw" >&2; failed=1; }
            rm -rf "$work"
        elif ! "$liven" still "$name" --style "$style" --size 480 --out "$out/$style-$name.png" >/dev/null; then
            echo "face-stills: $style $name did not draw" >&2; failed=1
        fi
    done
done
echo "$(ls "$out"/*.png | wc -l | tr -d ' ') stills in $out"
exit $failed

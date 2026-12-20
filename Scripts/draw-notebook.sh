#!/bin/sh
# Draw a notebook's folios: Scripts/draw-notebook.sh <notebook> [folio…], or `just notebook <notebook>`.
#
# A notebook is a folder `notebooks/<notebook>/` of folios, each a Liven movie named `<nn>-<name>.liven` and drawn
# as one still on the folio of `notebooks/folio.liven` (`docs/folios.md`). This script builds this checkout's `liven`
# as ./check-looks builds it, then draws each folio, or only those named by number or name, as
# `notebooks/<notebook>/out/<nn>-<name>.png`, and `00-index.liven` last, since the index places the others' pictures
# from `out/`. A folio that fails to draw is named and the rest are drawn; the script exits 1 where one failed.
#
# `out/` is ignored, as a spike's rounds are. The castings a folio draws live with the reels, so each folio is drawn
# with `--styles reels/styles`.
#
# Each folio is handed its place in the notebook as the data list `sheet` (`--data sheet=out/<name>.sheet.json`),
# which its title block reads: the book (the folder's name), its mark (the book's first letter in capitals), the
# sheet (the folio's two-digit number) and of (how many folios the notebook has, the index not counted). Each is drawn
# with `--folio`, and every fault the check finds (a column running into the title block, a drawing spilling out of
# its window, crossing leaders, overlapping words) is printed as a warning under the folio's name; a warning does not
# fail the run. Where a folio draws leaders, `--folio` also picks their color by what they cross, and the script says
# which.
set -e

[ $# -ge 1 ] || { echo "usage: Scripts/draw-notebook.sh <notebook> [folio…]" >&2; exit 2; }
book=$1
shift
root=$(cd "$(dirname "$0")/.." && pwd -P)
cd "$root"
dir="notebooks/$book"
[ -d "$dir" ] || { echo "draw-notebook: no notebook at $dir" >&2; exit 1; }
out="$dir/out"
mkdir -p "$out"

liven="$root/$(Scripts/build-config.sh optimized bin)/liven"
echo "draw-notebook: building liven"
log=$(mktemp -t draw-notebook-build)
# shellcheck disable=SC2046
if ! swift build $(Scripts/build-config.sh optimized args) --product liven >"$log" 2>&1; then
    echo "draw-notebook: liven did not build" >&2
    cat "$log" >&2
    rm -f "$log"
    exit 1
fi
Scripts/build-config.sh optimized link >/dev/null
tail -1 "$log"
rm -f "$log"

# The folios to draw: those named, by number (`03`) or name (`03-measure`), else all of them; the index last.
folios=""
for movie in "$dir"/[0-9][0-9]-*.liven; do
    [ -f "$movie" ] || continue
    name=$(basename "$movie" .liven)
    [ "$name" = "00-index" ] && continue
    if [ $# -gt 0 ]; then
        wanted=0
        for ask in "$@"; do
            case "$name" in "$ask"|"$ask"-*) wanted=1 ;; esac
        done
        [ $wanted -eq 1 ] || continue
    fi
    folios="$folios $name"
done
[ -f "$dir/00-index.liven" ] && folios="$folios 00-index"
[ -n "$folios" ] || { echo "draw-notebook: no folio in $dir matches" >&2; exit 1; }

# The notebook's count of folios, the index not counted, whichever are drawn; and its mark, the book's first letter.
of=0
for movie in "$dir"/[0-9][0-9]-*.liven; do
    [ -f "$movie" ] || continue
    [ "$(basename "$movie" .liven)" = "00-index" ] && continue
    of=$((of + 1))
done
of=$(printf '%02d' "$of")
mark=$(printf '%s' "$book" | cut -c1 | tr '[:lower:]' '[:upper:]')

tugtool report unit plan "notebook $book" --unit folio --of $folios 2>/dev/null || true
failed=0
warned=0
for name in $folios; do
    tugtool report unit start "notebook $book" "$name" 2>/dev/null || true
    movie="$dir/$name.liven"
    sheet=$(printf '%s' "$name" | cut -c1-2)
    printf '[{"book":"%s","mark":"%s","sheet":"%s","of":"%s"}]\n' "$book" "$mark" "$sheet" "$of" >"$out/$name.sheet.json"
    if "$liven" still "$movie" --styles reels/styles --at 0 --folio --data "sheet=$out/$name.sheet.json" \
        --out "$out/$name.png" >"$out/$name.log" 2>&1; then
        echo "draw-notebook: drew $out/$name.png"
        sed -n 's/^folio-callout: \([^,]*\),.*/draw-notebook: '"$name"': callouts in \1/p' "$out/$name.log"
        if grep -q '^folio: ' "$out/$name.log"; then
            sed -n 's/^folio: /draw-notebook: warning: '"$name"': /p' "$out/$name.log" >&2
            warned=1
        fi
        tugtool report unit done "notebook $book" "$name" pass 2>/dev/null || true
    else
        echo "draw-notebook: $name did not draw" >&2
        cat "$out/$name.log" >&2
        tugtool report unit done "notebook $book" "$name" fail 2>/dev/null || true
        failed=1
    fi
done
tugtool report unit finish "notebook $book" 2>/dev/null || true
[ $warned -eq 0 ] || echo "draw-notebook: some folios have warnings, above" >&2
exit $failed

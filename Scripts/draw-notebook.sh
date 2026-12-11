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

liven="$root/.build/incremental/out/Products/Debug/liven"
echo "draw-notebook: building liven"
log=$(mktemp -t draw-notebook-build)
if ! swift build -c debug --scratch-path .build/incremental -Xswiftc -O --product liven >"$log" 2>&1; then
    echo "draw-notebook: liven did not build" >&2
    cat "$log" >&2
    rm -f "$log"
    exit 1
fi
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

tugtool report unit plan "notebook $book" --unit folio --of $folios 2>/dev/null || true
failed=0
for name in $folios; do
    tugtool report unit start "notebook $book" "$name" 2>/dev/null || true
    movie="$dir/$name.liven"
    if "$liven" still "$movie" --styles reels/styles --at 0 --out "$out/$name.png" >"$out/$name.log" 2>&1; then
        echo "draw-notebook: drew $out/$name.png"
        tugtool report unit done "notebook $book" "$name" pass 2>/dev/null || true
    else
        echo "draw-notebook: $name did not draw" >&2
        cat "$out/$name.log" >&2
        tugtool report unit done "notebook $book" "$name" fail 2>/dev/null || true
        failed=1
    fi
done
tugtool report unit finish "notebook $book" 2>/dev/null || true
exit $failed

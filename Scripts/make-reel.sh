#!/bin/sh
# Make an arc's reel: Scripts/make-reel.sh <arc>, or `just reel <arc>`.
#
# A reel is one Liven movie an arc, `reels/<arc>.liven`, one shot a passage, each passage Before beside After. This
# script builds this checkout's `liven` as ./check-looks builds it, then:
#
#   1. draws each of the reel's small movies, `reels/<arc>-*.liven`, as the still `reels/stills/<name>.png`, which the
#      reel places as a picture where one movie cannot hold both halves of a passage (a style's key, say);
#   2. renders the reel to `<main>/reels/out/<arc>.mp4` in H.264;
#   3. writes `<main>/reels/out/<arc>.png`, one sheet with the middle frame of each passage, two to a row: each frame
#      is drawn as a still into `<main>/reels/out/<arc>-sheet/`, and a small sheet movie written there lays them out.
#
# `<main>` is the repository's main checkout, wherever the script runs: an arc's worktree renders into the main
# checkout's `reels/out/`, so the reel is still there after the arc is joined and its worktree removed. `reels/out/`
# is ignored; the stills are the reel's own pictures and are kept beside it, in the checkout that runs the script.
set -e

[ $# -eq 1 ] || { echo "usage: Scripts/make-reel.sh <arc>" >&2; exit 2; }
arc=$1
root=$(cd "$(dirname "$0")/.." && pwd -P)
cd "$root"
reel="reels/$arc.liven"
[ -f "$reel" ] || { echo "make-reel: no reel at $reel" >&2; exit 1; }
# The main checkout is the folder holding the repository's own `.git`, which every worktree shares.
common=$(git rev-parse --path-format=absolute --git-common-dir)
out="$(dirname "$common")/reels/out"

liven="$root/.build/incremental/out/Products/Debug/liven"
echo "make-reel: building liven"
# The build's own status decides, so a failed build never leaves the reel drawn by a stale `liven`.
log=$(mktemp -t make-reel-build)
if ! swift build -c debug --scratch-path .build/incremental -Xswiftc -O --product liven >"$log" 2>&1; then
    echo "make-reel: liven did not build" >&2
    cat "$log" >&2
    rm -f "$log"
    exit 1
fi
tail -1 "$log"
rm -f "$log"

# 1. The small movies, each drawn as a still at its last frame's moment.
mkdir -p reels/stills
for movie in reels/"$arc"-*.liven; do
    [ -f "$movie" ] || continue
    name=$(basename "$movie" .liven)
    "$liven" still "$movie" --at 0.9 --out "reels/stills/$name.png" >/dev/null
    echo "make-reel: drew reels/stills/$name.png"
done

# 2. The reel, checked first, with what `liven` prints kept in `<out>/<arc>.log` and shown only where it fails.
mkdir -p "$out"
"$liven" check "$reel" > "$out/$arc.log" 2>&1 || { cat "$out/$arc.log" >&2; exit 1; }
"$liven" render "$reel" --movie "$out/$arc.mp4" --codec h264 > "$out/$arc.log" 2>&1 || { cat "$out/$arc.log" >&2; exit 1; }
echo "make-reel: rendered $out/$arc.mp4"

# 3. The sheet: each shot's middle frame, from the shots listing's `<start> s – <end> s` columns.
sheet="$out/$arc-sheet"
rm -rf "$sheet"
mkdir -p "$sheet"
"$liven" shots "$reel" | awk 'NR > 1 { for (i = 1; i <= NF; i++) if ($i == "–") { print $3, ($(i - 2) + $(i + 1)) / 2; break } }' > "$sheet/middles.txt"
count=$(wc -l < "$sheet/middles.txt" | tr -d ' ')
[ "$count" -gt 0 ] || { echo "make-reel: $reel has no shots to make a sheet of" >&2; exit 1; }
rows=$(( (count + 1) / 2 ))
{
    echo "# The sheet of $reel, one middle frame a passage, written by Scripts/make-reel.sh."
    echo "size = [1920, $(( rows * 540 ))]"
    echo "fps = 30"
    echo "end = 1"
    echo "[style]"
    echo "name = \"neomod\""
} > "$sheet/sheet.liven"
n=0
while read -r shot middle; do
    "$liven" still "$reel" --at "$middle" --width 960 --out "$sheet/$shot.png" >/dev/null
    x=$(( (n % 2) * 960 + 480 ))
    y=$(( (n / 2) * 540 + 270 ))
    {
        echo "[[shape]]"
        echo "kind = \"picture\""
        echo "path = \"$shot.png\""
        echo "shadow = false"
        echo "at = [$x, $y]"
        echo "size = [960, 540]"
    } >> "$sheet/sheet.liven"
    n=$(( n + 1 ))
done < "$sheet/middles.txt"
"$liven" still "$sheet/sheet.liven" --at 0 --out "$out/$arc.png" >/dev/null
echo "make-reel: wrote $out/$arc.png"

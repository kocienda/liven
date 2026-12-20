#!/bin/sh
# Make an arc's reel: Scripts/make-reel.sh <arc>, or `just reel <arc>`.
#
# A reel is one Liven movie an arc, `reels/<arc>.liven`, one shot a passage, each passage Before beside After. This
# script builds this checkout's `liven` as ./check-looks builds it, then:
#
#   1. draws each of the reel's small movies, `reels/<arc>-*.liven` with no `[shots]`, as the still
#      `reels/stills/<name>.png`, which the reel places as a picture where one movie cannot hold both halves of a
#      passage (a style's key, say);
#   2. renders the reel to `<main>/reels/out/<arc>.mp4` in H.264;
#   3. writes `<main>/reels/out/<arc>.png`, one sheet with the middle frame of each passage, two to a row: each frame
#      is drawn as a still into `<main>/reels/out/<arc>-sheet/`, and a small sheet movie written there lays them out.
#      A reel whose shots are grouped into scenes is a catalog, a shot a thing to judge, and its sheets are of strips:
#      each shot drawn as a strip of nine frames across its length, every strip on `<arc>.png`, five to a row, and
#      each scene's on a sheet of its own, `<arc>-<scene>.png`, three to a row, each strip under its shot's name.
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

liven="$root/$(Scripts/build-config.sh optimized bin)/liven"
echo "make-reel: building liven"
# The build's own status decides, so a failed build never leaves the reel drawn by a stale `liven`.
log=$(mktemp -t make-reel-build)
# shellcheck disable=SC2046
if ! swift build $(Scripts/build-config.sh optimized args) --product liven >"$log" 2>&1; then
    echo "make-reel: liven did not build" >&2
    cat "$log" >&2
    rm -f "$log"
    exit 1
fi
Scripts/build-config.sh optimized link >/dev/null
tail -1 "$log"
rm -f "$log"

# 1. The small movies, each drawn as a still at its last frame's moment. A movie of shots is a reel of its own, as
#    `jaunt-dial` is beside `jaunt`, and is never one of another reel's stills.
mkdir -p reels/stills
for movie in reels/"$arc"-*.liven; do
    [ -f "$movie" ] || continue
    grep -q '^\[shots\]' "$movie" && continue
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
"$liven" shots "$reel" > "$sheet/shots.txt"
awk '$1 ~ /^[0-9]+$/ { for (i = 1; i <= NF; i++) if ($i == "–") { print $3, ($(i - 2) + $(i + 1)) / 2; break } }' "$sheet/shots.txt" > "$sheet/middles.txt"
count=$(wc -l < "$sheet/middles.txt" | tr -d ' ')
[ "$count" -gt 0 ] || { echo "make-reel: $reel has no shots to make a sheet of" >&2; exit 1; }

# A reel in scenes: a strip a shot, from a quarter second in to a third of a second before its cut.
awk '$1 == "scene" { scene = $2 }
     $1 ~ /^[0-9]+$/ && scene != "" { for (i = 1; i <= NF; i++) if ($i == "–") { print scene, $3, $(i - 2) + 0.25, $(i + 1) - 0.35; break } }' "$sheet/shots.txt" > "$sheet/strips.txt"
if [ -s "$sheet/strips.txt" ]; then
    while read -r scene shot from to; do
        "$liven" still "$reel" --strip "$from,$to,9" --out "$sheet/$shot.png" >/dev/null
    done < "$sheet/strips.txt"
    first=$(awk 'NR == 1 { print $2 }' "$sheet/strips.txt")
    w=$(sips -g pixelWidth "$sheet/$first.png" | awk '/pixelWidth/ { print $2 }')
    h=$(sips -g pixelHeight "$sheet/$first.png" | awk '/pixelHeight/ { print $2 }')
    # lay <sheet movie> <png> <columns> <title>: the strips named on standard input, each under its shot's name.
    lay() {
        cellw=$(( w + 40 ))
        cellh=$(( h + 90 ))
        names=$(cat)
        total=$(echo "$names" | wc -l | tr -d ' ')
        rows=$(( (total + $3 - 1) / $3 ))
        {
            echo "# A sheet of $reel, one strip a shot, written by Scripts/make-reel.sh."
            echo "size = [$(( $3 * cellw + 40 )), $(( rows * cellh + 130 ))]"
            echo "fps = 30"
            echo "end = 1"
            echo "[style]"
            echo "name = \"neomod\""
            echo "[[shape]]"
            echo "kind = \"text\""
            echo "text = \"$4\""
            echo "align = \"left\""
            echo "shadow = false"
            echo "color = \"letter\""
            echo "at = [40, 60]"
            echo "size = 56"
        } > "$1"
        k=0
        for shot in $names; do
            x=$(( (k % $3) * cellw + 40 + w / 2 ))
            y=$(( (k / $3) * cellh + 130 ))
            {
                echo "[[shape]]"
                echo "kind = \"text\""
                echo "text = \"$shot\""
                echo "shadow = false"
                echo "color = \"letter\""
                echo "at = [$x, $(( y + 30 ))]"
                echo "size = 40"
                echo "[[shape]]"
                echo "kind = \"picture\""
                echo "path = \"$shot.png\""
                echo "shadow = false"
                echo "at = [$x, $(( y + 70 + h / 2 ))]"
                echo "size = [$w, $h]"
            } >> "$1"
            k=$(( k + 1 ))
        done
        "$liven" still "$1" --at 0 --out "$2" >/dev/null
        echo "make-reel: wrote $2"
    }
    awk '{ print $2 }' "$sheet/strips.txt" | lay "$sheet/sheet.liven" "$out/$arc.png" 5 "$arc"
    for scene in $(awk '!seen[$1]++ { print $1 }' "$sheet/strips.txt"); do
        awk -v scene="$scene" '$1 == scene { print $2 }' "$sheet/strips.txt" | lay "$sheet/sheet-$scene.liven" "$out/$arc-$scene.png" 3 "$arc: $scene"
    done
    exit 0
fi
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

#!/bin/sh
# Draws every view of the nose's maquette, one still a movie of this folder, into notebooks/nose/out/aim/.
# Run from anywhere: sh notebooks/nose/maquette/draw.sh [view ...]
set -e
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../.." && pwd)
liven="$root/.build/incremental/debug/liven"
out="$root/notebooks/nose/out/aim"
mkdir -p "$out"
if [ $# -eq 0 ]; then set -- $(cd "$here" && ls *.liven | sed 's/\.liven$//'); fi
for view in "$@"; do
  "$liven" still "$here/$view.liven" --styles "$root/reels/styles" --props "$here" --at 0 --out "$out/$view.png"
done

#!/bin/sh
# fit-head: fit MakeHuman's head, by the sliders of `sliders.txt`, to a target of two cells made by `target`.
#
#   fit-head.sh <target.png> <work-dir> [fit flags…]
#
# Run from the checkout's root. The flags given are the fitter's own: each view's pose and lens (`--cell-param`, a view's `x` in its own cell), the rays to
# skip and the rounds. Every slider starts at 0, or at the value a line `name=value` of `<work-dir>/start.txt` gives,
# and is held between -1.5 and 1.5. The front view's three marks are read in cell 0.
set -e
here=spikes/outside-in/head
target=$1
work=$2
shift 2
mkdir -p "$work/props"
params=""
make="$here/make-head.sh {{work}}/props/mh-{{trial}}.toml flat"
while read -r name slider; do
    case "$name" in ''|'#'*) continue ;; esac
    start=0
    if [ -f "$work/start.txt" ]; then
        found=$(sed -n "s/^$name=//p" "$work/start.txt")
        [ -n "$found" ] && start=$found
    fi
    params="$params --param $name=$start:-1.5..1.5"
    make="$make $slider={{$name}}"
done < $here/sliders.txt
exec .build/fit/fit --per-cell --template $here/head-cell.liven.template --target "$target" --cells 2 --work "$work" \
    --liven .build/incremental/debug/liven --rays 120 --step 0.2 --make "$make" $params \
    --mark 255,0,0@0:2 --mark 0,255,0@0:2 --mark 0,0,255@0:2 "$@"

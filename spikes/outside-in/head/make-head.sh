#!/bin/sh
# make-head: write MakeHuman's head as a cast member at the slider weights given.
#
#   make-head.sh <out.toml> <flat | lit> [<slider>=<weight>]…
#
# A slider is `<folder>/<name>@<less>@<more>`, the two target files `<name>-<less>.target` and `<name>-<more>.target`
# under MakeHuman's `targets/`, or several joined by `+` and moved as one, as the two eyes are:
# `nose/nose-scale-depth@decr@incr=0.4`, `eyes/l-eye-trans+eyes/r-eye-trans@down@up=-0.2`.
#
# Run from the checkout's root. `flat` paints the skin gray with the right eye red, the left green and the lips blue,
# for the fitter to read; `lit` paints it as skin under the light. The frame is fixed, so a head keeps its size and
# place whatever its weights.
set -e
D=scratch/outside-in/sources/makehuman/makehuman/data
T=$D/targets
out=$1
kind=$2
shift 2
if [ "$kind" = flat ]; then
    paint="--flat --mesh skin:#808080:body --mesh eyer:#ff0000:helper-r-eye --mesh eyel:#00ff00:helper-l-eye --mark lips:#0000ff:0.35:$T/mouth/mouth-lowerlip-volume-incr.target,$T/mouth/mouth-upperlip-volume-incr.target"
else
    paint="--mesh skin:#c99a7c:body --mesh eyes:#f2efe9:helper-l-eye,helper-r-eye"
fi
pairs=""
for slider in "$@"; do
    weight=${slider##*=}
    spec=${slider%=*}
    names=${spec%%@*}
    ends=${spec#*@}
    for name in $(echo "$names" | tr '+' ' '); do
        pairs="$pairs --pair $T/$name-${ends%@*}.target:$T/$name-${ends#*@}.target=$weight"
    done
done
exec .build/fit/obj2cage $D/3dobjs/base.obj --out "$out" --above 6.25 --frame 78.8:0,7.78,0.57 $paint \
    --target $T/macrodetails/universal-male-young-averagemuscle-averageweight.target=1 \
    --target $T/macrodetails/caucasian-male-young.target=1 $pairs

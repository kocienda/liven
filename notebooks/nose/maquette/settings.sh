#!/bin/sh
# settings.sh: draw the aim's settings, the ends of the nose's range and each motion at full, for the aim folios.
#
#   sh notebooks/nose/maquette/settings.sh      (from the checkout's root; writes notebooks/nose/out/aim/set-*.png)
#
# A target is MakeHuman's plain man at a set of slider weights, cut to the atlas's region. So a setting is drawn
# as the head at those weights, which is the target's own surface over the region with the face around it and no
# cut border. The weights of an axis end are read from `spikes/outside-in/nose/targets/targets.tsv`, never typed;
# a motion is one or two of MakeHuman's expression units at full. Each head is written into scratch as the member
# `setting` and drawn by `set-profile.liven` or `set-front.liven`, which frame it as the views' movies do.
set -e
D=scratch/outside-in/sources/makehuman/makehuman/data
T=$D/targets
U=$T/expression/units/caucasian
tsv=spikes/outside-in/nose/targets/targets.tsv
work=scratch/nose/aim/settings
out=notebooks/nose/out/aim
liven=.build/incremental/debug/liven
[ -x .build/fit/obj2cage ] || xcrun swiftc -O spikes/outside-in/tools/obj2cage.swift -o .build/fit/obj2cage
mkdir -p "$out"

# draw <name> <view> <obj2cage arguments>…
draw() {
    name=$1
    view=$2
    shift 2
    mkdir -p "$work/$name"
    .build/fit/obj2cage $D/3dobjs/base.obj --out "$work/$name/setting.toml" --above 6.25 --frame 394:0,8.22320,1.53640 \
        --mesh skin:#d8a98c:body --mesh eyes:#cfc8be:helper-l-eye,helper-r-eye \
        --target $T/macrodetails/universal-male-young-averagemuscle-averageweight.target=1 \
        --target $T/macrodetails/caucasian-male-young.target=1 "$@" > /dev/null
    awk '{ print } /^color = "#d8a98c"$/ { print "shade = \"#a87459\""; print "inside = \"#2c1812\""; print "material = \"flesh\"" }' \
        "$work/$name/setting.toml" > "$work/$name/setting.tmp"
    mv "$work/$name/setting.tmp" "$work/$name/setting.toml"
    $liven still notebooks/nose/maquette/set-$view.liven --styles reels/styles --props "$work/$name" --at 0 --out "$out/set-$name-$view.png" > /dev/null
    echo "$out/set-$name-$view.png"
}

# The `--pair` arguments of a target of targets.tsv: its sliders' weights, in the order the `sliders` line gives.
pairs() {
    awk -F '\t' -v name="$1" -v T="$T" '
        $1 == "sliders" { n = split($2, s, " ") }
        $1 == "target" && $2 == name && $NF != "-" {
            split($NF, w, " ")
            for (i = 1; i <= n; i++) {
                split(s[i], a, ":"); split(a[2], e, "/")
                printf "--pair %s/nose/nose-%s-%s.target:%s/nose/nose-%s-%s.target=%s ", T, a[1], e[1], T, a[1], e[2], w[i] + 0
            }
        }' "$tsv"
}

draw plain profile
draw plain front
for axis in axis1-less-depth axis1-more-depth axis3-less-angle-at-the-base axis3-more-angle-at-the-base axis4-less-length axis4-more-length; do
    draw $axis profile $(pairs $axis)
done
for axis in axis2-less-width-at-the-wing-feet axis2-more-width-at-the-wing-feet; do
    draw $axis front $(pairs $axis)
done
draw flare front --target $U/nose-left-dilatation.target=1 --target $U/nose-right-dilatation.target=1
draw sneer front --target $U/nose-left-elevation.target=1 --target $U/nose-right-elevation.target=1
draw pinch front --target $U/nose-compression.target=1
draw depress front --target $U/nose-depression.target=1
draw root-line front --target $U/eyebrows-left-down.target=1 --target $U/eyebrows-right-down.target=1
draw smile front --target $U/mouth-corner-puller.target=1

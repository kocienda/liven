#!/bin/sh
# head.sh: write `head.toml`, what the nose's maquette sits on in its stills: MakeHuman's plain man's head, the
# very skin the plain target was cut from, in the maquette's own frame (the root the origin, a fifth of the
# target's units), so a use of it at the nose's `at`, `size` and `turn` continues the patch's surface past its
# cut border. It is ground for the pictures and no part of the aim: nothing reads it but the views' movies.
#
#   tugtool file run -- sh notebooks/nose/maquette/head.sh      (from the checkout's root)
#
# The frame: the spike's head is written as (point - [0, 7.78, 0.57]) * 78.8, where the root stands at
# [0, 34.924, 76.152] (`spikes/outside-in/nose/targets/plain.places`). Five times that scale, about the root.
set -e
D=scratch/outside-in/sources/makehuman/makehuman/data
T=$D/targets
out=notebooks/nose/maquette/head.toml
[ -x .build/fit/obj2cage ] || xcrun swiftc -O spikes/outside-in/tools/obj2cage.swift -o .build/fit/obj2cage
.build/fit/obj2cage $D/3dobjs/base.obj --out "$out" --above 6.25 --frame 394:0,8.22320,1.53640 \
    --mesh skin:#d8a98c:body --mesh eyes:#cfc8be:helper-l-eye,helper-r-eye \
    --target $T/macrodetails/universal-male-young-averagemuscle-averageweight.target=1 \
    --target $T/macrodetails/caucasian-male-young.target=1
# The skin is painted as the maquette's is, so the two read as one surface.
awk '{ print } /^color = "#d8a98c"$/ { print "shade = \"#a87459\""; print "inside = \"#2c1812\""; print "material = \"flesh\"" }' "$out" > "$out.tmp"
mv "$out.tmp" "$out"

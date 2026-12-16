#!/bin/zsh
# Check the skull's skin, the parts of the face built so far (`docs/creatures.md`), by the numbers each part's
# quest passed on:
#   Scripts/check-skin.sh
#
# It is the gate a later part runs before and after it touches `reels/props/skull.toml`, since each part rests on
# the ones before it and a change to a later one can open an earlier one again. It holds two things.
#
# 1. The surfaces, by `liven measure` over `reels/measure/*.measure.toml`, each at the five settings the brow's
#    quest held: the plain person, a heavy brow over a gaunt temple, a Neanderthal's ridge, a ridge of 0.05 and a
#    gaunt temple. No surface crosses itself, none folds past 120 degrees, the brow's skin's sharpest crease is
#    under 95 degrees, and no more of the bone and muscle under a skin shows through it than the baseline, 20
#    vertices for the brow's skin and 34 for the eye's, all outside the skin's border or at the lid. And the nose's
#    lower cartilage built from the nostril's ring (`reels/measure/nose-ring.measure.toml`, the quest `nose-ring`):
#    each of its four meshes crosses itself nowhere.
# 2. The eye, by picture: the right eye drawn open, half shut and shut from the front, from 35 degrees below and
#    from the outer three-quarter view, with the bone in two loud colors, and the bone seen inside the skin's
#    outline counted over the whole picture. None from the front or the three-quarter view; from below 2 px, which
#    stand by the stand-in brow that view draws and not at the eye.
#
# It draws with the `liven` that `./build`, `./check-tests` and `./check-looks` build, and builds nothing but its
# own counter, `Scripts/skin-holes.swift`, into `.build/skin/`. Its pictures go to `.build/skin/` too. About 40 s.
# Exits 1 with each failing line named.
set -u
root=$(cd "$(dirname "$0")/.." && pwd -P)
cd "$root"
liven=.build/incremental/debug/liven
[[ -x $liven ]] || { echo "check-skin: no $liven; run ./check-looks or ./build first" >&2; exit 1; }
out=.build/skin
mkdir -p $out
# A failure is marked by a file, since the surfaces are measured in jobs of their own.
rm -f $out/red
fail() { print "FAIL  $1"; : > $out/red }

# The surfaces. A table's row is the setting, the least clearance, the count under it, the vertices that show
# through, the sharpest crease, the folds past 120 degrees and the crossings, two or more spaces apart.
surface() { # <measure file> <most shows> <sharpest allowed>
  local name=${1:t:r:r} rows
  $liven measure $1 > $out/$name.txt 2>&1 || { fail "$name: liven measure failed, see $out/$name.txt"; return }
  rows=$(awk -F'  +' 'NR > 1 && NF == 0 { exit } NR > 1 { print $1 "|" $4 "|" $5 + 0 "|" $6 "|" $7 }' $out/$name.txt)
  [[ $(print -r -- $rows | wc -l) -eq 5 ]] || { fail "$name: expected five settings, see $out/$name.txt"; return }
  print -r -- $rows | while IFS='|' read setting shows sharpest folds crossings; do
    local line="$name  $setting: shows $shows, sharpest $sharpest°, folds $folds, crossings $crossings"
    if (( crossings > 0 || folds > 0 || shows > $2 || sharpest > $3 )); then fail $line; else print "ok    $line"; fi
  done
}
surface reels/measure/brow-skin.measure.toml 20 95 &
surface reels/measure/still-skin.measure.toml 34 120 &
ring() { # <mesh>: the lower cartilage's mesh on the nostril's ring, held to no crossing
  local line
  $liven measure reels/measure/nose-ring.measure.toml --surface $1 > $out/nose-ring-$1.txt 2>&1 || { fail "nose-ring $1: liven measure failed, see $out/nose-ring-$1.txt"; return }
  line=$(grep -m1 '^folds of ' $out/nose-ring-$1.txt | sed 's/.*; //')
  if [[ $line == "0 crossings" ]]; then print "ok    nose-ring  $1: $line"; else fail "nose-ring  $1: ${line:-no fold line}, see $out/nose-ring-$1.txt"; fi
}
for mesh in nose-lower-r nose-lower-l nose-outer-leg-r nose-outer-leg-l; do ring $mesh & done

# The eye. Each picture is the skull at 3,200 px on a frame of 1,600 by 1,200 with the right eye at its middle.
if [[ ! -x $out/skin-holes || Scripts/skin-holes.swift -nt $out/skin-holes ]]; then
  swiftc -O Scripts/skin-holes.swift -o $out/skin-holes || { echo "check-skin: could not build the counter" >&2; exit 1; }
fi
shot() { # <name> <turn x> <turn y> <ring's pull>
  local at
  at=$(awk -v rx=$2 -v ry=$3 'BEGIN { s = 5; d = 3.14159265 / 180; x = 117 * s; y = -10 * s; z = 300 * s
    y1 = y * cos(rx * d) - z * sin(rx * d); z1 = y * sin(rx * d) + z * cos(rx * d); x2 = x * cos(ry * d) + z1 * sin(ry * d)
    printf "%d, %d", 800 - x2, 600 + y1 }')
  print "size = [1600, 1200]\nfps = 2\nend = 1\n[style]\nname = \"neomod\"\n[light]\nsky = \"#d9cdb4\"\nfrom = [-0.3, 0.85, 0.55]\n[camera]\nkind = \"orthographic\"\n[[shape]]\ncast-member = \"skull\"\nid = \"x\"\nat = [$at]\nsize = 3200\nturn = [$2, $3, 0]\nwith = { eye_bare = 1, bone_face = '#ff00ff', bone_brain = '#00ff00', orbicularis_oculi = $4 }" > $out/$1.liven
  $liven still $out/$1.liven --styles reels/styles --props reels/props --at 0 --out $out/$1.png > /dev/null 2> $out/$1.err
}
for view in "front 0 0" "below -35 0" "outer 0 -40"; do v=(${=view})
  for state in "open 0" "half 0.5" "shut 1"; do s=(${=state})
    shot eye-$v[1]-$s[1] $v[2] $v[3] $s[2] &
  done
done
wait
for view in front below outer; do
  most=0; [[ $view == below ]] && most=2
  for state in open half shut; do
    f=$out/eye-$view-$state.png
    [[ -s $f ]] || { fail "eye  $view $state: not drawn, see ${f:r}.err"; continue }
    n=($($out/skin-holes $f))
    line="eye  $view $state: face $n[1], braincase $n[2], inside $n[3] px"
    if (( n[1] + n[2] + n[3] > most )); then fail "$line (at most $most)"; else print "ok    $line"; fi
  done
done
[[ ! -e $out/red ]]

#!/bin/zsh
# Make the nose's types sheets (#muscle-features, 6): Scripts/make-nose-types.sh [people] [creatures] [heads]
#
# One nose serves every creature (`reels/props/skull.toml`, THE NOSE), and these two sheets are what it is judged
# by. `people` draws the named kinds of human nose, each the `human` casting of `reels/skull-castings.liven` with
# the nose's measures alone changed, from the front, three-quarter, the side and below on the bare bone, then three-quarter under its muscles. `creatures` draws the
# horse, the cow and the mouse as cast, then the same muzzles with the measures a muzzle's nose adds (a comma
# nostril, a cleft, a pad), and the dog and the cat as cast. `heads` draws the dog's and the cat's whole heads, bare
# and under their muscles. With no argument all three are made, as `reels/out/skull-nose-people.png`,
# `skull-nose-creatures.png` and `skull-nose-heads.png`.
#
# A mesh is not cut by a `clip`, so a close-up is a movie of its own whose frame is the window, seen by a camera
# set far back behind a long lens: a head drawn large enough for a close-up otherwise stands partly nearer than
# the camera's near plane and is cut by it. Nothing this writes is kept in the repository.
#
# It draws with the `liven` that `./build`, `./check-tests` and `./check-looks` build, and builds nothing.
set -e
root=$(cd "$(dirname "$0")/.." && pwd -P)
cd "$root"
liven=.build/incremental/debug/liven
[[ -x $liven ]] || { echo "make-nose-types: no $liven; run ./check-looks or ./build first" >&2; exit 1; }
C=420   # a cell's side, px
J=8     # stills drawn at once

# THE VIEWS, each `turn:right:down:across`, with `:bare` for the nose on the bare bone: a turn, where the window's middle stands from the casting's place
# (skull lengths), and how many skull lengths the window is across.
P='0, 0, 0:0:0.17:0.4:bare;0, -40, 0:-0.3:0.17:0.4:bare;0, -90, 0:-0.5:0.17:0.4:bare;-50, 0, 0:0:-0.27:0.4:bare;0, -40, 0:-0.3:0.17:0.4'
A='0, 0, 0:0:0.1:0.45:bare;0, -40, 0:-0.33:0.1:0.45:bare;0, -90, 0:-0.42:0.1:0.45:bare;-40, 0, 0:0:-0.2:0.45:bare;0, -40, 0:-0.33:0.1:0.45'
M='0, 0, 0:0:0.08:0.3:bare;0, -40, 0:-0.3:0.08:0.3:bare;0, -90, 0:-0.42:0.08:0.3:bare;-40, 0, 0:0:-0.2:0.3:bare;0, -40, 0:-0.3:0.08:0.3'
W='0, 0, 0:0:0:1.2:bare;0, -40, 0:0:0:1.2:bare;0, -90, 0:0:0:1.2:bare;0, -40, 0:0:0:1.2;0, -90, 0:0:0:1.2'
K='0, 0, 0:0:0.05:0.36:bare;0, -40, 0:-0.33:0.05:0.36:bare;0, -90, 0:-0.44:0.05:0.36:bare;-40, 0, 0:0:-0.2:0.36:bare;0, -40, 0:-0.33:0.05:0.36'

# THE ROWS, each `label|casting|measures|views`.
typeset -A rows
rows[people]="as cast|human||$P
Greek|human|nose_tip = 0.16, nose_root = 0.03, nose_root_at = 0.1, nose_tip_w = 0.06, nose_w = 0.16, nostril = 0.035|$P
Roman|human|nose_tip = 0.165, nose_turn = -2, nose_line = 0.8, nose_hump_at = 0.35, nose_root = 0.02, nose_w = 0.18|$P
hawk|human|nose_tip = 0.17, nose_turn = -22, nose_line = 1, nose_hump_at = 0.4, nose_ridge = 0.6, nose_point = 0.7, nose_tip_w = 0.045, nose_w = 0.15, nostril = 0.035, nose_root_w = 0.07|$P
snub|human|nose_tip = 0.115, nose_turn = 26, nose_line = -0.5, nose_at = 0.46, nose_tip_w = 0.08, nose_w = 0.16, nose_root = 0.004|$P
celestial|human|nose_tip = 0.14, nose_turn = 18, nose_line = -0.8, nose_hump_at = 0.6, nose_point = 0.4, nose_tip_w = 0.05, nose_w = 0.15, nostril = 0.035, nose_root_w = 0.07|$P
bulbous|human|nose_turn = 4, nose_tip_w = 0.13, nose_ridge = 0.6, nose_w = 0.2, nose_wing = 0.024|$P
fleshy|human|nose_tip = 0.17, nose_turn = 0, nose_tip_w = 0.11, nose_w = 0.24, nose_wing = 0.03, nose_root_w = 0.11, nostril = 0.055, nose_line = 0.2|$P
Nubian|human|nose_tip = 0.12, nose_turn = -4, nose_tip_w = 0.1, nose_w = 0.27, nose_wing = 0.034, nostril = 0.06, nose_root = 0.002, nose_root_w = 0.1, nose_at = 0.6, nostril_turn = 55|$P
crooked|human|nose_turn = 4, nose_line = 0.5, nose_hump_at = 0.4, nose_crook = 0.012, nose_lean = -0.008|$P"
rows[creatures]="horse|horse||$A
horse, comma nostrils|horse|nostril_hook = 0.7, nostril_long = 2.2|$A
cow|cow||$A
cow, cleft and pad|cow|nose_cleft = 0.008, nose_pad = 1, nostril_hook = 0.4|$A
mouse|mouse||$M
dog|dog||$M
cat|cat||$K"
rows[heads]="dog|dog||$W
cat|cat||$W"

sheets=("$@"); (( ${#sheets} )) || sheets=(people creatures heads)
for name in $sheets; do
  [[ -n ${rows[$name]} ]] || { echo "make-nose-types: no sheet named $name (people, creatures, heads)" >&2; exit 1; }
  d=reels/out/nose-types/$name; rm -rf $d; mkdir -p $d
  lines=("${(@f)rows[$name]}")
  cols=5; L=330
  sheet=$d/sheet.liven
  print "refer = \"$root/reels/skull-castings.liven\"\nsize = [$(( cols*(C+5) + L + 5 )), $(( ${#lines}*(C+10) + 10 ))]\nfps = 30\nend = 1" > $sheet
  j=0
  for line in $lines; do
    f=("${(@s:|:)line}"); i=0
    for v in ${(s:;:)f[4]}; do
      a=(${(s.:.)v}); S=$(( C / a[4] ))
      w="muscles = 2"; [[ $a[5] == bare ]] && w="muscles = 0, nose_bare = 1"; [[ -n $f[3] ]] && w="$w, $f[3]"
      print "refer = \"$root/reels/skull-castings.liven\"\nsize = [$C, $C]\nfps = 30\nend = 1\n[camera]\nkind = \"orthographic\"\nlens = 400\nat = [$(( C/2.0 )), $(( C/2.0 )), $(( C*400/36.0 ))]\n[[shape]]\nlike = \"$f[2]\"\nsize = $S\nat = [$(( C/2.0 - a[2]*S )), $(( C/2.0 - a[3]*S ))]\nturn = [$a[1]]\nwith = { $w }" > $d/$j-$i.liven
      ( $liven still $d/$j-$i.liven --styles reels/styles --props reels/props --at 0 --out $d/$j-$i.png >/dev/null 2>$d/$j-$i.err || { print "$f[1], view $i:"; cut -c1-400 $d/$j-$i.err } ) &
      while (( ${#jobstates} >= J )); do sleep 0.2; done
      print "[[shape]]\nkind = \"picture\"\npath = \"$j-$i.png\"\nshadow = false\nat = [$(( L + i*(C+5) + C/2 )), $(( 10 + j*(C+10) + C/2 ))]\nsize = [$C, $C]" >> $sheet
      i=$((i+1))
    done
    print "[[shape]]\nkind = \"text\"\nshadow = false\nfont = \"IBMPlexSans-Medm\"\ncolor = \"cream\"\nsize = 28\nat = [$(( L/2 )), $(( 10 + j*(C+10) + C/2 ))]\ntext = \"$f[1]\"" >> $sheet
    j=$((j+1))
  done
  wait
  $liven still $sheet --styles reels/styles --props reels/props --at 0 --out reels/out/skull-nose-$name.png 2>&1 | tail -1 | cut -c1-300
done

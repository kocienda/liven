#!/bin/zsh
# Make the mouth's types sheets (#muscle-features, 8): Scripts/make-mouth-types.sh [people] [expressions] [creatures] [heads]
#
# One mouth serves every creature (`reels/props/skull.toml`, A LIP'S FORM), and these sheets are what it is judged
# by. `people` draws the named kinds of human mouth, each the `human` casting of `reels/skull-castings.liven` with
# the mouth's measures alone changed: from the front, three-quarter, the side and below on the bare bone, then
# from the front under its muscles. `creatures` draws the horse, the cow, the mouse, the dog and the cat as cast:
# three-quarter, the side and the front on the bare bone, then three-quarter under its muscles. `expressions` draws
# the `human` casting's mouth as its muscles pull it, the Mona Lisa smile first: a closed smile, the corners up and
# back a little and one side a little more than the other; the face is drawn whole in the last view. The six
# people's own skulls are held by `reels/props/head.toml`, which hands them no pull, so none wears it yet. `heads` draws every
# casting's whole head, bare and under its muscles. With no argument all four are made, as
# `reels/out/skull-mouth-people.png`, `skull-mouth-expressions.png`, `skull-mouth-creatures.png` and `skull-mouth-heads.png`.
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
[[ -x $liven ]] || { echo "make-mouth-types: no $liven; run ./check-looks or ./build first" >&2; exit 1; }
C=420   # a cell's side, px
J=8     # stills drawn at once


# THE VIEWS, each `turn:right:down:across`, with `:bare` for the mouth on the bare bone: a turn, where the window's
# middle stands from the casting's place (skull lengths), and how many skull lengths the window is across.
P='0, 0, 0:0:0.28:0.4:bare;0, -40, 0:-0.3:0.28:0.4:bare;0, -90, 0:-0.47:0.28:0.4:bare;-35, 0, 0:0:-0.05:0.4:bare;0, 0, 0:0:0.28:0.4'
H='0, -40, 0:-0.27:0.12:0.5:bare;0, -90, 0:-0.4:0.12:0.5:bare;0, 0, 0:0:0.12:0.5:bare;0, -40, 0:-0.27:0.12:0.5'
S='0, -40, 0:-0.25:0.1:0.4:bare;0, -90, 0:-0.36:0.1:0.4:bare;0, 0, 0:0:0.1:0.4:bare;0, -40, 0:-0.25:0.1:0.4'
W='0, 0, 0:0:0:1.2:bare;0, -40, 0:0:0:1.2:bare;0, -90, 0:0:0:1.2:bare;0, -40, 0:0:0:1.2;0, -90, 0:0:0:1.2'
E="$P;0, 0, 0:0:0.05:0.95"
M='zygomatic = 0.2, zygomatic_l = 0.08, risorius = 0.08, buccinator = 0.15'

# THE ROWS, each `label|casting|measures|views`.
typeset -A rows
rows[people]="as cast|human||$P
full|human|lip_h = 0.03, lip_t = 0.017|$P
thin|human|lip_h = 0.013, lip_t = 0.011|$P
top-heavy|human|lip_upper = 1.25, lip_lower = 0.9|$P
bottom-heavy|human|lip_upper = 0.7, lip_lower = 1.45|$P
sharp bow|human|lip_bow = 1.3, lip_groove = 1, lip_tubercle = 0.7|$P
flat bow|human|lip_bow = 0, lip_groove = 0.15, lip_tubercle = 0|$P
heart|human|mouth = 0.34, lip_bow = 1.2, lip_tubercle = 1, lip_taper = 1, lip_pair = 0.8|$P
round|human|mouth = 0.32, lip_h = 0.027, lip_taper = 0.45|$P
wide|human|mouth = 0.56, lip_h = 0.018|$P
narrow|human|mouth = 0.31|$P
corners up|human|mouth_corner = 0.7|$P
corners down|human|mouth_corner = -0.7|$P
full to the corners|human|lip_taper = 0.2|$P
full at the middle|human|lip_taper = 1, lip_roll = 0.7|$P
rolled out|human|lip_roll = 1, lip_over = 0.012|$P
lips forward|human|mouth_out = 0.012|$P
lower lip forward|human|lip_over = -0.008|$P
long upper lip|human|mouth_slide = 0.015, lip_above = 0.09|$P"
rows[expressions]="at rest|human||$E
Mona Lisa smile|human|$M|$E
closed smile|human|zygomatic = 0.3|$E
smile|human|zygomatic = 0.6|$E
broad smile|human|zygomatic = 1|$E
grin|human|zygomatic = 1, levator = 0.3, depressor_labii = 0.4|$E
laugh|human|zygomatic = 1, levator = 0.3, digastric = 0.35|$E
half smile|human|zygomatic_l = 0.6, buccinator_l = 0.3|$E
lip lifted|human|levator = 1|$E
sneer|human|levator_alae_r = 1, levator_r = 0.5|$E
frown|human|depressor_anguli = 1|$E
lower lip down|human|depressor_labii = 1|$E
pout|human|orbicularis_oris = 1, mentalis = 0.6|$E
pressed|human|lip_press = 1|$E
corners back|human|risorius = 1, platysma = 0.5|$E"
rows[creatures]="horse|horse||$H
cow|cow||$H
mouse|mouse||$S
dog|dog||$S
cat|cat||$S"
rows[heads]="human|human||$W
horse|horse||$W
cow|cow||$W
mouse|mouse||$W
dog|dog||$W
cat|cat||$W"
sheets=("$@"); (( ${#sheets} )) || sheets=(people expressions creatures heads)
for name in $sheets; do
  [[ -n ${rows[$name]} ]] || { echo "make-mouth-types: no sheet named $name (people, expressions, creatures, heads)" >&2; exit 1; }
  d=reels/out/mouth-types/$name; rm -rf $d; mkdir -p $d
  lines=("${(@f)rows[$name]}")
  f1=("${(@s:|:)lines[1]}"); vv=(${(s:;:)f1[4]}); cols=${#vv}; L=330
  sheet=$d/sheet.liven
  # A sheet whose rows hold one view each is laid out as a grid, five across, each cell's name under it.
  G=0; (( cols == 1 )) && G=5
  if (( G )); then
    print "refer = \"$root/reels/skull-castings.liven\"\nsize = [$(( G*(C+5) + 5 )), $(( ((${#lines}+G-1)/G)*(C+50) + 10 ))]\nfps = 30\nend = 1" > $sheet
  else
    print "refer = \"$root/reels/skull-castings.liven\"\nsize = [$(( cols*(C+5) + L + 5 )), $(( ${#lines}*(C+10) + 10 ))]\nfps = 30\nend = 1" > $sheet
  fi
  j=0
  for line in $lines; do
    f=("${(@s:|:)line}"); i=0
    for v in ${(s:;:)f[4]}; do
      a=(${(s.:.)v}); S=$(( C / a[4] ))
      w="muscles = 2, bare = -1"; [[ $a[5] == bare ]] && w="muscles = 0, mouth_bare = 1, nose_bare = 1"; [[ -n $f[3] ]] && w="$w, $f[3]"
      print "refer = \"$root/reels/skull-castings.liven\"\nsize = [$C, $C]\nfps = 30\nend = 1\n[camera]\nkind = \"orthographic\"\nlens = 400\nat = [$(( C/2.0 )), $(( C/2.0 )), $(( C*400/36.0 ))]\n[[shape]]\nlike = \"$f[2]\"\nsize = $S\nat = [$(( C/2.0 - a[2]*S )), $(( C/2.0 - a[3]*S ))]\nturn = [$a[1]]\nwith = { $w }" > $d/$j-$i.liven
      ( $liven still $d/$j-$i.liven --styles reels/styles --props reels/props --at 0 --out $d/$j-$i.png >/dev/null 2>$d/$j-$i.err || { print "$f[1], view $i:"; cut -c1-400 $d/$j-$i.err } ) &
      while (( ${#jobstates} >= J )); do sleep 0.2; done
      if (( G )); then px=$(( 5 + (j%G)*(C+5) + C/2 )); py=$(( 10 + (j/G)*(C+50) + C/2 )); else px=$(( L + i*(C+5) + C/2 )); py=$(( 10 + j*(C+10) + C/2 )); fi
      print "[[shape]]\nkind = \"picture\"\npath = \"$j-$i.png\"\nshadow = false\nat = [$px, $py]\nsize = [$C, $C]" >> $sheet
      i=$((i+1))
    done
    if (( G )); then tx=$(( 5 + (j%G)*(C+5) + C/2 )); ty=$(( 10 + (j/G)*(C+50) + C + 20 )); else tx=$(( L/2 )); ty=$(( 10 + j*(C+10) + C/2 )); fi
    print "[[shape]]\nkind = \"text\"\nshadow = false\nfont = \"IBMPlexSans-Medm\"\ncolor = \"cream\"\nsize = 28\nat = [$tx, $ty]\ntext = \"$f[1]\"" >> $sheet
    j=$((j+1))
  done
  wait
  $liven still $sheet --styles reels/styles --props reels/props --at 0 --out reels/out/skull-mouth-$name.png 2>&1 | tail -1 | cut -c1-300
done

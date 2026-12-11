#!/bin/zsh
# Make the ear's types sheets (#muscle-features, 9): Scripts/make-ear-types.sh [people] [dogs] [moves] [creatures] [heads]
#
# One ear serves every creature (`reels/props/skull.toml`, THE EARS), and these sheets are what it is judged by.
# `people` draws the named kinds of human ear, each the `human` casting of `reels/skull-castings.liven` with the
# ear's measures alone changed: from the side, three-quarter, the front and three-quarter behind on the bare bone,
# then from the side under its muscles. `dogs` draws the kinds of dog's ear the same way, each the `dog` casting
# with the ear's measures alone changed. `moves` draws an ear as its three small muscles turn it, on the person,
# the horse, the dog and the cat. `creatures` draws the horse, the cow, the mouse, the dog and the cat as cast.
# `heads` draws every casting's whole head, bare and under its muscles. With no argument all five are made, as
# `reels/out/skull-ear-people.png`, `skull-ear-dogs.png`, `skull-ear-moves.png`, `skull-ear-creatures.png` and
# `skull-ear-heads.png`.
#
# WHAT EACH SHEET IS JUDGED BY, the checklist of (9):
#   people     each row reads as its name beside "as cast", from the side and from the front; the rim, the inner
#              fold, the bowl and the flap are told apart; no part pokes through another.
#   dogs       prick, tipped, button, rose and drop are five different ears, each folded where its name says.
#   moves      forward, pricked and laid back are three different turns on each creature, each ear turning about
#              its root and staying on the head; one ear moves alone.
#   creatures  each ear is its creature's: upright and pointed, a leaf held out, round, folded, a broad triangle;
#              it roots where that creature's ear roots.
#   heads      the ears sit right on the whole head, at every heading, bare and under muscle.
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
[[ -x $liven ]] || { echo "make-ear-types: no $liven; run ./check-looks or ./build first" >&2; exit 1; }
C=420   # a cell's side, px
J=8     # stills drawn at once

# THE VIEWS, each `turn:right:down:across`, with `:bare` for the ear on the bare bone: a turn, where the window's
# middle stands from the casting's place (skull lengths), and how many skull lengths the window is across.
P='0, -90, 0:0.135:0.035:0.5:bare;0, -40, 0:0.3:0.035:0.5:bare;0, 0, 0:0.42:0.035:0.5:bare;0, -140, 0:-0.22:0.035:0.5:bare;0, -90, 0:0.135:0.035:0.5'
D='0, -90, 0:0.29:-0.1:0.6:bare;0, -40, 0:0.41:-0.1:0.6:bare;0, 0, 0:0:-0.08:1:bare;0, -140, 0:0.42:-0.1:0.6:bare;0, -90, 0:0.29:-0.1:0.6'
HO='0, -90, 0:0.38:-0.25:0.6:bare;0, -40, 0:0.25:-0.25:0.6:bare;0, 0, 0:0:-0.22:0.8:bare;0, -140, 0:0.24:-0.25:0.6:bare;0, -90, 0:0.38:-0.25:0.6'
CO='0, -90, 0:0.32:-0.08:0.6:bare;0, -40, 0:0.47:-0.08:0.6:bare;0, 0, 0:0:-0.08:1.1:bare;0, -140, 0:0.2:-0.08:0.8:bare;0, -90, 0:0.32:-0.08:0.6'
MO='0, -90, 0:0.38:-0.04:0.6:bare;0, -40, 0:0.49:-0.04:0.6:bare;0, 0, 0:0:-0.04:1.1:bare;0, -140, 0:0.5:-0.04:0.6:bare;0, -90, 0:0.38:-0.04:0.6'
CA='0, -90, 0:0.135:-0.12:0.8:bare;0, -40, 0:0.3:-0.12:0.8:bare;0, 0, 0:0:-0.1:1.2:bare;0, -140, 0:0.3:-0.12:0.8:bare;0, -90, 0:0.135:-0.12:0.8'
W='0, 0, 0:0:0:1.3:bare;0, -40, 0:0:0:1.3:bare;0, -90, 0:0:0:1.3:bare;0, -140, 0:0:0:1.3:bare;0, -40, 0:0:0:1.3;0, -90, 0:0:0:1.3'
# The moves' views: the front whole, and the side.
VP='0, 0, 0:0:0:1.3:bare;0, -90, 0:0.135:0.035:0.6:bare'
VH='0, 0, 0:0:-0.15:1:bare;0, -90, 0:0.38:-0.2:0.7:bare'
VD='0, 0, 0:0:-0.08:1:bare;0, -90, 0:0.29:-0.1:0.7:bare'
VC='0, 0, 0:0:-0.03:1.2:bare;0, -90, 0:0.135:-0.03:0.7:bare'

# THE ROWS, each `label|casting|measures|views`.
typeset -A rows
rows[people]="as cast|human||$P
large|human|ear = 0.4, ear_w = 0.235|$P
small|human|ear = 0.28, ear_w = 0.165|$P
long and narrow|human|ear = 0.38, ear_w = 0.17|$P
round|human|ear = 0.31, ear_w = 0.235|$P
set high|human|ear_rise = 0.04|$P
set low|human|ear_rise = -0.04|$P
standing out|human|ear_face = 45|$P
flat to the head|human|ear_face = 82, ear_lean = 12|$P
cupped|human|ear_lean = 36, ear_face = 55|$P
tilted back|human|ear_back = 28|$P
lobe joined|human|ear_join = 1, ear_low = 0.2|$P
long lobe|human|ear_low = 0.34, ear_lobe = 0.5|$P
small lobe|human|ear_low = 0.2, ear_lobe = 0.3|$P
heavy rim|human|ear_rim = 0.14, ear_curl = 1.3|$P
flat rim|human|ear_curl = 0.25, ear_rim = 0.07|$P
knob on the rim|human|ear_knob = 1|$P
pointed|human|ear_tip = 0.8, ear_peak = 0.5|$P
folded top|human|ear_bend = 55, ear_bend_at = 0.78|$P
plain inside|human|ear_fold = 0.35, ear_bowl = 0.4|$P
deep bowl|human|ear_bowl = 1, ear_deep = 0.6|$P"
rows[dogs]="as cast|dog||$D
prick|dog|ear_bend = 0|$D
tipped|dog|ear_bend = 100, ear_bend_at = 0.72|$D
button|dog|ear_bend = 140, ear_bend_at = 0.5|$D
rose|dog|ear_bend = -75, ear_bend_at = 0.4, ear_back = 30, ear_face = 50|$D
drop|dog|ear_bend = 150, ear_bend_at = 0.2, ear = 0.36, ear_face = 60, ear_tip = 0.3, ear_roll = 0.15|$D
bat|dog|ear_bend = 0, ear = 0.36, ear_w = 0.24, ear_tip = 0.3, ear_peak = 0.4|$D"
rows[moves]="person, at rest|human||$VP
person, forward|human|auricular_a = 1|$VP
person, pricked|human|auricular_s = 1|$VP
person, back|human|auricular_p = 1|$VP
horse, at rest|horse||$VH
horse, forward|horse|auricular_a = 1|$VH
horse, pricked|horse|auricular_s = 1|$VH
horse, back|horse|auricular_p = 1|$VH
horse, one each way|horse|auricular_a_r = 1, auricular_p_l = 1|$VH
dog, at rest|dog||$VD
dog, forward|dog|auricular_a = 1|$VD
dog, back|dog|auricular_p = 1|$VD
cat, at rest|cat||$VC
cat, forward|cat|auricular_a = 1|$VC
cat, back|cat|auricular_p = 1|$VC
cat, one each way|cat|auricular_a_r = 1, auricular_p_l = 1|$VC"
rows[creatures]="horse|horse||$HO
cow|cow||$CO
mouse|mouse||$MO
dog|dog||$D
cat|cat||$CA"
rows[heads]="human|human||$W
horse|horse||$W
cow|cow||$W
mouse|mouse||$W
dog|dog||$W
cat|cat||$W"
sheets=("$@"); (( ${#sheets} )) || sheets=(people dogs moves creatures heads)
for name in $sheets; do
  [[ -n ${rows[$name]} ]] || { echo "make-ear-types: no sheet named $name (people, dogs, moves, creatures, heads)" >&2; exit 1; }
  d=reels/out/ear-types/$name; rm -rf $d; mkdir -p $d
  lines=("${(@f)rows[$name]}")
  f1=("${(@s:|:)lines[1]}"); vv=(${(s:;:)f1[4]}); cols=${#vv}; L=330
  sheet=$d/sheet.liven
  print "refer = \"$root/reels/skull-castings.liven\"\nsize = [$(( cols*(C+5) + L + 5 )), $(( ${#lines}*(C+10) + 10 ))]\nfps = 30\nend = 1" > $sheet
  j=0
  for line in $lines; do
    f=("${(@s:|:)line}"); i=0
    for v in ${(s:;:)f[4]}; do
      a=(${(s.:.)v}); S=$(( C / a[4] ))
      w="muscles = 2, bare = -1"; [[ $a[5] == bare ]] && w="muscles = 0, ear_bare = 1, nose_bare = 1, mouth_bare = 1, eye_bare = 1"; [[ -n $f[3] ]] && w="$w, $f[3]"
      print "refer = \"$root/reels/skull-castings.liven\"\nsize = [$C, $C]\nfps = 30\nend = 1\n[camera]\nkind = \"orthographic\"\nlens = 400\nat = [$(( C/2.0 )), $(( C/2.0 )), $(( C*400/36.0 ))]\n[[shape]]\nlike = \"$f[2]\"\nsize = $S\nat = [$(( C/2.0 - a[2]*S )), $(( C/2.0 - a[3]*S ))]\nturn = [$a[1]]\nwith = { $w }" > $d/$j-$i.liven
      ( $liven still $d/$j-$i.liven --styles reels/styles --props reels/props --at 0 --out $d/$j-$i.png >/dev/null 2>$d/$j-$i.err || { print "$f[1], view $i:"; cut -c1-400 $d/$j-$i.err } ) &
      while (( ${#jobstates} >= J )); do sleep 0.2; done
      px=$(( L + i*(C+5) + C/2 )); py=$(( 10 + j*(C+10) + C/2 ))
      print "[[shape]]\nkind = \"picture\"\npath = \"$j-$i.png\"\nshadow = false\nat = [$px, $py]\nsize = [$C, $C]" >> $sheet
      i=$((i+1))
    done
    print "[[shape]]\nkind = \"text\"\nshadow = false\nfont = \"IBMPlexSans-Medm\"\ncolor = \"cream\"\nsize = 28\nat = [$(( L/2 )), $(( 10 + j*(C+10) + C/2 ))]\ntext = \"$f[1]\"" >> $sheet
    j=$((j+1))
  done
  wait
  $liven still $sheet --styles reels/styles --props reels/props --at 0 --out reels/out/skull-ear-$name.png 2>&1 | tail -1 | cut -c1-300
done

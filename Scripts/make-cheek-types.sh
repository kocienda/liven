#!/bin/zsh
# Make the cheek's types sheets (#muscle-features, 10): Scripts/make-cheek-types.sh [people] [moves] [creatures] [heads]
#
# A cheek is three layers, and two of them are drawn here (`reels/props/skull.toml`, THE CHEEKS): the bone, which
# is the cheekbone's body and the arch behind it, and the muscle, which is the jaw muscle over the arch and the
# cheek's wall along the teeth. The fat over them is the skin's. `people` draws the named kinds of human cheek,
# each the `human` casting of `reels/skull-castings.liven` with the cheek's measures alone changed: on the bare
# bone from the front, three-quarter and below, then under its muscles three-quarter and from the side. `moves`
# draws the cheek as its muscles pull, on the person, the horse and the dog. `creatures` draws the horse, the cow,
# the mouse, the dog and the cat as cast. `heads` draws every casting's whole head, bare and under its muscles.
# With no argument all four are made, as `reels/out/skull-cheek-people.png`, `skull-cheek-moves.png`,
# `skull-cheek-creatures.png` and `skull-cheek-heads.png`.
#
# WHAT EACH SHEET IS JUDGED BY, the checklist of (10):
#   people     "as cast" has no cheekbone's body and every other row has one, or says why not; high and low,
#              forward, wide and narrow are told apart on the bare bone; the body joins the arch with no gap and
#              covers nothing of the orbit; a heavy and a slight jaw muscle are told apart from the side.
#   moves      a clench swells the jaw muscle and moves no bone; an open jaw draws the muscle out and it stays on
#              its bone at both ends; the cheek's wall and the smile move the corner and not the cheekbone.
#   creatures  a grazer's jaw muscle is a broad flat plate over the jaw's branch, rising forward of the orbit; a
#              flesh eater's is thick and short; a gnawer's rises forward on the snout; each stays on its bone.
#   heads      nothing of the cheek pokes through another part on the whole head, at every heading.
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
[[ -x $liven ]] || { echo "make-cheek-types: no $liven; run ./check-looks or ./build first" >&2; exit 1; }
C=420   # a cell's side, px
J=8     # stills drawn at once

# THE VIEWS, each `turn:right:down:across`, with `:bare` for the bare bone: a turn, where the window's middle
# stands from the casting's place (skull lengths), and how many skull lengths the window is across.
P='0, 0, 0:0.14:0.06:0.55:bare;0, -40, 0:0.08:0.06:0.55:bare;-25, -40, 0:0.06:0.04:0.6:bare;0, -40, 0:0.08:0.1:0.7;0, -90, 0:-0.08:0.1:0.7'
VP='0, -40, 0:0.08:0.1:0.7;0, -90, 0:-0.08:0.1:0.7;0, 0, 0:0:0.1:0.9'
A='0, -90, 0:0:0:1.1:bare;0, -90, 0:0:0:1.1;0, -40, 0:0:0:1.1;0, 0, 0:0:0:1.1'
VA='0, -90, 0:0:0:1.1;0, -40, 0:0:0:1.1'
W='0, 0, 0:0:0:1.3:bare;0, -40, 0:0:0:1.3:bare;0, -90, 0:0:0:1.3:bare;0, -140, 0:0:0:1.3:bare;0, -40, 0:0:0:1.3;0, -90, 0:0:0:1.3'

# THE ROWS, each `label|casting|measures|views`.
typeset -A rows
rows[people]="as cast|human||$P
cheekbone|human|malar = 0.025|$P
strong|human|malar = 0.045|$P
high|human|malar = 0.03, malar_drop = -0.015|$P
low|human|malar = 0.03, malar_drop = 0.035|$P
forward|human|malar = 0.03, malar_fwd = 0.04|$P
wide|human|malar = 0.025, arch_flare = 0.085|$P
narrow|human|malar = 0.02, arch_flare = 0.02|$P
heavy jaw muscle|human|malar = 0.025, masseter_bulk = 1.6, masseter_w = 1.2|$P
slight jaw muscle|human|malar = 0.025, masseter_bulk = 0.65, masseter_w = 0.85|$P
deep cheek wall|human|malar = 0.025, buccinator_w = 1.5|$P"
rows[moves]="person, at rest|human||$VP
person, clench|human|masseter = 1|$VP
person, open|human|digastric = 1|$VP
person, cheek's wall|human|buccinator = 1|$VP
person, smile|human|zygomatic = 1|$VP
horse, at rest|horse||$VA
horse, clench|horse|masseter = 1|$VA
horse, open|horse|digastric = 1|$VA
dog, at rest|dog||$VA
dog, clench|dog|masseter = 1|$VA
dog, open|dog|digastric = 1|$VA"
rows[creatures]="horse|horse||$A
cow|cow||$A
mouse|mouse||$A
dog|dog||$A
cat|cat||$A"
rows[heads]="human|human||$W
horse|horse||$W
cow|cow||$W
mouse|mouse||$W
dog|dog||$W
cat|cat||$W"
sheets=("$@"); (( ${#sheets} )) || sheets=(people moves creatures heads)
for name in $sheets; do
  [[ -n ${rows[$name]} ]] || { echo "make-cheek-types: no sheet named $name (people, moves, creatures, heads)" >&2; exit 1; }
  d=reels/out/cheek-types/$name; rm -rf $d; mkdir -p $d
  lines=("${(@f)rows[$name]}")
  f1=("${(@s:|:)lines[1]}"); vv=(${(s:;:)f1[4]}); cols=${#vv}; L=330
  sheet=$d/sheet.liven
  print "refer = \"$root/reels/skull-castings.liven\"\nsize = [$(( cols*(C+5) + L + 5 )), $(( ${#lines}*(C+10) + 10 ))]\nfps = 30\nend = 1" > $sheet
  j=0
  for line in $lines; do
    f=("${(@s:|:)line}"); i=0
    for v in ${(s:;:)f[4]}; do
      a=(${(s.:.)v}); S=$(( C / a[4] ))
      w="muscles = 2"; [[ $a[5] == bare ]] && w="muscles = 0"; [[ -n $f[3] ]] && w="$w, $f[3]"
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
  $liven still $sheet --styles reels/styles --props reels/props --at 0 --out reels/out/skull-cheek-$name.png 2>&1 | tail -1 | cut -c1-300
done

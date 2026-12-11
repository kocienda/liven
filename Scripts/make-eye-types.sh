#!/bin/zsh
# Make the eye's types sheets (#muscle-features, 7): Scripts/make-eye-types.sh [people] [pupils] [creatures] [heads]
#
# One eye serves every creature (`reels/props/skull.toml`, THE EYE), and these sheets are what it is judged by.
# `people` draws the named kinds of human eye and brow, each the `human` casting of `reels/skull-castings.liven`
# with the eye's measures alone changed: both eyes, one eye from the front, three-quarter and the side on the bare
# bone, then both under their muscles. `pupils` draws the pupil's forms on one eye. `creatures` draws the horse,
# the cow, the mouse, the dog and the cat as cast: three-quarter, the side and the front on the bare bone, then
# the side under its muscles. `heads` draws every casting's whole head, bare and under its muscles. With no
# argument all four are made, as `reels/out/skull-eye-people.png`, `skull-eye-pupils.png`,
# `skull-eye-creatures.png` and `skull-eye-heads.png`.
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
[[ -x $liven ]] || { echo "make-eye-types: no $liven; run ./check-looks or ./build first" >&2; exit 1; }
C=420   # a cell's side, px
J=8     # stills drawn at once


# THE VIEWS, each `turn:right:down:across`, with `:bare` for the eye on the bare bone: a turn, where the window's
# middle stands from the casting's place (skull lengths), and how many skull lengths the window is across.
P='0, 0, 0:0:0.02:0.62:bare;0, 0, 0:-0.19:0.03:0.26:bare;0, -35, 0:-0.09:0.03:0.26:bare;0, -90, 0:-0.47:0.03:0.26:bare;0, 0, 0:0:0.02:0.62'
Q='0, 0, 0:-0.19:0.03:0.2:bare'
HO='0, -30, 0:0.226:-0.059:0.3:bare;0, -90, 0:0.149:-0.059:0.3:bare;0, 0, 0:0:-0.059:0.6:bare;0, -90, 0:0.149:-0.059:0.3'
CO='0, -30, 0:0.246:-0.02:0.3:bare;0, -90, 0:0.12:-0.02:0.3:bare;0, 0, 0:0:-0.02:0.6:bare;0, -90, 0:0.12:-0.02:0.3'
MO='0, -30, 0:0.023:0.044:0.3:bare;0, -90, 0:-0.137:0.044:0.3:bare;0, 0, 0:0:0.044:0.6:bare;0, -90, 0:-0.137:0.044:0.3'
DO='0, -30, 0:0.017:-0.006:0.3:bare;0, -90, 0:-0.089:-0.006:0.3:bare;0, 0, 0:0:-0.006:0.6:bare;0, -90, 0:-0.089:-0.006:0.3'
CA='0, -30, 0:-0.069:-0.007:0.3:bare;0, -90, 0:-0.294:-0.007:0.3:bare;0, 0, 0:0:-0.007:0.6:bare;0, -90, 0:-0.294:-0.007:0.3'
W='0, 0, 0:0:0:1.2:bare;0, -40, 0:0:0:1.2:bare;0, -90, 0:0:0:1.2:bare;0, -40, 0:0:0:1.2;0, -90, 0:0:0:1.2'

# THE ROWS, each `label|casting|measures|views`.
typeset -A rows
rows[people]="as cast|human||$P
round|human|eye_open = 1.25, lid_low = 0.5, eye_len = 0.86, eye_tilt = 2|$P
long and narrow|human|eye_open = 0.62, eye_len = 1, lid_peak = 16|$P
upturned|human|eye_tilt = 13|$P
downturned|human|eye_tilt = -5, lid_peak = 18|$P
heavy-lidded|human|lid = 0.2, brow_up = -0.08|$P
drooping lower lid|human|lid_low = 0.62, lid_peak = 20|$P
deep-set|human|eye_proud = -0.012, brow = 0.02, brow_up = -0.1|$P
prominent|human|eye_proud = 0.014, eye_open = 1.1, eye_size = 0.74|$P
close-set|human|orbit_turn = 42|$P
wide-set|human|orbit_turn = 50|$P
brows high and arched|human|brow_up = 0.3, brow_arch = 0.45, brow_peak = 0.5|$P
brows low and straight|human|brow_up = -0.2, brow_arch = 0.04|$P
brows slanted up|human|brow_tilt = 12, brow_arch = 0.12|$P
brows slanted down|human|brow_tilt = -10, brow_arch = 0.3, brow_peak = -0.4|$P"
I='iris = 0.9, pupil = 0.3, eye_open = 1.2'
rows[pupils]="round|human|$I|$Q
upright slit|human|$I, pupil_long = -0.88, pupil_square = -0.5|$Q
level oval|human|$I, pupil_long = 0.4|$Q
level bar, with grains|human|$I, pupil_long = 0.45, pupil_square = 0.5, pupil_grains = 0.5|$Q
rectangle|human|$I, pupil_long = 0.5, pupil_square = 1|$Q
diamond|human|$I, pupil_square = -1|$Q
triangle|human|$I, pupil_long = -0.15, pupil_square = -0.6, pupil_taper = 0.8|$Q
teardrop|human|$I, pupil_long = -0.4, pupil_taper = 0.6|$Q
keyhole|human|$I, pupil_long = 0.5, pupil_taper = 0.7, pupil_pinch = 0.5, pupil_beads = 2|$Q
dumbbell|human|$I, pupil_long = 0.5, pupil_pinch = 0.75, pupil_beads = 2|$Q
beaded slit|human|$I, pupil_long = -0.8, pupil_pinch = 0.85, pupil_beads = 4|$Q
crescent|human|$I, pupil_long = 0.6, pupil_bend = 0.7|$Q
W|human|$I, pupil_long = 0.6, pupil_bend = 0.5, pupil_waves = 2|$Q
slanted slit|human|$I, pupil_long = -0.88, pupil_square = -0.5, pupil_turn = 30|$Q"
rows[creatures]="horse|horse||$HO
cow|cow||$CO
mouse|mouse||$MO
dog|dog||$DO
cat|cat||$CA"
rows[heads]="human|human||$W
horse|horse||$W
cow|cow||$W
mouse|mouse||$W
dog|dog||$W
cat|cat||$W"
sheets=("$@"); (( ${#sheets} )) || sheets=(people pupils creatures heads)
for name in $sheets; do
  [[ -n ${rows[$name]} ]] || { echo "make-eye-types: no sheet named $name (people, pupils, creatures, heads)" >&2; exit 1; }
  d=reels/out/eye-types/$name; rm -rf $d; mkdir -p $d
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
      w="muscles = 2"; [[ $a[5] == bare ]] && w="muscles = 0, eye_bare = 1"; [[ -n $f[3] ]] && w="$w, $f[3]"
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
  $liven still $sheet --styles reels/styles --props reels/props --at 0 --out reels/out/skull-eye-$name.png 2>&1 | tail -1 | cut -c1-300
done

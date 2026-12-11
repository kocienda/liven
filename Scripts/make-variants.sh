#!/bin/zsh
# Make the skull's variants sheets (#muscle-features, 6): Scripts/make-variants.sh [feature…]
#
# A variants sheet shows that each measure of a soft feature moves one thing and nothing else: the person's head
# (the `human` casting of `reels/skull-castings.liven`) with one measure alone at a low and a high end, the rest
# as the person has them, each drawn close up in the view that shows it. There is a sheet a feature: `nose`,
# `lips`, `eyes`, `ears`, `cheekbone` (on the bare bone, with a cheekbone's body), `cheeks` (the muscle), `tongue`, and
# `places`, each feature's place from its bone. With no argument all eight are made.
#
# A mesh is not cut by a `clip`, so a close-up is a movie of its own whose frame is the window: this script writes
# one small movie a cell into `reels/out/variants/`, draws each as a still, several at once, and lays a feature's
# stills out on `reels/out/skull-variants-<feature>.png` by a sheet movie written there too. Nothing it writes is
# kept in the repository; the table of measures, ends and views below is the sheet's source.
#
# It draws with the `liven` that `./build`, `./check-tests` and `./check-looks` build, and builds nothing.
set -e
root=$(cd "$(dirname "$0")/.." && pwd -P)
cd "$root"
liven=.build/incremental/debug/liven
[[ -x $liven ]] || { echo "make-variants: no $liven; run ./check-looks or ./build first" >&2; exit 1; }
out=reels/out/variants
mkdir -p $out
C=500   # a cell's side, px
J=6     # stills drawn at once

# THE VIEWS: a turn, where the window's middle stands from the casting's place (skull lengths, right and down),
# and how many skull lengths the window is across.
typeset -A view
view=(
  head-front   "0, 0, 0|0|0.05|1.15"
  head-quarter "0, -35, 0|0|0.05|1.25"
  head-side    "0, -90, 0|0|0.05|1.2"
  face-front   "0, 0, 0|0|0.14|0.8"
  nose-front   "0, 0, 0|0|0.15|0.46"
  nose-side    "0, -90, 0|-0.47|0.15|0.46"
  lips-front   "0, 0, 0|0|0.33|0.5"
  lips-side    "0, -90, 0|-0.45|0.33|0.46"
  eyes-front   "0, 0, 0|0|0.02|0.62"
  eye-side     "0, -90, 0|-0.42|0.03|0.36"
  ear-side     "0, -90, 0|0.14|0.08|0.56"
  cheek-front  "0, 0, 0|0.14|0.06|0.55"
  cheek-quarter "0, -40, 0|0.08|0.1|0.7"
  tongue-above "15, 50, 0|0.1|0.42|0.7"
  tongue-side  "0, -90, 0|-0.45|0.38|0.6"
)

# THE MEASURES: `key|low|high|view`, and what every cell of the feature is cast with.
typeset -A base rest rows title
title[nose]="the nose"
base[nose]="muscles = 2"
rest[nose]="head-front head-quarter head-side"
rows[nose]="nose_at|0.35|0.65|nose-side nose_tip|0.08|0.17|nose-side nose_w|0.14|0.25|nose-front
 nostril|0.03|0.06|nose-front nose_root|0|0.03|nose-side nose_root_at|0.15|0.7|nose-side
 nose_root_w|0.06|0.12|nose-front nose_line|-1|1|nose-side nose_tip_w|0.045|0.11|nose-front
 nose_turn|-20|25|nose-side nose_wing|0.005|0.035|nose-front nostril_long|1|2.2|nose-front
 nostril_turn|0|50|nose-front nose_deep|0|0.03|nose-side nose_dome|0|0.6|nose-side
 nose_point|0|1|nose-side nose_ridge|0.5|1|nose-front nose_crook|-0.012|0.012|nose-front
 nose_lean|-0.012|0.012|nose-front"
title[lips]="the lips"
base[lips]="muscles = 2"
rest[lips]="head-front head-quarter head-side"
rows[lips]="mouth|0.35|0.6|lips-front lip_h|0.022|0.046|lips-front lip_t|0.008|0.022|lips-side
 lip_upper|0.6|1.3|lips-front lip_lower|0.7|1.5|lips-front lip_roll|0|0.8|lips-side
 lip_bow|0|1|lips-front lip_groove|0|1|lips-front lip_taper|0.2|1|lips-front
 lip_tubercle|0|1|lips-front lip_pair|0|0.8|lips-front mouth_corner|-0.7|0.7|lips-front
 lip_over|-0.008|0.02|lips-side lip_above|0.04|0.09|lips-front lip_below|0.02|0.05|lips-front"
title[eyes]="the eyes"
base[eyes]="muscles = 2"
rest[eyes]="head-front head-quarter head-side"
rows[eyes]="lid|0.3|0.7|eyes-front eye_open|0.6|1.1|eyes-front lid_low|0.4|0.8|eyes-front
 eye_tilt|-6|14|eyes-front eye_len|0.7|1|eyes-front eye_size|0.66|0.85|eyes-front
 iris|0.46|0.9|eyes-front pupil|0.12|0.3|eyes-front lid_peak|0|20|eyes-front
 eye_corner|0|0.14|eyes-front brow_up|-0.2|0.3|eyes-front brow_tilt|-10|12|eyes-front
 brow_arch|0.04|0.45|eyes-front brow_peak|-0.4|0.5|eyes-front"
title[ears]="the ears"
base[ears]="muscles = 2"
rest[ears]="head-front head-quarter head-side"
rows[ears]="ear|0.26|0.42|ear-side ear_w|0.15|0.26|ear-side ear_low|0.1|0.4|ear-side
 ear_rise|-0.03|0.04|ear-side ear_lean|8|40|head-front ear_back|0|30|ear-side
 ear_face|45|88|head-front ear_roll|0.1|0.3|head-quarter ear_tip|0|0.7|ear-side
 ear_rim|0.05|0.18|ear-side ear_deep|0.15|0.8|ear-side ear_fold|0|1|ear-side
 ear_bowl|0|1|ear-side ear_flap|0|1|ear-side ear_lobe|0.15|0.7|ear-side
 ear_curl|0|1|ear-side ear_join|0|1|ear-side ear_knob|0|1|ear-side
 ear_peak|0.3|0.6|ear-side ear_bend|0|100|ear-side ear_in|0|0.05|head-front"
title[cheeks]="the cheeks"
base[cheeks]="muscles = 2"
rest[cheeks]="head-front head-quarter head-side"
rows[cheeks]="masseter_bulk|0.65|1.6|cheek-quarter masseter_w|0.85|1.3|cheek-quarter
 masseter_fwd|0|0.05|cheek-quarter buccinator_w|0.7|1.5|cheek-quarter"
title[cheekbone]="the cheekbone"
base[cheekbone]="muscles = 0, malar = 0.03"
rest[cheekbone]="head-front head-quarter head-side"
rows[cheekbone]="malar_drop|-0.015|0.035|cheek-front malar_fwd|0|0.04|cheek-front arch_flare|0.02|0.085|cheek-front"
title[tongue]="the tongue"
base[tongue]="tongue = 1, digastric = 0.8, tongue_out = 1"
rest[tongue]="tongue-above tongue-side"
rows[tongue]="tongue_l|0.7|1|tongue-above tongue_w|0.6|1|tongue-above tongue_t|0.05|0.13|tongue-side
 tongue_body|0|1.2|tongue-side tongue_tip|0|1|tongue-above tongue_reach|0.06|0.22|tongue-side"
title[places]="each feature's place from its bone"
base[places]="muscles = 2"
rest[places]="head-front head-quarter head-side"
rows[places]="eye_up|-0.015|0.015|eyes-front eye_apart|-0.015|0.015|eyes-front eye_proud|-0.01|0.02|eye-side
 nose_slide|-0.03|0.03|nose-side mouth_slide|-0.02|0.02|face-front mouth_out|-0.005|0.02|lips-side
 ear_fwd|-0.04|0.04|head-side"

# A cell's movie: the casting at the size and place that put the view's window on the frame.
cell() { # name view with
  local v=(${(s:|:)view[$2]})
  [[ -n $v ]] || { echo "make-variants: no view $2" >&2; exit 1; }
  local S=$(( C / v[4] ))
  {
    print "refer = \"$root/reels/skull-castings.liven\""
    # Seen from far back through a long lens: a head drawn large for a close-up otherwise stands partly nearer
    # than the camera's near plane and is cut by it.
    print "size = [$C, $C]\nfps = 30\nend = 1\n[camera]\nkind = \"orthographic\"\nlens = 400\nat = [$(( C / 2.0 )), $(( C / 2.0 )), $(( C * 400 / 36.0 ))]"
    print "[[shape]]\nlike = \"human\"\nsize = $S"
    print "at = [$(( C / 2.0 - v[2] * S )), $(( C / 2.0 - v[3] * S ))]"
    print "turn = [$v[1]]\nwith = { $3 }"
  } > $out/$1.liven
  print $1 >> $out/todo.txt
}

report() { command -v tugtool >/dev/null && tugtool report unit "$@" >/dev/null 2>&1 || true; }

features=($@)
(( $#features )) || features=(nose lips eyes ears cheekbone cheeks tongue places)
for f in $features; do [[ -n $rows[$f] ]] || { echo "make-variants: no feature $f" >&2; exit 2; }; done
report plan variants --unit sheet --of $features

for f in $features; do
  report start variants $f
  : > $out/todo.txt
  sheet=$out/$f-sheet.liven
  r=(${=rows[$f]})
  nrow=$(( ($#r + 2) / 3 ))
  W=$(( 3 * (2 * C + 70) + 50 ))
  top=$(( C + 170 ))
  {
    print "# Written by Scripts/make-variants.sh."
    print "refer = \"$root/reels/skull-castings.liven\""
    print "size = [$W, $(( top + nrow * (C + 90) + 20 ))]\nfps = 30\nend = 1"
    print "[template.note]\nkind = \"text\"\nshadow = false\nfont = \"IBMPlexSans-Medm\"\ncolor = \"cream\"\nsize = 30"
    print "[[shape]]\nlike = \"note\"\nsize = 44\nat = [$(( W / 2 )), 50]\ntext = \"$title[$f]\""
  } > $sheet
  # The head at rest.
  rv=(${=rest[$f]})
  x=$(( W / 2 - ($#rv - 1) * (C + 10) / 2 ))
  for v in $rv; do
    cell $f-rest-$v $v "$base[$f]"
    print "[[shape]]\nkind = \"picture\"\npath = \"$f-rest-$v.png\"\nshadow = false\nat = [$x, $(( 90 + C / 2 ))]\nsize = [$C, $C]" >> $sheet
    x=$(( x + C + 10 ))
  done
  print "[[shape]]\nlike = \"note\"\nat = [$(( W / 2 )), $(( C + 120 ))]\ntext = \"at rest\"" >> $sheet
  # Each measure at its two ends.
  i=0
  for row in $r; do
    a=(${(s:|:)row})
    cell $f-$a[1]-low $a[4] "$base[$f], $a[1] = $a[2]"
    cell $f-$a[1]-high $a[4] "$base[$f], $a[1] = $a[3]"
    cx=$(( 60 + (i % 3) * (2 * C + 70) ))
    cy=$(( top + (i / 3) * (C + 90) ))
    {
      print "[[shape]]\nkind = \"picture\"\npath = \"$f-$a[1]-low.png\"\nshadow = false\nat = [$(( cx + C / 2 )), $(( cy + C / 2 ))]\nsize = [$C, $C]"
      print "[[shape]]\nkind = \"picture\"\npath = \"$f-$a[1]-high.png\"\nshadow = false\nat = [$(( cx + C + 10 + C / 2 )), $(( cy + C / 2 ))]\nsize = [$C, $C]"
      print "[[shape]]\nlike = \"note\"\nat = [$(( cx + C + 5 )), $(( cy + C + 36 ))]\ntext = \"$a[2]   $a[1]   $a[3]\""
    } >> $sheet
    i=$(( i + 1 ))
  done
  # The stills, several at once; a still that fails says so and fails the sheet.
  : > $out/failed.txt
  for n in $(<$out/todo.txt); do
    { $liven still $out/$n.liven --styles reels/styles --props reels/props --at 0 --out $out/$n.png >/dev/null 2>$out/$n.err || print $n >> $out/failed.txt } &
    while (( ${#jobstates} >= J )); do sleep 0.2; done
  done
  wait
  for n in $(<$out/failed.txt); do echo "make-variants: $n failed:" >&2; cat $out/$n.err >&2; done
  if [[ ! -s $out/failed.txt ]] \
     && $liven still $sheet --styles reels/styles --props reels/props --at 0 --out reels/out/skull-variants-$f.png >/dev/null; then
    report done variants $f pass
    echo "reels/out/skull-variants-$f.png"
  else
    report done variants $f fail
    report finish variants
    exit 1
  fi
done
report finish variants

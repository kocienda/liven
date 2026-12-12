#!/bin/zsh
# Make the poses' sheets (#muscle-poses): Scripts/make-pose-sheets.sh [shapes] [expressions] [sided] [together] [faces] [animals] [cheeks]
#
# A pose of the skull is two layers of pulls that add, a mouth shape and an expression at a strength
# (`reels/skull-poses.liven`, which holds every table), and these sheets are what the poses are judged by. Every
# cell is a casting of `reels/skull-castings.liven` under its muscles, each pull handed its formula
# `posed('<pull>', '<shape>', '<expression>', <strength>)` and nothing else moved.
#
#   shapes       the seventeen mouth shapes of speech and the mouth at rest: the mouth from the front, three-quarter
#                and the side, then the whole face.
#   expressions  the eight expressions, each at a quarter, a half and full, from the front and three-quarter.
#   sided        the one-sided ones (a wink, one brow, a sneer, a smirk, contempt) the same way.
#   together     speech under an expression: six mouth shapes plain and under a smile, sadness and anger.
#   faces        that a pose holds on any face: the plain person and two faces at far ends of the measures,
#                each at rest, in four expressions and two mouth shapes.
#   animals      the horse, the cow, the mouse, the dog and the cat: at rest, alert, in threat, pained, easy,
#                pleading (the inner brow alone) and drowsy (the third lid across).
#   cheeks       the cheeks blown out, drawn in and one blown out, each at a quarter, a half and full.
#   lips         the ring's three ways: pursed, funneled and tucked in over the teeth, each at a quarter, a half
#                and full, the mouth from the front and the side.
#   neck         the neck (`neck = 1`) from the front, three-quarter, the side and behind, at rest and in fear,
#                and the skull with no neck asked for.
#   skin         the 37 points a skin is checked at, on bare bone: at rest, in a smile, in surprise and in `ah`.
#                Blue is held to bone, amber held loosely, green free. Their numbers are
#                `reels/skull-pose-points.txt` (Scripts/make-pose-points.sh).
#
# With no argument all ten are made, as `reels/out/skull-pose-<name>.png`. The talking passage is a movie of its
# own, `reels/skull-talk.liven`.
#
# THE CHECKLIST a sheet is judged by. The pass ends when every line holds, or on a named blocker.
#   1. Each mouth shape reads as its sound's from the front and from the side: `shut` is sealed; `ah` is the
#      widest; `ee` is spread and shows teeth; `oo` is small, round and forward; `f` has the lower lip at the
#      upper teeth; `l` shows the tongue's tip up; `th` shows the tongue between the teeth; `teeth` shows both
#      rows, closed.
#   2. No two mouth shapes look alike.
#   3. Each expression reads at full with its label covered, is still that expression at a half, and at a
#      quarter differs from rest without being a small copy of full.
#   4. Each expression moves the brows, the lids or the nose as well as the mouth: with the mouth covered it
#      still reads. One that is a mouth shape on a still face goes back.
#   5. The real smile and the polite one differ round the eyes and nowhere else.
#   6. A one-sided expression is one-sided, and the other side does not sit dead.
#   7. A pose holds on the narrow face and the broad one: nothing pokes through, folds or leaves the face.
#   8. On an animal the ears, the lifted lip and the nostrils read from three-quarter.
#   9. Under an expression each mouth shape still reads, and `shut` still seals.
#  10. The passage's mouth shuts on every m, b and p, each shape lands on its word, the eyes lead the mouth
#      into an expression, and a blink covers a large change.
#  11. Nothing drawn before changes: the seven bone sheets, `./check-tests`, `./check-looks`, the people's sheet.
#  12. The second round's shapes read apart from their neighbors: `w` is tighter than `oo` and pushed forward; `ch` is
#      flared forward with the teeth shown; `r` is round with no teeth; `k` is open with the tongue's back up; `t` is `l` nearer
#      shut; `ih` stands between `eh` and `ee`; `uh` is slack.
#  13. A puffed cheek stands out past the face's side from the front, a sucked-in one falls inside it, and a
#      one-sided puff leaves the other side at rest.
#  14. The pupil is wider in fear than at rest and narrower in anger; on the cat it goes from a slit toward a
#      round. The third lid crosses from the inner corner under the two lids, and at rest nothing of it shows.
#  15. No dark dot shows on a shut eye at the whole face's size.
#  16. Funneled lips stand forward and flared, apart from pursed ones, which are small and tight; tucked lips
#      roll in and cover the teeth's edges. Each reads from the side at a half.
#  17. The neck reads from every side: the column behind, the two straps from behind the ear to the breastbone,
#      the collarbones, the hyoid and larynx in front. With `neck` at 0 nothing of it is drawn.
#  18. A held point stands where it stood in every pose, but one held to the jaw, which goes with the jaw; a
#      free point goes with its lip, lid, cheek or nostril. Every point shows from the front or three-quarter.
#  19. Each of the six people's skulls wears a pose by the same pulls (`reels/skull-people-poses.liven`), and
#      at rest draws as it did.
#
# A mesh is not cut by a `clip`, so a close-up is a movie of its own whose frame is the window, seen by a camera
# set far back behind a long lens. Nothing this writes is kept in the repository.
#
# It draws with the `liven` that `./build`, `./check-tests` and `./check-looks` build, and builds nothing.
set -e
root=$(cd "$(dirname "$0")/.." && pwd -P)
cd "$root"
liven=.build/incremental/debug/liven
[[ -x $liven ]] || { echo "make-pose-sheets: no $liven; run ./check-looks or ./build first" >&2; exit 1; }
C=${POSE_CELL:-400}   # a cell's side, px
J=8                   # stills drawn at once

# THE PULLS a pose is handed to, every one the skull has but the jaw's two wing muscles.
pulls=(digastric masseter temporalis orbicularis_oris lip_press buccinator buccinator_r buccinator_l zygomatic
  zygomatic_r zygomatic_l levator levator_r levator_l depressor_anguli depressor_anguli_r depressor_anguli_l
  depressor_labii mentalis risorius risorius_r risorius_l platysma orbicularis_oculi orbicularis_oculi_r
  orbicularis_oculi_l orbicularis_orbital orbicularis_orbital_r orbicularis_orbital_l frontalis frontalis_r
  frontalis_l frontalis_inner frontalis_outer frontalis_outer_r frontalis_outer_l corrugator corrugator_r
  corrugator_l levator_palpebrae levator_palpebrae_r levator_palpebrae_l dilator_naris nasalis nasalis_r
  nasalis_l levator_alae levator_alae_r levator_alae_l procerus auricular_a auricular_s auricular_p tongue_out
  tongue_up tongue_hump look_side look_up nictitans pupil_wide cheek_puff cheek_puff_r cheek_puff_l lip_funnel
  lip_tuck)

# THE VIEWS, each `turn:right:down:across:shape:expression:strength`: a turn, where the window's middle stands
# from the casting's place (skull lengths), how many skull lengths the window is across, and the pose.
mf='0, 0, 0:0:0.28:0.4'; mq='0, -40, 0:-0.3:0.28:0.4'; ms='0, -90, 0:-0.47:0.28:0.4'
ff='0, 0, 0:0:0.05:0.95'; fq='0, -40, 0:-0.18:0.05:0.95'; hq='0, -40, 0:0:0:1.2'
shp() { print "$mf:$1::0;$mq:$1::0;$ms:$1::0;$ff:$1::0" }
exs() { print "$ff::$1:0.25;$fq::$1:0.25;$ff::$1:0.5;$fq::$1:0.5;$ff::$1:1;$fq::$1:1" }
che() { print "$ff::$1:0.25;$hq::$1:0.25;$ff::$1:0.5;$hq::$1:0.5;$ff::$1:1;$hq::$1:1" }
lps() { print "$mf::$1:0.25;$ms::$1:0.25;$mf::$1:0.5;$ms::$1:0.5;$mf::$1:1;$ms::$1:1" }
nk() { print "0, 0, 0:0:0.75:1.5::$1:1;0, -40, 0:0:0.75:1.5::$1:1;0, -90, 0:0:0.75:1.5::$1:1;0, -150, 0:0:0.75:1.5::$1:1" }
sk() { print "0, 0, 0:0:0.08:1.2:$1:$2:1;0, -40, 0:0:0.08:1.2:$1:$2:1;0, -90, 0:0:0.08:1.2:$1:$2:1" }
tog() { print "${ff}:shut:${1}:${2};${ff}:ah:${1}:${2};${ff}:ee:${1}:${2};${ff}:oo:${1}:${2};${ff}:f:${1}:${2};${ff}:th:${1}:${2}" }
fac="${ff}:::0;${ff}::smile:1;${ff}::sad:1;${ff}::angry:1;${ff}::surprised:1;${ff}:ee::0;${ff}:oo::0"
ani() { print "$1:::0;$1::alert:1;$1::threat:1;$1::pained:1;$1::easy:1;$1::plead:1;$1::drowsy:1" }
aq='0, -40, 0:0.12:0:1.4'; am='0, -40, 0:0.2:0:1.3'; ad='0, -40, 0:0.05:0:1.2'; ac='0, -40, 0:0.1:0:1.9'

# THE ROWS, each `label|casting|measures|views`.
typeset -A rows
rows[shapes]="at rest|human||$(shp '')
shut: m b p|human||$(shp shut)
ah|human||$(shp ah)
eh|human||$(shp eh)
ih|human||$(shp ih)
ee|human||$(shp ee)
oh|human||$(shp oh)
oo|human||$(shp oo)
w|human||$(shp w)
r|human||$(shp r)
uh|human||$(shp uh)
f v|human||$(shp f)
l|human||$(shp l)
th|human||$(shp th)
t d n|human||$(shp t)
teeth: s z|human||$(shp teeth)
ch j sh|human||$(shp ch)
k g|human||$(shp k)"
rows[expressions]="smile|human||$(exs smile)
polite smile|human||$(exs polite)
sad|human||$(exs sad)
angry|human||$(exs angry)
afraid|human||$(exs afraid)
surprised|human||$(exs surprised)
disgusted|human||$(exs disgusted)"
rows[sided]="contempt|human||$(exs contempt)
wink|human||$(exs wink)
one brow|human||$(exs brow)
sneer|human||$(exs sneer)
smirk|human||$(exs smirk)"
rows[together]="plain|human||$(tog '' 0)
smiling|human||$(tog smile 0.7)
sad|human||$(tog sad 0.8)
angry|human||$(tog angry 0.8)"
rows[faces]="plain|human||$fac
narrow|human|face_w = 0.58, jaw_w = 0.5, mouth = 0.32, lip_h = 0.015, eye_size = 0.6, nose_w = 0.15, nose_tip = 0.19, chin = 0.06|$fac
broad|human|face_w = 0.74, jaw_w = 0.68, mouth = 0.5, lip_h = 0.028, eye_size = 0.8, nose_w = 0.25, nose_tip = 0.11, malar = 0.03|$fac"
rows[animals]="horse|horse||$(ani $aq)
cow|cow||$(ani $aq)
mouse|mouse||$(ani $am)
dog|dog||$(ani $ad)
cat|cat||$(ani $ac)"
rows[cheeks]="puffed|human||$(che puff)
sucked in|human||$(che suck)
one side|human||$(che puffside)"
rows[lips]="pursed|human||$(lps purse)
funneled|human||$(lps funnel)
tucked|human||$(lps tuck)"
rows[neck]="at rest|human|neck = 1|$(nk '')
in fear|human|neck = 1|$(nk afraid)
no neck asked|human||$(nk '')"
rows[skin]="at rest|human|skin_points = 1, muscles = 0|$(sk '' '')
smile|human|skin_points = 1, muscles = 0|$(sk '' smile)
surprised|human|skin_points = 1, muscles = 0|$(sk '' surprised)
ah|human|skin_points = 1, muscles = 0|$(sk ah '')"
sheets=("$@"); (( ${#sheets} )) || sheets=(shapes expressions sided together faces animals cheeks lips neck skin)
for name in $sheets; do
  [[ -n ${rows[$name]} ]] || { echo "make-pose-sheets: no sheet named $name (shapes, expressions, sided, together, faces, animals, cheeks, lips, neck, skin)" >&2; exit 1; }
  d=reels/out/pose-sheets/$name; rm -rf $d; mkdir -p $d
  lines=("${(@f)rows[$name]}")
  f1=("${(@s:|:)lines[1]}"); vv=("${(@s:;:)f1[4]}"); cols=${#vv}; L=250; T=44
  sheet=$d/sheet.liven
  print "size = [$(( cols*(C+5) + L + 5 )), $(( ${#lines}*(C+10) + 10 + T ))]\nfps = 30\nend = 1" > $sheet
  j=0
  for line in $lines; do
    f=("${(@s:|:)line}"); i=0
    for v in "${(@s:;:)f[4]}"; do
      a=("${(@s.:.)v}"); S=$(( C / a[4] )); k=${a[7]:-0}
      w="muscles = 2, bare = -1"; [[ -n $f[3] ]] && w="$w, $f[3]"
      for p in $pulls; do w="$w, $p = \"= posed('$p', '$a[5]', '$a[6]', $k)\""; done
      print "refer = \"$root/reels/skull-poses.liven\"\nsize = [$C, $C]\nfps = 30\nend = 1\n[camera]\nkind = \"orthographic\"\nlens = 400\nat = [$(( C/2.0 )), $(( C/2.0 )), $(( C*400/36.0 ))]\n[[shape]]\nlike = \"$f[2]\"\nsize = $S\nat = [$(( C/2.0 - a[2]*S )), $(( C/2.0 - a[3]*S ))]\nturn = [$a[1]]\nwith = { $w }" > $d/$j-$i.liven
      ( $liven still $d/$j-$i.liven --styles reels/styles --props reels/props --at 0 --out $d/$j-$i.png >/dev/null 2>$d/$j-$i.err || { print "$f[1], view $i:"; cut -c1-400 $d/$j-$i.err } ) &
      while (( ${#jobstates} >= J )); do sleep 0.2; done
      print "[[shape]]\nkind = \"picture\"\npath = \"$j-$i.png\"\nshadow = false\nat = [$(( L + i*(C+5) + C/2 )), $(( T + 10 + j*(C+10) + C/2 ))]\nsize = [$C, $C]" >> $sheet
      if (( j == 0 )); then
        head="$a[5]"; [[ -n $a[6] && $name != together ]] && head="$k"; [[ $name == faces || $name == animals ]] && head="${a[6]:-${a[5]:-at rest}}"
        [[ $name == shapes ]] && head=${${(s:,:):-"the mouth,three-quarter,the side,the face"}[i+1]}
        [[ $name == neck || $name == skin ]] && head=${${(s:,:):-"the front,three-quarter,the side,behind"}[i+1]}
        print "[[shape]]\nkind = \"text\"\nshadow = false\nfont = \"IBMPlexSans-Medm\"\ncolor = \"cream\"\nsize = 24\nat = [$(( L + i*(C+5) + C/2 )), $(( T/2 + 6 ))]\ntext = \"$head\"" >> $sheet
      fi
      i=$((i+1))
    done
    print "[[shape]]\nkind = \"text\"\nshadow = false\nfont = \"IBMPlexSans-Medm\"\ncolor = \"cream\"\nsize = 28\nat = [$(( L/2 )), $(( T + 10 + j*(C+10) + C/2 ))]\ntext = \"$f[1]\"" >> $sheet
    j=$((j+1))
  done
  wait
  $liven still $sheet --styles reels/styles --props reels/props --at 0 --out reels/out/skull-pose-$name.png 2>&1 | tail -1 | cut -c1-300
done

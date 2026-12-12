#!/bin/zsh
# Make the poses' sheets (#muscle-poses): Scripts/make-pose-sheets.sh [<sheet>…], the sheets named below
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
#   more         the fifth round's expressions: laugh, wince, pout, doubt, think and squint, as `expressions` is.
#   sides        an expression on one side of the face at a time: on both, on the picture's right alone and on
#                its left alone, and two different ones a side (`worn`).
#   parts        each two-sided pull of the lids, the brows and the mouth's corners alone on one side, the other
#                at rest.
#   split        two expressions at once, one a side, and one over another.
#   blocks       that nothing blocks anything: a wink and a blink under surprise and fear, `ah` under anger, a
#                clench under a laugh, each beside its parts.
#   people-shapes, people-expressions, people-quarter
#                the six people of `reels/people-castings.liven` as bone under muscle: every mouth shape from the
#                front, every expression from the front, and every expression from three-quarter. A cell is 320 px.
#
# With no argument all eighteen are made, as `reels/out/skull-pose-<name>.png`. The talking passage is a movie of its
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
#  15. Nothing of the eye shows on a lid: no dot on a shut eye, no iris on a lowered lid, at any size a cell is drawn. The painter keeps this (art is painted only where its own surface is nearest), and the skull holds no guard for it.
#  16. Funneled lips stand forward and flared, apart from pursed ones, which are small and tight; tucked lips
#      roll in and cover the teeth's edges. Each reads from the side at a half.
#  17. The neck reads from every side: the column behind, the two straps from behind the ear to the breastbone,
#      the collarbones, the hyoid and larynx in front. With `neck` at 0 nothing of it is drawn.
#  18. A held point stands where it stood in every pose, but one held to the jaw, which goes with the jaw; a
#      free point goes with its lip, lid, cheek or nostril. Every point shows from the front or three-quarter.
#  19. Each of the six people's skulls wears a pose by the same pulls (`reels/skull-people-poses.liven`), and
#      at rest draws as it did.
#  20. Nothing blocks anything: a lid shuts whole under any brow or lid lifter, the jaw opens under any
#      expression that clenches it and clenches where the mouth shape leaves it shut, and a seal still seals.
#  21. Each side reacts alone: any lid, brow or mouth-corner pull, and any whole expression, on one side with
#      the other at rest or in a different expression, and each eye its own gaze, pupil and third lid.
#  22. Each of the six people takes every mouth shape and every expression, the teeth covered where the lips
#      close over them, from the front and three-quarter.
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
pulls=(digastric masseter temporalis orbicularis_oris lip_press lip_funnel lip_tuck procerus tongue_out tongue_up
  tongue_hump)
# The two-sided ones, each handed three times: the pull both sides share and each side's own.
for p in buccinator zygomatic levator depressor_anguli depressor_labii mentalis risorius platysma orbicularis_oculi \
  orbicularis_orbital frontalis frontalis_inner frontalis_outer corrugator levator_palpebrae dilator_naris nasalis \
  levator_alae auricular_a auricular_s auricular_p cheek_puff nictitans look_side look_up pupil_wide; do
  pulls+=($p ${p}_r ${p}_l)
done

# A CELL'S FORMULA for the pull `@P`: `posed` for a plain expression. An expression written `a+b` is two at once,
# and `a~R` or `a~L` is one worn on our right or our left alone, each through `worn`.
frm() {
  if [[ $2 == *[+~]* ]]; then
    local a=() x n
    for x in "${(@s:+:)2}"; do
      n=${x%%\~*}
      case $x in *\~R) a+=("'$n', $3, 0");; *\~L) a+=("'$n', 0, $3");; *) a+=("'$n', $3, $3");; esac
    done
    (( ${#a} < 2 )) && a+=("'', 0, 0")
    print -r "worn('@P', '$1', $a[1], $a[2])"
  else
    print -r "posed('@P', '$1', '$2', $3)"
  fi
}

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
# THE FOURTH ROUND'S SHEETS.
rows[more]="laugh|human||$(exs laugh)
wince|human||$(exs wince)
pout|human||$(exs pout)
doubt|human||$(exs doubt)
think|human||$(exs think)
squint|human||$(exs squint)"
sd() { print "$ff::$1~R:1;$fq::$1~R:1;$ff::$1~L:1;$fq::$1~L:1" }
rows[sides]="smile|human||$(sd smile)
sad|human||$(sd sad)
angry|human||$(sd angry)
afraid|human||$(sd afraid)
surprised|human||$(sd surprised)
disgusted|human||$(sd disgusted)
laugh|human||$(sd laugh)
wince|human||$(sd wince)"
pt() { local v=() x; for x in "$@"; do v+=("$ff::$x:1"); done; print "${(j:;:)v}" }
rows[parts]="the lids|human||$(pt orbicularis_oculi~R orbicularis_oculi~L levator_palpebrae~R levator_palpebrae~L orbicularis_orbital~R orbicularis_oculi~R+levator_palpebrae~L)
the brows|human||$(pt frontalis~R frontalis~L frontalis_inner~R frontalis_outer~L corrugator~R frontalis~R+corrugator~L)
the corners|human||$(pt zygomatic~R zygomatic~L depressor_anguli~R risorius~L buccinator~R zygomatic~R+depressor_anguli~L)
the lips, the nose, the look|human||$(pt levator~R depressor_labii~L mentalis~R levator_alae~L cross platysma~R)"
rows[split]="one a side|human||$(pt smile~R+sad~L surprised~R+angry~L blink~R+surprised~L laugh~R+wince~L afraid~R+disgusted~L polite~R+sneer~L)
two at once|human||$(pt smile+wink surprised+blink sad+brow angry+sneer afraid+cross laugh+squint)"
bl() { print "${ff}::$1+blink:1;${ff}::$1+wink:1;${ff}::$1+brow:1;${ff}:shut:$1:1;${ff}:ah:$1:1;${ff}:oo:$1:1;${ff}:f:$1:1" }
rows[blocks]="smile|human||$(bl smile)
sad|human||$(bl sad)
angry|human||$(bl angry)
afraid|human||$(bl afraid)
surprised|human||$(bl surprised)
disgusted|human||$(bl disgusted)
laugh|human||$(bl laugh)
wince|human||$(bl wince)"
# THE SIX PEOPLE in every mouth shape and every expression. A person's skull is cast by its head, whose size is
# the head's and whose place is its neck's foot, so its window is set by `PF` and `PD` beside a bare skull's.
pm='0, 0, 0:0:0.2:0.62'; pq='0, -40, 0:-0.14:0.05:0.95'
psh() { local v=() x; for x in '' shut ah eh ih ee oh oo w r uh f l th t teeth ch k; do v+=("$pm:$x::0"); done; print "${(j:;:)v}" }
pex() { local v=() x; for x in smile polite sad angry afraid surprised disgusted laugh wince pout contempt wink brow sneer smirk squint doubt think; do v+=("$1::$x:1"); done; print "${(j:;:)v}" }
ppl() { local who; for who in jobs lincoln king monroe kahlo mona; do print "$who|$who-bone||$1"; done }
rows[people-shapes]=$(ppl "$(psh)")
rows[people-expressions]=$(ppl "$(pex $ff)")
rows[people-quarter]=$(ppl "$(pex $pq)")
PF=${POSE_PF:-5.1}; PD=${POSE_PD:-0.6}
captioned=(parts split blocks sides people-shapes people-expressions people-quarter)
all=(shapes expressions sided together faces animals cheeks lips neck skin more sides parts split blocks people-shapes people-expressions people-quarter skin-fit)
sheets=("$@"); (( ${#sheets} )) || sheets=($all)
for name in $sheets; do
  # The skin's fit (#skin, S1): three movies kept whole in reels/, drawn as they stand.
  if [[ $name == skin-fit ]]; then
    for m in skin-fit skin-fit-through skin-fit-plain; do
      $liven still reels/$m.liven --styles reels/styles --props reels/props --at 0 --out reels/out/$m.png 2>&1 | tail -1 | cut -c1-300
    done
    continue
  fi
  [[ -n ${rows[$name]} ]] || { echo "make-pose-sheets: no sheet named $name ($all)" >&2; exit 1; }
  d=reels/out/pose-sheets/$name; rm -rf $d; mkdir -p $d
  C=${POSE_CELL:-400}; [[ $name == people-* ]] && C=${POSE_CELL:-320}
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
      fm=$(frm "$a[5]" "$a[6]" $k)
      for p in $pulls; do w="$w, $p = \"= ${fm//@P/$p}\""; done
      ref="\"$root/reels/skull-poses.liven\""; ax=$(( C/2.0 - a[2]*S )); ay=$(( C/2.0 - a[3]*S ))
      if [[ $f[2] == *-bone ]]; then
        w="muscles = 2"; for p in $pulls; do w="$w, $p = \"= ${fm//@P/$p}\""; done
        ref="[\"$root/reels/people-castings.liven\", \"$root/reels/skull-poses.liven\"]"; ay=$(( ay + PD*S )); S=$(( S*PF ))
      fi
      print "refer = $ref\nsize = [$C, $C]\nfps = 30\nend = 1\n[camera]\nkind = \"orthographic\"\nlens = 400\nat = [$(( C/2.0 )), $(( C/2.0 )), $(( C*400/36.0 ))]\n[[shape]]\nlike = \"$f[2]\"\nsize = $S\nat = [$ax, $ay]\nturn = [$a[1]]\nwith = { $w }" > $d/$j-$i.liven
      ( $liven still $d/$j-$i.liven --styles reels/styles --props reels/props --at 0 --out $d/$j-$i.png >/dev/null 2>$d/$j-$i.err || { print "$f[1], view $i:"; cut -c1-400 $d/$j-$i.err } ) &
      while (( ${#jobstates} >= J )); do sleep 0.2; done
      print "[[shape]]\nkind = \"picture\"\npath = \"$j-$i.png\"\nshadow = false\nat = [$(( L + i*(C+5) + C/2 )), $(( T + 10 + j*(C+10) + C/2 ))]\nsize = [$C, $C]" >> $sheet
      (( ${captioned[(Ie)$name]} )) && print "[[shape]]\nkind = \"rect\"\nshadow = false\ncolor = \"#15181c\"\nat = [$(( L + i*(C+5) + C/2 )), $(( T + 10 + j*(C+10) + C - 13 ))]\nsize = [$C, 26]\n[[shape]]\nkind = \"text\"\nshadow = false\nfont = \"IBMPlexSans-Medm\"\ncolor = \"cream\"\nsize = 17\nat = [$(( L + i*(C+5) + C/2 )), $(( T + 10 + j*(C+10) + C - 14 ))]\ntext = \"${a[5]:+$a[5] }${a[6]//\~/ }\"" >> $sheet
      if (( j == 0 )) && ! (( ${captioned[(Ie)$name]} )); then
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

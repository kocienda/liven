#!/bin/zsh
# THE POINTS A SKIN IS CHECKED AT, BY NUMBER (#muscle-poses, third round). Writes `reels/skull-pose-points.txt`:
# for the human skull at rest, in each mouth shape and in each expression at full, where each of the 37 points of
# `reels/props/skull.toml`'s table WHERE SKIN IS HELD AND WHERE IT SLIDES stands, and how far it has moved from
# rest. A skin laid over the skull is right where its own vertex at each point stands at these numbers: a held
# point's on the bone, a free point's on the point.
#
# The numbers are px of a skull drawn 1000 px tall and facing the viewer, from the skull's own origin: x to the
# viewer's right, the side the parts named `-r` stand on, y up, z toward the viewer. Each is read by `liven bingo --eval` of `joint('face/<part>')`, the
# joint of the part the point's bead stands in, with each pull handed
# `posed('<pull>', '<shape>', '<expression>', 1)` as `Scripts/make-pose-sheets.sh` hands it. Nothing is drawn.
#
#   Scripts/make-pose-points.sh          writes reels/skull-pose-points.txt
#
# It reads with the `liven` that `./build`, `./check-tests` and `./check-looks` build, and builds nothing.
set -e
root=${0:A:h:h}
cd "$root"
liven=.build/incremental/debug/liven
[[ -x $liven ]] || { echo "make-pose-points: no $liven; run ./check-looks or ./build first" >&2; exit 1; }

# The pulls, as Scripts/make-pose-sheets.sh lists them.
pulls=(digastric masseter temporalis orbicularis_oris lip_press lip_funnel lip_tuck buccinator buccinator_r buccinator_l zygomatic
  zygomatic_r zygomatic_l levator levator_r levator_l depressor_anguli depressor_anguli_r depressor_anguli_l
  depressor_labii mentalis risorius risorius_r risorius_l platysma orbicularis_oculi orbicularis_oculi_r
  orbicularis_oculi_l orbicularis_orbital orbicularis_orbital_r orbicularis_orbital_l frontalis frontalis_r
  frontalis_l frontalis_inner frontalis_outer frontalis_outer_r frontalis_outer_l corrugator corrugator_r
  corrugator_l levator_palpebrae levator_palpebrae_r levator_palpebrae_l dilator_naris nasalis nasalis_r
  nasalis_l levator_alae levator_alae_r levator_alae_l procerus auricular_a auricular_s auricular_p tongue_out
  tongue_up tongue_hump look_side look_up nictitans pupil_wide cheek_puff cheek_puff_r cheek_puff_l)

# The points: the part each stands in, and how its skin is held (held, loose or free).
points=(skin-bridge:held skin-orbit-r:held skin-orbit-l:held skin-cheekbone-r:held skin-cheekbone-l:held
  skin-ear-r:held skin-ear-l:held depressor-o-r:held depressor-o-l:held
  skin-crown:loose brow-i-r:loose brow-i-l:loose brow-m-r:loose brow-m-l:loose brow-e-r:loose brow-e-l:loose
  skin-chin:loose chin-pad-r:loose chin-pad-l:loose skin-angle-r:loose skin-angle-l:loose
  lid-u-r:free lid-u-l:free lid-l-r:free lid-l-l:free skin-nostril-r:free skin-nostril-l:free
  buccinator-m-r:free buccinator-m-l:free corner-r:free corner-l:free lip-u:free lip-l:free
  lip-uq-r:free lip-uq-l:free lip-lq-r:free lip-lq-l:free)

# The poses: a name, its mouth shape and its expression.
poses=(rest:rest:rest)
for s in ah eh ee ih uh oh oo w r l th t teeth ch k f shut; do poses+=("shape ${s}:${s}:rest"); done
for e in smile polite sad angry afraid surprised disgusted contempt wink brow sneer smirk puff suck puffside funnel tuck; do
  poses+=("expression ${e}:rest:${e}")
done

d=$(mktemp -d "${TMPDIR:-/tmp}/pose-points.XXXXXX")
ask="= ["; for p in $points; do ask="$ask joint('face/${p%%:*}'),"; done; ask="${ask%,} ]"
i=0
for pose in $poses; do
  a=("${(@s.:.)pose}")
  w="muscles = 2, bare = -1"
  for p in $pulls; do w="$w, $p = \"= posed('$p', '$a[2]', '$a[3]', 1)\""; done
  print "refer = \"$root/reels/skull-poses.liven\"\nsize = [1200, 1200]\nfps = 30\nend = 1\n[camera]\nkind = \"orthographic\"\nlens = 400\nat = [600, 600, 13333]\n[[shape]]\nlike = \"human\"\nid = \"face\"\nsize = 1000\nat = [600, 600]\nwith = { $w }" > $d/$i.liven
  $liven bingo --eval "$ask" --scene $d/$i.liven --styles reels/styles --props reels/props --at 0 > $d/$i.out 2> $d/$i.err \
    || { echo "make-pose-points: $a[1]: $(cut -c1-300 $d/$i.err)" >&2; exit 1; }
  tr -d '[]' < $d/$i.out | tr ',' '\n' | awk 'NF { printf "%s%s", $1, (++n % 3 ? " " : "\n") }' > $d/$i.xyz
  i=$(( i + 1 ))
done

out=reels/skull-pose-points.txt
{
  print "# Where the 37 skin points of reels/props/skull.toml stand in each pose, written by Scripts/make-pose-points.sh."
  print "# The human skull, drawn 1000 px tall; px from the skull's own origin: x to the viewer's right, the side"
  print "# of the parts named -r, y up, z toward the viewer. dx, dy and dz are the point's move from rest. A held point's skin stays on"
  print "# the bone, a loose point's slides a little over it, and a free point's skin goes where the point goes."
  print "# A point held to the jaw (depressor-o, and loosely skin-chin, chin-pad and skin-angle) goes with the jaw."
  i=0
  for pose in $poses; do
    a=("${(@s.:.)pose}")
    print "\n$a[1]"
    printf "  %-18s %-6s %8s %8s %8s %8s %8s %8s\n" point hold x y z dx dy dz
    print -l ${points} | paste -d ' ' - $d/$i.xyz $d/0.xyz | awk '{ split($1, p, ":"); x = $2 - 600; y = $3 - 600; z = $4;
      dx = $2 - $5; dy = $3 - $6; dz = $4 - $7;
      printf "  %-18s %-6s %8.1f %8.1f %8.1f %8.1f %8.1f %8.1f\n", p[1], p[2], x, y, z, dx + 0, dy + 0, dz + 0 }' | sed 's/ -0\.0/  0.0/g'
    i=$(( i + 1 ))
  done
} > $out
rm -rf $d
echo "$out: ${#poses} poses, ${#points} points"

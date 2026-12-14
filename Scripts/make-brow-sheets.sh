#!/bin/zsh
# Make the brow, forehead and temple's sheets (`notes/skin/brow.md`, B2):
#   Scripts/make-brow-sheets.sh [plain] [measures] [creatures]
#
# The skin of the brow, the forehead and the temple is one sheet of `reels/props/skull.toml`, drawn by
# `brow_skin = 1` over the eyes' skin, and these sheets are what it is judged by. `plain` draws it on the plain
# person over the skull and its muscles: the front large, then three-quarter from both sides, the side, from above
# and from 35 degrees below. `measures` draws each of its measures low and high, then the bone's measures that move
# it and the two pairs that must not be confused, each from the front and three-quarter. `creatures` draws the
# horse, the cow, the mouse, the dog and the cat of `reels/skull-castings.liven`, each with its own measures.
# With no argument all three are made, as `reels/out/skull-brow-plain.png`, `skull-brow-measures.png` and
# `skull-brow-creatures.png`. Nothing this writes is kept in the repository.
#
# It draws with the `liven` that `./build`, `./check-tests` and `./check-looks` build, and builds nothing.
set -e
root=$(cd "$(dirname "$0")/.." && pwd -P)
cd "$root"
liven=.build/incremental/debug/liven
[[ -x $liven ]] || { echo "make-brow-sheets: no $liven; run ./check-looks or ./build first" >&2; exit 1; }
J=8     # stills drawn at once
on="muscles = 2, eye_bare = 1, brow_skin = 1"

# A view: `turn x:turn y:size:x:y:z`, the head's turn, the size it is drawn at, and the point of it (px at size
# 640, x right, y up, z forward) set at the cell's middle.
vf="0:0:1280:0:70:110"; vq="0:-40:1280:0:70:110"; vi="0:40:1280:0:70:110"; vs="0:-90:1280:0:70:110"
va="50:0:1280:0:70:110"; vb="-35:0:1280:0:70:110"
sf="0:0:900:0:60:110"; sq="0:-40:900:0:60:110"

# cell <dir> <name> <casting> <with> <view> <w> <h>: one still of one casting, `skull` the plain person.
cell() {
  local v=("${(@s.:.)5}") W=$6 H=$7 at who
  at=$(awk -v rx=$v[1] -v ry=$v[2] -v s=$(( v[3] / 640.0 )) -v W=$W -v H=$H -v x=$v[4] -v y=$v[5] -v z=$v[6] 'BEGIN {
    d = 3.14159265 / 180; x *= s; y *= s; z *= s
    y1 = y * cos(rx * d) - z * sin(rx * d); z1 = y * sin(rx * d) + z * cos(rx * d); x2 = x * cos(ry * d) + z1 * sin(ry * d)
    printf "%d, %d", W / 2 - x2, H / 2 + y1 }')
  who="like = \"$3\""; [[ $3 == skull ]] && who="cast-member = \"skull\""
  print "refer = \"$root/reels/skull-castings.liven\"\nsize = [$W, $H]\nfps = 2\nend = 1\n[light]\nsky = \"#d9cdb4\"\nfrom = [-0.3, 0.85, 0.55]\n[camera]\nkind = \"orthographic\"\n[[shape]]\n$who\nid = \"x\"\nat = [$at]\nsize = $v[3]\nturn = [$v[1], $v[2], 0]\nwith = { $4 }" > $1/$2.liven
  ( $liven still $1/$2.liven --styles reels/styles --props reels/props --at 0 --out $1/$2.png >/dev/null 2>$1/$2.err || { print "$2:"; cut -c1-400 $1/$2.err } ) &
  while (( ${#jobstates} >= J )); do sleep 0.2; done
}
# place <sheet> <picture> <x> <y> <w> <h> [caption]: a picture on a sheet by its top left corner, captioned at its foot.
place() {
  print "[[shape]]\nkind = \"picture\"\npath = \"$2.png\"\nshadow = false\nat = [$(( $3 + $5 / 2 )), $(( $4 + $6 / 2 ))]\nsize = [$5, $6]" >> $1
  [[ -n $7 ]] && print "[[shape]]\nkind = \"rect\"\nshadow = false\ncolor = \"#15181c\"\nat = [$(( $3 + $5 / 2 )), $(( $4 + $6 - 15 ))]\nsize = [$5, 30]\n[[shape]]\nkind = \"text\"\nshadow = false\nfont = \"IBMPlexSans-Medm\"\ncolor = \"#f4ead6\"\nsize = 19\nat = [$(( $3 + $5 / 2 )), $(( $4 + $6 - 15 ))]\ntext = \"$7\"" >> $1
  return 0
}
# rows <name> <cell w> <cell h> <row>...: a sheet of rows, each `caption|casting|with|view;view;…`.
rows() {
  local name=$1 W=$2 H=$3 d=reels/out/brow-sheets/$1 j=0 i line f v n; shift 3
  rm -rf $d; mkdir -p $d
  f=("${(@s:|:)1}"); n=${#${(@s:;:)f[4]}}
  print "size = [$(( n * (W + 6) + 6 )), $(( $# * (H + 6) + 6 ))]\nfps = 2\nend = 1\n[style]\nname = \"neomod\"" > $d/sheet.liven
  for line in "$@"; do
    f=("${(@s:|:)line}"); i=0
    for v in "${(@s:;:)f[4]}"; do
      cell $d $j-$i $f[2] "$f[3]" $v $W $H
      place $d/sheet.liven $j-$i $(( 6 + i * (W + 6) )) $(( 6 + j * (H + 6) )) $W $H "$( (( i == 0 )) && print -r -- $f[1] )"
      i=$(( i + 1 ))
    done
    j=$(( j + 1 ))
  done
  wait
  $liven still $d/sheet.liven --at 0 --out reels/out/skull-brow-$name.png 2>&1 | tail -1 | cut -c1-300
}

sheets=("$@"); (( ${#sheets} )) || sheets=(plain measures creatures)
for name in $sheets; do
  case $name in
  plain)
    d=reels/out/brow-sheets/plain; rm -rf $d; mkdir -p $d
    cell $d front skull "$on" $vf 1600 1200
    for p in "q:$vq" "i:$vi" "s:$vs" "a:$va" "b:$vb"; do cell $d ${p%%:*} skull "$on" ${p#*:} 1600 1200; done
    wait
    print "size = [2418, 1818]\nfps = 2\nend = 1\n[style]\nname = \"neomod\"" > $d/sheet.liven
    place $d/sheet.liven front 6 6 1600 1200 "the front"
    place $d/sheet.liven q 1612 6 800 597 "three-quarter, the outer side"
    place $d/sheet.liven i 1612 609 800 597 "three-quarter, the inner side"
    place $d/sheet.liven s 6 1212 800 600 "the side"
    place $d/sheet.liven a 812 1212 800 600 "from above"
    place $d/sheet.liven b 1618 1212 794 600 "from 35 degrees below"
    $liven still $d/sheet.liven --at 0 --out reels/out/skull-brow-plain.png 2>&1 | tail -1 | cut -c1-300 ;;
  measures)
    w="$sf;$sq"; r=()
    for m in "brow_full:0:1" "temple_full:0:1" "temple_pit:0:1" "fore_lines:0:1" "frown_lines:0:1" "brow:0:0.03" "brow_up:-0.02:0.03" "brow_arch:0:0.5" "brain_tilt:-4:8" "waist:0:0.12"; do
      a=("${(@s.:.)m}")
      r+=("$a[1] = $a[2]|skull|$on, $a[1] = $a[2]|$w" "$a[1] = $a[3]|skull|$on, $a[1] = $a[3]|$w")
    done
    r+=("heavy by brow_full = 1|skull|$on, brow_full = 1|$w" "heavy by the bone, brow = 0.03|skull|$on, brow = 0.03|$w")
    r+=("hollow temple, temple_full = 0|skull|$on, temple_full = 0|$w" "narrow forehead, waist = 0.12|skull|$on, waist = 0.12|$w")
    # Two rows side by side: low at the left, high at the right.
    rr=(); for (( k = 1; k < ${#r}; k += 2 )); do
      lo=("${(@s:|:)r[k]}"); hi=("${(@s:|:)r[k+1]}"); rr+=("$r[k]" "$r[k+1]")
    done
    rows measures 600 450 $rr ;;
  creatures)
    c="0:0:1100:0:40:110;0:-40:1100:0:40:110;0:-90:1100:0:40:110"
    rows creatures 700 525 \
      "horse|horse|$on, brow_full = 0, temple_full = 0.4, temple_pit = 0.6|$c" \
      "cow|cow|$on, brow_full = 0.1, temple_full = 0.5, temple_pit = 0.2|$c" \
      "mouse|mouse|$on, brow_full = 0, temple_full = 0.5, temple_pit = 0|$c" \
      "dog|dog|$on, brow_full = 0.5, temple_full = 0.7, temple_pit = 0|$c" \
      "cat|cat|$on, brow_full = 0.1, temple_full = 0.6, temple_pit = 0|$c" ;;
  *) echo "make-brow-sheets: no sheet named $name (plain measures creatures)" >&2; exit 1 ;;
  esac
done

#!/bin/zsh
# mk.sh <out.liven> <cols> <cellw> <cellh> <scale> then lines on stdin: label|with|tilt|dx|dy   (with = PIC:<file> places a picture)
out=$1; cols=$2; cw=$3; ch=$4; s=$5
lines=("${(@f)$(cat)}")
n=${#lines}
rows=$(( (n + cols - 1) / cols ))
W=$(( cols * (cw + 16) + 16 )); H=$(( rows * (ch + 64) + 16 ))
{
print "size = [$W, $H]\nfps = 30\nend = 1\n\n[style]\nname = \"neomod\"\n\n[stills]\nall = 0.5\n"
print "[[shape]]\nkind = \"rect\"\nshadow = false\nradius = 0\ncolor = \"#f6ebd9\"\nat = [$((W/2)), $((H/2))]\nsize = [$W, $H]\n"
i=0
for l in $lines; do
  p=("${(@s:|:)l}")
  c=$(( i % cols )); r=$(( i / cols ))
  cx=$(( 16 + c * (cw + 16) + cw / 2 )); cy=$(( 16 + r * (ch + 64) + ch / 2 ))
  print "[[shape]]\nkind = \"rect\"\nid = \"w$i\"\nshadow = false\nradius = 14\ncolor = \"#d9d3bd\"\nat = [$cx, $cy]\nsize = [$cw, $ch]\n"
  if [[ ${p[2]} == PIC:* ]]; then
    print "[[shape]]\nkind = \"picture\"\nshadow = false\npath = \"${p[2]#PIC:}\"\nclip = \"w$i\"\nat = [$cx, $cy]\nsize = [$cw, $ch]\n"
  else
    print "[[shape]]\ncast-member = \"hand3\"\nclip = \"w$i\"\nat = [$(( cx + ${p[4]:-0} )), $(( cy + ${p[5]:-0} ))]\nscale = $s\ntilt = ${p[3]:-0}\nwith = { px = $s, light = ${p[3]:-0}, ${p[2]} }\n"
  fi
  print "[[shape]]\nkind = \"text\"\nshadow = false\ntext = \"${p[1]}\"\ncolor = \"#2b3a4a\"\nat = [$cx, $(( cy + ch / 2 + 30 ))]\nsize = 22\n"
  i=$(( i + 1 ))
done
} > $out

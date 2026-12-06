#!/bin/zsh
# writes props/hand3.toml: the bingo block (the presets' table from presets.txt, then body.bingo), then the shapes
out=props/hand3.toml
{
cat <<'EOF'
about = "a hand built in three dimensions: joints as points in the hand's own space, one view, flesh by segment in depth order"
category = "people"

EOF
print 'bingo = """'
# the words' numbers, and each setting by word
words=($(cut -d' ' -f1 presets.txt)); nw=${#words}
print -n "let wi = "; i=0; for w in $words; do print -n "if '\$hand' == '$w' then $i else "; i=$((i+1)); done; print "0"
print -n "let wj = "; i=0; for w in $words; do print -n "if '\$to' == '$w' then $i else "; i=$((i+1)); done; print "wi"
for c in {0..12}; do
  print -n "fn s$c(g) = "; i=0
  while read w v; do a=(${=v}); i=$((i+1)); if (( i < nw )); then print -n "if g == $((i-1)) then ${a[$((c+1))]} else "; else print "${a[$((c+1))]}"; fi; done < presets.txt
  print "fn h$c(g, g2) = if \$blend == 0 then s$c(g) else s$c(g) + \$blend * (s$c(g2) - s$c(g))"
done
# a chain written with @ is written out three times: for a path, a tone and a nail
while IFS= read -r line; do
  if [[ $line == fn*@* ]]; then for x in d c n; do print -r -- "${line//@/_$x}"; done; else print -r -- "$line"; fi
done < body.bingo
print '"""'
cat params.toml
cat <<'EOF'
[template.h]
kind = "path"
shadow = false
box = [240, 240]
at = [0, 0]
size = [240, 240]

[template.fill]
like = "h"

[template.line]
like = "h"
stroke = "= mix('$skin', '$deep', 0.34)"
stroke_width = "= 1.9 * $px"
cap = "butt"
clip = "sil"

[template.nail]
like = "h"
color = "$nail"
clip = "sil"

[[shape]]
id = "sil"
like = "h"
hide = true
color = "#000000"
d = "= sil"

EOF
gate() { print -r -- "join('M 0 0 L 0 ', if $1 then zz($2) else $3)" }
arm() { cat <<EOF
[[shape]]
like = "fill"
d = "= join('M 0 0 L 0 ', if aon != $1 then zz(if aon == $1 then 1 else 0) else aflesh(afx, afy, afz, vEX(vT, vP), vEY(vT, vP), vEZ(vT, vP)))"
color = "= shade(lit(pv(afx, afy, afz, vEX(vT, vP), vEY(vT, vP), vEZ(vT, vP)), pd(afx, afy, afz, vDXY(vT, vP), vDZ(vT, vP))))"

[[shape]]
like = "h"
d = "= join('M 0 0 L 0 ', if aon != $1 then zz(if aon == $1 then 1 else 0) else asleeve(afx, afy, afz, vEX(vT, vP), vEY(vT, vP), vEZ(vT, vP)))"
stroke = "\$sleeve"
cap = "butt"
stroke_width = "= armw(vT, vP) * \$px"

EOF
}
thumb() { for k in 0 1 2; do cat <<EOF
[[shape]]
like = "line"
d = "= join('M 0 0 L 0 ', tsl_d($1, 1, $k))"

[[shape]]
like = "fill"
d = "= join('M 0 0 L 0 ', tsl_d($1, 0, $k))"
color = "= shade(if ton != $1 then 1 else tgo_c(0, $k))"

EOF
done
cat <<EOF
[[shape]]
like = "nail"
d = "= join('M 0 0 L 0 ', tsl_n($1))"

EOF
}
palm() { cat <<EOF
[[shape]]
like = "line"
d = "= join('M 0 0 L 0 ', if pon != $1 then zz(if pon == $1 then 1 else 0) else pgo(1))"

[[shape]]
like = "fill"
d = "= join('M 0 0 L 0 ', if pon != $1 then zz(if pon == $1 then 1 else 0) else pgo(0))"
color = "= shade(ptone)"

EOF
}
slot() { cat <<EOF
[[shape]]
like = "line"
d = "= fgo_d(1, $1)"

[[shape]]
like = "fill"
d = "= fgo_d(0, $1)"
color = "= shade(fgo_c(0, $1))"

EOF
}
fnail() { cat <<EOF
[[shape]]
like = "nail"
d = "= fgo_n(1, $1)"

EOF
}
held() { cat <<EOF
[[shape]]
like = "h"
d = "= join('M 0 0 L 0 ', if hon != $1 then zz(if hon == $1 then 1 else 0) else staffd(vEX(vT, vP), vEY(vT, vP), vEZ(vT, vP)))"
color = "\$wood"

EOF
}
arm 0
thumb 0
palm 0
cat <<'EOF'
[[shape]]
like = "fill"
d = "= join('M 0 0 L 0 ', if pon != 0 then zz(if pon == 0 then 1 else 0) else pgo(2))"
color = "= shade(lit(vEY(vT, vP), sin(vP)))"

EOF
cat <<'EOF'
[[shape]]
like = "line"
stroke_width = "= 1.3 * $px"
cap = "round"
d = "= creases"

EOF
for s in {0..11}; do
  slot $s
  (( s == 2 )) && fnail 100
  (( s == 3 )) && held 0
  (( s == 5 )) && fnail 101
  (( s == 7 )) && held 1
  (( s == 8 )) && fnail 102
  (( s == 11 )) && { fnail 103; fnail 104 }
done
palm 1
thumb 1
arm 1
} > $out
grep -c '^\[\[shape\]\]' $out

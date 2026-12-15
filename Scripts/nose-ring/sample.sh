#!/bin/zsh
# sample.sh [set]…: B3a's lower cartilage read from its own formulas, never from a cut, for the nostril's ring
# (`notes/skin/nose-ring-readings.md`). The strip's middle sheet `lcE(1, a, k)` (a along the strip, k across it, -1
# its upper edge and 1 its lower) is traced on a copy of `reels/props/skull.toml` in micrometers, at 17 places
# across, on the sets named: `fine` (241 stations even in a, the one `faces.swift` reads and the default), `low` (the
# 20 rings of `nose-lower-r` with the ring off, a = 0.52 i / 19) and `leg` (the 32 rings of `nose-outer-leg-r`,
# a = 0.47 + 0.53 j / 31). Always the rim's own frame and the measures the setting is stated by. Each trace is
# written to `.build/nose-ring/tr/<id>.txt`; it draws with the `liven` that `./check-tests` builds.
root=${0:A:h:h:h}; work=$root/.build/nose-ring
L=$root/.build/incremental/debug/liven
[[ -x $L ]] || { echo "sample.sh: no $L; run ./check-looks or ./check-tests first" >&2; exit 1 }
sets=(${@:-fine})
mkdir -p $work/props $work/tr
cp $root/reels/props/*.toml $work/props/
print "size = [400, 300]\nfps = 2\nend = 1\n[style]\nname = \"neomod\"\n[camera]\nkind = \"orthographic\"\n[[shape]]\ncast-member = \"skull\"\nid = \"x\"\nat = [200, 150]\nsize = 100\nwith = { nose_frame = 1 }" > $work/probe.liven
pts() { local s=""; for ((i = 0; i < $1; i++)); do s+="[$i, 0], "; done; print -n "[${s%, }]"; }
shape() { # id count formula-of-q giving [a, b]
  printf '\n[[shape]]\nid = "%s"\nkind = "path"\nthrough = %s\nbox = [10, 10]\nat = [0, 0]\nsize = [10, 10]\nfill = false\nstroke = "#000000"\nopacity = 0\nframe.through = "= list(q, %s, %s)"\n' "$1" "$(pts $2)" "$2" "$3" >> $work/props/skull.toml
}
typeset -A cnt afn
cnt=(fine 241 low 20 leg 32); afn=(fine "q / 240" low "0.52 * q / 19" leg "0.47 + 0.53 * q / 31")
ids=()
for set in $sets; do
  [[ -n $cnt[$set] ]] || { echo "sample.sh: no set `$set`; the sets are fine, low and leg" >&2; exit 2 }
  for kk in {0..16}; do
    kv="($kk - 8) / 8"; p="lcE(1, $afn[$set], $kv)"
    shape "s-$set-$kk-a" $cnt[$set] "[1000 * x($p) / psmm, 1000 * y($p) / psmm]"
    shape "s-$set-$kk-b" $cnt[$set] "[1000 * z($p) / psmm, 1000 * lcth($afn[$set]) / psmm]"
    ids+=("s-$set-$kk-a" "s-$set-$kk-b")
  done
done
# the frame: points and directions, each as two shapes of one point
n=0; names=(NC ND NF AK D1 F0 LCD LCL LCF LCJ)
for f in "nzNc(1) / psmm" "nzNd(1)" "nzNf(1)" "nzAk / psmm" "nzd1" "nzF0" "lcD(1) / psmm" "lcL(1) / psmm" "lcF(1) / psmm" "lcJ(1) / psmm"; do
  n=$((n + 1)); shape "f-$names[n]-a" 2 "[1000 * x($f), 1000 * y($f)]"; shape "f-$names[n]-b" 2 "[1000 * z($f), 0]"; ids+=("f-$names[n]-a" "f-$names[n]-b")
done
shape "f-NUM-a" 2 "[1000 * nzNl / psmm, 1000 * 0.5 * nzn / psmm]"; shape "f-NUM-b" 2 "[1000 * lgap / psmm, 1000 * lxj / psmm]"; ids+=(f-NUM-a f-NUM-b)
run=0
for id in $ids; do
  $L trace $work/probe.liven x/$id --key through --every 10 --props $work/props > $work/tr/$id.txt 2>&1 &
  run=$((run + 1)); (( run % 10 == 0 )) && wait
done
wait
fail=0
for id in $ids; do grep -q '^0.00  through' $work/tr/$id.txt || { echo "FAILED $id: $(tail -1 $work/tr/$id.txt | cut -c1-300)"; fail=1 }; done
echo "traced $#ids, failed $fail"
exit $fail

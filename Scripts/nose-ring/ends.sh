#!/bin/zsh
# ends.sh: the outer leg's end, `lcE(1, a, k)` over a 0.96 to 1 at 161 stations and 17 places across, traced as
# `sample.sh` traces, into `.build/nose-ring/tr/e-<k>-a.txt` and `e-<k>-b.txt`. The strip's width rises from its end
# like a square root, so a check of the ring's middle sheet against `lcE` reads this trace over the strip's last
# 0.04, where `sample.sh`'s even stations miss it by up to 0.13 mm. `setting.sh` does not need it.
root=${0:A:h:h:h}; work=$root/.build/nose-ring
L=$root/.build/incremental/debug/liven
[[ -x $L ]] || { echo "ends.sh: no $L; run ./check-looks or ./check-tests first" >&2; exit 1 }
mkdir -p $work/ends $work/tr
cp $root/reels/props/*.toml $work/ends/
print "size = [400, 300]\nfps = 2\nend = 1\n[style]\nname = \"neomod\"\n[camera]\nkind = \"orthographic\"\n[[shape]]\ncast-member = \"skull\"\nid = \"x\"\nat = [200, 150]\nsize = 100\nwith = { nose_frame = 1 }" > $work/probe.liven
pts() { local s=""; for ((i = 0; i < $1; i++)); do s+="[$i, 0], "; done; print -n "[${s%, }]"; }
shape() {
  printf '\n[[shape]]\nid = "%s"\nkind = "path"\nthrough = %s\nbox = [10, 10]\nat = [0, 0]\nsize = [10, 10]\nfill = false\nstroke = "#000000"\nopacity = 0\nframe.through = "= list(q, %s, %s)"\n' "$1" "$(pts $2)" "$2" "$3" >> $work/ends/skull.toml
}
ids=()
for kk in {0..16}; do
  a="(0.96 + 0.04 * q / 160)"; p="lcE(1, $a, ($kk - 8) / 8)"
  shape "e-$kk-a" 161 "[1000 * x($p) / psmm, 1000 * y($p) / psmm]"
  shape "e-$kk-b" 161 "[1000 * z($p) / psmm, 1000 * lcth($a) / psmm]"
  ids+=("e-$kk-a" "e-$kk-b")
done
run=0
for id in $ids; do
  $L trace $work/probe.liven x/$id --key through --every 10 --props $work/ends > $work/tr/$id.txt 2>&1 &
  run=$((run + 1)); (( run % 10 == 0 )) && wait
done
wait
fail=0
for id in $ids; do grep -q '^0.00  through' $work/tr/$id.txt || { echo "FAILED $id: $(tail -1 $work/tr/$id.txt | cut -c1-300)"; fail=1 }; done
echo "traced $#ids, failed $fail"
exit $fail

#!/bin/zsh
# setting.sh [check]: the person's nostril ring setting, written into `reels/props/skull.toml` from B3a's formula
# sheet and never typed (`notes/skin/nose-ring-readings.md`). It traces the sheet (`sample.sh`), builds `faces.swift`
# into `.build/nose-ring/`, writes the plate's two faces at sigma 0.25, grown, and puts them between the member's
# `# RING SETTING:` and `# RING SETTING ENDS.` lines, replacing what stands there and touching nothing else. With
# `check` it prints what the setting would measure and writes nothing. Run it after any change to `lcE`.
set -e
here=${0:A:h}; root=${here:h:h}; work=$root/.build/nose-ring; m=$root/reels/props/skull.toml
mkdir -p $work
$here/sample.sh fine
if [[ ! -x $work/faces || $here/faces.swift -nt $work/faces ]]; then
  swiftc -O $here/faces.swift -o $work/faces
fi
mode=write; [[ ${1:-} == check ]] && mode=check
$work/faces $work $mode 0.25 grow
[[ $mode == write ]] || exit 0
b=$(grep -n "^# RING SETTING: " $m | cut -d: -f1); e=$(grep -n "^# RING SETTING ENDS" $m | cut -d: -f1)
[[ -n $b && -n $e && $e -gt $b ]] || { echo "setting.sh: the member has no RING SETTING lines to write between" >&2; exit 1 }
{ head -n $b $m; cat $work/ring.bingo; tail -n +$e $m } > $work/skull.toml
mv $work/skull.toml $m
echo "put the setting into reels/props/skull.toml, between lines $b and $((b + $(wc -l < $work/ring.bingo) + 1))"

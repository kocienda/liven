#!/bin/bash
# Bingo's bench: a base commit's `liven` against this checkout's, run on this Mac in one sitting, a row a workload.
#
#   Scripts/bench-bingo.sh [<base>] [--rounds <n>] [--micro]
#
# <base> is a commit, by default the merge-base of HEAD with main. The base's tree is written out under
# .build/bench/<sha>/src with `git archive` (no worktree is registered), this checkout's
# Sources/LivenKit/BingoBench.swift copied into it and the one line that runs it put into its main.swift where it
# lacks one, so base and head run the very same workloads; it is built as ./build builds, optimized file by file, into
# .build/bench/<sha>/build. The head is this working tree, built into .build/optimized as ./build and ./check-tests
# build it (Scripts/build-config.sh).
#
# The rows are `liven bingo --bench`'s workloads in processor ns an operation, which on their one thread is their wall
# time too, and unless --micro the cold load of each example and of the target movie by `liven timing --load` and the
# whole of `liven check` on the target movie, in wall ms. Wall time is what a load is gated on, since a load that splits
# across the cores may spend more processor time to take less of the clock, and that is a gain; each load's processor
# ms is printed beside it, with its ratio, and gates nothing. Each round runs base, head, base again and head again; a
# row's reading is the least it read on each side. The noise is what the base read against itself: for each row the
# gap between its two series, held to at least the gap nine rows in ten of its unit (ns or ms) stay within. A row whose
# head reads past its base by more than its noise is marked SLOWER, and the script then exits 1. A workload or a load
# the base cannot run is skipped and says so.
#
# Every load is run with LIVEN_DISK_CACHE=off, so no run is warmed by another's disk cache. Run it alone: anything else
# on the Mac widens the noise.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

BASE=""
ROUNDS=3
MICRO=0
while [ $# -gt 0 ]; do
  case "$1" in
    --rounds) ROUNDS="${2:?--rounds takes a count}"; shift 2 ;;
    --micro) MICRO=1; shift ;;
    -h|--help) sed -n '2,24p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    -*) echo "bench-bingo: unknown option $1" >&2; exit 2 ;;
    *) [ -z "$BASE" ] || { echo "bench-bingo: one base only" >&2; exit 2; }; BASE="$1"; shift ;;
  esac
done
[ -n "$BASE" ] || BASE="$(git merge-base HEAD main)"
SHA="$(git rev-parse --verify "$BASE^{commit}")" || { echo "bench-bingo: $BASE is no commit" >&2; exit 2; }
SHORT="${SHA:0:9}"

export LIVEN_DISK_CACHE=off
REPORT=0
command -v tugtool >/dev/null 2>&1 && REPORT=1
unit() { if [ "$REPORT" = 1 ]; then tugtool report unit "$@" >/dev/null 2>&1 || true; fi; }

ROUND_NAMES=()
for r in $(seq 1 "$ROUNDS"); do ROUND_NAMES+=("round $r"); done
unit plan bench --unit step --of "build base" "build head" "${ROUND_NAMES[@]}"

read -ra FLAGS <<< "$(Scripts/build-config.sh optimized options) --product liven"
HEAD_SCRATCH="$(Scripts/build-config.sh optimized scratch)"

# The base: its tree written out once, the bench put in, built.
unit start bench "build base"
BENCH="$ROOT/.build/bench/$SHA"
SRC="$BENCH/src"
if [ ! -f "$BENCH/.written" ]; then
  rm -rf "$SRC"
  mkdir -p "$SRC"
  git archive "$SHA" | tar -x -C "$SRC"
  touch "$BENCH/.written"
fi
cmp -s Sources/LivenKit/BingoBench.swift "$SRC/Sources/LivenKit/BingoBench.swift" || cp Sources/LivenKit/BingoBench.swift "$SRC/Sources/LivenKit/BingoBench.swift"
MAIN="$SRC/Sources/liven/main.swift"
if ! grep -q 'BingoBench.command' "$MAIN"; then
  ANCHOR='if command == "bingo" \&\& args.isEmpty {'
  grep -q "^$ANCHOR" "$MAIN" || { echo "bench-bingo: the base's main.swift has no line to put the bench before" >&2; exit 2; }
  sed -i '' "s/^$ANCHOR/if command == \"bingo\", args.first == \"--bench\" { exit(BingoBench.command(Array(args.dropFirst()))) }\\
&/" "$MAIN"
fi
if ! (cd "$SRC" && swift build "${FLAGS[@]}" --scratch-path "$BENCH/build" >"$BENCH/build.log" 2>&1); then
  tail -20 "$BENCH/build.log" >&2
  echo "bench-bingo: the base did not build; its log is $BENCH/build.log" >&2
  unit done bench "build base" fail
  unit finish bench
  exit 2
fi
BASE_LIVEN="$(cd "$SRC" && swift build "${FLAGS[@]}" --scratch-path "$BENCH/build" --show-bin-path)/liven"
unit done bench "build base" pass

# The head: this working tree.
unit start bench "build head"
if ! swift build "${FLAGS[@]}" --scratch-path "$HEAD_SCRATCH" >"$ROOT/.build/bench/head-build.log" 2>&1; then
  tail -20 "$ROOT/.build/bench/head-build.log" >&2
  echo "bench-bingo: the head did not build" >&2
  unit done bench "build head" fail
  unit finish bench
  exit 2
fi
HEAD_LIVEN="$ROOT/$(Scripts/build-config.sh optimized link)/liven"
unit done bench "build head" pass

TARGET=spikes/target-frames/individual.liven
MOVIES=()
if [ "$MICRO" = 0 ]; then
  for m in Examples/*.liven Examples/*.toml; do
    case "$m" in */Untitled.liven) continue ;; esac
    MOVIES+=("$m")
  done
  [ -f "$TARGET" ] && MOVIES+=("$TARGET")
fi

# One side's readings, appended to its file as `<row>\t<value>` or `<row>\tskip\t<why>`.
OUT="$ROOT/.build/bench/run"
rm -rf "$OUT"
mkdir -p "$OUT"
read_side() {
  local liven="$1" file="$2"
  "$liven" bingo --bench | awk '{ print "ns\t" $0 }' >>"$file" || true
  for m in ${MOVIES[@]+"${MOVIES[@]}"}; do
    local line
    if line="$("$liven" timing "$m" --load --at 0 2>&1 | grep -m1 '^load cold ')"; then
      printf 'ms\tload %s\t%s\t%s\n' "$m" "$(echo "$line" | sed -E 's/^load cold ([0-9]+) ms wall.*/\1/')" \
        "$(echo "$line" | sed -E 's/.* ([0-9]+) ms processor.*/\1/')" >>"$file"
    else
      printf 'ms\tload %s\tskip\tno cold load read\n' "$m" >>"$file"
    fi
  done
  if [ "$MICRO" = 0 ] && [ -f "$TARGET" ]; then
    local t
    TIMEFORMAT='%R %U %S'
    if t="$( { time "$liven" check "$TARGET" >/dev/null 2>&1; } 2>&1 )"; then
      printf 'ms\tcheck %s\t%s\n' "$TARGET" "$(echo "$t" | awk '{ printf "%d\t%d", $1 * 1000, ($2 + $3) * 1000 }')" >>"$file"
    else
      printf 'ms\tcheck %s\tskip\tcheck failed\n' "$TARGET" >>"$file"
    fi
  fi
}

for r in $(seq 1 "$ROUNDS"); do
  unit start bench "round $r"
  read_side "$BASE_LIVEN" "$OUT/base-a"
  read_side "$HEAD_LIVEN" "$OUT/head-a"
  read_side "$BASE_LIVEN" "$OUT/base-b"
  read_side "$HEAD_LIVEN" "$OUT/head-b"
  unit done bench "round $r" pass
done
unit finish bench

# The table: each row's least on each side, the base's two series against each other, and the head against the base.
# A load's processor ms, its fourth field, is read the same way and printed after the mark, gating nothing.
awk -F'\t' -v base="$SHORT" -v head="$(git rev-parse --short=9 HEAD)$( [ -n "$(git status --porcelain -- Sources)" ] && echo '+' )" '
  function least(arr, key, v) { if (!(key in arr) || v < arr[key]) arr[key] = v }
  FNR == 1 { side = FILENAME; sub(/.*\//, "", side) }
  {
    key = $2; unit[key] = $1
    if (!(key in seen)) { seen[key] = 1; order[++n] = key }
    if ($3 == "skip") { skip[side, key] = $4; next }
    if (side == "base-a") least(ba, key, $3 + 0)
    if (side == "base-b") least(bb, key, $3 + 0)
    if (side ~ /^head/) least(hd, key, $3 + 0)
    if (NF >= 4) {
      if (side == "base-a") least(pa, key, $4 + 0)
      if (side == "base-b") least(pb, key, $4 + 0)
      if (side ~ /^head/) least(ph, key, $4 + 0)
    }
  }
  END {
    for (i = 1; i <= n; i++) {
      k = order[i]
      if ((k in ba) && (k in bb) && ba[k] > 0 && bb[k] > 0) {
        g = ba[k] > bb[k] ? ba[k] / bb[k] - 1 : bb[k] / ba[k] - 1
        u = unit[k]; gap[k] = g; gaps[u, ++m[u]] = g
      }
    }
    # For each unit, the gap nine rows in ten stay within: the floor under every row'"'"'s own, so a row whose base read
    # itself closely by luck is not held to less than the Mac reads, and one wild row sets no floor for the rest.
    for (u in m) {
      c = m[u]
      for (i = 2; i <= c; i++) { v = gaps[u, i]; for (j = i - 1; j >= 1 && gaps[u, j] > v; j--) gaps[u, j + 1] = gaps[u, j]; gaps[u, j + 1] = v }
      p = int(0.9 * c + 0.999); if (p < 1) p = 1
      floor[u] = gaps[u, p]
    }
    printf "%-44s %12s %12s %9s %9s %7s   %s\n", "row (" base " against " head ")", "base", "head", "head/base", "base/base", "mark", "processor: base, head, head/base, base/base (ungated)"
    slower = 0
    for (i = 1; i <= n; i++) {
      k = order[i]
      if (!(k in ba) || !(k in hd)) {
        why = ("base-a", k) in skip ? "base: " skip["base-a", k] : ("head-a", k) in skip ? "head: " skip["head-a", k] : "not read"
        printf "%-44s skip  %s\n", k, substr(why, 1, 90)
        continue
      }
      b = (!(k in bb) || ba[k] < bb[k]) ? ba[k] : bb[k]
      ratio = hd[k] / b
      f = (unit[k] in floor) ? floor[unit[k]] : 0
      noise = gap[k] > f ? gap[k] : f
      flag = (ratio > 1 + noise) ? "  SLOWER" : ""
      if (flag != "") slower++
      cpu = ""
      if ((k in pa) && (k in pb) && (k in ph) && pa[k] > 0 && pb[k] > 0) {
        pbase = pa[k] < pb[k] ? pa[k] : pb[k]
        pgap = pa[k] > pb[k] ? pa[k] / pb[k] : pb[k] / pa[k]
        cpu = sprintf("   %7d ms %7d ms %7.3f %7.3f", pbase, ph[k], ph[k] / pbase, pgap)
      }
      printf "%-44s %9.1f %-2s %9.1f %-2s %9.3f %9.3f %7.3f%s%s\n", k, b, unit[k], hd[k], unit[k], ratio, 1 + gap[k], 1 + noise, cpu, flag
    }
    printf "\nloads and check gate on wall ms; mark: each row'"'"'s gap between the base and itself, at least the gap nine rows in ten of its unit stay within"
    for (u in floor) printf ", %.1f%% for %s", floor[u] * 100, u
    printf "; %d row%s past it\n", slower, (slower == 1 ? "" : "s")
    exit (slower > 0 ? 1 : 0)
  }
' "$OUT/base-a" "$OUT/base-b" "$OUT/head-a" "$OUT/head-b"

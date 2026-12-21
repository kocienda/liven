#!/bin/bash
# Bingo across the cores: how much a movie's load, and the sweep of its `frame` formulas above all, gains from many
# workers against one, and how much processor time the many spend doing it, a row a movie.
#
#   Scripts/bench-cores.sh [--runs <n>] [--workers <n>] [--phases <movie>] [<movie>…]
#
# It builds this checkout's `liven` as ./check-looks builds it, optimized in .build/optimized (Scripts/build-config.sh),
# and for each movie runs `liven timing <movie> --load` with `--workers 1` and with `--workers <n>` (12 unless given),
# <runs> times each (5 unless given), every run with LIVEN_DISK_CACHE=off so none is warmed by another's disk cache.
# Of each run it reads the first cold load: its wall time and each phase's wall and processor time. Each number in the
# tables is the median of its runs, taken on its own.
#
# The columns: the cold load's wall time at 1 and at <n> workers, the sweep's wall / processor time at each, the
# speedup, sweep wall at 1 over sweep wall at <n>, the inflation, sweep processor at <n> over sweep processor at 1,
# and the busy cores, sweep processor at <n> over sweep wall at <n>, how many cores the sweep kept working on average.
# A speedup near the worker count is the sweep split well; one near 1 is a sweep on one thread, and below 1 is a sweep
# the split slowed. An inflation near 1 is work that costs what it cost on one thread; well above 1 is threads paying
# for one another. The table is markdown, so it is pasted as it stands into spikes/load-memory/README.md.
#
# A second table takes the movie --phases names, the target movie unless given (and only where it is among the movies
# run), phase by phase: its wall clock on one worker and on <n>, its processor time on <n>, all cores added up, and
# the cores it kept busy on <n>, processor over wall clock. A phase that keeps few cores busy is a phase with one
# thread working while the rest wait.
#
# The movies, unless named, are the fixed eight of the brief that asked for this bench: the cases where the sweep was
# held back, the two simulated reels that should not move, the smallest movie with `ago` and the target movie. A movie
# that does not load is a row that says so. It reports a unit a movie through `tugtool report unit`. Run it alone:
# anything else on the Mac moves the wall times.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

RUNS=5
MANY=12
TARGET=spikes/target-frames/individual.liven
PHASED="$TARGET"
MOVIES=()
while [ $# -gt 0 ]; do
  case "$1" in
    --runs) RUNS="${2:?--runs takes a count}"; shift 2 ;;
    --workers) MANY="${2:?--workers takes a count}"; shift 2 ;;
    --phases) PHASED="${2:?--phases takes a movie}"; shift 2 ;;
    -h|--help) sed -n '2,27p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    -*) echo "bench-cores: unknown option $1" >&2; exit 2 ;;
    *) MOVIES+=("$1"); shift ;;
  esac
done
if [ "${#MOVIES[@]}" -eq 0 ]; then
  MOVIES=(
    reels/ground.liven
    reels/jaunt-moves.liven
    reels/jaunt-behaviors.liven
    reels/naturalistic.liven
    reels/motion.liven
    reels/materials.liven
    Examples/beads.liven
    "$TARGET"
  )
fi

export LIVEN_DISK_CACHE=off
REPORT=0
command -v tugtool >/dev/null 2>&1 && REPORT=1
unit() { if [ "$REPORT" = 1 ]; then tugtool report unit "$@" >/dev/null 2>&1 || true; fi; }

unit plan bench-cores --unit movie --of build "${MOVIES[@]}"

unit start bench-cores build
read -ra FLAGS <<< "$(Scripts/build-config.sh optimized args) --product liven"
mkdir -p .build/bench
if ! swift build "${FLAGS[@]}" >.build/bench/cores-build.log 2>&1; then
  tail -20 .build/bench/cores-build.log >&2
  echo "bench-cores: liven did not build; its log is .build/bench/cores-build.log" >&2
  unit done bench-cores build fail
  unit finish bench-cores
  exit 2
fi
LIVEN="$(Scripts/build-config.sh optimized link)/liven"
unit done bench-cores build pass

# The phases a load marks, in the order one run prints them.
PHASES=(expand build sweep rest)

# One run: `<load wall>` and then each phase's `<wall> <processor>`, in ms, of the first cold load, or nothing when it
# did not load. A phase the load did not mark reads 0 0.
one_run() {
  "$LIVEN" timing "$1" --load --workers "$2" 2>/dev/null | awk '
    /^load cold / && !done { wall = $3; getline; gsub(/,/, "")
                             for (i = 1; i <= NF; i++) if ($(i + 2) == "wall") { w[$i] = $(i + 1); p[$i] = $(i + 3) }
                             printf "%s", wall
                             split("expand build sweep rest", names, " ")
                             for (k = 1; k <= 4; k++) printf " %s %s", w[names[k]] + 0, p[names[k]] + 0
                             print ""; done = 1 }'
}

median() { sort -n | awk '{ v[NR] = $1 } END { if (NR == 0) exit; print (NR % 2) ? v[(NR + 1) / 2] : (v[NR / 2] + v[NR / 2 + 1]) / 2 }'; }

ROWS=()
PHASE_ROWS=()
failed=0
for m in "${MOVIES[@]}"; do
  unit start bench-cores "$m"
  ok=1
  declare -a col=()
  for w in 1 "$MANY"; do
    out=""
    for r in $(seq 1 "$RUNS"); do
      line="$(one_run "$m" "$w" || true)"
      [ -n "$line" ] || { ok=0; break; }
      out+="$line"$'\n'
    done
    [ "$ok" = 1 ] || break
    for f in $(seq 1 $((1 + 2 * ${#PHASES[@]}))); do col+=("$(printf '%s' "$out" | awk -v f="$f" 'NF { print $f }' | median)"); done
  done
  if [ "$ok" = 0 ]; then
    ROWS+=("| \`$m\` | did not load | | | | | | |")
    unit done bench-cores "$m" fail --title "did not load"
    failed=1
  else
    # col: at 1 worker, then at <n>, each the load's wall and then each phase's wall and processor, PHASES' order.
    S=$((1 + 2 * 2)) N=$((1 + 2 * ${#PHASES[@]}))
    ROWS+=("$(awk -v m="$m" -v l1="${col[0]}" -v w1="${col[S]}" -v p1="${col[S + 1]}" -v ln="${col[N]}" -v wn="${col[N + S]}" -v pn="${col[N + S + 1]}" '
      function n(x,   s) { s = sprintf("%d", x + 0.5); while (s ~ /[0-9][0-9][0-9][0-9]/) sub(/[0-9][0-9][0-9]($|,)/, ",&", s); return s }
      BEGIN { printf "| `%s` | %s | %s | %s / %s | %s / %s | %.2f× | %.2f× | %.1f |", m, n(l1), n(ln), n(w1), n(p1), n(wn), n(pn),
              (wn > 0 ? w1 / wn : 0), (p1 > 0 ? pn / p1 : 0), (wn > 0 ? pn / wn : 0) }')")
    if [ "$m" = "$PHASED" ]; then
      for k in "${!PHASES[@]}"; do
        PHASE_ROWS+=("$(awk -v ph="${PHASES[k]}" -v w1="${col[1 + 2 * k]}" -v wn="${col[N + 1 + 2 * k]}" -v pn="${col[N + 2 + 2 * k]}" '
          function n(x,   s) { s = sprintf("%d", x + 0.5); while (s ~ /[0-9][0-9][0-9][0-9]/) sub(/[0-9][0-9][0-9]($|,)/, ",&", s); return s }
          BEGIN { printf "| %s | %s | %s | %s | %.1f |", ph, n(w1), n(wn), n(pn), (wn > 0 ? pn / wn : 0) }')")
      done
    fi
    unit done bench-cores "$m" pass
  fi
  unset col
done
unit finish bench-cores

echo "| Movie | load, 1 | load, $MANY | sweep, 1 | sweep, $MANY | speedup | inflation | busy cores |"
echo "|---|---|---|---|---|---|---|---|"
printf '%s\n' "${ROWS[@]}"
echo
echo "ms, the median of $RUNS runs; load is the cold load's wall time, sweep its sweep phase's wall / processor time;" \
  "speedup is sweep wall at 1 over at $MANY, inflation sweep processor at $MANY over at 1, busy cores sweep processor over wall at $MANY." \
  "$(git rev-parse --short=8 HEAD)$( [ -n "$(git status --porcelain -- Sources)" ] && echo '+' ), $(sysctl -n hw.model) with $(sysctl -n hw.perflevel0.physicalcpu 2>/dev/null || echo '?') performance cores."
if [ "${#PHASE_ROWS[@]}" -gt 0 ]; then
  echo
  echo "\`$PHASED\` by phase, the first cold load:"
  echo
  echo "| Phase | Wall (clock), 1 worker | Wall (clock), $MANY workers | Processor (all cores), $MANY workers | Cores busy, $MANY workers |"
  echo "|---|---|---|---|---|"
  printf '%s\n' "${PHASE_ROWS[@]}"
  echo
  echo "ms, the median of $RUNS runs; cores busy is processor over wall clock at $MANY workers."
fi
exit "$failed"

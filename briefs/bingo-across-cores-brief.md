<!-- tug-brief: 19cbecd9 -->
# Bingo across the cores

**Purpose:** A movie's `frame` formulas are swept across the Mac's cores when it is read, and on several movies twelve workers buy little, nothing, or less than one. Find what holds the sweep back, remove it, and measure each removal so its benefit is reported as a number.

---

## Purpose {#purpose}

The user asked whether Bingo, being a top-to-bottom description of work with no indeterminate branching, could be divided and given more cores. Readings answered that most of it already is, and that what is left is not undivided work: two rules put a whole sweep on one thread, and in two places twelve threads spend their time on the same reference counts. The user then asked for the low-hanging fruit to be gathered, and for benchmarking to be built in, so the before and after of each change is reported.

---

## Evidence {#evidence}

Every reading below was taken on 2026-12-20 on `e040df49`, with `.build/incremental/debug/liven` (the debug configuration with `-O`), `LIVEN_DISK_CACHE=off`, by `liven timing <movie> --load --workers 1|12` and by `sample` over `liven check`. Each is one run, on a Mac that was not quiet; the scratch readings and probe patches are in the ignored `scratch/bingo-cores/`.

**[F01] The sweep's gain from twelve workers runs from 4× to less than 1×** — sweep phase, wall / processor ms. **(verified, one run each)**

| Movie | 1 worker | 12 workers |
|---|---|---|
| `reels/ground.liven` | 5,007 / 4,999 | 1,188 / 12,742 |
| `reels/jaunt-moves.liven` | 6,484 / 6,470 | 2,914 / 7,530 |
| `reels/jaunt-behaviors.liven` | one thread | 3,739 / 3,719 |
| `reels/naturalistic.liven` | 396 / 395 | 714 / 8,287 |
| `reels/motion.liven` | one thread | 518 / 517 |

**[F02] One `ago` or `at_time` anywhere puts the whole movie's sweep on one thread** — `Scene.sweepFrames` (`Sources/LivenKit/Simulation.swift`, at `let split =`) splits only where `simulation == nil && !hasMoments`. The built-in `follow` behavior's formula is `ago($lag, at($of)) + $offset` (`BuiltInBehaviors.swift`), so a movie that uses it once is swept serially. The sample of `jaunt-behaviors` shows the sweep on one thread under `Scene.bake`, the workers idle. **(verified)**

**[F03] Splitting under moments halves that load and changes no frame tried** — a probe patch dropped both conditions and wrapped each chunk, and each part of the first frame, in `MomentMemo.during(hasMoments)` (`scratch/bingo-cores/split-moments.diff`). `jaunt-behaviors` cold load: 3,201 ms to 1,500 ms wall, sweep 3,106 / 3,101 to 1,395 / 5,165. Stills of `jaunt-behaviors` at 5, 16, 21, 26 and 45 s, of `motion` and `materials` at 3 s and of `Examples/beads.liven` at 2 s were byte for byte the base's. **(verified by `cmp`; eight frames, not the suite)**

**[F04] Dropping the simulation condition alone buys nothing** — with only `simulation == nil` removed (`scratch/bingo-cores/split-sim.diff`), `jaunt-behaviors` stayed on one thread (it has moments), `motion` stayed 507 / 506 since its time is the bake's own steps, and `materials` split, 260 / 627, with no wall gain. **(verified)**

**[F05] The flat program's loop retains shared objects** — `naturalistic`'s sweep is slower on twelve workers than on one, at twenty times the processor time. Of about 4,500 busy samples of its load, 2,727 are `swift_retain` and `swift_release` whose caller is `Bingo.Compiled.Row.exec` (`BingoCompiled.swift`). Which read in `exec` retains is inferred, not located: `Routine` is a final class holding `code`, `constants`, `callees` and other arrays that every thread shares. **(the samples verified; the site inferred)**

**[F06] The tree's path copies `Bingo.Kept` and `Bingo.Scope` for each evaluation** — `ground` does the same 1.98 million calls for 5.0 s of processor time on one worker and 12.8 s on twelve. Its retains and releases are called from `initializeWithCopy` and `destroy` for `Bingo.Kept` (1,497 samples) and for `Bingo.Scope` (589), and from closure destructors (about 740) under `Scene.runChain`. `Bingo.Kept` is a struct of a `String`, an `Expression`, a `Scope`, a dictionary and more, so one copy is many retains. **(the samples verified; that removing the copies removes the inflation is inferred)**

**[F07] `liven check` reads the thread's processor time round every formula** — 383 of `ground`'s samples are `__thread_selfusage` under `clock_gettime_nsec_np`, the reading `BingoProfile` takes for its slow-formula note. **(verified by sample; a few percent of busy samples)**

**[F08] Grid sampling is no cost in today's movies** — `Bingo.Compiled.sample` walks a mesh's grid on one thread, but `naturalistic` works 19,706 calls in 1 ms. The 7.5 s read on 2026-12-17 was the skull's, removed on 2026-12-18. **(verified)**

**[F09] Not read** — 54 of the surveyed spike and notebook movies did not load and were skipped. The one-worker readings of `spikes/target-frames/individual.liven` and `jaunt-behaviors` were taken while the Mac was busy and are not used.

---

## Decisions {#decisions}

**[B01] The benchmark is built first, and is the arc's first step.** A script, `Scripts/bench-cores.sh`, with a `just bench-cores` recipe: it builds this checkout's `liven` as `./check-looks` does, and for each movie of [B02] runs `liven timing <movie> --load --workers <n>` at 1 and at 12 workers, five runs each with the disk cache off, and prints one row a movie: the cold load's wall time and the sweep's wall and processor time at each worker count (the median of the five), the speedup, wall at 1 over wall at 12, and the inflation, processor at 12 over processor at 1. It reports its rows through `tugtool report unit` and is declared in `.tugtool/config.toml`. It is Swift's `liven` driven by a shell script, as `Scripts/bench-bingo.sh` is; no Python. Before any engine change it is run on the untouched tree and its table kept as the baseline.

**[B02] The benchmark's movies are fixed: `reels/ground.liven`, `reels/jaunt-moves.liven`, `reels/jaunt-behaviors.liven`, `reels/naturalistic.liven`, `reels/motion.liven`, `reels/materials.liven`, `Examples/beads.liven` and `spikes/target-frames/individual.liven`.** The first four are the cases of [F01]; `motion` and `materials` are simulated and should not move, which is the check that nothing was traded away; `beads` is the smallest movie with `ago`; `individual` is the target movie the other load readings use.

**[B03] The table is read again after each step, and every reading is written into `spikes/load-memory/README.md` under a new section, "Bingo across the cores".** The section holds the baseline, one table a step with what that step changed, and a last table of before against after for every movie. That section is what the arc's report to the user is read from: for each step, the movies it moved, by how much in wall time and in inflation, and the movies it left alone. A step that moves nothing is reported as moving nothing, with its numbers.

**[B04] The sweep splits across the cores under moments and under a simulation, each chunk with a `MomentMemo` of its own.** [F03] shows the gain and no changed frame. A chunk that looks back past its own first frame works those moments out itself; the values are the same because a formula at a moment is a pure function of the movie. A `LoadSplitTests` case holds one worker and many to the same movie over a movie with `ago` and over a simulated one. The comment above `let split =` that gives the two conditions their reasons is rewritten to say what is true after the change.

**[B05] `Row.exec` borrows what it reads for the length of a call.** The retaining site of [F05] is found first, by sample or by a counter, then removed by holding the routine's storage once a call rather than once an instruction. The measure of done is `naturalistic`'s inflation in the benchmark, and `BingoCompiledTests`, `BingoBareTests` and `BingoTablesTests` green.

**[B06] `Bingo.Kept` and `Bingo.Scope` are passed along `applyFrame`, `runChain` and `Kept.evaluate` without being copied, and `runChain` makes no closure a call.** The measure of done is `ground`'s inflation in the benchmark.

**[B07] `BingoProfile` reads the thread's clock once round a thing's chain of formulas where no profile is asked for, and round each formula only under `--bingo-calls`.** The slow-formula note of `liven check` then names the thing and its key rather than timing each formula; where that loses the note's place and text, the per-formula read stays and this step is reported as not taken.

**[B08] A processor-time test guards the gain.** A new test bounds, with `cpuSeconds`, the processor time of a sweep on many workers against the same sweep on one, over a small fixture that reads the flat program and one that runs on the tree. Processor time is what inflated in [F05] and [F06], and it is what the tests' rule allows a bound on. The bound is set several times over what the fixed engine reads, as the rule asks.

**[B09] `just bench-bingo` gates the arc.** Steps [B05], [B06] and [B07] touch `Bingo*.swift`, so the rule of `CLAUDE.md` applies: run alone on a quiet Mac before the work lands, a row past its mark fixed or named in the README with its reading and cause. `./check-tests` and `./check-looks` run once, after the last edit.

---

## Open Questions {#open-questions}

- **Is the simulation's store safe and cheap to read from many threads?** `SimulationStore` keeps every step under a budget and re-steps from a checkpoint past it, under `storeLock`. [F03]'s frames were the same, but the reels tried may all sit under the budget. Settled by reading `SimulationStore` and by a simulated movie long enough to pass its budget in the `LoadSplitTests` case of [B04]. If it is not safe, the split keeps `simulation == nil` and drops only `!hasMoments`, which [F04] says costs nothing measured.
- **What does a chunk pay to look back?** A movie whose `ago` reaches far back makes each chunk rework moments before its start. `beads` in the benchmark will show it; if a chunk's rework outweighs the split on some movie, the chunks overlap by the longest lag or the split takes a floor.
- **The bound of [B08].** Its ratio is set from the benchmark's last table, not before.

---

## Non-goals {#non-goals}

- **Splitting a mesh's grid sampling across the cores.** Proposed before the readings and rejected by [F08]: it costs a millisecond today.
- **Splitting the bake.** Each step of a simulation reads the one before; `motion`'s 518 ms is that.
- **Splitting inside one formula.** A formula takes microseconds, the handoff to another thread about the same.
- **The `build` phase on one thread** (`individual` 1.8 s, `naturalistic` 0.8 s in cage maps). Real, not Bingo, and separate work.
- **Moving `vel`-reading formulas from the tree to the flat program.** `jaunt-behaviors` and `jaunt-moves` run their carriage formulas on the tree because they read the thing's motion. That is a speed-up of another kind than this arc's.
- **A wall-clock bound in a test.** The tests' rule refuses one; the benchmark reads wall time, the test bounds processor time.

---

## Exit {#exit}

**An arc.** Its steps, in order:

1. The benchmark of [B01] and [B02], and the baseline table written into the README ([B03]).
2. The sweep split under moments and a simulation ([B04]), with its `LoadSplitTests` case and the first open question settled; the table read again.
3. `Row.exec`'s retains found and removed ([B05]); the table read again.
4. `Bingo.Kept` and `Bingo.Scope` passed without copies ([B06]); the table read again.
5. `BingoProfile`'s clock ([B07]); the table read again.
6. The processor-time test ([B08]), its bound set from the last table.
7. `just bench-bingo`, `./check-tests`, `./check-looks`, and the README's last table of before against after, from which the report to the user is written, step by step.

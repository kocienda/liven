<!-- tug-brief: 40a16dac -->
# The target movie's load, every core fed

**Purpose:** The target movie loads in 3.3 s on twelve cores, and for about 70% of that time one thread works while the rest wait. The want is a load in which work flows to every core.

---

## Purpose {#purpose}

`briefs/bingo-bare-sweep-brief.md` promised this piece as "The target movie's load" and left it to its own readings ([F15] there: `individual`'s load is a different problem from the reels' sweep). The readings are now in, and they changed the question. The user, on being told that part of the twelve-worker sweep is serial (2026-12-21):

> Add this into (or along with) entry 3. Keeping cores waiting seems bad. I want work to flow to them, eh?

So this brief is one piece of work with one theme: wherever the load of a movie has one thread working and eleven waiting, the work is split so they do not wait. The target movie, `reels/people-castings.liven` with its cast member `individual`, is the measure; the sweep's serial tails are the same fault found in the reels and belong here with it.

The readings were taken on main at `60719ee2`, on a Mac with twelve performance cores, with the disk cache off, and the Mac was not quiet (load average 4 to 12), so each figure is good to about 5%. The samples and the throwaway probe behind them are in the ignored `scratch/bingo-columns/r2/` and are not durable; the numbers here are the record.

---

## Evidence {#evidence}

**[F01] Twelve workers buy 2.5x on the target movie's load.** `liven timing reels/people-castings.liven --load`, cold: about 8,100 to 8,400 ms of wall clock on one worker, 3,300 to 3,430 on twelve, for 12,800 to 13,300 ms of processor time. **(verified)**

**[F02] The build is the largest phase on twelve workers and nearly serial.** By phase, twelve workers against one:

| Phase | Wall clock, 1 worker (ms) | Wall clock, 12 workers (ms) | Processor, 12 workers (ms) | Cores busy |
|---|---|---|---|---|
| expand | 3,400 to 3,500 | 683 to 698 | 6,492 to 6,729 | 9.5 |
| build | 1,790 to 1,850 | 1,483 to 1,545 | 2,256 to 2,331 | 1.5 |
| sweep | 760 to 810 | 615 to 667 | 1,054 to 1,141 | 1.7 |
| rest | 2,090 to 2,200 | 448 to 471 | 2,959 to 3,068 | 6.5 |

Build and sweep together are 2.1 s of the 3.3 s and keep fewer than two cores busy. **(verified)**

**[F03] About 70% of the load's wall clock is the loading thread working alone.** One whole load on twelve workers was sampled and the loading thread's 3,005 samples under `Scene.init` (about 2 ms each) were split by whether a `Cores.each`, `chunks` or `across` split was on the stack. Serial against inside a split: `Scene.Builder.run()` 1,006 / 93; `sweepLoad` 451 / 145; `settleLoad` 188 / 267; `expandCast` 148 / 356; `checkBuilt` 137 / 0; `formPlaces` 56 / 0; `ActorCells.init` 48 / 0; the builder's release 52 / 0. About 2,100 of the 3,005 are serial. **(verified)**

**[F04] The serial time is spread over about twenty passes, none dominant.** In samples of the loading thread, serial part only: `Builder.readShapeActs` 417, `readStates` 142, `finishActs` 137, `buildShapes` 135, `RestPoses.make` 120, `workThingStirs` 101, `CastMembers.expand` 99, `clipOnlyUnions` 88, `checkReads` 77, `checkDeepPhysics` 71, `sweepFrames` 68, `checkActs` 61, `makeStandings` 52, `Builder.deinit` 52, `sortByZ` 48, `ActorCells.init` 48, `readGroupActs` 39, `makeValueSpans` 35, `makeChangeSpans` 30, `readLookups` 27, `DrawOrder.init` 23. `readShapeActs` alone is a seventh of the load. What inside it costs was not read. **(verified)**

**[F05] Much of the serial time is copying, not working.** On the loading thread, inclusive: `initializeWithCopy for Scene.Actor` 260 samples and `outlined init with copy` 136, `destroy for Scene.Actor` 124, array storage released 245, dictionary finds about 460, `swift_dynamicCast` 173, `memmove` 207. The scene holds 92,560 things; a pass that copies each `Actor` to read or change one field pays for the whole value. **(verified as samples; which passes copy was not traced line by line)**

**[F06] The sweep of `frame` formulas has two serial parts in every movie.** Inside `Scene.sweepFrames` (`Sources/LivenKit/Simulation.swift`) on twelve workers, the first frame, the pieces dealt across the cores, and the serial loop that makes each `SweptFrame` row with `DrawOrder.frameOrder`, in ms: `individual` 51, about 110, about 60; `jaunt-moves` 17, 127, 25; `ground` 0.7, 138, 33; `naturalistic` 0.4, 34, 8.4; `jaunt-behaviors` 31, 164, 0.05. The rows are a fifth to a quarter of the sweep where a movie has a `frame.z`, and each frame's order depends on that frame alone. **(verified)**

**[F07] `sweepFrames` is a third of the target movie's sweep phase.** Its whole `sweepLoad` is about 630 ms and `sweepFrames` about 225; the rest is `workThingStirs`, `clipOnlyUnions`, `checkReads`, `makeValueSpans`, `DrawOrder.init` and the like of [F04], all serial. **(verified)**

**[F08] Expand uses the cores and costs twice the processor time for it.** 6,500 to 6,700 ms on twelve workers against 3,400 to 3,500 on one, 1.9x; rest is 1.4x. The cause was not read. The last arc found the same growth in the sweep to be shared reference counts and locks ([F03] and [F07] of `briefs/bingo-bare-sweep-brief.md`), and that is the likely cause here. **(the ratio verified; the cause an inference, confirmed by a sample of the workers credited to their Liven callers)**

**[F09] Columns would do nothing for the target movie.** Its 46,836 formulas fall in 12,763 columns of a median length of 2 and a longest of 6, and 242,162 of its answers are folded constants. In the reels a column's median length is 89 to 1,741. So entry 2 of the cycle, the sweep in columns, is the reels' work and no part of this. **(verified)**

**[F10] Two smaller costs in the sweep, found on the way.** `Scene.materialNumber` copies an `Actor` to read one number and is 9% and 7% of the sweeps of `jaunt-moves` and `jaunt-behaviors`; the simulation's `storeLock` is about 5% of `jaunt-behaviors`' sweep on twelve workers. **(verified)**

---

## Decisions {#decisions}

**[B01] The yardstick is wall clock on twelve workers, with the cores kept busy read beside it for every phase.** A phase's cores busy is its processor time over its wall clock, as [F02] reads it. The arc is judged by the target movie's load in wall clock, and a phase that still keeps fewer than four cores busy at the end is named in the record with its reason. This is [B02] of the promising brief, carried to four phases.

**[B02] The first step makes the reading permanent.** `liven timing --load` prints each phase's cores busy, and `just bench-cores` gains the target movie's four phases, so every later step is read by one command and no step needs a profiler to say whether cores waited. The serial share of [F03] needed a sample and a throwaway script; that is not repeatable.

**[B03] A serial pass over every thing is split across the cores the way the build's shapes already are.** Chunks by thing through `Cores`, each worker writing its own rows, the results merged in the order one thread would have made them, a refusal thrown at its own place. `LoadSplitTests` already holds that one worker and many give the same movie, and every pass split here comes under it. The order to take them is [F04]'s, largest first: the builder's passes (`readShapeActs`, `readStates`, `finishActs`, `checkActs`, `readGroupActs`), then `sweepLoad`'s (`workThingStirs`, `clipOnlyUnions`, `checkReads`, `makeValueSpans`), then `checkBuilt`'s and the serial part of `RestPoses.make`.

**[B04] A pass is made cheap before it is split where its cost is copying.** Where a pass copies an `Actor` to read or set a field ([F05], [F10]), it reads the thing where it stands, as the last two arcs did for the sweep. Splitting a pass that copies only spreads the reference counting over twelve cores, which is the 1.9x of [F08]. So each pass is sampled first, and the cheaper repair is taken first.

**[B05] The sweep's rows are made by the workers that sweep the frames.** Each frame's draw order reads that frame alone ([F06]), so it is worked in the piece that poses the frame, or in a split of its own after the pieces, and the serial loop only gathers. The first frame's serial share is split the same way. This is the finding the user asked to be carried here.

**[B06] A pass that must stay serial runs beside something.** Where a pass cannot be split because each thing reads the one before it, and another pass does not read its result, the two run at once. This is taken only where a pass is found that way; it is not a design to build first.

**[B07] Expand's and rest's doubled processor time is read and repaired where the cause is one thing.** A sample of the workers, credited to their Liven callers as the last arc did, names what is shared. A named cause with a contained repair is fixed in this arc; a diffuse one is recorded with its reading. Wall clock is what [B01] judges, so this comes after the serial passes.

**[B08] Exactness and the gates are the last arc's.** Every frame and every refusal's words are unchanged; `./check-tests`, `./check-looks` and `just bench-bingo` pass, and `just bench-cores` is read before and after on a quiet Mac. No function grows past 400 lines; a pass split across the cores is a method or a small value, never a longer `Scene.init`.

**[B09] The record is `spikes/load-memory/README.md`.** A section for this arc with the before and after table by phase, wall clock in a column of its own beside processor time and cores busy, what each step bought, and what still waits and why. It also takes the readings of entry 2 that this session took and no document holds: the census of columns, poses and repeats, and the sweep's self time by kind.

---

## Open Questions {#open-questions}

- What inside `Builder.readShapeActs` costs a seventh of the load, and whether it is work or copying. A sample credited by line settles it, and it is the first thing the arc reads; the answer chooses between [B03] and [B04] for the largest pass, not whether the pass is taken.
- How far the load can come down. A clean split of the serial 2.1 s would give a load near 1.5 s; no target is set until the first two passes are split and read, since [F08] says spread work may cost more.

---

## Non-goals {#non-goals}

- **The sweep in columns.** Entry 2 of the cycle, the reels' work ([F09]), with a brief of its own.
- **A new scheduler, a work-stealing queue or Swift concurrency for the load.** `Cores` and its splits are enough; what is missing is passes that use them.
- **Per-formula cost in the target movie.** The 27% of its workings still on the tree and its hashing ([F15] of the promising brief) are evaluation, not waiting cores. They are taken only where [B04] meets them in a pass.
- **The outline unions of the rest poses through CoreGraphics' clipper.** Rest already keeps 6.5 cores busy; its kernel is separate work.
- **A warm load.** `LoadMemory` and the disk cache are untouched; this is the cold load.

---

## Exit {#exit}

**An arc**, one, named `cores-fed-load`. Its steps, in order:

1. The yardstick: cores busy by phase in `liven timing --load` and the target movie in `just bench-cores` ([B02]), with the before table written into the record.
2. `Builder.readShapeActs`, sampled by line and then made cheap or split ([B03], [B04]).
3. The builder's other serial passes: `readStates`, `finishActs`, `checkActs`, `readGroupActs`, `readLookups`, the serial part of `buildShapes`, and the builder's release.
4. `checkBuilt`, `formPlaces` and `ActorCells.init`.
5. `sweepLoad`'s serial passes: `workThingStirs`, `clipOnlyUnions`, `checkReads`, `makeValueSpans`, `DrawOrder.init`.
6. `sweepFrames`: the draw-order rows and the first frame worked across the cores ([B05]), with `materialNumber`'s copy and the simulation's lock of [F10].
7. `settleLoad`: the serial part of `RestPoses.make`, `makeChangeSpans`, and the serial parts of `CastMembers.expand` and `sortByZ`.
8. Expand's and rest's processor growth, read and repaired where contained ([B07]).
9. The gates of [B08] and the record of [B09].

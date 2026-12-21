# The load's readings

This folder is the record of how long a movie takes to load, and where that time goes, as the load is made faster. It is not a spike in the sense of `spikes/README.md`: it asks no question about how something should look, it has no `spike.toml`, no rounds and no movies, and `liven spike --list` does not list it. Nothing in the tree reads it. `spikes/gpu-painter/README.md` is the same kind of record for the painter.

## The movie, the machine and the build

The movie is `spikes/target-frames/individual.liven`: 68,677 shapes, 301 frames at 1920 × 1080, 2,828 lines, most of its people uses of the one cast member `individual`, each with a long `with` table of its own.

Every reading is taken on an Apple M4 Max with 12 performance cores, from `./Liven.app/Contents/Resources/liven` built by `./build --full --no-launch` on the tree the reading names.

## How a load is read

`liven timing <movie> --load` makes three loads in one process and prints a line for each, its wall time and its processor time:

1. `load cold`, the movie as written, the process's first load.
2. `load warm`, the movie after one small edit, with the load's memory of the first load (`LoadMemory`), its line saying how many entries it took from the memory.
3. `load cold` again, the same edit with no memory.

The edit is the first `[[shape]]` that writes `cast-member` and a `with` holding a number, its first number param by name made 1 larger; on the target that is `shape[222].with.tilt`, since the uses before it take their params from templates. A movie with no such use has its first shape's `at` x made 1 larger.

The first load of a process also makes what every load after it shares, the fonts and the Bingo names among them, so on a small movie the first `load cold` reads several times the third. On the target the difference is lost in the load.

Where the expansion's workers wait is read by `sample`, started as the load starts:

```bash
./Liven.app/Contents/Resources/liven check spikes/target-frames/individual.liven >/dev/null & pid=$!
sample $pid 4 -file "${TMPDIR:-/tmp}/lme-sample.txt"; wait $pid
```

The share is the samples whose top is `__psynch_mutexwait` on the twelve worker threads over all the worker threads' samples.

## The readings

### Before any change, 2026-12-05, on `c1b9e391`

Three runs of `liven timing spikes/target-frames/individual.liven --load`:

| Load | Wall, median (runs) | Processor, median (runs) |
|---|---|---|
| cold | 4,898 ms (4,898, 4,763, 5,253) | 17,538 ms (17,538, 17,524, 18,094) |
| after the edit, no memory yet | 4,781 ms (4,670, 4,781, 4,839) | 17,492 ms (17,382, 17,850, 17,492) |
| after the edit, cold | 4,802 ms (4,751, 5,512, 4,802) | 17,741 ms (17,605, 17,741, 17,941) |

The sample fell inside the expansion: the main thread spent all 914 of its samples waiting in `Cores.perform` for the twelve workers that run `CastMembers.expand`'s bodies, 912 samples each.

| | Samples |
|---|---|
| The twelve workers, in all | 10,944 |
| Their top of stack `__psynch_mutexwait` | 4,885 |
| Share | 45% |

The frames directly above the waits, by samples:

| Frame | Samples |
|---|---|
| `memoKey` in the expansion's body (`CastMemberFile.swift`), asking `ExpandMemos` for the params an entry names | 1,463 |
| `CastMembers.ExpandMemos.keep` | 938 |
| `CastMembers.ExpandMemos.made` | 876 |
| `Bingo.Program.index`, interning each name of a program through `Bingo.Symbol` | 792 |
| `CastMembers.ExpandMemos.pose` | 480 |
| `CastMembers.ExpandMemos.part` | 181 |
| `Bingo.Symbol.Table.intern` | 171 |

The memos' one lock is about four fifths of the wait; the rest is the symbol table's lock, through `Program.index` and `intern`.

### The expansion's memos and the symbol table striped, 2026-12-05

Each memo of `CastMembers.ExpandMemos` is a `Striped` dictionary, sixteen stripes each under an unfair lock of its own, chosen by a hash every key carries from when it is made (`MadeKey`, `HashedKey`), so nothing but an `Int` is hashed under a lock. With the memos alone striped, the wait fell to about 23% of the workers' samples, all of it in `Bingo.Symbol.Table.intern`, which `Bingo.Program.index` calls for each name of every program a use reads; so the symbol table is striped the same way, a symbol's number its place in its stripe times sixteen plus the stripe's.

| | Samples |
|---|---|
| The twelve workers, in all | 7,385 |
| Their top of stack `__psynch_mutexwait` | 1 |
| Share | 0.0% |

Three runs of `liven timing spikes/target-frames/individual.liven --load`:

| Load | Wall, median (runs) | Processor, median (runs) |
|---|---|---|
| cold | 4,310 ms (4,171, 5,359, 4,310) | 13,123 ms (13,079, 13,123, 13,534) |
| after the edit, no memory yet | 3,977 ms (3,960, 4,284, 3,977) | 13,626 ms (13,626, 13,481, 13,649) |
| after the edit, cold | 4,479 ms (3,991, 4,869, 4,479) | 13,039 ms (13,431, 12,376, 13,039) |

The processor time fell by about 4.4 s, the time the workers spent waiting; the wall time by about 0.6 s, since the expansion was about half the load and the serial rest is untouched.

### The load's memory, 2026-12-05

The warm load is handed the cold load's memory: its cast member uses' entry work, kept under the load's context and keyed by each member's text, so after the edit of one use's param it takes about 63,500 entries and works out only the entries the edit touched.

Three runs of `liven timing spikes/target-frames/individual.liven --load`:

| Load | Wall, median (runs) | Processor, median (runs) |
|---|---|---|
| cold | 3,751 ms (3,707, 3,751, 5,594) | 13,406 ms (13,406, 13,591, 12,493) |
| after the edit, warm | 3,164 ms (3,112, 3,164, 4,683) | 6,656 ms (6,648, 6,656, 7,096) |
| after the edit, cold | 4,455 ms (3,892, 4,455, 5,868) | 13,803 ms (13,836, 13,803, 12,882) |

The warm load's processor time is half the cold load's, the expansion's work; its wall time falls by about 1.3 s against the cold load after the same edit. A sample of the warm load's first three seconds finds the main thread in `Scene.sweepFrames` in every one of its 1,850 samples: what is left of a warm load is the serial rest.

### The shapes built across the cores, 2026-12-05

`Scene.init` reads and makes each shape on the workers (`Cores.each`, above `Scene.buildFloor` shapes), then places them on the calling thread in entry order, where a shape's refusal is thrown at its own place and a picture's file joins the sources. A far shape, made in its pulled style, and a crop, which notes the cells the bindings lack, are made in that serial pass.

Three runs of `liven timing spikes/target-frames/individual.liven --load`:

| Load | Wall, median (runs) | Processor, median (runs) |
|---|---|---|
| cold | 3,692 ms (3,715, 3,692, 3,672) | 15,267 ms (15,267, 15,280, 15,043) |
| after the edit, warm | 3,031 ms (3,014, 3,032, 3,031) | 8,265 ms (8,265, 8,235, 8,288) |
| after the edit, cold | 3,718 ms (3,704, 3,744, 3,718) | 15,074 ms (14,992, 15,248, 15,074) |

The cold load after the edit falls by about 0.7 s against the last reading, the build that was serial; the processor time rises by about 1.5 s, the same building done on twelve workers. A three-second sample of the warm load, taken once the cold load's line is printed (under `script -qF`, so the line is written as it is printed), puts the main thread, among its 1,213 samples, waiting on the expansion's workers in 182, on the shapes' build in 167 and in `Scene.sweepFrames` in 140, then `Scene.readStates` 61 and `CastMembers.sortByZ` 47. Building is no longer the largest piece of a warm load, so built shapes are not kept across loads: what a kept shape would save is under 0.2 s, against a proof that no shape kind's value is changed after it is made.

### The serial rest by sample, 2026-12-05

A sample of a whole cold load (`liven check` on the target, sampled until it exits) put a third of the load's main-thread samples, 1,064 of 3,075, on one line of `Scene.sweepFrames`: after the sweep's workers had finished, the main thread wrote each resting thing's one pose into every frame's row, and each row's dictionary was copied whole at its first write, since the workers' chunks still held it. Each worker now writes the resting poses into its own rows as it makes them, from the first frame's row, which is swept before the rest with its things split across the workers, each part a pass of its own and the first failure the one a single thread meets first.

A second sample of the warm load found its workers' expansion spending most of its time before the memory is asked: stripping the comments from each use's member block, and writing each param's part of every entry's key. A block is now stripped once a member, and a param's part written once a use.

Three runs of `liven timing spikes/target-frames/individual.liven --load` after both:

| Load | Wall, median (runs) | Processor, median (runs) |
|---|---|---|
| cold | 2,537 ms (2,537, 2,555, 2,462) | 17,034 ms (17,034, 17,123, 16,528) |
| after the edit, warm | 1,869 ms (1,869, 1,848, 1,882) | 9,802 ms (9,802, 9,626, 9,868) |
| after the edit, cold | 2,517 ms (2,568, 2,488, 2,517) | 16,891 ms (16,891, 16,801, 16,894) |

The phases of one run, timed by a probe patched in for the run and taken out after it, with the cold load first and the warm load second:

| Phase | Cold | Warm |
|---|---|---|
| the cast members' expansion and `sortByZ` | 768 ms | 188 ms |
| building the shapes, then placing them and reading their acts | 573 ms | 557 ms |
| `readStates` and the checks after it | 221 ms | 221 ms |
| `checkReads` and the sweep | 439 ms | 422 ms |
| the change spans | 59 ms | 55 ms |
| the rest poses | 285 ms | 282 ms |

Neither target is reached: a cold load is about 2.5 s against 1.5 s, and a load after an edit about 1.9 s against well under 1 s. What stands in the way is the work every load does whatever the memory holds: the sweep and the rest poses, which are already split and are worked out from the whole movie, so a kept answer would have to be proved unchanged by any edit; and two serial passes over every shape. One reads each shape's acts, and it reads them through the scene's current shot and swaps the style in place for a far thing. The other reads the states, writing into every actor. Splitting either means making the shot and the style each worker's own rather than the scene's.

### The export's frame loop, 2026-12-05

Three runs of `liven render spikes/target-frames/individual.liven --movie "${TMPDIR:-/tmp}/lme.mov" --codec h264 --painter gpu` took 6.84 s, 6.43 s and 7.06 s, a median of 6.84 s. Less the cold load's median of 2.54 s, the export of the 301 frames takes about 4.3 s, against 4.7 s when the brief was written.

A three-second sample of the frame loop, begun 2.9 s after the command so it falls past the load, puts 1,393 samples on the calling thread in `writeMovie`:

| Part | Samples | Share |
|---|---|---|
| painting: the plan, the encoding and the wait for the GPU | 1,102 | 79% |
| readback (`getBytes`) | 120 | 9% |
| laying the picture into the writer's pixel buffer (`CGContextDrawImage`) | 142 | 10% |
| waiting on `isReadyForMoreMediaData` | 0 | 0% |
| `append` | 4 | 0% |

Readback, laying and the wait come to 262 samples, 19% of the loop, under the 25% that would pay for painting into the writer's own buffer and painting ahead while it encodes. The encoder is never waited on, and the frame loop is bound by painting, so export is left as it is.

### Where the targets stand

| Gesture | When the work began | Reached | Target |
|---|---|---|---|
| Load, cold (open) | 4.9 s wall, 17.5 s processor | 2.5 s wall, 17.0 s processor | under 1.5 s |
| Load after an edit of one use | 4.8 s | 1.9 s | well under 1 s |
| Workers' time waiting on a lock in the expansion | 45% | 0.0% | under 5% |
| Export of the 301 frames, GPU painter, after the load | 4.7 s | 4.3 s | no slower |

The lock wait and the export meet their targets. The two loads do not: what is left of a load is work every load does whatever its memory holds, the sweep of the `frame` formulas and the rest poses, already across the cores and worked out from the whole movie, and two passes over every shape that stay on one thread because they read through the scene's current shot and swap its style in place. Taking the loads further means making that shot and style each worker's own, or keeping the sweep and the rest poses across loads with a proof that an edit leaves them as they were.

## The resting sprite's load

The target movie's people now draw the hand in depth: each of the 620 hands is 69 shapes, each placed and colored by `frame` formulas that read a moving param and the light, so the sheet's 310 uses of `individual` are about four times the shapes they were, and 49 `[[go]]`s each put one use in a pose at 0 over 0.1 s. Every one of those things stops at 0.1 s; the readings below are of the work to make the load stop working them out again. The measure is a cold load at or under 3.0 s of wall time, with every picture unchanged: the sheet's twelve named stills are drawn from this base as references outside the tree and compared with `liven looks` at the end.

### Before, 2026-12-06, on `a79c4e54`

Three runs of `liven timing spikes/target-frames/individual.liven --load`:

| Load | Wall, median (runs) | Processor, median (runs) |
|---|---|---|
| cold | 14,413 ms (14,468, 14,358, 14,413) | 107,380 ms (107,768, 107,380, 105,720) |
| after the edit, warm (88,954 entries taken) | 13,555 ms (13,737, 12,563, 13,555) | 96,877 ms (97,274, 96,877, 96,828) |
| after the edit, cold | 14,635 ms (14,633, 14,635, 14,675) | 106,588 ms (107,698, 106,588, 104,957) |

The edit is `shape[222].with.tilt`. The memory saves under a second: almost all of a load is work every load does.

A sample of a whole cold load (`liven check` on the target, sampled every millisecond until it exits) holds 9,398 samples on the main thread, every one inside `loadDrawing`. By the line of `Scene.init` it was in:

| Phase | Main-thread samples |
|---|---|
| the sweep of the `frame` formulas, `sweepFrames` | 7,280 |
| — waiting on the twelve workers sweeping frames 1 to 300 | 6,733 |
| — waiting on the workers sweeping the first frame | 294 |
| — each frame's draw order from its poses (`DrawOrder.apply`) | 235 |
| the cast members' expansion, `CastMembers.expand` | 415 |
| `clipOnlyUnions` | 255 |
| `checkReads` (`readEdges`) | 214 |
| the shapes built across the cores | 189 |
| the `readsLater` walk over every thing | 188 |
| placing the shapes and reading their `frame` tables | about 230 |
| `readStates` | 62 |
| `CastMembers.sortByZ` | 58 |

The change spans and the rest poses took no samples the sample caught. One sweep worker, 6,733 samples in all, 6,727 of them in the later frames' sweep:

| Function, counted where it is outermost | Samples |
|---|---|
| `Scene.posed` | 5,679 |
| `Scene.applyFrame` | 5,636 |
| `Scene.runChain` | 5,051 |
| `Bingo.evaluate` | 3,679 |
| `Shade.of` (`Shade.named` 909 of it) | 1,037 |
| `swift_release`, `swift_retain` | 1,146, 649 |
| `destroy for Bingo.Scope`, `initializeWithCopy for Bingo.Scope` | 772, 732 |
| dictionary `find` | 509 |
| `_platform_memmove` | 461 |
| `initializeWithCopy for Scene.Actor` | 443 |

Across every thread the top of the stack is `swift_release` (11,814), `swift_retain` (10,648), `_platform_memmove` (5,166), the dictionary's `find` (3,039), `initializeWithCopy for Scene.Actor` (1,811), `Bingo.Context.value` (1,398) and `initializeWithCopy for Bingo.Scope` (935). The process's peak footprint was 10.1 GB.

So nine tenths of the load is the sweep working out, in each of 301 frames, poses of things that stopped at 0.1 s, and keeping a whole pose for every framed thing in every frame's row.

### After each change, 2026-12-06

Each change was read with the same three runs on a whole-module release build of the arc's branch. Medians, wall time first and processor time beside it where it was read:

| After | Cold | Warm, after the edit | Cold, after the edit |
|---|---|---|---|
| nothing (the base) | 14,413 ms, 107,380 ms | 13,555 ms | 14,635 ms |
| a thing whose formulas read only resting things rests with them, and stirs only where what it reads stirs | 15,356 ms | 13,521 ms | 15,261 ms |
| the sweep poses a thing only in the frames a stir of it reaches | 8,769 ms, 39,035 ms (10,557, 8,697, 8,769) | 8,120 ms | 8,899 ms |
| the sweep keeps one pose a thing for each still stretch, not a whole row a frame | 4,487 ms, 22,439 ms (4,680, 4,487, 4,475) | 3,654 ms | 4,522 ms |
| the per-shape and per-formula costs the sample named | 3,497 ms, 17,359 ms (3,514, 3,497, 3,491) | 2,967 ms | 3,502 ms |

The first change alone moves nothing: the formulas it lets rest were still worked out in every frame by the sweep, which decided by `Actor.rests` alone. It is what lets the second skip them.

The per-shape and per-formula changes were each taken where a sample of the load put 3 in 100 of its busy samples or more on one call site: `Paint.init` copying the whole `Style` at each of its eight reads of `env.style` (14 in 100); every use of a member parsing each of its formulas again (16, now kept for the process by text in `Bingo.ParseMemo`); a program's symbol index remade whole at each definition set (11); `Kept.readsLater` walked at each read (3, now kept once); the reads walk of `clipOnlyUnions` and `checkReads` made of every formula, reader or not (4 and 4, now skipped for a formula that calls no reader's name); and a `Bingo.Scope` copied at each built-in call (5, now borrowed). `Shade.named` and `Scene.actor`'s copy held no samples once the sweep stopped working out resting things, and were left. `memoKey`, the key the load memory matches entries on (9 in 100), and `Program.reach(of:)`, each kept formula's join of what it reads (8 in 100), were above the share and left: the first is the memory's key, and the second wants a memo across programs. The parse memo is the process's, so `liven timing --load`'s warm load and cold load after the edit share the first load's parses; its first cold load does not.

### The end, 2026-12-06, on `b8616954`

Three runs of `liven timing spikes/target-frames/individual.liven --load`:

| Load | Wall, median (runs) | Processor, median (runs) |
|---|---|---|
| cold | 3,534 ms (3,534, 3,522, 3,543) | 17,446 ms (17,446, 17,447, 17,406) |
| after the edit, warm (88,954 entries taken) | 2,975 ms (2,966, 2,980, 2,975) | 11,923 ms (11,923, 12,049, 11,817) |
| after the edit, cold | 3,585 ms (3,544, 3,595, 3,585) | 17,343 ms (17,216, 17,425, 17,343) |

The process's peak footprint, read by `/usr/bin/time -l` over `liven check` on the sheet, is 2.9 GB, from 10.1 GB. The twelve named stills, drawn at the base before any change, compare equal by `liven looks`; `./check-looks` passes; no file of `spikes/target-frames/` or `spikes/hand-in-depth/` changed.

A sample of a whole `liven check` of the sheet, every millisecond until it exits, holds 3,217 main-thread samples inside `loadDrawing`, every one in `Scene.init`. By the line it was in:

| Phase | Main-thread samples |
|---|---|
| the sweep of the `frame` formulas, `sweepFrames` (waiting on its workers, the first frame 270 and the rest 293) | 640 |
| the rest poses, `RestPoses.make` (waiting on its workers, 438) | 630 |
| the cast members' expansion, `CastMembers.expand` (waiting on its workers) | 578 |
| placing the shapes as actors and reading their tables | about 330 |
| `clipOnlyUnions` | 132 |
| the shapes built across the cores | 123 |
| `checkReads` | 91 |
| each thing's stirs, `workThingStirs` | 82 |
| `readStates` | 60 |
| `CastMembers.sortByZ` | 59 |

The cold load is 3.5 s, not 3.0. The sweep no longer works out a resting hand after its go, and what is left is no longer one phase: about a fifth each in the sweep, the rest poses and the expansion, every one already across the cores, and the rest serial passes over every thing that each take about a tenth of a second. Within the expansion the largest sites are the load memory's key and each kept formula's join of what it reads, near a tenth of the busy samples each. Reaching 3.0 s takes a change of another kind than this arc's: posing a thing's rest once for the sweep and the rest poses together, since both now pose every framed thing at the first frame and again where it settles, or keeping a member's entries across its uses by a cheaper key than the text of the params each reads, which is the load memory's own design.

### Where the resting sprite's targets stand

| Gesture | When the work began | Reached | Target |
|---|---|---|---|
| The sheet's load, cold | 14.4 s wall, 107.4 s processor | 3.5 s wall, 17.4 s processor | at or under 3.0 s |
| The sheet's load after an edit of one use, warm | 13.6 s | 3.0 s | read beside it |
| The process's peak footprint | 10.1 GB | 2.9 GB | none set |
| The twelve stills against the base | | equal | equal |

The pictures meet their target and the warm load sits at 3.0 s. The cold load does not, for the reasons above.

## Bingo compiled

A figure in depth is thousands of formulas, and the work here is on what one costs to work out: each is a tree walked with boxed values, its names looked up in dictionaries, in a copy of its scope. Two movies are the measure. The sheet is `spikes/target-frames/individual.liven`, as above. The moving figure is `spikes/depth-mannequin/scene.liven`: one individual in depth on a route, 391 frames, every formula of his reading the one param the movie moves. A frame painted at a swept frame's time works no formula out, so a moving figure's formula cost is the load's sweep, and "a frame of the moving figure" below is the sweep's time over the movie's 391 frames.

`liven timing <movie> --load` now prints, under each load's line, the load's phases, each its wall and then its processor milliseconds: `expand`, from the load's start through the cast members' expansion and its sort by `z`; `build`, the shapes built and placed, the states read and the checks made; `sweep`, the reads checked and the `frame` formulas swept; `rest`, the change spans and the rest poses. A phase's processor time is the process's, so it counts the workers.

The pictures are held to references drawn before any change to the engine, with a release `liven` built on `3b7f559e`, outside the tree in `~/Library/Caches/liven/bingo-compiled-stills/base/`: the sheet's twelve named stills, and the moving figure's movie at 0, 2, 4 and 6 s.

### Before, 2026-12-06, on `3b7f559e`

Three runs of `liven timing spikes/target-frames/individual.liven --load`:

| Load | Wall, median (runs) | Processor, median (runs) |
|---|---|---|
| cold | 3,580 ms (3,638, 3,580, 3,540) | 17,915 ms (18,490, 17,915, 17,813) |
| after the edit, warm (88,954 entries taken) | 3,028 ms (3,028, 3,008, 3,033) | 12,505 ms (12,505, 12,419, 12,544) |
| after the edit, cold | 3,572 ms (3,585, 3,543, 3,572) | 17,607 ms (17,903, 17,571, 17,607) |

Three runs of `liven timing spikes/depth-mannequin/scene.liven --load`; its edit is `shape[18].with.tall`:

| Load | Wall, median (runs) | Processor, median (runs) |
|---|---|---|
| cold | 548 ms (550, 542, 548) | 4,979 ms (5,062, 4,979, 4,978) |
| after the edit, warm (90 entries taken) | 500 ms (509, 500, 500) | 4,931 ms (4,960, 4,931, 4,885) |
| after the edit, cold | 509 ms (509, 511, 507) | 4,983 ms (4,983, 5,018, 4,973) |

The cold load's phases, the median of the three runs, wall and then processor milliseconds:

| Movie | `expand` | `build` | `sweep` | `rest` |
|---|---|---|---|---|
| the sheet | 769 / 7,192 | 1,008 / 2,170 | 1,043 / 3,345 | 688 / 5,149 |
| the moving figure | 54 / 51 | 2 / 2 | 485 / 4,917 | 8 / 8 |

So a frame of the moving figure is 1.24 ms of wall time and 12.6 ms of processor time, and its load is nothing else: 99 in 100 of its processor time is the sweep. The sheet's processor time is in three places, the expansion, the rest poses and the sweep, and its `build` is a second of wall time on one thread. The process's peak footprint over `liven check`, by `/usr/bin/time -l`, is 2.92 GB for the sheet and 87 MB for the moving figure.

A sample of each movie's whole cold load (`liven check <movie> >/dev/null & pid=$!; sample $pid 30 1 -file …; wait $pid`), counted by site where each is outermost. The moving figure, its twelve sweep workers together, 4,533 samples:

| Site | Samples | In 100 |
|---|---|---|
| `Scene.runChain`, every formula worked out | 4,148 | 92 |
| — the tree walked, `Bingo.evaluate` and `Bingo.Context` under it | 2,325 | 51 |
| — — of that, a `let` kept for the frame found again: `FrameLetMemo.current` (160) and the dictionary's `find` under `Context.name` (160) | 320 | 7 |
| — a formula's scope copied and destroyed for each formula worked out (`Bingo.Kept.evaluate`, inlined): `init with copy of Style` 820, `destroy of Bingo.Scope` 368, the slow release 185, `destroy of SimulationStore?` 160, `init with take of Bingo.Scope` 128, and smaller | 1,728 | 38 |
| — `runChain`'s own look-ups: `MomentMemo.current`, `FormulaCount`, itself | 70 | 2 |
| a list function, `Context.listCall` and `Context.list` | 0 | 0 |
| elsewhere in the sweep: the pose's `map` 259, `Scene.given` 116, and smaller | 385 | 8 |

Across the moving figure's threads the top of the stack is `swift_retain` (849), `swift_release` (758), `swift_bridgeObjectRelease` (200), `_platform_memmove` (172), `Bingo.Context.value` (165) and the dictionary's `find` (115); `sin` and `cos` hold one sample between them on a worker.

The sheet, its workers together under `Cores.perform`, 16,237 samples, and 1,651 on the main thread that are not a wait on them, 17,888 busy samples in all:

| Site | Samples | In 100 |
|---|---|---|
| `CastMembers.expand` on the workers | 6,643 | 37 |
| — a kept formula made, `Bingo.Kept.init` (`Program.reach(of:)` 656 of it) | 1,233 | 7 |
| — `memoKey` | 624 | 3 |
| — `Scope.keepingLets` | 309 | 2 |
| — `Template.program(for:)` | 251 | 1 |
| the rest poses on the workers, `RestPoses` (`Scene.runChain` 2,086 of it) | 5,022 | 28 |
| the sweep on the workers (`Scene.runChain` 2,704 of it) | 3,144 | 18 |
| `Scene.runChain` wherever it is | 4,790 | 27 |
| — the tree walked | 2,059 | 12 |
| — a formula's scope copied and destroyed | 1,261 | 7 |
| — the lock on the still values' table taken slowly, `_pthread_mutex_firstfit_lock_slow` 921, and released, 131 | 1,052 | 6 |
| — `FormulaCount`, `MomentMemo.current`, the table's `setValue` | 146 | 1 |
| a list function | 0 | 0 |

A count patched into `runChain` for one run and taken out after it says how many formulas each sweep works out, and how many of those read no clock and no thing and had every param they read outside its gos at that time:

| Movie | Worked out | Of those, nothing they read stirring | Distinct formula and thing among them |
|---|---|---|---|
| the sheet | 122,907 | 99,347 | 98,972 |
| the moving figure | 130,472 | 1,128 | 362 |

On the sheet nearly every such formula is worked out once, as it must be: 375 in 122,907, 0.3 in 100, are a formula worked out again with nothing it reads changed. On the moving figure it is at most 766 in 130,472, 0.6 in 100. The sweep no longer works out what has stopped, so what a stamp can still save a formula is small; what it replaces, the lock and the look-ups, is not.

The member the tests read, `Tests/LivenKitTests/Fixtures/compiled/props/figure.toml`, a copy of the moving individual, counted by its text against the line between flat and tree: 98 `let`s, every one a number, a point, a point in depth or a list of a fixed shape, and flat; 54 `fn`s, 53 flat and one, `tone`, that takes a color word and gives one through `shade`; 424 `frame` formulas, 371 flat and 53, every `color` and `stroke`, a word at the top, worked out on the tree with the numbers they are given read from `let`s. No reader, no moment, no `sum`, no list function and no data list is in it.

Each step's share, the samples at the sites it addresses over the reading's samples, and the rule: a step under 5 in 100 of both readings is withdrawn.

| Step | The moving figure | The sheet | |
|---|---|---|---|
| a `let` that reads a list kept | 0 | 0 | runs: neither movie reads a list, and its measure is its own fixture's |
| what each value reads, and a value worked out once for a stamp: `runChain`'s own work and the lock, the frame's kept `let`s found again, and the formulas worked out with nothing stirring | 9 in 100 (70 + 320 + 14 of 4,533) | 7 in 100 (1,198 + 11 + 6 of 17,888) | both run |
| the flat program: the tree walked, less the kept `let`s found again, and the scope copied | 82 in 100 (2,005 + 1,728) | 19 in 100 (2,059 + 1,261) | runs |
| rows across a member's uses: `Kept.init`, `Program.reach(of:)`, `Template.program(for:)`, `keepingLets`, `memoKey` | 0 | 14 in 100 (2,417) | runs |

Outside working formulas out are 8 in 100 of the moving figure's samples and about 60 in 100 of the sheet's, so not more than half of both, and the work goes on as laid out. Two things the sample names that no step was written for: a formula's scope is copied whole for each formula worked out, a `Style` with it, which is two fifths of the moving figure's frame; and the one lock on the still values' table is 6 in 100 of the sheet's load.

The targets, set from this reading:

| Measure | Read | Target |
|---|---|---|
| A frame of the moving figure, processor time | 12.6 ms (the sweep's 4,917 ms over 391 frames) | at or under 6.3 ms |
| A frame of the moving figure, wall time | 1.24 ms | read beside it |
| The sheet's load, cold | 3,580 ms wall, 17,915 ms processor | no more of either |
| The sheet's peak footprint | 2.92 GB | at or under 3.21 GB |
| The sixteen stills against the base | | equal |

### A `let` that reads a list is kept

A `let` that calls a list function on a list read by its name (`item(route, 0)`, `count(route)`, `most(column(rows, 'score'))`) is kept as a `let` over the beats is, and every `let` that reads it with it; a use's kept table is keyed by its lists' whole text beside its program, beats and light. Neither target movie reads a list, so neither moves. Cold loads, the median of three runs of `liven timing <movie> --load`, and the cold load's `sweep`, wall and then processor milliseconds:

| Movie | Wall | Processor | `sweep` |
|---|---|---|---|
| the sheet | 3,539 ms (3,539, 3,511, 3,553) | 17,366 ms (17,255, 17,366, 17,539) | 1,030 / 3,245 |
| the moving figure | 542 ms (542, 534, 551) | 4,917 ms (4,855, 4,917, 4,964) | 478 / 4,858 |

The change's own measure is a fixture, `Tests/LivenKitTests/Fixtures/compiled/list-route.liven`: three uses of a member that reads its route's two ends off a list in two `let`s, builds four more on them and strings twenty beads by them, 61 frames; and `point-route.liven`, the same member written with eight point params, which sweeps to the same poses bit for bit.

| Movie | Wall | Processor | `sweep` |
|---|---|---|---|
| the list route, before (the walk refusing a list function) | 54 ms (54, 52, 54) | 123 ms (120, 139, 123) | 14 / 85 |
| the list route | 45 ms (44, 45, 45) | 78 ms (77, 78, 79) | 7 / 43 |
| the point route | 43 ms (43, 43, 44) | 71 ms (70, 71, 73) | 6 / 36 |

So a route handed in as one list now costs what eight point params cost, within a tenth, where its sweep cost more than twice as much.

### A value is worked out once for a stamp

Each `frame` formula's value, and each `let` a use keeps for a moment, is kept by a stamp that is a function of the time alone: the whole movie for a value that reads nothing that moves; the quiet span of what it reads (the params' gos, the things it reads and the groups above them and above the reader) for one that does; each moment's own inside a stir, for a value that reads the clock, and for one whose stirs leave no quiet span between the movie's start and its last frame. Values that outlive a pass are kept in the scene in sixteen stripes in place of the one lock the still values were kept under. Cold loads, the median of three runs of `liven timing <movie> --load`, and the cold load's `sweep`, wall and then processor milliseconds:

| Movie | Wall | Processor | `sweep` |
|---|---|---|---|
| the sheet | 3,583 ms (3,597, 3,583, 3,570) | 17,118 ms (17,349, 17,118, 16,992) | 1,121 / 3,243 |
| the moving figure | 538 ms (535, 541, 538) | 4,943 ms (4,905, 4,943, 4,948) | 476 / 4,881 |

The sheet's peak footprint over `liven check` is 3.04 GB, against 2.92 GB before: the values kept for each thing's spans.

Neither movie moves, as the tally above said it would not: the sheet's formulas are nearly all still, and kept as they were, and every formula of the moving figure reads the one param its gos move from its first frame to its last, so no value of it has a quiet span inside the movie. A first form of the stamp handed each formula's frame a closure for its `let`s, which cost the moving figure a tenth of its sweep (5,410 ms of processor time) with nothing kept for it; the stamps are now set on the pass's memo around each formula, and a value with no quiet span inside the movie asks for none, which brought it back.

### A frame formula is worked out as a flat program

Each `frame` formula of a thing that does not rest is given, when the movie is read, a routine in its program's flat form: a list of instructions over numbered registers, worked out with no scope copied, no context made and no name looked up. The scopes that share one table of kept `let`s share one flat program, made once for them, with each kept `let`'s value, the beats, the frame's size and the light folded in. A `let` kept for a moment is held in the pass's row of the use under its time, and any other `let` is worked out once a run. The arithmetic is the tree's own: its operators, the numeric bodies the built-ins share with their table entries, and every other built-in called boxed as the tree calls it. At anything it cannot do exactly, a sum, a list function, a beat a host did not give, a value not finite or a refusal, it yields and the formula is worked out on the tree, which gives today's value or today's words. A thing that rests throughout works each formula out once and keeps its formulas on the tree. Cold loads, the median of three runs of `liven timing <movie> --load`, and the cold load's phases, wall and then processor milliseconds:

| Movie | Wall | Processor | `expand` | `build` | `sweep` | `rest` |
|---|---|---|---|---|---|---|
| the sheet | 3,461 ms (3,438, 3,490, 3,461) | 16,958 ms (16,768, 17,007, 16,958) | 728 / 6,839 | 1,016 / 2,128 | 1,002 / 3,015 | 645 / 4,907 |
| the moving figure | 238 ms (224, 246, 238) | 1,673 ms (1,634, 1,673, 1,690) | 52 / 50 | 3 / 3 | 177 / 1,616 | 3 / 3 |

So a frame of the moving figure is 4.1 ms of processor time and 0.45 ms of wall time, against 12.6 ms and 1.24 ms before the arc: under the target of 6.3 ms. The sheet's load is below Step 1's reading in both measures, and its peak footprint over `liven check` is 2.88 GB, against 2.92 GB before the arc and 3.04 GB after the stamps.

Of the 362 `frame` formulas of the moving figure's fixture, `Tests/LivenKitTests/Fixtures/compiled/figure.liven`, 362 run with no `tree` instruction they reach, none with one, and none have no routine: its `color` and `stroke` formulas, a word at the top, call `mix` and `shade` boxed rather than on the tree.

### A member's uses share what each formula reads

The sheet's figures rest, so none of them runs a flat program, and what its reading gave this step is the expansion's work done again for each of its 310 uses. The largest piece is each formula's reach, joined into what it reads, for every use: the same for every use whose program the member's template filled with the same holes made numbers, since those programs share one table of reaches. A template now keeps one memo of each formula's inputs for each set of holes it fills, and every program it fills with that set carries it, so a formula of a member is joined once for its uses. Cold loads of the sheet, the median of three runs of `liven timing <movie> --load`, and its phases, wall and then processor milliseconds; the machine's load average stood near 25 through these runs, so they read high beside the step before:

| Movie | Wall | Processor | `expand` | `build` | `sweep` | `rest` |
|---|---|---|---|---|---|---|
| the sheet | 3,479 ms (3,479, 3,510, 3,437) | 16,961 ms (17,050, 16,961, 16,283) | 675 / 6,212 | 1,027 / 2,145 | 1,033 / 3,312 | 667 / 5,167 |
| the moving figure | 250 ms (277, 248, 250) | 1,821 ms (1,911, 1,816, 1,821) | 54 / 52 | 3 / 3 | 189 / 1,763 | 3 / 3 |

The sheet's `expand` phase fell from 6,839 to 6,212 ms of processor time and from 728 to 675 ms of wall time. The moving figure has one use and gains nothing; three more runs of it on the same machine read its sweep at 1,536, 1,629 and 1,665 ms of processor time, against 1,616 ms after the flat program, so the six runs above and these are the machine's load and not a change. The sheet's peak footprint over `liven check` is 2.96 GB. What is left of the expansion, by a sample of its first three seconds: each shape's values read once, worked out on the tree for each use (`BingoValues.evaluate`, about a fifth of the expansion's samples) and filled from its params (`filled`, about a sixth); the entry keys, about a twelfth; and each use's kept `let`s, which differ by use. The first frame of the sweep keeps its split by thing: this change touches the expansion alone.

### The end, 2026-12-06, on `d79b3971`

The sixteen stills, drawn again with this build into `~/Library/Caches/liven/bingo-compiled-stills/end/`, compare equal with their references in `base/` by `liven looks` under the standard tolerance, from a scratch set outside the tree (`individual-hands_faces` is checked as `individual-hands-faces`, since a look's name takes no `_`). `./check-looks` passes, 57 looks with none differing. No file under `spikes/target-frames/`, `spikes/depth-mannequin/` or `spikes/hand-in-depth/` changed, and `docs/liven.md` changed only in its paragraph on `liven timing --load`.

Three runs of `liven timing spikes/target-frames/individual.liven --load`, with a release build; the machine's load average stood between 11 and 20:

| Load | Wall, median (runs) | Processor, median (runs) |
|---|---|---|
| cold | 3,478 ms (3,447, 3,478, 3,484) | 16,714 ms (16,476, 16,714, 16,808) |
| after the edit, warm (88,954 entries taken) | 2,968 ms (2,919, 2,968, 3,053) | 11,893 ms (11,755, 11,893, 12,202) |
| after the edit, cold | 3,463 ms (3,463, 3,445, 3,586) | 16,185 ms (16,185, 16,073, 16,852) |

Three runs of `liven timing spikes/depth-mannequin/scene.liven --load`:

| Load | Wall, median (runs) | Processor, median (runs) |
|---|---|---|
| cold | 255 ms (255, 268, 245) | 1,795 ms (1,843, 1,793, 1,795) |
| after the edit, warm (90 entries taken) | 208 ms (209, 205, 208) | 1,716 ms (1,793, 1,716, 1,704) |
| after the edit, cold | 213 ms (211, 213, 226) | 1,784 ms (1,770, 1,784, 1,891) |

The cold load's phases, the median of the three runs, wall and then processor milliseconds:

| Movie | `expand` | `build` | `sweep` | `rest` |
|---|---|---|---|---|
| the sheet | 683 / 6,052 | 1,010 / 2,106 | 1,033 / 3,311 | 665 / 5,015 |
| the moving figure | 55 / 53 | 3 / 3 | 193 / 1,736 | 3 / 3 |

The list route, `Tests/LivenKitTests/Fixtures/compiled/list-route.liven`, cold, three runs: 40 ms of wall time (40, 40, 41) and 58 ms of processor time (57, 58, 58), its sweep 4 / 24; the point route beside it, 39 ms (40, 39, 39) and 53 ms (56, 51, 53), its sweep 4 / 19.

The process's peak footprint over `liven check`, by `/usr/bin/time -l`, is 2.91 GB for the sheet and 88 MB for the moving figure.

A sample of each movie's whole cold load, `liven check` stopped as it starts and let go once `sample` is attached, so the expansion is in it. The machine's load made the sampler count threads waiting to run as busy, so the sheet's busy samples are about twice its processor milliseconds; the shares below are of the busy samples, and the counts are not to be set beside Step 1's. The moving figure, 3,862 busy samples:

| Site | Samples | In 100 |
|---|---|---|
| the sweep, `Scene.sweepFrames` | 2,933 | 76 |
| `Scene.runChain`, every formula worked out | 1,934 | 50 |
| — a formula's scope copied and destroyed: `init with copy of Style` 542, the slow release 275, `destroy of SimulationStore?` 267, `init with take of Bingo.Scope` 86 | 1,170 | 30 |
| — the flat program run, `Bingo.Compiled.Row.exec` | 398 | 10 |
| — `runChain`'s own look-ups: `FrameLetMemo.current` 123, `MomentMemo.current` 48, `FormulaCount` 44 | 215 | 6 |
| — the tree walked, `Bingo.evaluate` | 0 | 0 |
| a list function | 0 | 0 |

The sheet, 30,121 busy samples:

| Site | Samples | In 100 |
|---|---|---|
| `CastMembers.expand` | 7,036 | 23 |
| — each shape's values worked out on the tree for each use, `BingoValues.evaluate` | 1,262 | 4 |
| — filled from its params, `filled` | 993 | 3 |
| — `memoKey` 757, `keepingLets` 362, `Template.program(for:)` 315, `Program.reach(of:)` 29, `Bingo.Kept.init` 0 | 1,463 | 5 |
| the rest poses, `RestPoses` | 14,663 | 49 |
| the sweep, `Scene.sweepFrames` | 7,577 | 25 |
| `Scene.runChain` wherever it is | 10,115 | 34 |
| — the tree walked, `Bingo.evaluate` | 5,312 | 18 |
| — a formula's scope copied and destroyed | 2,450 | 8 |
| — the stripes' locks taken slowly, `_os_unfair_lock_lock_slow` | 813 | 3 |
| — the flat program run | 373 | 1 |
| the lock on a table taken slowly, `_pthread_mutex_firstfit_lock_slow`, wherever it is | 588 | 2 |
| a list function | 0 | 0 |

### Where the targets stand

| Measure | When the work began | Reached | Target |
|---|---|---|---|
| The sheet's cold load, wall | 3,580 ms | 3,478 ms | no more: met |
| The sheet's cold load, processor | 17,915 ms | 16,714 ms | no more: met |
| A frame of the moving figure, processor | 12.6 ms (4,917 ms over 391 frames) | 4.4 ms (1,736 ms over 391) | at or under 6.3 ms: met |
| A frame of the moving figure, wall | 1.24 ms (485 ms over 391) | 0.49 ms (193 ms over 391) | read beside it: 0.4 of what it was |
| The list route's sweep, processor, against the point route's | 85 ms against 36 ms, 2.4 times | 24 ms against 19 ms, 1.3 times | within three times: met |
| The sheet's peak footprint | 2.92 GB | 2.91 GB | at or under 3.21 GB: met |
| The sixteen stills against the base | the references, drawn on `3b7f559e` | equal | equal: met |

Every target is met. What stands in the way of more is in the samples. On the moving figure the flat program is a tenth of the load and the scope each formula is worked out in, copied and destroyed whole with its `Style` and its simulation store, is three tenths: the next frame's cost is that copy, which the flat program does not need. On the sheet, whose figures rest, the formulas are worked out once each on the tree, and the load's processor time is still in the rest poses, about half, and the expansion, about a quarter, as the resting sprite's load left it.

## The skull's load

The movies being worked on now are the creature work's, built on `reels/props/skull.toml`, an 8,314-line member in depth with lofted, wrapped and occluded meshes. Opening one is where loading is slow, and none of the work above measured one. The targets are two:

- `reels/lit.liven`, the Lit reel: ten `graphic` shots holding seven uses of the skull, each placed by the casting `human` of `reels/skull-castings.liven`, beside eight eggs and four vases.
- `notebooks/skull/07-muscles.liven`, one folio: one skull use.

These readings are taken on the same Mac from `.build/incremental/debug/liven`, built by `swift build -c debug --scratch-path .build/incremental -Xswiftc -O --product liven`, the optimized file-by-file build `./check-tests` and `./check-looks` share, not the app's. Neither movie has a use with a number param in its `with` or a shape at a written place, so the second load is the same movie again with the first's memory and the third is the first again with none: its `load cold` is the process's second, with the fonts and the Bingo names already made. The first picture is `liven timing <movie> --at 0`, a fresh process, so it includes the load's work that a picture needs and the load has not done.

### Before, 2026-12-17, on `664754f923`

`liven timing <movie> --load`, wall and then processor milliseconds:

| Movie | Load | `expand` | `build` | `sweep` | `rest` |
|---|---|---|---|---|---|
| Lit reel, cold, first in the process | 18,517 / 25,542 | 17,344 / 23,706 | 268 / 618 | 889 / 1,195 | 9 / 18 |
| Lit reel, warm, no edit (69 entries from the memory) | 5,322 / 9,026 | 4,394 / 7,687 | 128 / 209 | 785 / 1,107 | 8 / 16 |
| Lit reel, cold, second in the process | 12,603 / 24,552 | 11,946 / 23,245 | 104 / 195 | 544 / 1,094 | 6 / 14 |
| muscles folio, cold, first | 1,234 / 1,491 | 1,094 / 1,090 | 119 / 345 | 12 / 47 | 8 / 8 |
| muscles folio, warm, no edit (44 entries) | 252 / 301 | 207 / 207 | 28 / 60 | 10 / 26 | 6 / 6 |
| muscles folio, cold, second | 1,090 / 1,159 | 1,043 / 1,041 | 28 / 68 | 12 / 43 | 6 / 6 |

The Lit reel's cold load wanders: the brief read 9,575 ms on `24afdfb248` the same morning, this reading 18,517 and then 12,603 in one process, its processor time steadier at 24,500 to 25,500. Compare readings by processor time and by `expand` first. The muscles folio's `expand` spends its wall time on one thread, processor equal to wall.

The first picture, `liven timing <movie> --at 0`:

| Movie | Picture | `plan` | Surfaces at t = 0 |
|---|---|---|---|
| Lit reel | 14,776 ms | 14,663 ms | 362 of 2,741,438 triangles, 316 made, 294 cast |
| muscles folio | 1,429 ms | 1,245 ms | 336 of 2,930,881 triangles, 308 made |

So the Lit reel is about 33 s from a cold process to its first picture, 18.5 s of load and 14.8 s of picture.

Where the expansion's time goes, by `--bingo-calls`, which slows the load by counting (the Lit reel's cold load reads 23,340 / 34,355 under it):

| Movie, cold | Calls worked out | Answered from kept | ms in calls | ms in the file's own `fn`s |
|---|---|---|---|---|
| Lit reel | 36,210,961 | 69,949 | 49,870 | 46,170 |
| muscles folio | 1,862,825 | 15,796 | 1,914 | 1,706 |

The skull's own `fn`s lead both: `fRh`, `fdp`, `pc`, `fw0`, `rwr`, `ryt`, `fw` and `chk`, each called 220,000 to 760,000 times on the Lit reel and 17,000 to 60,000 on the folio, and none answered from kept. On the Lit reel `fRh` is called 219,750 times, 12.5 times the folio's 17,569, where seven uses would be seven times: what the seven uses do not share is worked out again, and then some.

### Each kept `let` shared by what it reads, 2026-12-17

A use's kept `let`s were one table under one key: its filled program, every beat's value and its light. A use in another shot reads its own markers' times and may stand under its own light, so the Lit reel's seven skull uses made seven tables of the same values. Each kept `let`'s value is now kept in a cell of its own, keyed by what that `let` reads through everything it reaches (`Program.letReads`): the member, the holes it reads with their values, the beats it reads, the lists it reads and the light where it reads the light. The first use to ask works it out and any other asking at once waits. The scope's tokens, its time-reading `let`s and its kept `fn`s' answers and flat program, stay keyed as before, since they read the scope's own beats, light and program.

| Movie | Load, cold, first | `expand` | Load, cold, second | `expand` |
|---|---|---|---|---|
| Lit reel, before | 18,517 / 25,542 | 17,344 / 23,706 | 12,603 / 24,552 | 11,946 / 23,245 |
| Lit reel, after | 8,104 / 12,412 | 7,220 / 10,708 | 7,714 / 11,986 | 6,934 / 10,673 |
| muscles folio, after | 1,319 / 1,583 | 1,172 / 1,155 | | |

Processor time on the Lit reel's cold load halves. Its wall time read 6.1 to 8.1 s across runs. The folio, one use, is unchanged, as it should be. The warm load now takes 1,258 entries from the memory, the cells among them, so an edit that changes a use's beats or light still finds every `let` that does not read them.

The seven tables did not all come out the same. The skull's block reads `$brow_skin`, which the uses set to 0 and 1, so a `let` that reaches it is worked out once for each value. What is left of the expansion is not the kept pass: `--bingo-calls` still counts 19,236,256 calls worked out, led by the brow's `fn`s (`bwdA`, `bwd2`, `bwdL`, `bwfs`) and `fRh` at 55,762 calls, about three times the folio's. These are worked out per use outside the kept pass, which the next steps read.

### Two readings of the code

**`TextIDs` is a number handed out in the process.** `TextIDs` (`Sources/LivenKit/LoadMemory.swift`) gives each cast member text a load reads the next serial number the first time it is seen, and a later load continues the numbering where the memory left it. Every key that names a member is built from `<name>@<id>`. So an id is equal across loads only within one process, and nothing keyed by one can be read after a relaunch: the disk cache needs a digest of the text in its place.

**`workedOrder` visits every form, in every shot.** `Scene.workedOrder(_:at:)` calls `warmForms(at:)` and then `DrawOrder.frameOrder`, which asks a value of every framed member of every live stack, and a form with no `z` of its own is framed (`Scene.init`, where the depth order is built: `formPlaces[n] != nil && a.z == nil`). For a form the value is `formNear(n, at:)`, which works the form's `formDrawn` out wherever `framePose` gives a pose. Neither path asks whether the form's shot is the one on screen or whether the form is drawn at all, so at t = 0 of the Lit reel both build every other shot's skulls: the picture paints 362 surfaces of its own shot, but 316 were made for it. Making the picture build only what it draws means narrowing both.

### A picture builds only the forms it draws, 2026-12-17

`warmForms` and the draw order now take only the forms a picture at `t` draws (`Scene.drawsForm`): not another shot's, and not hidden. A form the picture does not draw takes no place of its own in the order, so nothing of it is lofted, sized or lifted to sort it. Each shot is warmed across the cores the first time a picture of it asks (`Scene.formsWarm`, one claim a shot). `liven timing --surfaces` lists the same forms. `ShotFormsTests` holds that a picture of one shot sizes none of another's meshes and is the same picture drawn first, after the other shot, or with the other shot empty.

| First picture, cold | Before | After |
|---|---|---|
| Lit reel, t = 0 | 14,068 ms (plan 13,958; 316 made) | 627 ms (plan 519; 162 made) |
| Lit reel, t = 9, after t = 0 | | 54 ms (plan 36; 0 made) |
| muscles folio, t = 0 | 1,429 ms | 1,432 ms |

The picture paints the same 362 surfaces either way. The folio has no shots, so it is unchanged.

### A use's kept `let`s in waves across the cores, 2026-12-17

A probe that timed each kept table on its thread found the kept pass at 5,767 ms of processor time over the three loads of the Lit reel's reading, 54 tables in all. Nearly all of it was the first skull table of each load: 2,755, 1,528 and 937 ms, each on one thread while the other uses waited on its cells. Its 543 kept `let`s are now worked out in waves (`Program.keptWaves`): each `let` one wave past the kept `let`s before it that it reaches, each wave across the load's workers (`Env.keptWorkers`). Every `let` finds in the table what one thread in order would have found, so the values are one thread's. `KeptWavesTests` holds the skull loaded on one worker and on eight to the same tables.

| Movie | Load, cold, first | `expand` | Load, cold, second | `expand` |
|---|---|---|---|---|
| Lit reel, before | 6,642 / 12,193 | 5,915 / 10,608 | 5,850 / 10,942 | 5,220 / 9,716 |
| Lit reel, after | 5,680 / 11,775 | 4,962 / 10,262 | 5,574 / 11,331 | 4,946 / 10,121 |
| muscles folio, before | 1,319 / 1,583 | 1,172 / 1,155 | | |
| muscles folio, after | 1,258 / 1,561 | 1,118 / 1,161 | | |

Two more readings of the Lit reel gave 5,747 and 5,751 ms for the first cold load, so the gain of about 0.9 s of wall time is steady. Processor time falls a little too, since fewer uses sit waiting. Kept.

### The kept pass through the flat program, 2026-12-17

Each kept `let` is now worked out first as the flat program (`Bingo.Compiled.keptLet`), on the load's `BingoCompiling` switch (`Env.compiles`), and on the tree only where that yields. The program is made once for a pass, from the scope with no kept values, and only when some `let` of the pass is not taken from a shared cell (`KeptPassProgram`). It reads each kept `let` from the table as it stands (`KeptPassHost`), so a `let` is never worked out twice. In this pass a list call yields rather than being folded when compiled. The first attempt folded them, and compiling then worked each list's chain of `let`s out on the tree from nothing: the load ran past five minutes, stuck on one thread building the program while every other worker waited on its lock. `KeptFlatTests` holds the flat tables equal to the tree's, on a small block and on the skull's uses.

| Movie | Load, cold, first | `expand` | Load, cold, second | `expand` |
|---|---|---|---|---|
| Lit reel, before | 5,680 / 11,775 | 4,962 / 10,262 | 5,574 / 11,331 | 4,946 / 10,121 |
| Lit reel, after | 3,704 / 9,090 | 2,993 / 7,594 | 3,503 / 8,557 | 2,891 / 7,375 |
| muscles folio, before | 1,258 / 1,561 | 1,118 / 1,161 | | |
| muscles folio, after | 625 / 895 | 485 / 499 | 482 / 565 | 436 / 452 |

A second reading of the Lit reel gave 3,679 ms for the first cold load. The flat pass takes about 2 s off the Lit reel's cold load and halves the folio's. Kept.

The arc was then replayed onto a base that had landed its own flat kept pass, which makes one flat program for a scope's kept table and works each `let` out through it in order (`Compiled.work`, `Compiled.keep`, `Compiled.seal`). That pass replaced this one: `keptLet`, `KeptPassProgram` and `KeptPassHost` are gone, and the shared cells and the waves now sit on the base's program. Each wave's routines are made before its `let`s are worked out at once, so no routine is made while another thread reads them (`Compiled.prepare`). On the reconciled tree, with the disk cache off, the Lit reel's first cold load reads 1,288 / 3,242 ms, `expand` 560 / 1,654.

### Occlusion in a cache on disk, 2026-12-17

A surface's open shares are now kept on disk as well as in memory (`DiskCache`, `SurfaceCache.open`), one file an entry under `~/Library/Caches/Liven/<build>/occlusion/`, named by a digest of its `OcclusionKey`. The command and the app turn it on; the tests, `./check-tests` and `./check-looks` do not. Read by `liven timing <movie> --at <t>`, run twice, each run a new process, with `LIVEN_DISK_CACHE` naming an empty folder before the first:

| Picture | First run | Relaunch |
|---|---|---|
| Lit reel, t = 37, the occlusion shot | 12,031 ms (plan 11,843); process 15.8 s wall, 174 s processor | 941 ms (plan 759); process 4.7 s wall, 14.7 s processor |
| muscles folio, t = 0 | 1,474 ms | 1,482 ms |

The occlusion shot's 146 casts are 3.2 MB on disk. The folio casts no occlusion, so it is unchanged. The Lit reel's first shot casts none either since its picture builds only what it draws, which is why the reading is taken in the occlusion shot.

### The kept `let`s in the cache on disk, 2026-12-17

Each kept `let` a cell shares is now kept on disk too (`KeptDisk`), one file a value under `~/Library/Caches/Liven/<build>/kept/`, named by the cell's key with the member written as its name and a digest of its text (`<name>#<digest>`) in place of the load's serial number for it (`TextIDs`), and by a digest of the load's context (`LoadContext`) and whether the member is drawn alone. A value is written as a tag byte and its numbers' bits, a word as its bytes and a list as its items. A failed `let` is never written; a broken entry is worked out again. Read the same way as occlusion, a new cache folder before the first run:

| Reading | No cache (`off`) | Cache filled |
|---|---|---|
| Lit reel, t = 37, the occlusion shot, relaunch | | 946 ms (plan 772); process 4.45 s wall, 14.6 s processor |
| Lit reel, cold load | 3,731 / 9,177; `expand` 2,976 / 7,572 | 3,485 / 9,111; `expand` 2,724 / 7,497 |
| muscles folio, cold load | 660 / 989; `expand` 487 / 500 | 592–681 / 1,045–1,154; `expand` 415–505 / 549–644 |

After a first run the Lit reel's cache holds 1,185 kept values (4.8 MB) beside the 146 casts (3.2 MB). The kept tables on disk buy little: sharing each kept `let`, the waves and the flat pass had already cut the kept pass to a small share of the load. With `--bingo-calls` the two loads work out the same 13.47 million calls; 7.5 s of `expand`'s processor time is in the member's own `fn`s that sample its meshes' grids at load (`fn bwst` alone 5.5 s whole, through `bwstd`, `bwfs` and `bwfr`), which no kept `let` holds. That sampling, not the kept tables, is what a relaunch of the Lit reel still pays for.

### The end, 2026-12-17

`liven timing <movie> --load`, wall and then processor milliseconds, with no cache on disk (`LIVEN_DISK_CACHE=off`), then filling a new cache, then reopened from it, each a new process:

| Movie | Load, cold, first | `expand` | `build` | `sweep` |
|---|---|---|---|---|
| Lit reel, before the arc | 18,517 / 25,542 | 17,344 / 23,706 | 268 / 618 | 889 / 1,195 |
| Lit reel, no cache | 3,735 / 9,162 | 2,976 / 7,528 | 234 / 582 | 514 / 1,030 |
| Lit reel, filling the cache | 3,695 / 9,346 | 2,950 / 7,758 | 230 / 566 | 504 / 998 |
| Lit reel, reopened from it | 3,412 / 8,981 | 2,673 / 7,398 | 227 / 566 | 500 / 993 |
| muscles folio, before the arc | 1,234 / 1,491 | 1,094 / 1,090 | 119 / 345 | 12 / 47 |
| muscles folio, no cache | 645 / 978 | 470 / 483 | 153 / 437 | 12 / 48 |
| muscles folio, filling the cache | 673 / 1,152 | 498 / 631 | 154 / 464 | 12 / 48 |
| muscles folio, reopened from it | 575 / 1,026 | 402 / 533 | 153 / 437 | 12 / 47 |

The first picture, `liven timing <movie> --at <t>`, each a new process:

| Picture | Before the arc | No cache | Reopened from the cache |
|---|---|---|---|
| Lit reel, t = 0 | 14,776 ms | 684 ms | 672 ms |
| Lit reel, t = 37, the occlusion shot | | 13,028 ms | 950 ms |
| muscles folio, t = 0 | 1,429 ms | 1,476 ms | 1,480 ms |

So the Lit reel is about 4.4 s from a cold process to its first picture where it was about 33 s, 3.7 s of load and 0.7 s of picture, and its occlusion shot about 4.4 s on a reopen where it is 16.8 s without the cache. The folio's load halves; its picture, which builds the 308 surfaces of its one skull and casts no occlusion, is where it was, and is the next thing to read for it. What a reopen of either still pays for is the member's own `fn`s sampling its meshes' grids in `expand`, which no cache holds.

**The cache's size.** After opening every creature movie, the Lit reel at each of its ten shots, the skull notebook's folios but the index, `notebooks/nose/12-six-settings.liven`, `reels/skull-bench.liven` and `spikes/target-frames/individual.liven`, the cache held 45,137 files: 44,991 kept values of 25 MB and 146 casts of occlusion of 3 MB. On disk they took 180 MB, since a kept value is a few hundred bytes and each file takes a 4 KB block. The cap counted bytes, so a cap of 2 GB would have let the folder take some seven times that on disk; it now counts each entry's blocks (`DiskCache`, `DiskCacheTests.testSmallEntriesAreCountedByTheirBlocks`). At 180 MB for a day's opening of the creature work, 2 GB holds about ten such days' new entries before the oldest go, and every movie reopened in that time keeps its own; an edit to a skull's param writes new values only for the `let`s that read it. Thirty days unused holds up the same way: a movie set aside a month is worked out again once, at the cost of the "no cache" row above. Both stand as set.

## Bingo never slower

The verdict below is the table to beat. `just bench-bingo` runs the bench head against the merge-base with main and exits 1 on any row past its mark, and `CLAUDE.md` makes it the rule for every change to a `Bingo*.swift`: a row past its mark is fixed or named here, with its reading and its cause, as `template fill` and `flat formula` are.

`bingo-runtime` (`60b8b93c`) let Bingo take work of any size: no count held to a number in code, a loop at no depth for a run of one operator and a written list, a stop at every loop's back edge, packed lists. The rule this section holds is that Bingo is never slower than it was before that arc, at `75604be2`, on any path the arc touched. It is read by `Scripts/bench-bingo.sh [base]`, which builds the base and the head, compiles the head's `liven bingo --bench` into the base so both run the same workloads, and runs base, head, base, head in each of three rounds: each workload's processor ns per operation, the least of its runs; a cold `liven timing --load` of every example and the target movie; and `liven check` on the target, its user and system time. A row's mark is its own gap between the base's two runs, never less than the gap nine rows in ten of its unit stay within.

### The first run, 2026-12-18, `75604be2` against `664e5eccd`

The mark was 3.8% for the workloads and 4.5% for the loads. Fourteen workloads read past it; every load, the target's among them, reads level or faster (head/base 0.91 to 1.03, the target 1.029 inside its own mark of 1.045).

| Workload | Base | Head | Head/base | Base/base |
|---|---|---|---|---|
| point index | 672 ns | 972 ns | 1.446 | 1.012 |
| list mixed | 3,113 ns | 4,293 ns | 1.379 | 1.001 |
| list points | 2,637 ns | 3,507 ns | 1.330 | 1.019 |
| list index | 742 ns | 982 ns | 1.323 | 1.005 |
| list numbers | 3,780 ns | 4,922 ns | 1.302 | 1.038 |
| written list | 428 ns | 541 ns | 1.263 | 1.009 |
| sum under 64 | 3,152 ns | 3,971 ns | 1.260 | 1.017 |
| template fill | 5,648 ns | 6,713 ns | 1.189 | 1.038 |
| tree numbers | 1,121 ns | 1,308 ns | 1.166 | 1.014 |
| tree points | 750 ns | 861 ns | 1.148 | 1.024 |
| flat loop | 3,510 ns | 3,949 ns | 1.125 | 1.017 |
| parse | 11,544 ns | 12,470 ns | 1.080 | 1.014 |
| list item | 386 ns | 409 ns | 1.059 | 1.026 |
| flat formula | 353 ns | 372 ns | 1.056 | 1.023 |
| bare loop | 1,383 ns | 1,385 ns | 1.001 | 1.019 |
| kept answers 1 | 335 ns | 344 ns | 1.025 | 1.009 |
| kept answers 8 | 3,292 ns | 4,786 ns | 1.454 | 1.475 |
| sum over 64 | 14,293 ns | 5,816 ns | 0.407 | 1.008 |
| fn with sum 64 | 193,938 ns | 39,378 ns | 0.203 | 1.015 |

| Load | Base | Head | Head/base |
|---|---|---|---|
| the target, `liven timing --load` cold | 16,011 ms | 16,483 ms | 1.029 |
| the target, `liven check` | 17,438 ms | 17,756 ms | 1.018 |
| the 41 examples | 34 to 469 ms | 32 to 465 ms | 0.91 to 1.00 |

What it says. The tree's paths are slower where the arc touched them: indexing and lists most (30 to 45%), a `sum` under the old flat-loop floor and a written list by a quarter, a plain tree formula and a template's fill by 15 to 19%, a parse by 8%. Each is a cost per operation the arc added on every call, a stop check, a depth check or a boxed path where a packed one stood, and none is large enough to move a load, which is why the loads read level. The flat program is slower only in its `sum` loop (12%) and its plain formula (6%); the bare form is unchanged. A `sum` past 64, and a `fn` that runs one, are two and five times faster, the loop at no depth the arc gave them. `kept answers 8` cannot hold a line: its base read 4.9 times apart from itself in the head-against-head run and 1.5 times here, eight threads contending for the token's one table, so it is read as a cost to remove, not a row to compare. `liven check` on the target costs 7.7% more processor time than its cold load on the head and 8.9% on the base: inside the 10% the brief allows on this run, by less than the noise.

### `liven check` against a plain load, 2026-12-18, on `25b9ac79`

`liven check` on the target, its whole process's user and system time, against `liven timing --load`'s cold load, six runs of each on one Mac with the disk cache off: `check` 16,930 to 18,770 ms, median 18,000; the cold load 16,511 to 17,405 ms, median 16,940. `check` costs 6.3% more, inside the 10% the brief allows. Where the rest goes, by samples of three whole `check` runs: the summary, `drawing.summary` on the main thread, about 560 ms, 370 of them `BingoLint`'s notes, which work each file's `fn` out on sample values; timing each formula in the sweep about 175 ms, nearly all of it the two `clock_gettime_nsec_np` reads; and the process's start and exit the rest. The same build with formula timing turned off reads 0 to 500 ms faster, within its noise. Keying the sweep's times by the formula's number, so no place string is built or hashed as each is worked out, read 170 samples in the timing against 179 before, which is no change, and was taken out.

### The verdict, 2026-12-18, `75604be2` against the pass

Run on a quiet Mac; an earlier run beside other work read the target's cold load 1.128 against a mark of 1.118 and is set aside. The mark was 2.7% for the workloads and 2.9% for the loads. Every load reads level or faster: the 41 examples 0.917 to 1.000, the target's cold load 1.004 and `liven check` on it 1.012. One workload reads past its mark, and one beside it reads on it.

| Workload | Base | Head | Head/base | Base/base |
|---|---|---|---|---|
| parse | 11,583 ns | 11,694 ns | 1.010 | 1.001 |
| template fill | 5,733 ns | 6,048 ns | 1.055 | 1.038 |
| tree numbers | 1,114 ns | 680 ns | 0.611 | 1.007 |
| tree points | 767 ns | 526 ns | 0.685 | 1.006 |
| point index | 677 ns | 469 ns | 0.693 | 1.011 |
| written list | 430 ns | 362 ns | 0.842 | 1.003 |
| list index | 735 ns | 714 ns | 0.971 | 1.002 |
| list item | 388 ns | 377 ns | 0.973 | 1.011 |
| list numbers | 3,910 ns | 1,509 ns | 0.386 | 1.012 |
| list points | 2,607 ns | 1,553 ns | 0.596 | 1.003 |
| list mixed | 3,167 ns | 2,877 ns | 0.908 | 1.004 |
| sum under 64 | 3,121 ns | 1,170 ns | 0.375 | 1.001 |
| sum over 64 | 14,076 ns | 5,877 ns | 0.418 | 1.027 |
| fn with sum 64 | 199,809 ns | 38,604 ns | 0.193 | 1.002 |
| flat formula | 367 ns | 374 ns | 1.021 | 1.012 |
| flat loop | 3,748 ns | 3,666 ns | 0.978 | 1.019 |
| bare loop | 1,401 ns | 1,370 ns | 0.978 | 1.008 |
| kept answers 1 | 340 ns | 344 ns | 1.013 | 1.001 |
| kept answers 8 | 5,043 ns | 5,017 ns | 0.995 | 1.003 |

`flat loop` read 1.05 to 1.09 on every run before the verdict, all of it the load's stop: a count of turns kept in the flat routine and read on each turn's back edge. With nothing read per turn the row read 0.973; reading the stop off the index each turn read 1.226, the index's conversion dearer than the count. The stop is now folded into the loop's test: each turn compares its index with a limit, the lesser of the count and the turns left before the stop is read, as it compared with the count before, and the turns are charged to the row only where a stretch ends, so loops nested in one another still count together.

`template fill` and `flat formula` are named, not inside the line. Across the five runs of this pass they read 1.019 to 1.055 and 1.021 to 1.056, sometimes past a mark of 2.7 to 5% and sometimes inside it; read alone, `flat formula` runs 353 to 374 ns on the base and 369 to 397 on the head, and 365 against 365 over 400 runs each. Each is one short formula worked out whole, with no loop and no list, and its cost is a few nanoseconds fixed on each call: a value's `.list` now holds a `Bingo.List`, its storage and its wanted count, where it held an array, so every copy and release of a value in a register goes through a larger outlined copy (39 samples of it on the head against 24 on the base), and an evaluation's `Context.Held` carries the lazily made loop program. Taking it out means holding a list as one reference again, which the packed lists this arc keeps were built on; at about 10 to 20 ns on a 360 ns formula and 300 on a 6,000 ns fill, no load reads it.

`kept answers 8` read past its mark once, on 2026-12-21, at `3f0a9bb7` against `e84465a0`: 4,834 ns against a base of 3,313, head/base 1.459 against a mark of 1.442 that its own base against itself had set. It is eight threads working out one kept `fn`'s answers through one shared table, and nothing under it changed between the two commits. Its base readings that sitting ran from 3,313 to 5,220 ns, on a Mac at a load average of 8 to 10, and the median the gate compared was the one fast sitting. Read alone after, three times each, alternating, base 5,051 to 5,107 ns and head 5,035 to 5,121.

## Bingo across the cores

A movie's `frame` formulas are swept across the workers when it is read, and on several movies twelve workers bought little, nothing, or less than one: one `ago` or a simulation put the whole sweep on one thread, and where it did split, the flat program and the tree spent their time on the same reference counts. This section holds the readings of the arc that removed what it could, one table a change, read by `just bench-cores` (`Scripts/bench-cores.sh`).

The bench builds this checkout's `liven` as `./check-looks` does, the debug configuration with `-O` in `.build/incremental`, and for each of eight fixed movies runs `liven timing <movie> --load` at 1 and at 12 workers, five runs each with `LIVEN_DISK_CACHE=off`, reading the first cold load of each run. Each number is the median of its five, taken on its own. `speedup` is the sweep's wall time at 1 worker over at 12; `inflation` is its processor time at 12 over at 1, near 1 where the work costs what it cost on one thread and well above where threads pay for one another. `load` is the whole cold load's wall time, which the `build` phase, not Bingo, dominates on `individual` and `naturalistic`. The movies: `ground`, `jaunt-moves`, `jaunt-behaviors` and `naturalistic`, where the sweep was held back; `motion` and `materials`, simulated, which should not move; `beads`, the smallest movie with `ago`; and the target movie. A whole run takes about ten minutes; run it alone.

### The baseline, 2026-12-20, `90316c82`

On the untouched engine, an Apple M4 Max (`Mac16,5`) with 12 performance cores. ms.

| Movie | load, 1 | load, 12 | sweep, 1 | sweep, 12 | speedup | inflation |
|---|---|---|---|---|---|---|
| `reels/ground.liven` | 4,717 | 1,671 | 4,631 / 4,599 | 1,575 / 13,259 | 2.94× | 2.88× |
| `reels/jaunt-moves.liven` | 6,519 | 3,127 | 5,586 / 5,499 | 2,591 / 6,697 | 2.16× | 1.22× |
| `reels/jaunt-behaviors.liven` | 3,258 | 3,268 | 3,159 / 3,154 | 3,175 / 3,169 | 0.99× | 1.00× |
| `reels/naturalistic.liven` | 1,229 | 1,391 | 389 / 385 | 529 / 5,963 | 0.74× | 15.49× |
| `reels/motion.liven` | 609 | 598 | 530 / 526 | 529 / 523 | 1.00× | 0.99× |
| `reels/materials.liven` | 347 | 344 | 281 / 281 | 284 / 282 | 0.99× | 1.00× |
| `Examples/beads.liven` | 53 | 51 | 14 / 14 | 14 / 14 | 1.00× | 1.00× |
| `spikes/target-frames/individual.liven` | 10,247 | 4,506 | 1,605 / 1,603 | 1,087 / 2,505 | 1.48× | 1.56× |

What it says. `jaunt-behaviors`, `beads`, `motion` and `materials` sweep on one thread (speedup and inflation both 1): the first two for their `ago`, the last two for their simulation. `ground` splits but spends 2.9 times the processor time doing it, so twelve workers buy 2.9×. `naturalistic` is slower on twelve workers than on one, at 15 times the processor time, the flat program's retains. `jaunt-moves` splits with little inflation but gains only 2.2×.

### The sweep split under moments and a simulation, `01451784` and its change

`Scene.sweepFrames` split its frames across the workers only where the movie held no `ago` or `at_time` and no simulation. It now splits wherever there are enough thing-frames, each chunk and each part of the first frame keeping its moments in a `MomentMemo` of its own. A simulation is safe to read this way: its store is read under `storeLock`, and a checkpointed segment is re-stepped by whichever reader asks, on its own stack, and kept under the lock, the path frames painted on several threads at once already take. `LoadSplitTests` holds one worker and many to the same sweep over `beads`, over lags of one frame and of most of a movie, and over a simulation whose store keeps checkpoints.

| Movie | load, 1 | load, 12 | sweep, 1 | sweep, 12 | speedup | inflation |
|---|---|---|---|---|---|---|
| `reels/ground.liven` | 4,726 | 1,397 | 4,639 / 4,619 | 1,312 / 12,731 | 3.54× | 2.76× |
| `reels/jaunt-moves.liven` | 6,431 | 3,147 | 5,489 / 5,463 | 2,612 / 6,779 | 2.10× | 1.24× |
| `reels/jaunt-behaviors.liven` | 3,326 | 1,548 | 3,221 / 3,205 | 1,451 / 5,299 | 2.22× | 1.65× |
| `reels/naturalistic.liven` | 1,222 | 1,454 | 382 / 381 | 598 / 6,889 | 0.64× | 18.08× |
| `reels/motion.liven` | 594 | 586 | 523 / 522 | 521 / 520 | 1.00× | 1.00× |
| `reels/materials.liven` | 347 | 327 | 283 / 282 | 268 / 629 | 1.06× | 2.23× |
| `Examples/beads.liven` | 48 | 48 | 14 / 14 | 14 / 14 | 1.00× | 1.00× |
| `spikes/target-frames/individual.liven` | 10,497 | 4,312 | 1,605 / 1,602 | 1,067 / 2,464 | 1.50× | 1.54× |

What it moved. `jaunt-behaviors`, held to one thread by the built-in `follow` behavior's `ago`, now loads in 1,548 ms on twelve workers against 3,268 at the baseline, the sweep 2.2× faster. Its inflation of 1.65 is what the chunks pay to look back past their own first frames, and the retains the later steps take up; it is far less than the split gives back, so the chunks are not made to overlap and the split takes no floor of its own. `materials` now splits but gains nothing (268 ms against 284), its sweep the bake's own steps, and spends 350 ms more processor time doing it. `motion` does not split: its sweep phase is its bake. `beads` is under `Scene.sweepFloor` and still sweeps on one thread, so the look-back's cost is read from `jaunt-behaviors` instead. `ground`, `jaunt-moves`, `naturalistic` and `individual` hold no moment and no simulation and read as before, within the Mac's noise.

### A flat row reads a kept list through its own copy, `a833e473` and its change

Where the retains were. A sample of `naturalistic`'s load on twelve workers put 8,700 of its busy samples in `swift_retain` and `swift_release`, nearly all at four places in `Bingo.Compiled.Row.exec`. Disassembled, they are not the routine's arrays, as the brief guessed, but the payload of a kept `let` that holds a list: `.letValue` copied it out of the program's `keptValues`, which every thread reads, into a register, `.index` copied it again to take one item, and each register written over released it. Twelve threads counting one buffer's references up and down at once wait on one another for every count. A row now copies such a list into storage of its own the first time it reads it (`List.owned`, `Row.ownLists`) and reads that copy from then on, so its counts touch its own buffer alone; a kept value never changes once the program is shared, so the copy is never stale. A second sample finds no retain in `exec` worth counting.

| Movie | load, 1 | load, 12 | sweep, 1 | sweep, 12 | speedup | inflation |
|---|---|---|---|---|---|---|
| `reels/ground.liven` | 4,714 | 1,244 | 4,625 / 4,617 | 1,164 / 12,482 | 3.97× | 2.70× |
| `reels/jaunt-moves.liven` | 6,471 | 3,151 | 5,518 / 5,509 | 2,617 / 6,764 | 2.11× | 1.23× |
| `reels/jaunt-behaviors.liven` | 3,357 | 1,577 | 3,252 / 3,245 | 1,479 / 5,377 | 2.20× | 1.66× |
| `reels/naturalistic.liven` | 1,258 | 954 | 387 / 386 | 102 / 1,015 | 3.79× | 2.63× |
| `reels/motion.liven` | 603 | 596 | 529 / 527 | 529 / 527 | 1.00× | 1.00× |
| `reels/materials.liven` | 348 | 327 | 284 / 283 | 268 / 627 | 1.06× | 2.22× |
| `Examples/beads.liven` | 51 | 50 | 14 / 14 | 14 / 14 | 1.00× | 1.00× |
| `spikes/target-frames/individual.liven` | 10,531 | 4,354 | 1,641 / 1,637 | 1,082 / 2,441 | 1.52× | 1.49× |

What it moved. `naturalistic`'s sweep on twelve workers went from 598 ms and 6,889 ms of processor time to 102 and 1,015, its inflation from 18.1 to 2.6, and the split is now 3.8× faster than one thread where it was slower; its load on twelve is 954 ms against 1,454. The other movies read no kept list from a flat row in their sweep and read as before, within the Mac's noise: `ground`'s inflation is the tree's copies, which the next step takes up.

### Formulas and scopes read in place, and the sweep's locks gone, `800b6649`

Where the time went. A sample of `ground` on twelve workers put most of its busy samples in retains and releases called from copies of `Bingo.Kept` (a formula: its text, tree, scope, path and more) and of `Bingo.Scope` (some twenty shared tables), each copy counting every one of its references up and down; `jaunt-moves` added a lock, about 1,000 samples waiting on the one `NSLock` of `SpeedSamples`, the velocities `carry` and `accel` read, with `Scene.label` scanning every name for a refusal that never came. What changed:

- A kept formula holds its scope in one box made when it is kept (`Kept.held`), and the evaluator carries the frame on its `Context` (`Context.now`), so no working out copies a scope; it reads the frame's fields in place rather than copying the frame and its closures for each name.
- `Scene.runChain` reads each link where it stands, through a `borrowing` parameter, and the actor through a pointer; the closures the tree needs capture those pointers, valid until it returns, which `Bingo.Now` and `runChain` state.
- Each thing keeps its chains in the order a frame works them out (`Actor.frameOrder`), so a frame looks no key up by name.
- `SpeedSamples` and `RestBoxes` are a `StripedTable`, 64 cache-line stripes each an `os_unfair_lock` and a table in memory of its own; a thing's name is looked up only for a refusal; `ownTime` allocates nothing.
- `Cores.each` claims its next index by one atomic add (`Synchronization`'s `Atomic`, which made macOS 15 the requirement) and both it and `Cores.chunks` write results into slots of their own with no lock; the sweep deals its frames in four pieces a worker where the movie reads no other moment, since a movie of shots works unevenly along its time, and one a worker where it does, since each piece works its look-backs out again.

| Movie | load, 1 | load, 12 | sweep, 1 | sweep, 12 | speedup | inflation |
|---|---|---|---|---|---|---|
| `reels/ground.liven` | 2,663 | 636 | 2,577 / 2,573 | 558 / 5,339 | 4.62× | 2.08× |
| `reels/jaunt-moves.liven` | 4,766 | 1,733 | 3,959 / 3,949 | 1,270 / 5,156 | 3.12× | 1.31× |
| `reels/jaunt-behaviors.liven` | 2,643 | 1,123 | 2,541 / 2,537 | 1,031 / 3,517 | 2.46× | 1.39× |
| `reels/naturalistic.liven` | 1,163 | 937 | 308 / 307 | 92 / 877 | 3.35× | 2.86× |
| `reels/motion.liven` | 544 | 536 | 473 / 472 | 472 / 471 | 1.00× | 1.00× |
| `reels/materials.liven` | 285 | 289 | 222 / 221 | 230 / 584 | 0.97× | 2.64× |
| `Examples/beads.liven` | 44 | 43 | 8 / 8 | 8 / 8 | 1.00× | 1.00× |
| `spikes/target-frames/individual.liven` | 9,426 | 3,541 | 1,181 / 1,179 | 747 / 1,532 | 1.58× | 1.30× |

What it moved. `ground` loads on twelve workers in 636 ms against 1,244, its sweep 558 ms against 1,164 and its processor time 5,339 against 12,482, and on one worker in 2,577 against 4,625: the copies cost one thread as well as twelve. `jaunt-moves` loads on twelve in 1,733 ms against 3,151, its sweep 3.1× faster than one thread where it was 2.1×. `jaunt-behaviors`, `naturalistic` and `individual` are faster on one worker and on twelve. What remains for `ground`'s inflation of 2.08 is the tree evaluator retaining the shared nodes of the formulas it walks, copies of `Scene.Actor` as a thing is posed, a pose's per-key values in a dictionary by name, and the hasher's cost on every lookup by symbol, which a later brief takes up.

### The slow-formula clock, not taken

What was asked. `liven check` reads the thread's processor time around every `frame` formula it works out, for its note of formulas past 250 ms; the brief's sample put a few percent of `ground`'s busy samples in that read, and asked for it once around a thing's chain of formulas unless the note lost its place and text by it.

Why it was not taken. Nearly every chain is one link, a thing's own formula for one key, so a read around the chain is a read around the formula and saves nothing; a read once around a whole thing, all its keys, would save the reads but leave the note able to name the thing alone, not the formula that was slow or its text, which is the note's whole use. Two other ways were tried and measured no gain: keying the tally by the formula rather than by its place's text, and by the formula's address read with no retain. The clock reads only under `liven check`, never in a load the app or `liven timing` makes, so the bench of the cores is untouched by it.

What it costs. `liven check reels/ground.liven`, three runs each, on `800b6649` and on the same with the read taken out:

| Build | wall s | user s | sys s |
|---|---|---|---|
| as it is | 4.29 / 3.90 / 3.90 | 8.00 / 8.45 / 8.13 | 2.16 / 2.15 / 2.12 |
| no formula clock | 3.91 / 3.89 / 3.84 | 7.45 / 7.44 / 7.47 | 2.03 / 2.00 / 1.97 |

About 0.9 s of processor time with the system's, under a tenth of the whole, and none of the wall time the first run's start does not account for, a cost of `liven check` alone, kept for the note.

### The gain held by a test of processor time

`SweepProcessorTests` loads two small movies on one worker and on eight, each sweep far past the floor that splits it, and bounds the processor time of the eight at six times the one's, by `cpuSeconds`, the least of three loads each. `flat` sweeps a cast member's formulas on the flat program, each reading a kept list sixty-four times as `naturalistic`'s skins read theirs; `tree` sweeps the movie's own cheap formulas on the tree, five a thing, as `ground`'s are. The same tests run on the engine at the baseline, by a probe that put back every source this arc changed:

| Fixture | fixed: one / eight, s | ratio | baseline: one / eight, s | ratio |
|---|---|---|---|---|
| `flat` | 0.323 / 0.441 | 1.36 | 0.447 / 6.838 | 15.28 |
| `tree` | 0.156 / 0.407 | 2.61 | 0.352 / 1.009 | 2.87 |

What it guards. `flat` fails at the baseline by more than twice its bound and passes on the fixed engine with four times its reading to spare, so the retains of a shared kept list cannot come back unseen. `tree` does not fail at the baseline: the tree's copies cost one worker as much as eight, so what this arc took out of it shows in the time of each, 0.35 s down to 0.16 s on one worker, and hardly in their ratio. It guards against the tree's cost growing by its kind across workers, not against its copies coming back, which a bound on one worker's time in a test cannot hold on a busy Mac; the bench reads that.

### Bingo never slower, and what it found

`just bench-bingo` against the merge-base, `90316c82`, run alone, first read thirteen rows slower. Three were loads of examples the sweep now split, read in processor time: `behaviors-physics` 76 ms against 210, `flock` 461 against 683 and `behaviors` 288 against 534. Ten were micro workloads on one thread, `flat loop` 25% slower and the rest 4 to 12%. Each was found and all but one mended:

- **A simulated thing posed by a formula.** `flock`'s boids are tilted by `vel` of themselves, and each such read copies the simulation's store under `storeLock`, so twelve workers waited on one lock and the same buffers' counts (a sample put most of the split's samples in `__psynch_mutexwait` and `__ulock_wait` under `simulatedVelocity` and `simulatedPlace`), spending 2.4 times the processor time for no wall time. The sweep now keeps to one thread where a thing it poses is simulated, and splits as before where the simulation stands beside the things its formulas pose, as in `jaunt-behaviors`, whose split holds its 2.4×. `materials` still splits for nothing, its formulas reading simulated things they do not pose; it is a reel and no gate's row.
- **A kept `let` read on the flat program.** The row's own copies of kept lists were held in a Swift array on the row, checked at every `.letValue`, and every kept read went through a function that took and gave back the value. They are now in storage of the row's own, as its registers are, and a kept number moves straight into its register, the list path alone out of line; `flat loop` reads as the base does.
- **A box made for every evaluation.** `Context.Held`, made once each time a formula is worked out on the tree, carried an `NSLock` for the flat program a loop may make, an object allocated and freed with every box. It is a `Mutex`, held inline.

The second run, the same way:

| Row | base | this arc | ratio | mark |
|---|---|---|---|---|
| `flat loop` | 3,384 ns | 3,687 ns | 1.090 | 1.157 |
| `list item` | 378.5 ns | 400.1 ns | 1.057 | 1.071 |
| `tree points` | 524.7 ns | 555.0 ns | 1.058 | 1.071 |
| load `Examples/flock.liven` | 475 ms | 279 ms | 0.587 | 1.033 |
| load `Examples/behaviors-physics.liven` | 76 ms | 59 ms | 0.776 | 1.033 |
| load `Examples/behaviors.liven` | 290 ms | 529 ms | 1.824 | 1.033, **slower** |
| load `spikes/target-frames/individual.liven` | 16,429 ms | 13,787 ms | 0.839 | 1.033 |
| check `spikes/target-frames/individual.liven` | 17,588 ms | 14,923 ms | 0.848 | 1.033 |

Every other row reads within its mark. **Named: `behaviors`.** Its processor time rose from 290 ms to 529 because its sweep now splits under the built-in `follow` behavior's `ago`, each piece working out again the moments it looks back to; its load's wall time fell from 281 ms to 108 on twelve workers. It is the trade the arc set out to make, the cost the brief's second question settled on. The gate then read processor time alone; since the arc after it, Bingo's fast paths, it reads a load's wall time and prints its processor time beside it, ungated, so `behaviors` reads as the gain it is (109 ms wall beside 528 ms processor on `880e7af7`).

**The audit's run, on `1f9013f4`.** The audit gave a loop the tree hands the flat program the frame it was met in, which the arc had left behind on the scope when the frame moved onto the context, so a loop in a `frame` formula that reads the scene runs flat again rather than yielding to the tree; it tried a lock-free box for the loop program and took it out, since every loop row read 5 to 21% slower with it (`fn with sum 64` 1.21 against the arc's last commit) and level without it. `just bench-bingo` against the merge-base then read four rows past their marks:

| Row | base | this arc | ratio | mark |
|---|---|---|---|---|
| `written list` | 379.0 ns | 397.9 ns | 1.050 | 1.048 |
| `list item` | 371.1 ns | 400.4 ns | 1.079 | 1.048 |
| `flat loop` | 3,404 ns | 3,756 ns | 1.103 | 1.063 |
| load `Examples/behaviors.liven` | 289 ms | 524 ms | 1.813 | 1.029 |

**Named: `written list`, `list item` and `flat loop`.** Each read the same in the arc's own second run above (`list item` 1.057, `flat loop` 1.090), within that run's wider marks, and none moved with the audit's rounds (against `7bee5a15`, on the tree the audit landed, they read 0.971, 1.009 and 0.982 on a mark of 1.049). Their causes were located by the next arc, "Bingo's fast paths", under "The context copied for every call": `flat loop` and `written list` read level with `90316c82` when sampled against it (0.995 and 1.049 on a mark of 1.063), so the branch at `.letValue` costs nothing a run can read; `list item`, 1.106, spent its 30 ns in making the context, which carries the frame beside its box, and in freeing the box, and the step that took the context's copies out of every call put it at 0.879 of `880e7af7`, under `90316c82` too.

### Before against after

`just bench-cores` at the baseline and on the arc's last tree, the same Mac. ms; the sweep as wall / processor.

| Movie | load, 12, before | load, 12, after | sweep, 1, before | sweep, 1, after | sweep, 12, before | sweep, 12, after | speedup, before → after | inflation, before → after |
|---|---|---|---|---|---|---|---|---|
| `reels/ground.liven` | 1,671 | 657 | 4,631 / 4,599 | 2,628 / 2,624 | 1,575 / 13,259 | 577 / 5,510 | 2.94× → 4.55× | 2.88 → 2.10 |
| `reels/jaunt-moves.liven` | 3,127 | 1,713 | 5,586 / 5,499 | 3,906 / 3,898 | 2,591 / 6,697 | 1,263 / 5,121 | 2.16× → 3.09× | 1.22 → 1.31 |
| `reels/jaunt-behaviors.liven` | 3,268 | 1,128 | 3,159 / 3,154 | 2,508 / 2,500 | 3,175 / 3,169 | 1,036 / 3,505 | 0.99× → 2.42× | 1.00 → 1.40 |
| `reels/naturalistic.liven` | 1,391 | 942 | 389 / 385 | 308 / 307 | 529 / 5,963 | 89 / 861 | 0.74× → 3.46× | 15.49 → 2.80 |
| `reels/motion.liven` | 598 | 533 | 530 / 526 | 469 / 468 | 529 / 523 | 469 / 469 | 1.00× → 1.00× | 0.99 → 1.00 |
| `reels/materials.liven` | 344 | 286 | 281 / 281 | 221 / 221 | 284 / 282 | 227 / 580 | 0.99× → 0.97× | 1.00 → 2.62 |
| `Examples/beads.liven` | 51 | 43 | 14 / 14 | 8 / 7 | 14 / 14 | 7 / 7 | 1.00× → 1.14× | 1.00 → 1.00 |
| `spikes/target-frames/individual.liven` | 4,506 | 3,552 | 1,605 / 1,603 | 1,171 / 1,167 | 1,087 / 2,505 | 738 / 1,505 | 1.48× → 1.59× | 1.56 → 1.29 |

What each change moved, and what it left alone:

- **The sweep split under moments.** `jaunt-behaviors`, held to one thread by `follow`'s `ago`, loads on twelve workers in 1,128 ms against 3,268. A simulated movie splits only where its formulas pose no simulated thing: `motion`, `flock` and `behaviors-physics` sweep on one thread as before, and `materials` splits for nothing, at 2.6 times the processor time. `beads` stays under the sweep's floor.
- **The flat program's own copies of kept lists.** `naturalistic`'s sweep on twelve workers fell from 529 ms and 5,963 of processor time to 89 and 861; twelve workers went from slower than one to 3.5 times faster. Movies that read no kept list on the flat program were not moved by it.
- **Formulas and scopes read in place, the frame chains in order, the sweep's locks and copies gone.** `ground` sweeps in 577 ms on twelve workers against 1,575, and in 2,628 on one against 4,631: the copies cost one thread as well as twelve. `jaunt-moves` loads on twelve in 1,713 ms against 3,127, and the target movie in 3,552 against 4,506. What remains of `ground`'s inflation of 2.1 is the tree's retains of the shared nodes it walks, copies of `Scene.Actor` as a thing is posed, a pose's values by name and the hasher, left for a later brief.
- **The profile's clock.** Not taken: a read around a chain is a read around a formula, and the note needs the formula; it costs `liven check` alone.
- **The test.** `SweepProcessorTests` holds the flat program's gain; the tree's shows in one worker's time, which the bench reads.

## Bingo's fast paths

The arc that follows "Bingo across the cores" takes up what its last samples still showed on the load's fast paths: retains of shared objects, copies, hashing, allocation and locks. Wall time is the metric: a change is taken where it lowers the sweep's wall time on twelve workers or on one, on any movie of the bench, and raises neither on another past the run's noise. Inflation says where to look. Each change is read by `just bench-cores` and written here.

### The baseline, 2026-12-20, `880e7af7`

The engine as `bingo-across-cores` left it, on the same Mac. ms; the sweep as wall / processor.

| Movie | load, 1 | load, 12 | sweep, 1 | sweep, 12 | speedup | inflation |
|---|---|---|---|---|---|---|
| `reels/ground.liven` | 2,644 | 627 | 2,561 / 2,558 | 551 / 5,250 | 4.65× | 2.05× |
| `reels/jaunt-moves.liven` | 4,752 | 1,723 | 3,950 / 3,928 | 1,270 / 5,129 | 3.11× | 1.31× |
| `reels/jaunt-behaviors.liven` | 2,618 | 1,135 | 2,514 / 2,506 | 1,043 / 3,518 | 2.41× | 1.40× |
| `reels/naturalistic.liven` | 1,179 | 976 | 312 / 312 | 97 / 896 | 3.22× | 2.87× |
| `reels/motion.liven` | 577 | 578 | 501 / 500 | 501 / 500 | 1.00× | 1.00× |
| `reels/materials.liven` | 289 | 296 | 224 / 224 | 234 / 576 | 0.96× | 2.57× |
| `Examples/beads.liven` | 45 | 44 | 8 / 8 | 8 / 8 | 1.00× | 1.00× |
| `spikes/target-frames/individual.liven` | 9,462 | 3,572 | 1,184 / 1,180 | 749 / 1,497 | 1.58× | 1.27× |

### What the baseline's samples show

`liven timing <movie> --load --workers 12`, sampled every millisecond by `sample` over its three loads, each leaf grouped by its nearest caller in `liven` past the copy, destroy and table helpers the compiler outlines, read through the call tree's indentation. `ground` gave 10,837 busy samples and `jaunt-moves` 14,613, idle threads left out.

| Cost | `ground` | `jaunt-moves` | Where |
|---|---|---|---|
| copies of `Scene.Actor`, with the counts they move | 710 | 2,150 | `readRoute`, `Context.name`, `rigValue`, `Context.value`, `applyFrame`; `Context.read`, `material(of:)`, `Context.value`, `speedRead`, `Context.jaunt`, `groupPose`, `readJaunt`, `strikeValue`, `read`, `actsPlace` |
| hashing in `Context.name` and `Context.call` | 741 | 322 | `Program.letIndex`, `Scope.kept` and the function tables, by `Symbol` |
| copies out of those tables in `Context.name` | 279 | 26 | disassembled: a 48-byte entry found by `letIndex`'s lookup has three references retained, then the kept `Value` is copied out of `Scope.kept` |
| copies of `Bingo.Context` | 263 | 856 | made and destroyed in `Context.value`, around each child it works out |
| copies of `Bingo.Kept` | 325 | 208 | `applyFrame` and `Context.name`, `Context.read` |
| retains by the walk itself in `value`, `values` and `call` | 191 | 134 | the nodes of the tree, which the last arc suspected |
| hashing `Scene.Target` in `speedRead`'s `StripedTable` | 0 | 1,463 | each `carry` and `accel` read hashes its key, and waits on a stripe 86 times |
| hashing and allocation in `framePose` and `applyFrame` | 22 | 129 | `Pose.framed`, a dictionary by name |
| `__ulock_wait` | 2,284 | 7,731 | all under `Cores.perform`: the calling thread waiting for its workers, not a lock |

What it says, decision by decision:

- **Actors read in place.** The largest single cost on both movies, and on many more readers than the sweep's own `pose`: every reader that takes `let a = actor(x)` copies the whole thing. Taken next.
- **The tree walked without counting its nodes.** The walk's own retains of nodes are small, 191 and 134. What the walk pays is copies of the `Context` it carries, 263 and 856, which is the micro rows' second suspect and what the step that slims `Context` takes up; the nodes are taken in the same step only as far as the next sample shows them.
- **Names found by number.** Shown: 741 samples of hashing and 279 of copying table entries out on `ground`. Taken.
- **A pose's values in slots.** Shown on `jaunt-moves` alone, 129 samples, and 22 on `ground`. Taken if the sample after the tree and the names still shows it.
- **Shared tables.** No table's wait matters: 86 waits on `speedRead`'s stripes. But `speedRead` spends 1,463 samples hashing `Scene.Target`, the stripes' key, which a later step reads again after the names are found by number.

### The gate reads wall time

`just bench-bingo` now gates each load, and `liven check` on the target movie, on its wall ms, with its processor ms printed beside it and gating nothing; the micro workloads stay in processor ns, which on their one thread is their wall time. Its first run, on the unchanged engine against `880e7af7`, read no row past its mark: the wall rows' floor came to 2.8%, the processor gaps printed beside them ran to 3.7% (`jaunt`), and two short loads, `narration` and `words`, set their own marks at 1.081 and 1.051 on the wall. The wall marks are no wider than processor time's were, so the gate reads wall time alone rather than the lesser of the two ratios.

### Actors read in place

Every reader that wanted a thing's actor took it out of `Scene.actors` or `groups`, and an `Actor` read out of an array is copied whole, every table and string it holds retained and released again; the readers of a frame did it on every worker at once. The scene now keeps its actors and groups a second time in storage of its own, `ActorCells`, made once when the movie is read and freed with the scene, and the readers the samples named read through a pointer into it, `Scene.actorAt` and `groupAt`: the frame's reader of another thing (`read`, `answer`), `speedRead`, `strikeValue`, `jaunt`, `material`, `isDeep`, a route's and a rig's readers, a group's pose, `ownTime` and the clocks above a thing, and the sweep's own pose of each thing. `pose`, `framePose`, `ownTime` and `read` take the pointer too, so a pose the pass or the sweep has kept is found by the thing's target and the actor is copied only to work one out.

Two ways that did not work are kept here. The first borrowed through `withUnsafeBufferPointer` on the arrays: every call retained the one array buffer, all twelve workers contended for its count, and `ground` on twelve workers rose from 627 ms to 4,943 with 19 times the processor time. The second wrapped the pointer in a generic `withActor` taking a closure: the build optimizes file by file, so the generic could not be specialized into the other files' readers and was called through its witness. A plain function that returns the pointer does neither. And a pointer's `pointee` handed to a function that takes an `Actor` is a copy again, which is why the hot callees take the pointer.

`just bench-cores` against the baseline, ms, load on one worker and twelve, sweep wall on one worker and twelve:

| Movie | load 1 | load 12 | sweep 1 | sweep 12 |
|---|---|---|---|---|
| `ground` | 2,644 → 2,641 | 627 → 633 | 2,561 → 2,553 | 551 → 558 |
| `jaunt-moves` | 4,752 → 4,072 | 1,723 → 1,526 | 3,950 → 3,342 | 1,270 → 1,098 |
| `jaunt-behaviors` | 2,618 → 2,342 | 1,135 → 1,015 | 2,514 → 2,244 | 1,043 → 925 |
| `naturalistic` | 1,179 → 1,162 | 976 → 942 | 312 → 309 | 97 → 89 |
| `motion` | 577 → 549 | 578 → 534 | 501 → 477 | 501 → 470 |
| `materials` | 289 → 280 | 296 → 284 | 224 → 215 | 234 → 226 |
| `beads` | 45 → 45 | 44 → 44 | 8 → 7 | 8 → 8 |
| `individual` | 9,462 → 9,276 | 3,572 → 3,567 | 1,184 → 1,173 | 749 → 738 |

Taken: `jaunt-moves` 14% and 11% faster on the wall, `jaunt-behaviors` 11% on both, and no movie slower past the run's noise. A sample of `jaunt-moves` on twelve workers read 128 samples of actor copies, where the baseline's read 2,150 and the generic `withActor`'s 756; what is left is copied where a pose is worked out, and at the `let a = actor(x)` sites no sample named, which the brief leaves as they are. `./check-tests` and `./check-looks` are green.

### The context copied for every call

The baseline's samples blamed 263 and 856 samples on copies of `Bingo.Context` made in `Context.value`; after actors were read in place they were the largest cost left, 939 samples under `value` on `ground` and 2,224 on `jaunt-moves`, a fifth of the latter's busy time. Disassembled, all of it sat at three lines: `return try finite(try call(f, args, at: e.offset), at: e.offset)`, and the same for `total` and `moment`. `finite` was a method of the context, and a method's `self` is taken before its argument is worked out; the argument being a mutating call on that same context, the compiler copied the whole context first, every table and closure it carries retained, and destroyed the copy after. `finite` is now static, and `value` holds no copy of the context at all, a hundred instructions shorter.

`just bench-cores`, ms, after "Actors read in place" → after this:

| Movie | load 1 | load 12 | sweep 1 | sweep 12 |
|---|---|---|---|---|
| `ground` | 2,641 → 2,304 | 633 → 581 | 2,553 → 2,218 | 558 → 503 |
| `jaunt-moves` | 4,072 → 3,198 | 1,526 → 1,246 | 3,342 → 2,539 | 1,098 → 858 |
| `jaunt-behaviors` | 2,342 → 1,921 | 1,015 → 833 | 2,244 → 1,820 | 925 → 744 |
| `naturalistic` | 1,162 → 1,143 | 942 → 918 | 309 → 306 | 89 → 90 |
| `motion` | 549 → 536 | 534 → 530 | 477 → 468 | 470 → 466 |
| `materials` | 280 → 275 | 284 → 281 | 215 → 212 | 226 → 224 |
| `beads` | 45 → 42 | 44 → 43 | 7 → 8 | 8 → 7 |
| `individual` | 9,276 → 9,076 | 3,567 → 3,522 | 1,173 → 1,089 | 738 → 728 |

Taken: `jaunt-moves` 21% and 18% faster to load, `jaunt-behaviors` 18%, `ground` 13% and 8%. `just bench-bingo` against `880e7af7` read no row past its mark, with `fn with sum 64` at 0.816, `list item` at 0.879 and the load of `behaviors` at 0.873.

**The micro rows, located.** Sampled on this tree against `90316c82`, `liven bingo --bench` alone: `flat loop` read 0.995 and `written list` 1.049 on a mark of 1.063, so neither had a cause to find, and the branch a kept `let` takes at `.letValue` costs nothing a run reads. `list item` read 1.106, and its samples put the difference in two places: making the context, 22% of `Bingo.evaluate` against the base's 19%, now that it carries the frame (`Context.now`) beside its box; and freeing the box, 16% against 11%, the allocator taking a slower path to free it, about 30 ns of the row's 370 together. Holding the box's lock as one word, an `AtomicLazyReference` in place of the `Mutex`, did not move the row and was let go. Taking the context's copies out of every call put it at 345 ns, under `90316c82`'s 372.

**The tree walked without counting its nodes: not taken.** The baseline's samples had already put the walk's own retains of nodes at 191 and 134 samples, and the disassembly says why they are so few: `value`, reading the children of a node out of its `indirect` box through a node held for the call, retains none of them; its 8 retains and 20 releases are of values and of what it calls. Both ways the brief named to stop counting the nodes add counting instead. Dropping `indirect` from `Kind` compiles, and every tree row read 12% to 74% slower, `list numbers` 1.740, as each `switch` copied the whole payload out of the node. Reading a point's, an index's, a comparison's and a negation's operands through `unowned(unsafe)` fields on the node took `value` from 8 retains and 20 releases to 14 and 38, since each read is copied into a strong reference, and `list points` read 1.187. Neither landed; the tree keeps its box.

### Names found by number

After the context's copies came out, `ground`'s sample on twelve workers still put 387 samples of `Hasher` under `Context.name` and `Context.call`: a `let`, a `fn`, a beat and a kept value were each found in a `Dictionary` keyed by `Symbol`, which runs a whole SipHash over the symbol's number at every read of a name. They are now found in `Bingo.SymbolMap`, a table of the evaluator's own keyed by that number, open addressed over a power-of-two run of slots at most three quarters full, the slot a multiplicative mix of the number: the program's `let`s and `fn`s, the scope's beats and kept values, the `let`s kept for a moment and the `fn`s whose calls are kept. A sample of `ground` after it read no hashing under either.

A node does not hold the slot of what it names, as the brief first asked. One parsed tree is shared by every program that writes the same text (`ParseMemo`), each with `let`s of its own, and a template's tree by every fill of it, so no slot fixed at parse would hold for more than one of them; the table by number serves them all.

Three ways the table first read slower, each on `liven bingo --bench` against the step before:

- **In a file of its own.** The build optimizes file by file, and a generic type in its own file is called through its witness from every other file, unspecialized: `tree numbers` read 1.509 and `tree points` 1.331. It is written in `Bingo.swift`, beside the evaluator that reads it.
- **As two arrays.** A map of two arrays, and the kept values as a dictionary and a map side by side, gave every copy of a scope or a program more to retain than the dictionaries had: `list item`, which reads no name, read 1.108. The slots are one `ManagedBuffer` behind one reference, nil while empty, and the kept values one reference holding both.
- **Copied by placing again.** A template's fill copies its program and sets its `let`s, and the copy before the first write placed every entry again where a dictionary copies its storage straight; and reading `ManagedBuffer.header` as a property is checked for exclusive access at run time. A copy at the same size is now the slots as they stand, and the header is read through its pointer: `template fill` went from 1.056 to 1.013.

`just bench-bingo` against `880e7af7` then read no row past its mark, the load of `behaviors` at 0.847 on the wall.

`just bench-cores`, ms, after "The context copied for every call" → after this:

| Movie | load 1 | load 12 | sweep 1 | sweep 12 |
|---|---|---|---|---|
| `ground` | 2,304 → 2,264 | 581 → 577 | 2,218 → 2,177 | 503 → 498 |
| `jaunt-moves` | 3,198 → 3,209 | 1,246 → 1,267 | 2,539 → 2,532 | 858 → 879 |
| `jaunt-behaviors` | 1,921 → 1,922 | 833 → 839 | 1,820 → 1,823 | 744 → 748 |
| `naturalistic` | 1,143 → 1,181 | 918 → 941 | 306 → 311 | 90 → 89 |
| `motion` | 536 → 547 | 530 → 542 | 468 → 477 | 466 → 477 |
| `materials` | 275 → 280 | 281 → 285 | 212 → 217 | 224 → 228 |
| `beads` | 42 → 43 | 43 → 43 | 8 → 7 | 7 → 7 |
| `individual` | 9,076 → 9,240 | 3,522 → 3,533 | 1,089 → 1,102 | 728 → 725 |

The run read within its noise both ways: `motion`, which this change barely touches, read 2% slower beside `ground` 2% faster. So the two movies whose samples showed the hashing were read again, the step before's `liven` and this one in turn, five times each, the sweep's wall ms by median: `ground` 2,281 → 2,209 on one worker and 522 → 500 on twelve, 3% and 4% faster, and `jaunt-moves` 2,601 → 2,556 on one and 891 → 903 on twelve, 2% faster and level. Taken.

### A pose's values in slots

A pose's `framed`, the values its `frame` formulas give the keys beyond place, size, tilt and opacity, was a dictionary by the key's name, hashed at every write and every read, and `applyFrame` chose what each value does by comparing the key's name against each case. It is now `FrameValues`: a mask of the keys set and their values in a small array, each key addressed by its place in `Scene.frameKeyTable` (`FrameSlot`), which `Actor.frameOrder` already carried. `applyFrame` and `given` switch on that place, and the readers of `z`, `glow`, `press`, `rise`, `points`, `width` and `swell` read it by constant. Empty, it holds no storage, as the dictionary held none; a pose that sets keys reserves room for all of its own once, so it makes one array where the dictionary made one table and grew it. A read by name stays for the readers that have only the name, a run's `value(key)` and the tests. The table stays append-only; `FrameKeysTests` holds each slot to its key's place and the count under the mask's 64.

Sampled on `jaunt-moves` at twelve workers, five seconds each, the leaves whose nearest caller is `framePose` or `applyFrame` fell from 181 samples after "Names found by number" to 126, the hashing among them from 7 to 2 and the string compares gone. What is left there is the pose and actor copies and another table, which the next sample reads.

`just bench-cores`, ms, after "Names found by number" → after this:

| Movie | load 1 | load 12 | sweep 1 | sweep 12 |
|---|---|---|---|---|
| `ground` | 2,264 → 2,254 | 577 → 576 | 2,177 → 2,163 | 498 → 484 |
| `jaunt-moves` | 3,209 → 3,218 | 1,267 → 1,290 | 2,532 → 2,537 | 879 → 888 |
| `jaunt-behaviors` | 1,922 → 1,892 | 839 → 839 | 1,823 → 1,784 | 748 → 750 |
| `naturalistic` | 1,181 → 1,184 | 941 → 943 | 311 → 308 | 89 → 90 |
| `motion` | 547 → 545 | 542 → 544 | 477 → 476 | 477 → 475 |
| `materials` | 280 → 280 | 285 → 287 | 217 → 216 | 228 → 228 |
| `beads` | 43 → 44 | 43 → 43 | 7 → 7 | 7 → 7 |
| `individual` | 9,240 → 8,861 | 3,533 → 3,446 | 1,102 → 1,060 | 725 → 699 |

A small gain, at the edge of the run's noise: the sweep on one worker 1 to 4% lower on `ground`, `jaunt-behaviors` and `individual`, `jaunt-moves` level, and nothing slower past its noise. It changes no value, and the frame and load tests, `LoadSplitTests` among them, hold it. Taken.

### The tables a fresh sample shows waiting

Sampled again after "A pose's values in slots", `liven timing <movie> --load --workers 12` over five seconds. On `ground` every wait was the calling thread's in `Cores.perform`, 2,604 samples, which is a thread idle until its workers finish and no table. On `jaunt-moves` one shared table showed: `speedRead`'s velocities by thing and moment (`SpeedSamples`), already striped as the last arc left it, waited 243 samples on its stripes' locks, and the lookups themselves cost far more, some 1,900 samples under `speedRead` in all: `Hasher` run over each `SpeedSamples.Key` once to choose a stripe and again inside the stripe's `Dictionary`, 1,188 of them in the dictionary's `find`. The stripes were not too few; each was held for a SipHash and a probe, and the waits were what a long hold costs twelve readers.

So a stripe is now a table of its own, open addressed over a power-of-two run of slots at most three quarters full, and a key is mixed once by its numbers alone (`StripedKey.mix`, splitmix64's finish over a `Scene.Target`, whether the motion is the acts' and the moment's bits), its top six bits choosing the stripe and its low bits the slot; nothing it does runs a `Hasher`. `RestBoxes` takes the same table. A sample after it read no hashing under `speedRead`'s table and 54 samples of waiting on its stripes, from 243.

The other waits the sample showed are left, each too small to read on the wall: `Scene.store`, the bake's published store behind its mutex, 26 samples; `CastMembers.Striped`, 13; `wordLine`, 14, inside Foundation's own attribute dictionary; `SurfaceCache.mesh(for:)`, 8. `reels/materials.liven` splitting for no gain is level on the wall and left, as the brief says.

The step before's `liven` and this one alternated, five runs each, the sweep's wall ms by median:

| Movie | sweep 1 | sweep 12 |
|---|---|---|
| `jaunt-moves` | 2,524 → 2,102 | 915 → 810 |
| `jaunt-behaviors` | 1,794 → 1,539 | 718 → 671 |
| `ground` | 2,067 → 2,051 | 467 → 465 |

`just bench-cores`, ms, after "A pose's values in slots" → after this:

| Movie | load 1 | load 12 | sweep 1 | sweep 12 |
|---|---|---|---|---|
| `ground` | 2,254 → 2,044 | 576 → 531 | 2,163 → 1,965 | 484 → 460 |
| `jaunt-moves` | 3,218 → 2,567 | 1,290 → 1,085 | 2,537 → 1,986 | 888 → 733 |
| `jaunt-behaviors` | 1,892 → 1,537 | 839 → 696 | 1,784 → 1,441 | 750 → 611 |
| `naturalistic` | 1,184 → 1,078 | 943 → 869 | 308 → 295 | 90 → 87 |
| `motion` | 545 → 516 | 544 → 513 | 476 → 452 | 475 → 453 |
| `materials` | 280 → 262 | 287 → 272 | 216 → 204 | 228 → 218 |
| `beads` | 44 → 40 | 43 → 40 | 7 → 7 | 7 → 7 |
| `individual` | 8,861 → 8,647 | 3,446 → 3,610 | 1,060 → 1,025 | 699 → 730 |

The movies that read no speed, `ground`, `motion` and `materials` among them, read 5 to 9% faster in this run, which is the Mac's own drift between runs: the alternating runs read `ground` level. The gain is `jaunt-moves`'s and `jaunt-behaviors`', the two that read `carry` and `accel`: 17% and 14% faster on one worker and 11% and 7% on twelve by the alternating runs, so it was the hashing more than the waiting. `individual` on twelve read 4% slower here, within what it has read across this arc's runs; it reads no speed. Taken. The carriage readers' tests and the load and frame tests, `CarriageReadersTests`, `OwnReadsTests`, `LoadSplitTests` and `FramesAtOnceTests` among them, are green.

### The test's bound

`SweepProcessorTests` bounds the processor time eight workers spend on a sweep at six times one worker's. Read three times on this tree, the `tree` fixture spent 2.28 to 2.63 times one worker's and the `flat` fixture 1.37 to 1.52, where its header recorded 2.6 and 1.4 before the arc. The tree walk was not changed, so its ratio did not fall, and the bound stays at six: not taken.

### The arc, before against after

`just bench-cores`, ms, the baseline at `880e7af7` → the arc's last step:

| Movie | load 1 | load 12 | sweep 1 | sweep 12 |
|---|---|---|---|---|
| `ground` | 2,644 → 2,044 | 627 → 531 | 2,561 → 1,965 | 551 → 460 |
| `jaunt-moves` | 4,752 → 2,567 | 1,723 → 1,085 | 3,950 → 1,986 | 1,270 → 733 |
| `jaunt-behaviors` | 2,618 → 1,537 | 1,135 → 696 | 2,514 → 1,441 | 1,043 → 611 |
| `naturalistic` | 1,179 → 1,078 | 976 → 869 | 312 → 295 | 97 → 87 |
| `motion` | 577 → 516 | 578 → 513 | 501 → 452 | 501 → 453 |
| `materials` | 289 → 262 | 296 → 272 | 224 → 204 | 234 → 218 |
| `beads` | 45 → 40 | 44 → 40 | 8 → 7 | 8 → 7 |
| `individual` | 9,462 → 8,647 | 3,572 → 3,610 | 1,184 → 1,025 | 749 → 730 |

The two runs are hours apart, and the last one read the movies this arc barely touches, `motion` and `materials`, some 5 to 9% faster than the run before it, so a few percent of every row is the Mac's drift. What each change moved, by the reading taken beside it:

| Change | What it moved |
|---|---|
| The gate reads wall time | Nothing in the engine; `just bench-bingo` gates each load on its wall ms |
| Actors read in place | `jaunt-moves` load 14% and 11% faster on one worker and twelve, `jaunt-behaviors` 11% on both |
| The context copied for every call | `jaunt-moves` 21% and 18%, `jaunt-behaviors` 18%, `ground` 13% and 8% |
| The tree walked without counting its nodes | Not taken: without `indirect` every tree row read 12% to 74% slower, `list numbers` 1.740; with `unowned(unsafe)` operands `list points` read 1.187 |
| Names found by number | `ground`'s sweep 3% and 4% faster, `jaunt-moves` 2% faster on one worker and level on twelve |
| A pose's values in slots | The sweep on one worker 1 to 4% faster on `ground`, `jaunt-behaviors` and `individual`, `jaunt-moves` level |
| The tables a fresh sample shows waiting | `jaunt-moves`' sweep 17% and 11% faster, `jaunt-behaviors`' 14% and 7%, `ground` level |
| The test's bound | Not taken: the tree fixture reads 2.3 to 2.6, as before |

Over the arc the sweep of `jaunt-moves` and `jaunt-behaviors` costs about half what it did on one worker and 41 to 42% less on twelve, and `ground`'s 23% and 17% less. `individual` on twelve workers is level within its noise. `just bench-bingo` against `880e7af7`, run alone, read no row past its mark: `kept answers 8` at 0.233, `fn with sum 64` 0.781, `list item` 0.845 and the load of `behaviors` 0.773 on the wall. `./check-tests`, 5,381 tests, and `./check-looks`, 96 looks, are green.

## Bingo's sweep, bare

The arc after "Bingo's fast paths" changes how Bingo executes rather than repairing it again: inside today's frame-by-frame sweep, every evaluation made cheap and the cores actually used. Its brief is `briefs/bingo-bare-sweep-brief.md`. The yardstick is the sweep's wall time on twelve workers, read beside two numbers: its processor growth from one worker to twelve, which [F03] of the brief shows can be near 1.1×, and how many cores it keeps busy. `just bench-cores` prints all three, the last as its `busy cores` column, the sweep's processor time over its wall on twelve workers. Every change landed behind a switch a test already withholds, a formula run flat behind `BingoCompiling` and what is kept or folded behind `FrameKeeping`, so every load can be held equal to the same load worked out on the tree; the switch of its own the yardstick step added, `BareSweeping`, never had anything put behind it and was taken out at the arc's end.

### The brief's readings

Taken on main at `c9287d34` with the disk cache off; the samples and throwaway programs behind them were kept in `scratch/` and are not durable. The sweep is the load for the three reels: `jaunt-moves` sweeps 1,921 ms of a 2,489 ms load on one worker, `jaunt-behaviors` 1,403 of 1,493 and `ground` 1,946 of 2,022. On twelve workers the sweeps read 744 / 3,104, 610 / 2,256 and 456 / 4,370 ms, processor time growing 1.6×, 1.6× and 2.2×. Twelve separate `liven` processes each loading on one worker grow it 0 to 9%, so the loss is sharing inside one process and not the Mac.

On one worker, by self time, the evaluator's own code is about a sixth of the sweep, copying, reference counting and allocating a third, and hashing, strings and bridging a sixth to a fifth. The traffic has named causes: thread-dictionary lookups for `PoseMemo`, `MomentMemo`, `FrameLetMemo` and `FormulaCount`, 12% to 22% of the sweep; the tree's calls, names and argument lists; pose building; `Scene.material(of:)` copying a whole `Style` (`jaunt-moves` alone); a closure made per formula in `Scene.runLink`; and reads back into the scene. In `jaunt-moves` about 89% of the sweep sits under `Scene.speedRead`, which poses the thing again at an earlier moment; in `ground`, `Scene.checkSkeletons` and `Scene.readRoute`. A census of the frame chains found nothing in `jaunt-moves` or `jaunt-behaviors` run flat, every value the three reels give a number, a point or a point in depth, and `ground`'s ten formulas of `t` alone worked out 716,466 times. `fn lengthened` and `fn times` of the `stretch` behavior read about 3.7 µs a frame against 20 ns for the same arithmetic written by hand over doubles.

### The yardstick, 2026-12-20, `deeaf493`

`just bench-cores`, ms, the median of five runs; the sweep as wall / processor:

| Movie | load, 1 | load, 12 | sweep, 1 | sweep, 12 | speedup | inflation | busy cores |
|---|---|---|---|---|---|---|---|
| `reels/ground.liven` | 2,284 | 632 | 2,190 / 2,149 | 550 / 4,786 | 3.98× | 2.23× | 8.7 |
| `reels/jaunt-moves.liven` | 2,728 | 2,257 | 2,093 / 2,086 | 1,737 / 3,770 | 1.20× | 1.81× | 2.2 |
| `reels/jaunt-behaviors.liven` | 1,942 | 814 | 1,820 / 1,585 | 720 / 2,500 | 2.53× | 1.58× | 3.5 |
| `reels/naturalistic.liven` | 1,702 | 1,598 | 420 / 331 | 261 / 741 | 1.61× | 2.24× | 2.8 |
| `reels/motion.liven` | 566 | 589 | 486 / 483 | 500 / 490 | 0.97× | 1.01× | 1.0 |
| `reels/materials.liven` | 302 | 297 | 223 / 221 | 234 / 536 | 0.95× | 2.43× | 2.3 |
| `Examples/beads.liven` | 62 | 58 | 7 / 7 | 8 / 7 | 0.88× | 1.00× | 0.9 |
| `spikes/target-frames/individual.liven` | 9,210 | 4,261 | 1,075 / 1,073 | 751 / 1,479 | 1.43× | 1.38× | 2.0 |

The movies of `just bench-bingo`, every example, were read the same way at three runs each. Only one sweeps for more than 50 ms: `Examples/behaviors.liven`, 135 / 131 on one worker and 44 / 321 on twelve, 3.07× faster, 2.45× inflated and 7.3 cores busy. `flock` sweeps 231 ms and `follow-in-depth` 50 ms, each on one thread, `flock` since its formulas pose simulated things and `follow-in-depth` since its frames are too few to split; every other example sweeps in 25 ms or less, most in none.

### Why `jaunt-moves` keeps two to four cores busy

`jaunt-moves`' twelve-worker sweep is the unsteadiest reading of the bench, 744 ms in the brief and 1,737 here. A trace of the sweep phase's parts on twelve workers, taken once and removed, found its cause in how the frames are dealt. The checks before the sweep take about 10 ms, and the draw order's rows 24 ms after it. The first frame poses all 244 things, split evenly by count across the workers, in about 110 ms of wall on about 480 of processor. The rest is dealt as 48 pieces of 143 frames, four a worker, and six of the 48 hold nearly all of it: the pieces over frames 3295 to 4441 and 6733 to 6877, the shots at full measure that carry `stretch`, took 250 to 670 ms each while the other 42 took 20 ms or less. The sweep's wall can fall no lower than its largest piece, and how many of the six land on the cores at once decides the rest, which is why the reading wanders.

So it is a split, but a finer one does not pay yet. Dealt as 192 or 768 pieces, `jaunt-moves`' sweep processor time on twelve workers rose from 3,351 ms to 5,939 and 8,440 and its wall did not fall; the first frame split four times finer rose from 463 to 1,154 ms of processor, and `jaunt-behaviors`' from 454 to 3,117. On two workers the same 128 pieces cost what 8 do, 2,524 ms against 2,612, so the pieces cost nothing of their own: what costs is the heavy shots run on all twelve cores at once, each worker paying for the others through the shared traffic above, reference counts on shared objects, thread-dictionary lookups and locks. The grain stays as it is until that traffic is gone, and the frozen read side's step reads it again.

### The pass's memos off the thread dictionary

`PoseMemo`, `MomentMemo`, `FrameLetMemo` and an open `FormulaCount` are reached through one object a pthread key holds for each thread (`PassSlots`), in place of Foundation's thread dictionary looked up by a string at every formula. `Cores.deep` carries them to the thread it runs on, as it carries the switches. The other slots of the dictionary are switches read once a load and stay where they are. `just bench-cores`, 5 runs, at `474cd300` with the change, against the yardstick above:

| Movie | sweep, 1 | sweep, 12 | before, 1 | before, 12 |
|---|---|---|---|---|
| `reels/ground.liven` | 1,814 / 1,792 | 502 / 3,963 | 2,190 / 2,149 | 550 / 4,786 |
| `reels/jaunt-moves.liven` | 1,921 / 1,897 | 752 / 3,129 | 2,093 / 2,086 | 1,737 / 3,770 |
| `reels/jaunt-behaviors.liven` | 1,334 / 1,332 | 617 / 2,236 | 1,820 / 1,585 | 720 / 2,500 |

`ground`'s sweep costs 17% less processor on one worker and on twelve, close to the 21% of its samples the lookups held, and its twelve-worker wall 9% less. `jaunt-moves`' twelve-worker wall is the unsteady reading above and says nothing alone; its processor fell 9% on one worker and 17% on twelve.

### One pass value down a chain, and no closure a formula

Each walk of a thing's `frame` chain now fetches the pass's memos from the thread once and carries them down its links as one value that cannot be copied (`ChainPass`), and a formula that reads a moving param reads it through the thread's one `ParamReader`, pointed at the use and time for that formula and put back after, where `Scene.paramResolver` made a closure for every such formula. `just bench-cores`, 5 runs, at `287b0a45` with the change, against the step before:

Wall clock is the time the sweep takes; processor time is every core's time added up, so on twelve workers it is larger than the wall clock, and growing it is the cost of spreading the work. All in ms.

| Movie | Wall clock, 1 worker | Wall clock, 12 workers | Before: wall clock, 1 | Before: wall clock, 12 | Processor (all cores), 1 | Processor (all cores), 12 | Before: processor, 1 | Before: processor, 12 |
|---|---|---|---|---|---|---|---|---|
| `reels/ground.liven` | 1,622 | 399 | 1,814 | 502 | 1,620 | 3,725 | 1,792 | 3,963 |
| `reels/jaunt-moves.liven` | 1,879 | 776 | 1,921 | 752 | 1,876 | 3,105 | 1,897 | 3,129 |
| `reels/jaunt-behaviors.liven` | 1,362 | 649 | 1,334 | 617 | 1,360 | 2,312 | 1,332 | 2,236 |

`ground`, whose rigs' moving params are read by nearly every formula, sweeps 10% faster on one worker and 21% faster on twelve. The two jaunt reels read few moving params and stand where they were, within the bench's noise.

### Every formula's kind

Each `frame` formula is now given one kind, fixed when the movie is read (`Scene.formulaKinds`, `BingoKinds.swift`), and `liven check` notes any formula that has none. Every example, the three reels and the target movie are wholly typed. Nothing in a load reads a kind yet, so only `liven check` pays for the walk, and its first form cost the target movie's check a second of wall clock: each formula was read alone, so the people's shared `bingo` blocks were read again under every formula. The walk now reads each formula once for each `pose` kind it is given, shares the kinds of a scope's `let`s and `fn` calls across every formula that scope holds, takes the first link's `pose` kind from the key table where the key has one kind, and copies no `Actor`. A sample puts it at about 160 ms of the check, against 307 ms before the last three of those and the lint note's 350 ms beside it.

`just bench-bingo` on a quiet Mac, `deeaf493` against this change, wall clock gating and processor time (all cores added up) beside it:

| Row | Wall clock, base | Wall clock, head | Head/base | Mark | Processor (all cores), base | Processor (all cores), head |
|---|---|---|---|---|---|---|
| `liven check` on the target movie | 4,188 ms | 4,319 ms | 1.031 | 1.038 | 14,418 ms | 14,347 ms |
| load of the target movie | 3,333 ms | 3,309 ms | 0.993 | 1.038 | 13,415 ms | 13,259 ms |
| load of `Examples/hello.toml` | 70 ms | 76 ms | 1.086 | 1.057 | 51 ms | 50 ms |

The one row past its mark is the load of `hello.toml`, a path this change does not reach: a load never walks the kinds, and its processor time fell. Two runs before it on the same tree each marked a different row, `kept answers 8` at 1.53 against its own base gap of 1.24, a row the bench's first run, above, read at 1.475 against itself, and the check at 1.048 inside a mark of 1.098, so the row is the bench's noise on a 70 ms load and not a cost.

### A frozen read side: materials as numbers, a link by its pointer

A sample of `jaunt-moves`' load on twelve workers, taken once the work above had landed, credited each copy the runtime made to the Liven frame that asked for it. Three causes stood out of about 6,000 active samples: `Scene.material(of:)` copying a whole `Style` and resolving the material's `like` chain at every `stretch`, `carry`, `squash` and `material()` read (about 650); the tree's reader closures in `runLink` copying the whole `Bingo.Kept` they read in at every read (about 350); and `Actor` copies in `strikeValue`, `speedRead` and `framePose` (about 190).

Each thing's material is now frozen when the scene is read, as its five numbers (`MaterialNumbers`), into storage beside the actors that `ActorCells` already held, and read by index (`Scene.materialNumbers(of:)`). The tables sit inside `ActorCells` rather than beside it: the actors, the groups and what is resolved of them are one read-only store a scene owns, made once and freed with it. A reader of the sweep now takes the link it reads in by its pointer (`read(_:in:reader:at:)`, `lookup(_:copy:in:)`, `readFixed(_:in:own:)` and the rest), and the value-taking forms are wrappers over them for the readers outside the sweep. A `borrowing` parameter alone did not stop the copy: handing `kp.pointee` to one still copied the whole `Kept`, and the same held for an `Actor` handed to a `borrowing` helper, so those `Actor` copies, about 2% of the samples, stand for now. In the next sample the `Style` and `Kept` copies are gone.

`liven timing --load --workers 12` on `jaunt-moves`, the base binary and this change interleaved twice, three loads each, with the disk cache off. All in ms:

| Load | Wall clock, before | Wall clock, after | Processor (all cores), before | Processor (all cores), after |
|---|---|---|---|---|
| whole load | 962 to 1,083 | 815 to 915 | 3,506 to 3,799 | 2,916 to 3,216 |
| its sweep | 684 to 718 | 562 to 580 | 2,871 to 3,008 | 2,357 to 2,408 |

The sweep takes about 18% less wall clock and 19% less processor time.

The grain was read again with this change in place, dealing the sweep in 16 pieces a worker against today's 4, interleaved as above: the sweep's processor time rose from about 2,400 ms to 5,500 to 6,200 ms and its wall clock from about 590 ms to 750 to 790 ms. The shared traffic this section removed was not the whole of what a small piece costs, so the grain stays at four pieces a worker.

### Frame formulas flat

A count of every working of a `frame` formula in `runLink`, one `liven check` each, taken with a temporary patch applied and taken out again, said why each that had no flat routine had none. Beyond the readers, which are the next step's, two causes held formulas off the flat program that the brief's census had not named: a behavior's `during` window, which barred a routine though the chain already hands one the held time, and a behavior's own scope, made with no kept `let`s and so with no token to make a routine from. `travel` was the one input the flat program did not read, which is why `ground`'s formulas that read it yielded, and a thing's own `jaunt()` and `material('key')` made the rest yield.

`travel` is now read once before the run, as the tree's reader reads it, and handed in (`Op.travel`); a thing's own jaunt and material numbers are fixed for the movie and handed in only to a program that reads them (`Op.own`, `Scene.ownNumbers`); a window no longer bars a routine; and a behavior's scope keeps its `let`s and carries a token. Workings in one load, `ground`'s before as the brief's census read them ([F11]) and `jaunt-behaviors`' before from this count on the binary before the change:

| | `ground`, before | `ground`, after | `jaunt-behaviors`, before | `jaunt-behaviors`, after | `jaunt-moves`, after |
|---|---|---|---|---|---|
| Run flat | 716,466 | 877,854 | 0 | 45,266 | 0 |
| Yielded to the tree | 188,286 | 0 | 0 | 0 | 0 |
| No routine: calls a reader | 6,726 | 6,724 | 172,113 | 172,113 | 185,276 |
| No routine: a window or no token | 0 | 2 | 45,266 | 0 | 0 |

`liven timing --load --workers 12`, the binary before this change and after it interleaved three times, the disk cache off, the Mac's load average between 6 and 9. All in ms:

| Movie | Sweep wall clock, before | Sweep wall clock, after | Sweep processor (all cores), before | Sweep processor (all cores), after |
|---|---|---|---|---|
| `ground` | 383 to 445 | 337 to 359 | 3,583 to 3,736 | 3,031 to 3,131 |
| `jaunt-behaviors` | 544 to 550 | 549 to 575 | 1,954 to 1,983 | 2,008 to 2,067 |
| `jaunt-moves` | 602 to 620 | 598 to 604 | 2,481 to 2,533 | 2,467 to 2,485 |

`ground`'s sweep takes about 12% less wall clock and 16% less processor time. `jaunt-behaviors` reads within its noise on the clock and 1% to 3% more processor time: its 45,266 workings now run flat, but its 172,113 that call readers still run on the tree, now in behavior scopes that carry a token and kept `let`s the tree consults. `jaunt-moves` reads level.

A sample of `ground` after the change puts the flat program's own code at about 4% of the sweep's busy samples and the tree's at about 10%; the rest is posing, the skeleton check and route reads. A bare form for a `frame` formula, and the single check at its end, wait for the readers to come onto the flat program, where the arithmetic of `jaunt-moves`' `stretch` is.

### Reads declared and filled

A reader's call whose arguments are written, `vel()`, `stretch()`, `impact()`, `at('lead')`, `joint('foot')`, `material('ball', 'give')` and the rest, is now declared when its formula's flat routine is made and read off the scene before the run, so the formulas of `stretch`, `carry`, `settle`, `lean` and the other carriage behaviors, which were all of `jaunt-moves`' tree workings, run flat. A route reader whose distance is worked out, as the depth mannequin's feet read `route_at(c)` inside its own `fn`s, declares the route alone, which the sweep resolves before the run, and the run reads the route at its distance, since a route is fixed for the movie. That brought a skeleton's reach and look formulas onto the flat program too, which were about a third of `ground`'s sweep worked out on the tree.

`liven timing --load`, the binary of the step before (`a4ad1dd4`) and this change interleaved, three loads each, the disk cache off, the Mac's load average between 12 and 27 from other work. Sweep, wall clock and processor time (all cores added up), in ms:

| Movie | Workers | Wall clock, before | Wall clock, after | Processor (all cores), before | Processor (all cores), after |
|---|---|---|---|---|---|
| `ground` | 1 | 1,424 to 1,443 | 881 to 902 | 1,392 to 1,407 | 867 to 874 |
| `ground` | 12 | 355 to 381 | 197 to 210 | 3,182 to 3,273 | 1,519 to 1,620 |
| `jaunt-moves` | 1 | 1,663 to 1,670 | 907 to 916 | 1,628 to 1,635 | 883 to 889 |
| `jaunt-moves` | 12 | 619 to 635 | 301 to 310 | 2,494 to 2,517 | 1,096 to 1,124 |
| `jaunt-behaviors` | 1 | 1,264 to 1,282 | 904 to 918 | 1,235 to 1,245 | 886 to 894 |
| `jaunt-behaviors` | 12 | 582 to 598 | 329 to 351 | 2,049 to 2,061 | 1,290 to 1,339 |

Each sweep takes 40% to 52% less wall clock on twelve workers and 28% to 45% less on one. A sample on one worker after the change puts the flat program's own code at about 5% of `jaunt-moves`' sweep and 9% of `ground`'s, and the tree's at under 1% of either: the bare form of a `frame` formula still pays little, and waits again. What `jaunt-moves` spends now is `Scene.speedRead`, about 72% of its sweep, posing a thing again at earlier moments for `vel`, `accel` and `carry`, which the place tracks are for; what `ground` spends is the skeleton check's posing of each use's parts and groups.

### Speed reads on a track

A sample of `jaunt-moves`' sweep on one worker after the reads were declared put about 16% of it, 326 of 1,995 samples, in `StripedTable.get` under `Scene.speedRead`: `carry` reads its thing's velocity at 48 moments a `Carry.step` apart, each a locked lookup by hash in `SpeedSamples`, a carriage behavior's `carry` once a frame and once again for each pose of the parts above it. The rest of a speed read was `actsPlace` posing the thing's group again a `Stretch.step` before, whose own `vel()` poses its group in turn. A count of the poses worked out off the swept frames over one load, 168,203 in `jaunt-moves` and 119,695 in `jaunt-behaviors`, found 94% and 89% of them distinct by thing and moment, so a pose kept across frames would be found again almost never: those poses are the work the readers' semantics ask for, and they stay.

What changed is the lookup. A thing's velocities on the grid of `Stretch.step` are its track, kept in runs of 256 slots under one lock a run (`SpeedSamples.answer(_:acts:slot:)`, `answers`), slot `i` standing at `Carry.onGrid(i · Stretch.step)`, which is bit for bit the moment `carry` and `accel` named before, back from any frame of 24, 30, 60 or 120 fps (`SpeedReadTests`). A read at a time off the grid, and the velocity at the frame's own time, keep the table by exact time. No value changes: every thing of the carriage shots of `jaunt-behaviors` traces the same with the track and with it switched off.

`liven timing --load`, the binary of the step before (`914d569d`) and this change interleaved, three loads each, the disk cache off, the Mac's load average between 13 and 14 from other work. Sweep, wall clock and processor time (all cores added up), in ms:

| Movie | Workers | Wall clock, before | Wall clock, after | Processor (all cores), before | Processor (all cores), after |
|---|---|---|---|---|---|
| `ground` | 1 | 854 to 897 | 891 to 994 | 843 to 878 | 873 to 909 |
| `ground` | 12 | 212 to 219 | 206 to 210 | 1,631 to 1,659 | 1,570 to 1,647 |
| `jaunt-moves` | 1 | 895 to 900 | 540 to 543 | 878 to 879 | 530 to 534 |
| `jaunt-moves` | 12 | 291 to 292 | 180 to 183 | 1,069 to 1,081 | 655 to 659 |
| `jaunt-behaviors` | 1 | 868 to 883 | 623 to 627 | 852 to 862 | 614 to 616 |
| `jaunt-behaviors` | 12 | 321 to 328 | 221 to 225 | 1,258 to 1,288 | 970 to 976 |

`jaunt-moves`' sweep takes 38% less wall clock on twelve workers and 40% less on one, `jaunt-behaviors`' 32% and 29% less; `ground` reads no speed and stands where it stood, within the Mac's noise. A sample after the change puts the striped lookups under a speed read at about 5% of `jaunt-moves`' sweep, 46 of 917 samples, from 16%. The sweep fell by more than the lookups were: the old table, emptied a stripe at a time past 200,000 moments, also dropped velocities a later frame read again, which a run kept whole by its thing does not, but that share is inferred and not measured. What is left of a speed read is the posing at the moment a step before. `ago` and `at_time` read a formula's value at another moment, not a place, so a place track serves neither: they keep `MomentMemo`. Only `follow` reads `ago` among the built-ins, twice in `jaunt-behaviors` and never in `jaunt-moves` or `ground`, and a sample of `jaunt-behaviors`' sweep puts `Bingo.Context.moment` at 26 of about 800 samples, about 3%.

### One value a pass for a formula of the time alone

A formula whose reach reads `t` and nothing else of the clock, no other thing, moment, speed, strike, route, `travel`, moving param, `pose`, `place`, copy, material or jaunt (`Bingo.Inputs.timeAlone`), is kept in the pass's `FrameLetMemo` by its number, the time it is worked out at, held to its window, and strictness (`FrameLetMemo.alone`). Every thing that holds the formula, and every read of one thing within the pass, works it out once there. The brief expected the repeats to be across things. They are not: in `ground` each of the ten such formulas, eight `frame.travel`s and two `frame.turn`s on the uses, is held by one use alone, and the repeats are reads of that use's travel within one pass, by its parts' skeletons and its route. The memo serves both.

Formulas worked out in one load on one worker (`FormulaCount` under `Cores.splitting(workers: 1)`), the step before (`4da62223`) and this change:

| Movie | Before | After |
|---|---|---|
| `ground` | 494,256 | 225,296 |
| `jaunt-moves` | 125,261 | 125,261 |
| `jaunt-behaviors` | 162,578 | 162,578 |

`liven timing --load` on `ground`, the two binaries interleaved, three loads each, the disk cache off, the Mac's load average about 12 from other work. Sweep, wall clock and processor time (all cores added up), in ms:

| Workers | Wall clock, before | Wall clock, after | Processor (all cores), before | Processor (all cores), after |
|---|---|---|---|---|
| 1 | 854 to 869 | 828 to 838 | 842 to 847 | 815 to 822 |
| 12 | 199 to 214 | 199 to 203 | 1,550 to 1,634 | 1,567 to 1,571 |

The workings fall by more than half and the sweep by about 3% on one worker, within the noise on twelve: the formulas shared already ran flat, and the 25 ms the one-worker sweep lost over 269,000 fewer workings puts each near 100 ns, a division and not a timing. What holds `ground`'s sweep is elsewhere: the skeleton check and the route reads, which held most of it when this arc began.

### A formula that reads nothing, worked out where it is read

A `frame` formula whose reach reads nothing that changes where or when it is read, no time, clock, moving param, other thing, moment, speed, strike, route, `travel`, `pose`, `place`, material or jaunt (`Bingo.Inputs.readsNothing`), is worked out once, strictly, when its file is read (`Kept.fold()`, from `BingoValues.keepFrame`), and a frame reads its value (`Kept.folded`) in place of working it out, before any stamp or memo is asked. A formula that fails is not folded, so its refusal is still given where it was. The scope's lists, beats, light and copy are fixed in the scope a formula is kept with, so it may read those. A load that withholds `FrameKeeping` reads none of the folded values.

In `individual` every such working was on a thing at rest, and each formula was worked out about twice (which two passes asked was not traced): `z` 16,764 workings of 8,548 formulas, `color` 13,540 of 6,910, `from` and `to` 11,636 each of 5,933, then `swell`, `opacity`, `through`, `width`, `scale`, `tilt` and `size`.

Formulas worked out in one load of `individual` on one worker (`FormulaCount` under `Cores.splitting(workers: 1)`), the step before (`56865190`) and this change: 128,975 before and 49,260 after, none of the 49,260 reading nothing.

`liven timing --load` on `individual`, the two binaries interleaved, two loads each, the disk cache off, the Mac's load average about 11 from other work. Cold load, wall clock and processor time (all cores added up), in ms:

| Workers | Wall clock, before | Wall clock, after | Processor (all cores), before | Processor (all cores), after |
|---|---|---|---|---|
| 1 | 8,563 to 8,787 | 8,230 to 8,459 | 8,475 to 8,669 | 8,157 to 8,402 |
| 12 | 3,354 to 3,369 | 3,359 to 3,502 | 13,107 to 13,192 | 12,832 to 13,046 |

On one worker the sweep falls from 956–1,060 to 768–813 and the rest poses from 2,349–2,412 to 2,111–2,160, while the expansion, which now works each formula out once, rises by about 80. The load is about 4% faster on one worker and within the noise on twelve, where the expansion, the build and the outline unions hold its wall clock: the formulas were each cheap and worked out about twice, so folding them saves the second working and the stamps around both, and no more.

### What the gates found

The arc's last step ran every gate on the finished tree, and `just bench-cores` found one movie worse on twelve workers than at the yardstick: `reels/naturalistic.liven`'s sweep at 352 / 4,053 ms, wall / processor, against 261 / 741, with 11.5 cores busy and 19.6× the processor time of one worker. A sample put about 1,430 of its busy samples in `swift_retain` and `swift_release` called from the closure of `ParamReader`, the one param reader a thread that "One pass value down a chain, and no closure a formula" made, and about 400 in `os_unfair_lock` waits under `Bingo.Compiled.bare`. Both were contention on one line every core shares. The reader held the scene as an `Unmanaged` and took it with `takeUnretainedValue()`, which still retains what it gives, so every moving param read on every core counted the one scene up and down; it now reads through `_withUnsafeGuaranteedRef`, which retains nothing. A `fn`'s bare form was found under its routine's lock at every call, and once its frame formulas ran flat `naturalistic` called one from all twelve cores at once; the first form settled for good is now written once before an atomic flag and read with no lock (`Routine.settledForm`, `record`). The sweep then read 44 / 382 on twelve workers and 196 / 196 on one.

`just bench-bingo` then read one row past its mark, `liven check` on `individual` at 4,467 ms against 4,299 (1.039, mark 1.026), its load level at 0.995. Base and head sampled side by side put the difference in the check's summary: 149 samples in `untypedFormulas`, the walk of every formula's kind ("Every formula's kind"), which the base did not have, about 3 µs for each of `individual`'s 46,836 formulas. Most of them read nothing and are folded where they are read ("A formula that reads nothing, worked out where it is read"), so their kind is their value's: the walk now takes it from `Kept.folded` and reads none of them, and since such a formula never reaches the sweep it is never noted as worked out the slow way (`BingoKindsTests`). Three pairs of runs read base and head at 4,365 / 4,357, 4,363 / 4,379 and 4,350 / 4,715, the last the first run after a build.

The settled form's fast path then read `flat loop` 1.117 and 1.063 against marks of 1.091 and 1.050, where the two runs before it read 1.021 and 0.930: the workload asks `bareLoop` for its form at every evaluation, and the two fields the fast path reads carried Swift's dynamic exclusivity checks. Written once before the flag that publishes them, they are now `@exclusivity(unchecked)`, and the row read 0.941 at five rounds.

The last `just bench-bingo` against `deeaf493`, run alone, read no row past its mark; `flat loop` read 0.876, `flat formula` 0.928, the load of `behaviors` 0.747 and of `follow-in-depth` 0.678 on the wall, and `check` on `individual` 1.016. `./check-tests`, 5,396 tests, and `./check-looks`, 96 looks, are green.

A fresh sample of `jaunt-moves` and `ground` on twelve workers, three loads each, found every wait a calling thread's join (`_pthread_join`), no lock waited on, and no frame of Liven's holding the sweep: the flat program's `Row.exec` is the largest of Liven's own by self time in both, beside reference counting, copying and dictionary lookups spread through pose building. What is left is what a frame-by-frame sweep costs, which the sweep in columns is briefed from.

### The arc, before against after

`just bench-cores`, ms, the median of five runs, the yardstick at `deeaf493` → the arc's end; the sweep as wall / processor:

| Movie | load, 1 | load, 12 | sweep, 1 | sweep, 12 | speedup | inflation | busy cores |
|---|---|---|---|---|---|---|---|
| `reels/ground.liven` | 2,284 → 911 | 632 → 272 | 2,190 / 2,149 → 825 / 824 | 550 / 4,786 → 193 / 1,489 | 3.98× → 4.27× | 2.23× → 1.81× | 8.7 → 7.7 |
| `reels/jaunt-moves.liven` | 2,728 → 1,045 | 2,257 → 488 | 2,093 / 2,086 → 547 / 546 | 1,737 / 3,770 → 181 / 667 | 1.20× → 3.02× | 1.81× → 1.22× | 2.2 → 3.7 |
| `reels/jaunt-behaviors.liven` | 1,942 → 740 | 814 → 310 | 1,820 / 1,585 → 640 / 639 | 720 / 2,500 → 217 / 979 | 2.53× → 2.95× | 1.58× → 1.53× | 3.5 → 4.5 |
| `reels/naturalistic.liven` | 1,702 → 1,049 | 1,598 → 895 | 420 / 331 → 198 / 197 | 261 / 741 → 45 / 389 | 1.61× → 4.40× | 2.24× → 1.97× | 2.8 → 8.6 |
| `reels/motion.liven` | 566 → 423 | 589 → 419 | 486 / 483 → 353 / 352 | 500 / 490 → 354 / 354 | 0.97× → 1.00× | 1.01× → 1.01× | 1.0 → 1.0 |
| `reels/materials.liven` | 302 → 268 | 297 → 282 | 223 / 221 → 204 / 204 | 234 / 536 → 224 / 565 | 0.95× → 0.91× | 2.43× → 2.77× | 2.3 → 2.5 |
| `Examples/beads.liven` | 62 → 42 | 58 → 41 | 7 / 7 → 6 / 6 | 8 / 7 → 6 / 6 | 0.88× → 1.00× | 1.00× → 1.00× | 0.9 → 1.0 |
| `spikes/target-frames/individual.liven` | 9,210 → 8,781 | 4,261 → 3,517 | 1,075 / 1,073 → 826 / 825 | 751 / 1,479 → 660 / 1,101 | 1.43× → 1.25× | 1.38× → 1.33× | 2.0 → 1.7 |

On twelve workers the sweep of `ground` takes 2.8 times less wall clock than at the yardstick, `jaunt-behaviors`' 3.3 times and `naturalistic`'s 5.8 times; `jaunt-moves`' read 1,737 ms at the yardstick and 744 in the brief, so 4 to 10 times. Their cold loads on twelve workers take 1.8 to 4.6 times less, and on one worker 1.6 to 2.6 times less. `individual`, whose load is not its sweep, is 18% faster on twelve workers, and `motion` and `materials`, which sweep on one thread or a few things, are level within the Mac's drift.

The growth in processor time from one worker to twelve stands at 1.22× for `jaunt-moves`, 1.53× for `jaunt-behaviors`, 1.81× for `ground` and 1.97× for `naturalistic`, short of the 1.1× the brief set as the target, which twelve separate processes reach. `jaunt-moves` still keeps under four cores busy, since six of its 48 pieces hold nearly all its work ("Why `jaunt-moves` keeps two to four cores busy"), and a finer grain was read again with the frozen read side and did not pay. Both are the next piece's to answer, the sweep run over a formula's frames at once.

## The target movie's load, every core fed

The target movie, `spikes/target-frames/individual.liven`, loads in about 3.4 s on twelve workers, and for about 70% of that wall clock one thread works while the other eleven wait. The arc that follows "Bingo's sweep, bare" splits, or makes cheap, the serial passes over every thing that hold the build and the sweep. The yardstick is the cold load's wall clock on twelve workers, with each phase's cores busy, its processor time over its wall clock, read beside it: `liven timing --load` prints each phase's wall clock, processor time and cores busy, and `just bench-cores` prints the target movie's phases as a table of their own.

### The yardstick

`just bench-cores spikes/target-frames/individual.liven` at `e84465a0`, the median of five runs, the disk cache off, the Mac's load average 8 to 23 from other work. Each phase of the first cold load, ms:

| Phase | Wall (clock), 1 worker | Wall (clock), 12 workers | Processor (all cores), 12 workers | Cores busy, 12 workers |
|---|---|---|---|---|
| expand | 3,597 | 707 | 6,755 | 9.6 |
| build | 1,865 | 1,527 | 2,302 | 1.5 |
| sweep | 806 | 629 | 1,072 | 1.7 |
| rest | 2,182 | 461 | 3,010 | 6.5 |

The whole cold load reads 8,507 ms of wall clock on one worker and 3,375 on twelve. The build and the sweep are 2.2 s of the 3.4 and keep fewer than two cores busy; expand and rest are split already and cost twice and 1.4 times the processor time of one worker for it.

### `readShapeActs`, made cheap

A sample of three cold loads on twelve workers, credited by line, put 793 samples in `Scene.Builder.readShapeActs`, the serial pass that reads every shape's acts and makes its actor. They were spread over the table reads of each shape rather than held by one: `Scene.readFrame` 139, rebuilding the list of keys a kind takes by filtering the whole key table for every shape with a `frame` and casting each value up to three times; `made` 80 and `inheritedJaunt` 61, each walking up every group above the shape with a fresh `Set` at each call, nearly all of it the set's hashing; copies of the whole `Actor` at each `actors[actors.count - 1]` read and each `checkFramed…` call; and a copy of the `Style` at each read of `env.style`.

What changed: each kind's frame keys are worked out once for the process (`Scene.knownFrameKeys`); the jaunt and the material name a thing in each group takes are worked out once for all groups (`Builder.nearestUp`, `jauntsUp`, `materialsUp`); each shape's actor is made in a local and appended once; the shape's own material and jaunt are read once rather than twice; `reading(pull)` is skipped for a shape with no `glow`; and `readFrame` casts each value once. A second sample put 406 samples in the pass, about half.

A split by thing was tried for what was left that reads nothing shared, each shape's `frame` read across the cores before the serial pass: the build read 1,340 ms of wall clock against 1,350 without it, within the noise, for 370 ms more processor time, since every worker retains the same `Bingo.Kept` values the uses of a member share. It was taken out. What the pass still holds is the act readers, which write the `Env` as they read (`env.sources`, the style swap of a far thing's `reading`, `env.miss`), so they are not split as they stand.

The yardstick's median beside three cold loads by `liven timing --load` after, the Mac's load average 3 to 9, ms:

| Phase | Wall (clock), before | Wall (clock), after | Processor (all cores), before | Processor (all cores), after | Cores busy, after |
|---|---|---|---|---|---|
| build | 1,527 | 1,335 to 1,372 | 2,302 | 2,122 to 2,146 | 1.6 |

### The builder's other passes

A sample of three cold loads on twelve workers, the loading thread read apart from the workers, put the build's other serial passes at, in samples: `buildShapes` 732, of which the loading thread's own share of the split made 265 and the serial placing pass after it most of the rest; `finishActs` 482; `readStates` 388; `checkActs` 181; `readGroupActs` 100; `readLookups` 84; and the builder's release, freeing every shape's table at the end of the load, 46 a load. Most of it was the same kind of cost `readShapeActs` had: a whole `Actor` copied for each thing a loop walked (`for a in groups + actors` in `checkActs`, `for (n, a) in actors.enumerated()` in `checkPaint` and the `op` cycle check, `for a in actors` in `checkMaterialLook`); a string built for every thing before any refusal needed it (each shape's two paint keys in `checkPaint`, each pose entry's place in `readStates`); a dictionary and a fresh `Set` for each group walk in `resolveMaterials` and `resolveJaunts`, which run twice; and a linear search of the key table for each `frame` chain in `frameOrder`.

What changed: each shape's resting place, its size, tilt, skew, pivot, place and address, is worked out beside its make on the workers (`Builder.place`), the serial pass keeping only what writes, the `id`s, the sources and the append, and a refusal of the place still thrown at its own shape in entry order; the loops read each thing through its array and copy one only where it holds what the loop checks (a move along a track, an `op`, a change of paint, a morph, a mesh); a refusal's place is an `@autoclosure` and a paint key's table is read only for a thing whose moves change paint; the group walks keep their answers in an array by index and stop after as many steps as there are groups; `frameOrder` looks each key up in `Scene.frameKeyPlaces`; and the builder with the shapes' tables is let go of on a thread of its own once the sweep has read them (`Scene.letGo`).

Two cold loads by `liven timing --load` after, the Mac's load average 3 to 6, ms:

| Phase | Wall (clock), before | Wall (clock), after | Processor (all cores), after | Cores busy, after |
|---|---|---|---|---|
| build | 1,335 to 1,372 | 1,082 to 1,107 | 2,201 to 2,221 | 2.0 to 2.1 |

The whole cold load reads 2,917 to 2,934 ms of wall clock on twelve workers. What keeps the build under four cores busy now is the act readers of `readShapeActs` and `readGroupActs`, which write the `Env`, and the states' gos, which merge into each thing's moves in order.

### The checks after the builder

The step-3 sample put the passes `Scene.init` runs after the builder at, in samples over three loads: `checkBuilt` 241, nearly all of it `checkDeepPhysics` (a list of every group and actor copied whole and joined into a second list before a thing's `physics` was read) and `makeStandings` (`groups + actors` copied for the `stand` refusal and each actor copied again for `facing`, `held` and `shapes`); `formPlaces` 161, each actor copied by `enumerated()`, each flat shape's table asked for five keys and `meshRoots` casting every shape three times before asking whether it had a place; and `ActorCells.init` 152, the whole list of actors and groups joined into one copy to read each thing's `material`.

What changed: those loops read each thing through its array; `meshRoots` asks for the place first; `ActorCells` reads `madeOf` through the index; and each shape's place in `formPlaces`, or its refusal, is worked across the cores above the build's floor, each range stopping at its first refusal and the ranges taken in order, so the refusal thrown is still the first in the file. Split, the `is Form` cast every shape made contended across the workers, 299 samples against 22 on one thread, so a shape answers it by its own witness, `Shape.standsInDepth`.

Two runs of three loads by `liven timing --load` after, the Mac's load average 3 to 6, ms:

| Phase | Wall (clock), before | Wall (clock), after | Processor (all cores), after | Cores busy, after |
|---|---|---|---|---|
| build | 1,082 to 1,107 | 888 to 949 | 1,990 to 2,069 | 2.2 |

The whole cold load reads 2,753 to 2,919 ms of wall clock on twelve workers. What is left of these passes is the copy of every actor into `ActorCells`' storage, which the scene reads its things through and which a frame never copies again.

### The sweep's serial passes

A sample of three cold loads on twelve workers put the passes `sweepLoad` runs before the sweep of `frame` formulas at, in samples on the loading thread: `workThingStirs` 210, `clipOnlyUnions` 200, `checkReads` 169, `makeValueSpans` 60, `workActStrikes` 60 and `DrawOrder.init` 21. Each began with `groups + actors`, a copy of every thing into a new array, or walked every thing and copied it whole to find the few that hold what it asks: a `frame` formula, a move, a `fly`, an `op = "union"` path. `readEdges` and `clipOnlyUnions` looked every `frame` key up by name for every thing, about twenty finds a thing; `clipOnlyUnions` read a use's params' formulas once for every thing in the use; and the stirs walk worked each operand's groups' own stirs out again for every operand of a path.

What changed: each pass asks a thing through its array whether it holds what the pass reads (`Scene.framed`, `Enter.isFly`) and copies only those that do; a thing's chains are walked by `Scene.frameOrder`, in the order the key table gives; a use's params are read once; the stirs walk keeps each group's own stirs for the walk of one path, under the same path and with what they reach already kept, so the answer is the one it would work out again; and `readEdges` and `clipOnlyUnions` are split across the cores in pieces above a floor (`Scene.readsFloor`, `Scene.buildFloor`), each piece stopping at its first refusal and the pieces gathered in order, so the reads are made as one thread makes them and the refusal thrown is the first in the file. `readEdges` split bought 40 ms of wall clock for 80 ms of processor time; `clipOnlyUnions` split bought 30 ms for none.

What stays serial is `workThingStirs`, about 45 ms a load: each thing's stirs are read through the stirs of the things it reads, kept in one memo the walk shares, so it is not split as it stands, and nothing it could run beside is worth a thread (`DrawOrder.init`, the one pass that reads none of it, is about 6 ms). The sweep of `frame` formulas, about 225 ms, is the next step's.

Two runs of three loads by `liven timing --load` after, the Mac's load average 7 to 12, ms:

| Phase | Wall (clock), before | Wall (clock), after | Processor (all cores), after | Cores busy, after |
|---|---|---|---|---|
| sweep | 680 to 703 | 416 to 422 | 994 to 1,025 | 2.4 |

The whole cold load reads 2,540 to 2,605 ms of wall clock on twelve workers.

### The sweep's rows, and its readers of the simulation

After the passes above, the sweep of `frame` formulas was what was left of the sweep phase, and on the loading thread most of its own share was the serial loop after the pieces that made each frame's row with its draw order (`DrawOrder.frameOrder`, which looks every member's pose up in the runs), about 108 samples over three loads. Each frame's order reads that frame's poses alone, so the orders of the frames where something was posed anew are now worked across the cores once the runs are joined, and the loop only gathers them into rows: about 29 samples. The first frame was already split by thing; dealt in smaller pieces, as the later frames are, it bought nothing, and was left as it was.

Two readers of the simulation copied more than they read: `Scene.materialNumber` handed the whole `Actor` to `writtenNumber` to read its `physics`, and every reader of the store copied the whole `SimulationStore`, a dozen arrays, under `storeLock`, with the other workers waiting. `materialNumber` now reads `physics` through the actor's pointer, and the store is published in a box (`StoreBox`), so a reader takes one reference under the lock and reads the store where it stands.

Two cold loads of the target movie by `liven timing --load` after, the Mac's load average 9 to 17, ms:

| Phase | Wall (clock), before | Wall (clock), after | Processor (all cores), after | Cores busy, after |
|---|---|---|---|---|
| sweep | 416 to 422 | 368 to 375 | 1,041 to 1,096 | 2.8 to 2.9 |

The whole cold load reads 2,559 to 2,634 ms of wall clock on twelve workers. The reels' sweeps, one cold load each by main's build at `e84465a0` and after, ms of wall clock (processor):

| Movie | Before | After |
|---|---|---|
| `jaunt-moves` | 175 (650) | 147 (656) |
| `ground` | 191 (1,509) | 193 (1,773) |
| `naturalistic` | 47 (408) | 44 (454) |
| `jaunt-behaviors` | 229 (1,029) | 189 (890) |

`ground` and `naturalistic` read no simulation, and their rows were 33 and 8 ms of their sweeps; one load each on a Mac at a load average near 10 does not resolve that, and the gate's quiet bench reads them again.

### The rest phase's serial passes, and expand's

Sampled on the loading thread over three loads, the rest phase's own share was about 140 samples in `RestPoses.make` outside its two splits, 70 in `makeChangeSpans` and 30 in the crowded-staging notes, beside a protocol cast on every shape for the light edge's shapes. Each was a copy or a walk repeated:

- `makeChangeSpans` walked `groups + actors`, a new array of every actor copied whole; it now reads each thing's stirs by its place, from the stirs the load already kept.
- `RestPoses.make` read each thing's own settle through a copied actor, walked every group chain to the top again for each thing beneath it, and unpacked the shapes' results by four maps over the array; it now reads the kept stirs by place, works each group's frame settle once from its parent's, and unpacks the four columns in one pass.
- The staging notes copied every shape before skipping a cast member's; the skip is read first.
- The light edge's cast to `Outlined` is split across the cores above the build's floor.

Expand's serial share on the loading thread was already small: of about 580 samples over three loads, 473 were the wait on its bodies and about 60 the release of their work. What was left was `sortByZ`, about 30 samples, which read each shape's `in`, `z` and template once more and walked each shape's stacks with a set made for it; the reads are split across the cores above the build's floor, the groups an `in` names added in shape order after, and `DrawOrder`'s stacks are held in arrays by group. The release is the memory of the bodies' own work, and stays where it is.

Two cold loads of the target movie by `liven timing --load` after, the Mac's load average 9 to 10, ms:

| Phase | Wall (clock), before | Wall (clock), after | Processor (all cores), after | Cores busy, after |
|---|---|---|---|---|
| expand | 690 to 730 | 658 to 662 | 6,363 to 6,522 | 9.7 to 9.9 |
| rest | 453 to 461 | 346 to 358 | 3,056 to 3,089 | 8.6 to 8.8 |

The whole cold load reads 2,313 to 2,379 ms of wall clock on twelve workers.

### Expand's and rest's processor on twelve workers

On twelve workers expand spent about twice the processor it spends on one (3,300 ms), and rest about 1.46 times its 2,095 ms. A pure loop of arithmetic split the same way costs the same per step on one thread and on twelve, so the growth was the load's own. The workers were sampled through three cold loads on each count and the samples credited to their Liven callers.

Expand had three causes, the last of them the largest:

- **Nested splits.** Each cast member body keeps its `let`s by the reach graph's waves (`keepingLets`), and it split each wave across `Cores.workers`, twelve, from inside a body already on one of twelve workers. So up to a hundred and forty-four threads ran at once, each made with an 8 MB stack and joined per wave: `_pthread_create`, `_pthread_join`, `__ulock_wait` and `mach_vm_deallocate` stood under `keepingLets` on twelve workers and nowhere on one. A probe giving the bodies' waves one worker took about 500 ms of processor off expand and no wall clock. `Cores` now gives each split's worker its share of that split's workers, the workers over its threads and at least 1 (`Cores.share`, `Cores.shared`). A split started on a worker takes no more than its share, so twelve bodies each work their waves in order, and a round of two bodies gives each six. A split started on a thread no split made still has every core (`CoresTests`).
- **Keepable walks.** Every use worked out again which of its program's `let`s and `fn`s may be kept: four walks of the program per scope, its program's whole reach each time. They are now kept once for a program family by the beats and frame they were asked with, in the family's `InputsMemo` (`Program.keepableNames`).
- **Scope copies per formula.** `BingoValues.evaluate` worked each `=` value of a table through `Bingo.evaluate(_:in:)`, which boxes the whole `Scope` for every formula: a copy of its program, beats, lists, style, light and kept table, a retain of each and a release after. The values of one table now share one box (`Bingo.evaluate(_:held:)`).

What is left is diffuse: the retains and releases of shared references, and allocations, grow from about a tenth of a body's samples on one worker to about a fifth on twelve, spread over every reader of a `Scope` and a `Style`. No one owner holds more than a few percent.

Rest has no shared cause. Its work is the posing of every resting thing in chunks across the cores. On twelve workers its samples grow by about 1.36 times and every large owner grows alike:

- Core Graphics' clipping of each clip-only union's outline (`clipOnlyOutline`, through `CGPathCreateCopyByNormalizing` and Clipper) from 2,925 to 3,675 samples.
- `framePose` from 1,222 to 1,760.
- `lineScale` from 588 to 892.
- The allocator's own frames about doubling.

It reads as memory traffic shared by twelve cores rather than anything waited on: the 723 `__ulock_wait` samples on twelve workers are the loading thread's join, not a lock. It is recorded here as such.

Three cold loads of the target movie by `liven timing --load` on twelve workers after, and one on one worker, ms:

| Phase | Wall (clock), before | Wall (clock), after | Processor (all cores), before | Processor (all cores), after | Processor on one worker, after | Growth, after |
|---|---|---|---|---|---|---|
| expand | 658 to 662 | 594 to 624 | 6,363 to 6,522 | 5,482 to 5,660 | 3,458 | 1.6 |
| rest | 346 to 358 | 363 to 365 | 3,056 to 3,089 | 3,087 to 3,167 | 2,173 | 1.45 |

The whole cold load reads 2,324 to 2,368 ms of wall clock and 11,802 to 11,993 ms of processor on twelve workers. It reads 7,762 ms of wall clock on one worker.

### The arc's gates, and where the load stands

`./check-tests`: 5,399 tests green. `./check-looks`: 96 looks, none differ. No function in `Sources/` is past 400 lines (`FunctionLengthTests`). `just bench-bingo`: every load and `liven check` level or faster, the target's cold load 0.668 and `check` on it 0.743 of the base, and one workload past its mark, `kept answers 8`, whose base ran from 3,313 to 5,220 ns in the same sitting; read alone, the two are equal. It is named in "Bingo never slower".

`just bench-cores spikes/target-frames/individual.liven`, the median of five runs, the disk cache off, the Mac's load average 6 to 8. Before is the yardstick at `e84465a0`, at a load average of 8 to 23; after is at `3f0a9bb7`. Each phase of the first cold load, ms:

| Phase | Wall (clock), 12 workers, before | Wall (clock), 12 workers, after | Processor (all cores), 12 workers, before | Processor (all cores), 12 workers, after | Cores busy, before | Cores busy, after | Wall (clock), 1 worker, after |
|---|---|---|---|---|---|---|---|
| expand | 707 | 576 | 6,755 | 5,377 | 9.6 | 9.3 | 3,361 |
| build | 1,527 | 922 | 2,302 | 2,042 | 1.5 | 2.2 | 1,378 |
| sweep | 629 | 356 | 1,072 | 1,023 | 1.7 | 2.9 | 643 |
| rest | 461 | 345 | 3,010 | 3,068 | 6.5 | 8.9 | 2,102 |

The whole cold load reads 2,256 ms of wall clock on twelve workers against 3,375 before, and 7,535 on one worker against 8,507. Twelve workers buy 3.3 times where they bought 2.5.

What each part bought, as the sections above read it:

- The builder's passes: `readShapeActs` halved by reading each shape's tables once and copying no whole `Actor`, and its other passes made to read each thing through its array, with each shape's place worked beside its make on the workers.
- The checks after the builder: read through the arrays, with the shapes' places split.
- The sweep's serial passes: they copy only the things that hold what they read, and two of them are split.
- The sweep's rows: worked across the cores, and the simulation's readers no longer copy the store.
- Rest's serial passes and expand's `sortByZ`: made to read through the kept stirs and split above the floor.
- Expand's processor growth: a nested split no longer runs past the cores it was given, the keepable walks are made once a family, and a table's formulas share one scope.

Two phases still keep fewer than four cores busy:

- **The build, at 2.2.** What is left serial there is the act readers of `readShapeActs` and `readGroupActs`, which write the `Env` as they read: a split of them would first need the `Env`'s writes gathered and replayed in order. Beside them are the states' gos, which merge into each thing's moves in order, and the copy of every actor into `ActorCells`.
- **The sweep, at 2.9.** What stays serial is `workThingStirs`, about 45 ms, whose walk shares one memo of what each thing reads, and the first frame's posing. The pieces and the rows are split.

The reels, one run of `just bench-cores` at `3f0a9bb7` with the Mac's load average rising from 10 to 17 through it, so its twelve-worker column reads high, ms:

| Movie | Load, wall (clock), 1 worker | Load, wall (clock), 12 workers | Sweep, wall (clock) / processor, 1 worker | Sweep, wall (clock) / processor, 12 workers | Busy cores |
|---|---|---|---|---|---|
| `reels/ground.liven` | 883 | 270 | 802 / 801 | 195 / 1,729 | 8.9 |
| `reels/jaunt-moves.liven` | 950 | 429 | 484 / 484 | 152 / 689 | 4.5 |
| `reels/jaunt-behaviors.liven` | 694 | 281 | 597 / 596 | 194 / 902 | 4.6 |
| `reels/naturalistic.liven` | 1,068 | 909 | 198 / 197 | 47 / 473 | 10.1 |
| `reels/motion.liven` | 424 | 426 | 355 / 351 | 358 / 354 | 1.0 |
| `reels/materials.liven` | 262 | 243 | 201 / 201 | 188 / 322 | 1.7 |
| `Examples/beads.liven` | 42 | 42 | 6 / 6 | 6 / 6 | 1.0 |

### The census of the sweep, before the sweep in columns

These readings were taken at `60719ee2`, before this arc, by a throwaway probe that counted every working of a `frame` formula in the load's sweep and every pose. A column is one formula of one thing at one key and one link of its chain, worked out at each frame it is posed at. A column's length is the count of its workings. A distinct pose is a thing posed at one time over one set of frames, however many readers asked for it.

| Movie | Framed things, frames | Workings | Flat, on the tree | Columns | Column length: median, longest | Workings in columns of 128 or more | Folded answers | Distinct poses | Things posed |
|---|---|---|---|---|---|---|---|---|---|
| `individual` | 41,316, 301 | 49,260 | 36,127, 13,133 | 12,763 | 2, 6 | none | 242,162 | 189,992 | 92,560 |
| `ground` | 70, 1,681 | 225,294 | all flat | 70 | 1,681, 1,681 | all | 2 | 330,006 | 466 |
| `jaunt-behaviors` | 80, 1,741 | 162,578 | 152,132, 10,446 | 96 | 1,741, 4,126 | 162,144 of 162,566 | none | 250,685 | 792 |
| `jaunt-moves` | 244, 6,878 | 125,261 | all flat | 296 | 89, 4,838 | 97,713 of 115,231 | none | 264,023 | 4,335 |
| `naturalistic` | 25, 1,201 | 20,417 | all flat | 17 | 1,201, 1,201 | all | 8 | 20,478 | 78 |

The target movie's formulas are many short columns: 41,316 things, each worked out at a frame or two, most of their answers folded before the sweep. The reels' formulas are few long columns, a column the whole length of the movie. So the sweep in columns is the reels' work, and none of it is this movie's. The target's poses were each its own: 189,992 distinct poses of 92,560 things, about two a thing, and its sweep's rows 38 ms beside 425 ms of pieces. `ground`'s 466 things were posed 330,006 times distinct, and asked for again inside other poses 599,782 times, its eight rigs reading their parts.

The sweep's self time by kind, on one worker, the samples of three loads under `Scene.sweepFrames` each grouped by the kind of its own frame, percent:

| Kind | `ground` | `jaunt-moves` | `jaunt-behaviors` |
|---|---|---|---|
| copying | 19.2 | 19.3 | 21.4 |
| reference counting | 17.7 | 21.8 | 19.9 |
| the evaluator | 14.8 | 12.3 | 9.0 |
| hashing and lookups | 7.6 | 10.7 | 15.5 |
| posing and its math | 9.2 | 4.8 | 5.8 |
| exclusivity checks | 7.1 | 4.1 | 3.3 |
| allocating | 5.6 | 5.1 | 5.8 |
| reading the scene | 4.1 | 6.4 | 2.2 |
| strings, casts and metadata | 2.9 | 3.7 | 6.0 |
| the pass's memos | 0.3 | 0.2 | 0.3 |
| the rest, each small | 11.6 | 11.6 | 10.6 |

The evaluator's own code is a tenth to a seventh of the sweep. Copying and reference counting together are two fifths of it, and hashing a tenth. That is where a sweep in columns would save: a column worked as one loop over its frames copies the scope and looks its names up once, not once a frame. The pass's memos, once a fifth of the sweep through the thread dictionary, are a fraction of a percent since they went through a pthread key.

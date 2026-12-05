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

<!-- tug-brief: 971dac94 -->
# Bingo's sweep, bare

**Purpose:** A movie's load spends most of its time in the sweep of its `frame` formulas, and twelve cores buy only 2.3x to 4.3x of that sweep. The want is a sweep several times faster, by changing how Bingo executes rather than by more small repairs.

---

## Purpose {#purpose}

The last arc, `bingo-fast-paths`, took copies, hashing and waits out of Bingo's load paths one at a time. The user then turned the question around (2026-12-20):

> We did just a bunch of small-scale/micro optimizations for Bingo. What if I turned this around and said we could change the way Bingo executes, because I want it to run 2x–5x faster... or more! Computers are fast these days, you know?

and, on reading that twelve workers cost far more processor time than one:

> Isn't there some read-only or shared memory mechanism here we can use to make this vastly cheaper and *actually* reap the benefits of throwing more cores at the work?

This brief holds what was measured to answer both, and the decisions for the first of three pieces of work: every evaluation made cheap, and the cores actually used, inside today's frame-by-frame sweep. The two pieces after it, the sweep rebuilt around columns and the target movie's load, are promised on the same cycle and are briefed when their readings are in.

The readings below were taken on main at `c9287d34`, on a Mac with twelve performance cores, with the disk cache off. The samples and throwaway programs behind them were kept in the ignored `scratch/bingo-columns/` and are not durable; the numbers here are the record.

---

## Evidence {#evidence}

**[F01] The sweep is the load for the three reels.** `liven timing <movie> --load`, cold: `reels/jaunt-moves.liven` sweeps 1,921 ms of a 2,489 ms load on one worker, `reels/jaunt-behaviors.liven` 1,403 of 1,493 and `reels/ground.liven` 1,946 of 2,022. **(verified)**

**[F02] Twelve workers buy 2.3x to 4.3x, and the work gets dearer as it spreads.** Sweep wall and processor ms, one worker against twelve: `jaunt-moves` 1,921 / 1,920 against 744 / 3,104; `jaunt-behaviors` 1,403 / 1,400 against 610 / 2,256; `ground` 1,946 / 1,943 against 456 / 4,370. Processor time grows 1.6x, 1.6x and 2.2x. **(verified)**

**[F03] The loss is sharing inside one process, not the Mac.** Twelve separate `liven` processes run at once, each loading on one worker, read 2,065 to 2,151 ms of sweep processor time for `ground` (1,939 alone) and 1,993 to 2,030 for `jaunt-moves` (1,993 alone): 0 to 9% more. One process on twelve workers reads 4,616 and 2,980. **(verified)**

**[F04] `jaunt-moves` keeps only about four cores busy.** On twelve workers its sweep takes 2,980 ms of processor time over 714 ms of wall; `ground` takes 4,616 over 481, about ten cores. Part of the `jaunt-moves` sweep is serial or unevenly split. Which part was not found. **(verified as a ratio; the cause is not known)**

**[F05] Against a clean split of today's one-worker cost, about 3x to 4x of wall time is on the table before any evaluation gets cheaper.** `ground` reads 481 ms against 1,945 / 12 = 162; `jaunt-moves` 714 against 166. **(arithmetic on verified readings)**

**[F06] The evaluator's own code is about a sixth of the time; the rest is what surrounds it.** Self time from `sample` on one worker, idle waits left out: `jaunt-moves` 16% in `Bingo.*`, 32% copying, reference counting and allocating, 22% hashing, strings and bridging; `ground` 17%, 36% and 15%. On twelve workers the shares are the same within a few points (17 / 34 / 21 and 19 / 40 / 16). **(verified; the grouping is by symbol name and is approximate)**

**[F07] The traffic has named causes.** Each outermost runtime frame on twelve workers was credited to the Liven frame that called it. In samples, `ground` then `jaunt-moves`: thread-dictionary lookups (`PoseMemo.current`, `MomentMemo.current`, `FrameLetMemo.current` in `Sources/LivenKit/MomentMemo.swift` and `FormulaCount.count()` in `FrameKeeping.swift`, each `Thread.current.threadDictionary[slot] as? …`) 845 and 324; the tree's calls, names and argument lists (`Bingo.Context.call`, `name`, `values`, `value`) 756 and 680; pose building (`Scene.applyFrame`, `pose`, `posed`, `framePose`) 756 and 398; `Scene.material(of:)` and `Style.material(_:)`, which copy a whole `Style`, 0 and 462; a closure allocated per formula in `Scene.runLink` (`Sources/LivenKit/Scene.swift`) small and 326; reads back into the scene (`Scene.read`, `readRoute`, `strikeValue`) 388 and 410. **(verified)**

**[F08] Thread-local lookups are 12% to 22% of the sweep on one worker.** About 640 of `ground`'s 2,983 sweep samples and about 270 of `jaunt-moves`'s 2,164 sit under the four lookups of [F07]. **(verified)**

**[F09] In `jaunt-moves`, a speed read is the sweep.** About 89% of the sweep's samples sit under `Scene.speedRead` (`Sources/LivenKit/CarriageReads.swift`), reached from `Bingo.Context.read`: it goes on to `movingVelocity`, `actsPlace`, `pose` and `framePose`, posing the thing again at an earlier moment and running its formulas again. `unit(vel())` is called 245,250 times in the load, which puts a read near 9 µs. **(the share is verified; the 9 µs is a division, not a direct timing)**

**[F10] In `ground`, the skeleton check and the route reads are the sweep.** `Scene.checkSkeletons` holds 2,275 of 2,983 sweep samples and `Scene.readRoute` 1,148. **(verified)**

**[F11] A census of the frame chains: almost nothing runs flat, and everything in the reels is typeable.** A temporary count in `Scene.runLink`, one load each through `liven check`:

| | `jaunt-moves` | `jaunt-behaviors` | `ground` | `individual` |
|---|---|---|---|---|
| Distinct formulas | 293 | 96 | 68 | 46,836 |
| Worked out | 185,255 | 217,379 | 911,480 | 131,098 |
| Run flat | 0 | 0 | 716,466 | 38,369 |
| On the tree, no flat routine | 185,255 | 217,379 | 6,726 | 92,729 |
| On the tree, routine yielded | 0 | 0 | 188,286 | 0 |
| Answered from a stamp or the pass memo | 0 | 15,923 | 0 | 175,162 |

Every value the three reels give is a number, a point or a point in depth. In `jaunt-moves` every working reads `pose` and a speed reader, and 83,514 also read a strike. In `ground` the 716,466 flat workings are ten formulas that read `t` alone, and the 188,286 that yield are 56 formulas that read `travel`. `individual` gives words in 17% of its workings and lists in 6%, and 80,812 of its workings read nothing at all. The count covers `runLink` only: a skeleton's reach and look formulas and the camera's are not in it. **(verified)**

**[F12] A formula of `t` alone is worked out again for each thing.** From [F11]: ten formulas, 716,466 workings in `ground`. Such a formula has one value a frame. **(verified count; that all the repeats share a time is inferred from the formulas reading nothing else)**

**[F13] The arithmetic's ceiling is about 180x.** `liven timing --load --bingo-calls` on `jaunt-moves` reads `fn lengthened` (`Sources/LivenKit/BuiltInBehaviors.swift`, the `stretch` behavior) at 665 ms own time over 490,500 calls and `fn times` at 215 ms over 245,250: about 3.7 µs a frame for the matrix `times(lengthened(…), lengthened(…))`. The same arithmetic written by hand as columns of doubles reads 20 ns a frame. The profile's own clock reads add a little to the first figure. **(verified)**

**[F14] Swift written bare scales cleanly and matches C.** One formula over two million values, processor ns a value, one thread then twelve with every thread doing the whole work: a shared tree of enum nodes 20.3 and 17.1; a shared tree of class nodes 19.5 and 20.7; a flat program over plain data 8.8 and 8.3; compiled by hand over bare doubles 2.1 and 2.2. The same by hand in C reads 2.8. None inflates on twelve threads, the shared trees included, since a walk that only borrows its nodes is not reference counted. **(verified, on a toy; it shows the language is not the limit, not what Bingo will read)**

**[F15] `individual`'s load is a different problem.** `spikes/target-frames/individual.liven` loads cold in 8,630 ms on one worker and 3,324 on twelve: expand 3,372 / 684 wall, build 1,742 / 1,421, sweep 992 / 671, rest 2,468 / 496. `Bingo.*` is 2% to 3% of its self time, hashing, strings and bridging 29% to 37%, and about 1 s of the rest poses is outline unions through CoreGraphics' clipper. Its cost is per formula ([F11]: 46,836 formulas, most worked once or twice), so nothing that batches over frames helps it. **(verified at this depth only; its callers were not broken down)**

---

## Decisions {#decisions}

**[B01] The work stays in Swift.** [F14] shows bare Swift at C's speed and scaling cleanly on twelve threads; [F07] shows the costs are in pose building, material lookups, scene reads and thread-locals as much as in the evaluator, none of which a Bingo in another language would move. Zig and Rust would also need a toolchain fetched to build, against the project's rule. One fallback is kept open and not taken: an inner loop that takes plain data in and out could move to C alone if it ever measures slower there.

**[B02] Wall time on twelve workers is the yardstick, with two readings beside it.** A person waits on the clock with every core running, so one worker is a lens for reading samples and never the result. Beside wall time each movie reads its processor growth from one worker to twelve, with a target near 1.1x since [F03] shows the Mac can do it, and how many cores its sweep keeps busy ([F04]).

**[B03] The new engine sits behind a switch a test withholds.** As `BingoCompiling` and `FrameKeeping` do, so every test can hold a load with it equal to a load without it, and the tree stays the oracle.

*As built:* no switch of its own. The yardstick step added `BareSweeping`, and no later step put anything behind it: each change landed on a path a switch already governs, a `frame` formula run flat under `BingoCompiling` and what is kept or folded under `FrameKeeping`, and each step's tests hold the load equal with those withheld, value for value and refusal for refusal. A switch that withheld nothing was taken out with its test, and the tree stays the oracle through the two that do.

**[B04] The pass's memos stop going through Foundation's thread dictionary.** [F08] makes this the largest single early win for `ground`. They travel in the sweep's context ([B05]) on the sweep's path; another reader of them may keep a cheaper thread-local slot.

**[B05] The sweep's hot path cannot be copied by accident.** The memos, the scratch memory and the pointer to the frozen scene travel as one `~Copyable` value passed down by `borrowing`. Swift's implicit copies are invisible ([F07]: a `Style` copied per material read), and this makes one a compile error where samples now have to find it.

*As built:* the value is `ChainPass`, made once for each walk of a thing's `frame` chain (`Scene.runChain`) from the thread's slots and borrowed by each link; it holds the pass's memos and one param reader a thread, whose single closure replaces the one made for every formula. It holds no scene pointer yet, since the frozen scene it would point at is [B07]'s, and no scratch, since nothing in the walk asks for one; both join it when they exist. The readers below a link, `Scene.read` and the moments, reach the memos through the thread's slot, as [B04] allows.

**[B06] Every expression gets one kind, fixed when the movie is read.** A number, a point, a point in depth, a turn or a transform has a fixed width in doubles; a list of lists such as a 2×2 matrix is a fixed shape. This is a rule of the language from here on. A formula that cannot be typed still runs, on the tree, and `liven check` notes it. [F11] shows the three reels are wholly typeable.

*As built:* `Bingo.Kind` and `Bingo.KindReading` (`BingoKinds.swift`) read a formula's tree for its kind, each built-in and each arithmetic link given its kind by running the evaluator's own function on sample values of its arguments' kinds, so the kind found is the kind the evaluator gives; `BingoKindsTests` holds them equal over every sweep example and the three reels at three times. `Scene.formulaKinds()` walks every thing's chains, reading each formula once for each `pose` kind it is given and once a use where it reads a moving param, the kinds of a scope's `let`s and `fn` calls shared by every formula of that scope and the built-ins' answers by the whole walk, which `BingoKindsTests` holds equal to each formula read alone; it is worked out when `liven check` asks for its summary, not on every load, since nothing in the sweep reads a kind until the bare frame formulas land, and the step that needs them at load moves the call there. Every example, the three reels and the target movie are wholly typed: `liven check` prints no note for any of them.

**[B07] What the sweep reads is frozen into plain tables after the build.** Actors, acts, routes, and each thing's material and style values resolved to numbers, with names as interned ids: no objects, no strings, no struct that holds a reference. Workers read them by pointer. This is the shared read-only memory the user asked for; it removes the counting of [F06] at its source and is what the bare engine needs to stand on.

*As built:* the tables sit inside `ActorCells`, the read-only store a scene already kept its actors and groups in, rather than beside it: each thing's material is frozen there when the scene is read as its five numbers (`MaterialNumbers`) and read by index (`Scene.materialNumbers(of:)`), so no reader copies a `Style` or resolves a `like` chain. The sweep's readers take the link they read in by its pointer (`read(_:in:reader:at:)`, `lookup(_:copy:in:)`, `readFixed(_:in:own:)` and the rest, the value-taking forms wrappers over them), since handing `kp.pointee` on, even to a `borrowing` parameter, copied the whole `Kept` at every read. A sample after the change shows neither copy; `jaunt-moves`' sweep on twelve workers takes about 18% less wall clock and 19% less processor time. The actors are still Swift structs that hold references, a few `Actor` copies (about 2% of the samples) remain where a helper takes one by value, and acts and routes are not yet frozen: those come with the reads the sweep fills ([B09]), which is where they are read. The grain was read again: 16 pieces a worker more than doubled the sweep's processor time and raised its wall clock, so the grain stays at four (`spikes/load-memory/README.md`, "A frozen read side").

**[B08] A thing's `frame` formulas run flat and bare.** `t`, `pose`, `place`, `travel` and moving params are input registers of the flat program, so a formula that reads them no longer yields to the tree ([F11]). Every typed `fn` gets a bare form, as `Compiled.Bare` gives the proved ones today. No closure is built per evaluation.

*As built:* `t`, `pose`, `place` and a moving param were already registers; `travel` is now one too, read once before the run as the tree's reader reads it (`Op.travel`), and so are a thing's own `jaunt()` and `material('key')`, fixed for the movie and handed in only to a program that reads them (`Op.own`, `Compiled.Own`, `Scene.ownNumbers`). Two things kept formulas off the flat program that the census did not name: a behavior's `during` window, which barred a link though the chain already hands the routine the held time, and a behavior's own scope, which was made with no kept `let`s and so carried no token to make a routine from. Both are gone. In the three reels every working that calls no reader now runs flat and none yields; what remains on the tree is the formulas that call readers, all of `jaunt-moves`' and most of `jaunt-behaviors`'. The bare part of this decision and [B10]'s single check are carried to [B09]'s step: a sample of `ground` after this change puts the flat program's own code at about 4% of the sweep's busy samples, so a bare form for a `frame` formula pays only once the formulas that call readers run flat (`spikes/load-memory/README.md`, "Frame formulas flat").

**[B09] A formula's reads are declared when it compiles and filled before it runs.** `at`, `size`, `vel`, `impact`, `route_at`, `joint` and the rest become registers the sweep fills, and the evaluator never calls back into the scene. This takes the re-entry of [F09] and [F10] out of the evaluator and is what a column run will need.

*As built:* a reader's call whose arguments are written, a name in quotes, a copy as a whole number, a share or a distance as a number, is declared when its routine is made (`Op.declared`, `Compiled.declaredRead`), numbered once in the program's table of reads (`Compiled.reads`), and each `Link` carries the reads its routine reaches through the `let`s and `fn`s it reads. `Link.run` reads them through the sweep's reader before the run, into room of the call's own, so a read that works another formula of the same row out finds the row free; a read that refuses makes the whole formula the tree's, which words the refusal, so a read in a branch the tree would not take costs a working and never a refusal ([B10], [B11]). A route reader whose distance is worked out declares the route alone (`Compiled.routeRead`), which the sweep resolves before the run (`Scene.resolvedRoute`), and reads it at the distance the run works out (`Op.route`): a route is fixed for the movie, so this is a read of the frozen side and no call back into the scene. A formula with a reader that cannot be declared, its name or copy worked out, is the tree's whole. A skeleton's reach and look formulas come onto the flat program in this arc, answering the open question: their reads, the route at distances their own `fn`s work out and `travel`, declare as cleanly as a frame chain's once a route is a value of the run, and they are given links when the scene's rigs are made (`Scene.useRigs(linking:)`) and run flat in `Scene.rigValue`. On twelve workers the sweep of `jaunt-moves` falls from about 625 to 305 ms of wall clock, `jaunt-behaviors`' from 590 to 340 and `ground`'s from 365 to 205, processor time by 35% to 55% (`spikes/load-memory/README.md`, "Reads declared and filled"). The bare form of [B08] and [B10]'s single check are carried again, past the place tracks: after this change the flat program's own code is about 5% of `jaunt-moves`' sweep and 9% of `ground`'s, while `Scene.speedRead`, which [B12] replaces, is about 72% of `jaunt-moves`'.

**[B10] Errors are checked once, and the tree explains.** The bare run carries IEEE values through and its result is checked for finiteness and kind at the end. A frame that fails is worked out again on the tree, which words the refusal exactly as today. No refusal's words and no moment a movie is refused at change.

*As built:* carried to the sweep in columns, with [B08]'s bare form for a `frame` formula. After the place tracks the flat program's own code is about 5% of `jaunt-moves`' sweep and 9% of `ground`'s, and a fresh sample on twelve workers at the arc's end shows no single frame of Liven's holding the sweep: a bare form pays where a formula runs over many frames at once, which is that piece's design.

**[B11] `if` may work out both branches in the fast lane.** Its value and its refusals stay as they are: a failure in the branch not taken is not a failure, which [B10]'s second working on the tree settles. "Only the branch it takes is worked out" stops being a promise about work done.

**[B12] A shifted read is a lookup on a kept track.** A thing's place under its acts is kept on a time grid once, and `vel`, `accel`, `carry`, `ago` and `at_time` read it. `SpeedSamples` already keeps `carry`'s velocities on `Carry.onGrid`'s grid; this widens that idea to every reader of another moment. It is the step expected to collapse `jaunt-moves` ([F09]).

*As built:* a thing's velocities on the grid of `Stretch.step`, the grid `carry` and `accel` already read back on, are its track, kept in runs of 256 slots under one lock a run (`SpeedSamples.answer(_:acts:slot:)` and `answers` in `CarriageReads.swift`), slot `i` at `Carry.onGrid(i · Stretch.step)`, bit for bit the moment those readers named before, so no value changes (`SpeedReadTests`). The track keeps velocities and not places: a count of the poses worked out off the swept frames found 94% of `jaunt-moves`' distinct by thing and moment, so a kept pose would be found again almost never, and those poses stay. `ago` and `at_time` read a formula's value at another moment and not a place, so the track serves neither; they keep `MomentMemo`, about 3% of `jaunt-behaviors`' sweep and none of the others'. `jaunt-moves`' sweep takes 38% less wall clock on twelve workers, `jaunt-behaviors`' 32% (`spikes/load-memory/README.md`, "Speed reads on a track"). It does not collapse: what is left of a speed read is posing the thing's groups at the moment a step before.

**[B13] A formula of time alone has one value a frame, shared by every thing that uses it.** From [F12].

*As built:* a formula reads the time alone when what it reaches reads `t` and nothing else of the clock, no other thing, moment, speed, strike, route, `travel`, moving param, `pose`, `place`, copy, material or jaunt (`Bingo.Inputs.timeAlone`, `Kept.timeAlone`). Its value is kept in the pass's `FrameLetMemo` by the formula's number, the time it is worked out at held to its window, and strictness (`FrameLetMemo.alone`), so every thing that holds it, and every read of one thing within the pass, works it out once. [F12]'s repeats were not across things: in `ground` each of the ten formulas, eight `frame.travel`s and two `frame.turn`s, is held by one use, and the repeats were reads of that one use's travel within a pass. The load's workings on one worker fall from 494,256 to 225,296 in `ground` and are unchanged in `jaunt-moves` and `jaunt-behaviors`, which hold no such formula. The time those workings cost was small, since they already ran flat: `ground`'s sweep takes about 3% less wall clock on one worker and stands within the Mac's noise on twelve (`spikes/load-memory/README.md`, "One value a pass for a formula of the time alone").

**[B14] A formula that reads nothing is worked out once where it is read and never reaches the sweep.** From [F11] and [F15]: this is `individual`'s share of the Bingo work.

*As built:* a `frame` formula reads nothing when what it reaches reads no time, clock, moving param, other thing, moment, speed, strike, route, `travel`, `pose`, `place`, material or jaunt (`Bingo.Inputs.readsNothing`); its scope's lists, beats, light and copy are fixed in the scope it is kept with. It is worked out once, strictly, where its file is read (`Kept.fold()` from `BingoValues.keepFrame`), and a frame reads that value (`Kept.folded`) ahead of any stamp or memo; one that fails is not folded, so its refusal stands where it was, and a load that withholds `FrameKeeping` reads none. In `individual` every such formula was on a thing at rest and was worked out about twice; the load's workings on one worker fall from 128,975 to 49,260, and its cold load takes about 4% less wall clock on one worker and stands within the Mac's noise on twelve (`spikes/load-memory/README.md`, "A formula that reads nothing, worked out where it is read").

**[B15] The slow lane stays, and stays exact.** Words and lists made in each frame, what cannot be typed, deep recursion and things that read each other through time run on the tree as now.

**[B16] The record is `spikes/load-memory/README.md`.** The readings of this brief, each step's reading and the before-and-after table go in a section there, as "Bingo's fast paths" did, since `scratch/` is not kept.

**[B17] The project's standing gates hold.** "Bingo is never slower": `just bench-bingo` alone on a quiet Mac, no row past its mark. `./check-looks` after the engine changes. No function in `Sources/` over 400 lines.

*As built:* the gates found three costs the steps had not read, each fixed. `reels/naturalistic.liven`'s sweep on twelve workers had grown from 261 / 741 ms to 352 / 4,053, wall / processor: the one param reader a thread retained the shared scene at every read, and a `fn`'s bare form was looked up under a lock at every call, so all twelve cores fought over one reference count and one lock. The reader now borrows the scene, and a form settled for good is read with no lock (`Routine.settledForm`); the sweep reads 45 / 389. `liven check` on `individual` was 3% slower, all of it the walk of [B06]'s kinds over 46,836 formulas; a formula that reads nothing and is folded ([B14]) takes its value's kind and is never read, nor noted, since it never reaches the sweep. The settled form's two fields are read with no exclusivity check, which `flat loop` read as 6% before it was.

---

## Open Questions {#open-questions}

- **What keeps `jaunt-moves` to four cores?** *Answered by the yardstick step:* how the frames are dealt. The sweep after its first frame goes as 48 pieces of 143 frames, and six of them, the shots at full measure that carry `stretch`, hold nearly all its work, 250 to 670 ms each against 20 ms or less for the rest, so its wall can fall no lower than its largest piece and wanders with how many of the six run at once. A finer grain does not pay yet: on twelve workers 192 and 768 pieces raised its processor time from 3.4 s to 5.9 and 8.4 s with no fall in wall, while on two workers the same pieces cost nothing, so the cost is the shared traffic of [F07] paid by every core running the heavy shots at once. The grain stays, and the frozen read side's step reads it again once that traffic is gone. The record is `spikes/load-memory/README.md`, "Why `jaunt-moves` keeps two to four cores busy".
- **How fine is a place track's grid, and what does it cost in memory?** *Answered by the place tracks step:* one grid, `Stretch.step`'s, serves `carry` and `accel`, since `Carry.step` is two of its steps; it gives today's values exactly, and a time off the grid, such as a frame at a rate that does not divide 120, reads as it did. It holds velocities, not places, in runs of 256 slots, at most 4,096 runs, about 16 MB ([B12] as built).
- **Do a skeleton's reach and look formulas come onto the bare engine in this arc?** *Answered by the reads step: yes, onto the flat program, their routes read as values of the run ([B09] as built).* They are `ground`'s sweep ([F10]) and are outside the census ([F11]). If their reads declare as cleanly as a frame chain's they belong here; if they need columns to pay, they wait for the piece after this one.
- **How much of the frozen scene can be made before the sweep without a second copy of the actors?** `ActorCells` already holds read-only copies of the actors and groups; whether the frozen tables replace it or sit beside it is a reading of what the sweep still needs of an `Actor`.

---

## Non-goals {#non-goals}

- **A rewrite in Zig, Rust or C++.** Rejected in [B01].
- **A native JIT.** It needs an entitlement under the hardened runtime and hand-written arm64, and [F14] shows a flat program over plain data already near the ceiling's order.
- **Metal compute for formulas.** Metal has no doubles, and shader compile time lands on the load.
- **Sweeping lazily at draw time.** It would take the load's formula cost to near nothing, and it changes when a movie is refused: at the frame reached and not when the movie is read. That is a product decision, set aside.
- **The sweep in columns.** Running a formula over all a thing's frames at once, poses and skeletons from columns, specializing per use and splitting by column are the next piece of work. Its design waits on the readings this arc leaves.
- **The target movie's load.** `individual`'s expansion, build and rest poses ([F15]) are separate work with their own causes, promised on the same cycle.
- **Changing a posted Short's look, a refusal's words or a formula's value.** None of this work is meant to.

---

## Exit {#exit}

**An arc**, `bingo-bare-sweep`. Its steps, in the order they are meant to land:

- **Yardstick on twelve workers.** Wall time, processor growth and busy cores for each movie in `just bench-cores` and `just bench-bingo`; the cause of [F04] found; the switch of [B03]; the readings of this brief written into the record ([B16]).
- **Thread-locals out of the hot path** ([B04]).
- **An uncopyable sweep context** ([B05]).
- **Kinds at load** ([B06]), with `liven check`'s note for what cannot be typed.
- **A frozen read side** ([B07]), materials and style values among it.
- **Frame formulas flat and bare** ([B08]), with errors checked once and the tree explaining ([B10], [B11]).
- **Reads declared and filled** ([B09]).
- **Place tracks** for every reader of another moment ([B12]).
- **One value a frame for a formula of time alone** ([B13]).
- **Constant formulas folded at expansion** ([B14]).
- **The gates and the record:** `./check-tests`, `./check-looks`, `just bench-bingo` and `just bench-cores`, a fresh sample on twelve workers, the before-and-after table, and `CLAUDE.md` and `docs/liven.md` brought up to what changed.

The last step's readings are the gate the next piece waits on: the sweep in columns is briefed from what this arc leaves.

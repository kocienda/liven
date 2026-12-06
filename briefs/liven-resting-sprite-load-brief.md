<!-- tug-brief: feaab8fd -->
# The load of a resting sprite with many shapes moved by formula

**Purpose:** A sprite that stands still, but is built of many shapes each placed and colored by `frame` formulas, costs far more to load than it should. The hand in depth is such a thing, a figure carries two, and the individual's sheet of 310 figures went from 2.5 s to 12.4 s when the hand went in.

---

## Purpose {#purpose}

The spike `spikes/target-frames/` carried the hand in depth, approved in `spikes/hand-in-depth/`, into its one cast member, `spikes/target-frames/props/individual.toml`. The port stopped at its cost: the sheet `spikes/target-frames/individual.liven` is held to 3.0 s of load by `briefs/liven-individual-up-close-brief.md` ([B11] there) and read 7.7 s. Asked whether to fix the engine first, finish the drawing at this cost, or both, the user answered on 2026-12-05: "both: finish the drawing at today's cost, and brief the engine's cost beside it", and that the sheet's 3.0 s "is the arc's to fix, not the member's. Do not thin the hand."

Nothing is wrong with what the engine draws. A resting sprite's shapes and formulas are worked out at a price a member of 47 plain shapes hid and a member of 69 shapes and some 350 formulas a hand does not.

---

## Evidence {#evidence}

All timings are `liven timing <movie> --load` on the release build from main, 2026-12-05, on the user's Mac; wall time first, processor time second.

**[F01] The sheet's load.** — `spikes/target-frames/individual.liven`, 310 uses of the member, 620 hands, 301 frames, 49 `[[go]]`s that each put one use in a pose at 0 over 0.1 s. **(verified)**

| The member | Cold | Warm, after one edit |
|---|---|---|
| Round 9's flat hand (47 shapes a hand, no formula) | 2.5 s, 16.4 s | 1.9 s, 9.4 s |
| The hand in depth as ported, `b4bff17cf2` | 7.7 s, 34.9 s | 7.0 s, 27.3 s |
| The same, finished: poses turn a hand by params, the light takes the hand's angle, two mends | 12.4 s, 85.1 s | 11.4 s, 74.9 s |

**[F02] A hand's price, taken apart.** — A hundred distinct hands of `spikes/hand-in-depth/props/hand.toml` (72 shapes), processor time of the load: as approved 3.27 s; with no `frame.color` 2.80 s; and no `frame.z` 2.40 s; with no formula at all, 72 shapes that stand still, 1.25 s. So a shape that only stands there costs about 0.17 ms of load, 12 ms a hand, and each `frame` formula adds about 0.06 ms, 20 ms a hand. A finger's joints, the hand's real arithmetic, cost about 0.35 ms a finger and are kept, as designed: under 2 ms of the 31. **(verified; recorded in `spikes/target-frames/notes.md`, round 10, "The cost")**

**[F03] Where the time is.** — A sample of the sheet's load: 55 parts in 100 of the workers' time in `CastMembers.expand` and 45 in the sweep's first pose. What is on top is dictionary look-ups, hashing, string comparison, retain and release, and tokenizing, not `sin` and `cos`. **(verified by sample, round 10; the sample named kinds of work and not call sites, and was taken before the finished member)**

**[F04] The load memory does not help it.** — The warm load takes 88,954 entries from the first load's `LoadMemory` and is one second faster of twelve. `9898abab` (a block's reads worked out once) and `30506dfe` (the load memory) are both in the build measured. **(verified)**

**[F05] A formula that reads another thing is worked out at every frame, though nothing moves.** — The finished member first read the hand's angle in the frame in each color formula, as `tilt('ground')`: 110 formulas a figure. The sheet's load went to 63.2 s wall, 648.8 s processor; with that one read taken out, 10.9 s, 66.7 s. `Bingo.Kept.init` (`Sources/LivenKit/Bingo.swift`, about line 1116) marks a formula `readsTime` when it calls any of `Bingo.timed`, the readers among them, and `still` only when it does not; `Scene.restsThroughout` (`Sources/LivenKit/Simulation.swift`, about line 773) lets a thing rest only when every formula of it is still. The thing read there, the member's root part, never moves. **(timings verified; the cause verified by reading)**

**[F06] A param a pose sets is read at every frame, though it moves for 0.1 s.** — With the six poses that turn a hand over giving `right_turn` by `params`, the sheet read 10.9 s where the ported member read 7.7 s (that reading also holds one more shape a hand). Stating the hand's angle as a param too, in every pose for both hands: 14.4 s, 107.0 s. Stating it only for a hand the pose raises: 12.4 s, 85.1 s. `Bingo.Kept.init` marks a formula that reads a moving param not `still`. Each use goes once, at 0, for 0.1 s, and rests for the other 9.9 s. **(timings verified; that the formulas are worked out in every frame past the go is inferred from the timings and from [F05]'s rule, and was not counted)**

**[F07] One figure.** — One figure at rest: load 144 ms, 166 ms; a picture 3.6 to 4.2 ms under Core Graphics and 1.5 to 2.2 ms under the GPU painter, with frames at 5 to 7. One figure with both hands moving by a go: load 346 ms, 1.94 s; a picture 8.8 to 10.2 ms under Core Graphics and 2.4 to 3.8 ms under the GPU painter, of which plan is 1.2 to 1.5 ms. Round 9's figure at rest: load 124 ms, a picture 1.8 to 1.9 ms and 1.3 to 1.7 ms. **(verified)**

**[F08] The member's shape.** — A hand is 69 shapes, 38 of them shed for a figure drawn under 530 tall, in a part of its own with `z`, `color` and outline formulas over a `bingo` block the whole member shares. A figure's two hands hold 110 color formulas. **(verified by count)**

---

## Decisions {#decisions}

**[B01] The cost is the engine's, and the hand is not thinned.** The user's direction, 2026-12-05. A hand under 530 already sheds what it can and still costs 23 ms; the member cannot win the time back without drawing less.

**[B02] The measure is the sheet at or under 3.0 s.** `liven timing spikes/target-frames/individual.liven --load`, cold, wall time, on the release build, at or under 3.0 s, with `spikes/target-frames/props/individual.toml` as it stands when the arc opens. The warm load after one edit is read beside it and reported. This is the user's measure, and it is [B11] of `briefs/liven-individual-up-close-brief.md` restored.

**[B03] The hand in depth is unchanged, and so is every picture.** The arc edits no file of `spikes/target-frames/` or `spikes/hand-in-depth/`. The twelve stills of the sheet, drawn before the arc and after, compare equal by `liven looks`; `./check-looks` passes; a warm load equals a cold one (`LoadMemoryTests`), one worker equals many (`LoadSplitTests`), and kept equals worked out (`FrameKeeping`). A change that makes the load fast by drawing something else is not this arc.

**[B04] Three costs are in scope, since each is the load of a sprite at rest.** The price of a shape that only stands there ([F02], [F03]); the price of a still `frame` formula at load ([F02]); and formulas worked out at every frame for a reason that does not change in time: a read of a thing that itself rests ([F05]), and a param that has stopped moving ([F06]). The first two are what the user named; the third was found while finishing the drawing and is the same sprite's same load, so it is here and not in a brief of its own.

**[B05] Nothing in the tree reads a spike.** The measure is taken by hand with `liven timing`. A test that needs a member of this shape uses a copy under `Tests/LivenKitTests/Fixtures/`, never a path into `spikes/`.

**[B06] The light's read comes back afterward, in the spike.** Once a read of a resting thing costs nothing, the member's light can read the hand's angle itself and drop the `right_lean` and `left_lean` params each pose states by hand. That change is the spike's, made after the arc, and no part of the arc's measure.

---

## Open Questions {#open-questions}

- **Where exactly a standing shape's 0.17 ms goes.** The sample names kinds of work, not call sites. A fresh sample of the finished sheet's load is the arc's first reading, and it decides what is changed.
- **Whether the three costs reach 3.0 s.** 620 hands of 69 shapes at 0.17 ms is 7.3 s of processor time before any formula, so the shape's price must fall by well over half. If the readings say 3.0 s cannot be had without a change of another kind, the arc stops and says what stands in the way, with the figure it reached.

---

## Non-goals {#non-goals}

- **Thinning the hand.** Refused by the user.
- **The painters' cost of a moving hand.** A moving figure's picture is 9 to 10 ms under Core Graphics ([F07]); that is a picture's cost, not a load's, and `briefs/core-graphics-out-brief.md` and the GPU painter's own record hold it.
- **The load memory's reach.** [F04] says it does not help here; widening what it keeps is another piece of work unless the arc's first reading says the time is there.
- **A change to what a formula or a pose may say.** No new key, reader or param is added for the member's sake.

---

## Exit {#exit}

**An arc.** Its first steps, in the order they are meant to land:

1. Read the finished sheet's load again, cold and warm, and sample it, so the three costs of [B04] each have a figure and a call site.
2. Let a formula whose only reads beyond itself are of things that rest be still, and a param be read as moving only while a go moves it ([F05], [F06]); read the sheet again.
3. Bring down what a standing shape and a still formula cost in `CastMembers.expand` and the sweep's first pose ([F02], [F03]); read the sheet again.
4. Draw the twelve stills and run the checks of [B03]; write the readings into `spikes/load-memory/README.md`, the load's record.

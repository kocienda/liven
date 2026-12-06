<!-- tug-brief: 49829a70 -->
# Bingo compiled

**Purpose:** A formula costs far more to work out than the arithmetic in it, and is worked out again in frames where nothing it reads has changed. A figure in depth is thousands of formulas, so this is the cost that decides whether Liven's rigs are fast. This piece changes how a formula is worked out and when, and changes no value.

It is a piece of `briefs/liven-engine-in-depth-brief.md`, cited here as the direction. It runs beside the other pieces, after `briefs/liven-resting-sprite-load-brief.md` lands.

---

## Purpose {#purpose}

The user, 2026-12-06, asked what it would take to "guarantee excellent performance, arrange all the bingo work, math, formulas" for an engine in depth. Once the skeleton is the engine's (`briefs/liven-skeleton-and-forms-brief.md`), Bingo says what a thing does and no longer where every point lands; what it still works out has to be cheap.

---

## Evidence {#evidence}

**[F01] The time is in bookkeeping.** — `briefs/liven-resting-sprite-load-brief.md` [F03]: a sample of the individual's sheet loading put dictionary look-ups, hashing, string comparison, retain and release and tokenizing on top, "not `sin` and `cos`". Its [F02]: each `frame` formula adds about 0.06 ms of load to a hand, against about 0.35 ms for all of a finger's real arithmetic. **(measured there; the sample named kinds of work, not call sites)**

**[F02] Stillness is one coarse mark.** — The same brief's [F05] and [F06]: `Bingo.Kept.init` marks a formula as reading time when it calls any reader, and as moving when it reads a param a go moves at any time; one read of a root part that never moves took the sheet's load from 10.9 s to 63.2 s. That brief's arc mends those two cases. **(measured and read there)**

**[F03] A figure in depth costs ten times its wall time in processor time.** — The direction's [F04]: 2.9 ms of wall, 29 ms of processor time a frame for one individual on a route. **(read from the notes)**

**[F04] What is already in place.** — From `CLAUDE.md`'s account of `Bingo.swift`, not read again here: a formula is parsed once into a tree whose names are resolved as it is read, a `fn`'s parameter and a `sum`'s index are slots on one stack, other names are symbols interned in one table, a member's block is read once as a template with holes filled for each use, and one program serves the uses that give the params it reads the same values. Values are kept for a pass in `MomentMemo` and `FrameLetMemo`, keyed by a token, a name, a time and strictness. A switch, `FrameKeeping`, lets a test compare kept against worked out.

**[F05] A `let` that reads a list is never kept.** — `notes/liven-method.md`, "What the engine was found to do": it "made the route as a list param a hundred times slower", everything downstream of it loses its keeping too, "and nothing says so". Open. **(read from the notes)**

---

## Decisions {#decisions}

**[B01] The first act is a reading.** A sample of one moving individual's frame and of the sheet's load after the resting sprite arc has landed, by call site, so each decision below has a figure before anything is changed. If the sample says the time is elsewhere, the arc says so and follows the sample.

**[B02] A formula is worked out as a flat program over numbered places.** Every name a formula reads is a place in a row fixed when the member is read: no dictionary and no string is touched while a frame is worked out, and a value of a known kind is not boxed.

**[B03] One program serves every use of a member, worked over all of them together.** The uses' values stand in rows, a use a row, so 310 figures are one pass over one program and not 310 walks of a tree.

**[B04] A value is worked out again only when something it read has changed.** Each value knows what it read, and each thing read knows when it last changed: the time, a moving param while it moves, another thing's pose, a list. This replaces the single marks of [F02] with the general rule the resting sprite arc begins, and it is what makes a `let` that reads a list kept ([F05]).

**[B05] No value changes.** Kept equals worked out, by `FrameKeeping`'s tests; a warm load equals a cold one (`LoadMemoryTests`); one worker equals many (`LoadSplitTests`); every example draws the same, by `./check-looks`. A formula's refusals and their words are unchanged.

**[B06] The language does not change.** No new key, function or kind is added here. Bingo's turn and transform belong to `briefs/liven-skeleton-and-forms-brief.md`.

**[B07] The measure.** Read with `liven timing`, before and after, and written into `spikes/load-memory/README.md`: the individual's sheet loading cold, and a frame of one moving individual, wall and processor time. The targets are set from [B01]'s reading; a proposed floor is the processor time of a moving figure's frame halved.

---

## Open Questions {#open-questions}

- **How much is left after the resting sprite arc.** It may take most of the load's cost and leave the frame's. [B01]'s reading decides whether [B02], [B03] or [B04] is done first, and whether all three earn their place.
- **Whether a flat program can hold words, lists and moments.** Numbers and points fit rows of numbers. A word, a list, `ago` and `at_time` may stay on the tree while the arithmetic moves. Reading how often the individual's formulas use each settles where the line is drawn.
- **How rows meet the load's split across cores.** A load's work is split by entry and by thing today (`Cores`, `LoadSplitTests`). Rows by member cut the other way; the reading says which split wins on the sheet.

---

## Non-goals {#non-goals}

- **Running formulas on the GPU.** A member's formulas are small and branch; the gain is in what is not worked out at all.
- **Compiling to machine code.**
- **A change to what a formula may say.** [B06].
- **The painter's cost.** `spikes/gpu-painter/README.md` holds it.

---

## Exit {#exit}

**An arc.** Its first steps, in order: the reading of [B01], by call site; the graph of what each value read and when it changed, with the list case; the flat program for arithmetic over numbers and points; rows across a member's uses; the checks of [B05] and the readings of [B07].

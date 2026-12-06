<!-- tug-brief: c42f3f7d -->
# A Bingo block's reads, worked out once

**Purpose:** A cast member whose shapes move by many `frame` formulas over a large `bingo` block loads slowly, because every formula walks the whole block again, four times, to learn what it reads. The hand in depth is the first such member, and a figure carries two of them.

---

## Purpose {#purpose}

The spike `spikes/hand-in-depth/` builds a hand from joints in depth as one cast member, `spikes/hand-in-depth/props/hand.toml`. Its question ends "at a cost the individual can carry". Round 1 found the load was the cost that stood out, and round 2 made it worse by adding thirteen shapes. Asked on 2026-12-05 whether to fix the load as an engine arc or measure it on the individual's sheet first, the user answered: "go for the arc. give me the brief."

Nothing is wrong with what the engine draws. The load does the same analysis far more often than it needs to, and a member of this shape is where it shows.

---

## Evidence {#evidence}

**[F01] The hand's load, measured.** — `liven timing --load` on the release build, a movie of a hundred uses of the hand by `each`, on 2026-12-05. A hundred hands each given its own `blend`: 1.06 s wall, 8.9 s processor (round 1, 59 shapes: 0.79 s, 6.0 s). A hundred hands alike: 0.48 s wall, 2.7 s processor (round 1: 0.42 s, 2.0 s). The prototype this hand was carried from, `spikes/target-frames/hand-prototype/`, loaded a hundred in 0.33 s wall, 2.5 s processor, and a hundred alike in 0.21 s, 1.3 s. **(verified)**

**[F02] The member's shape.** — `spikes/hand-in-depth/props/hand.toml` at `10f882864c` has 72 shapes, 71 `frame` tables of two to five formulas each, and a `bingo` block of 102 `let` and `fn` lines. Nearly every formula reaches most of the block through a few names (`F0`…`F3`, `TH`, `tone`, `fz`). **(verified)**

**[F03] Where the time goes.** — A sample of the hundred-hands load in round 1 put its heaviest stacks in `Bingo.Kept.init`, inside `readsAny` (`Sources/LivenKit/Bingo.swift`, lines 1233–1248), recursing through the block's `let`s and `fn`s at lines 1240 and 1243. **(verified by sample in round 1; not sampled again after round 2)**

**[F04] Why.** — `Bingo.Kept.init` (line 1096) calls `readsAny` four times, for `readsTime`, the moving params, `readsPose` and `readsPlace`. Each call starts a fresh `seen` set and walks the formula and then, once each, every `let` and `fn` it reaches, calling `Expression.references` on each body, which builds two new `Set<String>`s. Three of the four calls can never return early on a formula that reads none of what they look for, and the params call never returns early at all. So one kept formula costs up to four whole walks of everything it reaches, and the walk's answer for a given `let` or `fn` is the same for every formula of the program. `readsMoment` (line 1192) and `readsLater` (line 1198) make the same walk again when asked, for a formula that is not still. **(verified by reading)**

**[F05] The count.** — About 200 formulas a hand, four walks each, over a block of about a hundred definitions, for each use whose entry is made anew: on the order of 800 walks of the block a hand, and a hundred times that for a hundred distinct hands. Uses that share an entry (`CastMembers.MadeKey`) share its kept formulas, which is why a hundred alike cost a third as much. **(inferred from [F02] and [F04]; the walks were not counted)**

**[F06] It is new with this hand.** — A sample of the individual's own sheet loading, the same day in round 1, showed none of its 3.0 s in `readsAny`. Today's cast members have small blocks or few `frame` formulas. **(verified by sample in round 1)**

**[F07] Who makes a kept formula.** — `Bingo.Kept(text:scope:…)` is called from `BingoValues.swift` (a thing's `frame` chain, line 181; a single kept value, 297; `clock`, 325; `physics.step`, 352), `Behaviors.swift` (166, 457), `CastMemberDrawing.swift` (116) and `ValueText.swift` (21, 41). All go through the one `init`. **(verified by reading)**

**[F08] The picture is a separate cost.** — A moving picture of one hand (`spikes/hand-in-depth/turning.liven`, 632 × 700) takes about 9 ms under Core Graphics and 8.5 to 13 ms under the GPU painter. Under the GPU painter, plan is about 3.5 ms and the GPU 3 to 7 ms, with 33 clips in 9 pages: every line of the hand is clipped to `sil`, a path built by `op` from 31 shapes. The GPU painter does not help this hand. None of that time is the load's. **(verified, `liven timing --painter cg|gpu`)**

---

## Decisions {#decisions}

**[B01] The fix is in the engine, and the member is not thinned to dodge it.** The user chose the arc over measuring first and over cutting the member down. The hand's block is the shape a jointed thing in depth takes, and the next such member (a foot, a face in depth) would meet the same wall.

**[B02] What a `let` or a `fn` reads, itself and through what it reads, is worked out once for a program and kept.** For each definition: the names and the calls it reaches in all. A kept formula then reads its own names and calls once and joins the kept answers of the definitions it names, with no walk of their bodies. All four answers `init` wants, and `readsMoment`, come from that one joined pair of sets. This rules out a cache keyed by formula text, which would still walk once a formula, and it rules out making the four questions one walk only, which leaves a walk a formula.

**[B03] The answers do not change.** `still`, `readsTime`, `params`, `readsPose`, `readsPlace`, `readsMoment` and `readsLater` give for every formula what they give today, including a file's own `let` or `fn` winning over a function of its name (`scope.program.functions[f]`, `scope.program.lets["place"]`), and a `$name` hole counted as a name. `reads()` and `readsLater` look at the structure of expressions, not only their names; they keep their own walks unless the arc finds they matter to the load, and then they are kept the same way, by definition.

**[B04] The measure is the hundred hands.** The arc is done when the load of a hundred distinct hands and of a hundred alike, measured as in [F01] on the member at `10f882864c`, is reported before and after, and a sample of the load no longer shows `readsAny` among its heavy stacks. The prototype's 0.33 s and 0.21 s are the reference for what the hand cost before it was made of limbs, not a target the arc must hit: the round-2 hand has more shapes than the prototype had.

**[B05] Nothing in the tree reads the spike.** The arc's test builds its own member of the same shape, many formulas over a deep block, in the test's own fixtures. The spike's member is used for the before and after readings by hand and is named in no test.

**[B06] Kept and worked out must agree.** A test holds the kept answers equal to today's walk over every example and the built-in cast, the way `LoadMemoryTests` holds a warm load equal to a cold one.

---

## Open Questions {#open-questions}

- **Where the kept answers live.** A `Bingo.Program` is a value, and a cast member's block is filled a use from a `Bingo.Template`, with one program shared by uses that give its params the same values. The table could hang on the program (one a distinct use, so a hundred distinct hands still work the block out a hundred times, once each), or on the template (once a member, with each hole's `$name` carried as a name). The second is the larger win for distinct uses and has to hold where the template falls back to fill-and-parse. Reading `BingoTemplate.swift` and `KeptLets.swift` settles which is safe; the arc decides.
- **Whether workers share it.** Entries are made across `Cores.workers`. A table filled lazily needs a lock or to be filled whole before the split. Filling it whole when the program is parsed is the simple answer if its cost is small beside what it saves, which the arc measures.

---

## Non-goals {#non-goals}

- **The picture's cost.** [F08] is real and is another arc with a brief of its own: the hand's lines clipped to an `op` union, and the formulas worked out a frame. This brief changes the load alone.
- **Changing the hand.** The member is the spike's, and its rounds go on apart from this arc. Round 3 may add or drop shapes; the arc's readings are taken on `10f882864c`.
- **A change to Bingo's language or to what a formula may read.** No new key, function or refusal.
- **`LoadMemory`.** An edit's warm load already takes the entries it can; this arc makes the cold work of an entry cheaper and does not change what is kept between loads.
- **Thinning the member** (fewer formulas, a smaller block) to bring the load down. Rejected by [B01].

---

## Exit {#exit}

**An arc**, `liven-bingo-reads`. Its first steps: take the before readings of [F01] and a sample; write the test of [B06] against today's walk, on a fixture member of the hand's shape ([B05]); settle where the table lives by reading the template and the kept `let`s (the first open question); keep each definition's reads and make `Kept.init` join them ([B02]); take the after readings and the sample ([B04]); then `./check-tests` and `./check-looks`, which no change here should move.

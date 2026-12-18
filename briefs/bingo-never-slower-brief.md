<!-- tug-brief: f37d5604 -->
# Bingo never gets slower

**Purpose:** The `bingo-runtime` work let Bingo take work of any size, and added checks, a new tree node, a packed list and stamped kept answers to paths that every formula runs. Nothing shows those paths cost what they did before. Measure them against the commit before the work, take back whatever was lost, and leave a ruler that holds the line from here on.

---

## Purpose {#purpose}

`bingo-runtime` joined main as `60b8b93c` on 2026-12-18. The user's response the same day:

> Now, we need an *optimzation pass* so Bingo doesn't get slower than it was before this work landed. *Never get slower* is the maxim.

The join's message says "load time on the release build is level with before". That is one movie's load, and a load of the target movie spends its time in the flat program. What the work added sits mostly elsewhere: the tree walk, parsing, a template's filling, list values and the kept answers of a `fn`. So the claim covers one path and is silent on the rest.

The want is two things. Bingo is at least as fast as it was at `75604be2`, the last commit before the work, on every path the work touched. And there is a standing way to say so for the next change, since a maxim with no measurement is a hope.

---

## Evidence {#evidence}

Everything below was read from the diff `75604be2..60b8b93c` on 2026-12-18. **Nothing has been measured.** [F02] to [F11] are suspects: each names a cost the code visibly adds, and none is known to matter until the bench of [B01] says so.

**[F01] The one measurement on record covers one path.** The join's message claims level load time on the release build, with no number, movie or method beside it; `spikes/load-memory/README.md` holds the earlier readings and none for this work. `LoadStop.swift`'s comment gives one micro-reading: the bare loop ran 6.1 ns a turn with the stop check and 6.9 without, "within the runs' spread". **(verified, read from the commit and the code)**

**[F02] Every `a + b` is now a `chain`.** `Expression.Kind.binary(Arith, Expression, Expression)` is gone; `Parser.sum` and `product` make `.chain(first, [Link])` for any run of one or more operators (`Bingo.swift`). A run of one operator, nearly all of them, now holds an array of one `Link`: a heap allocation at parse and again at each template fill (`BingoTemplate.swift`'s `filled`, `links.map`), and an array walk at each evaluation on the tree (`Context.value`). **(verified by reading; cost not measured)**

**[F03] Every expression freed reads a thread-local.** `Expression` gained a `deinit` that calls `Cores.stackLow()`, which is `pthread_getspecific` and a compare, for each node released. A load parses and fills many thousands of nodes. **(verified by reading; cost not measured)**

**[F04] Every tree walker reads a thread-local at every node.** `Cores.stackLow()` is called per node in `contains(where:)`, `references`, `resolved`, `givesWord`, `givesNumber`, the reader walk in `Bingo.swift`, `keeps` and `size` in `KeptLets.swift`, the template's `walk` and `filled`, and both compilers (`operand` in `BingoCompiled.swift`, `bare` in `BingoBare.swift`). `Parser` and `Context` do it the cheap way already: they take `Cores.stackFloor()` once and compare an address (`stackBelow`). **(verified by reading; cost not measured)**

**[F05] `p[0]` on a point allocates twice.** `.index` in `Context.value` builds `[.number(x), .number(y)]` as a `Bingo.List` through its array literal: a `[Value]`, then `List.init` packs it into a `[Double]`. Before, it was one `[Value]`. **(verified by reading)**

**[F06] A written list is packed when made and boxed again when read.** `Value.list(_: [Value])` now goes through `List.init`, which walks the values and packs a list of one kind. A reader that asks for `List.values` gets `Array(self)`, a fresh `[Value]`, for any packed list. The readers were not audited. **(verified by reading; which readers box again is not known)**

**[F07] `list()` on the tree appends through an enum.** `List.append` takes the array out of its `Storage` case, appends, and puts it back, with a switch on the storage and on the value, for every item (`BingoList.swift`). **(verified by reading; cost against a plain array append not measured)**

**[F08] A kept `fn`'s answer now writes on a hit.** `KeptToken.Answers.answer` stamps `calls.values[i].used = tick` under the lock at every hit, where it only read before, so workers that share one table write to it on every answered call. `Context.Held`'s own comment records that shared tables written from many cores "hold every core up". `drop()` sorts the whole table under the lock when the 64 MB budget is passed. **(verified by reading; contention not measured)**

**[F09] A `sum` or `list` of 64 turns or more met on the tree pays a hand-off each call.** `Context.flatLoop` reads `BingoCompiling.isOn`, which is `Thread.current.threadDictionary`, then `Compiled.loopRoutine` takes the program's lock and hashes a `LoopKey`, then `runLoop` takes the rows' lock and makes a `Frame`. `Bingo.flatLoopFloor`'s comment gives the measured case, one loop: 5 µs to make the program against 230 ns a turn on the walk and under 100 flat. A `fn` holding such a loop and called many times was not measured. **(verified by reading)**

**[F10] `liven check` times every formula.** `check` runs its load under `BingoProfile.slowFormulas` (`Sources/liven/main.swift`), so each formula worked out pays two `clock_gettime_nsec_np` calls, builds its place string (`formulaEnd`'s `place()`), and writes a string-keyed dictionary. With timing off, the sweep pays one read of `timingFormulas` (`Scene.swift`, `formulaStart`); `BingoValues` and `KeptLets` go through `BingoProfile.timed` with a closure, the form the sweep was moved off because it "cost a load of the target movie half a second of processor time with no formula timed". **(verified by reading; `check`'s time against a plain load not measured)**

**[F11] The rest is expected to cost nothing.** The stop check every `LoadStop.interval`, 4,096, turns in the tree's and both compiled forms' loops; `LoadStop.stoppable` and the checks between phases; a `Compiled` that compiles a `let` only when reached; `Cores.perform` carrying the stop to each worker; `Context.init` reading the stack floor once a context. **(inference; the bench confirms or refutes it)**

**[F12] The suite cannot hold a few percent.** `./check-tests` runs a shard a core, and `CLAUDE.md` records a script change that takes 12 s alone taking 75 s in a loaded run; `TimingRuleTests` refuses wall-clock readings in `Tests/`, and a `cpuSeconds` bound guards an order of growth, set several times over. **(verified, read from `CLAUDE.md`)**

---

## Decisions {#decisions}

**[B01] The ruler is a bench of base against head, built first.** `liven bingo --bench` runs a fixed set of small workloads and prints processor nanoseconds an operation for each, the least of N runs. `Scripts/bench-bingo.sh [base]` builds the base commit's release `liven` in a worktree under `.build/bench/`, runs base and head interleaved on the same Mac in the same sitting, and prints a row a workload with the ratio. The base for this pass is `75604be2`. Nothing is fixed before the bench exists and has been run, because every suspect here is unmeasured ([F02] to [F11]) and a fix to a cost that is not there is churn. The bench is Swift and a shell script; no Python.

**[B02] The pass mark is no row above 1.00 plus the noise.** The noise is what base against base reads on that Mac, measured in the same run, and never a number chosen in advance. A row the pass cannot bring inside it is named in the report with its reading and its cause, never rounded away.

**[B03] The workloads cover every path the diff touched.** At least: parsing a few thousand distinct formulas; filling a member's template; tree arithmetic on numbers and on points; `p[0]` on a point; a written list and `item` on it; `list()` of numbers, of points and of mixed kinds; `sum` on the tree under and over 64 turns; a `fn` holding a 64-turn `sum`, called many times; kept `fn` answers hit from one thread and from eight; the flat and the bare loops; whole loads through `liven timing --load` of every example and of the target movie; and `liven check` on the target movie. A base that lacks a workload's syntax or flag skips that row and says so.

**[B04] Each fix lands alone and is kept only if its row moves.** The bench is run before and after each. A fix that moves nothing is taken out, since it is complexity bought for no speed. The likely fixes, to be confirmed by the bench: a two-operand node kept for a run of one operator, `chain` for two or more ([F02]); a node's depth recorded when it is made, so only a deep tree's release takes the slow path ([F03]); the stack floor taken once at a walk's root and passed down ([F04]); a point indexed directly, with no list ([F05]); packing only in `list()` and for long lists, with the `.values` readers audited ([F06]); a plain array once the first item says the kind ([F07]); no stamp on a hit until the table is past half its budget ([F08]); the compiling switch read once an evaluation and the loop's routine found without the lock ([F09]); formula times keyed by a number, with the strings built once at the end ([F10]).

**[B05] The limits work is not traded back.** `BingoLimitsTests` stays green through every fix: every formula still ends in a value, a worded refusal or a stop, with no cap chosen in code put back. A speed that costs a crash on a deep nest is not a speed.

**[B06] `liven check` is held to at most 10% over a plain load of the same movie.** The user's mark, 2026-12-18. Its timing of formulas is a feature's price and not a regression in drawing, so it is not held level; 10% of processor time over `liven timing --load`'s cold load of the same movie is the line.

**[B07] Memory does not count now.** The user, 2026-12-18: "I'm looking for speed. Memory is cheap in comparison." The kept answers' 64 MB budget stays, a packed list's layout is judged by time alone, and a fix may spend memory to buy speed.

**[B08] The bench stays, and is the rule for the next change.** `just bench-bingo` runs head against the merge-base with main and fails on any row past the noise. `CLAUDE.md` gains the rule: a change to any `Bingo*.swift` runs it before it lands, as `./check-looks` is run after a change to the engine. It runs alone and is no part of `./check-tests`, for the reason in [F12].

**[B09] The readings are recorded.** `spikes/load-memory/README.md` gets the table as first run, base against head before any fix, and the table after the pass, so the next change has numbers to beat and this pass's claim has more behind it than the last one's ([F01]).

---

## Open Questions {#open-questions}

- **Where the costs are.** Not answerable by reading: [F02] to [F11] are ranked by guess. The first run of the bench settles the order, and may show a cost this brief did not name, which is then fixed under [B04] like any other.

---

## Non-goals {#non-goals}

- **Making Bingo faster than it was.** The maxim is never slower. A fix that happens to beat the base, as indexing a point directly should, is welcome; a hunt for new speed is other work.
- **Reverting `bingo-runtime`.** The stop, the stack guard, the loops, the packed list and the lifted caps all stay ([B05]).
- **Holding memory.** Not now ([B07]).
- **A timing test in the suite.** Considered and rejected: a loaded suite cannot read a few percent, and the tree's own rule bars wall clocks there ([F12]). The bench, run alone, is the gate ([B08]).
- **A stored baseline of nanoseconds.** Rejected: numbers kept from another day or another Mac compare machines, not code. Base and head are built and run together each time ([B01]).

---

## Exit {#exit}

**An arc**, `bingo-never-slower`. Its steps, in the order they must land:

1. The bench: `liven bingo --bench` with the workloads of [B03], and `Scripts/bench-bingo.sh` building and running base against head.
2. The first run against `75604be2`, with base against base for the noise; the table written into `spikes/load-memory/README.md`.
3. The fixes, one a step, worst row first as the table ranks them and not as this brief guessed, each kept or taken out by its row ([B04]), with `BingoLimitsTests` green after each ([B05]).
4. `liven check` brought inside 10% of a plain load ([B06]).
5. The verdict: the bench once more, every row inside the mark or named ([B02]); `./check-tests` and `./check-looks`.
6. The close: `just bench-bingo`, the rule in `CLAUDE.md` ([B08]), and the final table recorded ([B09]).

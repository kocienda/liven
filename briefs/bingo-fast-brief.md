<!-- tug-brief: 1a506a49 -->
# Faster Bingo at load

**Purpose:** A single use of the skull spends about 1.3 s of one thread working out Bingo formulas when its movie is read. Most of that time is the evaluator's own overhead, not arithmetic, and it should come down to a small fraction of what it is.

---

## Purpose {#purpose}

The report: "A single skull use makes about 1.9 million Bingo calls taking roughly 1.4 s on one thread. Let's speed up Bingo."

The skull (`reels/props/skull.toml`, 8,314 lines, 1,042 `let` and `fn` lines) is the heaviest user of Bingo in the tree, and every creature that follows it will be written the same way: tables made by `list`, surfaces given as a `fn` sampled over a grid, cages whose points are formulas. The time Bingo takes to work those out is paid on every cold load and on every edit that changes a param the member reads.

---

## Evidence {#evidence}

All readings are from `liven timing reels/skull-bench.liven --styles reels/styles --props reels/props --at 0.5 --load --bingo-calls --workers 1`, on the `liven` built in `.build/incremental`, and from a `sample` of that process at 1 ms.

**[F01] The baseline.** A cold load takes 3,951 ms, of which `expand` is 1,475 ms. Bingo makes 2,252,718 calls worked out and 12,622 answered from kept, taking 1,249 ms in calls: 1,132 ms in the file's own `fn`s and 117 ms in built-ins. The profile's two clock readings a call are inside that figure. The bench movie's count is a little above the 1.9 million of the report. **(verified)**

**[F02] Kept `let`s are worked out on the tree.** In the sample, about 70% of the expansion's main body is inside `Bingo.Scope.keepingLets()` (`Sources/LivenKit/KeptLets.swift`), under `Context.gathered`: the skull's 22 `let x = list(k, n, f(k))` tables and the `fn`s they call, walked by `Bingo.Context.value`. `keepingLets()` makes a `Context` and calls `context.value` on each `let`'s body directly; it makes the scope's `KeptToken` only after every `let` is worked out. **(verified)**

**[F03] The flat program cannot run a kept `let`.** `Bingo.Compiled` (`Sources/LivenKit/BingoCompiled.swift`) is made from a scope that already holds its kept table, and folds each kept `let`'s value in as a constant, so it cannot exist before those values do. It is reached through `scope.keptToken` alone (`Bingo.evaluate(_:in:binding:)`, `Sources/LivenKit/Bingo.swift`). **(verified, read from the code)**

**[F04] The grid samplers drop the token and so lose the flat program.** `surfaceGrid`, `softenGrid` and `castOffsets` (`Sources/LivenKit/FreeMeshes.swift`) set `quiet.keptToken = nil` so that no call is kept by its arguments, then evaluate one `list(…, list(…, fn(c / around, r / (stations - 1))))` formula built as text. With no token the formula runs on the tree and builds a list of lists of `Value`. **(verified)**

**[F05] The flat program runs little of this load.** Only 2,554 formulas ran flat, in 11.1 ms, making 35,398 `fn` calls (12,621 of them answered from kept). **(verified)**

**[F06] Flat is several times the tree's speed, by the profile's own rows.** About 0.3 µs a `fn` call flat (11.1 ms over 35,398) against about 1.2 µs on the tree (1,249 ms over roughly a million `fn` calls, the rest of the 2.25 million being built-ins: `clamp` 234,022, `smooth` 189,816, `mix` 181,035, `max` 142,531, `min` 107,397). The two were not run head to head on the same formulas; that is what would confirm the ratio. **(inferred from measured rows)**

**[F07] The tree's time is overhead.** The sample's top leaf frames under the evaluator are `swift_release`, `swift_retain`, `swift_bridgeObjectRetain` and `Release`, malloc and free, `swift_arrayDestroy`, `swift_arrayInitWithCopy`, dictionary `find` and `Hasher`, and string comparison; `Bingo.arithmetic` and the built-ins' bodies are a few percent. **(verified)**

**[F08] Where the tree's overhead comes from, read from `Bingo.swift`.** **(verified, read from the code)**

- An operator is a `Character` (`.binary`) or a `String` (`.compare`), compared against literals each time it is worked out.
- Every free name read tests `s.hasPrefix("$")` on its text.
- A comparison builds the array `[lv, rv]` to check its two values' kinds.
- A built-in is `apply: ([Value], Scope) throws -> Value`, and most bodies call `numbers(_:_:_:)`, which makes a `[Double]` for each call.
- A `fn` call looks its function up in `scope.program.functionIndex` by hash, searches `active` for itself, and `inside` copies `paramNames` in and out.
- A call of a kept `fn` makes a `KeptToken.Call` holding a `[Double]` and asks a locked table, and here it is answered 0.6% of the time.
- A `Value` holds a `String` and a `[Value]` among its cases, so every copy of a number is a copy of an enum with retained payloads.

**[F09] The flat program's registers are `Value`s.** `Compiled.Row` keeps `UnsafeMutablePointer<Value>` registers and its instructions switch over `Value` at each step, so a number is still boxed in the enum there. **(verified, read from the code)**

**[F10] The sweep is not Bingo.** `sweep` is about 2,100 ms of the same load, cold and warm, and Bingo's calls in a warm load total 254 ms. Where the rest of the sweep goes was not read. **(verified for the split; the cause not investigated)**

---

## Decisions {#decisions}

**[B01] The flat program is the one fast path, and the heavy load jobs are routed onto it.** It exists, it is held equal to the tree value for value by `BingoCompiledTests`, and it is already several times faster [F06]. A second evaluator beside it would double what has to be held equal. What is wrong is that the two heaviest jobs never reach it [F02] [F04].

**[B02] The flat program is made from the program, beats, frame, lists and light alone, before any kept value.** A kept `let` is read from a table of values at run time, by the instruction that already reads a `let`, and no longer folded in as a constant. This is what lets `keepingLets()` run each keepable `let` through the flat program in order, falling to the tree for a `let` that yields. It gives up constant folding of kept values; a read from a table by index is the price, and it is small beside a tree walk.

**[B03] The flat program is separated from the memo of calls kept by their arguments.** A caller that wants no call kept says so with a flag, and keeps the flat program. The grid samplers stop setting `keptToken = nil` [F04].

**[B04] A grid is sampled by running one routine in a loop.** `surfaceGrid`, `softenGrid` and `castOffsets` find the `fn`'s routine once and run it for each place with two numbers, reading a point or a number straight from its result. No formula text is built and no list of lists. Where the `fn` has no flat routine, today's formula on the tree stands, so every refusal keeps its words, ring and place. A cage's points and its `frame.points` take the same door where they are worked out in bulk.

**[B05] Routines the compiler can prove numeric run on bare `Double` registers.** A register whose kind is known when the routine is compiled, a number, a point or a point in depth, is one, two or three `Double` slots, and a call between such routines passes them unboxed. A routine it cannot prove, one that holds a word, a list, a turn or a transform, runs on today's `Value` registers. The finite check stays, on the numbers. This removes the enum copy and its retain and release from the arithmetic [F09].

**[B06] The tree stays, exact, and is trimmed.** It is where a formula goes when the flat program yields and it words every refusal, so it is kept and never bypassed for an answer it would have refused. Its fixed costs in [F08] are removed: operators become an enum when a formula is parsed; a symbol carries whether it is a hole `$name`; a comparison checks its two values without an array; the common numeric built-ins are called on the numeric bodies the flat program already has (`Native`), with no array; `inside` stops copying the names of the locals on each call.

**[B07] The gate is parity, then the bench's reading.** Flat and tree are compared value for value, and refusal for refusal, on kept `let`s and on sampled grids, in a fixture that has `list` tables and a surface `fn`; the `BingoCompiling` switch still withholds the flat program for the comparison. A `cpuSeconds` bound holds the fixture's load, set several times over what it takes alone, never the wall clock. The number judged is F01's: Bingo's milliseconds in calls and `expand`'s, on the skull bench, read before and after each part.

**[B08] Nothing a movie writes changes.** Bingo's language, its values, its functions and the words of every refusal are as they are. `./check-tests` and `./check-looks` pass with no reference accepted.

---

## Open Questions {#open-questions}

- **How far [B05] must reach.** The estimate is that [B02] to [B04] bring Bingo's 1,249 ms to about 350 ms at the flat program's present speed, and [B05] toward 100 ms. Neither is measured. Whether every routine or only the numeric leaves need bare registers is settled by the reading after [B04], taken in the arc; it changes how much of [B05] is written, not whether the rest lands.
- **Which lists a flat kept `let` can hold.** A `let` that is a `list` of points indexed by a later `let` (`bwUB[max(k - 1, 0)]`) needs the flat program to read an item of a kept list of points. The `item` instruction covers a list fixed for the table; whether indexing a kept `let`'s list by `v[k]` runs flat today or yields was not read, and decides how many of the skull's 22 tables leave the tree in [B02] without more work.

---

## Non-goals {#non-goals}

- **The sweep.** About 2.1 s of the same load is the sweep, and it is not Bingo's calls [F10]. It is its own investigation.
- **A second evaluator, or generated native code.** Rejected by [B01]: one flat program, held equal to the tree, is enough, and nothing is fetched or generated to build.
- **Removing the tree.** It gives the refusals and takes what the flat program yields [B06].
- **Changing the skull to call Bingo less.** The member is written as members will be written; the engine is what is in the way.
- **Keeping more calls by their arguments.** The memo answered 0.6% of this load's calls [F08]; widening it is not where the time is.
- **More threads.** The reading is one thread's by choice. A load's splits already spread uses across the cores; this is the cost of one use.

---

## Exit {#exit}

**An arc**, one, in this order:

1. The gate of [B07]: the fixture, the flat-against-tree comparison over kept `let`s and grids, the `cpuSeconds` bound, and the baseline of [F01] written down.
2. The flat program made before the kept values [B02], and `keepingLets()` run through it.
3. The call memo split from the flat program [B03], and the grid samplers looped over one routine [B04].
4. The bench read again, and bare number registers [B05] as far as that reading says.
5. The tree's diet [B06].
6. The bench read last, with `./check-tests` and `./check-looks`, and `CLAUDE.md`'s account of `Bingo.Compiled` and `KeptToken` brought up to what they now are.

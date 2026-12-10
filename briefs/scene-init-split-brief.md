<!-- tug-brief: 5d99db45 -->
# Split Scene.init So the Optimizer Never Stalls on It Again

**Purpose:** One 2,000-line initializer cost the Swift optimizer two minutes of every optimized build, which made the checks slow enough to block work. A stopgap hides the cost; this brief is the real fix, and a guard so the trap cannot be fallen into again.

---

## Purpose {#purpose}

The user's report: "`check-tests` and `check-looks` operations still take too long. And in particular, check tests runs without giving me any feedback for darn near 5 minutes (!). That's bad and wrong and must be fixed." And, once the optimized build turned out to be the obstacle: "What pathological thing are we doing in the way that we have written this code that is taking this freaking compiler all day to give me optimized builds?"

The pathological thing was found, and a one-line stopgap landed in `fe5a83fa`: `@_optimize(none)` on `Scene.init`. The user accepted it on one condition: "I really do want the real fix afterwards." And: "definitely add the test to prevent us from ever falling into this pathological trap again."

---

## Evidence {#evidence}

**[F01] One function was the whole cost.** With `-Xllvm -sil-print-pass-name` on the job that emits LivenKit's module under `-O`, about 122 s of that job's 128 s were spent inside `Scene.init(_:_:picture:bake:)` (`Sources/LivenKit/Scene.swift:764`), 79 s of it in a single SILCombine run. No other function of the module's 146 files was charged more than 1 s. **(verified)**

**[F02] Skipping that one function removes the cost.** The same module job with `@_optimize(none)` on the initializer and nothing else changed took 9.3 s. **(verified)**

**[F03] The build paid it twice, one after the other.** Sampling every compiler process during an optimized rebuild showed the module job at 2 min 08 s and then the compile batch holding `Scene.swift` at 2 min 41 s, every other batch taking 5 to 18 s. An optimized rebuild after touching one engine file took 131 s before the stopgap and 11 s after. **(verified)**

**[F04] The stopgap costs nothing measurable at load.** `liven timing --load` before and after, cold: `reels/jaunt-moves.liven` 3,896 ms and 4,056 ms, `reels/ground.liven` 1,338 ms and 1,370 ms, `Examples/fireworks.liven` 54 ms and 60 ms, all within run-to-run noise. The initializer's own body is glue; the work is in what it calls, which stays optimized. **(verified)**

**[F05] What the fix bought the checks.** Both checks now build `-c debug -Xswiftc -O` in `.build/incremental`, shared with `./build`. Warm, `./check-tests` runs 4,461 tests in 40 s (it was 4 min 50 s) and `./check-looks` checks 87 looks in 16 s (it was 1 min 06 s). **(verified)**

**[F06] The initializer's shape.** It spans 1,998 lines, `Scene.swift:764` to `2761`, of `public final class Scene`. `LoadPhases` already marks four boundaries in it: `expand` at line 1300 (about 540 lines before it), `build` at 2607 (about 1,300 lines), `sweep` at 2671 and `rest` at 2760. At its top level it declares 65 locals and 52 nested functions and assigns stored properties in 24 places. **(verified by reading and counting; the counts are by indentation and may be off by a few)**

**[F07] Length alone is not the cause.** The next-longest function, `body(_:reading:into:)` at `Sources/LivenKit/CastMemberFile.swift:635`, is 1,132 lines and was charged about 1 s in the same module job. What makes `Scene.init` expensive beyond its length was not isolated; the 52 nested functions capturing 65 locals in one scope is the likely multiplier. **(the 1 s is measured; the multiplier is inference, and nothing here depends on it)**

**[F08] The other long functions.** After those two, the longest in `Sources/` are 391 lines (`DocumentWindowController.init`), 327 (`Scene.posed`), 294, 263, 262, 261 and 244; everything else is under 230. **(verified by an indentation scan, the same kind the guard would make)**

**[F09] Loading on GCD's worker threads overflows their stack.** While making the slow tests parallel, loading a movie on a `DispatchQueue.concurrentPerform` worker died with SIGBUS at once: their stack is 512 KB and a load recurses deeper. `Tests/LivenKitTests/EachAtOnce.swift` runs on pthreads with 8 MB stacks for that reason. A split that turns locals captured by reference into values passed between functions changes stack use, in either direction. **(the crash is verified; its bearing on the split is a caution, not a measurement)**

---

## Decisions {#decisions}

**[B01] `Scene.init` is split into phase functions, and the initializer that remains is a short sequence of calls.** The phases follow the four `LoadPhases` marks already in it, expand, build, sweep and rest, with `build`, at about 1,300 lines, split further into the stages its own comments name. The marks stay where they are in time, so `liven timing --load` reads the same four phases.

**[B02] No function the split produces is longer than the guard's ceiling of [B05], and the 52 nested functions do not move as one block.** Lifting the body whole into one helper would move the problem, not remove it. Nested functions become methods, static functions or members of a small value that carries the state a phase needs, whichever keeps each one's inputs written out.

**[B03] The split changes no movie.** It is a refactor: the same reads in the same order, the same refusals with the same words thrown at the same places, the same split across cores (`Cores.splitting`, the build floor, the merge in entry order). It is held by what holds the load today: `LoadSplitTests`, `LoadMemoryTests`, the whole of `./check-tests`, and `./check-looks` with no look accepted.

**[B04] The stopgap comes out in the same arc, and the arc is not done until the optimized build is measured without it.** `@_optimize(none)` and its comment are removed from `Scene.swift`, then an optimized rebuild after touching one engine file is timed and `liven timing --load` read on the three movies of [F04]. The rebuild must stay near the 11 s of [F03] and the loads within noise of [F04]. If removing the attribute brings the cost back, the split is not finished: some piece is still too large or too tangled, and it is split again. The attribute is never moved onto a smaller function as the answer.

**[B05] A test refuses any function in `Sources/` longer than 400 lines.** It scans the Swift sources as text, as `TimingRuleTests` scans `Tests/`, with no dependency fetched, and its failure names the file, the line, the function and its length, and says why the rule exists: the optimizer's cost on one huge function, with this brief's numbers. 400 clears every function of [F08] but the two giants, so the rule lands without a sweep of unrelated code, and is far under the size that hurt.

**[B06] The one exception is written down with a ceiling that only falls.** `body(_:reading:into:)` in `CastMemberFile.swift`, 1,132 lines and measured cheap ([F07]), is listed in the test by name with its length today as its limit: it may shrink and may not grow, and no second exception is added without a measurement beside it. Splitting it is not this arc's work.

**[B07] The documents say what is now true.** `CLAUDE.md`'s `check-tests`, `check-looks` and `build` entries and the `Justfile`'s comment still describe an unoptimized test build that takes "about a minute"; they are brought in line with [F05], and `CLAUDE.md` gains the rule of [B05] among its rules, with the reason in a sentence.

---

## Open Questions {#open-questions}

- **How the phases hand state to one another.** A Swift class initializer cannot call a method on `self` until every stored property is set, so the early phases must be static functions or a builder value that return what the initializer assigns, and only the late ones (sweep, rest) can be methods. Which stored properties are set before the first use of `self` in today's body, and so where that line falls, is settled by reading the 2,000 lines, which this brief did not do end to end.

---

## Non-goals {#non-goals}

- **Keeping `@_optimize(none)` as the fix.** It measures free today ([F04]), but it leaves the function a trap for the next person who adds a hot loop to it, and the user asked for the real fix.
- **Splitting LivenKit into several modules.** It was my first guess at the cause and it was wrong: the module's size is not the cost ([F01]).
- **Turning off cross-module optimization or changing how the module is emitted.** Also a wrong guess; no compiler flag is part of this fix.
- **Splitting `body(_:reading:into:)` or any other long function.** They are measured cheap ([F07]); the guard holds them where they are.
- **A guard that measures compile time.** It would be the true measure, but a test that times the optimizer is slow and depends on the machine, and the suite refuses wall-clock bounds by rule. Function length is the proxy; [B04]'s measurement is the truth for this arc.
- **Making loading faster.** The split is held to the same load times, not better ones.

---

## Exit {#exit}

**An arc**, `scene-init-split`. Its shape, in the order it must land:

- Read the initializer end to end and settle the open question: where `self` is first usable, and so which phases are static and which are methods.
- Split it phase by phase along the `LoadPhases` marks, `build` into its own stages, the tests run on the fast layer between pieces.
- Remove `@_optimize(none)`; measure the optimized rebuild and the three loads ([B04]); split further if the cost returns.
- Add the function-length test with its one listed exception ([B05], [B06]).
- Bring `CLAUDE.md` and the `Justfile` in line ([B07]).
- `./check-tests` and `./check-looks` once, at the end, as the verdict.

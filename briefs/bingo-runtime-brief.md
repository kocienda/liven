<!-- tug-brief: 195fd4c8 -->
# Bingo's runtime deals with big work

**Purpose:** Bingo refuses large counts by caps chosen in code, because the runtime under it cannot survive them: it crashes on depth, cannot be stopped, runs loops slowly and holds lists fatly. Fix the runtime so that the caps have no reason left, and remove them.

---

## Purpose {#purpose}

A session modeling a head hit "Bingo's `list` holds at most 1,000 items" and had to work round it. The user's response, on 2026-12-18:

> Why do we have this limitation? Let's remove it.

and, when told that without the cap a mistyped huge count would hang or run out of memory:

> This is *ridiculous*. Other runtime systems can deal. Bingo must deal as well. … this seems to be less about the Bingo *language* and speaks more to the Bingo *runtime/execution environment*. Let's dig in here and improve the infrastructure for Bingo so it doesn't have these basic *teething-pain-quality* flaws in it.

So the want is not one cap lifted. It is a runtime in which a formula of any size ends one of three ways: a value, a refusal in words with its place, or a clean stop when the load is cancelled. Never a crash, and never a hang that nobody can end.

---

## Evidence {#evidence}

All probes were run on 2026-12-18 with `.build/incremental/debug/liven bingo --eval` (the debug configuration with `-O`), on the main thread.

**[F01] The `sum` and `list` cap is already out, in the working tree.** `Bingo.totalLimit` in `Sources/LivenKit/Bingo.swift` was 1,000 and is now 2^53, the whole numbers a `Double` counts exactly; the messages, the listing, `BingoCompiled.swift`, `BingoBare.swift`, the grid sampler in `FreeMeshes.swift`, `docs/liven.md`, `CLAUDE.md` and four test files moved with it, and `./check-tests` is green at 5,268 tests. The change is uncommitted: commits here are the user's. An arc forks from the last commit, so it sees this change only once it is committed. **(verified)**

**[F02] Four caps chosen in code remain.** `BingoValues.copiesCap`, 1,000 copies from one `each`; `BingoValues.tablesCap`, 10,000 shapes and groups one file's `each` makes; `Bingo.Program.parametersCap`, 32 parameters of a `fn`, whose own comment says "Nothing in the evaluator needs a limit"; and `KeptToken.callsCap`, 200,000 kept answers of a `fn`'s calls, past which `Answers.keep` stores nothing and says nothing. **(verified, read from the code)**

**[F03] Depth crashes the process.** `= 1+1+…` with 30,000 terms ends in a segfault, exit 139, with no message; 10,000 terms gives 10001. Parentheses nested 20,000 deep segfault the same way; 5,000 deep work. `Cores.deep` and its 8 MB stacks (`Cores.stackSize`) are an existing workaround for depth. Whether the parser or the tree walk overflows first was not separated. **(verified)**

**[F04] Nothing stops a load.** No file of `Sources/LivenKit/` but `Output.swift` and `FolderExport.swift` mentions cancelling, and those cancel an export's writing, not a load. `Sources/LivenAppCore/Settling.swift` and `SceneLoad.swift` hold no cancel either: the document's turn queue runs loads one at a time, so a slow formula holds every edit behind it. **(verified, by search)**

**[F05] A long loop is slow.** `= sum(k, 100000000, sin(k))` took 11.4 s of processor time, about 110 ns a turn; `= sum(k, 1000000, sin(k))` took 0.17 s. A nested total with a constant body, `sum(a, 10000, sum(b, 10000, 1))`, took 0.45 s. **(verified)** That the slow case ran on the tree walk and not on the flat or bare program is inference, from the flat program running only for a scope marked `flat`; `liven timing --bingo-calls` or a counter in the test would confirm it.

**[F06] A list is fat.** `= list(k, 10000000, k)[9999999]` peaked at 358 MB resident against 38 MB for a formula with no list, about 32 bytes a number. `Bingo.Value` is an enum whose `list` case is `[Value]`. **(verified, the per-item size read from resident memory)**

**[F07] Bad values are already refused in words.** An index of `1e30`, `-1` or NaN, `1/0` and `pow(10, 400)` each gave a refusal with its offset and no crash. **(verified)**

**[F08] Bingo has no recursion and no open loop.** A `let` or `fn` that reaches itself is refused when the block is read ("Bingo has no recursion"), and the only repetitions are `sum`, `list` and `each`, each with a count worked out before it starts. So every formula ends; what a cap bounded was cost, never termination. **(verified, read from the code)**

---

## Decisions {#decisions}

**[B01] No count is capped by a number chosen in code.** A limit is said only when a real resource runs out, stack or memory, measured at that moment, as a refusal in words with the formula's place. This rules out replacing 1,000 with a larger number, and rules out a depth constant. It would be revisited only if a resource cannot be measured cheaply.

**[B02] A formula ends one of three ways: a value, a worded refusal, or a clean stop.** A crash and an unstoppable hang are both defects, whatever the input. This is the acceptance test of the whole work, and [B03] makes it a suite.

**[B03] A torture suite is written first.** `BingoLimitsTests`: each probe of [F03], [F05] and [F06], and the caps of [F02] once removed, as a test that must end in a value or a worded refusal within a bound of processor time (`cpuSeconds`, never the wall clock). A probe that can kill its process runs as a child process, the built `liven`, so a crash is a red test and not a dead shard. It is red at the start where the process dies, and green is the work's end.

**[B04] A run of one operator costs no stack.** `a + b + c`, `a * b * c` and a written list's items are read by a loop and worked by a loop, in the tree walk and in both compilers, in the same order and to the same bits as today. A long chain is what a generator writes, so it must be free; this removes the commonest way to hit [F03].

**[B05] True nesting is guarded by the real stack.** The parser and the tree walk check the thread's remaining stack, from `pthread` in `Cores`, every few levels, and refuse in words with the offset before it runs out. No depth number in code, by [B01]: the same formula may nest deeper on a load's 8 MB thread than elsewhere, and that is correct.

**[B06] A load can be stopped.** One atomic flag for a load, installed on the loading thread and handed to its workers as `FrameKeeping` is. It is checked at every loop's back edge every few thousand turns, `sum`, `list`, `each`'s copies, a sampled grid's rows and the kept waves, and between the load's phases. A stopped load throws an error of its own, which is not an error of the movie. Because of [F08] this is enough: nothing needs a time limit.

**[B07] The app stops a stale load, and the command stops on interrupt.** `Settling` stops a load in flight when a newer one is asked for, so an edit never waits behind a load it replaced. `liven` stops on an interrupt as `shoot run` does.

**[B08] A loop's body runs compiled wherever the compiler can take it.** A `sum` or `list` reached on the tree walk hands its body to the flat or bare compiler, whatever its scope, and the tree stays for what the compiler yields on. The target is under 15 ns a turn for an arithmetic body, against [F05]'s 110.

**[B09] A list of one kind is packed.** A list of numbers alone, points alone or points in depth alone is held as plain doubles, 8, 16 or 24 bytes an item; a mixed list stays as it is. Before a list is made its size is checked against the Mac's memory and refused in words past half of it, which is [B01]'s resource limit for memory.

**[B10] The remaining caps go, after the stop flag.** `copiesCap`, `tablesCap` and `parametersCap` are removed, their loops checking the flag. `callsCap` becomes a budget in bytes that drops the least recently used answers, so keeping never goes quiet. They follow [B06] because until a load can be stopped, a mistyped huge `each` would hang with no way out.

**[B11] The user is told.** `liven check` notes any one formula that took over 250 ms of processor time, by name and place, a note that fails nothing. The app shows that a load is working, on the progress line `Baking` already draws, and that a new edit stops it.

**[B12] The reference says it.** `docs/liven.md` loses each cap and gains a section on what Bingo does with big work: the three endings, the two resource refusals and the stop. `CLAUDE.md` follows.

**[B13] No picture moves.** Every change is to how a value is worked out, never to the value. `./check-looks` stays green with no reference redrawn, and `liven timing --load` on the target movie is no slower.

---

## Open Questions {#open-questions}

- **How often the stop flag is checked.** The sketch says every 4,096 turns; the right number is the one that costs nothing measurable in [B08]'s loop and still stops within a few milliseconds. It is settled by measuring, in the step that adds the flag.
- **Whether a compiled loop body is kept.** [B08] compiles a body met on the tree walk; whether that program is memoized by its text, as `ParseMemo` keeps trees, or made each time, depends on what compiling costs against a short loop. Settled by measuring.

---

## Non-goals {#non-goals}

- **Recursion, or an open loop.** [F08] is the language's one guarantee and what makes [B06] sufficient. Allowing either would trade it for a time limit. Not here.
- **A time limit on a formula.** Rejected: a formula that ends needs a way to be stopped, not a deadline, and a deadline is a cap by another name.
- **A larger cap.** Rejected by [B01]. Raising 1,000 to a million moves the wall; it does not remove it.
- **The engine's own caps on surfaces.** The loft's 262,144 vertices, a `fn` grid's sampling and the like are the painter's and the mesh's, not Bingo's, and are untouched.
- **New language.** No new function, form or value. A trailing comma in a written list is refused today; that stays as it is.

---

## Exit {#exit}

**An arc**, `bingo-runtime`. Its steps, in the order they must land:

1. The torture suite, red where the process dies ([B03]).
2. Chains read and worked by a loop ([B04]).
3. The stack guard in the parser and the tree walk ([B05]).
4. The stop flag, through the load and its workers, with the app's and the command's use of it ([B06], [B07]).
5. Loop bodies compiled from the tree walk ([B08]).
6. Packed lists and the memory refusal ([B09]).
7. The caps removed, and `callsCap` made a byte budget ([B10]).
8. The slow-formula note in `liven check` and the app's working line ([B11]).
9. The reference and `CLAUDE.md` ([B12]), with `./check-tests`, `./check-looks` and the load timing as the close ([B13]).

Step 1 comes first so every later step turns a red test green. Step 7 waits on step 4. The arc should start from a commit that holds [F01]'s change.

<!-- tug-brief: 1d969b61 -->
# Bingo's fast paths, bare

**Purpose:** When a movie is read, many workers work out every `frame` formula of every thing at once, and each still pays for retains, copies, hashing, allocation and locks it does not need. Remove what is left of them on those paths, measure each removal, and settle two questions the last arc left open.

---

## Purpose {#purpose}

The arc `bingo-across-cores` (joined as `7433ac71`) found that the waste on many workers was never locks around data but atomic reference counts on objects every worker shares, and removed the largest of them. It ended with a list of what its last samples still showed and two questions it did not answer. The user asks for a follow-up that removes "the remaining retains, copies, hashing, allocation and locks on the load's fast paths", and adds the two leftovers:

- "Whether those micro-row costs are acceptable. Fixing them would take a profiling pass to find where the time goes." The user: "do this profiling!"
- "Whether to accept the behaviors trade of processor time for wall time." The user: "wall time is the metric, I think."

This brief settles which removals are worth it, in what order, and what each must not change. It measures nothing itself: every sample and reading it asks for is the arc's work.

---

## Evidence {#evidence}

Nothing below was measured for this brief. The readings are the last arc's, in `spikes/load-memory/README.md`, "Bingo across the cores", taken on an Apple M4 Max with 12 performance cores; the code facts were read on `7433ac71`.

**[F01] What the last arc already fixed** — so it is not done twice: each flat row reads a kept list through a copy of its own (`Row.ownLists`, `List.owned`); `Bingo.Kept` boxes its `Scope` once (`Kept.held`) and the evaluator carries the frame's `Now` on the `Context`; `Scene.runChain` reads each link through a `borrowing` parameter and the actor through a pointer, its closures capturing `unowned(unsafe) self`; each actor keeps its chains in working order (`Actor.frameOrder`); `SpeedSamples` and `RestBoxes` are a `StripedTable`; `Cores.each` claims work by `Synchronization`'s `Atomic` and the sweep deals four pieces a worker where the movie reads no other moment; `inDepthRefusal` and `readHang` look a name up only for a refusal, and `ownTime` allocates nothing. **(read from the README and the arc's record)**

**[F02] Where the sweep stands** — `just bench-cores` on the arc's last tree, sweep as wall / processor ms. **(the last arc's reading, median of five)**

| Movie | sweep, 1 | sweep, 12 | speedup | inflation |
|---|---|---|---|---|
| `reels/ground.liven` | 2,628 / 2,624 | 577 / 5,510 | 4.55× | 2.10 |
| `reels/jaunt-moves.liven` | 3,906 / 3,898 | 1,263 / 5,121 | 3.09× | 1.31 |
| `reels/jaunt-behaviors.liven` | 2,508 / 2,500 | 1,036 / 3,505 | 2.42× | 1.40 |
| `reels/naturalistic.liven` | 308 / 307 | 89 / 861 | 3.46× | 2.80 |
| `reels/materials.liven` | 221 / 221 | 227 / 580 | 0.97× | 2.62 |
| `spikes/target-frames/individual.liven` | 1,171 / 1,167 | 738 / 1,505 | 1.59× | 1.29 |

**[F03] The tree evaluator retains the shared nodes it walks** — the last arc's samples of `ground` and `jaunt-moves` on 12 workers put the largest remaining cost in `swift_retain` and `swift_release` under `Bingo.Context.value`, `step`, `values`, `name` and `call` (`Sources/LivenKit/Bingo.swift`). `Expression` is a `final class` whose `Kind` is an `indirect enum` (`Bingo.swift:92`), so matching a case loads a box and each child taken out of it is a counted reference to a node every worker shares. **(the sample is the last arc's, not repeated; the declaration read)**

**[F04] A `Symbol` carries its text** — `Bingo.Symbol` is `{ id: Int, text: String, hole: Bool }`, equal and hashed by `id` alone (`Bingo.swift:300`–`322`). So a symbol already has a dense interned number, and every copy of one out of a node copies a `String`, a counted reference where the name is longer than fifteen bytes. **(the declaration read; that symbol copies show in a sample is inference, to be confirmed by the sample of [B01])**

**[F05] `Symbol`-keyed tables pay a full hash per lookup** — `Program.letIndex`, `Scope.kept`, `beatIndex` and the function tables are dictionaries by `Symbol`, read in `Context.name` and `Context.call`; the last samples showed `Hasher` and `RawDictionaryStorage.find` under both. Nineteen lines of `Sources/LivenKit` name `letIndex` or `beatIndex`. **(the sample is the last arc's; the count read)**

**[F06] Posing a thing copies the whole `Scene.Actor`** — `Scene.actor(_:)` (`FrameReads.swift:7`) returns the struct by value, and `let a = actor(x)` stands at 23 places in `Sources/LivenKit`, among them `sweepFrames`' `pose` in `Simulation.swift` and `speedRead`. Each copy counts every reference the actor holds. **(the code read; which of the 23 are on the sweep's path is the sample's to say)**

**[F07] A pose's formula values are a dictionary by name** — `Pose.framed` is `[String: Bingo.Value]` (`Scene.swift:309`), written a key a frame in `applyFrame`, which hashes a string and may allocate; 40 lines across `Sources/LivenKit` read or write `.framed`. The keys are a fixed table, `Scene.frameKeyTable` in `FrameKeys.swift`, appended to in an order `MomentMemo` already depends on. **(the code read)**

**[F08] Three micro rows read slower and their cause is not located** — `just bench-bingo` on the last arc's audit read `written list` 1.050 on a mark of 1.048, `list item` 1.079 on 1.048 and `flat loop` 1.103 on 1.063. The README names two causes as inferred: a kept `let` read on the flat program asks the row's own list copy before the program's table, a branch at every `.letValue`; and the tree's `Context` carries the frame beside its box (`Context.now`, `lenient`), a larger value made and copied for every `let` and list call. **(the readings verified by the last arc; the causes inference)**

**[F09] `Examples/behaviors.liven` trades processor time for wall time** — its sweep now splits under the built-in `follow` behavior's `ago`, each piece working out again the moments it looks back to: processor time 289 ms to 524, wall time on twelve workers 281 ms to 108. `just bench-bingo` reads a load's processor time alone, so it marks this row slower on every run. **(verified by the last arc)**

**[F10] An idle caller is not a lock** — `__ulock_wait` under `pthread_join` in `Cores.perform` is the calling thread waiting for its workers. **(the last arc's reading of its samples)**

---

## Decisions {#decisions}

**[B01] The arc samples first and decides nothing before it.** Its first step runs `just bench-cores` on the untouched tree as the baseline, then samples `reels/ground.liven` and `reels/jaunt-moves.liven` under `liven timing <movie> --load --workers 12` (`sample <pid> 5 -file …`), groups each leaf (`swift_retain`, `swift_release`, `Hasher`, `RawDictionaryStorage.find`, `swift_allocObject`, `__ulock_wait`) by its caller through the call tree's indentation, and disassembles a caller's offset with `lldb` where the copy is not plain from its name. The table of leaves by caller is written into `spikes/load-memory/README.md` under a new section, "Bingo's fast paths". Each of [B04] to [B08] is taken up only if that sample shows its cost; one the sample does not show is reported as not taken, with its count. The last arc's first guess at a retain site was wrong ([B05] of its brief), which is why.

**[B02] Wall time is the metric.** A step is taken where it lowers the sweep's wall time on twelve workers or its time on one worker, on any movie of the bench, and raises neither on any other past the run's noise. Inflation, processor time at twelve over at one, is the diagnostic that says where to look, not the bar: a step that lowers inflation and moves neither time is reported as not taken and taken out. Tests still bound processor time with `cpuSeconds` and never the wall clock; that rule is about a loaded suite, not about what is wanted.

**[B03] The `behaviors` trade is accepted, and the gate is made to read it right.** By [B02] a load 2.6 times faster on the wall for 1.8 times the processor time is a gain. `Scripts/bench-bingo.sh` reads each load's wall time as its gated row and prints its processor time beside it, ungated; the micro workloads stay in processor ns, which on one thread is the same thing. The script's header, `CLAUDE.md`'s rule and the README's "Named: `behaviors`" are rewritten to say so in the same change. This is done before any engine change, so every later gate run reads the new rows.

**[B04] The tree evaluates without counting its nodes; formulas are not moved to the flat program for this.** The two ways were weighed. The formulas a sweep still runs on the tree are the ones the flat program yields on: those that read `t`, `pose`, `place`, a moving param or the scene. Moving them means giving the flat program a frame, a job of another size and kind, which the last brief already set aside. Walking the tree without retains is contained in `Bingo.swift`, helps every tree path on one worker as well as twelve, and is what [F03] asks for. The means, in supported Swift only: `Kind` loses `indirect` where the compiler allows it, since its recursion goes through the class; the walk switches over a borrowed kind and reads children as `unowned(unsafe)` or `Unmanaged` references. The invariant is the one already written on `Bingo.Now` and `Scene.runChain`, extended to the tree: the `Kept` or `Program` that owns a tree outlives every evaluation of it, and no evaluation keeps a node past its return. It is written where the unowned read is made. A node's symbols are read in place, never copied out ([F04]).

**[B05] A name is found by a number, not a hash.** Where a node's program is fixed when it is parsed, the node holds the slot of the `let`, `fn`, beat or kept value it names, resolved then, and `Context.name` and `Context.call` index an array. Where it is not fixed, a template's body shared across fills, the lookup stays a table but keyed by `Symbol.id` through a table with no SipHash, an array by id or an open-addressed one of the arc's own. A file's own `let` or `fn` still wins over a built-in of its name, and a refusal still names the text.

**[B06] A thing is posed where it stands.** `Scene.actor(_:)` gains a reading that borrows: a closure-taking `withActor`, or a pointer as `runChain` takes one, under the same invariant. Only the call sites the sample of [B01] shows on the sweep's and the frame's paths are changed; the other `let a = actor(x)` sites stay as they are.

**[B07] A pose's formula values sit in slots by `frameKeyTable` index.** `Pose.framed` becomes a fixed slot a key, indexed by the key's place in `Scene.frameKeyTable`, with which keys are set in a bit mask; `applyFrame` writes by index, since `Actor.frameOrder` already knows each chain's key, and the 40 readers read by key constant. The table's order stays append-only, as `MomentMemo` needs. The storage must not cost an allocation a pose a frame more than the dictionary did; if no supported form on macOS 15 holds it inline, the slots hold only the keys a thing's chains set, sized once per actor. This is the widest step in files touched and changes no value.

**[B08] Any other shared table is taken only on a sample.** A table under one lock that the sample of [B01], or a sample taken after a later step, shows waiting is striped as `SpeedSamples` was, or given to each worker. [F10] is not one. `reels/materials.liven` splitting for no gain is level on the wall and is left.

**[B09] The micro rows are profiled, and the profile decides.** The arc samples `liven bingo --bench` on `written list`, `list item` and `flat loop`, on this tree and on `90316c82`, and names the instructions that differ, by disassembly where the sample is too coarse. Where the cause is one of [F08]'s two and its fix moves the row inside its mark and moves no other row out, it is fixed: the `Context`'s size in the same step as [B04], which reshapes it, and the `.letValue` branch on its own. Where it is not, the row's cause is written into the README as located, with its cost in ns, and the row is accepted by name. Either way the README's "inferred, not located" is replaced.

**[B10] The order is by what each step uncovers.** Samples first, then the gate's metric, then the small contained copy ([B06]), then the tree ([B04]) with the micro rows beside it since both turn on `Context`, then names by number ([B05]), which reads differently once the tree's retains are gone, then the pose's slots ([B07]), then whatever a fresh sample still shows ([B08]). `just bench-cores` is read after each step and its table written into the README with what the step changed.

**[B11] What no step may change.** No value: `LoadSplitTests` holds one worker and many to the same sweep, and `BingoCompiledTests`, `BingoTablesTests`, `BingoLimitsTests` and `KeptReadsTests` hold the tree and the flat program equal. No refusal's words. No look: `./check-looks` runs once at the end with `./check-tests`. No function in `Sources/` past 400 lines. Only supported Swift on tools 6.0 in Swift 5 mode, macOS 15: no underscored attribute or protocol hook, which was tried and removed. `just bench-bingo`, run alone on a quiet Mac, gates every step that touches a `Bingo*.swift`. Scratch goes in the checkout's `scratch/`.

**[B12] `SweepProcessorTests` is kept and its `tree` fixture's bound is read again.** If [B04] lowers the tree fixture's ratio well under its bound of six, the bound follows it down to several times the new reading, so the tree's retains cannot come back unseen as the flat program's cannot.

---

## Open Questions {#open-questions}

- **Does `Kind` compile without `indirect`, and does dropping it remove the box or only move it?** A case that holds `Kind` itself, rather than an `Expression`, needs it. Settled by the compiler and by the sample after [B04]; if the box stays, the unowned child reads carry the step alone.
- **How much of a template's tree can hold resolved slots?** A cast member's `bingo` block is one tree shared by every fill of its holes ([B05]). Settled by reading `BingoTemplate.swift` in the arc: if one program's slots hold for every fill, nodes carry them; if not, the id-keyed table serves those nodes.
- **The noise of a wall-time load row in `just bench-bingo`.** The gate's mark is what the base reads against itself; wall time on short loads may read wider than processor time did. Settled by [B03]'s first run: if the marks are too wide to catch a real slowing, the row gates on the lesser of the two ratios, wall and processor, and the README says so.

---

## Non-goals {#non-goals}

- **Moving `t`-, `pose`- and scene-reading formulas onto the flat program.** Weighed in [B04] and set aside: a larger change of another kind, and the tree's fix helps every path it would.
- **Timing each formula under `liven check` more cheaply.** Not taken by the last arc, with its reasons in the README; it costs `liven check` alone.
- **The `build` phase.** Not Bingo, and separate work.
- **Splitting the bake, or a simulated thing a formula poses.** The last arc found the store's lock makes it a loss.
- **An underscored `Hashable` hook or any unsupported attribute.** Tried and removed.
- **A wall-clock bound in a test.** `TimingRuleTests` refuses one; the benches read wall time.

---

## Exit {#exit}

**An arc.** Its steps, in order:

1. `just bench-cores` on the untouched tree (about ten minutes, a timeout of 1,800,000 ms) and the samples of [B01], written into the README's new section.
2. The gate reads wall time for loads ([B03]): the script, `CLAUDE.md`, the README.
3. Actors read in place ([B06]); the table read again.
4. The micro rows profiled ([B09]), then the tree walked without retains and the `Context` slimmed ([B04]); `just bench-bingo`; the table read again.
5. Names by number ([B05]); `just bench-bingo`; the table read again.
6. A pose's values in slots ([B07]); the table read again.
7. A fresh sample, and any table it shows waiting ([B08]).
8. `SweepProcessorTests`' bound ([B12]), `./check-tests`, `./check-looks`, and the README's table of before against after, each step with the wall time it moved or the words "not taken" and its numbers.

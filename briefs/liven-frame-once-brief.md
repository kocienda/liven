<!-- tug-brief: c5bade5b -->
# A frame worked out once

**Purpose:** A figure built of formulas works the same values out hundreds of times in every frame, and then again when the frame is painted. The engine keeps what a frame has worked out, for the frame, so a skeleton is posed once and the picture reads what the load already knows.

---

## Purpose {#purpose}

Round 1 of the depth mannequin spike (`spikes/depth-mannequin/`) drew a bare figure on a skeleton in depth. It has 45 shapes and 195 `frame` formulas, and each formula poses the whole skeleton to find its own part of it. One figure added 3 s to opening a 10 s movie. The user, on reading that: "OMG we must fix this. Basic flaw in the engine. We can't keep recalculating the same work over and over".

This is the first of four engine briefs from the sketch of 2026-12-05, and the one the others are measured against. The others are `briefs/liven-draw-order-in-time-brief.md`, `briefs/liven-outlines-by-formula-brief.md` and `briefs/liven-params-in-time-brief.md`.

---

## Evidence {#evidence}

**[F01] One figure costs 3 s to open and 11 ms a frame to draw.** `liven check spikes/depth-mannequin/scene.liven`, 301 frames, release build on 16 cores: 3.08 s wall and 33 s of CPU with the figure, 0.04 s for the set alone. `liven render` of the same: 7.47 s against 1.22 s, so about 10.8 ms a frame for the figure once the load is taken out. **(measured by the spike's agent, three runs of each check and two of each render; not rerun by me)**

**[F02] Every formula re-poses the skeleton.** The member's block has 45 `let`s and 50 `fn`s. Four `let`s read `t` (`yawv`, `rootv`, `walkv`, `phasev`, `spikes/depth-mannequin/props/mannequin.toml` lines 75 to 78), and everything a shape needs goes down from them through a ladder of functions seven or eight deep (`bat` to `bat2` to `J2` to `JL` to `legP` to `knee2` to `knee3`). The shapes call the top of that ladder about 200 times a frame. The agent estimates 15,000 to 20,000 function calls a frame. **(the block was read by an agent; the call count is an estimate, not a profile)**

**[F03] A `let` that reads the time is worked out at every read, by rule.** `Program.keepable` (`Sources/LivenKit/KeptLets.swift`, lines 44 to 61) keeps a `let` only when it reads nothing that can differ between two reads, and `t`, `pose`, `i` and `n` are named as never kept (lines 6 and 21). The `let`s kept since `fbd7ea78` are kept for a use for the whole movie. Nothing is kept for a use for one frame: each formula's evaluation copies the scope and builds a new `Context` (`Sources/LivenKit/Bingo.swift`, lines 1012 to 1025). **(verified by an agent's reading, with these citations)**

**[F04] The picture does not read what the load worked out.** The load sweeps every `frame` formula over every frame (`sweepFrames`, `Sources/LivenKit/Simulation.swift`, lines 680 to 731) and keeps each thing's pose in `sweptPoses`. The only reader of `sweptPoses` is `Drawing.run(of:key:)` (`Sources/LivenKit/Runs.swift`, lines 141 to 160), which the timeline's graphs and the guides read. `Scene.paint` goes through `framePose`, `pose` and `posed`, which work the formulas out again (`Sources/LivenKit/Scene.swift`, lines 2341, 2155, 1710). So a moving figure's formulas are paid for at load and paid for again in every frame painted, which is most of [F01]'s 11 ms. **(verified by an agent's reading; that it is "most of" the 11 ms is my inference from the 45 shapes being plain rounded rectangles)**

**[F05] A reader works its thing out again at every read.** `at('name')`, `size` and `tilt` go to `Scene.read` and then `framePose` (`Sources/LivenKit/FrameReads.swift`, lines 81 to 131), which runs the named thing's acts and formulas again. `PoseMemo` keeps only a group's pose, and `MomentMemo` is installed only for a movie that uses `ago` or `at_time` (`Scene.swift`, line 279). The spike's first version kept its joints in unseen discs and read them with `at`: 70 s of CPU for a sheet of eight figures, and a sheet of 25 was stopped after 22 minutes of CPU. `along` and `heading` also build a new `PathMeasure` at each read (`FrameReads.swift`, lines 199 to 224). **(the code by an agent's reading; the times by the spike's agent)**

**[F06] A call is dear because of how names are held.** An expression is a tree whose names are strings (`Bingo.swift`, lines 66 to 80). Reading a name walks a chain of dictionaries hashed by string (lines 1141 to 1185). A call to a file's `fn` builds a string key, a new dictionary of its arguments and a new set (lines 1190 to 1208); a built-in call checks set membership three times or more and allocates an array (lines 1209 to 1224). The spike measured about 10 µs of CPU a call during the sweep. **(the code by an agent's reading; that the allocations explain the 10 µs is an inference, not a profile)**

**[F07] A formula that moves keeps its thing out of every shortcut.** A formula that is not still makes its thing stir for the whole movie (`Sources/LivenKit/ChangeSpans.swift`, line 103), so it has no quiet span and no rest pose. That is right, and it means a moving figure gets nothing from the instant-frames work: what it costs is exactly what its formulas cost. **(verified by an agent's reading)**

**[F08] The tests that would catch a wrong kept value exist as a pattern.** `MomentTests.testAPassWorksEachFormulaOutOnceAtEachMoment` compares kept against not kept bit for bit; `LoadSplitTests.testSweptPosesAreTheSame` compares one worker with many; `KeptLetTests.testAUseKeepsItsOwn` and `testUsesInTwoShotsKeepTheirOwnMarkers` catch a value leaking between uses. None covers a value kept for a use for a frame. **(verified by an agent's reading of the test names)**

---

## Decisions {#decisions}

**[B01] A `let` is worked out once for a use for a frame.** A `let` that today is not kept only because it reads the time, or reads another `let` that does, is worked out once for the use at that moment and kept until the moment changes. Every formula of the use, on every shape, reads the kept value. This is the tool the mannequin lacks: its skeleton becomes `let`s, posed once. A `let` that reads `i` or `n` is still each copy's own, and one that reads `pose` or `place` is still each thing's own, as today.

**[B02] The picture reads what the load worked out.** Where the sweep has kept a thing's values for a frame, painting that frame, laying it out and reading it take them from there and do not work the formulas out again. A time that is not a swept frame's, a lenient load and a still drawn through a moment are worked out as today, once, by [B01]. Any frame can still be drawn alone (`CLAUDE.md`'s rule of 2026-12-04): the kept values are a shortcut to what working them out would give, never a different answer.

**[B03] A reader's answer is kept for the frame.** `at`, `size`, `tilt`, `along`, `heading` and `length` of a thing at a moment are worked out once in a pass and read from there, for every movie and not only one with moments. An outline measured for one read is the same measure for the next.

**[B04] A call costs far less.** Names are resolved when a formula is parsed, not looked up by string at every read, and a call to a `fn` allocates nothing it does not need. This is a rewrite of how `Bingo` holds a parsed formula and changes nothing a movie can see. It is last in this brief's order because [B01] to [B03] remove most of the calls, and what is left says how much this is worth.

**[B05] Kept and not kept give the same values, bit for bit, and a test holds each to it.** Each of [B01] to [B03] gets the test of [F08]'s pattern: the same movie worked out with the keeping off and on, compared exactly; one worker against many; two uses of one member, and one use in two shots, that must not share. [B04] is held by every existing test of `Bingo` and by `just test` whole.

**[B06] The check is `./check-looks`, and the measure is the mannequin.** `just test` green and `./check-looks` passing. Then, before and after each of the four decisions, in the release build: `liven check` and `liven render` on `spikes/depth-mannequin/scene.liven`, and on the same movie with its member's ladder rewritten as `let`s, which is the form [B01] is for. The rewritten member is scratch for the measurement and is kept out of the tree; the spike's own files are the spike's and are not edited by this arc.

**[B07] The targets.** With the skeleton as `let`s: the figure's load cost under 0.3 s for the 301 frames, a tenth of today's, and its cost to draw a frame under 2 ms. They are targets and not gates; what is reached is reported with the numbers.

---

## Open Questions {#open-questions}

- **Where a use's kept values for a frame live.** Beside `scope.kept`, keyed by the use (`Kept.namespace`) and the moment, held for a pass and for a thread as `MomentMemo` is, is the agent's suggestion from the code. The sweep splits frames across cores, so whatever holds them must share nothing between workers.
- **Whether [B02] keeps every key or only the pose.** `SweptPose` holds place, size, tilt, opacity and a framed shape. A formula's color, stroke and text may be kept there already or may not; whoever reads the code settles what is added.
- **How much memory a long movie's sweep may hold.** 300 frames of 45 things is nothing; an hour at 60 fps with a crowd is not. `SimulationStore` already keeps a bake under a budget with checkpoints, and may be the pattern.
- **Whether lists get the same care.** Reading a list by `sum` and `item` cost the spike 51 s of CPU against 33 s for five params and an `if`. It may fall out of [B04], or it may be a fifth decision.

---

## Non-goals {#non-goals}

- **A new word in the language.** No `frame let` or other new form: a `let` means what it means, and is simply not worked out twice. A movie written today gets faster without being edited.
- **Draw order, outlines and params in time.** Each has its own brief, named above.
- **The GPU painter.** `gpu-painter` is another arc's. This brief is about working values out, not painting them.
- **Compiling formulas to native code.** [B04] resolves names and stops allocating. A compiler is a larger thing, to be asked for only if [B07] is missed by a wide margin.
- **Any drawing.** The mannequin's round 2 is the spike's.

---

## Exit {#exit}

**An arc.** The order is [B01], [B02], [B03], [B04], each landing with its tests ([B05]) and the measurements of [B06] before and after. `docs/liven.md` says in "The bingo block" that a `let` is worked out where it is used; that sentence changes with [B01], and `CLAUDE.md`'s layout changes where what it says of `KeptLets.swift`, the sweep and the readers becomes incomplete. The three engine briefs that follow open once this has landed.

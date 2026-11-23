<!-- brief-skeleton v1 -->

# Bingo in the frame: values that read the time and other shapes

**Purpose:** Some motion is a formula and not a trip between poses: a spark falling under gravity, a window nudged by another's landing. Let a Bingo expression read the time and where other shapes stand, worked out in each frame, with every frame still a pure function of its time.

---

## Purpose {#purpose}

This is the second of two arcs. The first, `briefs/liven-bingo-load-brief.md`, gives a scene `=` expressions, `each` and a `bingo` block, all worked out once when the file is read. **This arc is opened only after that one has landed**, and it uses that arc's evaluator, grammar and function set as they stand.

Two cases ask for more than load time can give:

- **The firework's fall.** The Python the assistant wrote faked gravity with two `move`s, an `out-quart` burst and an `in-quad` drift 130 px down. A spark under gravity is one parabola in the time since the burst.
- **The pile's nudge.** `docs/liven.md` has held it as "the first case for Bingo" since before any of this was designed: a window answers another window's arrival, by where the two stand.

The user settled the scope in conversation: formulas, not handlers, are "enough Bingo for now", and the work is two arcs.

---

## Evidence {#evidence}

**[F01] The fall is two eased moves standing in for a formula.** Each spark in `~/Desktop/livens/props/firework.toml` has `move = [{ at = "$burst", dur = 0.55, to = [dx, dy], ease = "out-quart" }, { at = "$burst+0.55", dur = 1.0, to = [dx·1.15, dy·1.15 + 130], scale = 0.4, fade = 0.2, gone = true, ease = "in-quad" }]`. The second move's end point is the script's guess at where gravity would have put it. **(verified, by reading the file and the pasted script)**

**[F02] The nudge is written in Swift because a scene cannot say it.** `docs/liven.md`, "A choreography": the window pile "is its own type (`Pile.swift`)", and "the nudge is the one thing in it that acts and beats cannot say: a window answers another window's arrival, by where the two stand, after the fact, rather than at a time the file writes." **(verified, from `docs/liven.md` lines 1027 to 1041; `Pile.swift` itself was not read for this brief)**

**[F03] Everything downstream of the scene assumes a frame can be drawn from its time alone.** `liven still --at`, `--strip`, the app's scrubbing and frame cache (`Playback`), the onion skin's ghost frames and `draw_frame` each ask for one moment with no frame before it. **(inferred from `CLAUDE.md`'s account of those parts, not measured; confirming it is reading how `Drawing` draws a frame at `t`)**

**[F04] The schedule is read from acts.** `SceneSchedule` (`Sources/LivenKit/Schedule.swift`) gives the timeline each shape's arrival, leaving and acts' starts and ends. A value that changes all the time has no start or end to put on a bar. **(verified from `CLAUDE.md`; what the timeline should show is open below)**

**[F05] The canvas writes numbers.** A move, resize or tilt on the canvas writes `at`, `size` or `tilt` through `Placing`. The first arc already refuses a gesture that would overwrite an expression with a number ([B11] there). **(verified from `CLAUDE.md` and that brief)**

---

## Decisions {#decisions}

**[B01] An expression that reads the frame is kept and worked out in each frame.** Whether one is kept is decided by what it names: `t`, `pose`, or another shape. An expression that names none of them is the first arc's and becomes a number at load. There is no key or mark that says "per frame"; the expression says it.

**[B02] A frame is a pure function of its time.** Nothing is carried from one frame to the next: no state, no velocity that accumulates, no handler that fired earlier. This is what keeps scrubbing, the frame cache, a still at any moment and the frame gate working [F03]. It rules out a real simulation, such as sparks that collide, and that is accepted.

**[B03] Three things can be read.**

| Name | Is |
|---|---|
| `t` | the scene's time in seconds |
| `pose` | what this shape's acts gave it at `t` for the key the expression is written on: `at = "= pose + …"` reads its place, `tilt = "= pose + …"` its tilt |
| another shape, by `id` | `at("flash")`, `size("flash")`, `tilt("flash")` where it stands at `t`; `land("window-2")` and `leave("window-2")`, the times its schedule gives |

A prop's shapes read each other by their own ids, as `in` and `on` do.

**[B04] An expression sits over the acts, not in place of them.** The acts work out the shape's pose as they always have, and then a kept expression on `at`, `size`, `tilt` or opacity gives the final value, with `pose` the acts' answer. So a spark still bursts with a `move` and an `ease`, and the fall is added to it.

**[B05] Reading another shape must not loop.** A shape may read any shape whose value does not, in turn, read it. A cycle is refused by `liven check` at load, naming the shapes round it. Reading a shape's `land` or `leave` is always allowed, since the schedule comes from acts alone.

**[B06] The two cases are the test.** The firework in `Examples/` loses its second `move` for `at = "= pose + fall(t - $burst - 0.55)"`, with `fall` a `fn` in the prop's `bingo` block. The pile's nudge is written as an expression in a scene and compared, frame by frame, with what `Pile.swift` draws. If the nudge cannot be said this way, that is a finding to bring back, not a reason to add handlers inside this arc.

**[B07] `Pile.swift` and the posted Shorts are not touched.** The nudge written in Bingo is a new scene beside the choreography, which stays in code and keeps drawing `short-layout` as it does. `./check-frames` prints `1149 frames, 0 differ`.

**[B08] A kept expression costs only the scenes that write one.** A scene with none draws by the path it draws by today. An expression is parsed once at load and only evaluated per frame.

---

## Open Questions {#open-questions}

- **What dragging a shape writes when its `at` is a formula over `pose`.** The drag could write the resting `at` the acts start from and leave the formula alone, which is what the user would expect of a spark; that needs the resting place and the formula to be two keys, where [B04] has the formula on `at` itself. Either the formula moves to a key of its own (`offset = "= fall(…)"`), or the drag stays refused as in the first arc. It decides the syntax, so it is the first thing to settle.
- **What the timeline shows for a kept value.** It has no start and no end [F04]. A mark on the shape's row that it carries a formula may be all that is true to say.
- **Whether `Guides` and the onion skin need anything.** Both draw from a frame at a time and should follow for free [F03], but a formula's path through space is not an `along` track and will not be drawn as one.
- **How far reading another shape reaches.** Inside a group, across a prop's edge by `<use>/<id>`, and whether a copy of an `each` reads its neighbour (`at(i - 1)`), which is what a chain or a trail wants.

---

## Non-goals {#non-goals}

- **Handlers and events.** No `on land`, no script that runs when something happens. The user settled on formulas; a handler carries state between frames, which [B02] rules out.
- **Simulation.** No physics stepped from frame 0, no collisions, no springs running free. `briefs/liven-motion-brief.md` rejected free-running springs for the same reason.
- **Replacing the pile choreography.** See [B07].
- **A general keyframe track.** Still the motion brief's non-goal. A formula is not a track, and the inspector grows no keyframe editor here.
- **New grammar.** The evaluator, the `bingo` block and the function set are the first arc's. This arc adds names to read and nothing else to the language.

---

## Exit {#exit}

**An arc**, opened after `liven-bingo-load` has landed. Its work, in the order it wants to land:

- Settle where the formula is written, from the first open question, since every later piece reads that key.
- The evaluator told which names are the frame's, and an expression sorted at load into worked out or kept.
- `t` and `pose` on a shape's own values, drawn per frame; the firework's fall as its test.
- Reading another shape, with the cycle check; the nudge as its test, against `Pile.swift`'s frames.
- `liven check`'s errors for a cycle and for a name that is not a shape.
- The app: the canvas gesture, the timeline's mark, the inspector's field.
- `docs/liven.md`, with its "first case for Bingo" paragraph rewritten to say what was built, and the assistant's instructions.
- `./check-frames` at `1149 frames, 0 differ` throughout.

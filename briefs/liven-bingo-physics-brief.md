<!-- brief-skeleton v1 -->

# Physics: things that are simulated, and baked

**Purpose:** Bingo cannot say a collision, a spring, a flock or a particle that has a velocity, because nothing is carried from one frame to the next. Let a thing be simulated from a moment on, with the result baked so that every frame is still reproducible.

---

## Purpose {#purpose}

The frame brief ruled simulation out: "A frame is a pure function of its time. Nothing is carried from one frame to the next… It rules out a real simulation, such as sparks that collide, and that is accepted."

Setting Bingo beside Director's Lingo, the user reversed that: "I want N7, since I do indeed want collisions, springs, flocking, real particles, etc." and, of the handover from acts to simulation, "Yep. *physics*. Love this direction."

This is the second of seven arcs. It is opened after `liven-bingo-math` has landed, whose `angle`, `unit`, `dot`, `dist` and `sum` a step rule is written with.

---

## Evidence {#evidence}

**[F01] A frame is drawn from its time alone.** `Scene.image(at:)` (`Sources/LivenKit/Scene.swift`) draws a moment by asking `posed(_:_:strict:)` for each actor's pose at `t`, and `frame` formulas are applied there from `t`, `pose` and the readers (`FrameReads.swift`). No value survives from one call to the next. **(verified, by reading the signatures and `docs/liven.md`, "In each frame: frame")**

**[F02] Mutual reads are refused, which is what a flock or a collision is.** "No thing may read itself, through others or not. When the scene is read, every loop that passes through a read is refused." Two balls that push each other each depend on where the other is. **(verified, from the reference and `FrameReads.checkReads`)**

**[F03] Loading a scene already walks every frame.** "Every `frame` formula is then worked out at every frame of the scene, once, when it is read." So a pass over the whole of a scene's time at load is something the engine does today, and a bake is a second one. **(verified, from the reference)**

**[F04] The firework's fall is a formula standing in for physics.** `Examples/props/firework.toml` has `frame = { at = "= pose + fall(t - $burst - 0.55)" }` with `fn fall(s) = if s > 0 then [0, 130 * s * s] else [0, 0]`. It is a parabola added on top of a `move` that is still running its own eased drift; nothing has a velocity, so the spark does not keep the speed it burst with. **(verified, from the reference's listing of the example)**

**[F05] The app caches frames by number and draws ahead.** `Playback` (`Sources/LivenAppCore/Playback.swift`) keeps drawn frames and fills the cache around the playhead, off the main thread. A frame that costs a bake to draw the first time has to fit that. **(verified, by reading the file's outline)**

**[F06] The canvas writes a thing's place.** A drag writes `at` through `Placing`, and a gesture that would overwrite a formula is refused. **(verified from `CLAUDE.md` and the load brief's [B11])**

---

## Decisions {#decisions}

**[B01] The rule becomes: a frame is a function of its time and the file.** Not of what was drawn before, of the machine, or of the frame rate. Scrubbing, a still at any moment, the frame cache and `./check-frames` all hold under it.

**[B02] Two layers, as the user chose.** Underneath, an open step rule: a thing names its own state and writes each value's next as a Bingo formula, so anything can be simulated. On top, named forces the engine has built in, which is what the assistant and the inspector reach for first:

| Force | Does |
|---|---|
| `gravity` | a steady acceleration, the scene's unless the thing writes its own |
| `drag` | slows a thing by its speed |
| `spring` | pulls toward a point or another thing, with a stiffness and a damping |
| `collide` | keeps bodies apart and bounces them, with `bounce` and `friction` |
| `flock` | separation, alignment and cohesion among the copies of one `each` |

A named force is the engine's code, not a formula expanded from text. A thing may write both; the forces act and then its step rule has the last word.

**[B03] `collide` is the engine's alone.** Resolving two bodies changes both at once and cannot be written as one thing's formula. In this arc a body is a circle (a `disc`, and anything else by its bounds unless it says otherwise) or an unturned box (a `rect`), and the frame's edges may be walls. A thing moved only by its acts collides too: it pushes and is not pushed, which is how a floor, a paddle or a moving wall is made.

**[B04] Every thing steps at once from the step before.** A step reads its own state and other things' places and velocities as they stood at the end of the previous step. So mutual reads are legal inside a simulation [F02], the order things are written in changes nothing, and the answer is the same on every run.

**[B05] The step's rate is the scene's own, apart from `fps`.** 120 steps a second unless the scene says otherwise. A frame whose time falls between two steps takes its place between them. So a scene exported at 24, 30, 60 or 29.97 is the same motion, as the user required: "we must be stable in the face of fps changes." A test bakes one scene at two frame rates and compares the state at the times they share.

**[B06] A thing is simulated from a moment, and its acts hand it over.** `from` is a time or a beat, 0 if none. Before it, the thing is where its acts put it. At it, the simulation starts with the place its acts gave it and the velocity they were moving it at. After it, the simulation owns the thing's place, and its acts still own what the simulation does not, so a spark can `fade` and be `gone` while it falls. The firework is the test: the `move` bursts the spark, then gravity takes it, and the second `move`'s drift and the `fall` formula both go.

**[B07] The whole scene is baked when it is read, and again on an edit.** One pass from the earliest `from` to the end, kept, so any frame is a lookup. An edit to a simulated thing, or to anything one reads, bakes again from 0. Where a bake's size passes a budget it keeps checkpoints and steps again between them. `liven still --at 6` bakes as far as second 6 and no further. A scene with nothing simulated bakes nothing and loads as it does today.

**[B08] The app bakes off the main thread and says so.** The canvas keeps the frames it has until the new bake is in, then drops the cache [F05]. The bake's progress shows where the status of a load shows. Playing waits for it.

**[B09] The bake is the same every time.** One thread, things in file order, no system randomness (`rand` and `noise` only), the same arithmetic on each step. Tests compare a bake's numbers within a tolerance, never a movie's bytes, since a later OS may round a sine differently.

**[B10] Readers reach into a simulation, and out of it.**

- A `frame` formula may read a simulated thing with `at`, `size` and `tilt`; the bake is done first.
- `vel('name', k)` gives a thing's velocity, simulated or moved by acts.
- `hit('a', 'b')` gives the time two bodies first touched, and a time past the scene's end if they never do, so `t - hit('ball', 'floor')` is how long ago the ball landed.
- `overlaps('a', 'b')` gives 1 or 0 for whether two things' bodies overlap now, simulated or not.

A step may read things moved by acts and other simulated things. A step that reads a thing whose `frame` formula reads a simulated thing is refused in this arc, with both named.

**[B11] Particles are copies.** A burst is an `each` whose copies start with different velocities (`polar`, `rand`) and, if they are to come one after another, different `from` times. Nothing is born or removed during a bake; a particle that is finished is `gone` by an act.

**[B12] On the canvas a drag moves where a simulated thing starts.** Never where it is at the playhead, as the user agreed. The timeline shows a simulated thing's stretch as a bar from its `from` to its end, and dragging the bar's start writes `from`.

**[B13] The words are settled in the arc, on these lines.** A scene-level `[physics]` table for `gravity`, `rate` and `walls`; a `physics` table on a thing for `from`, its mass and the named forces; and under it `state` and `step` for the open layer, where a step formula reads `dt`, the thing's own state by name and the readers. `liven bingo` prints them, the reference says them inside the range the assistant is sent, and `Examples/` gains scenes the tests read: the firework under gravity, balls that bounce and collide, a spring, and a flock.

**[B14] The posted Shorts do not move.** None is simulated, and `./check-frames` prints `1149 frames, 0 differ`.

---

## Open Questions {#open-questions}

- **Turning.** In this arc a collision changes where a body goes and never how it spins, and a turned `rect` collides as its unturned box. Whether bodies should spin, and a `path` collide by its own outline, wants trying with real scenes first.
- **Handing back.** A thing is simulated from `from` to the end. Whether one may be handed back to its acts at a later moment, such as a ball that settles and is then moved off by an `exit`, is not decided; an `exit` that fades it where it lies already works under [B06].
- **Where the bake's budget sits.** A thousand copies for ten seconds at 120 steps is about a million states. Measure before choosing between keeping every step and keeping checkpoints.

---

## Non-goals {#non-goals}

- **Stepping once per frame.** Rejected by [B05]: it makes a different movie at each frame rate.
- **Interaction.** Nothing reads a mouse or a key. A simulation is baked, not played with.
- **Things born during a simulation.** See [B11].
- **A third-party physics engine.** Nothing is fetched to build; the integrator and the collisions are Liven's own.
- **Fluids, cloth, joints and ropes.** Bodies, springs and flocks only. A rope is springs between copies, if a scene wants one.
- **Seeing a simulation's values.** The graph and the value at the playhead are the next arc, `liven-bingo-seeing`.

---

## Exit {#exit}

**An arc**, opened after `liven-bingo-math`. Its work, in the order it wants to land:

- The bake: the step loop at its own rate, state kept per thing, a frame's place taken between steps, and the fps test of [B05].
- The open layer: `state` and `step`, with the handover from acts [B06]; the firework's fall as its test.
- The named forces without contact: `gravity`, `drag`, `spring`.
- `collide`, with bodies, walls, things moved by acts, and `hit` and `overlaps`.
- `flock`.
- `vel` and the reads across the edge of a simulation, with the refusal of [B10].
- The app: the bake off the main thread with its progress, the cache dropped, the drag and the bar of [B12].
- `liven still` baking only as far as it must.
- The reference, `liven bingo`, the instructions and the examples.
- `./check-frames` at `1149 frames, 0 differ` throughout.

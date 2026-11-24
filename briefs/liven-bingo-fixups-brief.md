<!-- brief-skeleton v1 -->

# Bingo fixups: what the audit of the nine arcs found

**Purpose:** An audit of the landed Bingo work found five defects that give a wrong picture or stop the program, and a handful of smaller ones beside them. Fix them, each with the test that was missing, before anything new is built on top.

---

## Purpose {#purpose}

All nine Bingo arcs have landed (load, frame, math, physics, seeing, past, behaviors, film loops, data). The user asked for an audit: "Determine if the changes are actually good, not just the plan in the abstract… Do we need to make fixups? Or, can we move on from here with confidence?"

The answer was that the architecture holds and the defects are narrow. The suite is green at 1,373 tests and `./check-frames` prints `1149 frames, 0 differ`, so none of these is caught by a test today. This brief is the fixes.

---

## Evidence {#evidence}

Findings marked **reproduced** were run with scratch scenes against the built `liven`. Findings marked **read** were traced through the code and not run.

**[F01] A simulation that diverges stops the program.** A scene of 40 discs, each on a spring with `stiffness = 1000000`, no walls: `liven trace` ends with `Fatal error: Double value cannot be converted to Int`. The trap is `Int((v / cell).rounded(.down))` in `gridPairs`, `Sources/LivenKit/Bodies.swift` line 255, reached once 32 or more bodies collide. The step in `Simulation.swift` checks nothing for finiteness, and `stiffness`, `damping` and `drag` have no upper bound in `Physics.swift`. Bingo's own formulas are held finite (`Context.finite` in `Bingo.swift`); the forces are not. **(reproduced)**

**[F02] The same scene with walls gives nonsense and says nothing.** With `walls = true` the 40 balls end in one corner, all at `[10, 1070]`, and `liven check` passes. The scheme is semi-implicit Euler, unstable when `stiffness / mass · dt² > 4` or `drag · dt > 2`, where `dt` is `1 / rate`. **(reproduced; the bound is from reading the step)**

**[F03] A still disagrees with the movie when a `frame` formula reads `hit`.** A ball that lands at 1.5 s, with `frame = { opacity = "= clamp(hit('ball', 'floor') - t, 0, 1)" }`: `liven still --at 1` matches none of the movie's frames 29 to 31, and the same scene without the formula matches exactly. `Bodies.swift` line 296 reads `store?.last.hits`, and a still bakes only through its own moment (`BakeExtent`), so a touch after it is "never". `at_time` of a later moment has the same shape: `SimulationStore.swift` holds a lookup to what has been baked. This breaks the rule that a frame is a function of its time and the file. **(reproduced for `hit`; read for `at_time`)**

**[F04] Friction is taken once per step of contact.** `Bodies.swift` lines 203 to 206 and 227 to 239 multiply the speed along a contact by `1 - friction` each time the bodies touch. A ball at rest on a floor touches at every step, so at 120 steps a second it loses its sideways speed almost at once: traced, 61 px/s falls to 0.12 px/s in 0.3 s. The result changes with `rate`, which the physics brief ruled out ("we must be stable in the face of fps changes" was said of frames; `rate` is the same promise one layer down). **(reproduced)**

**[F05] A ball at rest reports a speed.** In the same trace the ball's velocity settles at `[0, -3.57]` and stays there. `vel` and a `step` formula read that number. **(reproduced)**

**[F06] A word from data is read again as a formula.** `BingoValues.fill` puts a row's field into a string as text, and `BingoValues.evaluate` then treats any string that starts with `=` as Bingo. A CSV cell `=1/0` under `text = "$name"` stops the scene with "`shape[0].text` is `=1/0`: a finite value"; a cell `=1+1` would draw `2`; a cell `==x` loses a `=`. The refusal names the shape and never the file or the row. A word filled into a formula, as `"= $score * 6"` with the cell `t`, is read as a name and may work out silently. A behavior's params are already filled by kind (`Behaviors.swift` lines 381 to 398); data is not. **(reproduced for the first; read for the rest)**

**[F07] A CSV cell is retyped and rewritten.** `SceneData.swift` lines 420 to 423 make any cell of digits a number, and a text draws it through `Props.written`: `007` draws `7`, `1.50` draws `1.5`, a long id loses digits. Cells are not trimmed, so `Ann, 40` gives the word ` 40`. An empty cell in a column of numbers is an empty word, and `"= $score * 6"` then fails to parse with no row named. **(read)**

**[F08] A `$` cannot be written under an `each` over data.** `text = "$USD"` in a copy over rows is refused as no field of the list, and there is no escape. **(read, `BingoValues.swift` line 368 and `Props.substitute`)**

**[F09] `ago` and `echo` look back in different times under a clock.** `ago` goes through `sceneMoment` (`Clock.swift` line 305), which is local time. `echo` draws at `t - j * gap` in the scene's time (`Scene.swift` line 1852). At `speed = 2` a follower's lag and a trail's gap of the same number differ by two; at `speed = -1` one reads the future. The film-loops brief left this open and it was answered two ways. The one test, `testAgoAndEchoWrap`, runs at speed 1, where they agree. A formula clock is treated as pace 1 for `ago`. **(read)**

**[F10] A very small ping-pong span stops the program.** `Clock.swift` line 101 does `Int(leg)`, which traps when `e / span` is past `Int.max`; `span = 1e-19` passes the guard above it. **(read)**

**[F11] A loop's seam may show the wrong moment for one frame.** `Clock.swift` line 93 takes `(e / span).rounded(.down)`; a frame time that should fall exactly on a pass's start can fall a hair short. Starts and spans such as 0.1 and 0.3 at 30 fps are where to look. **(read, not confirmed)**

**[F12] A thing's own physics replaces a behavior's whole table.** `BingoValues.keepBehaviors` merges `physics` one key deep: a thing's `collide = { bounce = 0.9 }` drops the friction a behavior gave. A `physics` on the thing that is no table is overwritten without a word. **(read, `BingoValues.swift` lines 185 to 199)**

**[F13] A thing's name is put into a behavior's formula unescaped.** `.thing` and `.place` params are written as `'\(v)'` (`Behaviors.swift` lines 395 and 398), so a name holding a `'` breaks the formula with an error about text the user never wrote. **(read)**

**[F14] A behavior reads neither the scene's beats nor its data, by design.** `Behaviors.swift` line 432 builds a behavior's scope with no beats and no lists. A behavior is a library file used by many scenes, and its params are worked out in the thing's own scope, so a beat reaches it as a param. The reference does not say so. **(read)**

---

## Decisions {#decisions}

**[B01] A simulation that leaves the numbers is refused, with the thing and the moment.** Each step checks every simulated thing's place and velocity; one that is not finite, or farther than a million pixels from the frame, stops the bake with a refusal that `liven check` prints and the app shows: the thing, the time, and the force most likely at fault. No conversion to `Int` in the bake may trap [F01].

**[B02] Forces that cannot be stepped stably are refused when the scene is read.** A spring with `stiffness / mass · dt² > 4`, or a `drag` with `drag · dt > 2`, is refused naming the thing and the `rate` that would hold it [F02]. This catches the silent case that [B01] cannot.

**[B03] A frame's value never depends on how far the bake went.** When any `frame` formula of a scene reads `hit`, or reads a moment that may lie later than its own through `at_time` or a negative `ago`, a still bakes the whole scene as a movie does. What a formula reads is known when the scene is read (`Kept.reads`), so the choice is made there and scenes that read neither keep the short bake [F03]. `hit` keeps its meaning: when two things first touched, in the whole scene.

**[B04] Friction acts through the push between two bodies, so it does not change with `rate`.** The speed lost along a contact is at most `friction` times the speed turned back across it. At rest that is `friction × gravity` each second, whatever the rate; on a bounce it is a share of the impact. Pairs and walls take the same rule [F04]. The examples that collide are retuned by eye and their tests follow.

**[B05] A body at rest has no speed.** A thing held in resting contact reports a velocity of 0 across the contact [F05].

**[B06] A value from data is filled by its kind, in one place.** There is one filler for a `$name`, used by a prop's params, a behavior's params and a row's fields, in place of the three there are now.

- A word filled into a text is that text and is never read as a formula, whatever it starts with [F06].
- A word filled into a formula is refused, naming the list, the row and the field.
- A number or a point filled into a formula is written as a formula reads it.
- `$$` is a `$` [F08].
- A refusal that comes from a row names the data's source and the row.

A prop's own fill does not change for any file that reads today, which `./check-frames` and the fixtures hold.

**[B07] A CSV cell keeps what was written.** Unquoted cells are trimmed. A column is numbers when every cell reads as one. A number drawn into a text is drawn as its cell wrote it, so `007` stays `007`; in a formula it is its value. An empty cell in a column of numbers is refused with the file and its line [F07].

**[B08] `echo` looks back in local time, as `ago` does.** Under a clock an echo's `gap` is in the thing's own seconds, so a trail and a follower of the same number agree at any speed, backward and on a ping-pong's return. A formula clock gives `ago` the local time the formula gives, not a pace of 1 [F09]. The reference says so, and closes the film-loops brief's open question.

**[B09] No clock arithmetic may trap or slip at a seam.** A span is at least a thousandth of a second, refused below that, and the pass and leg are worked out without a conversion that can trap [F10]. A frame time within a millionth of a second of a pass's start is that start [F11], tested at real frame times.

**[B10] A behavior's physics and a thing's own are merged table by table.** `collide`, `flock` and each spring keep the keys the thing did not write. A `physics` on the thing that is no table is refused [F12].

**[B11] A name that cannot be quoted is refused where it is given.** A `thing` or `place` param holding a quote mark is refused at the use, naming the param [F13].

**[B12] A behavior stays closed to the scene's beats and data, and the reference says how to pass one in.** A beat or a count reaches a behavior as a param, written in the thing's scope [F14]. Opening the scope would tie a library file to one scene's names.

**[B13] Every fix lands with the test that would have caught it.** At the least: a diverging spring refused; the collision grid at 32 or more bodies against the plain pairs; a still equal to the movie's frame with `hit` in a formula; friction equal at two rates; a ball at rest; a data cell starting with `=`, one with leading zeros, one empty, one untrimmed, and a literal `$`; `ago` and `echo` at speed 2, backward, and on a return leg; a tiny span; a loop's seam at 30 fps; a behavior's `collide` under a thing's own.

**[B14] The posted Shorts do not move.** `./check-frames` prints `1149 frames, 0 differ`.

---

## Calls you have not seen {#unseen-calls}

- **[B03] bakes the whole scene for a still, where it could have made `hit` answer only for touches so far.** The second is cheaper and changes what `hit` means. To change it, say `hit` is causal.
- **[B04] chooses friction through the push between bodies.** This changes how every colliding example moves. To keep today's look instead, friction could stay a share per bounce and become a rate only at rest.
- **[B08] moves `echo` to local time.** The other way round, `ago` in scene time, is equally consistent. Say so to swap.
- **[B12] leaves behaviors closed.** The audit's report listed this as a problem to fix; on reading the code it is the design. To open it, say a behavior may read the scene's beats and lists.
- **[B01]'s limit of a million pixels and [B09]'s least span of a thousandth of a second are numbers I chose.** Either changes by naming another.

---

## Non-goals {#non-goals}

- **Fast bodies passing through thin ones.** There is no swept test, and a disc moving farther in a step than a floor is thick goes through it. The reference gains a line on it and on raising `rate`. A swept test is its own work.
- **The cost of the bake.** The collision grid puts everything in one cell beside a frame-wide floor, every edit bakes again from 0, and the budget does not count `state` values. None gives a wrong picture. Measure first; its own arc.
- **Spin, and handing a thing back from physics to its acts.** Still open from the physics brief, and both want the store reshaped.
- **One table for Bingo's special forms, and words or colors as values.** Structural, and they belong with the next feature that needs them.
- **Number formats for a label.** Still the data brief's open question.
- **Spelling.** `liven-american-english` is its own change.

---

## Exit {#exit}

**An arc.** Its work falls in three groups that do not depend on one another:

- **Physics:** the refusals of [B01] and [B02], the bake extent of [B03], friction and rest in [B04] and [B05], the examples retuned.
- **Data and filling:** the one filler of [B06], the CSV cells of [B07], the merge and the quoting of [B10] and [B11].
- **Clocks:** `echo`'s time in [B08], the guards of [B09].

Then the reference for [B08], [B12] and the note on fast bodies, the tests of [B13], and `./check-frames` at `1149 frames, 0 differ`.

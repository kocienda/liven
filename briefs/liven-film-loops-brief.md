<!-- brief-skeleton v1 -->

# Film loops: a group or a prop on its own clock

**Purpose:** Everything in a scene runs on the scene's one clock, so nothing can loop, play backward, hold or run at another speed, and a prop has to be told when it starts through a param in every time it writes. Give a group and a prop's use a clock of their own.

---

## Purpose {#purpose}

A Director film loop was a cast member with its own little score: a walk cycle, a spinner, a flag. It was placed on the stage as one sprite and it looped while the movie went on. It is the most-used Director feature Liven has no word for.

This is the sixth of seven arcs, opened after `liven-bingo-behaviors`. It does not depend on physics; it follows it so that what a clock does to a simulated thing is decided with the bake in hand.

---

## Evidence {#evidence}

**[F01] A prop carries its start time by hand.** `Examples/props/firework.toml` takes a `burst` param and writes it into every time: `{ at = "$burst", dur = 0.55, … }`, `{ at = "$burst+0.55", … }`, `fall(t - $burst - 0.55)`. `Examples/fireworks.liven` uses the prop six times and differs only in `burst`. A prop has no time of its own to be placed in the scene's. **(verified, from the reference's listing of the example and the files)**

**[F02] An act's time is the scene's time.** `time(_:_:)` in `Sources/LivenKit/Scene.swift` reads seconds or a beat, both on the scene's clock, and a `frame` formula's `t` is "the scene's time in seconds". **(verified)**

**[F03] The only loops are built into shapes.** The `wave` kind is "three bars rising and falling on a 0.96 s loop", in Swift; `blink` and an accent's `count` repeat one act. No group of things can repeat. **(verified, from the reference's table of shapes and acts)**

**[F04] The schedule is one stretch of time per act.** `SceneSchedule` gives each act a start and an end, and the timeline draws one bar for it. **(verified from `CLAUDE.md`)**

---

## Decisions {#decisions}

**[B01] A group and a prop's use may carry `clock`.** Everything inside runs on a local time worked out from the scene's: every act's times, every `frame` formula's `t`, and the built-in loops of the shapes inside. Outside the group, nothing changes.

**[B02] The clock's keys.**

| Key | Is |
|---|---|
| `start` | the scene time, or beat, at which local time is 0; 0 if none |
| `span` | how much local time plays before it repeats; by default, to the end of the last act inside |
| `mode` | `once` (the default), `loop`, `ping-pong` or `hold`, which stays on the last moment |
| `count` | how many times a `loop` or `ping-pong` runs; without it, to the scene's end |
| `speed` | local seconds per scene second, 1 by default; a negative one plays backward |

**[B03] `start` alone is the common case, and it frees props from a time param.** A prop is written from 0 and placed with `clock = { start = 0.9 }` [F01]. The firework example is rewritten so: its `burst` param goes from every time, and its frames are compared with the ones before.

**[B04] A clock may be a formula.** `clock = "= <formula of t>"` gives the local time outright, for a remap the keys cannot say, such as time that eases to a stop. It is worked out in each frame.

**[B05] Clocks nest.** A clocked group inside a clocked group runs on the inner time worked out from the outer.

**[B06] A reader reads a thing on its own clock.** `at('spinner/arm')` gives where the arm is now, on the spinner's time. `land` and `leave` give scene times, of the first pass.

**[B07] A simulated thing may not be under a clock that repeats or runs backward.** A bake has one direction. Under `once` with a `start` and a positive `speed` it is allowed, the simulation running on local time. Anything else is refused by `liven check`, naming the thing and the clock.

**[B08] The timeline shows the repeats.** A clocked group's row draws its acts' bars once, solid, and each repeat as a ghost of them, with the clock's `start` a handle that drags. The inspector's Arrange pane gets a Clock section with the keys of [B02].

**[B09] The assistant is told.** The reference gains the clock inside the range it is sent, with the rule that a thing that repeats is a group on a `loop` and never the same acts written out again.

**[B10] The posted Shorts do not move.** `./check-frames` prints `1149 frames, 0 differ`.

---

## Open Questions {#open-questions}

- **Whether `echo` and `ago` inside a clocked group look back in local time or scene time.** *Answered:* both look back in local time, along the line the thing's own time runs on at that moment, so a looping trail's echo of a pass's first moment is the last moment of the pass before, and a trail and a follower of the same number agree at any speed, backward and on a ping-pong's return; a formula clock gives the rate its formula runs at. `docs/liven.md`, "Clocks: a group's own time", says so.
- **What a `loop` does to an act that removes its thing.** A `gone` at the end of a pass should bring the thing back at the start of the next. Confirm when writing it.

---

## Non-goals {#non-goals}

- **Jumping the scene's own playhead.** No `go to frame`. The scene's time only goes forward; a clock bends time inside a group.
- **A clock on a single shape.** A group of one is the way, so there is one rule for what is inside.
- **Sound following a clock.** Liven has no sound.

---

## Exit {#exit}

**An arc**, opened after `liven-bingo-behaviors`. Its work:

- Local time for a group and a prop's use: acts, formulas, the shapes' own loops; nesting.
- The modes, `count` and `speed`; the formula form.
- The readers on a clocked thing, and the refusal of [B07].
- The schedule's repeats, the timeline's ghosts and handle, the inspector's Clock section.
- The firework rewritten with `start`, compared frame by frame; a spinner and a walk cycle as examples.
- The reference and the instructions.
- `./check-frames` at `1149 frames, 0 differ`.

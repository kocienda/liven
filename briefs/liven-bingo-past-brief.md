<!-- brief-skeleton v1 -->

# Reading another moment: followers, echoes and trails

**Purpose:** A formula can read where a thing stands now and never where it stood a moment ago. Let a formula be worked out at another time, so one thing can follow another late, and a thing can leave its earlier selves behind it.

---

## Purpose {#purpose}

Director's trails ink left a sprite's earlier positions on the stage. The motion a scene wants from that is wider: a string of beads each a beat behind the last, a ghost that repeats a leader's path, a smear behind a fast move. All of them are one question, "where was it then?"

This is the fourth of seven arcs, opened after `liven-bingo-seeing`. It comes after physics on purpose: for a thing driven by formulas another moment is worked out, and for a simulated thing it is looked up in the bake, and one form has to cover both.

---

## Evidence {#evidence}

**[F01] The readers read now.** `at('name', k)`, `size`, `tilt` give a thing's value at the frame's own time; their second argument is the copy number. `t` is the only time a formula has. **(verified, from `docs/liven.md`, "In each frame: frame", and `Bingo.readers`)**

**[F02] A reader's second argument is taken.** Since `k` is the copy, a time cannot simply be added as another argument without `at('ball', 2)` meaning two things. **(verified, from the same table)**

**[F03] A thing reading itself is refused.** "No thing may read itself, through others or not." Reading one's own earlier place is recursion with no end for a `frame` formula, and is exactly what a simulation does legally. **(verified, from the reference)**

**[F04] A frame at any time can be asked for.** `posed(_:_:strict:)` takes a time, and acts may start before 0 s, so a pose before the scene begins is defined. **(verified, from `Scene.swift`'s signatures and the reference's note that "a move may start before 0 s")**

---

## Decisions {#decisions}

**[B01] `ago(seconds, formula)` works a formula out as of an earlier moment.** Everything inside it, `t`, `pose` and every reader, is as it was `seconds` before. `at_time(time, formula)` is the same for a moment named outright, a number or a beat. Both are forms of the grammar, like `sum`, and both are legal only under `frame` and in a step. So `ago(0.1, at('ball'))` is where the ball was a tenth of a second ago, and the readers keep their copy argument [F02].

**[B02] One form, two sources.** For a thing moved by acts and formulas the earlier value is worked out [F04]. For a simulated thing it is read from the bake, taken between steps as a frame's is. A moment before a simulated thing's `from` gives what its acts gave it then.

**[B03] The loop check counts a read at another time as a read.** A thing may not read itself in the past through `frame` formulas [F03]; a chain is fine, bead 3 reading bead 2 reading bead 1. A simulated thing may be read at any earlier time by anything, itself included, since the bake holds it.

**[B04] `echo` draws a thing's earlier selves, built in.** A key on a shape or a group: `echo = { count = 6, gap = 0.04, fade = true }` draws it again as it stood at each of `count` earlier moments, `gap` apart, behind itself and fainter. It works for anything that moves, by acts, formulas or physics, and needs no `each` and no formula. This is the trail; it is built in because it is the first thing a model would otherwise write out by hand as copies.

**[B05] Results are kept while a scene loads.** A chain of followers asks for the same earlier values again and again. The load pass that works out every formula at every frame keeps what it has worked out by thing, key and time.

**[B06] The posted Shorts do not move.** `./check-frames` prints `1149 frames, 0 differ`.

---

## Open Questions {#open-questions}

- **How `echo` shows on the timeline and under a `clip`.** An echo is drawn, not a shape of its own, so it has no row; whether it is clipped with its thing should follow whatever a shadow does. Settle when drawing it.
- **A limit on `ago` inside `ago`.** A long chain is cheap with [B05]; a formula that nests them deeply by itself may not be. Measure, then cap if needed.

---

## Non-goals {#non-goals}

- **Reading the future as a special case.** `ago` with a negative number works and needs no name of its own.
- **Motion blur.** An echo is a few drawn copies, not an integral over the shutter.
- **A follower behaviour.** `follow` as a named behaviour with a `lag` param is the next arc, `liven-bingo-behaviours`, and is written with `ago`.

---

## Exit {#exit}

**An arc**, opened after `liven-bingo-seeing`. Its work:

- `ago` and `at_time` in the parser and the evaluator, over formulas and the bake.
- The loop check of [B03].
- The kept results of [B05].
- `echo`, drawn for a shape and a group.
- The reference, `liven bingo`, the instructions, and an example the tests read: a string of beads and a trail.
- `./check-frames` at `1149 frames, 0 differ`.

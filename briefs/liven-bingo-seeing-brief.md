<!-- brief-skeleton v1 -->

# Seeing Bingo: a value at the playhead, a graph over time, a path on the canvas

**Purpose:** A formula's or a simulation's values exist nowhere a person or the assistant can look. Show what a value is now, how it runs over the scene and where a thing travels, so that Bingo is tuned by looking and not by guessing.

---

## Purpose {#purpose}

Director had the Message window, where `put` printed any expression, and a watcher beside it. Bingo has `liven check`, which says where a formula breaks and nothing about one that works. With physics, a thing's place comes out of a bake and is written in no file at all.

This is the third of seven arcs, opened after `liven-bingo-physics`, so that what it shows covers a `frame` formula and a simulated thing alike.

---

## Evidence {#evidence}

**[F01] The timeline knows nothing of a `frame` formula.** `SceneSchedule` (`Sources/LivenKit/Schedule.swift`) gives a thing's arrival, leaving and acts, and the timeline's rows and bars are made from it (`TimelineRows`). A search of `Schedule.swift` and the `Timeline*.swift` files for `frame` formulas or `Framing` finds none. A thing moved only by a formula has an empty row. **(verified, by the search)**

**[F02] The inspector lists a thing's formulas and not their values.** `Framing` (`Sources/LivenAppCore/Framing.swift`, 57 lines) is "a thing's `frame` formulas, listed and typed in the Arrange pane's In Each Frame". **(verified from `CLAUDE.md`; the pane was not opened for this brief)**

**[F03] Every formula is already worked out at every frame.** The reference: "Every `frame` formula is then worked out at every frame of the scene, once, when it is read." The numbers a graph needs are computed at load and thrown away. **(verified, from `docs/liven.md`)**

**[F04] Guides draw tracks already.** `Guides` (`Sources/LivenKit/Guides.swift`, `Drawing.guides(at:)`) gives each path's points and each move's `along` track in the frame's coordinates, for `still --guides`, `draw_frame`'s `guides` and the canvas. **(verified from `CLAUDE.md` and the file's signatures)**

**[F05] The assistant sees pictures and not numbers.** Its tools draw a frame or a strip (`draw_frame`, `liven still`). To learn that a ball lands at 2.4 s it has to read a strip of frames by eye. **(verified from `CLAUDE.md`'s account of the allowlist and tools)**

---

## Decisions {#decisions}

**[B01] The engine gives a value's run over the scene.** One call on a `Drawing`: for a thing's address and a key (`at`, `size`, `tilt`, `opacity`, a simulated thing's velocity or a named state), the value at each frame. It reads the load pass's results [F03] and the bake, and works nothing out twice. Everything below draws from it.

**[B02] The inspector shows each value at the playhead.** Beside every formula in In Each Frame, and for a simulated thing its place, velocity and state, the number now, changing as the playhead moves.

**[B03] The timeline draws a graph in the thing's row.** A thing with a `frame` formula or a simulation gets a lane that opens under its row: one line a number, two for a point, scaled to its own range with the least and greatest marked. Hovering reads the value at that time. It is read-only; a graph is not a keyframe editor.

**[B04] The canvas draws where a thing goes.** For a selected thing moved by a formula or a simulation, its path over the scene as a guide, with a tick each frame so speed can be read from their spacing. It joins `Guides` [F04], so `still --guides` and `draw_frame`'s `guides` draw it too and the assistant sees it.

**[B05] The command prints values as text.** `liven bingo --eval '<formula>'` works one out, with `--scene`, `--at` and `--thing` for a formula that reads a scene, a time or `pose`. `liven trace <scene> <thing> [--key at] [--every 0.25]` prints a thing's values down the scene's time, and `hit` times where there are any. Both join the assistant's allowlist and instructions [F05], so it checks a landing by reading a number.

**[B06] A broken formula is shown where the value would be.** The same message `liven check` prints, in the inspector's row, in place of the number.

---

## Open Questions {#open-questions}

- **How tall a graph lane is, and whether several keys share one.** It wants looking at in the app with the fireworks and a bouncing ball open.
- **Whether a thing moved only by acts gets a graph and a path too.** The engine call of [B01] can answer for any thing. It would be useful and it is more to draw; decide once the formula lanes exist.

---

## Non-goals {#non-goals}

- **Editing a value on its graph.** Still no keyframe track.
- **A debugger.** No breakpoints and no stepping through a formula; a formula is one expression.
- **A console in the app.** `liven bingo --eval` is the Message window.

---

## Exit {#exit}

**An arc**, opened after `liven-bingo-physics`. Its work:

- The engine's call of [B01], over formulas and the bake.
- `liven bingo --eval` and `liven trace`, with the allowlist and the instructions.
- The path in `Guides`.
- The inspector's values and the broken formula's message.
- The timeline's graph lane.
- `docs/liven.md`, "The app" and the commands.

# Liven physics handing back: a simulated thing returns to its acts at a moment

**Purpose:** Once a thing is simulated it stays simulated to the scene's end. A ball that falls and settles cannot then be moved off by an act; it can only fade where it lies.

---

## Purpose {#purpose}

The physics brief left this open in its own words: "A thing is simulated from `from` to the end. Whether one may be handed back to its acts at a later moment, such as a ball that settles and is then moved off by an `exit`, is not decided". The outline of 2026-11-24 listed it among the leftovers, and the sketch made it the fifth of six arcs with one call already taken: the moment is written, not detected.

---

## Evidence {#evidence}

**[F01] A thing's `physics` has a start and no end.** `Physics.keys` is `from`, `mass`, `gravity`, `drag`, `spring`, `collide`, `body`, `flock`, `pushed`, `state` and `step` (`Sources/LivenKit/Physics.swift` line 94). `from` is read as a time (line 117), and each simulated thing carries the step it starts at (`Simulation.swift` lines 22 and 70). **(verified)**

**[F02] The handover into the simulation is defined; the one out of it is not.** The physics brief's [B06]: at `from` "the simulation starts with the place its acts gave it and the velocity they were moving it at. After it, the simulation owns the thing's place, and its acts still own what the simulation does not, so a spark can `fade` and be `gone` while it falls." `Simulation.handoverTime(of:)` is that moment (`Simulation.swift` line 169). **(verified that the function exists; the rule is quoted from the brief)**

**[F03] Stills and the movie once disagreed about a simulation.** The Bingo fixups arc's commit names "stills that disagree with the movie" and "simulations that ... settle falsely" among what it repaired (`2e272fb`). A rule that depends on when a thing happens to come to rest is the kind that produces both. **(verified from the commit subject; the fixes themselves were not re-read)**

**[F04] The bake can stop at a moment.** `BakeExtent` is whole, through a moment for a still, or later off the main thread (`CLAUDE.md`, the engine's layout). A simulation is stepped on an absolute grid at `rate` steps a second. **(from `CLAUDE.md`, not re-read in the code)**

---

## Decisions {#decisions}

**[B01] `physics.until` is the moment a thing is handed back.** It is a time or a beat, as `from` is, and it must come after `from`; one at or before it is refused. With no `until` a thing is simulated to the end, as today, so no existing scene changes.

**[B02] The moment is written, never detected.** A "when it settles" rule would make the handback depend on the bake, and a still drawn at a moment would have to bake past it to know. A written time keeps `still` and `render` agreeing by construction [F03]. The author finds the time by reading it: `liven trace` prints the thing's place and velocity down the scene, and the timeline's graph lane shows where the line goes flat.

**[B03] After `until` the thing's rest place is where the bake left it.** Its acts resume from there. An act that says how far (`exit.by`, a move's `by`, an accent) is applied from that place; a move's `to` goes from that place to its target; `fly` and `appear` are entrances and have already happened. If the simulation turned the thing, its tilt is handed back the same way. A `frame` formula's `pose` is the handed-back pose with the acts on it.

**[B04] Between `from` and `until` the simulation owns the place, as now** [F02]. An act that would move the thing in that span is still overridden; nothing about the span before `until` changes.

**[B05] The velocity is dropped.** A thing handed back is at rest unless an act moves it, and `vel('name')` reads `[0, 0]` from `until` on. Handing back is for a thing that has settled; one still moving at `until` stops dead, which the author sees at once and fixes by choosing a later moment. Carrying the velocity into an act would need an act that starts with a speed, which no act has.

**[B06] After `until` the thing is no longer a body.** It leaves the simulation: nothing collides with it, no spring or `flock` reads it, and its `step` formulas stop. What it touched before stays in the record `hit` reads. A thing that must still be bumped into after it is moved is a pusher, which `collide` already has.

**[B07] The bake stops stepping a thing at its `until`**, and a simulation whose every thing has been handed back stops altogether, so a scene that settles early bakes less [F04].

**[B08] `until` is a value like any other.** A formula may give it when the scene is read, so each copy of an `each` can be handed back at its own moment, with `stagger` or `spread`.

**[B09] The app shows the span.** The timeline draws a simulated thing's span from `from` to `until`, and its `until` drags as a bar's end does; the Arrange pane's physics values are shown up to `until`; an act after it draws as an ordinary bar. The existing refusals of a simulated thing under a clock that repeats or runs backward stay as they are.

**[B10] The reference and an example.** `docs/liven.md` documents `until` beside `from`, and `Examples/bounce.liven` or a new scene shows a ball that settles and is carried off by an `exit`. `./check-frames` must print `1149 frames, 0 differ`.

---

## Calls you have not seen {#unseen-calls}

- The velocity is dropped at `until` [B05]; to carry it, say so, and the arc must define an act that begins with a speed.
- A handed-back thing stops being a body [B06]; to keep it as something others collide with after it is handed back, change it there.
- A simulated tilt is handed back with the place [B03]; I did not read whether a simulation turns a thing today, and if it does not, that clause says nothing.
- A thing is simulated once: there is no second `from` after an `until`. To let a thing re-enter, that is a list of spans and a larger arc.

---

## Open Questions {#open-questions}

- How an act that starts after `until` finds its starting place in `Scene.posed` was not read. Today `posed` starts every pose from the thing's written place (`Scene.swift` line 1370) and the simulation overrides it; [B03] needs the bake's last place to stand in for the written one from `until` on. Whether that is one substitution or touches each act is for the arc to find.

---

## Non-goals {#non-goals}

- **Handing back when a thing settles.** Rejected in [B02].
- **Handing a group back part by part.** `until` is on the thing that has `physics`.
- **Changing `from` or the handover in.** Both stay as the physics brief's [B06] has them.

---

## Exit {#exit}

An arc. First `until` read and refused where it should be [B01], and the bake stopping a thing there [B06], [B07], tested by the bake's own tests. Then the pose after `until` [B03], [B05], tested by a ball that settles and is carried off, with a still at a moment after `until` compared against the same frame of the movie. Then the timeline and the pane [B09], the reference and the example, and `./check-frames`.

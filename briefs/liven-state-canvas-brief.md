# Liven state canvas: choose a state and drag things into its picture

**Purpose:** A scene's states are pictures of the scene by name, and the app can show a `go` on the timeline, but a state's picture can only be changed by editing the text. The one part of a scene that is most naturally arranged by eye is the one part the canvas cannot arrange.

---

## Purpose {#purpose}

The transitions brief named this as it closed: "Editing a state on the canvas. Choosing a state and dragging things into its picture is the natural next stage and is not in this one. Nor is a skew handle." The outline of 2026-11-24 listed it among the leftovers, and the sketch made it the last of six arcs: it is the only one that is all app and no engine, and it depends on none of the others.

---

## Evidence {#evidence}

**[F01] The engine reads states and gos.** `Sources/LivenKit/States.swift` reads `[state.<name>]` and `[[go]]`, makes each go's moves and merges them into the things' moves by start time (lines 3, 95, 126, 147). **(verified)**

**[F02] What a state may hold is settled.** The transitions brief's [B11]: a state is "a table keyed by a shape's `id` or a group's name, holding a move's targets", which are `at`, `size`, `scale`, `tilt`, `skew`, `opacity`, `color`, `stroke`, `stroke_width` and a path's `d`; a kind's own keys are not a state's to change. Its [B12]: a state is complete, the scene as written with the state's overrides, and the scene as written is the state `rest`, which no `[state.rest]` may redefine. **(quoted from the brief)**

**[F03] The app tells the user to edit the text.** `Goes.refusal` in `Sources/LivenAppCore/Goes.swift` answers a drag of a move a go made with "move the go on the ruler, or change `[state.<name>]` in the text". The timeline draws each go as a marker labeled with its state (`TimelineView.swift` line 755). The transitions brief's [B21]: "The app follows the engine in its first cut and adds no new gesture." **(verified)**

**[F04] A state can be drawn alone.** The transitions brief's stage list gives `liven still --state` and `draw_frame`'s `state`. **(quoted from the brief; the flag was not run)**

**[F05] Every canvas gesture is one saved edit of a shape.** `Placing` writes a move, resize or tilt, `Measuring` a typed number, `Painting` a paint, `PointEditing` a path's `d`, each through the one edit path in `Editing` with its save, re-apply and undo (`CLAUDE.md`, LivenAppCore's layout). All of them write to the shape's own keys. **(from `CLAUDE.md`, not re-read in the code)**

---

## Decisions {#decisions}

**[B01] The canvas shows one picture at a time: the scene in time, or a state.** A State control at the head of the canvas lists Rest and each state by name. With a state chosen the canvas draws that state's picture, as `still --state` draws it [F04], whatever the playhead says. Pressing Play, or choosing Rest, returns to the scene in time. Double-clicking a go's marker on the ruler chooses its state.

**[B02] While a state is chosen, an edit writes into the state.** A move, a resize, a tilt, a typed position, size, angle, skew or opacity, a paint, and a drag of a path's points each write the target under `[state.<name>]` at the thing's `id` or the group's name, and leave the shape's own keys alone. It is the same gesture and the same one undo step [F05], written to another address.

**[B03] Only a state's keys can be edited there** [F02]. Every other field of the inspector is shown and disabled while a state is chosen, with one line saying a state holds where a thing is and how it is painted, and that its text or radius is changed at Rest. Insert, Delete, Duplicate and Arrange's order are disabled the same way: a state does not add or remove things.

**[B04] A thing a state names needs an `id`, and gets one.** Editing a shape with no `id` in a state writes an `id` on the shape, by the rule Rename uses to pick a free name, in the same undo step as the override.

**[B05] An override equal to the written value is removed.** A state is complete [F02], so a key absent from the state already means the written value. Dragging a thing back to its rest place takes the key out; an emptied table for a thing is taken out with it. Reset to Rest, on the selection's menu, removes every override the state holds for the selected things.

**[B06] It is always plain which picture is being edited.** While a state is chosen the canvas carries the state's name on a band at its head and a tinted border, and a thing the state overrides is marked in its selection handles and on its timeline row. A user must never drag a thing believing they moved it for the whole scene.

**[B07] States are made and removed from the same control.** New State… asks for a name, refuses `rest` and a name taken, writes an empty `[state.<name>]` and chooses it. Rename State… carries the name through every `go` that names it, as one undo step. Delete State… removes the state and the gos that go to it after a question that says how many gos go with it. Add Go to This State puts a `[[go]]` at the playhead.

**[B08] The skew handle comes with it.** A selected thing's box gets a skew handle beside its tilt handle, at Rest and in a state, writing `skew` as the inspector's field does. The transitions brief deferred it in the same sentence [F03], and a state is where skew is most often used.

**[B09] The refusal and the assistant follow.** `Goes.refusal` [F03] now says to choose the state and move the thing there. A prompt sent while a state is chosen says which state is showing, and the frame attached is the state's picture.

**[B10] No engine change.** The engine's states, gos and stills stay exactly as they are [F01]; this arc is `LivenApp` and `LivenAppCore`, with the new logic tested in `Tests/LivenAppTests/`. `./check-frames` is run all the same and must print `1149 frames, 0 differ`.

---

## Calls you have not seen {#unseen-calls}

- The State control is at the head of the canvas [B01]; to put it in the toolbar or the inspector's Document pane, say where.
- Play leaves the state and returns to the scene in time [B01]; to keep the state chosen while playing, change it there.
- An override equal to the written value is removed without asking [B05]; to keep it written, strike that sentence.
- Delete State… removes the state's gos with it after one question [B07]; to refuse while any go names it, change it there.
- A prop opened as a document has no State control: a prop file holds no states.

---

## Open Questions {#open-questions}

- Whether a path's points can be edited inside a state [B02] depends on whether `PointEditing` can write a `d` to an address that is not the shape's own. If it cannot without a rewrite, the arc lands the other gestures first and says so; the decision that a state's `d` belongs on the canvas stands.

---

## Non-goals {#non-goals}

- **A timeline per state, or keyframes.** A state is a picture and a `go` is the only way to reach it, as the transitions brief decided.
- **A preview of the blend between two states.** Play shows it.
- **Onion skins of other states.** The onion skin stays a thing of time.
- **Editing a state by a sentence in a new way.** The assistant already edits the text; it only learns which state is showing [B09].

---

## Exit {#exit}

An arc. First the chosen state as part of a window's state and the canvas drawing it [B01], [B06]. Then the one redirection of an edit's address [B02], [B04], [B05], tested in `LivenAppCore` for move, resize, tilt and paint. Then the disabled fields [B03] and the State control's commands [B07]. Then the skew handle [B08], the refusal and the prompt [B09], and `docs/liven.md`'s part on the app.

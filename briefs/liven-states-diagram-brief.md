<!-- tug-brief: f1cc6794 -->
# A states diagram that runs across or down the frame

**Purpose:** Liven draws one diagram form, `layers`. A lifecycle — what states a thing can be in and what moves it between them — has no form, and Tug's `states` form now runs down the page as well as across it. Liven should draw `states` in both directions.

---

## Purpose {#purpose}

The user, after Tug's `states-orient` arc landed:

> Bring over the diagram support we just added to `tug/sinewy-arena` to make vertically-laid-out diagrams.

Tug's arc gave its `states` form an `orient` key, so that a lifecycle too long for the width runs top to bottom instead of being cut down to fit. Liven has no `states` form to give the key to. So bringing it over means writing Liven's `states` form, with both directions from its first day.

---

## Evidence {#evidence}

**[F01] Liven draws `layers` alone** — `Diagrams.forms` in `Sources/LivenKit/Forms/Diagram.swift` names the six forms, `drawn` is `["layers"]`, and an entry naming any other form is refused. `Diagrams.keys` lists the entry keys the drawn form takes (`layers`). **(verified)**

**[F02] Tug's `orient` is a parameter of `states`, not a form** — Tug's brief `cdb3042c` ("A states diagram that lays out down the page") settles these points, and the arc landed in Tug as `5855fd7de`:
- `orient` takes `horizontal` or `vertical`.
- The vertical figure keeps every placement rule, turned a quarter. The start dot sits above the first state, side states stand to the right, and lanes run down the left. A return from a side state comes into its target's right edge.
- One routine places both directions, written "along" and "across" the main line.
- Three things are not a pure quarter turn:
  - A label's chip sizes its gap by its height.
  - Two labeled arrows between a state and its side state stack.
  - A lane's label wraps at the ordinary width.
- A vertical state grows taller to hold its transition ends.
- The main-line budget is read per direction at layout: six across, nine down.

**(verified by reading the brief and the audit of the landed arc)**

**[F03] Tug's placement rules are stated by where a transition's two ends stand, not by direction** — `Move` in `tugdeck/crates/tuggraphics/src/diagram/spec.rs` sorts each transition as `Step`, `Over`, `Drop`, `Rise` or `Back`. That is what lets one routine serve both directions. Tug's `states.rs` is 1,062 lines after the arc. Its constants are in pixels: `GAP_MIN` 56, `PORT_STEP` 24, `LANE` 36, `ROW_GAP` 66 and others. **(verified)**

**[F04] Tug chooses the direction by a fixed width; Liven has none** — with no `orient`, Tug lays the figure out across, and turns it down the page only when it is wider than `MAX_W` (1,040 px). A Liven diagram is fitted into its box (`size`) at one measure `s`, held between a floor and a cap that are shares of the frame's shorter side (`Layers.floorShare` 0.022, `capShare` 0.05 in `Sources/LivenKit/Forms/Layers.swift`). Liven's default frame is a tall 1080×1920. **(verified)**

**[F05] The pen lacks what a `states` figure draws** — the marks in `Pen.Mark` (`Sources/LivenKit/Forms/Pen.swift`) are `band`, `cell`, `chip`, `text`, `rule`, `arrow` and `head`. Their limits:
- `head` points only `up` or `down` (`Pen.Direction`).
- An arrow is one straight segment.
- There is no start dot.

A `states` figure needs:
- heads in all four directions;
- lines that turn, for the lanes and returns;
- a filled dot;
- a second outline, for an `end` state.

**(verified)**

**[F06] Liven's diagram brief puts `flow` before the other forms** — `briefs/liven-diagrams-charts-brief.md` [B12] and Exit item 4: "`flow` first, then the rest by want". It also leaves open whether each look's `[pen]` reads well by eye (its Open Questions, "How far the manner goes"). The `layers` stills are the only figures judged so far. **(verified)**

---

## Decisions {#decisions}

**[B01] `states` is the next diagram form Liven draws, ahead of `flow`.**
- The user asked for vertical diagrams, and `states` is the form that has them.
- `flow` stays next after it.
- This changes the order in `briefs/liven-diagrams-charts-brief.md` Exit item 4, which is "the rest by want". The want is now stated.

**[B02] The form keeps Tug's fields and rules.**
- The fields are `states`, `transitions` and `start`.
- A state is `id`, `name`, `sub`, `tone`, `end` and `under`.
- A transition is `from`, `to`, `label`, `tone` and `dashed`.
- `orient` is `horizontal` or `vertical`.
- Placement follows the five moves of [F03] and the quarter-turned rules of [F02].
- A Tug spec is rewritten as a Liven `[[diagram]]` entry by rote, as the diagram brief's [B02] asks.
- `key`, `what` and `where` are Tug's keyed table, which Liven does not draw, so they are left out.

**[B03] One routine places both directions, over an axis.** It places everything along the main line and across it, and maps that to x and y at the end, as Tug's does [F02]. Tug's three exceptions to the quarter turn come with it. Two copies of the placement would drift.

**[B04] With no `orient`, the figure is laid out both ways and drawn in the one that reads larger.**
- Each direction is fitted into the entry's box, and the one with the larger `s` is drawn.
- Where both reach the cap, it is drawn across.
- A written `orient` is never overruled.

The choice follows from the measured text and the box alone, so one entry always draws one figure. This replaces Tug's width rule [F04]: Liven has no fixed width, and its box and frame are often tall, so the larger measure is the honest test of which figure reads better.

**[B05] Sizes are multiples of `s`, as in `layers`.**
- Tug's pixel constants [F03] become multiples of `s`, starting from their ratio to Tug's 13 px type.
- They are then set by drawing, per the diagram brief's [B06].
- `s` is held between the frame's floor and cap, with the notes `layers` gives for least type, cuts and overflow.

**[B06] The budgets are a frame's, tighter than Tug's.**
- The main line starts at five states across and seven down. Side states, transitions and lanes keep Tug's budgets until drawing says otherwise.
- Going over a budget draws all the same, with a note.
- Slips are notes. A refusal is only for an entry that leaves nothing to draw: no states, or an unknown form.

**[B07] Each state is a group under the diagram, and transitions are its parts.**
- The form unfolds as `layers` does: the diagram's group addressed at the entry, a group per state named so a thing can stand `on` it, and its parts unaddressed beneath the scene's shapes.
- Tones (`good`, `bad`, `caution`, `outside`) and `end` are painted from the look's `[pen]`.

**[B08] The pen grows the marks a `states` figure needs.**
- Heads in four directions.
- A routed line of straight runs with rounded turns, carrying its tone and `dashed`.
- A start dot.
- An `end` state's second outline.

The pen remains the only writer of paint keys, so the new marks are drawn in each look's manner like the old ones [F05].

**[B09] The work is a still diagram, and no posted frame moves.** The figure is whole from its first frame, as `layers` is. `./check-frames` must still print `1149 frames, 0 differ`.

---

## Open Questions {#open-questions}

- **Whether a `states` figure reads well in Neomod and Tooled.** Routed lines, heads in four directions and the start dot are new marks in both manners. This is the diagram brief's open question, asked again of new marks. Only the user's eye on stills in each built-in look settles it.

---

## Non-goals {#non-goals}

- **Builds.** A state arriving on a marker, and parts on the Score, are the diagram brief's Exit item 2. A `states` figure here is still.
- **Turning `layers`, or a vertical `tree` or `flow`.** `layers` runs top to bottom by meaning. Tug left `tree` and `flow` for arcs of their own, and they are not drawn in Liven yet.
- **Tug's width rule for choosing the direction.** Replaced by [B04]: a fixed width means nothing in a box that is sized by the scene.
- **Transposing a finished drawing.** Names are set horizontally, so the direction has to enter before sizes are placed, as Tug found.
- **The keyed table.** Tug's `key`, `what` and `where` serve a transcript's table. Liven draws no table.
- **Linking or porting Tug's code.** The diagram brief's [B01] holds: Tug's Rust is the reference, and Liven's form is written in Swift.

---

## Exit {#exit}

**An arc.** The shape of the work, in the order it lands:

- **Reading.** Read the `states` entry: its keys, its slips as notes and its refusals. Sort transitions into the five moves. Add `states` to `Diagrams.drawn`.
- **The pen.** Add the marks of [B08], with tests beside the existing `PenTests`.
- **Across the page.** Lay out the horizontal direction over an axis [B03] at multiples of `s` [B05]. Test it against a Liven rewrite of Tug's golden spec `states-diff-store.json`.
- **Down the page.** Add the vertical direction, the taller states, and the choice and budgets of [B04] and [B06]. The reference subject is the full sketch-to-join lifecycle with `devise`, `review` and `waiting`, which Tug's arc used.
- **Words and examples.** Write the form in `docs/liven.md` under "Diagrams" and add `Examples/states.liven`. Draw it in each built-in look for the user's eye, and update `CLAUDE.md`'s layout line.
- **The frame gate.** `./check-frames` prints `1149 frames, 0 differ`.

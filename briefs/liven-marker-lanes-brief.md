<!-- tug-brief: 818b6e18 -->
# Marker lanes and a Markers section

**Purpose:** Markers that stand close together on the Score cover one another, so their names cannot be read or pressed. They need room to stand apart on the ruler, and one place that lists them all.

---

## Purpose {#purpose}

The user's report: "Markers smash into each other in the score now. We need a better way to untangle and see markers when they become packed together. Do we need a section for markers in the inspector?"

A scene paced to its narration has a marker on many words, and a breakdown has one per shot besides. At the zoom a whole scene fits in, their tags overlap until none can be read.

---

## Evidence {#evidence}

**[F01] Beats' and stills' tags are all placed on one line with no check against each other** — `TimelineRulerView.markers()` in `Sources/LivenApp/TimelineView.swift` gives every beat's and still's tag the same `y` in the markers' band and an `x` at its time; nothing compares one tag with another. **(verified, read in the code)**

**[F02] Only a go's tag avoids a tag it would cover, and it does so by stepping right** — the same function moves a go's tag past any tag it intersects, so the tag leaves its own line's side while the line stays on its time. **(verified)**

**[F03] The markers' band is a fixed 18 pt** — `TimelineHeights.beatBand` in `Sources/LivenAppCore/TimelineScale.swift`; `TimelineHeights.ruler` is the time band plus it, and the Score's folded and starting heights are sums that include it. **(verified)**

**[F04] The same `markers()` answers both the drawing and the press** — the ruler draws from it and hit-tests against it, so one placement rule serves both. **(verified)**

**[F05] The inspector already has a Stills section** — `InspectorSections` in `Sources/LivenAppCore/InspectorSections.swift` has `.stills`, shown where the scene names any stills. The gos are made in the States section. There is no section for beats. **(verified)**

**[F06] A marker's edits already exist as single undo steps** — `TimelineBeats` (add, move, rename, the end) and `TimelineParts` (Delete and the arrows on a selected beat) in LivenAppCore; the narration lane writes a beat's cue (`NarrationLane`). **(verified by the layout notes in `CLAUDE.md`; the functions' exact names were not re-read)**

---

## Decisions {#decisions}

**[B01] The markers' band grows lanes.** Markers are placed in time order; a tag that would cover a tag already placed drops to the next lane down. The band is one lane tall when nothing collides, and at most three. One rule places beats, stills and gos alike, which replaces the go's step to the right ([F02]): a tag always starts at its own line.

**[B02] Past three lanes a tag shrinks to its line and a dot.** A marker that fits in no lane is drawn as its line with a dot at the band's first lane, with no name. Its name shows in a tooltip on hover, and its full tag is drawn on top of the others while it is selected or dragged. It is still pressed, dragged and renamed as any marker.

**[B03] The ruler's height follows the lanes in use.** The band's height is the lanes in use at the current zoom times the lane's height, so the ruler, the folded Score and the rows under it move as markers pack and unpack. The change of height is not animated while zooming. `TimelineHeights` gains the lane count as an input; the placement itself (which marker in which lane, which shrunk) lives in LivenAppCore, tested without a window, and the ruler's drawing and pressing both read it ([F04]).

**[B04] The Property Inspector gains a Markers section.** One row a marker, in time order: its name, its time in the ruler's units, and the words it quotes where it is cued. A click selects the marker and puts the playhead on it; a double-click on the name renames it; Delete removes the selected one; a plus adds a marker at the playhead. Every edit goes through the edit the Score already makes ([F06]), one undo step each, and selection is shared with the Score both ways.

**[B05] The section lists markers only, and shows for every scene's window.** Stills keep their own section and gos stay in States ([F05]). It shows with no markers too, since the plus is how the first is made from here; a cast member's window has none. It starts closed, and its closed header says the count.

**[B06] A breakdown's shot markers are not laned.** They already stand in their own band on top, each no wider than its stretch. They are listed in the Breakdown tab, not in the Markers section.

---

## Non-goals {#non-goals}

- **Always shrinking a covered tag to a dot, with no lanes.** Rejected: at the zoom a whole scene fits in, most names would vanish.
- **Truncating names to fit.** A cut name reads as a different name.
- **A separate Markers window.** The inspector's accordion is where a scene's lists live.
- **Changing what a marker is, or how a cue is written.**

---

## Exit {#exit}

**An arc.** The work in the order it leans: the lane placement in LivenAppCore with its tests (collisions, the three-lane limit, the shrunk remainder, stability under zoom); the band's height from the lanes in use and the Score's heights that depend on it; the ruler's drawing and pressing over the placement, with the shrunk marker's dot, tooltip and selected tag; the Markers section and its rows, wired to the Score's edits and selection; `docs/liven.md`, "The app", and `CLAUDE.md`'s layout notes.

# `default`: a built-in style as complete as Tooled

**Purpose:** The built-in look `liven` is a ground, a palette and a font. It has no manner, no drawing table and no cast of its own. Liven needs a default style that matches `tooled` in completeness and complexity, called `default`.

This is the third of four briefs from one sketch. It stands on `briefs/liven-style-folders-brief.md`, which makes a style a folder and settles the name. Its spike can run beside that brief's arc and beside `briefs/liven-prop-rig-brief.md`.

---

## Purpose {#purpose}

The user asked: "We need a better default/built-in style that matches `tooled` in its completeness and complexity, which we should call `default`, not `liven`."

---

## Evidence {#evidence}

**[F01] `liven` is four values.** `Style.liven` in `Sources/LivenKit/Style.swift` sets a dark dotted ground (`#1c1c1e`, dots `#3a3a3c` at 40 px), the twelve palette roles in system-like colors, a softer shadow and IBM Plex Sans Bold. It has no `[drawing]` table, no `twin` and no wobble. **(verified)**

**[F02] What makes Tooled complete.** `docs/tooled.md` gives nine rules, a palette, two grounds that are each other's `twin`, a table of line, edge and tone by size, three forms a member takes, a label rule, wobble, rules for faces, people, animals, things at work and glyphs, a list of what the manner does not do, and a cast of 21 members. **(verified)**

**[F03] Tooled was settled by drawing.** Its rules came from sheets under `spikes/drawing-manner/carved/`: eight everyday things, three portraits, a size study and a wobble study, each looked at and approved before the rules were written. **(verified)**

**[F04] The Tiles spike exists.** `spikes/drawing-manner/tiles/sheet.liven` is "Drawing manner E, Tiles": every object a few pieces on a grid of 60 px cells, each piece a square, a round, a half round, a quarter round or a corner cut, each its own flat color, with an even gap of ground between them, no line and no shadow. It draws a document, a folder, a chat, a clock, a lock, a gear, a person and a rocket in the `liven` look, and `motion.liven` beside it tries the manner moving. Their pictures are `spikes/drawing-manner/out/tiles.png` and `tiles-motion.png`. **(verified)**

---

## Decisions {#decisions}

**[B01] The style is called `default`, with a night or day twin.** `liven` stays a name that loads it (`briefs/liven-style-folders-brief.md`, [B09]).

**[B02] Its register is neutral and technical.** It is the opposite of Tooled's warm, folk hand: clean geometry, flat color, nothing struck or stitched. The user settled this: "neutral, technical look".

**[B03] It is tinged by Tiles.** The user said "something tinged by `spikes/drawing-manner/tiles/` might be nice". Tiles ([F04]) is where the spike starts: pieces on a grid, flat color, even gaps. How much of Tiles survives, whether pure Tiles or a manner that borrows its grid and gaps, is settled by eye in the spike.

**[B04] It is complete as Tooled is complete.** Rules, a palette, day and night grounds, a `[drawing]` table by size, three forms, a label rule, a value for wobble (which may be 0), a manner text for the assistant, a starter for New Prop, and a list of what it does not do ([F02]). It ships as a style folder with no code.

**[B05] It is settled by drawing, as Tooled was.** A sheet of eight things at 240 px, a size study at 96, 48 and 24 px, the two grounds, and a motion study, each approved by the user before the rules are written ([F03]). Prose cannot settle a look.

**[B06] It draws with what the engine has.** The manner is built from the engine's present vocabulary, so the style stays assets only. A rule the spike wants that the engine cannot draw is listed as a gap, as `docs/tooled.md` lists its own, and is not worked round.

**[B07] Its members are drawn to be rigged.** The spike's sheet separates each thing's moving parts as `briefs/liven-prop-rig-brief.md`, [B04], asks, so the manner is not settled on drawings that cannot move. Tiles' separate pieces with gaps between them suit this well.

---

## Calls you have not seen {#unseen-calls}

- The twin's name is `default-night` if `default` is the day look, or `default-day` if `default` stays dark as `liven` is; which ground `default` itself names is left to the spike.
- The spike's eight things are Tiles' own eight (document, folder, chat, clock, lock, gear, person, rocket), so the new sheet reads against the old one; name others if wanted.
- The manner's text is `docs/default.md`, beside `docs/tooled.md`.

---

## Open Questions {#open-questions}

- **Whether `default` still looks like `liven` to a scene that names `liven`.** The alias promises such a scene "draws as it did". If the spike changes the ground or the palette, either the alias keeps the old four values as a look of its own, or old scenes change. The spike's result settles which; the user decides if they differ.
- **Whether the manner has a line at all.** Tiles has none; the engine's `[drawing]` table is about a line and its edge. A manner with no line makes most of that table empty and leans on gaps, which no style value governs today. The spike shows whether a gap needs to be a style value.

---

## Non-goals {#non-goals}

- **A cast for `default`.** The spike draws a sheet; the cast is `briefs/liven-rigged-cast-brief.md`.
- **Changing Tooled.**
- **A style for the Shorts.** `tug` and `paper` stay as they are.

---

## Exit {#exit}

**A design spike.** A folder under `spikes/drawing-manner/` with the sheet, the size study, the two grounds and the motion study of [B05], shown to the user and changed until approved. What follows it is an arc that writes the rules as `docs/default.md` and the style's folder, the look's values and its manner text, in the layout `briefs/liven-style-folders-brief.md` gives.

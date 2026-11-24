# Engine support for the Carved manner

**Purpose:** The Carved drawings were made by faking five things the engine cannot do, and a prop file cannot be checked or drawn from the command line. This brief decides what the engine gains so that a cast member is written once, briefly, and works at any size.

---

## Purpose {#purpose}

The design spike under `spikes/drawing-manner/carved/` drew every thing with workarounds: a second copy of each outline for the light edge, two stacked strokes for a thin part, raw path data for every line and star, and a drawing made at the size it is used because a scaled prop keeps fat lines. The user's direction lists "engine support the manner needs, which the spike faked".

The user accepted that everything which changes a prop's text lands before the built-in cast is drawn, so that no member is written twice. Wobble changes no prop's text and has its own brief, `liven-wobble-brief.md`. This is the second of five briefs; the sizes it serves are in `liven-carved-sizes-brief.md`.

---

## Evidence {#evidence}

**[F01] An evenly scaled group keeps `stroke_width` in frame pixels.** `Scene.mapped` (`Sources/LivenKit/Scene.swift:1668-1700`) multiplies a child's place and size by the scale, and `Paint.stroke` (`Sources/LivenKit/Shapes/Paint.swift:95-108`) sets the width on a path already in frame pixels. `docs/liven.md:2048` says the same. An uneven or flipped scale composes a matrix and does stretch the stroke. **(verified, read from the code)**

**[F02] The light edge is a second copy of every outline.** Each spike prop repeats its outer path data in `edge` at `[3, 3.5]`, drawn before the rest. `tries/props/cat.toml` carries its three silhouettes twice. **(verified)**

**[F03] A thin part is two stacked strokes.** The flamingo's neck and legs and the 24 px lock's shackle are each one wide stroke in `line` and a narrower one in paint over it. **(verified)**

**[F04] There is no `line`, `arc`, `polygon` or `star` kind.** The compass star is path data in a template; every straight line is an `M … L …`. **(verified against `liven shapes`)**

**[F05] `liven check` and `liven still` refuse a prop file.** They always call `loadDrawing(scene:)` (`Sources/liven/main.swift:495`); a prop file fails with "`params` is not a key here". `loadDrawing(prop:)` (`Sources/LivenKit/PropDrawing.swift:27`) is reached only from the app. The API connection's edit tools check with `SceneLoad.draw` and refuse a prop file the same way. **(verified by running `liven check Examples/props/phone.toml`)**

**[F06] An `op` path is refused inside a prop or a group.** The spike wrote a shape with a hole as one `evenodd` path instead. **(verified in the spike)**

**[F07] The sizes need more than a scale.** The line is 6 px at 240, 4 at 96, 3 at 48 and 2 at 24 (`liven-carved-sizes-brief.md`, [F02]). A line that only followed scale would be 2.4 px at 96. **(verified, arithmetic on the study)**

**[F08] The posted Shorts must not move.** `./check-frames` must print `1149 frames, 0 differ`. Any change to how an existing key draws would move them. **(the project's rule)**

---

## Decisions {#decisions}

**[B01] Everything here is opt-in.** Each item is a new key, a new kind or a new table. No existing scene, prop or style draws differently, and the frame gate holds without a recorded exception.

**[B02] A style carries the manner's numbers in a `[drawing]` table.** It holds the line width, the detail width, the edge's width and offset, and (for the wobble brief) the wobble. A `stroke_width` may name `line` or `detail` in place of a number. This is what lets one drawing change its hand with the style and with its size.

**[B03] The light edge is a paint key.** A shape that says `edge = true` has its outline drawn again in the style's edge color, width and offset, behind every shape of the prop use or group it belongs to, so an edge never lies over a neighboring part. This removes the copy in [F02].

**[B04] A prop may declare that its lines follow its scale.** Declared once in the prop file, it makes stroke widths, radii, dashes and the edge scale with a use. The default stays as [F01] for every prop that does not say so.

**[B05] A prop holds its forms, and a use states its size.** One prop file carries the full form and, where drawn, the small and mark forms of `liven-carved-sizes-brief.md` [B02]. A prop states its design height; a use states the height it wants in pixels; the engine picks the form whose range holds that height and scales it. A shape of the full form may say the smallest size it is drawn at, which is how marks and stitches are shed.

**[B06] Within a form, a line scales and is held to a floor.** Per [F07], a width never falls below the floor the style gives for that size. The table in the sizes brief is what the result must match at 240, 96, 48 and 24 px.

**[B07] A thin part is one stroke with a core.** A stroked path may name a core paint and its width; the engine draws the line and the core. This replaces [F03] and gives a tube an edge like any other part.

**[B08] Four kinds are added: `line`, `arc`, `polygon` and `star`.** Each gives its outline and takes the shared paint keys, a `draw`, a `clip` and the new `edge`, as `path`, `rect` and `disc` do. Each is listed in `ShapeKinds.all`, printed by `liven shapes`, and given inspector fields. They exist so a model composes a drawing from parts it can reason about and writes less raw path data.

**[B09] `liven check` and `liven still` accept a prop file.** A prop is drawn standing alone through `loadDrawing(prop:)`, with `--style`, a size for [B05], and `--with` for its params. The API connection's edit tools check a prop file the same way. This is what the cast-making loop in `liven-cast-making-brief.md` runs on.

**[B10] An `op` path is allowed inside a prop and a group.** A shape with a hole is common in drawn things, and writing it as one `evenodd` path is a trap for a model.

**[B11] The reference documents every new key and kind.** `docs/liven.md` gains them in "A style", "Props" and "The shapes", and the "Known gaps in the engine" section of the manner is emptied of what this lands.

---

## Calls you have not seen {#unseen-calls}

- The table is named `[drawing]` and its values `line`, `detail`, `edge` and `edge_offset`; rename them in [B02].
- The edge is asked for with `edge = true` on a shape, and drawn behind the whole use or group ([B03]); the other choice is one key on the prop that edges every outer outline.
- Allowing `op` in a prop ([B10]) was not discussed; drop it if it proves costly, and the manner keeps its `evenodd` note.
- `still` taking a prop's `with` values and a size ([B09]) goes a little past "accepts a prop file".

---

## Open Questions {#open-questions}

- The spellings of the keys in [B04], [B05] and [B07] (a prop's design height, a form's range, a shape's smallest size, a use's size, the core). They should be settled against the reader and the existing keys of a prop use, where `scale` and `fit` already exist and `size` does not.
- Whether a form is a table of the prop file or a second file beside it. One file is decided in [B05]; how its forms are laid out in TOML is not.
- Why `op` is refused in a prop today ([F06]). If the reason is an outline read across a use's boundary, [B10] may need a narrower rule.

---

## Non-goals {#non-goals}

- **Wobble.** It is `liven-wobble-brief.md`, and it lands after the cast because it changes no prop's text.
- **The Carved styles, the built-in cast and built-in prop lookup.** They are `liven-carved-product-brief.md`.
- **Changing how any existing key draws.** Ruled out by [F08].
- **Scaling lines for every prop by default.** It would move the Shorts and every scene already written.

---

## Exit {#exit}

An arc. A likely order:

- The `[drawing]` table and named widths, then the edge key.
- Lines that follow scale, then forms and the floor, tested against the four sizes of the study.
- The core, the four kinds, and `op` in a prop.
- `check` and `still` on a prop file, and the API tools.
- One spike prop rewritten with the new keys and compared by eye with its faked original, on both grounds, as the proof.
- `./check-frames` at the end, with `swift test`.

<!-- brief-skeleton v1 -->

# Liven paths: a vector shape, a stroke that draws itself on, and outlines

**Purpose:** Neither the model nor the user can draw an arbitrary vector shape in a scene. An arrow, a squiggle, a checkmark that draws itself on, or a custom icon has to be faked from an SF Symbol, a PNG or stacked rects.

---

## Purpose {#purpose}

The user, 2026-11-22:

> What vector/bezier drawing tools do we have available for the model to use? What *should* we have?

The answer was **none**. The user asked for the proposal to be written as a brief.

The goal is to give the scene language a vector vocabulary, so the model and the user can draw a mark that the list of kinds lacks. It should also make that mark animate as a line does: drawn on, drawn off, and outlined.

---

## Evidence {#evidence}

**[F01] No shape kind takes a path.**
- `ShapeKinds.all` (`Sources/LivenKit/Shapes/Shape.swift`) lists `pill`, `page`, `mark`, `wave`, `crop`, `window`, `laptop`, `rect`, `disc`, `symbol`, `text` and `picture`.
- Each fixed mark builds its own Core Graphics path in Swift, and no scene key reaches that path.
- `docs/liven.md`, "The shapes", says a missing mark is a new Swift type, "Before that, try `symbol` or `picture`."

**(verified)**

**[F02] Nothing a scene draws has a stroke.**
- `Block` (`Sources/LivenKit/Shapes/Basic.swift`) fills `rect` and `disc` with one colour.
- The strokes in the engine are all internal:
  - the ground's grid (`drawGround`, `Canvas.swift`);
  - a tuck cell's light (`Scene.swift`);
  - `crop`'s edge;
  - `pill`'s glyphs;
  - `mark`'s rings.
- No scene key sets a stroke, its width or a dash.

**(verified)**

**[F03] The only curve a scene can describe is in motion.**
- `move`'s `arc` lifts a throw by a number of pixels at its middle. That is a parabola, not a path a scene writes.
- `morph` turns a `page` into a row, and nothing else.

**(verified, `Scene.swift` `move` reader and `docs/liven.md`)**

**[F04] The model's tools only reach the scene file.**
- Claude Code edits the scene file and runs the allowlisted verbs `liven check`, `still` (including `--strip`), `shapes`, `curves`, `moves` and `style` (`ClaudeCode.swift`).
- The API connection has `replace_in_scene`, `write_scene` and `draw_frame` (`AnthropicAPI.swift`).

A vector vocabulary is therefore a scene-language addition, and the model learns it from `liven shapes` and `docs/liven.md` as it learns everything else. **(verified)**

**[F05] The app reads the kind list.**
- The toolbar's Shape pull-down is built from `ShapeKinds.all`, minus the kinds with their own buttons (`Inserting.shapeKinds`).
- Insert's starting keys are a table per kind (`Inserting.swift`).
- The inspector's fields per kind live in `ShapeFields.swift`, which is checked against `ShapeKinds.all`.

So a new kind needs Insert defaults and inspector fields, or that check fails. **(verified)**

**[F06] The posted Shorts' frames must not move.** `./check-frames` must print `1149 frames, 0 differ` (`CLAUDE.md`). No posted Short uses a key this brief adds, so additive keys leave the gate green. **(inference, confirmed by running the gate)**

**[F07] Models write SVG path data fluently.** It is the most common textual vector notation in their training. This is an inference from experience rather than a measurement here. A model writing `d` strings for a few icons and checking them with `still` would confirm it.

---

## Decisions {#decisions}

**[B01] A new shape kind, `path`, whose geometry is SVG path data in `d`.**
- All of SVG's path commands are read, absolute and relative: `M L H V C S Q T A Z`.
- The reader is a small Swift parser onto `CGMutablePath`, inside `LivenKit`, with nothing fetched.
- The argument is [F07]: the model starts at full strength in a notation it already knows, rather than learning one invented for Liven.
- Several subpaths in one `d` are allowed, so a mark with holes is one shape.

**[B02] A path's coordinates sit in its own `box`, mapped onto the shape's `size`.**
- `box = [w, h]` is the space `d` is written in, like an SVG `viewBox` with its origin at the top left. The box is scaled to fill `size`.
- With no `box`, the space is `size` itself, in pixels.
- This keeps a path an ordinary shape: `at`, `corner`, `size`, `tilt`, templates, groups, anchors, props and every act (`fly`, `appear`, `move`, `accent`, `tuck`, `exit`) work on it unchanged.
- An icon written once in a 24-unit box can be drawn at any size.

**[B03] Paint keys are shared by `path`, `rect` and `disc`.**

| Key | Meaning | Default |
|---|---|---|
| `color` | the fill, a colour role, as today | — |
| `fill` | `false` draws the outline alone | — |
| `stroke` | the outline's colour role; none means no outline | none |
| `stroke_width` | the outline's width, in the shape's pixels | — |
| `cap` | `butt`, `round` or `square` | `round` |
| `join` | `miter`, `round` or `bevel` | `round` |
| `dash` | a list of lengths | none |
| `rule` | `nonzero` or `evenodd`, on `path` only | — |

- `stroke_width` is chosen over `width` because `width` reads as the box's width, and the command already has `--width`.
- A `path` with neither `color` nor `stroke` draws a stroke in the style's `ink`, since an open path is usually a line.
- On `rect` and `disc`, every new key defaults to today's drawing, so [F06] holds.
- Colours stay roles, as everywhere in a scene.

**[B04] A new act, `draw`, trims a stroke along its length.**
- Keys: `at`, `stagger`, `dur`, `from` and `to` (fractions of the path's length, 0 to 1), and `ease`, which takes every `Curve`.
- Over its time it reveals the stroke from `from` to `to`; with `to` below `from` it erases.
- Before the act, a stroke whose first `draw` reveals from 0 is not drawn. After it, the stroke holds at `to`.
- One table or a list, as `move` and `accent` take, so a line can draw on and later off.
- It acts on a shape's stroke, so a `rect`'s or `disc`'s outline can draw on too. The fill is left alone, and `appear` or `fade` handle it.
- Its bars show on the timeline as any act's do.
- This is the one motion vectors add that nothing in the engine can say ([F03]), and it reuses the curves `liven-motion` landed.

**[B05] Built-in moves for the stroke.**
- `draw-on` (an enter) and `draw-off` (a leave) join the seventeen in `BuiltInMoves.swift`, each expanding into a `draw`.
- `liven moves` lists them, the `!` completion offers them, and their previews are drawn on a path.

**[B06] The model learns it as it learns the rest.**
- `liven shapes` prints the new kind and its keys from `ShapeKinds.all`.
- `docs/liven.md` gains the `path` row, the paint keys, the `draw` act in "The acts, in order", and a short section on writing a path. That section covers the box, which way y runs, and why an icon is best written in a small box.
- The system prompts in `ClaudeCode` and `AnthropicAPI` need no new tool ([F04]).

**[B07] `liven check` names a malformed `d` by where it breaks.** An error gives the shape's address, the character offset in `d` and what was expected there (for example "a number after `C` at offset 14"). This lets the model fix a path from the message rather than from a picture of nothing.

**[B08] `liven still --guides` draws a path's anchors and handles over the frame.**
- Each anchor is a dot, and each control point is a smaller dot joined to its anchor by a hairline. Guides are drawn in a fixed contrasting colour, not a style role, since they are not part of the scene.
- `--guides` works with `--at`, `--still` and `--strip`, and joins the allowlist under `still *`, which already allows any arguments.
- `draw_frame` gains a `guides` boolean.
- A model writing beziers blind gets them wrong; one look at the handles shows what the numbers did.

**[B09] The app supports `path` as a kind.**
- Insert starts a path as a simple curve in a 100-unit box, stroked in `ink`.
- The inspector shows `d` as a text field, plus `box` and the paint keys of [B03].
- The `rect` and `disc` panes gain the stroke keys.
- The Acts pane lists `draw` with the other acts, and Add Act offers it.
- Editing a path's points on the canvas is not part of this ([N03]).

---

## Open Questions {#open-questions}

- **Should a scene's path be named and reused, as a prop is?** A prop already carries shapes, so a path in a prop may be enough. Settle it by writing an icon prop with a `path` in it during the work. If that reads well, nothing more is needed.

---

## Non-goals {#non-goals}

- **[N01] Path morphing.** This would interpolate one `d` into another with the same command sequence, generalising `move`'s `morph`. It is valuable, but its rules (matching commands and counts, and what `check` says when they differ) are a design of their own. It is the natural next arc once `path` exists.
- **[N02] Motion along a path** (`move` with `along` and `orient`). It replaces `arc`'s one parabola with any curve. It is deferred for the same reason as [N01]: it builds on `path` and wants its own decisions about timing along the length.
- **[N03] On-canvas point editing.** Dragging anchors and handles in the app is a large interaction design. The text field and `--guides` cover authoring for now.
- **[N04] SVG import.** Reading a simple `.svg` file into `path` shapes would let a user's own icon come in as vectors. It needs an SVG subset reader beyond path data (groups, transforms, fills, strokes), and is later work.
- **[N05] Gradients.** The style is flat colour roles, and the Shorts' look is flat. A gradient fill is rejected until a scene needs one.
- **[N06] Boolean operations and general masking.** These are high cost for few scenes. Several subpaths with `rule = "evenodd"` cover holes.

---

## Exit {#exit}

**An arc.** The work lands in this order:

1. **The engine first:**
   - the SVG path-data reader and the `path` kind with `box` ([B01], [B02]);
   - the paint keys on `path`, `rect` and `disc` ([B03]);
   - `check`'s error offsets ([B07]).

   These need tests over the parser (every command, relative forms, arcs and bad input), and `./check-frames` green.
2. **The `draw` act** ([B04]): its reader, its pose, and its schedule entry on the timeline. Then the two built-in moves ([B05]).
3. **`--guides`** ([B08]), on `still` and `draw_frame`.
4. **The app** ([B09]): Insert, the inspector fields that `ShapeFields`' check demands ([F05]), and the Acts pane.
5. **The documentation and the model's reference** ([B06]): `docs/liven.md`, and the prompt text where it names the kinds.

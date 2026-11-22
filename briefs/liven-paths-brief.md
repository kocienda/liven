<!-- brief-skeleton v1 -->

# Liven paths: vector drawing, complete

**Purpose:** Neither the model nor the user can draw an arbitrary vector shape in a scene. An arrow, a squiggle, a checkmark that draws itself on, a custom icon, a shape that becomes another, a thing that follows a curve, a gradient, a mask: none of these can be written. This brief decides the whole vector vocabulary, not a first slice of it.

---

## Purpose {#purpose}

The user, 2026-11-22:

> What vector/bezier drawing tools do we have available for the model to use? What *should* we have?

The answer was **none**. A first brief decided a `path` shape, a `draw` act and outlines, and left out morphing, motion along a path, on-canvas point editing, SVG import, gradients and boolean operations. The user rejected that scope:

> We need *all* these features. Go back. Brief it again.

So the work is the complete set: drawing a path, painting it, animating it, combining it, editing it by hand, and bringing one in from outside.

---

## Evidence {#evidence}

**[F01] No shape kind takes a path.**
- `ShapeKinds.all` (`Sources/LivenKit/Shapes/Shape.swift`) lists `pill`, `page`, `mark`, `wave`, `crop`, `window`, `laptop`, `rect`, `disc`, `symbol`, `text` and `picture`.
- Each fixed mark builds its own Core Graphics path in Swift, and no scene key reaches that path.
- `docs/liven.md`, "The shapes", says a missing mark is a new Swift type, "Before that, try `symbol` or `picture`."

**(verified)**

**[F02] Nothing a scene draws has a stroke.**
- `Block` (`Sources/LivenKit/Shapes/Basic.swift`) fills `rect` and `disc` with one colour.
- The strokes in the engine are all internal: the ground's grid, a tuck cell's light, `crop`'s edge, `pill`'s glyphs and `mark`'s rings.
- No scene key sets a stroke, its width or a dash.

**(verified)**

**[F03] The only curve a scene can describe is in motion.**
- `move`'s `arc` lifts a throw by a number of pixels at its middle. That is a parabola, not a path a scene writes.
- `morph` is a boolean on `move` that turns a `page` into a row, and nothing else (`Scene.swift`, `Page.swift`).

**(verified)**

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

**[F08] A gradient already exists in the engine, on the ground only.** A style's ground takes `to`, and `drawGround` (`Canvas.swift`) draws a two-colour vertical `CGGradient` from the ground's colour to it. No shape can use one. **(verified)**

**[F09] A colour is a palette role or a hex literal.** `Style.hex` (`Style.swift`) returns a value that starts with `#` as written, and otherwise looks the role up in the palette. So a scene can already hold a colour no style names, which an imported drawing needs. **(verified)**

**[F10] Core Graphics combines paths on the package's deployment target.** `Package.swift` sets `.macOS(.v13)`, and `CGPath` has `union`, `intersection`, `subtracting` and `symmetricDifference` from macOS 13. Boolean operations need no geometry code of Liven's own. **(the target is verified; the API's availability is from Apple's documentation, to be confirmed by compiling)**

**[F11] Foundation reads XML.** `XMLParser` is in Foundation, so an SVG reader fetches nothing, which the "nothing fetched to build" rule requires. **(from Apple's documentation)**

**[F12] The canvas reports presses as scene points with a click count.** `CanvasView.mouseDown` calls `onDown` with the scene point, `clickCount` and the Shift state, and the logic of what a gesture writes lives in `LivenAppCore` (`Placing`, `Selection`, `Snapping`), tested without a window. Point editing can follow the same split. **(verified for `mouseDown`; the rest from `CLAUDE.md`'s layout)**

---

## Decisions {#decisions}

### Drawing a path

**[B01] A new shape kind, `path`, whose geometry is SVG path data in `d`.**
- All of SVG's path commands are read, absolute and relative: `M L H V C S Q T A Z`.
- The reader is a small Swift parser onto `CGMutablePath`, inside `LivenKit`, with nothing fetched.
- The argument is [F07]: the model starts at full strength in a notation it already knows.
- Several subpaths in one `d` are allowed, so a mark with holes is one shape.

**[B02] A path's coordinates sit in its own `box`, mapped onto the shape's `size`.**
- `box = [w, h]` is the space `d` is written in, like an SVG `viewBox` with its origin at the top left. The box is scaled to fill `size`.
- With no `box`, the space is `size` itself, in pixels.
- This keeps a path an ordinary shape: `at`, `corner`, `size`, `tilt`, templates, groups, anchors, props and every act work on it unchanged.
- An icon written once in a 24-unit box can be drawn at any size.

### Painting

**[B03] Paint keys are shared by `path`, `rect` and `disc`.**

| Key | Meaning | Default |
|---|---|---|
| `color` | the fill: a paint, as [B04] defines | as today |
| `fill` | `false` draws the outline alone | `true` |
| `stroke` | the outline's paint; none means no outline | none |
| `stroke_width` | the outline's width, in the shape's pixels | 6 |
| `cap` | `butt`, `round` or `square` | `round` |
| `join` | `miter`, `round` or `bevel` | `round` |
| `dash` | a list of lengths | none |
| `rule` | `nonzero` or `evenodd`, on `path` only | `nonzero` |

- `stroke_width` is chosen over `width` because `width` reads as the box's width, and the command already has `--width`.
- A `path` with neither `color` nor `stroke` draws a stroke in the style's `ink`, since an open path is usually a line.
- On `rect` and `disc`, every new key defaults to today's drawing, so [F06] holds.

**[B04] A paint is a colour or a gradient.**
- Wherever [B03] takes a colour (`color`, `stroke`), it takes one of three things:
  - a colour role or hex literal, as today ([F09]);
  - the name of a gradient the style defines;
  - an inline gradient table.
- A gradient table:
  - `from` and `to`, each a colour, or `stops = [[0, "blue"], [0.5, "white"], [1, "violet"]]` for more than two;
  - `angle` in degrees for a linear gradient (0 runs left to right, 90 top to bottom);
  - `radial = true` for one from the centre out.
- A gradient spans the shape's box, so it travels, scales and tilts with the shape.
- A style gains `[gradient.<name>]` tables, and a scene's `[style]` overrides may add or replace them. This keeps "what it looks like" in the style, as colours are.
- The precedent is the ground's `to` ([F08]); the ground keeps its keys unchanged.
- Gradients are for `path`, `rect` and `disc`. The fixed marks keep their flat colours.

### Animating

**[B05] A new act, `draw`, trims a stroke along its length.**
- Keys: `at`, `stagger`, `dur`, `from` and `to` (fractions of the path's length, 0 to 1), and `ease`, which takes every `Curve`.
- Over its time it reveals the stroke from `from` to `to`; with `to` below `from` it erases.
- Before the act, a stroke whose first `draw` reveals from 0 is not drawn. After it, the stroke holds at `to`.
- One table or a list, as `move` and `accent` take, so a line can draw on and later off.
- It acts on a shape's stroke, so a `rect`'s or `disc`'s outline can draw on too. The fill is left alone.
- Its bars show on the timeline as any act's do.

**[B06] Built-in moves for the stroke.** `draw-on` (an enter) and `draw-off` (a leave) join the seventeen in `BuiltInMoves.swift`, each expanding into a `draw`. `liven moves` lists them and the `!` completion offers them, with previews drawn on a path.

**[B07] A `move` on a path may give `d`, and the path becomes it.**
- `move = { at = 1, dur = 0.6, d = "…" }` interpolates the outline from the path's current `d` to the new one over the move, under the move's `ease`. The new outline holds afterwards, so moves chain.
- Both paths are first made absolute cubics, so `L`, `Q`, `A` and the rest all interpolate. Then points are paired in order.
- The two must have the same number of subpaths, each open or closed alike. `liven check` fails otherwise and gives both counts.
- Where a subpath's segment counts differ, the one with fewer has its longest segments split until they match. So any two outlines with matching subpaths morph, and one written with matching segments morphs exactly as written. The reference says so, and says to start both at the same corner.
- `d` in a `move` is written in the shape's `box`, as the shape's own `d` is.
- The existing boolean `morph` on a `page` is untouched.

**[B08] A `move` may travel `along` a path.**
- `along` is path data, or the name of a `path` shape.
  - Path data is translated so its first point is where the shape stands when the move starts. It is written in the frame's pixels, or the group's for a shape in one.
  - A named shape's outline is followed where it is drawn, so a visible track and its traveller agree. `check` notes a traveller that does not stand at the track's start.
- The shape's centre travels by distance along the path under the move's `ease`, so speed is even where the curve is tight.
- `orient = true` adds the path's direction to the shape's tilt, so an arrow or a car turns with the road.
- `along` replaces `to` and `arc` on that move; giving both is an error. `scale`, `size`, `tilt`, `fade` and `gone` work with it.
- A group's `move` takes `along` too.

### Combining

**[B09] A shape or a group may be clipped to another shape's outline.**
- `clip = "<name>"` names a `path`, `rect` or `disc`. The clipped thing is drawn only inside that outline, as the outline stands in that frame.
- The outline's own acts therefore animate the mask: a wipe is a `rect` that moves, an iris is a `disc` that grows.
- A clipping shape is drawn as any shape is. With `hide = true` it draws nothing and still clips, which is the usual mask.
- A group's `clip` clips every shape in it, however deep.

**[B10] A `path` may be built from other shapes by a boolean operation.**
- In place of `d`, a path gives `op` and `of`: `op = "subtract"`, `of = ["ring", "bite"]`.
- `op` is `union`, `subtract`, `intersect` or `exclude`. `of` names two or more `path`, `rect` or `disc` shapes, combined in order.
- The operands are taken as they stand in each frame, so moving an operand animates the result. Operands are usually hidden.
- The result is painted with this shape's paint keys and can take `draw` and `clip`. It takes no `at`, `size` or travelling act of its own, because its place is its operands'. It takes `appear` and `exit` for their fade, and `blink`.
- Core Graphics does the geometry ([F10]).

### Editing by hand

**[B11] The app edits a path's points on the canvas.**
- A double-click on a selected path, or Return, enters point editing. Escape leaves it.
- In point editing:
  - anchors and handles are drawn as `--guides` draws them ([B14]), by the same engine geometry;
  - dragging an anchor moves it with its handles, and dragging a handle moves that handle;
  - a smooth point keeps its two handles in line, and Option-dragging a handle breaks them;
  - Option-click on a segment adds a point there without changing the outline;
  - Delete removes the selected points;
  - a double-click on an anchor switches it between corner and smooth;
  - Shift-click and a drag across empty canvas select several points, and the arrows nudge them;
  - points snap as shapes do (`Snapping`).
- Each gesture is one edit through `SceneFile` and one undo step, as every canvas gesture is.
- An edit rewrites the whole of `d` as absolute `M`, `L`, `C` and `Z` with numbers rounded to two places. The first edit of a hand-written `d` therefore changes how it is spelled, not what it draws.
- A path whose `d` is a prop's `$` param, comes from a template, or is a boolean result ([B10]) is not edited on the canvas; the app says why.
- The logic of what each gesture writes is in `LivenAppCore`, tested without a window, on the pattern of `Placing` ([F12]).

**[B12] The app has a pen.**
- Insert ▸ Path starts drawing on the canvas. A click places a corner; a press and drag places a smooth point and pulls its handles.
- A click on the first point closes the path. Return or Escape ends it open. A double-click places the last point and ends it.
- The finished path is written as one `[[shape]]` with its `box` its bounds, stroked in `ink`, and is selected in point editing.
- The toolbar gives Path its own button, as the kinds in `Inserting.ownButtons` have.

**[B13] The inspector shows a path's keys.**
- A `path` pane with `d` as a text field, `box`, `rule`, and `op` and `of` for a boolean.
- A paint section on `path`, `rect` and `disc` with the keys of [B03], where a paint control chooses a colour, a style's gradient or an inline gradient with its stops and angle.
- Clip in the Arrange pane, as a pop-up of the scene's named outlines.
- The Acts pane lists `draw`, and a `move`'s `d`, `along` and `orient` with its other keys. Add Act offers `draw`.

### Seeing and checking

**[B14] `liven still --guides` draws a path's anchors and handles over the frame.**
- Each anchor is a dot, and each control point is a smaller dot joined to its anchor by a hairline. A move's `along` path is drawn as a hairline too.
- Guides are drawn in a fixed contrasting colour, not a style role, since they are not part of the scene.
- `--guides` works with `--at`, `--still` and `--strip`, and is already allowed under `still *`. `draw_frame` gains a `guides` boolean.
- A model writing beziers blind gets them wrong; one look at the handles shows what the numbers did.

**[B15] `liven check` names a malformed `d` by where it breaks.** An error gives the shape's address, the character offset in `d` and what was expected there (for example "a number after `C` at offset 14"). The same holds for a move's `d` and `along`. It also reports a morph's mismatched subpaths ([B07]), a `clip` or `of` that names nothing or names a kind with no outline, and a boolean that names itself.

### Bringing one in

**[B16] An SVG file is imported once, into editable paths.**
- `liven import <file.svg> --out <file>` writes a prop file of `path` shapes. In the app, File ▸ Import SVG… and a dropped `.svg` do the same, into the scene as a group or into the library as a prop.
- It is a conversion, not a new `picture` format. A drawing that came in is then ordinary scene text: it can be edited point by point, restyled, drawn on and morphed. A live SVG kind would be a second renderer beside the engine's.
- The reader uses Foundation's `XMLParser` ([F11]) and takes:
  - elements `svg` (its `viewBox` becomes the `box`), `g`, `path`, `rect`, `circle`, `ellipse`, `line`, `polyline`, `polygon`, `use`, `defs`, `linearGradient`, `radialGradient` and `clipPath`;
  - the `transform` attribute, flattened into each path's coordinates;
  - `fill`, `stroke`, `stroke-width`, `stroke-linecap`, `stroke-linejoin`, `stroke-dasharray`, `fill-rule` and `opacity`, as attributes or in an inline `style`.
- Colours come in as hex literals ([F09]), gradients as inline gradients ([B04]), and a `clipPath` as a `clip` ([B09]).
- What it cannot carry (text, filters, masks, images, stylesheets, animation) is listed by element and count when the import ends. Nothing is dropped silently.

### Teaching the model

**[B17] The model learns it as it learns the rest.**
- `liven shapes` prints the new kind and its keys from `ShapeKinds.all`.
- `docs/liven.md` gains: the `path` row; the paint keys and gradients; `draw` in "The acts, in order"; `d`, `along` and `orient` on `move`; `clip`; booleans; and a section on writing a path, which covers the box, which way y runs, why an icon is best written in a small box, and how to write two outlines that morph well.
- The system prompts in `ClaudeCode` and `AnthropicAPI` tell the model to look at a path it wrote with `--guides`. No new tool is needed ([F04]); `liven import` is not on the allowlist, since it writes a file.

---

## Open Questions {#open-questions}

- **Does a gradient animate?** A move between two paints (a colour to a colour, or a gradient's stops shifting) is a different feature from a gradient fill. Nothing here decides it, and no act today changes a shape's colour at all. It is the user's call whether colour change belongs in this work or its own.

---

## Non-goals {#non-goals}

- **A live SVG shape kind.** Rejected in [B16]: import converts once, so the engine keeps one renderer.
- **Gradients on the fixed marks** (`pill`, `page`, `window` and the rest). Their look is the Shorts' flat look, and their internals are hand-drawn in several tones.
- **Text on a path, and text converted to outlines.** Neither was asked for, and both are type features rather than vector ones.
- **Changing what an existing scene draws.** Every key is additive and defaults to today's drawing ([F06]).

---

## Exit {#exit}

**An arc.** The work is large and has an order, because most of it stands on the path reader and the paint keys:

1. **The engine's base:** the path-data reader, the `path` kind and `box` ([B01], [B02]); the paint keys ([B03]); `check`'s offsets ([B15]). Tests over the parser cover every command, the relative forms, arcs and bad input. `./check-frames` stays green from here to the end.
2. **Gradients** ([B04]): the paint value, the style's `[gradient.<name>]` tables, and `liven style` printing them.
3. **The stroke's motion:** `draw` and its two moves ([B05], [B06]).
4. **The outline's motion:** morph ([B07]) and `along` with `orient` ([B08]), both on `move`, with the schedule and timeline unchanged in shape.
5. **Combining:** `clip` ([B09]), then booleans ([B10]), which need each operand's outline per frame.
6. **`--guides`** ([B14]), whose geometry point editing reuses.
7. **The app's fields:** Insert defaults, the inspector's path, paint and clip controls, and the Acts pane ([B13]), which `ShapeFields`' check demands ([F05]).
8. **The app's canvas:** point editing ([B11]), then the pen ([B12]).
9. **Import** ([B16]): the reader in the engine, the command's verb, and the app's menu item and drop.
10. **The reference and the prompts** ([B17]), kept current as each piece lands rather than written at the end.

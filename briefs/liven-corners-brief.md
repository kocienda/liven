# Liven corners: a radius on a polygon, a star and a path

**Purpose:** A drawn object is built from named kinds, and three of them, `polygon`, `star` and `path`, cannot have a rounded corner. A model that wants a soft triangle or a rounded badge has to write the curves as path data by hand, which is where it draws worst.

---

## Purpose {#purpose}

The outline of work this arc closes asked for "shape kinds the model can compose": `line`, `arc`, `polygon` and `star`, "with rounded corners". The four kinds landed. The rounded corners did not. This is the first of six arcs sketched on 2026-11-24, in the order corners, Bingo words, `frame` keys, outlines, physics handing back, and a state edited on the canvas; it is the smallest and it finishes the kinds.

---

## Evidence {#evidence}

**[F01] The four kinds are in.** `line`, `arc`, `polygon` and `star` are in `Sources/LivenKit/Shapes/Figures.swift`, each an outline painted as a `path` is. **(verified, by reading the file)**

**[F02] A polygon's and a star's outline is straight lines and nothing else.** `PolygonShape.outline` and `StarShape.outline` each call `addLines(between:)` over points on the ellipse and close the subpath. Neither reads a radius. **(verified, `Figures.swift` lines 109 to 150)**

**[F03] Only `rect` and one other kind in `Shapes/Basic.swift` round their corners.** Both read `radius` (defaults 30 and 24) and build the outline with `CGPath(roundedRect:)`, the radius held to half the box. **(verified, `Basic.swift` lines 13, 46, 75, 87)**

**[F04] A stroke already looks round; a fill does not.** The paint keys default `join` to `round` (`Paint.swift` line 65), so a stroked polygon's corners are round on the outside of the line. Its fill, its `clip`, and anything that rides or traces its outline still see sharp corners. **(verified for the default; the visual consequence is inference from it)**

**[F05] `corner` is taken.** `Scene.shapeKeys` holds `corner`, which is a shape's top-left at rest, written in the place of `at` (`Scene.swift` line 279; `docs/liven.md` line 358). The sketch named the path's new key `corner`; it cannot be that. **(verified)**

**[F06] A scaled prop's rect keeps its shape.** `Paint.swift` line 8 describes an outline "with its corners' radii multiplied by `geometry`". A new radius must scale the same way. **(verified that the rule exists; how each kind takes `geometry` was not read)**

---

## Decisions {#decisions}

**[B01] The key is `radius`, in px, on `polygon`, `star` and `path`, and it defaults to 0.** `rect` already says `radius` for the same thing [F03], so one word means one thing across the kinds, and `corner` is not free [F05]. A default of 0 means no existing scene changes a frame.

**[B02] The rounding is done to the outline, not to the paint.** Each corner where two straight segments meet is replaced by an arc tangent to both. The rounded outline is the shape's outline for everything that reads one: fill, stroke, `clip`, `trace`, `op`, a move's `along`, `draw`, the light `edge`, and the wobble. Rounding only the paint would leave a clip or a ride on the sharp outline [F04].

**[B03] A radius is held to what the corner has room for.** At each corner it is the lesser of the written radius and half the shorter of the two segments that meet there, so two neighboring corners never overlap. This is `rect`'s rule [F03] said for any corner. A star's inner corners are rounded by the same rule as its points.

**[B04] On a `path`, only a corner between two straight segments is rounded.** A join where either side is a curve is left as written: the author drew that join. A path built by `op` takes `radius` and rounds the straight corners of the combined outline.

**[B05] A path with a `radius` still morphs.** A move's `d` is paired and blended on the path data as written, and the rounding is applied to the blended outline in each frame. Rounding first would change the segment counts the morph pairs.

**[B06] The radius scales with a prop's use as a rect's does** [F06], and it is a kind's own key, so a move and a state cannot change it. A radius that changes over time is the `frame` keys arc's.

**[B07] The product follows in the same arc.** `liven shapes` lists the key; the inspector's Shape pane gets a Radius field on the three kinds; `docs/liven.md` documents it, so the assistant's instructions carry it; and one built-in cast member or example uses it, so the model has something to imitate.

**[B08] The posted Shorts' frames do not move.** `./check-frames` must print `1149 frames, 0 differ`.

---

## Calls you have not seen {#unseen-calls}

- The key is `radius` on all three kinds, where the sketch said `corner` on a path; `corner` already means a shape's top-left. To change it, name another word in [B01].
- A corner's radius is held to half the shorter segment beside it [B03]; to let one corner take the whole segment, change the rule there.
- A path's joins with a curve are never rounded [B04]; to round them too, say so, and the arc must define the arc that is tangent to a curve.
- `arc` with `close = "pie"` and `line` take no `radius`; to round a pie's corners, add `arc` to [B01].

---

## Non-goals {#non-goals}

- **A radius per corner.** One number rounds every corner. A shape that needs one sharp corner is a `path`.
- **Continuous-curvature corners (squircles).** Circular arcs, as `rect` draws.
- **Changing `rect`.** Its `radius` and defaults stay as they are.

---

## Exit {#exit}

An arc. First the one function that rounds a subpath's straight corners, tested alone on a triangle, a star and a mixed path; then `radius` read by the three kinds and applied in their outlines, with the morph case of [B05]; then `liven shapes`, the inspector field and the reference; then `./check-frames`.

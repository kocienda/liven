<!-- tug-brief: f7873129 -->
# The painter in depth

**Purpose:** The painter sets every point down by a flat affine at one depth, so nothing can stand behind anything else except by the order it is listed in, and nothing can narrow toward a vanishing point. This piece gives the painter a camera, a matrix for each thing and a depth buffer, and changes no existing picture.

It is the second piece of `briefs/liven-engine-in-depth-brief.md`, cited here as the direction, and follows `briefs/liven-engine-module-brief.md`.

---

## Purpose {#purpose}

The user's trouble is a flat thing on a set: "as soon as we want to place these flat objects on a set, we run into trouble with individuals moving toward or away from [the camera], or even just moving the camera toward and away from a flat scene." Before a movie can say any of that, the painter has to be able to paint it. `notes/liven-method.md`, "The box set", asked whether the engine narrows the drawing on a canted plane itself; this piece answers yes, on the GPU.

---

## Evidence {#evidence}

**[F01] Where the painter is flat.** — The direction's [F01] and [F02]: a vertex of two numbers, an affine of three columns, z written as 0, a stencil with no depth, and a plan item that carries `CGAffineTransform`s. **(verified by reading)**

**[F02] What the painter keeps between pictures.** — `PaintStore` keeps the triangles and clips of everything that has stopped, and a `moved` map sets a kept thing down moved "by patching its rows alone" (`CLAUDE.md`, the painter's paragraph). So a kept thing can already be set down elsewhere without being cut again, by an affine. **(read from `CLAUDE.md` and `FramePlan.Item.moved`; `PaintStore.swift` was not read line by line)**

**[F03] Clips, layers and shadows are worked in the picture's pixels.** — In `Shaders.swift` a row carries `clipAt` and a clip rect in texels of a clip texture, a layer is flattened to a page and set down as a quad, and `FramePlan.Item.shadow` is "in the picture's pixels". **(verified by reading)**

**[F04] A stroke is cut into triangles with its width in it.** — `Tessellator` builds a stroke "with its joins, caps and dashes" (`CLAUDE.md`), so under a perspective matrix a stroke's width would narrow with its plane. **(read from `CLAUDE.md`; inferred for perspective, which nothing paints today)**

---

## Decisions {#decisions}

**[B01] Every item carries a transform in depth, and the picture carries a camera.** An item's affine becomes the engine's 4 by 4 transform, with today's affine as the case where nothing leaves its plane; the picture's uniform gains the camera's view and projection; the vertex shader does the projection. A flat movie's camera is orthographic and its pictures are what they are today, by the direction's [B04].

**[B02] A camera move cuts nothing.** Geometry is cut once in its thing's own space and kept; a new camera or a moved thing changes matrices alone. The `moved` map becomes the same mechanism with a transform in depth.

**[B03] Order is by depth between planes and as written within one.** Things that share a plane are painted in the order they are listed, as today, so the stacks `z` sorts keep their meaning. Planes and solids are painted from the far to the near, and a depth buffer settles what the order cannot: two solids that pass through one another, and a solid that crosses a plane. Opaque marks write depth; a mark with opacity under 1 and a flattened layer read it and do not write it.

**[B04] A line's width is set on screen.** A stroke is widened in the shader after projection, from its middle line, so a style's `[drawing]` widths by drawn height hold under any camera and a camera move cuts no stroke again. A line that should narrow with its plane, as a ruled ceiling does, says so and is cut in its plane as today.

**[B05] Clips, layers and shadows stay in the picture's pixels.** They are worked after projection, as they are now ([F03]), so they hold under a camera with no change to how they are counted.

**[B06] This piece adds nothing a movie can write.** It is reached through the engine's own API and tested there. The camera a movie states is the next piece.

**[B07] The checks.** `./check-looks` ends with 0 differing. `liven timing` on the GPU painter's target movie reads within its record's range, cold and warm (`spikes/gpu-painter/README.md`). New painter tests hold, by fixed pixels: a plane canted toward a vanishing point with a grid ruled on it; a thing nearer and a thing farther under a perspective lens; two solids that cross; a stroke that keeps its width as its plane cants; a camera move over kept things that cuts no new triangle, read from `PaintTiming`.

---

## Open Questions {#open-questions}

- **How finely a curve is cut when the camera closes on it.** A fill is flattened once at some tolerance. Proposed: kept by steps of drawn scale, and cut again only when a thing crosses a step. The first reading of a close camera on a kept curve settles the steps.
- **Whether the depth buffer shares the stencil's texture.** A combined depth and stencil format is the plain course; whether the multisample resolve and the `IOSurface` path the Stage shows take it without a second pass is read from the painter when the arc opens.
- **Gradients and images under perspective.** A gradient's ends and an image's box are given in the shape's space ([F03]'s row), which should carry through a perspective matrix as they are; nothing here tested it.

---

## Non-goals {#non-goals}

- **A camera in a movie file.** `briefs/liven-camera-and-sets-brief.md`.
- **Tone from a light worked in the shader.** `briefs/liven-mesh-kind-brief.md`; a flat thing's tones stay the colors it is given.
- **A second painter or a fallback.** The direction's [B07].

---

## Exit {#exit}

**An arc.** Its first steps, in order: the transform in a plan item and in the painter's rows, with every look unchanged; the camera's uniform and the projection in the vertex shader; the depth attachment and the order of [B03]; strokes widened on screen; the kept store and `moved` on transforms; the tests of [B07] and the timing, written into `spikes/engine-in-depth/README.md`.

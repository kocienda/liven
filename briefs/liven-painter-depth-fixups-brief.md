<!-- tug-brief: 98c15cba -->
# The painter in depth: fixups before a camera and sets

**Purpose:** The painter in depth is sound for direct, opaque marks and unproven or wrong for everything else a real movie draws under a camera: kept clips, fades, layers, shadows. No movie can reach it yet; `briefs/liven-camera-and-sets-brief.md` will. This piece closes the holes first.

It follows `briefs/liven-painter-in-depth-brief.md` and runs before `briefs/liven-camera-and-sets-brief.md`, on the direction of `briefs/liven-engine-in-depth-brief.md`.

---

## Purpose {#purpose}

The user, 2026-12-06, after the first four arcs of the cycle "Engine in depth" had landed: "Let's audit the implementation work... Do you see holes, pitfalls, weaknesses, or limitations?... Do we need to make fixups? Or, can we move on from here with confidence that the codebase is in good shape?" The audit found the four arcs good and five holes in the painter, with three smaller points. The user: "Okay, plug the holes and address all the smaller points."

The camera arc is large and will be debugged through the planner. A fault in the painter under it would be found late and from the wrong side.

---

## Evidence {#evidence}

Everything below was read from the code at `2a705b7f`. Nothing was run: no test was written to reproduce a fault, and `./check-tests` and `./check-looks` were not run again, so "green" and "0 differing" are the landing commits' own record.

**[F01] A kept clip cell does not know its camera.** — A kept cell is the masks' coverage in the picture's pixels, with the rect of the picture it holds. Its key is the masks' shapes and widths alone (`Sources/LivenEngine/MetalPainter.swift`, the `PaintStore.ClipKey` made in `enter`), and `PaintStore.Config` records only whether a plan is deep (`Sources/LivenEngine/PaintStore.swift`). A resting clipped thing painted after a camera move would be clipped by the coverage painted under the old camera. **(read from the code; not reproduced)**

**[F02] What is not opaque never writes depth and is ordered by its plane's mean depth.** — `paint_depth_fragment` discards a layer, a layer's shadow, a mark's hard shadow and any fragment with alpha under 0.999 (`Sources/LivenEngine/Shaders.swift`). `FramePlan.groups(world:)` orders groups far to near by the mean depth of their items' corners (`Sources/LivenEngine/FramePlan.swift`). A large plane's mean says little of any one place on it: a sprite fading in at the back of a floor is farther than the floor's mean, is painted first, writes no depth, and the floor behind it is then painted over it. It would pop into place when its opacity reaches 1. **(read from the code; the floor case is reasoned, not reproduced)**

**[F03] A look with soft shadows has no working depth buffer.** — `FramePlan.way` flattens any soft shadow, any hard shadow of a gradient or a picture, and several marks that fade. A flattened item is two quads in the picture's pixels at one depth, its nearest corner's, and neither writes depth ([F02]). In a look whose sprites all cast soft shadows every sprite is a layer and all order rests on the sort. **(read from the code)**

**[F04] The depth tests hold direct, opaque marks alone.** — `Tests/LivenEngineTests/PainterInDepthTests.swift` has no item with a clip, a layer, a shadow, an opacity under 1 or a picture, and nothing that crosses the eye's plane. **(verified by reading the file for each)**

**[F05] No deep picture has been timed at scale.** — Every reading in `spikes/engine-in-depth/README.md` is of a flat plan, since no movie makes a deep one. Under a camera each group is painted and then drawn again into depth, with a pipeline change each way, and an item with no `plane` is a group alone. The target movie's frames are 3,261 to 8,035 items. **(the readings read from the record; the cost reasoned from the code)**

**[F06] A screen stroke is cut in quadratic time.** — `Tessellator.screenStroke` searches every middle-line segment for every vertex of the outline. Under a camera it is the cutter for every stroke whose style does not set `narrows`, which is the default, and a stroke that moves is cut in each frame. **(read from the code)**

**[F07] Bingo's turns in depth are held to the engine's by nothing.** — `rotx`, `roty`, `rotz` and `project` are written by hand in `Sources/LivenKit/Bingo.swift`. Nothing in `Sources/LivenKit/` uses `Turn3`, and no test compares the two. They agree today because `liven-depth-y-up` made them agree. **(verified by search)**

**[F08] The depth buffer is 32-bit float with standard z.** — `Camera.projection` puts near at 0 and far at 1, and the pass clears to 1 and compares less-or-equal. A float's precision is densest near 0, which standard z spends on the near plane, where a perspective projection already has the most. **(read from the code)**

**[F09] `MetalPainter.paint` is one function of about 900 lines.** — Its stages are nested closures over shared local state, with the flat and the deep branches of each interleaved. **(read from the code)**

**[F10] The camera arc's keys are conversions of what `Camera` has.** — `briefs/liven-camera-and-sets-brief.md` [B01a] asks for `lens`, a focal length in millimeters as on 35 mm film across the frame's longer side, and `roll`, in degrees. `Camera` has a field of view and an `up`. **(read from both)**

**[F11] A screen stroke is already sound across the eye's plane.** — The vertex shader takes the line's direction on the picture and the side its plane is seen from as the numerators of the projection's derivative, never divided by w, and the offset it adds is constant in clip coordinates. A vertex behind the eye is placed where the clipper cuts it correctly. **(read from the shader; no test holds it, which is part of [F04])**

---

## Decisions {#decisions}

**[B01] One arc, before the camera's.** The holes are all the painter's, and each is cheaper to close under fixed pixels in `LivenEngineTests` than under a movie. `liven-bingo-compiled`, `liven-depth-y-up` and `liven-engine-module` need nothing.

**[B02] A flat picture is untouched at every step.** `./check-looks` at 0 differing and `testAFlatPlanIsUnchangedByADeepOne` hold it, as they held `liven-painter-in-depth`.

**[B03] `MetalPainter.paint` is taken apart first, as a move alone.** It becomes a per-picture type whose stages are methods: the masks, the marks, a layer, the sequence of groups, the encoding. It goes first so every fix after it is made in a small function, and alone so that a look that differs afterward is the move's fault and nothing else's. ([F09])

**[B04] A deep set's kept clips are of one `world`.** A deep set records the `world` its cells were painted under; a picture whose `world` differs drops the set's cells and pages and paints them again. A camera at rest keeps the whole saving. Keying each cell on its `world` was passed over: a moving camera would fill the pages with cells no later picture reads. ([F01])

**[B05] Under a camera, what is not opaque is painted after everything opaque.** A group is wholly opaque when every item in it is direct, at an opacity of 1, with no shadow, and every mark a solid color at an alpha of 1. The wholly opaque groups are painted first, far to near, each drawn again into depth as now; then the rest, far to near, each in its written order and drawn again into depth where opaque, as now. A set's planes fall in the first pass and a sprite with a shadow or a fade in the second. Written order on a plane is kept exactly, which is why a group is deferred whole and never split. ([F02])

**[B05a] The test of "wholly opaque" errs toward no.** A gradient or a picture is counted not opaque without its stops or its pixels being read. The test only orders: a deferred group's opaque marks still write depth, so a wrong "no" costs nothing that is seen.

**[B06] A layer stands on its item's plane and writes depth.** A plane's depth is affine across the picture, so a layer's quad carries its plane's depth in the z row of its row's place, with no new field, and is tested as its direct marks would be at every pixel. A layer at an opacity of 1 is drawn again into depth where its texel is opaque. ([F03])

**[B07] The limit that stays is stated.** Two things that are both not opaque and cross each other, and a faded plane with a faded thing on it, are still ordered by mean depth. `docs/liven.md` says so when a movie can reach it, which is the camera arc's to write.

**[B08] Reversed z, in the painter alone.** The viewport matrix in `FramePlan.world` turns z over, the depth clears to 0, the compare is greater-or-equal, and the sort and a layer's depth follow. `Camera.projection` and `MathTests` are unchanged: the camera's clip coordinates are public and Metal's own, and the painter's use of the buffer is its own affair. ([F08])

**[B09] A screen stroke finds its segment through a grid.** A uniform grid of the middle line's segments replaces the search of all of them. Its output is held equal to today's on the strokes the tests already cut and on a long pen path. ([F06])

**[B10] The deep tests the painter lacks are written by fixed pixels.** A clipped thing, fresh and kept, before and after a camera pan; a faded sprite and a layered one behind the middle of a floor; a layered thing on a canted plane crossed by a card; a hard and a soft shadow; a picture on a canted plane; a fill and a screen stroke that cross the eye's plane. ([F04], [F11])

**[B11] A deep picture is timed at the target's scale before the camera arc.** `liven timing --deep` paints a movie through a perspective camera that sees the frame face on, each top-level thing a plane of its own, so the second drawing, the pipeline changes and the screen strokes are all paid. It is read on `spikes/target-frames/individual.liven` and recorded in `spikes/engine-in-depth/README.md` beside the flat readings. The flag is a reading's and no movie's: it makes no key a movie can write. ([F05])

**[B11a] Twice the flat reading is the line.** Where a warm deep frame is more than twice its flat reading, the arc takes the remedy the reading names and reads again. The first candidate is a group of one opaque mark writing its depth as it paints, with no second drawing.

**[B12] Bingo keeps its own bodies, and a test holds them to the engine's.** The flat program calls `rotx`, `roty`, `rotz` and `project` on their numeric bodies, which are cheaper than a quaternion and already held equal to the tree. A test in `Tests/LivenKitTests/` holds each equal to `Turn3`, and `project` with no lift to `Transform3.frame`'s turn of y, within 1e-12 over a spread of points and angles. ([F07])

**[B13] The math gains what the camera arc will ask.** A perspective lens made from a focal length in millimeters on 35 mm film across the longer side, and a `roll` on `Camera` about its line of sight, each with a test in `MathTests`. ([F10])

**[B14] The checks.** `./check-tests` green; `./check-looks` at 0 differing; the flat readings of `spikes/engine-in-depth/README.md` within their noise; the deep reading recorded; `CLAUDE.md`'s painter paragraph and that record's list of tests say what changed.

---

## Open Questions {#open-questions}

- **What the deep reading will be.** [B11a] names a line and a first remedy; whether the line is crossed, and by what, is known only when it is read.

---

## Non-goals {#non-goals}

- **Order-independent transparency.** It would settle [B07]'s limit and costs a second set of targets and a resolve pass on every deep picture. Liven's faded things are few and brief; the limit is stated and kept.
- **Anything a movie can write.** A movie's camera, a thing's place in the world and the planes the planner assigns are `briefs/liven-camera-and-sets-brief.md`'s.
- **Bingo's turns rewritten on `Turn3`.** [B12]: two bodies held equal by a test, not one body slower in the flat program.
- **A change to `Camera.projection`.** [B08].
- **The Bingo compiler's remaining cost.** The scope copied for each formula is recorded in `spikes/load-memory/README.md` and is not the painter's.

---

## Exit {#exit}

**An arc.** Its first steps, in order: `MetalPainter.paint` taken apart with the looks at 0 differing; the kept clips; the two passes and the layer on its plane; reversed z; the screen stroke's grid; the deep tests, each beside the fix it holds; `liven timing --deep` and its reading; Bingo's test and the math's two additions; the record.

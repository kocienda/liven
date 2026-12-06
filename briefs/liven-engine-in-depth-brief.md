# Liven as an engine in depth

**Purpose:** Liven needs more and more depth for its cast and its sets, with real cameras and light, and today that depth is written into each cast member's formulas over a flat painter. This brief holds what is shared by the eight pieces of work that move the world into the engine; it has no arc of its own.

---

## Purpose {#purpose}

The user, 2026-12-06: "It looks more and more like we're going to need more and more 3D features in liven for cast members and sets. We need better cameras and lighting. So, what would we need to do to pull back from where we are and *do this right*, and make Liven a full 3D engine for graphics and animation? I still think that a flat 2D look for many things will be desirable, but as soon as we want to place these flat objects on a set, we run into trouble with individuals moving toward or away from [the camera], or even just moving the camera toward and away from a flat scene."

And on what it should be: "I would really like this to turn out to be a solid engine, like a developer might make for themselves if they're building their own game."

The reference is Leonardo's Last Supper, as in `notes/liven-method.md`, "The box set": the individuals and the things on the table carry the action and have depth of their own; the room behind them is a few simple planes.

---

## Evidence {#evidence}

**[F01] The painter is flat.** — `Sources/LivenKit/GPU/Shaders.swift`: a vertex is a `packed_float2`, an item's transform is three `float2` columns of an affine (`m0`, `m1`, `m2`), and the vertex shader writes `float4(px.x / frame.size.x * 2.0 - 1.0, 1.0 - px.y / frame.size.y * 2.0, 0.0, 1.0)`, so every point has z 0 and w 1. `Sources/LivenKit/GPU/MetalPainter.swift` attaches `.stencil8` and no depth, at a multisample count it asks the device for. **(verified by reading)**

**[F02] A plan item carries an affine.** — `FramePlan.Item` in `Sources/LivenKit/GPU/FramePlan.swift` holds `transform: CGAffineTransform`, `clipSpace: CGAffineTransform` and `moved: CGAffineTransform?`; items are painted in the order they are listed. **(verified by reading)**

**[F03] Depth today is written in Bingo, in each member.** — `Sources/LivenKit/Bingo.swift` has `Value.point3`, `rotx`, `roty`, `rotz`, `z` and `project(p, lift)`, which gives `[x, y·(1 + lift·z)]` and is not a camera. A point in depth there has y down, as the frame has: `rotx` tips "its top toward the viewer". The depth mannequin's member carries its own camera (`cam1`, `cam2`, params `camera`, `eye`, `pitch`), with the set outside it, which that spike lists as a fake (`spikes/depth-mannequin/notes.md`, Faked 2). **(verified by reading)**

**[F04] What that costs.** — From `notes/liven-method.md`, not measured again here: the depth mannequin's round 2 read a frame in 0.9 ms and drew it in about 0.6 ms; round 3, the individual on the same skeleton with a route, read a frame in 2.9 ms of wall and 29 ms of processor time. `briefs/liven-resting-sprite-load-brief.md` [F03] found the load's time in dictionary look-ups, hashing, string comparison and tokenizing, not in `sin` and `cos`, and its [F05] found one read of a resting thing's tilt taking the individual's sheet from 10.9 s to 63.2 s.

**[F05] What a flat set cannot do.** — `notes/liven-method.md`, "Both Faked lists", still open for the camera and sets: a camera; detail by zoom; names and marks that hold their size; canted planes and things on them; a scene's backdrop; a figure sized by depth; the camera written in the member with the set outside it; the set's flats. **(read from the notes)**

**[F06] The painter's files name little of the rest of the engine.** — Across `MetalPainter.swift`, `FramePlan.swift`, `PaintOp.swift`, `Tessellator.swift`, `PaintStore.swift`, `LayerAtlas.swift`, `Shaders.swift`, `PaintTiming.swift` and `GlyphOps.swift`, a count of the engine's own type names gives `LivenError` 40 times, `Fill` 4, `Shape` 3, `Scene` 2 and `ShapeFrame` 1. `ScenePlan.swift`, the walk from a scene to a plan, is the file that knows both sides. **(verified by a count; nothing was moved or built)**

**[F07] The engine uses no vector math library.** — No file under `Sources/` imports `simd`. **(verified)**

**[F08] The tree as it stands.** — Metal is the only painter since `58cdaac9`. Tooled is a preset and Neomod the one carried manner since `0c482cfc`. `Package.swift`'s comment on `LivenKit` still says "painting with Core Graphics or, behind `Painter`, with Metal". `Sources/LivenKit/` is one target of about 33,800 lines at its top level. **(verified)**

**[F09] A rig's joint is a point on a plane.** — `Rig.joint` in `Sources/LivenKit/Rig.swift` reads `joint` as exactly two numbers, and a rig is expanded into the movie's own groups with nothing added at run time. **(verified by reading)**

**[F10] The approved hand carries a space and a projection of its own.** — `briefs/liven-depth-y-up-brief.md` [F03] and [F04]: it calls none of Bingo's depth functions, writes its three axes as what its view makes of them in the picture, with y down, and exists twice, as a spike's own file and inside the individual. An earlier writing of this brief said the hand works through `rotx` and `project`; it does not. **(verified by reading)**

**[F11] A light's direction has y down, and only spikes write one.** — `briefs/liven-depth-y-up-brief.md` [F05]. **(verified)**

**[F12] Every engine calls it a camera.** — `briefs/liven-camera-and-sets-brief.md` [F07]. **(from knowledge of those engines; nothing was fetched)**

---

## Decisions {#decisions}

**[B01] Liven is opinionated about what has depth.** The user, 2026-12-06: "the foreground objects that carry the action in a scene are fully 3D; the secondary objects and the background are 2D (or maybe 2.5D) since they may carry some perspective and they are definitely *placed* in a 3D space even [if] they have no depth of their own." Everything in a scene is placed in one world; only what carries the action is solid.

**[B02] An object is one of three kinds, and the kind is the engine's own.** The user: "we should decide on these different buckets for objects, whether something gets a mesh or worked outline, or a fully flat plane. This should be a built-in part of the engine, of the objects that we use, model, and render."

| Kind | What it is | What it is for |
|---|---|---|
| Flat | Drawn art on a plane placed in the world. A *card* is fixed in the world and narrows with its plane; a *billboard* stands at a place and turns to face the camera | Walls, floors, posters, backdrops, secondary things, the flat cast |
| Form | A solid stated by a few measures, drawn by the outline the camera sees: a limb between two joints, a ball, a block | Limbs, trunks, hands, simple solid things |
| Mesh | A surface of triangles, painted in tone steps, that turns to any angle | A head, and whatever else must be seen from everywhere |

**[B03] Depth says where a thing is and what is in front of it; the manner says how it is painted.** Tones stay steps and outlines stay vector. No physically based materials, no shadow maps, no gradient from a light. The manner is Neomod, the one carried manner ([F08]); its light is `docs/neomod.md`, "Light".

**[B04] One engine, and a flat movie is its simplest case.** A movie that states no camera is a world whose things all stand on one plane under an orthographic camera, and draws as it does today. Nothing forks: no second painter, no second file format, no "3D mode". `./check-looks` holds every existing look through every piece.

**[B05] The world's axes are x right, y up, z toward the viewer.** The user: "make y go up now". The space is right-handed, and one unit is one pixel of the frame on the plane a flat movie stands on, so [B04] holds with no scale. A flat thing's own drawing keeps y down, as every file is written; its plane's matrix turns it into the world. Whatever is stated in depth follows the world, Bingo's points and a member's own space among them, and nothing is carried into the engine in the old sense. The user, on the approved hand: "We can't carry forward this already decided hand geometry as debt/baggage. So we need to rewrite the approved hand to do this y-coordinate change." That is `briefs/liven-depth-y-up-brief.md`.

**[B06] The engine is a module of its own, `LivenEngine`, below `LivenKit`.** It holds the math, the world, the three kinds, the camera, the light and the painter, on Apple's frameworks alone, and knows nothing of TOML, Bingo, casts, styles or shots. `LivenKit` is the movie language: it reads a movie and builds a world. Underling takes none of this: it is an app framework that knows nothing of Liven, and math for graphics is not what it is for.

**[B07] Metal is the only painter.** Nothing here keeps or adds a second path ([F08]).

**[B08] Any frame is still drawn alone.** The world at a time is worked out from the movie and that time, with no regard to other frames, as `CLAUDE.md`'s rule has it.

**[B09] The speed is held on a record.** A folder `spikes/engine-in-depth/`, a record and not a spike as `spikes/gpu-painter/` is, holds a target movie and the readings `liven timing` gives on it after each piece. The target, approved by the user on 2026-12-06 ("This sounds good"): a box set of five planes with six individuals and a moving camera at 1080 by 1920, a warm picture at or under 4 ms, and a camera move that cuts no new triangles.

**[B10] An individual's head is a mesh.** The user: "I definitely want heads on individuals to be fully 3D objects I can spin to arbitrary angles and poses." This replaces the amended Decision 3 of `notes/liven-method.md`, under which a head's views were drawn one by one.

**[B11] The order.** The user: "I want to run that one arc I have queued up, then I want to cut over to this engine work." `liven-resting-sprite-load` lands first. Then depth with y up, which the user asked to be queued "before the engine work starts". Then, one after another: the engine module, the painter in depth, the camera and sets, the skeleton and forms, the mesh kind. Bingo compiled runs beside them.

**[B12] The method's list changes.** In `notes/liven-method.md`, "Next": item 9, the camera's brief, is these briefs and moves ahead of item 6; item 6's mount is built on the engine's camera and skeleton, never on a camera and a skeleton merged into the member; item 7's head is a mesh. Approved drawing is still carried forward as its own files, and the hand is rewritten in place, not redrawn. Item 5, the swoop, waits for the head: the user, 2026-12-06, "I want to keep the work that we do before we get into this engine work to a minimum. So I think we probably need to revisit the swoop look after we have individual's heads actually be fully 3D skulls."

**[B13] One cast member may hold another.** The user, 2026-12-06, on the trade-offs in `briefs/liven-skeleton-and-forms-brief.md`: yes, "as its own arc before the skeleton". That is `briefs/liven-member-in-member-brief.md`.

**[B14] Hair is a cap, locks and marks.** The user, 2026-12-06: "There cannot be simple flat planes. But... we can[not] model each individual hair either. We need something in between", and yes to the proposal. `briefs/liven-mesh-kind-brief.md` [B07].

**[B15] The hand's round on its views past the edge waits for the engine's skeleton.** The user, 2026-12-06: yes. Nothing is drawn anew on the hand before then.

---

## Open Questions {#open-questions}

None shared by the pieces is left open. Each piece's own are in its brief.

---

## Non-goals {#non-goals}

- **SceneKit or RealityKit.** They would fight the flat look, vector outlines and a frame drawn alone from the command line, and the painter that would be replaced already exists.
- **Realism.** No physically based shading, shadow maps, ambient occlusion, depth of field or reflections ([B03]).
- **Importing modelled meshes.** No glTF, USD or OBJ reader; a mesh is made from what a member writes (`briefs/liven-mesh-kind-brief.md`).
- **Every cast member in depth.** The flat cast stays flat and stands in the world as billboards ([B01]).
- **A second manner.** Neomod alone.

---

## Exit {#exit}

**The briefs written from it,** in the order their arcs are meant to run, all after `liven-resting-sprite-load` lands:

1. `briefs/liven-depth-y-up-brief.md`
2. `briefs/liven-engine-module-brief.md`
3. `briefs/liven-painter-in-depth-brief.md`
4. `briefs/liven-camera-and-sets-brief.md`
5. `briefs/liven-member-in-member-brief.md`
6. `briefs/liven-skeleton-and-forms-brief.md`
7. `briefs/liven-mesh-kind-brief.md`
8. `briefs/liven-bingo-compiled-brief.md`, beside the others

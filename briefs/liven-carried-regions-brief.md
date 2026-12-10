<!-- tug-brief: 3f686283 -->
# A joint carries a region of a surface

**Purpose:** A lofted surface bends by joints today, and how much of a joint's motion a point of it takes depends only on how far along the axis the point is. A face cannot be skinned that way. This brief decides the engine change that lets a joint carry a region drawn on the surface.

---

## Purpose {#purpose}

The first round of `#skin` (the morphing skull brief's [F17]) carried the lower face with the jaw by bending the head's one skin loft at the mouth's height. The user's review: "this is awful", "this looks horribly unnatural", "her lips would still continue to surround her mouth, and not break away into nothingness", and "there's also an unnatural break in her face/skin when she moves her jaw to the side."

The cause was not the drawing. The engine splits a bent surface straight across its axis, so the whole lower face moved as one slab along one line, and the mouth's opening had to be faked as a stretched band of skin. Asked whether to work round it with a second skin piece or change the engine, the user chose: "I think I want the engine change. Given my reading of your response, it would be the way to deliver the best results."

The work it serves is ordered: face muscles and a tongue on the bare skull, then fat, then skin. The muscles do not need this change; the skin does.

---

## Evidence {#evidence}

**[F01] A bend's share is a function of `along` alone.** `SurfaceBones` (`Sources/LivenEngine/SurfaceBones.swift`) holds joints at shares of the axis. `share(_:low:along:high:)` gives a vertex its share of a joint's turn from its address's `along`, and `place(at:)` takes only `along`. The vertex shader `surface_bent_vertex` (`Sources/LivenEngine/Shaders.swift`) reads the same rule from one row a joint (`PaintSurfaceBone`, with `span` the blend's low, middle and high). Nothing in either reads `around`. **(verified, read from the code)**

**[F02] What the height-only split did to a face.** In `reels/out/skull-skin.mp4` and `reels/out/skull-skin.png`: the lips were two fixed reliefs either side of a horizontal split, so nothing ran round the corners; the opening's dark had to reach below the stretched band for the corners to open, so the hole was larger than the gap between the teeth; and a side swing sheared the whole lower face along the mouth's line. **(verified, drawn and reviewed by the user)**

**[F03] The cost of the workaround.** A head cost about 8 s a frame while its jaw moved (73 frames in 9 min 49 s), where a still of three heads took 7 s. The first round moved a relief's `frame.rise` with the jaw, which stands the host again for each frame (`Loft.risen`). **(measured; that `frame.rise` is the whole of the cost is inference, not measured apart)**

**[F04] The engine already writes regions on a surface.** A relief is a region at an address with an edge that falls over a `lip` (`ReliefSpec` and `SurfaceHeight` in `Sources/LivenEngine/SurfaceHeight.swift`): an area or an open line with a width, flat about the address, x px around and y px down the axis. `SurfaceHeight` answers a signed height at any host address and is 0 outside the region's box. An `open` relief leaves the grid's triangles out, cut on one line (`Loft.opened`), with a wall by `thick`: the skull's orbits are such holes. **(verified, read from the code and drawn in the skull's sheets)**

**[F05] What rides a bent surface today.** The files that name `SurfaceBones`, `meshBones` or the bent shader: `MetalPainter.swift`, `SurfaceMesh.swift`, `Shaders.swift` in the engine, and `Forms3.swift`, `FormShadows.swift`, `Meshes.swift`, `ContactKeep.swift` in `LivenKit`. `CLAUDE.md` says a bent mesh's art is bent with it, its locks ride it whole (`meshRide`), its shells take the host's bones and press, and its box, nearness and shadow are worked from its joints. **(the file list verified by search; how each path takes a bend not traced)**

**[F06] Three limits of art on a surface, met in the first round.** Art laid on a mesh does not follow `frame.through` (the written outline is drawn at every time), though `frame.at` on such art and on a hidden art it is clipped to is followed. A param handed down by `with` cannot also be moved in time. Toned art takes its host's shade. None of these is this arc's to change; they are in the skull brief's [F17]. **(verified, each met and drawn)**

**[F07] The method's notes rule out skinning by weights.** `notes/liven-method.md` lists "general skinning by per-vertex weights" under "Out of the sketch", as a re-architecture. **(verified, read)**

---

## Decisions {#decisions}

**[B01] A joint may carry a region of a surface.** Inside the region the surface goes fully with the joint; across the region's edge it goes partly, by a falloff; outside it rests. This replaces, for such a joint, the rule that it owns everything past a height. It is chosen over a second skin piece shaded into the first because it is how flesh moves: a jaw's region is the chin and lower face, wide-edged across the cheeks, and no seam has to be hidden.

**[B02] A region is written as a relief's region is.** An outline at an address on the host, flat about it, with an edge and a `lip`. The engine already reads, measures and samples such regions ([F04]), and a member's author already writes them. No weight is ever written per vertex.

**[B03] A point's share of each region is worked out once, when the surface is lofted.** The regions are fixed at rest. Moving a joint then changes only the rows handed to the shader, so a moving jaw costs what a moving arm costs. This is what answers [F03].

**[B04] Where regions overlap, their pulls add.** A mouth's corner lies in the jaw's falloff and in a smile muscle's small region at once. The rule for adding (and what a point's shares may sum to) is settled in the arc, with the cap on regions a point may be in.

**[B05] An opening is a true hole, never a stretch.** A mouth is an `open` relief, a slit in the skin, and the jaw's region ends at it: the lower rim goes with the jaw and the upper rests, and the hole's wall is the lip's thickness. A carried region's edge may therefore run along an open relief's rim with no falloff across the hole.

**[B06] Everything that rides the surface follows the same rule.** Art, shells, locks, the box and nearness, the true shadow and contact patch, and `press` take a point's carried place as they take a bend's today, on the CPU by the same function the shader runs. A surface that draws right while its art stays behind is not done.

**[B07] The axis bend stays as it is.** A surface with no carried region lofts and paints byte for byte as before, and an arm bent through joints is still written as it is. Carried regions are an addition; `./check-looks` ends with no look differing.

**[B08] The method's line against skinning by weights is reversed, in the open.** This is skinning, by a few named regions rather than weights painted point by point. The user chose it for the face on 2026-12-10. The arc records the reversal in `notes/liven-method.md` beside the line it reverses.

**[B09] The arc is proved on fixtures of its own, not on the head.** A small member under `Tests/LivenKitTests/Fixtures/`, an egg with a slit and a part that carries its lower region, is drawn shut, open and swung, with art, a shell and a lock on the carried part, and held by a test and a look. The head's skin is later work that uses the arc; it does not gate it.

---

## Open Questions {#open-questions}

- **What the key is called and where it is written.** A new shape kind over a host, as a relief is (`over`, `address`, a region, `lip`, and the part that carries it), or keys on the mesh. The first reads as reliefs do; the arc settles the name and the refusals.
- **Whether a carried region's joint must lie on the mesh's axis chain.** Today an axis through parts runs down one chain below the mesh's own part. A face muscle's soft point is a part that hangs anywhere under the skin's part. The arc decides what a carrier may be and how its rest place is read.
- **How many regions a surface and a point may have.** `SurfaceBones.most` is 16 joints. A face wants roughly a dozen regions, with a point in up to three or four. The numbers set the vertex's layout and the shader's loop.
- **Whether a region's falloff may differ along its edge.** The jaw's wants to be wide across the cheek and none at the slit. [B05] gives the slit; whether the rest needs more than one `lip` is found on the fixture.
- **Whether a lock on a carried part rides whole or bends.** Today a lock rides a bent host whole. A nose's tip or an ear near a region's edge may need more.

---

## Non-goals {#non-goals}

- **Weights painted per vertex, or imported.** Rejected with [B02]: a region is written, measured and read as a relief's is.
- **A bend whose seam varies around the axis.** Considered as the smaller change. It gives the jaw its edge and nothing to the lids, brows and corners, which are regions and not seams.
- **A second skin piece on the jaw, shaded into the cheeks.** Needed no engine change, and was set aside by the user for the result.
- **The face's muscles, fat and skin.** Later work in `reels/props/skull.toml` and `reels/props/head.toml`. This arc changes no file under `reels/`.
- **Making art on a surface follow `frame.through`,** and the other limits of [F06]. Real, and not this arc's.
- **Regions that move or change shape in time.** A region is fixed at rest; what moves is its joint.

---

## Exit {#exit}

**An arc**, in the engine. The first steps, roughly in this order: the region's spec in `LivenEngine` beside `ReliefSpec`, with a point's share from `SurfaceHeight`'s fall; the shares worked into the mesh when it is lofted and kept with it in `SurfaceCache`; the shader and its CPU twin; the movie language's key with its refusals in `LivenKit`; then each rider of [B06] in turn, each with its own check; the fixture, its test and its look of [B09]; and `docs/liven.md`, `CLAUDE.md` and the method's note of [B08]. No look may differ at the end.

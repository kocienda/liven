<!-- tug-brief: 46b35afb -->
# A moving cage blended on the GPU

**Purpose:** A cage whose points move is rebuilt on the CPU and uploaded again in every frame. A face with lids, lips and brows all moving would pay that for each. The shapes a cage moves between should be baked once and blended by the GPU.

---

## Purpose {#purpose}

The user: "I would like to add in morph targets on the GPU. That would give us vastly better performance, wouldn't it? ... for the proof we can re-subdivide the cage on the CPU. But eventually, as an optimization, I would like to move this to the GPU." And: "once we get down through the 5th brief, I can decide whether to go onto the 6th, but edit in now so that we don't lose it." Shared findings and decisions are in `briefs/naturalistic-surfaces-brief.md` ([B09]). This brief waits on `briefs/cage-mesh-brief.md`, and starting its arc is the user's call.

---

## Evidence {#evidence}

**[F01] A mesh is uploaded once and never changes.** — `SurfaceMesh` in `Sources/LivenEngine/SurfaceMesh.swift`: "It never changes once made, so its vertices go to the GPU once a device". A surface that changes shape is a new `SurfaceMesh`, with new buffers, in each frame. **(verified, read)**

**[F02] What stops is kept; what is made anew each frame is not.** — `PaintStore` keeps the triangles of what has stopped, and `SurfaceJoins` drops joins of "a surface made anew in every frame". **(verified, read: `SurfaceJoins`' comment; `PaintStore` from `CLAUDE.md`)**

**[F03] The vertex functions already take per-vertex side buffers and per-frame rows.** — `surface_carried_vertex` reads a shares buffer and a carriers buffer beside the vertices. **(verified, read: `Shaders.swift`)**

**[F04] Subdivision is linear in the control points.** — `briefs/cage-surface-brief.md` [B04]. So the difference between two settings of a cage, subdivided, is the subdivision of the difference: a shape can be baked exactly at any level.

**[F05] No measurement of the CPU path exists yet.** — The cage is not built. That the GPU path is much faster for a whole face is expected from [F01] and [F02], not measured.

---

## Decisions {#decisions}

**[B01] A shape is a cage's points at another setting, baked as a difference a vertex.** Worked once when the movie is read, kept with the mesh, uploaded once.

**[B02] A frame sends only how much of each shape.** A few numbers in the surface's row or beside it. The mesh, its shapes and its shares stay on the GPU and stay kept.

**[B03] Turning is the carriers' job; a shape is what is left.** A jaw or a lid turns by its part, exactly, through the shares. A shape carries a bulge, a crease, a stretch. A straight blend of a turn would shrink it; this division is why it does not arise.

**[B04] The CPU path stays as the exact one.** A cage whose moving points cannot be said as a blend of baked shapes is rebuilt in the frame as `cage-mesh` does. The GPU path is taken where the model says its shapes.

**[B05] It is accepted by numbers and by a reading.** The blended surface stands within a stated distance of the rebuilt one at sampled amounts, and `liven timing` shows a moving frame's cost before and after on the cage fixture.

---

## Open Questions {#open-questions}

- **How a model says a shape.** A named setting of params, or the params a point's formula reads found by the engine. The nose proof will show which the models want; it should be settled from that, not before.
- **Normals.** Blend baked normal differences, or work normals in the shader. The first is cheaper and wrong for large shapes; the proof's shapes decide.
- **How many shapes a surface may blend at once.** A cap is needed for the row; a nose needs few, a mouth more. Set from the first two parts built.
- **Whether a loft's rising relief should take the same path.** It is the same problem [F01]. The loft family is frozen for new features, and this would be a cost change, not a feature; left open.

---

## Non-goals {#non-goals}

- **Starting before `cage-mesh` has landed and the proof has shown what shapes are needed.**
- **Removing the CPU path.**
- **Skinning changes.** The carriers are as they are.

---

## Exit {#exit}

An arc, `gpu-morph`, started on the user's word. Its shape: the open questions settled from the nose's model; shapes baked through the kept map [B01]; their buffers and the per-frame amounts [B02]; a vertex function that adds them before the carriers; keeping in `PaintStore`; the numbers and the timing [B05].

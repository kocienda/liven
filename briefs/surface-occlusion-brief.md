<!-- tug-brief: 791eb9a8 -->
# Occlusion on lit surfaces

**Purpose:** Under a lit finish a face still reads as plastic, because an eye socket, the crease beside a nostril and the fold of a lid are as bright as a cheek. Light that cannot reach a place should leave it darker.

---

## Purpose {#purpose}

Part of the user's "I do want to improve the render", and of the renderer piece agreed as "smooth light, soft shadow, occlusion, a skin response". Shared findings and decisions are in `briefs/naturalistic-surfaces-brief.md`. This brief waits on `briefs/lit-surface-brief.md`.

---

## Evidence {#evidence}

**[F01] Nothing darkens a recess but `hollow`.** — A loft's `hollow` steps a vertex sunk below its ringed surface into deeper tones, by a ninth float a vertex, `sunk` (`SurfaceMesh.vertexStride` is 36; `SurfaceRaster.sunk`). It knows only its own loft's reliefs, not a neighboring surface. **(verified, read: `SurfaceMesh.swift`, `Shaders.swift`)**

**[F02] The engine has a ray caster over triangles.** — `Sources/LivenEngine/MeshRays.swift` (407 lines): triangles in a uniform grid, a ray's farthest exit and a point's nearest distance, used by `Wrap`, `Landing`, `SheetCast` and `liven measure`'s clearance and sight. **(verified: the file's elements and entry points were read, not its walk)**

**[F03] A per-vertex float already rides every path a vertex takes.** — `sunk` is uploaded interleaved, joined across meshes by `SurfaceJoins`, kept through `Loft.risen` and read in the fragment. A second such float follows the same path. **(verified, read: `SurfaceMesh.swift`)**

**[F04] The head is large.** — `reels/props/skull.toml` draws 139 meshes; a relieved loft may hold up to 262,144 vertices. **(the count is verified; the vertices actually drawn at a working size were not measured)**

---

## Decisions {#decisions}

**[B01] Occlusion is baked per vertex when the movie is read.** For each vertex, rays over the hemisphere about its normal are cast against the surfaces of its own use at rest, and the share that escape is kept as a float a vertex [F03]. It is deterministic, costs a frame nothing, and needs no new pass.

**[B02] It is worked among all the surfaces of one use, not one mesh alone.** A brow must darken the socket under it, and they are different meshes. Surfaces of another use do not count; that is a cast shadow's job.

**[B03] Only a lit surface reads it.** A toned surface is painted as today and no look changes. Its strength is one number on the mesh, 0 turning it off, and its reach, how far a ray looks, another.

**[B04] It is kept as the surfaces are.** Worked across the cores and kept by `SurfaceCache` under a digest of the placed triangles it was cast against, so an edit that moves nothing does not cast again, and a warm load equals a cold one.

**[B05] It stands still while parts move.** A lid that closes carries its baked values with it. That is a known limit, accepted: the alternative is a pass in every frame. Where it shows, the answer is the cast shadow or a later brief, not a hack in a model.

**[B06] A point buried inside another closed mesh of its use is open.** *Added 2026-12-16, from the reel's passage.* Cast as written, every vertex of one mesh that lies inside another reads wholly closed, and since a share is a vertex's, the visible surface between buried vertices and across the line where the two meshes cross is darkened with it: on the bare skull a hard dark rectangle where the face's bones pass into the cranium, and on the skin a black patch of brow bone where it pokes through. No light reaches a buried point and no eye sees one, so it is read open. Buried means inside a closed surface: a ray from the point each of three fixed ways crosses one other source an odd number of times, crossings of one source at one distance read as one. A point under an open sheet, a bowl's inside or skin with holes in it, sees out through the opening one way at least and is cast as any other, so a ball in a bowl stays closed at its foot; the cost is that bone poking through the skull's skin, an open sheet, still darkens where the skin covers it, a fault of the model the cast reads honestly.

---

## Open Questions {#open-questions}

- **What it costs to load.** *Measured, 2026-12-16, and settled.* On the Lit reel's skin passage (`reels/lit.liven` at 4 s, the person's skull in its skin drawn 620 px tall, scale 3.1, step 4), the skin use draws 89 surfaces of 467,502 triangles and 449,665 vertices, the skin mesh alone 214,955 (`liven timing --surfaces`); 139 meshes is the whole member, of which this casting draws 89. The caster over all 467,502 triangles is built in 0.05 s. A probe cast from every lit vertex through `MeshRays` with a fixed cosine-weighted set of rays (a Fibonacci spiral lifted to the hemisphere about the normal), each an any-hit query within the reach (`MeshRays.blocked`, added beside `farthest`: occlusion asks only whether a ray is met, so it walks forward and stops at the first crossing, cheaper than a nearest hit), across the cores:

  | rays | reach (world px) | skin alone, 214,955 vertices | every lit vertex, 449,665 | mean error against 64 rays | worst |
  |---|---|---|---|---|---|
  | 8 | 30 | | 2.6 s | 0.039 | 0.38 |
  | 16 | 30 | 1.35 s quiet, 4.9 s on a loaded machine | 4.8 to 9.2 s | 0.024 | 0.27 |
  | 32 | 30 | | 9.4 to 19 s | 0.016 | 0.19 |
  | 64 | 30 | 7.6 s | 18 to 20 s | | |

  About 0.4 µs a ray on a quiet machine, linear in rays and vertices; the reach moves the cost by a tenth from 30 to 60 world px. **The default is 16 rays**, whose error against 64 is a fortieth on average, and **a reach of 16 px in the member's own space**, scaled with its use as `rim` and `hollow` are (about 50 px on the reel's skull, the depth of a socket at that size); the reach is the look's to tune, not the cost's. That is affordable because it is paid once: a cold load of the whole lit head costs a few seconds more, and `SurfaceCache` keeps it [B04], so an edit that moves no triangle casts nothing. The lever if it ever is not is to cast from fewer vertices than are drawn, the mesh at a lower step, and carry the share to the drawn vertices by address; it is not needed to start. The screen-space fallback is not taken.

  One reading for the passage to look at: with the reach at 30 world px, 29% of the skin's vertices are nearly closed (under a fifth of their rays escape), almost all of it by the use's other surfaces and not the skin's own folds (the skin's own triangles close 0.2% that far). Those are skin vertices with another of the use's surfaces just outside them; which surfaces, and whether those vertices are seen, was not read (the likeliest are the nose's sheet over the face and the muscles near the surface), and the reel's passage is where it is judged whether any that is seen darkens wrongly.

  *Read again at the arc's close, 2026-12-16.* The cast is not in the load: it is made when a surface is first sized for its step, so `liven timing --load` reads the same with occlusion on and off (the lit skin alone, 415 and 409 ms cold). Its cost is the first picture's: the same skin drawn 620 px tall, 90 surfaces of 714,799 triangles, paints cold in 0.59 s with occlusion off and 7.6 s on, at 16 rays and the default reach with [B06]'s test, and warm in 4 ms either way. The reel's passage (`reels/lit.liven`, "Occlusion") was judged by looking: the skin darkens where the muscles and the brow bone meet it, under the brow, and at the ear, and darkens wrongly only where bone pokes through it [B06].
- **Whether a mesh's own reliefs should stop being toned by `hollow` under a lit finish.** `briefs/lit-surface-brief.md` says `hollow` does nothing there; this brief is what takes its place.

---

## Non-goals {#non-goals}

- **Occlusion on toned surfaces.**
- **Occlusion that follows motion.** [B05].
- **One use darkening another.**

---

## Exit {#exit}

An arc, `surface-occlusion`. Its shape: the load's cost measured on the skull before anything is built; the cast through `MeshRays` [B01] [B02]; the float a vertex and its path through upload, joins and `risen` [F03]; the lit fragment reading it; the keys; `SurfaceCache` keeping it [B04]; tests by numbers (a ball inside a bowl is darker at its foot; a ball alone is not darkened anywhere; a warm load equals a cold one); a passage on the lit reel with it off beside on.

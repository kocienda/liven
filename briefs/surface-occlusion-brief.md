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

---

## Open Questions {#open-questions}

- **What it costs to load.** Rays a vertex times the vertices of a whole head [F04] is not measured. The arc measures it first with `liven timing --load` on the skull, and sets the ray count and the reach from that. If no setting is both good and affordable, the fallback is a screen-space pass over the depth the painter already keeps for focus; that would be a different arc and is said here so it is not discovered late.
- **Whether a mesh's own reliefs should stop being toned by `hollow` under a lit finish.** `briefs/lit-surface-brief.md` says `hollow` does nothing there; this brief is what takes its place.

---

## Non-goals {#non-goals}

- **Occlusion on toned surfaces.**
- **Occlusion that follows motion.** [B05].
- **One use darkening another.**

---

## Exit {#exit}

An arc, `surface-occlusion`. Its shape: the load's cost measured on the skull before anything is built; the cast through `MeshRays` [B01] [B02]; the float a vertex and its path through upload, joins and `risen` [F03]; the lit fragment reading it; the keys; `SurfaceCache` keeping it [B04]; tests by numbers (a ball inside a bowl is darker at its foot; a ball alone is not darkened anywhere; a warm load equals a cold one); a passage on the lit reel with it off beside on.

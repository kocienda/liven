<!-- tug-brief: 4e183a8f -->
# A sheet of skin set down on the real meshes

**Purpose:** A part's skin, written as rings in space, shows bone and muscle through it wherever the cast file's own arithmetic guessed the bone wrong. The engine should set the whole sheet down on the meshes it covers, so nothing can show through on any person or creature.

---

## Purpose {#purpose}

B2 of `notes/skin-run.md` built the brow, forehead and temple's skin and failed. The user's words: "I don't understand why the skin is missing parts of the skull... We struggled with this *repeatedly* during the whole effort to unblock B1, and it makes absolutely no sense to me that you started in on it again," and "Come up with a comprehensive plan for this skin that covers all the people and creatures."

The skin was a mesh of rings in space whose every point was worked out in the skull's `bingo` block as "the braincase or the face's bone, whichever stands farther, plus 6 mm". That formula knows two bones. Every other thing under the skin was covered by luck or not at all.

---

## Evidence {#evidence}

**[F01] The depth formula knows two bones.** B2's surface, `browskin` in `reels/props/skull.toml`, measures along a ray from the braincase's center to the braincase (`bkr`) or the face's loft (a Newton solve kept at 12 knots a column), and adds `bsd`. The orbit's rim, the cheek's arch and the forehead's muscle strips are not in it. **(verified, by reading the block this session wrote)**

**[F02] What it misses shows through.** On the plain person, slivers of the forehead strips showed at 6 mm of flesh and were gone only at 10 mm. With the bone's `brow` at 0.03 the ridge and the strips show through the sheet (`reels/out/skull-brow-measures.png`). **(verified, by pixel rows and by eye)**

**[F03] It does not carry to a creature.** The horse, cow, mouse, dog and cat of `reels/skull-castings.liven`, drawn with `brow_skin = 1`, draw slabs and spikes over the muzzle (`reels/out/skull-brow-creatures.png`). The rays from the braincase's center graze a long face, and the borders stand on a person's landmarks. **(verified, by eye; the cause is inference)**

**[F04] A solve in the surface function is costly and runs away.** Two Newton steps a sample doubled the skull's load (1,069 ms against 509) and drew horns where a ray grazed the face. Kept at knots it cost 719 ms and jumped between columns. **(verified, `liven timing --load`)**

**[F05] The engine already casts onto real meshes, for other shapes.** `Wrap` casts rays square to an axis against placed triangles grown by each source's depth, through `MeshRays`, and closes the cover by a ball (`bridge`). `Landing` sets an end ring of a mesh of rings in space down on named meshes at a depth each (`land`, at most two entries, an end ring each). Neither sets down a whole sheet of rings in space. **(verified, by the project's own description of `Wrap.swift`, `Landing.swift`, `MeshRays.swift` and `FreeMeshes.swift`; the source was not re-read this session)**

**[F06] A wrap of the whole head was tried and refused.** W1 wrapped about 140 meshes as one envelope, "a complete horror show": it filled every hollow a face is made of. `notes/skin-run.md` forbids one rule over two parts, and `notes/skin/brow.md` says "no wrap". **(verified, both notes)**

**[F07] The sheet reads as paper at its borders.** Only the outer face is drawn, so a cut border shows a bare edge with air behind it. `rim` hangs a wall from a mesh of rings in space's two open end rings only. **(verified, by eye; `rim`'s reach from the reference)**

---

## Decisions {#decisions}

**[B01] The engine sets a whole sheet of rings in space down on named meshes.** A mesh written with `surface` gains a key (working name `cast`) listing meshes of its member, each with a depth, as `land` and `wrap` list them. Every point of its grid is cast against those meshes as placed at rest and stood at its mesh's depth off the outermost of them. The cast file's surface gives only where each point is and which way it faces. This is what makes "nothing shows through" true by construction on every casting, since the meshes themselves are read.

**[B02] Each point is cast along its own sheet's outward way, not square to an axis.** The ray runs from behind the written point, outward along the written sheet's normal there, and takes the farthest exit of the grown triangles. That is `Wrap`'s caster with the rays given by the part's grid, so a part keeps its own borders and lays no envelope over the head ([F06]).

**[B03] Hollows are spanned by a closing of the part's own radius.** A `bridge`, px, casts that much farther out and brings each point back by that much along the cast sheet's normal, as `Wrap`'s bridge closes a cover. The temple and the dip between the face and the braincase are spanned as flesh spans them. 0 follows the cover exactly.

**[B04] A point may be left as written.** The sheet's hidden stretch (a level ring's run through the head) and a border that is pinned to another part's edge must not move. The key takes the span of rows and of the round it applies to, and eases to the written surface over a reach at each end of the span, as `land`'s move eases down a column.

**[B05] Measures are added after the cast.** A part's fullness (a roll, a sunk temple) is an offset by place along the cast sheet's normal, given as a `fn` of the member's block sampled on the grid as `soften`'s map is. It is added after the closing and never takes a point nearer its meshes than their depths.

**[B06] The cast is worked once at load and kept.** It runs in `Scene.rootedMeshes`' second pass, where `land` and `wrap` run, is kept by `SurfaceCache` under a key of its measures and a digest of each source's placed triangles, and is worked across the cores. A skull that draws no cast sheet loads as it does today.

**[B07] Every free border may take a wall.** `rim` on a cast sheet hangs its wall from the first and last cast rows wherever they are free, so a part's border reads as flesh as deep as the flesh is ([F07]).

---

## Open Questions {#open-questions}

- **The ray's start.** Along the written normal from a fixed distance behind the point, or from a point the member names (a center)? A normal is general; a center never grazes. The arc should try the normal first on the brow's sheet and on the horse.
- **A cast sheet as a host.** Art, reliefs, regions, shells and locks lie on a mesh of rings in space today. Whether they lie on a cast one unchanged depends on whether the cast grid is handed on as `LoftSpec.Free`'s points. To be read in `FreeMeshes.swift`.
- **The cost.** A sheet of 108 by 33 is about 3,500 rays against the forehead's meshes. `Wrap`'s reading at landing (23 meshes, 48 by 256) is in `notes/skin-run.md`; the arc measures this one and holds the skull with a brow within twice the skull with eyes alone.

---

## Non-goals {#non-goals}

- **Not a whole-head wrap.** [F06]. A cast sheet is one part's, with that part's meshes and radius.
- **Not depth arithmetic in a cast file.** [F01], [F04]. A `bingo` block no longer guesses where bone is.
- **Not the brow itself.** Rebuilding the brow's sheet on this key, mending the forehead strips, the creatures and Jobs are `briefs/skin-brow-cast-brief.md`.
- **No change to a mesh that writes no `cast`.** Every look stays as it is.

---

## Exit {#exit}

**An arc**, `skin-sheet-cast`. Its first steps, as raw material:

1. Read `Wrap.swift`, `Landing.swift`, `MeshRays.swift` and `FreeMeshes.swift`, and settle the open questions that reading settles.
2. The engine's cast of a grid of points onto placed sources with a bridge, tested by numbers in `Tests/LivenEngineTests/`: each point its depth off its sources within a twentieth of a px, none nearer.
3. The key on a mesh of rings in space, its refusals, the span and reach, the offset `fn`, and the cache.
4. A fixture: a sheet over two overlapping balls and a bar, cast and bridged, held by numbers and by "no pixel of a source inside the sheet's outline" from sixteen views, as `Fixtures/rings/` is held.
5. `docs/liven.md`, `./check-tests`, `./check-looks`.

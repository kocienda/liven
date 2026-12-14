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

**[B02a] The ray starts a written distance behind the point, and that distance is a measure of the key.** Settled by the engine's cast (`SheetCast` in `Sources/LivenEngine/SheetCast.swift`) and its numbers. The start is the written normal, not a center: on a bar 440 px long a sheet's own normals meet it leaning no less than 0.9 out of it and keep each column's rings within a half of their written spacing, where rays from a center at the bar's end meet the same places leaning under 0.1. How far behind the point the ray starts (`behind`, px) says how far in a point may move: an exit farther behind than that is not met, so a ray at a sheet's border cannot be pulled through the head to its far side. The key reads it beside the depths. A point whose ray meets nothing, or whose sheet has no way out there, is left as written and listed. One thing the numbers showed that a part must write for: a source thinner than the sheet's normals are true is missed (a bar 28 px across under a sheet whose normals lean 12° from 70 px off it), so a sheet is written facing what it covers.

**[B03] Hollows are spanned by a closing of the part's own radius.** A `bridge`, px, casts that much farther out and brings each point back by that much along the cast sheet's normal, as `Wrap`'s bridge closes a cover. The temple and the dip between the face and the braincase are spanned as flesh spans them. 0 follows the cover exactly.

**[B04] A point may be left as written.** The sheet's hidden stretch (a level ring's run through the head) and a border that is pinned to another part's edge must not move. The key takes the span of rows and of the round it applies to, and eases to the written surface over a reach at each end of the span, as `land`'s move eases down a column.

**[B05] Measures are added after the cast.** A part's fullness (a roll, a sunk temple) is an offset by place along the cast sheet's normal, given as a `fn` of the member's block sampled on the grid as `soften`'s map is. It is added after the closing and never takes a point nearer its meshes than their depths.

**[B03a]–[B05a] As the engine has them** (`SheetCast.Measures` and `SheetCast.Span`). The bridge closes the sheet itself, not the cover: the sheet is dilated by the ball along each point's own ray and each point brought back until it stands the radius from the dilated sheet, never below where the cast put it. A span is a run of rings and a run of points round, wrapping, with a reach at each of its four ends counted in rings and in points; a reach of 0 casts the span whole to that border, and with a reach the border itself stands as written. A point takes its span's share of the cast, of the bridge's lift and of its offset alike. An offset is walked in steps of half the least depth and stopped where it would first bring its point under a source's depth; a source written at depth 0 holds nothing, since nothing is nearer than 0.

**[B01a] The key as written.** `cast = [{ mesh = "<id>", depth = <px> }, …]`, as `wrap` writes its meshes, with its measures as keys beside it on the mesh: `behind` (px, required), `bridge` (px, 0), `cast_rows = [first, last]` and `cast_round = [first, count]` (rings and points round, by index, the whole grid where absent), `cast_reach = [first, last]` and `cast_round_reach = [first, last]` (rings and points at each end of the span, 0), and `cast_offset`, the name of a `fn name(round, along)` sampled on the mesh's own grid when its member is read. A span is written in the grid's own rings and points, not shares, so a point outside it is exactly a written one. `bridge` is taken by a mesh of rings in space only beside `cast`. A mesh that writes `cast` and `land` is cast first and its end rings landed on the cast grid. A point whose ray meets nothing stays as written and is not refused.

**[B06] The cast is worked once at load and kept.** It runs in `Scene.rootedMeshes`' second pass, where `land` and `wrap` run, is kept by `SurfaceCache` under a key of its measures and a digest of each source's placed triangles, and is worked across the cores. A skull that draws no cast sheet loads as it does today.

**[B07] Every free border may take a wall.** `rim` on a cast sheet hangs its wall from the first and last cast rows wherever they are free, so a part's border reads as flesh as deep as the flesh is ([F07]).

**[B07a] The free borders are the sheet's two end rings, and the wall hangs from them as cast.** Every ring of a mesh of rings in space is closed, so a row inside the sheet is never a free border whatever the span, and a border round a ring is no edge of the mesh. The cast grid is handed on as `LoftSpec.Free`'s points with its `rim`, so the wall at each end ring hangs from the ring where the cast put it, against the way the cast sheet faces there, and is toned by `hollow` as before. Nothing new was built for it; the keys test holds it.

---

## Open Questions {#open-questions}

- **The ray's start.** Settled, [B02a]: the written normal, from a distance behind the point the key gives.
- **A cast sheet as a host.** Settled: the cast grid is handed on as `LoftSpec.Free`'s points, and a relief, a carried region, a mark, a lock and a shell lie on a cast sheet unchanged. The fixture `Tests/LivenKitTests/Fixtures/sheet-cast/` holds each by numbers (`SheetCastFixtureTests`). The fixture's folder is `sheet-cast`, since `Fixtures/cast/` is the cast rig's contract.
- **The cost.** A sheet of 108 by 33 is about 3,500 rays against the forehead's meshes. `Wrap`'s reading at landing (23 meshes, 48 by 256) is in `notes/skin-run.md`; the arc measures this one and holds the skull with a brow within twice the skull with eyes alone. Measured, `liven timing --load` cold on a scratch copy of the skull, one person with `eye_bare` and `eye_skin`: eyes alone 456 ms wall and 521 ms of processor time; with the brow's sheet as written, no cast, 720 and 790; with that sheet cast onto `braincase` and `face` and bridged, 850 and 1,220. By the wall reading the load is 1.86 times the eyes alone, within twice; by processor time it is 2.3 times, over. The cast's own part is 130 ms wall: 75 reading its two sources again at a quarter px across the cores, as a wrap reads them (31,000 triangles), which is most of the processor time, 51 casting 3,564 rays, and the bridge 15.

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

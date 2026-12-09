<!-- tug-brief: 3e1b3fde -->
# Liven in depth: surfaces at the size they are drawn

**Purpose:** Round 1 of the head in depth found the engine short in three ways: curves on a member drawn large are faceted, lofts draw as stripes, and hair laid on a skull has no thickness. This arc mends the three so that round 2 can draw Jobs's hair and beard as real surfaces and take its workarounds out.

---

## Purpose {#purpose}

`notes/liven-method.md`, `#surfaces`, is the statement of this arc, written after the user reviewed round 1 of `spikes/head-in-depth/` (`06576de2`). The user, on that round: "very good 1st cut, but we still have a bunch of work to do." From the front the user found "the hair very flat" and "the curves very faceted"; turning, the collar and the neck drew as stripes, which the round worked round and did not explain.

The notes name three pieces and say how far each was understood: the facets' cause read from the code, the stripes' cause "not known at all", and the shell "new design, drawn from one hairdo". The notes ask that the stripes be reproduced and their cause found before anything is designed. That was done in the session this brief is written from, and it changes two of the three pieces. What was found is under Evidence, and where it differs from the notes the notes are corrected in the same turn.

The run's rule holds: engine work opens only when a round finds the engine short. This arc changes no file under `spikes/`.

---

## Evidence {#evidence}

**[F01] Both stripe cases reproduce.** The spike was copied outside the tree and its two workarounds removed, as the notes say how: `dnk0` set to `dnkb` so the neck runs down through `collar-rim`, and `hide = true` taken off the shape `collar`. Both drew as stripes at four headings. **(verified)**

**[F02] The collar's body draws broken with nothing else near it.** With the neck and `collar-rim` hidden, the shape `collar` alone drew as four separate discs with the ground between them. Changing only its `axis` changed the picture: the member's own axis gave four discs, a constant axis of the same slope gave eight serrated bands, and an axis with one z at both ends drew a whole tube but for its lowest rows. Its color, `lit` and rings made no difference. So the defect is in how a loft is made, not in how two surfaces are painted. **(verified)**

**[F03] A plain tube on a straight, tilted axis draws serrated.** A member of one mesh, `axis = [[0, -1.5, -7.7], [0, 1.5, -7.5]]` with two rings of about 14 by 20, draws with rows pinched at its ends. The same tube on an upright axis is clean. At the same slope with numbers exact in binary (`-7.75` to `-7.5`) it drew clean alone and serrated inside another tube, so exactness of the written numbers is not a reliable escape. Three collinear axis points serrate as two do. **(verified)**

**[F04] Nested lofts paint correctly when neither is broken.** A tube inside a wider, shorter tube, both on upright axes, paints as depth says at the heading tested: the outer in front where it covers the inner, the inner above and below it. An earlier test that seemed to show nested lofts painting through each other had the inner tube's front truly passing through the outer's wall, and proves nothing. So the first stripe case, the neck inside the rim, is the rim itself drawn broken (its axis is tilted from `-7.6` to `-7.5`) with the neck seen through the gaps. **(verified for one heading; the mechanism for the rim is inferred from F02 and F03)**

**[F05] The likely cause is `Loft.carried`.** Read in `Sources/LivenEngine/Loft.swift` and not yet proved by a fix. A ring's frame is carried along the axis by two reflections. The second reflects across `t1 - t`, the difference of two unit tangents; on a straight axis the two are equal but for rounding noise, each tangent being a central difference of the curve over `1e-6`. The guard is `c2 > 1e-20`, which noise of about `1e-9` passes, so the front is reflected across a direction that is noise and each row of the mesh is turned about the axis by an arbitrary angle. Rows turned against each other pinch into the discs of F02. An upright axis gives tangents that are exactly `(0, 1, 0)` and a difference of exactly zero, which is why it is clean. The first reflection, across `x1 - x0`, has a guard of the same kind and is exposed where a sample falls on a kept point. **(inferred; confirmed when the mend makes F02 and F03 draw whole)**

**[F06] Art over a mesh is cut at a fixed tolerance in the member's own px.** `Sources/LivenKit/Meshes.swift`, `artDrawn`: `TessellationCache.shared.fill(flat, rule: .winding, tolerance: 0.25)` and the same for the stroke. `head.toml` is written 47 px tall and drawn at 2400, about 51 times, so a curve may stand 12 px from its chord. The mouth, an arc, drew as four straight pieces. **(verified in the code; the picture is round 1's)**

**[F07] A slab's cut does not explain its facets.** `Sources/LivenEngine/Extrusion.swift`, `tolerance`: a four-thousandth of the path's larger side and no finer than 0.01 px. For a rim a few px across that is 0.01 px in the member's size, half a pixel at 51 times, which should not be seen. Round 1 wrote the glasses' rims as thirty-sided rings by hand to hide facets, so something else makes them: the wall's normals and the 30° crease rule, the path as the member wrote it, or the cut after all. Not measured. **(the number is verified; the cause is open)**

**[F08] A loft's own sampling is fixed whatever size it is drawn at.** `around` is 32 by default and `steps` 8. A ring 35 px across with 32 sides stands 0.084 px from its circle, about 4 px at 51 times; with 96 sides, half a pixel. In `head.toml` the skull writes `around = 96` and the nose and ears 24. A plain tube drawn at 2400 from a member 47 px tall showed a many-sided outline. The notes' piece 1 names art and slabs and not lofts. **(verified by arithmetic and one picture)**

**[F09] What exists for a shell to build on.** Read in `docs/liven.md` and `Meshes.swift`. Art over a lofted mesh is an outline at an `address`, combined by `clip` and `op` in its flat plane (`meshArtOutline`), cut flat and lifted onto the surface by `SurfaceArt` over a lattice of the host, a quarter px off it, and bent with its host. A lock is a loft re-made in the frame of its host's surface (`Loft.rooted(on:at:)`), hosts first (`Scene.rootedMeshes`). A mesh with a path `d` is a slab today and is refused `over` and `address`. **(verified)**

**[F10] The flat rig's hairdos and beards, read for what leaves the skull.** `spikes/target-frames/props/individual.toml`, the hair's comments. `short`, `side-part`, `crop`, `receding`, `forelock` and `tousled` are a mass on the skull with a hairline and a sweep. `balding` is bare on top with hair round the sides. `bob` and `long` have a fall below the jaw, `long` "down over the shoulders". `pony` and `bun` are drawn back smooth with a tail or a knot. `curly` and `curls` have a scalloped edge. The beards `short`, `close`, `full`, `goatee`, `mustache` and `curtain` lie on the jaw and lip; `stubble` is a light even shadow. **(read from the comments; the shapes themselves were not read one by one)**

---

## Decisions {#decisions}

**[B01] The stripes are mended in the loft's frame, first.** `Loft.carried` skips a reflection whose two tangents, or two points, agree to within rounding, by a relative tolerance and not `1e-20`. It is first because every fixture of the other two pieces is a loft. If the mend does not make F02 and F03 draw whole, F05 is wrong and the cause is looked for again before anything else is built; the piece does not leave the arc without the user's word.

**[B02] Nested lofts get a test and no mend.** F04 says they already paint by depth. The fixture still holds a loft inside a wider one and a short loft under a rim, on tilted axes with inexact numbers, at eight headings, with a test that reads pixels, since this is every garment at `#body`.

**[B03] The drawn size is the use's scale when the movie is read, in steps of two.** Art over a mesh is cut at 0.25 px of the picture, not of the member: its tolerance is 0.25 over the use's drawn scale, the scale rounded to a power of two so uses near in size share one cut through `SurfaceCache`. A camera that brings a use across a step cuts it again, as `PaintStore` already does for what it keeps by a scale step. A member drawn at its written size is cut as it is today.

**[B04] A loft is sampled by the same rule.** A written `around` or `steps` is a floor; the engine samples finer where the drawn size needs it, to the same 0.25 px of the picture, held to today's caps of 256 and 64. This goes past the notes' piece 1, on F08: the user's complaint was "the curves very faceted", and a head's outline is a loft's.

**[B05] A slab is measured before it is mended.** F07: its facets are reproduced on a fixture and their cause found, then mended where it is. If the cut is the cause after all, it takes B03's rule.

**[B06] A shell is a mesh with `over`, `address` and a path `d`.** The pairing is free today, since a slab refuses `over`, and it reads as what it is: a slab laid on a surface. `d` is written as art over a mesh is, x around and y down the axis about the address. `rise` takes the place of `thick`.

**[B07] The rise is one number, shaped by its edge and by swells.** `rise` in px. `edge` is `wall`, `round` or `taper`, and `lip` is the width it works over: a taper falls to nothing, as a hairline wants at the temple; a round is a cap's brim or a cuff; a wall is square. `swell` is a short list, each entry a place in the outline's own coordinates, a rise and a reach, for a crown or a wave. No number at each point of the outline and no formula at each vertex: both were weighed, and a list of swells is cheap, readable, and enough for the hairdos of F10.

**[B08] A shell's region takes holes and `op`.** As art does, so `balding` is one shell with a hole and a beard is still its band less the bare face.

**[B09] A shell hosts art and locks, by its host's addresses.** Art or a lock named `over` a shell lands on its raised surface at the address the host would give. So the hair's light is art on the hair, and a lock on a head of hair is rooted on the hair.

**[B10] A shell is painted and carried as a mesh.** Its own `color`, `tones`, `lit`, `shine` and shadow; it rides its host's bones and `press` as a lock does, and a `press` of its own is refused.

**[B11] What a shell carries.** From F10: the whole of `short`, `side-part`, `crop`, `receding`, `forelock` and `tousled`; `balding`; the cap of `bob`, `long`, `pony` and `bun`; the beards but `stubble`; a heavy brow; and at `#body` a cuff or a collar. Not a shell: a fall below the jaw, which has no host under it and is a mesh of its own; a tail or a knot, a loft rooted on the shell; a scalloped edge, locks on a shell; and `stubble`, a pattern, which is `#head-light`.

**[B12] One arc, in this order.** The frame, then the drawn size, then the shell. The notes allowed the stripes to leave for an arc of their own if their cause proved large; it proved small.

**[B13] Each piece is judged on a fixture of its own under `Tests/LivenKitTests/Fixtures/`.** No test, example or build step reads a spike. The mesh egg and the bent arm must draw as they do. `./check-looks` is the check that no look of an example or a posted Short has changed, and where B03 or B04 changes one by intent the reference is accepted with the reason said.

---

## Open Questions {#open-questions}

- **Is F05 the cause?** It is a reading of the code. The mend of B01 answers it on the first day.
- **What makes a slab facet?** F07. Answered by B05's measurement, which decides what that part of the arc writes.
- **Is the lift fine enough once the flat cut is?** `SurfaceArt` cuts each triangle by `edgeShare` of the host's own step and the outline by `outlineShare`. With a finer flat cut and a finer loft (B04) it may already follow; measured on the fixture at 10 times.
- **A `full` beard below the chin.** The skull's surface ends at the jaw's underside. Whether a shell can carry a full beard whole, or its lowest part is a mesh of its own, is found on the fixture.
- **What B04 costs.** A finer loft is more vertices in every member in depth drawn large. The cold load and the warm picture are read before and after on the fixture and on the Shape reel's car.

---

## Non-goals {#non-goals}

- **Cutting one mesh from another.** A shell does not cut its host: the skull is whole under the hair. That gap stays a gap.
- **Cast shade between meshes, and a pattern on a region.** Both are `#head-light`, specified by what round 2 still fakes.
- **Glass, a shine placed by the surface's curve, a limb as art, and a use's `opacity` fading it whole.** On the spike's list; each waits for a round to need it.
- **Any change under `spikes/`.** Round 2 takes the workarounds out of `head.toml` once this has landed.
- **A rise by formula at each vertex.** Rejected in B07.
- **A mend to how nested surfaces are painted.** F04: nothing is wrong there.

---

## Exit {#exit}

**An arc**, `liven-depth-surfaces`.

Its first steps, in the order they must land:

1. A fixture of tubes on tilted axes with inexact numbers, alone and nested, and a test that fails today; then the mend to `Loft.carried` (B01, B02).
2. A fixture of a small member drawn at 1 and 10 times, an arc and a disc as art on a loft, a default loft and a ring as a slab; the slab's facets found (B05); then the drawn-size rule for art and for lofts (B03, B04), with the cost read before and after.
3. The shell: its keys and refusals in `Meshes.swift`, its surface made in the engine beside `SurfaceArt`, its edge of three kinds and its swells, then art and locks over it (B06 to B10), on the mesh egg at eight headings and on a bent loft riding its joint.
4. `docs/liven.md`, "A member in depth", and `CLAUDE.md`'s entries for what changed.
5. The arc's reel, as each depth arc had one: a member written small and drawn large, before and after; a sleeve round an arm, before and after; and a head with a cap of hair, bare and shelled, turning.

After it, round 2 of `head-in-depth` draws Jobs's hair and beard on the shell.

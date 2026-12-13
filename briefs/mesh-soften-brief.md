<!-- tug-brief: 40df76b5 -->
# A mesh's tones worked from softened normals

**Purpose:** A mesh painted in flat tones draws every small bump of its surface as a hard-edged patch. On the eye's skin that has meant hours of tuning a formula to hide each patch. The painter should be able to ignore bumps below a stated size.

---

## Purpose {#purpose}

The user, 2026-12-13, stopping the eye band's second trial in its first step: "It seems that we are really struggling over these blotches as if we have to do all of this complex math and all of these vertices to make things come out exactly. That seems like a really tall order... Can we add in some kind of cleanup or culling pass rather than trying to get all of these vertices to line up perfectly?" And on the limit the briefs kept carrying: "every single time you bring up the topic of engine changes, I say that they're okay. So why are we tying our own hands as we're trying to do difficult work?... I want the simplest possible path to break the log jam here."

The blotches on the eye's band are not vertices out of line. They are tone edges, and the cleanup that fits is on the shading, not the geometry.

---

## Evidence {#evidence}

All of it is in the main checkout's ignored `scratch/`: the eye's band in `scratch/band1/` (pictures in `out/`), and a small band made to isolate the blotches in `scratch/blotch/` (`props/foldband.toml`, `shot.sh`, pictures in `out/`).

**[F01] A blotch is a tone edge.** A mesh is painted in `tones` flat tones, stepped by how each place on it faces the light (`docs/liven.md`, the four keys that say how the light falls on a mesh). The eye's band is closed and continuous; where it bumps or slopes by less than a millimetre, its normal crosses a step and the bump is drawn as a patch with a hard edge. **(verified, read in the reference and seen in every picture below)**

**[F02] Finer sampling does not remove a blotch.** The band at 96 by 33, 192 by 33, 96 by 65 and 192 by 65 written points, at `lid_hood` 0.6 and `lid_crease` 0.6 from the front: the patch at the fold's outer end keeps its place and size at all four, and only its ragged edge is smoother at the finer two. **(verified, `scratch/band1/out/t1-sheet.png`)**

**[F03] On a small band, only the fold makes the blotch.** `scratch/blotch/props/foldband.toml` is the eye band's construction on a flat plate: nine knots a column joined by a uniform Catmull-Rom, a folded upper profile mixed with a plain lower one, the fold tapered to nothing at the corners. Changed one at a time: no mixing of the two profiles, a round opening in place of a pointed one, smooth steps in place of clamps, twice the sampling, and no shortening of the columns at the corners each leave a dark streak outward of both corners. With no fold the band draws clean. **(verified, `scratch/blotch/out/a-sheet.png`)**

**[F04] The blotch at the fold's outer end is a real slope.** The fold's roof stands 2.8 mm off the lid's ball and comes down at its end. Bringing the fold in over a longer stretch (`ebft` 0.4, 0.7, 1), raising the crease more gently (`ebfp` 1.2, 2) and holding the fold whole to the corner (`ebfc`) each move the patch or smooth its edge, and none removes it; the gentler ones draw it as a smooth hollow about 3 mm across. **(verified, `scratch/band1/out/o-sheet.png`, `crop-sheet.png`, `crop-p-sheet.png`, `q-sheet.png`)**

**[F05] The shut lid's patches have named causes in the band's own terms.** The large patch above the inner half of the shut lid, and the dark dash by the inner corner open, go when the 4 mm the band stands off the face by the inner corner (`ebid`) is 0. The marks by the outer border go when the lid's fullness (`ebfu`) is 0. The thin marks along the line where the lids meet stay at every setting tried. **(verified, `scratch/band1/out/s-sheet.png`, `o-sheet.png`)**

**[F06] The engine already blends painted normals.** A lock's `meld` blends its painted normals toward its host's over a distance from its foot, and a mesh's `into` blends its grid normals toward a crossed loft's within a reach (`LoftSpec.Meld`, `Loft.joined`). A mesh's art is painted with the normal the loft's mesh is painted with there (`Loft.paintedNormal`). **(verified, read in `CLAUDE.md`'s account of `Sources/LivenEngine/`; the code itself not read this session)**

**[F07] `smooth = true` exists and was not tried.** It blends between the tones in place of a hard edge. Whether that alone makes the band's patches acceptable was not drawn. **(verified, that it exists and is untried)**

**[F08] A thinner fold toward its ends was written and not judged.** The last scratch edit (`ebtw`, `ebtm` in `scratch/band1/lets.txt`) was interrupted; six pictures `out/r0.png` to `r5.png` may exist and none was looked at. The band as it stood before this session's edits is `lets.trial2-start.txt` and `params.trial2-start.txt`. **(verified, that it is unjudged)**

---

## Decisions {#decisions}

**[B01] A mesh takes `soften`, a distance in px, and its tones are worked from normals smoothed over that distance on its own surface.** The geometry, the outline, depth and what hides what are untouched: only the normal the painter steps into tones changes. 0, the default, is today's picture byte for byte, so no look moves. The distance is in the member's px and scales with a use as `radius` and `rim` do, so one number means one size of bump at any drawn size.

**[B02] It is worked once when the mesh is made, on the mesh's own grid.** A lofted mesh is a regular grid round and along, so the smoothing is a weighted mean of each vertex's neighbors within the distance, measured on the surface, never across a fold to a part of the surface that only happens to be near in space. It is made again for each size step as the mesh is, and kept as the mesh is, so a warm frame costs nothing more.

*Settled as the pass was written, 2026-12-13.* The mean is worked round each row and then along each column, and runs before a lock's `meld` and a mesh's `into`, so each still meets its other surface exactly. A neighbor weighs by how near it stands and by how nearly it faces the vertex's own way, one facing a quarter turn or more away counting for nothing, so a part thinner than the distance keeps its roundness. A column is walked on across an end that closes at a point and stops at an open end. A softened host one of whose reliefs moves is smoothed again for the frame and its mesh made whole.

*Settled as the fixture was drawn, 2026-12-13.* The mean is taken over the surface's length and not its vertices: each step between two neighbors counts by its length, the last cut where it passes the distance. A grid lays its rows closer over a ring's bump or a relief, and a mean over vertices let those rows outweigh the plain stretch beside them, so a ridge 8 px long softened over 16 px still leaned the normals 12 px away by 6 degrees and more; weighed by length it leans them nowhere a tone can see. And art over a surface of rings alone is lifted from a lattice of the surface two pieces apart, which a ridge that short falls between, so the art lay under the ridge; the lattice is now checked against the surface at each cell's middle, as a relieved surface's is, and each place is worked out exactly where it strays.

**[B03] It covers every mesh lofted on a grid: from rings, bent through joints, wrapped, and written as rings in space.** The eye's band is the last kind and is what the key is for, and one rule for all four is simpler than a rule for one. A slab, which has creased edges by design, is refused the key.

*Settled as the key was read, 2026-12-13.* A mesh grown from another (a lock) carries the key: it is lofted from rings on a grid of its own, and its normals are that grid's, blended toward its host's by `meld`. A shell refuses it, in a sentence: its surface is its region cut by art's conforming cut, on no grid, and its normals are summed from its own triangles (`Shell` in `Sources/LivenEngine/SurfaceShell.swift`), so there is no grid distance to smooth over. A relief and a region take no paint and refuse it as no key of theirs.

**[B04] What is laid on a softened mesh is toned by the softened normal too.** Toned art takes the mesh's tones where it lies; a hollow's deeper tones and a hole's wall keep their own rule. A relief keeps its creased tone edges where it is not softened and loses them where it is: that is the key doing what it says, and the reference says so.

**[B05] `smooth = true` is drawn on the band first, before any code.** If the blended tones alone make the band's patches acceptable to the eye, the key is still built, since a blended patch is still a patch, but the picture says how much of the fault is the hard step and belongs in the report.

**[B06] The key is proved on the eye's band and on the small fold band, by pictures looked at.** Passed when, at one stated distance, the patches of [F04] and [F05] are gone from the front at `lid_hood` 0.6 and `lid_crease` 0.6 open, and shut at both creases, while the fold's own shadow line, the lid's edge and the lower lid's crease still read. If one distance cannot do both, the rule is changed to drop tone patches under a stated size and keep large ones, and the brief is told so in the same turn.

*Settled as the bands were drawn, 2026-12-13: not passed, and the rule was not changed.* Both bands were drawn at 0, 1, 2, 4, 8, 16 and 32 mm of `soften`. No distance does both: the lower lid's crease, 1 mm wide, is half gone at 4 mm and gone at 16, while the patch at the fold's outer end ([F04], about 4.5 mm and joined to the fold's own shadow) and the large patch above the shut lid's inner half ([F05], about 11 mm) still stand at 32. The fallback written above, to drop patches under a stated size and keep large ones, was not built, because it drops the small and keeps the large and here the faults are the large things and what must be kept is thin, so no size stands between them. The key stays as built: at 2 mm, the largest distance at which every line still reads, it clears the marks under 1.5 mm wide and cleans every patch's edge. The patches are the band's shape drawn truly, and `briefs/skin-eye-plain-brief.md` must answer them in the geometry and not count on `soften`. The sheets and what each shows are in the arc's `proof.md`.


*Settled on the user's word, 2026-12-13: the rule is changed, and one distance is no longer the bar.* The user: "Let's add a second distance. Let's add an entire map or an entire curve." `soften` may name a `fn` of the member's `bingo` block, `fn <name>(round, along)`, that gives the distance at each place, and each point is smoothed over its own. The eye's band was drawn with 96 mm everywhere but the middle of the lower lid between 1 and 3 eighths of the way along, where it is 1.5 mm: open at `lid_hood` 0.6 and `lid_crease` 0.6 the patches of [F04] are gone, the fold's shadow and the lid's edge read, and the lower lid's crease is one clean line; shut at both creases the patch of [F05] and every other patch of tone is gone. What still marks the shut eye is not tone and no smoothing reaches it: slivers in the band's `inside` color where the sheet folds over and shows its back, and a broken dark line where the two lids' edges do not meet. Those are faults of the band's shape, and a shut eye may not show them; `briefs/skin-eye-plain-brief.md` must close them in the geometry before the eye is passed.

**[B07] Engine changes are in scope here and wherever they are the simplest way through.** The user's word of 2026-12-13, quoted above. `./check-looks` and `./check-tests` are the checks; a look that moves with `soften` absent is a fault.

---

## Open Questions {#open-questions}

- **Whether one distance clears a 3 mm hollow and keeps the fold's line.** The fold's shadow is an overhang, a large turn of the normal over a short distance, and the hollow at its end is a small turn over a long one; a mean over a distance treats them alike only in part. [B06] says what happens if it cannot. Drawing it is what settles it.

---

## Non-goals {#non-goals}

- **Culling or moving vertices.** The surface is not wrong; the tones are harsh. Nothing of the geometry changes.
- **A pass over the finished picture that removes small patches by pixels.** It would differ from frame to frame as a thing turns, and the painter's tones are worked on the surface, where a patch's size is known.
- **The eye's other faults.** The line where the shut lids meet, the platform's strip and the views from the side are geometry and are `briefs/skin-eye-plain-brief.md`'s.
- **More tuning of the band's tapers to hide a patch.** Tried through [F04]; it moves patches and removes none.

---

## Exit {#exit}

**An arc**, `mesh-soften`. Its raw shape: the band drawn with `smooth = true` and looked at ([B05]); the key read on a mesh with its refusals; the smoothing worked on the grid when a mesh is made, for the four kinds of [B03], and carried to toned art; a small fixture with a bump below the distance and a fold above it, held by a test that reads the tones from the picture; the eye's band and the small fold band drawn with the key at several distances, every picture looked at, and one distance stated ([B06]); `docs/liven.md` and `CLAUDE.md` told of the key; `./check-looks` and `./check-tests` green with no look moved. `briefs/skin-eye-plain-brief.md` waits on it.

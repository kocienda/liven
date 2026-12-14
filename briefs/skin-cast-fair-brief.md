<!-- tug-brief: 72b69d2e -->
# A cast sheet that draws as smooth skin, at a cost the brow can pay

**Purpose:** The `cast` key landed by `skin-sheet-cast` (`d81db9fa`) sets a sheet down at the right depth by its numbers and draws badly: torn tone edges, stray blobs of shade and a lumpy surface on its own easy fixture, at a load cost over the bound its brief set. The brow cannot be built on it as it stands.

---

## Purpose {#purpose}

The user, on the audit's report that "the code does what the brief and the task list said": "a cop out. You *know* that the goal is high-quality rendering that will set us up for future work and excellent results. Well... are we there?" And on seeing the fixture drawn large: "This kinda fails in multiple ways across the broad range of goals for the arc," and "I have *no idea at all* what these images are supposed to be showing, so I can't say whether they are on track or not."

So three things are wrong. The sheet does not draw as smooth skin. It costs too much to load. And nothing in the tree shows the key on a shape a person can judge by looking, least of all on the skull it was built for.

This brief is the remedial work on the key, to land before `skin-brow-cast` (`briefs/skin-brow-cast-brief.md`).

---

## Evidence {#evidence}

**[F01] The fixture draws with torn tone edges and stray shade.** — `Tests/LivenKitTests/Fixtures/sheet-cast/props/cast-sheet.toml` (two crossing balls and a bar under a sheet of 64 points round by 21 rings) drawn at 480 px in eight views, upper row `bridge = 0`, lower row bridged, as `scratch/cast-judge/big.liven` into `scratch/cast-judge/big.png`. The shade down the bar is a wobbling streak with torn edges, there are loose blobs of shade low on the front and at the upper left, and the bar hardly reads as a bar. A correct result is a smooth figure-eight body with an even ridge down its front and one clean band of shade down the side away from the light. **(verified, by looking at the picture)**

**[F02] The bridge does not mend it.** — The bridged row of the same picture is calmer and blotched in the same places. **(verified)**

**[F03] `soften` hides the tears and leaves the lumps.** — The same sheet with `soften = 10` (`scratch/cast-judge/big-soft.png`): the torn edges round off, the blobs stay. The surface's points are uneven, not only its normals. **(verified)**

**[F04] Each point is set down alone, and a bicubic is run through the results.** — `SheetCast.cast` in `Sources/LivenEngine/SheetCast.swift` casts one ray a point to the farthest exit of the grown sources, accepts `Wrap.smoothed` or the triangles' answer point by point, and hands the grid to `LoftSpec.Free`, whose surface is a bicubic through every point. Where the outermost source changes between neighbors the cover has a crease the grid samples coarsely. I believe this, and the point-by-point choice between the smooth and the triangle answer, is the cause of [F01]; it is read from the code and not yet shown by an experiment. A cast of the same sheet at several times the density, compared point for point, would confirm it. **(code verified; cause inferred)**

**[F05] Nothing fairs the cast grid or checks it.** — No step after the cast smooths the grid, bounds its spacing or looks for crossed points. The bar test bounds ring spacing to 0.5 to 1.5 times on one convex bar. A wrap's tone edges are held within 1 px of a smooth curve by `WrapEdgeTests`; the cast has no such test, and its fixture is no look. **(verified)**

**[F06] The bridge closes the sheet's own coarse triangles.** — `closed()` dilates and erodes a `MeshRays` of the sheet at grid resolution along each point's ray, to a tolerance its own test sets at ±1.5 px. It cannot be smoother than the grid it starts from. **(verified)**

**[F07] A missed point stays where it was written.** — A ray that meets nothing leaves its point as written beside neighbors that moved, listed in `Result.missed` and never blended or refused, where `Wrap` blends a miss from its ring's neighbors and refuses above 5%. The landed brief's own stated limit is that a source thinner than the sheet's normals are true is missed (a 28 px bar under a sheet leaning 12° from 70 px), which is the brow's orbit rim and cheek arch. **(verified in code; no picture of a spike drawn)**

**[F08] The tests pass while the picture fails.** — `SheetCastTests`, `SheetCastMeasuresTests` and `SheetCastFixtureTests` hold each cast point its depth off its cover within 0.05 px, on balls and a bar. The "nothing shows through" count reads only cells of rings 1 to 15, leaving out the eased last rings and the first ring's line. All of it is green on the sheet of [F01]. **(verified)**

**[F09] The cost is in the method.** — Each cast reads its sources again at a quarter px, builds up to four `MeshRays` (the cover, the grown sheet, the dilated sheet, and a bare one a source for offsets), and walks each offset in up to 256 steps with a 40-step bisection. The implement stage's reading, `liven timing --load` cold on a scratch copy of the skull with two sources: eyes alone 456 ms wall and 521 ms processor; brow sheet cast and bridged 850 and 1,220, which is 2.3 times by processor against a bound of twice. Of the cast's own 130 ms wall, 75 was reading the two sources again (31,000 triangles), 51 casting 3,564 rays, 15 the bridge. **(the stage's reading; not measured again)**

**[F10] Cost grows with sources and with people.** — The brow will name more than two sources (braincase, face, orbit rims, cheek arches, temple fan, forehead strips), and each person or creature with other params is a cast of its own under `SheetCastKey`. Never measured past two sources. **(inferred from the key and the brow's brief)**

**[F11] The key has never been drawn on the skull.** — `reels/props/skull.toml` does not use `cast`; the reading of [F09] was a scratch copy that was not kept. No picture exists of a cast sheet on the forehead, the orbit or a creature's muzzle. **(verified)**

**[F12] The fixture cannot be judged by eye.** — It is an abstract shape with a brim and a flat cut that mean nothing to a reader who was not told; the user could not say whether its pictures were on track. **(the user's statement)**

---

## Decisions {#decisions}

**[B01] The key's interface stays.** `cast` with its sources and depths, `behind`, `cast_rows`, `cast_round`, `cast_reach`, `cast_round_reach` and `cast_offset` are how a cast file should say this, and the brow's brief is written against them. What changes is how the engine makes the sheet. `bridge` stays as a key and keeps its meaning to a writer, the size of hollow the sheet spans; [B03] changes how it is honored.

**[B02] The sheet is cast denser than it is written, and the written grid is fitted to that.** The cover is sampled finely enough that one point's choice of source cannot tear the surface, and each written point is placed from the dense answer about it. A written point whose own ray misses is placed from its neighborhood; a region that misses whole is a refusal that names it, as a wrap's is. This answers [F04] and [F07].

**[B03] The cast sheet is faired, with the cover as a floor.** After the cast the grid is relaxed toward a smooth sheet, never moving a point nearer a source than its depth, so the sheet spans creases by its own stiffness. The per-ray dilate and erode of [F06] goes. `bridge` sets how stiff the sheet is across a hollow. This answers [F01] to [F03]: the surface is made smooth, so `soften` is not needed to hide it.

**[B04] Smoothness is held by picture.** A tone-edge test on the cast sheet as `WrapEdgeTests` holds a wrap, each tone's edge read from the picture and held within 1 px of a smooth curve at two sizes. The show-through count takes in the eased rings and the borders. The fixture, drawn large, becomes a look in `Looks/looks.toml`. A numeric test that the grid neither crosses nor bunches. Depth within a twentieth of a px stays, as a floor: no point nearer than its depth; a point may now stand further off where the sheet spans.

**[B05] There is a fixture a person can judge at a glance, on the real skull.** A sheet on the plain person's forehead and one orbit, drawn beside the same bone bare, front, three-quarter and profile, large. It is carried forward from the skull's own files and not redrawn (the standing rule on approved work), it is a trial of the key and not the brow's skin, and it is looked at before the arc reports. The arc passes only if that picture reads as smooth skin over bone; a failed picture is reported as failed, never as a draft.

**[B06] The cover is made once for a set of sources and shared.** The sampled, placed, grown cover is kept by `SurfaceCache` under its sources and depths, so every cast, landing and wrap over the same sources takes it, and a cast builds no ray structure a neighbor already built. The offset's walk is replaced by something that costs in proportion to the points it moves.

**[B07] The bound is processor time, on the skull, with the brow's count of sources.** The skull with the [B05] sheet cast on every source the brow's brief names loads cold within twice the processor time of the skull with eyes alone, by `liven timing --load`, and the reading is written into this brief when taken. Wall time is not the measure (`check-tests`' rule on bounds). If the bound cannot be met the arc says by how much and why, and does not pass it on the wall reading.

**[B08] This lands before the brow.** `skin-brow-cast` waits on this arc. Its brief is read again once this lands, and changed where [B03] changes what `bridge` or a miss means to a cast file.

---

## Open Questions {#open-questions}

- **Which fairing.** A relaxation of the grid under a floor, a fit of a smooth surface to the dense cast, or a thin-plate energy are all candidates for [B03]. Which gives clean tone edges on the skull at an acceptable cost is settled by drawing them, on [B05]'s fixture, early in the arc.
- **How dense.** [B02]'s density trades smoothness against [B07]'s bound. Settled by the same pictures and readings.
- **Whether fairing alone is enough at a hard rim.** At the orbit's edge the skin must turn sharply and still read as skin. If a faired sheet rounds it too far or too little, the answer may be a measure a cast file sets by place. Not known until [B05] is drawn.

---

## Non-goals {#non-goals}

- **The brow's skin.** The forehead, temple and brow as approved work are `skin-brow-cast`'s. [B05]'s sheet is a trial.
- **The sheet when the parts under it move.** The cast is worked once at rest, as landed. Skin that follows a moving jaw or lid is carried by regions and is other work.
- **`soften` as the remedy.** Rejected by [F03]: it hides torn edges and leaves the lumps.
- **Pushing the burden back on the cast file.** "Write the sheet facing what it covers" was the landed answer to thin sources. A cast file should not need to know the engine's limits to get a smooth sheet.
- **A border wall round the sheet's sides.** Only the two end rings take a `rim`; the "paper edge" of a sheet's side border is real and is not this arc's.
- **Removing the key.** The interface is sound and the brow's brief depends on it.

---

## Exit {#exit}

**An arc**, `skin-cast-fair`, landing before `skin-brow-cast`. Its shape, roughly in order:

1. Draw the truth first: the fixture large as it stands, and the [B05] sheet on the skull as the landed key makes it, with the [B07] reading at the brow's source count. These are the before pictures and numbers, kept in `scratch/`.
2. The shared cover of [B06], with casts, landings and wraps taking it and every existing look and test unchanged.
3. The dense cast and fit of [B02], then the fairing of [B03], settled by pictures on both fixtures (the open questions are answered here, and written back into this brief).
4. The tests and the look of [B04], and the skull fixture of [B05] in the tree with its picture.
5. The reading of [B07], `docs/liven.md` and `CLAUDE.md` brought to what the key now does, and `briefs/skin-brow-cast-brief.md` read again per [B08].

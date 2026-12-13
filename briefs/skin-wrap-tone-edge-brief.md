<!-- tug-brief: b4e5e888 -->
# A wrap's tone edge drawn smooth

**Purpose:** A wrapped mesh draws its tone edges in steps and waves that the loft it wraps does not have, with or without a relief on it. On the skull's wrapped eye skin this is the fold's tail drawn in stair steps, and the hood trial cannot pass with it.

---

## Purpose {#purpose}

The eye's skin, step B1 of `notes/skin-run.md`, waits on a trial of the hooded lid (`notes/skin/eye.md`, sections 9 and 10). The skin is a wrapped host, as section 9 asks: it lies on the bone at the looked-up depths and on the lids at the corners. The trial's third round drew the fold's outer tail in stair steps, five or six of them, each a few px deep.

The arc `skin-relief-wall` (joined as `e92e6b35`) took that for a fault in how a pointed relief's fall is laid, and found it is not: on a loft the same relief's tone edge is within a px of a smooth curve. What steps is the wrap's own surface, and it steps where no relief lies. That arc left it as a finding for a brief of its own. This is that brief.

---

## Evidence {#evidence}

[F01] to [F03] are carried from the `skin-relief-wall` brief as it stood when the arc was joined (its [F05], [F09] and [F10]). They were established there by drawing, in scratch under `/tmp/hood3` and `/tmp/wall4`, and were not drawn again for this brief. [F04] to [F06] were read from the code for this brief, on main at `e92e6b35`. [F08] to [F12] were measured in the arc, in scratch, on the wrapped egg of `Tests/LivenKitTests/Fixtures/wrap-edges/` by the measures of `WrapEdgeTests`, with the engine unchanged but for a scratch switch on `Wrap.tolerance` that was taken out again.

**[F01] On a loft, a tone edge across a pointed taper relief is one curve.** The fixture egg's `point` relief, drawn alone by `Tests/LivenKitTests/Fixtures/relief-edges/pointed.liven` at 40 degrees: by the reader `ReliefEdgeTests` holds the crescent by, the dark tone's two edges stray 0.65 and 0.61 px from a smooth curve at 3,000 px and 0.57 and 0.52 px at 900. `testATonesEdgeAcrossAPointedReliefIsOneCurve` holds it. **(verified, by test)**

**[F02] On a wrap of the same egg, the same patch is drawn with waves, and the wrap's own tone edge steps where no relief lies.** A scratch copy of the fixture egg with its loft renamed `core` and `egg` made a wrap of it (`wrap = [ { mesh = "core", depth = 2 } ]`, `stations = 49`, `around = 128`, a grid of 296 by 184 at step 16), the reliefs left `over = "egg"`, drawn as `pointed.liven` draws it at 3,000 px. Both edges of the patch undulate, three or four waves along it, each some 60 px long and a few px deep, and its blunt end is a lump. Away from the relief, at the egg's limb, the wrap's dark tone has a sawtooth edge and a square step where the loft draws a clean band. **(verified by drawing, in the earlier arc)**

**[F03] Laying the wrap twice as close changes the waves and does not remove them.** The same wrap at `stations = 97`, `around = 256` (a grid of 370 by 238): the waves and steps change shape and stay. So the cause is not how few rings or radii the wrap has. **(verified by drawing, in the earlier arc)**

**[F04] The reader that holds a loft's tone edge passes the wrap's.** On the wrap of [F02] it reads 0.72 and 0.59 px at 3,000 and 0.64 and 0.77 at 900 (`/tmp/wall4/wrap-3000.txt`, `wrap-900.txt`), inside the 1 px bound, because it fits a curve in a window of 31 columns and a wave 60 px long fits inside that window. A test of a wrap's tone edge needs a reader that sees a wave that long. **(verified: the readings are on disk; why the reader passes is read from the test)**

**[F05] A wrap reads its sources as flat triangles at a fixed quarter px of the written size, whatever size it is drawn at.** `Scene.wrapPlaced` (`Sources/LivenKit/Wraps.swift`) samples each source within `Wrap.tolerance`, 0.25 px, and `Wrap.rings` (`Sources/LivenEngine/Wrap.swift`) casts each ring's rays against those triangles grown by the depth: `MeshRays` grows a triangle into the flat triangle moved out, a cylinder on each edge and a ball on each vertex. The result is cached under `WrapKey`, which holds no drawn step. So the cover a ray meets is flat over each source triangle and turns only in the strips along the triangle's edges, and it is the same cover at 240 px and at 3,000. The loft made from the rings is then sized for the picture as any loft is, so it draws that fixed cover ever more closely. **(verified by reading the code)**

**[F06] The loft joins the radii smoothly, so it adds no corner of its own.** A ring of radii is read between its samples by a Catmull-Rom cubic (`Loft.offset`, the `.radii` case), and the mesh's normals are worked from the surface that gives. **(verified by reading the code)**

**[F07] The likely cause is [F05]: a tone edge follows the source's facets.** A tone's edge is the line where the surface's facing crosses a threshold. On a cover that is flat across each source triangle the facing is constant there and changes across the edge strips, so the line runs along triangle edges and jumps between them: steps and a sawtooth. A sphere of radius 90 px held within 0.25 px has chords of about 13 px, which drawn 12.5 times larger at 3,000 px are 160 px; the wrap's rings then sample that cover and the cubic rounds each flat into a shallow wave, which fits waves tens of px long and a few deep. It also fits [F03]: closer rings follow the facets more faithfully and cannot remove them. **(an inference when written; confirmed by [F08] and [F09])**

**[F08] The waves shrink in step with the facets, so the facets are the cause.** The wrapped egg drawn with its source read at four tolerances, the wrap itself unchanged at 49 stations and 128 round. The limb is the lit tone's edge against a smooth curve; the pointed relief is the dark tone's two edges against the loft's own. All in px, against a bound of 1.0:

| Source read within | Source's grid round | Its triangles | Limb, 3,000 px | Limb, 900 px | Pointed, 3,000 px | Pointed, 900 px |
|---|---|---|---|---|---|---|
| 0.25 px (today) | 44 | 4,928 | 20.00 | 4.04 | 4.25, 3.86 | 0.50, 0.43 |
| 0.0625 px | 88 | 12,320 | 7.55 | 1.04 | 1.33, 1.66 | 0.16, 0.32 |
| 0.0156 px | 172 | 47,128 | 1.17 | 0.66 | 0.65, 0.49 | 0.15, 0.20 |
| 0.0039 px | 256, the cap | 130,560 | 0.99 | 0.57 | 0.56, 0.36 | 0.15, 0.16 |
| the loft itself | | | 0.76 | 0.58 | | |

At today's tolerance the limb's edge strays 0.57 px in a window of 31 lines, 7.29 in 61, 15.43 in 121 and 20.00 in 241: the wave is far longer than the window `ReliefEdgeTests` reads by, which is [F04] again. **(verified by measurement)**

**[F09] The fault is in the radii the rays give, and the normals are true to them.** The wrap's rings worked from the same source at each tolerance, against the rings worked from the finest source the engine makes (256 round), read by numbers from `Wrap.rings`:

| Source read within | Radii off, largest and rms | A ring's slope off, largest | The loft's normal off, largest | Normal off its own surface |
|---|---|---|---|---|
| 0.25 px | 0.284, 0.148 px | 2.67° | 3.72° | 0.03° |
| 0.0625 px | 0.106, 0.053 px | 0.64° | 0.89° | 0.02° |
| 0.0156 px | 0.025, 0.010 px | 0.21° | 0.27° | 0.02° |
| 0.0039 px | 0.008, 0.002 px | 0.01° | 0.04° | 0.02° |

The radii stand where they were asked to, within the quarter px. What is wrong is their slope: a ring of 128 rays over a source of 44 flat sides reads each side about three times, and its radii fall short of the smooth surface by 0.05, 0.24 and 0.25 px, over and over round the ring. That ripple of a quarter px tilts the surface by up to 3.7°. On a surface of radius 86.5 px drawn 12.5 times larger, one degree of normal moves a tone's edge 19 px, which is the 20 px read at the limb. The normals the loft lays are within 0.03° of the surface its radii make at every tolerance, so they add nothing: the loft draws faithfully a surface that is faceted. **(verified by measurement)**

**[F10] Reading the source within a quarter px of the picture, as a mesh is sampled for its drawn size, is not fine enough.** At 3,000 px the egg is drawn at step 16, whose quarter px is 0.0156 px of the written size: the limb reads 1.17 px there, over the bound. It passes only four times finer still, at 0.99 px, where the source's grid has reached its cap of 256 round and cannot be read finer. A tone's edge is set by the surface's slope, and a position tolerance in step with the picture does not hold the slope. **(verified by measurement)**

**[F11] What is left once the source is read finely is the wrap's own sampling.** With the source read within 0.0039 px and the wrap laid twice as close, 97 stations and 256 round, the limb reads 0.72 px at 3,000 and 0.53 at 900 and the pointed relief 0.52, 0.41 and 0.18, 0.13: the loft's own readings. So [F03] stands as written, closer rings cannot remove a source's facets, and once the facets are gone closer rings buy the rest. On this egg a wrap of 49 by 128 over an exactly read source reads about 0.99 px at 3,000, just inside the bound. **(verified by measurement)**

**[F12] A finer reading costs seconds a size on the skull's eye skin; today's costs under a fifth of a second once.** The scratch skull of the hood trial (`/tmp/hood3`, the repo's skull with `eye-skin-r` wrapped over ten meshes with a bridge), drawn 1,600 px tall, by `liven timing --load`, cold:

| Sources read within | Load, wall and processor | Its `build`, wall and processor |
|---|---|---|
| no skin | 251 ms, 270 ms | 62 ms, 110 ms |
| 0.25 px (today) | 409 ms, 641 ms | 249 ms, 483 ms |
| 0.0625 px | 672 ms, 1,299 ms | 514 ms, 1,143 ms |
| 0.0156 px | 1,327 ms, 3,028 ms | 1,171 ms, 2,874 ms |
| 0.0039 px | 2,213 ms, 4,546 ms | 2,053 ms, 4,389 ms |

A warm load is 87 to 102 ms in every row. The wrap costs 187 ms of `build` today, 1.1 s at the tolerance of [F10] that does not pass and 2.0 s at the one that does, and a reading in step with the drawn size would pay that again at every size step, since the kept rings would be one size's. On the fixture egg the cast alone takes 0.019 s of processor time today and 0.226 s at the finest. **(verified by measurement)**

---

## Decisions {#decisions}

**[B01] The wrap is the engine's to draw smooth, and the skull does not work round it.** Section 9 of `notes/skin/eye.md` makes the eye's skin a wrapped host, and the skin run's rule is that an engine gap is briefed and the step waits. Cutting the fold's tail short, as the trial showed nearly hides the steps, is a change to the eye's shape made to hide a fault, and the wrap's own tone edge steps with no relief on it at all.

**[B02] The cause is settled first, by measurement, before anything is mended.** [F07] is an inference. The arc's first act is the experiment it names, and a second that separates the two other places the fault could be: the radii the rays give (read a ring's radii and look for flats and kinks) and the normals laid from them. The mend follows what the experiments show. If [F07] is refuted the brief's later decisions are revisited in the arc and written back here.

**[B03] A wrap's tone edge is held to what a loft's is: within 1 px of a smooth curve, at 3,000 and at 900 px.** The comparison is the fixture egg wrapped at a small depth, which should draw as the egg itself draws. Two edges are held: the wrap's own tone band at the egg's limb, with no relief, and the tone edges across the pointed relief `over` the wrap. The reader is widened or a second measure added so a wave tens of px long fails it ([F04]); the test must fail on today's engine before the mend.

**[B04] If the cause is the facets, the mend is in what the wrap reads, not in smoothing what it gives.** A wrap must stay on its cover: `Wrap` promises that every place the bridge's ball touches stays on the cover and never inside it, and the skin's depths are looked-up tissue depths. Blurring the radii after the cast would pull the skin off the bone by an amount nobody wrote. The two honest mends are to read each source finer, in step with the size the wrap is drawn at, or to read a source that is a loft by its smooth surface in place of its triangles. Which of the two is the arc's to choose by cost; a wrap's cost on the skull is on record in `notes/skin-run.md` ("E2's readings at landing") and the choice is judged against it.

**[B05] No existing look changes unless a wrap in it is visibly smoother, and that is looked at and said.** `wrap-skin` is the one look that draws a wrap. `./check-looks` is run; a change to `wrap-skin` is accepted only after its reference, the new picture and the diff are looked at and the change is the tone edge alone.

**[B06] The mend is the second of [B04]'s two: a source that is a loft is read by its smooth surface.** Measured, the cause is the facets ([F08], [F09]), so [B04] stands and its choice is made by [F10] and [F12]: reading finer by drawn size does not pass at the tolerance a drawn size gives, cannot be made finer than the source's cap, and costs seconds at every size. Reading the smooth surface costs the cast it costs today and a short solve for each ray, once for every size, and the kept rings stay one wrap's for every size. The triangles still say where a ray leaves the cover. A ray that leaves a lofted source is then moved along itself onto that loft's own surface stood off by the depth, the surface the triangles were cut from, reliefs and all. The move is kept only where it stays within the tolerance the triangles were cut at; anywhere else, at a crease, where two sources' covers cross or in a hollow tighter than the depth, the cast's answer stands, so the wrap never leaves its cover by more than it does today. A shell and a slab are read as triangles, as now: a slab's faces are flat in truth, and a shell's facets are a gap this arc leaves and names. The bridge works on the rings as before. `WrapKey` carries whatever the reading needs for two wraps with equal keys to have equal rings. The fixture's wrap may be laid closer if the mended reading stands too near the bound ([F11]); the bound of [B03] does not move.

**[B07] As built: the reading, its fallback, and the two tests that moved.** `Wrap.smoothed` moves each ray's cast place onto its source's loft, and keeps the move only where the ray leans out of the surface by a cosine over 0.2, the place found stands the depth off the loft within a ten-thousandth of a px, and it lies within twice `Wrap.tolerance` of the cast's place, square to the surface; elsewhere the cast's answer stands. A ring that leaves a source past a crease, such as a flat cap's corner, is therefore still read by triangles. Mended, with the wrap as first written (49 stations, 128 round), the limb reads 0.90 px at 3,000 and 0.58 at 900 and the pointed relief 0.54, 0.45 and 0.15, 0.16, all inside the bound; the limb's 0.90 stood too near it, so the fixture's wrap is laid at 97 by 256, where [F11] read the loft's own numbers. `WrapFixtureTests` held that a skin lies on its sources, and at a depth stands that far off them, by the distance to the sources' triangles cut within a quarter px. The skin now lies on the surface those triangles were cut from, up to 0.29 px from them, so the same two guarantees are measured to the sources cut within a fiftieth of a px, at the same bounds of 0.25 px: the guarantee is the one it was, held against the truer surface.

**[B08] After the mend: the cost on the skull's eye skin is what it was, and `wrap-skin` changed where its skin lies on its sources.** The scratch skull of [F12], on the mended engine, three cold loads by `liven timing --load`: 413 to 419 ms of wall time and 642 to 647 ms of processor time, their `build` 252 to 254 ms and 485 to 490 ms, beside [F12]'s 409 and 641 ms, `build` 249 and 483 ms, before it. The same skull with no skin read 220 ms and 264 ms, `build` 62 and 108 ms. So the smooth reading adds about 3 ms to a wrap of ten meshes, once for every size. `./check-looks` on the mended engine: 91 looks, one differs, `wrap-skin`, and only in the first of its four pairs, the skin at depth 0 with no bridge. There the skin and its sources are one surface and the picture is which of the two wins each pixel. Before, the skin lay on the sources' triangles and lost nearly everywhere, the balls showing through in their own red and blue; now it lies on the smooth surface, up to a quarter px outside those triangles, so it wins everywhere but along the lines where the triangles touch that surface. The three pairs whose skin stands 4 px off drew within the check's tolerance of their references, their tone edges among them: at this size, 100 px a ball, the stepping [F01] describes is under what the check sees. This is not the change [B05] names, a tone edge alone. It is the change [B06] is: the skin moved onto the smooth surface, seen in the one pair where a quarter px decides the picture. [B05]'s purpose, that no wrap's look moves but by the mend and that this is looked at and said, is met, so the reference was accepted, after the reference, the new picture and the diff were looked at.

---

## Open Questions {#open-questions}

- **Whether the cause is the facets ([F07]) or something else in `Wrap`.** Settled: it is the facets, in the radii and not the normals ([F08], [F09]).
- **What a finer reading costs.** Settled: one to two seconds a size on the skull's eye skin ([F12]), and it decided [B04]'s choice in [B06].
- **Whether a shell's facets show on the skull.** A wrap still reads a shell as triangles ([B06]). The eye skin's sources in the trial are read as written in the scratch skull and were not sorted into lofts and shells here; if the trial's next round shows steps over a shell, that is a finding for a brief of its own.

---

## Non-goals {#non-goals}

- **The skull, the skin or the trial.** Nothing in `reels/props/skull.toml` changes here. The trial is run again after this lands.
- **How a relief's fall is laid.** [F01] holds on a loft; `Loft.creased` and the grid over a relief are not touched.
- **Smoothing a wrap's radii after the cast.** Rejected in [B04]: it moves the skin off its cover.
- **A wrap's bridge, poles and misses.** Nothing here changes how a hollow is spanned or an end is closed, except as the chosen mend's reading passes through them.
- **`meld`, `into` and toned art on a wrap.** A wrap takes neither `meld` nor `into` today, and that stands.

---

## Exit {#exit}

**An arc**, `skin-wrap-tone-edge`. It starts by wrapping the fixture egg in a fixture of its own and writing the test of [B03] so it fails today; then runs [B02]'s experiments and says what the cause is; then mends it as [B04] directs, or as the experiments direct if [F07] is refuted, writing that back into this brief; and ends with the test green, `./check-looks` as [B05] says, the wrap's load cost on the skull's eye skin read before and after, and `docs/liven.md` and `CLAUDE.md` saying what a wrap now reads.

<!-- tug-brief: b4e5e888 -->
# A wrap's tone edge drawn smooth

**Purpose:** A wrapped mesh draws its tone edges in steps and waves that the loft it wraps does not have, with or without a relief on it. On the skull's wrapped eye skin this is the fold's tail drawn in stair steps, and the hood trial cannot pass with it.

---

## Purpose {#purpose}

The eye's skin, step B1 of `notes/skin-run.md`, waits on a trial of the hooded lid (`notes/skin/eye.md`, sections 9 and 10). The skin is a wrapped host, as section 9 asks: it lies on the bone at the looked-up depths and on the lids at the corners. The trial's third round drew the fold's outer tail in stair steps, five or six of them, each a few px deep.

The arc `skin-relief-wall` (joined as `e92e6b35`) took that for a fault in how a pointed relief's fall is laid, and found it is not: on a loft the same relief's tone edge is within a px of a smooth curve. What steps is the wrap's own surface, and it steps where no relief lies. That arc left it as a finding for a brief of its own. This is that brief.

---

## Evidence {#evidence}

[F01] to [F03] are carried from the `skin-relief-wall` brief as it stood when the arc was joined (its [F05], [F09] and [F10]). They were established there by drawing, in scratch under `/tmp/hood3` and `/tmp/wall4`, and were not drawn again for this brief. [F04] to [F06] were read from the code for this brief, on main at `e92e6b35`.

**[F01] On a loft, a tone edge across a pointed taper relief is one curve.** The fixture egg's `point` relief, drawn alone by `Tests/LivenKitTests/Fixtures/relief-edges/pointed.liven` at 40 degrees: by the reader `ReliefEdgeTests` holds the crescent by, the dark tone's two edges stray 0.65 and 0.61 px from a smooth curve at 3,000 px and 0.57 and 0.52 px at 900. `testATonesEdgeAcrossAPointedReliefIsOneCurve` holds it. **(verified, by test)**

**[F02] On a wrap of the same egg, the same patch is drawn with waves, and the wrap's own tone edge steps where no relief lies.** A scratch copy of the fixture egg with its loft renamed `core` and `egg` made a wrap of it (`wrap = [ { mesh = "core", depth = 2 } ]`, `stations = 49`, `around = 128`, a grid of 296 by 184 at step 16), the reliefs left `over = "egg"`, drawn as `pointed.liven` draws it at 3,000 px. Both edges of the patch undulate, three or four waves along it, each some 60 px long and a few px deep, and its blunt end is a lump. Away from the relief, at the egg's limb, the wrap's dark tone has a sawtooth edge and a square step where the loft draws a clean band. **(verified by drawing, in the earlier arc)**

**[F03] Laying the wrap twice as close changes the waves and does not remove them.** The same wrap at `stations = 97`, `around = 256` (a grid of 370 by 238): the waves and steps change shape and stay. So the cause is not how few rings or radii the wrap has. **(verified by drawing, in the earlier arc)**

**[F04] The reader that holds a loft's tone edge passes the wrap's.** On the wrap of [F02] it reads 0.72 and 0.59 px at 3,000 and 0.64 and 0.77 at 900 (`/tmp/wall4/wrap-3000.txt`, `wrap-900.txt`), inside the 1 px bound, because it fits a curve in a window of 31 columns and a wave 60 px long fits inside that window. A test of a wrap's tone edge needs a reader that sees a wave that long. **(verified: the readings are on disk; why the reader passes is read from the test)**

**[F05] A wrap reads its sources as flat triangles at a fixed quarter px of the written size, whatever size it is drawn at.** `Scene.wrapPlaced` (`Sources/LivenKit/Wraps.swift`) samples each source within `Wrap.tolerance`, 0.25 px, and `Wrap.rings` (`Sources/LivenEngine/Wrap.swift`) casts each ring's rays against those triangles grown by the depth: `MeshRays` grows a triangle into the flat triangle moved out, a cylinder on each edge and a ball on each vertex. The result is cached under `WrapKey`, which holds no drawn step. So the cover a ray meets is flat over each source triangle and turns only in the strips along the triangle's edges, and it is the same cover at 240 px and at 3,000. The loft made from the rings is then sized for the picture as any loft is, so it draws that fixed cover ever more closely. **(verified by reading the code)**

**[F06] The loft joins the radii smoothly, so it adds no corner of its own.** A ring of radii is read between its samples by a Catmull-Rom cubic (`Loft.offset`, the `.radii` case), and the mesh's normals are worked from the surface that gives. **(verified by reading the code)**

**[F07] The likely cause is [F05]: a tone edge follows the source's facets.** A tone's edge is the line where the surface's facing crosses a threshold. On a cover that is flat across each source triangle the facing is constant there and changes across the edge strips, so the line runs along triangle edges and jumps between them: steps and a sawtooth. A sphere of radius 90 px held within 0.25 px has chords of about 13 px, which drawn 12.5 times larger at 3,000 px are 160 px; the wrap's rings then sample that cover and the cubic rounds each flat into a shallow wave, which fits waves tens of px long and a few deep. It also fits [F03]: closer rings follow the facets more faithfully and cannot remove them. **(inference, not measured. Wrapping a source sampled much finer than 0.25 px and drawing the same picture would confirm or refute it: if the waves shrink in step with the facets, this is the cause.)**

---

## Decisions {#decisions}

**[B01] The wrap is the engine's to draw smooth, and the skull does not work round it.** Section 9 of `notes/skin/eye.md` makes the eye's skin a wrapped host, and the skin run's rule is that an engine gap is briefed and the step waits. Cutting the fold's tail short, as the trial showed nearly hides the steps, is a change to the eye's shape made to hide a fault, and the wrap's own tone edge steps with no relief on it at all.

**[B02] The cause is settled first, by measurement, before anything is mended.** [F07] is an inference. The arc's first act is the experiment it names, and a second that separates the two other places the fault could be: the radii the rays give (read a ring's radii and look for flats and kinks) and the normals laid from them. The mend follows what the experiments show. If [F07] is refuted the brief's later decisions are revisited in the arc and written back here.

**[B03] A wrap's tone edge is held to what a loft's is: within 1 px of a smooth curve, at 3,000 and at 900 px.** The comparison is the fixture egg wrapped at a small depth, which should draw as the egg itself draws. Two edges are held: the wrap's own tone band at the egg's limb, with no relief, and the tone edges across the pointed relief `over` the wrap. The reader is widened or a second measure added so a wave tens of px long fails it ([F04]); the test must fail on today's engine before the mend.

**[B04] If the cause is the facets, the mend is in what the wrap reads, not in smoothing what it gives.** A wrap must stay on its cover: `Wrap` promises that every place the bridge's ball touches stays on the cover and never inside it, and the skin's depths are looked-up tissue depths. Blurring the radii after the cast would pull the skin off the bone by an amount nobody wrote. The two honest mends are to read each source finer, in step with the size the wrap is drawn at, or to read a source that is a loft by its smooth surface in place of its triangles. Which of the two is the arc's to choose by cost; a wrap's cost on the skull is on record in `notes/skin-run.md` ("E2's readings at landing") and the choice is judged against it.

**[B05] No existing look changes unless a wrap in it is visibly smoother, and that is looked at and said.** `wrap-skin` is the one look that draws a wrap. `./check-looks` is run; a change to `wrap-skin` is accepted only after its reference, the new picture and the diff are looked at and the change is the tone edge alone.

---

## Open Questions {#open-questions}

- **Whether the cause is the facets ([F07]) or something else in `Wrap`.** It cannot be settled by reading; [B02]'s experiments settle it, and they are the arc's first work.
- **What a finer reading costs.** A wrap's cast is rays against every source triangle, and its result is cached once for every size. Reading finer by drawn size makes the cache per size and the cast larger. Whether that is seconds or minutes on the skull's eye skin is not known, and it decides between [B04]'s two mends.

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

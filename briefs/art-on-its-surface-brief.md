<!-- tug-brief: 3b0c7997 -->
# Art shows only where its own surface shows

**Purpose:** Art laid on a surface (an iris on an eyeball) is painted through another surface that stands in front of it (a lowered eyelid), depending on how large the thing is drawn, how steeply the surface slopes and how deep the scene is. The engine should make this impossible, with nothing for a movie or a cast member to work around.

---

## Purpose {#purpose}

The user, on seeing an iris break through a lowered lid on the modeled people: "Why are we having these recurring problems with Z order? If an eyelid is down, nothing in the eyeball should show through. Why are we hacking this? This should be something built into the engine." And then: "Do the engine fix, and take into account any forward looking matters for the #skin work that is upcoming."

The next stage of the head, `#skin`, lays a skin surface closely over bone, muscle, the eyes and the lips, with art on several of those layers. Whatever rule the engine keeps here is the rule every one of those layers will lean on.

---

## Evidence {#evidence}

**[F01] The iris comes through a lowered lid, and whether it does depends on drawn size and on the person.** — On `reels/people-castings.liven` drawn through `Scripts/make-pose-sheets.sh people-expressions`, Lincoln's `laugh` shows ragged patches of iris on the upper lid in a 320 px cell and is clean in a 640 px cell; Jobs still breaks at 480 px; Mona Lisa at 480 px shows the iris whole above the slit; Monroe is clean at 320 px. The plain person's cells, drawn larger, never showed it. **(verified, by drawing each and zooming)**

**[F02] The lid is in front of the eye by geometry.** — In `reels/props/skull.toml` the eyeball is a lofted mesh of radius `eR`, a lid is a cap of a ball of radius `lR = 1.14 * eR` in a part that turns about the eye's middle, and the iris and pupil are flat art `over` the eyeball. The lid stands 14% of the eye's radius off the ball, about 1.5 px where the eye is 22 px across. **(verified, read)**

**[F03] The painter brings art forward of where it stands.** — `Sources/LivenEngine/PaintPicture.swift`, in `encode(_:mode:stencil:in:deep:shaded:)` at about line 1152: a surface drawn in mode `.onSurface` whose row has the `art` flag is drawn with `encoder.setDepthBias(MetalPainter.depthBias, slopeScale: MetalPainter.depthSlopeBias, clamp: 0)`, the constants 1024 and 2 (`Sources/LivenEngine/MetalPainter.swift`, about line 669). Depth is reversed, so a positive bias is nearer. The mode's depth state compares `greaterEqual` and writes no depth (`MetalPainter.swift`, about line 351). The bias is there so art wins against the surface it lies on, whose triangles are not its own; it is applied against every surface. **(verified, read)**

**[F04] Both terms of the bias are wrong in px, each in its own way.** — The slope term moves art forward by about twice the surface's slope, in px of the picture, so it beats a 1.5 px gap wherever the surface tilts more than about 35 degrees, whatever the drawn size. With `depthSlopeBias` set to 0 and `liven` rebuilt, Jobs's `laugh` at 480 px is clean and Mona Lisa's is still broken: the constant term is in units of the depth buffer, so its size in px grows with the distance from the camera's near plane to its far one, and the people's cells hold a very deep world (a whole figure, most of it hidden, at about 1,700 px times 5). The constant was put back after the experiment. **(verified, by the experiment)**

**[F05] Solid surfaces are settled before art is painted.** — `PaintPicture.joinSurfaces(from:)` puts a group's solid surfaces first, joined under one row where their rows are alike, and the rest, art among it, after in listed order. So when art is painted, the depth buffer already holds the nearest solid surface at every sample of its group. A faded surface is two draws, its depth first and then its color in mode `.onSurface` where it is nearest, by `greaterEqual` against its own depth. **(verified, read)**

**[F06] A surface drawn twice lands on the same depth.** — The shaders are compiled with `options.preserveInvariance = true` (`MetalPainter.swift`, about line 184) and `SurfaceRaster.position` is declared `[[position, invariant]]` (`Sources/LivenEngine/Shaders.swift`). The faded surface's two draws already depend on it. **(verified, read; that it holds across the plain, bent and carried vertex functions and a joined draw against a single one is inferred, and a test would confirm it)**

**[F07] The stencil has no spare bit.** — `MetalPainter.clipBits` is `0x7F`, the count of masks a mark is inside, and `shadowBit` is `0x80`. `clipMost` is 127. **(verified, read)**

**[F08] Where art is made, its host is in hand.** — `Scene.meshArtDrawn` (`Sources/LivenKit/Meshes.swift`, about line 1017) is given the host's `FormDrawn`, whose `surface` holds the host's mesh, its place in the world, its bones and its press, and the shell the art lies on where there is one. `Scene.meshOps` (about line 1196) makes the art's `SurfacePaint` with `art: true` and nothing that names the host. `slabArtDrawn` is the same for a slab's face. **(verified, read)**

**[F09] The model already carries three workarounds for this.** — In `reels/props/skull.toml`, written during the `#muscle-poses` round: `crn` flattens the cornea's relief as the upper lid comes down, `irsh` draws the iris as nothing once the lids meet, and `ppsq` squeezes the pupil into the opening. Each was written against a mark showing on a lid. That all three were this bias is believed and not tested: none has been taken out and drawn since the cause was found.

**[F10] Art already stands off its host.** — `SurfaceArt.lift` raises each art vertex a quarter px of the picture along the loft's normal and cuts the art so its triangles stray from the smooth surface by less than three quarters of that. The host's own triangles are within a quarter px of the smooth surface. So art and its host are within about half a px of each other along the normal, either way. **(verified, read from `CLAUDE.md`'s account of `SurfaceArt` and `Loft.sampling`; the bounds were not measured)**

---

## Decisions {#decisions}

**[B01] The rule: art is painted only at samples where the surface it lies on is itself the nearest surface.** This is the sentence a model can rely on, and it holds at every drawn size, slope and scene depth because it names no distance. A lid one hundredth of a px off the ball hides the iris under it. It rules out any fix that is a smaller or a better-shaped bias: a bias is a distance, and any distance is wrong for something drawn small enough or seen steeply enough ([F04]).

**[B02] Art names its host, and the painter asks the depth buffer whether that host is in front.** `SurfacePaint` gains the host an art lies on: its mesh and what places it (its row's place, bones, carriers and press are the art's own already, [F08]). Before a host's art is painted, the painter draws the host again with no color and no depth written, by `greaterEqual`, marking one stencil bit where it passes; the art is painted where the bit is set; the bit is cleared. The host lands on its own depth exactly ([F06]), so the mark is the set of samples where the host is the visible surface, and nothing is measured. This is chosen over an id buffer read in the fragment, which needs a second color attachment on every pipeline of the pass and a read of the target that not every Mac's GPU gives.

**[B03] The bit comes out of the masks' count.** `clipBits` becomes `0x3F` and `clipMost` 63, the freed bit the host's mark ([F07]). Sixty-three masks deep is far past anything a movie nests. A plan that nests more is refused as one past 127 is today.

**[B04] Art on a shell is covered by the shell and by the shell's host.** Art `over` a shell is lifted onto the host and stood off by the shell's height, and may reach past the shell's region onto the bare host. Its mark is the union of the two.

**[B05] The bias stays, and stops deciding anything between surfaces.** Inside the mark, art still has to win against its own host's triangles and lose where it lies on the host's far side, which is a body's thickness away. The present bias does both. With the mark in place it can no longer bring art in front of another surface, since the mark is only where the host is nearest. Whether the constants can then be simplified is for the arc to find by its tests, not a goal.

**[B06] The rule holds in a flat plan and under a camera alike, for art on a loft, on a shell, on a slab's face, bent, carried and pressed.** One rule with no kind left out, so `#skin` meets no case where it has to ask which path its art took.

**[B07] The arc proves it on a fixture of its own, by pixels.** A ball with a disc of art on it and a cap over the disc, the cap's standoff a param, drawn at several sizes, headings and scene depths, with a test that counts samples of the art's color inside the cap's outline and holds the count at zero, down to a standoff far under a px. It becomes a look. The people's sheets are not the proof: nothing a test reads is under `reels/`.

**[B08] The model's workarounds come out after the arc lands, in the skull's own thread.** `crn`, `irsh` and `ppsq` ([F09]) are each taken out and the eyes drawn; one that is still needed is kept and its real reason written beside it. This is not the arc's work: `reels/` is not the engine's, and the arc's check is its fixture.

**[B09] For `#skin`, the layers are surfaces and the rule is all a layer needs to know.** Skin laid over muscle hides the muscle's art; art on the skin shows on the skin; a lid over skin hides the skin's art under it. None of it depends on how far apart the layers stand.

---

## Open Questions {#open-questions}

- **Art under a faded surface.** A faded surface writes its depth, so under [B01] the art of what is beneath it is hidden while the surface beneath, painted earlier, shows through the fade. Should art show wherever its host's color shows, so a translucent skin shows the muscle with its marks? That needs the mark taken against the depth of opaque surfaces alone, or art painted in its host's place in the order. `#skin` may want a translucent skin over muscle as a way of looking at the fit, so this wants settling before the arc is walked rather than after.
- **What the second and third draw of a host cost.** A host with art is drawn three times, twice with no color. A head's hosts are large (a loft may reach 262,144 vertices). `liven timing` on a people casting, before and after, settles whether hosts need their marks shared across all their art in one pair of draws, which is the obvious first economy.

---

## Non-goals {#non-goals}

- **A clamp on the bias, or a bias worked in px.** Considered first: bound the push to a fraction of a px, or replace it with a push along the view ray sized by the slope. Rejected because any such number fails for a thing drawn small enough that its layers stand closer than the number ([B01]).
- **A larger lift for art.** It moves art off its surface at the silhouette, where it would show as a fringe, and is still a distance.
- **Clipping art to what covers it, in the model.** Tried on the iris as a band between the lids and taken out the same hour: it is the model describing the engine's job, and every new cover would need its own.
- **Two solid surfaces closer than their own cut.** Skin lying a fraction of a px over muscle will show the muscle through where the two surfaces' triangles cross, since each is cut within a quarter px of its smooth surface. That is a different matter from art and is not settled here; `#skin` meets it by not drawing what a skin wholly covers, or by a later brief if that does not serve.
- **Changing how surfaces are ordered or joined.** The rule sits on top of the present order ([F05]).

---

## Exit {#exit}

**An arc**, `art-on-its-surface`.

A shape to start from: the fixture and its failing pixel test first ([B07]), so the defect is on record in the engine's own tests at a standoff of a tenth of a px; then the host on `SurfacePaint` and its filling in `meshOps` for a loft, a shell and a slab ([B02], [B04]); then the stencil bit ([B03]) and the painter's mark, paint and clear around a host's art, with joined, bent, carried and pressed hosts each drawn by the vertex function they were first drawn by ([B06]); then `./check-looks` over every look, with the mesh, shell, relief, carried and reel looks the ones to read closely, and `liven timing` on a head for the cost. The first open question changes what the mark is taken against, so it is answered before the painter's part is written.

<!-- tug-brief: c21811bb -->
# A blink that costs what a carried lid costs

**Purpose:** A lid's skin that blinks needs its crease and its fold to flatten as it shuts, and a relief that moves in a frame costs about forty times what the lid's own motion costs on the kind of host an eye needs.

---

## Purpose {#purpose}

The eye's rule sheet, `notes/skin/eye.md`, step R1 of `notes/skin-run.md`, settles the lids' means by trial: the skin is written open, each lid is a region a part carries, and the crease and the fold above it are reliefs whose `frame.rise` falls as the lid shuts. The user's word on the sheet was "Let's plug all of the engine gaps." A trial of the whole eye found that the reliefs' motion, on a host that also holds the opening and the lids, takes a third to a half of a second a frame. Performance is the project's first rule, and a blink is the commonest motion a face makes.

---

## Evidence {#evidence}

Every reading is from one scratch member in `/tmp`, drawn nowhere in the tree: an egg lofted from rings, an open relief for the eye's opening (`open = true`, `rim`), two regions for the lids each with a `carrier` and the opening as its `seam`, a crease (an open-line relief of negative rise) and a fold (a region relief with `edge = "round"`), both with `frame.rise`. The movie is 1920 by 1080 with the member at 6.7 times its written size, so the host is drawn at step 8: 245,002 triangles and 258,948 vertices, against a cap of 262,144. Times are `liven timing` on the `.build/incremental` build, frames 5 to 12 of a blink.

**[F01] A frame in which only the lids' carriers move paints in 4 to 12 ms.** The same member with every `frame.rise` taken out, the `shut` param moving. **(verified)**

**[F02] With the crease's and the fold's `frame.rise` moving, a frame takes 300 to 560 ms, nearly all of it in `plan`.** Encode, GPU and readback together stay under 35 ms. **(verified)**

**[F03] The cost is not the rise.** With the two regions taken out and the opening kept, a frame takes about 100 to 115 ms. With the opening no longer `open` as well, 15 to 50 ms. So a moving relief on a plain host is cheap, the open relief adds about 90 ms a frame, and the carried regions about 250 to 400 ms more. **(verified)**

**[F04] One moving relief costs what two cost.** With the fold's `frame.rise` taken out and the crease's kept, frames take 370 to 450 ms. **(verified)**

**[F05] `Loft.risen` moves only the vertices a changed rise reaches.** `Sources/LivenEngine/Loft.swift:1411`: it lays the reached vertices over the base mesh's positions and normals and keeps the base's indices, addresses and `carried` shares. It falls back to `out.mesh()`, the whole mesh made again, when the base's vertex count is not the count a closed grid with its cap rings has. Whether an opened host fails that guard was not read out; [F03] is what it would look like if it did. **(read in the code; the fallback's part in the cost is inference)**

**[F06] Without the moving reliefs a shut lid is wrong.** The fold rides its carrier down whole and stands on the shut lid as a swollen lump, front and profile. With `frame.rise = pose * (1 - shut)` the lid shuts flat. So the reliefs must move. **(verified by drawing)**

**[F07] The eye alone takes the host to its vertex cap at a close size.** Five reliefs on one egg at step 8 give 258,948 vertices of 262,144. **(verified)**

---

## Decisions {#decisions}

**[B01] A frame in which a relief's rise moves, on a host with an open relief and carried regions, costs no more than a few times the frame in which only the carriers move.** The trial's member is the measure: [F01] against [F02], with a target of 30 ms or less for the frame of [F02] on the same build. The lids' means stand as the rule sheet has them; the engine is brought to the means, not the means cut to the engine.

**[B02] What a changed rise does not reach is not made again.** A relief whose rise changes moves vertices along their ringed normals and nothing else. The opening's cut, its rim, the carried shares and the mesh's indices are the written surface's unless the moving relief reaches the open relief's own edge or a region's edge, and are kept. Where it does reach them, only what it reaches is worked again.

**[B03] Nothing drawn changes.** A risen surface paints as it painted. `./check-looks` passes with no look accepted again, and the fixtures `relief-mouth` (`opening.liven`) and `carried` (`opening.liven`) draw what they drew.

**[B04] The cost is held by a test that bounds processor time, by the rule of `check-tests`.** A fixture of the trial's shape, an open relief, a carried region and a relief that moves, with a `cpuSeconds` bound set several times over what a frame takes alone, so the cost cannot grow back by its order.

---

## Open Questions {#open-questions}

- Where the 250 to 400 ms of [F03] is spent. The suspects are the fallback of [F05], `Loft.opened` run again for each risen surface, `Loft.carriedShares` worked again, and `Scene.risenSized` or `RisenKeep` (`Sources/LivenKit/Reliefs.swift:183`) keeping by the rises so that every frame of a moving rise is a miss. `liven timing --surfaces` and a profile of `plan` on the trial's member settle it.

---

## Non-goals {#non-goals}

- **A lid made without moving reliefs.** [F06] rules it out.
- **A shell for the lid.** A shell's rise has no `frame` key, and the rule sheet's first trial rejected it.
- **Raising the vertex cap.** [F07] is noted for the rule sheets, which keep each part on a host of its own; it is not this work.

---

## Exit {#exit}

An arc. It starts by rebuilding the trial's member as a fixture under `Tests/LivenKitTests/Fixtures/`, a movie whose one param shuts the lid, and reading where `plan` spends [F02]. Then it keeps the written surface's cut, shares and indices across a rise that does not reach them, per [B02], adds the test of [B04], and runs `./check-looks`.

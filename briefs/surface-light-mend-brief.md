<!-- tug-brief: 2b0f2d0a -->
# Mending the Lit reel's two faults

**Purpose:** The Lit reel, drawn from `main` once occlusion and surface shadows had landed, shows two faults: a black smudge on the occluded skull and hard stripes where the light grazes bone. It also draws its skin passages on a placeholder skin that is not the face being built. Each fault should be shown in numbers, mended where it is the engine's, and the reel given an honest subject.

---

## Purpose {#purpose}

On the reel's sheet the user saw the skull's skin and asked: "what is with this face? We threw a bag over a skull? WHY? We have a plan to do better than this, right?" Of the two faults pointed out beside it: "Let's figure out a remediation pass to address this."

Shared findings and decisions are in `briefs/naturalistic-surfaces-brief.md`. This brief mends what `briefs/surface-occlusion-brief.md` and `briefs/surface-shadow-brief.md` delivered.

---

## Evidence {#evidence}

**[F01] The reel's skin is the phase-1 placeholder.** — `reels/lit.liven` draws the skull with `with = { skin = 1, … }`, which shows `reels/props/skull.toml`'s `id = "skin"`, headed "THE SKIN (#skin, phase 1)… A bare skin: no nose, no lips, no lids". It is one loft from crown to chin, 64 round. The white patches on every skin passage are skull bone standing out through it. The skins that passed their gates, the eye (B1) and the brow (B2) in `docs/creatures.md` §4, are drawn by other params (`eye_skin` among them), which the reel never sets. **(verified, read)**

**[F02] The occlusion smudge.** — In the reel's Occlusion passage (`liven still reels/lit.liven --at 40`), the occluded head shows black, jagged patches at the outer rim of each eye socket, larger on the left, on bone that stands out through the skin. The lit head beside it has none. Crops are in `scratch/lit-show/`. **(verified, seen)**

**[F03] The smudge matches a cost `surface-occlusion` already named.** — That brief's [B06] reads a point buried inside a *closed* mesh as open, and accepts that "bone poking through the skull's skin, an open sheet, still darkens where the skin covers it". The phase-1 skin has its mouth slit and other openings cut, so it is open. Because a share belongs to a vertex, the darkness of covered bone vertices is blended across onto the visible bone beside them. That this is the whole cause is **inference**: it would be confirmed by the smudge vanishing when the bag is not drawn, and by reading the shares of the bone's vertices along the line where the skin crosses it.

**[F04] The grazing stripes.** — In the Shade passage (`--at 34`), the nasal bone shows hard alternating light and dark bands where the raking light meets it nearly edge-on. The socket and cheekbone on the far side go wholly dark, which is correct for bone the bag stands in front of. **(verified, seen)**

**[F05] The shadow read already leans with the light's angle.** — `surface_reached` in `Sources/LivenEngine/Shaders.swift` offsets the point along its normal by `lightNormalOffset` texels and toward the light by `lightBias + lean`, `lean` growing as the light grazes and held to 4, and fades the read out toward the terminator. **(verified, read)** The stripes on the nasal bone are therefore **not explained** by a missing bias. One likely cause is the classic shadow terminator fault: smooth vertex normals over a coarse, faceted surface make the lit side reach past where the flat faces themselves turn from the light, so the faces shade one another. This is unconfirmed: what the nasal bone's mesh is made of and how coarse it is were not read.

**[F06] The smudge is reproduced, and only where the bone stands through the skin at a shallow slant.** — The crossing fixture (`Tests/LivenKitTests/Fixtures/crossing/`) reads each ball vertex's open share against the skin, and along every edge that crosses the skin the share the painter blends where it crosses. With the ball half sunk, the line reads 0.652 at least and the ball's visible pixels are darkened by more than 90 of 765 at one pixel. With 15 px of the ball standing out at a shallow slant, as the skull's bone stands through the phase-1 skin, the blended share at the line falls to 0.184 beside an outer corner near 1 (0.816 darker), and 32 of the ball's pixels are darker than the same ball with no occlusion by more than 180 of 765, a jagged dark rim along the crossing. With no skin the ball is open everywhere. So [F03]'s cause holds: covered vertices just inside the skin are closed, and their share is blended across the crossing onto visible bone. **(verified, measured)**

**[F07] The stripes are not the terminator fault.** — The wedge fixture (`Tests/LivenKitTests/Fixtures/wedge/`) is a slab whose arc is eight flat facets shaded with shared normals, beside a smooth lofted tube of the same radius, under the Shade passage's light. Across the faceted wedge's lit side a row rises again by more than 6 of 765 nowhere. Across the smooth tube it rises again by more than 2 of 765 six to eight times a row, by more than 15 once in two rows of three, and its lit edge, which faces the light at 0.75, is dark for 21 to 23 px of a picture drawn at 2 in its lower rows. The fault is in the shadow read on a smooth surface, not in facets. **(verified, measured)**

**[F08] The nasal bone is a fine grid, and stripes without the skin.** — The nasal vault is a mesh of rings in space (`surface = "nasalvault"`, written `around = 48`, `stations = 48`), a ring of an outer arch and an inner arch back a bone's thickness under it, drawn in the Shade passage at step 4 on a grid of 256 by 240, 123,392 triangles (`liven timing --surfaces`). The ridge down the face's roof is a relief, `nasal-bones`, on the face's loft. The bare skull, drawn with no skin under the same light, still shows the vault's hard bands, and fine vertical streaks on the broad lit forehead. **(verified, read and seen)**

**[F09] The smudge is the engine's, and is mended where the shares are blended.** — At a crossing the hemisphere about the visible surface is cut by the sheet passing through it, so its true share at the line is what a cast from the line itself finds, which for bone standing through skin at a shallow slant is nearly open; the covered vertex beside it is closed and unseen, and only the blend between the two put its darkness on the visible side. So `Occlusion.mended` casts a share at each point where an edge of the surface passes through another source of its use, about the normal blended there, and where the blend at that point is darker, raises the edge's darker end until it meets it. No share is lowered, and a vertex with no edge through a sheet keeps its cast, so `surface-occlusion`'s rule stands: a point under an open sheet may be closed (the crossing fixture's deep inside reads 0.966). On the shallow row the least blended share at the line rose from 0.184 to 0.882, the most it falls below its outer corner from 0.816 to 0.118, and the ball's pixels darker than with no occlusion by more than 90 of 765 from 122 to 0; the half-sunk row, whose line is truly half closed, keeps its numbers. `CrossingFixtureTests` holds both. **(verified, measured)**

**[F10] The stripes were the shadow read's tent reaching the surface's own depth, and are mended there.** — The read was biased toward the light by half the tent's width times the lean, so the taps on the far half of the tent, where a surface leaning from the light stands deeper, met the surface itself: a smooth surface shaded itself in faint, shifting bands, and darker toward the terminator, where the lean grows. Each tap of the tent is now compared at the depth the surface's tangent plane stands at under that tap (`surface_reached`), the plane's slope read from the normal carried into the light's picture and held to a lean of 20, with room toward the light that grows with the tap's distance and the lean's square by a turn of 0.15 radians, which covers a surface whose facets part from its smooth normal by up to 7.5 degrees, as the wedge's do; each tap is held at the picture's far plane. The tent's width is the light's `soft`, as before, and a caster's shade still falls where and as wide as the caster stands, with a lit surface alone unstriped: `LightShadePictureTests` holds both. The tube's rows that rose again six to eight times now fall from their brightest to the terminator with no rise past 2 of 765, and so do the faceted wedge's. The tube's dark lit edge in rows 250 and 320 is the wedge's own shadow, cast across the gap: the tube drawn alone (`Fixtures/wedge/tube.liven`) is lit to its edge in every row. `WedgeFixtureTests` holds both. Drawn again under the Shade passage's light, the bare skull's forehead streaks are gone; its nasal vault still shows hard patches of light and dark, which this did not read. **(verified, measured; the vault seen, not read)**

---

## Decisions {#decisions}

**[B01] Each fault is reproduced on a small fixture and judged in numbers before anything is changed.** The reel is a picture of many things at once, and one seen fault may have two causes.
- **Occlusion:** a ball half sunk through an open skin, with a hole cut in it. Read the open share of each of the ball's vertices: covered, uncovered, and along the line where the skin crosses.
  The fixture draws the ball half sunk and again with 15 px standing out at a shallow slant, since only the second shows the smudge ([F06]).
- **Stripes:** a coarse, faceted wedge under a raking light. Count the bands across a face the light reaches.
  The fixture draws a smooth lofted tube beside the wedge, since the wedge shows no bands and the tube does ([F07]); the stripe mend is judged on the tube.

The fixtures go in `Tests/LivenKitTests/Fixtures/` beside the occlusion bowl.

**[B02] A visible surface must not be darkened by a covered neighbor's share.** The rule in `surface-occlusion` [B06] stays. A point under an open sheet may be closed. But a surface standing in the open should not take black from the vertex beside it across the line where it passes under the skin. If [F03]'s cause is confirmed and the fix is in the engine, it goes in. The likely place is where the shares are cast or blended, not a cap on darkness.

If the fixture shows the darkening is true to the model as written, the engine stays as it is and [B04] is the cure. The arc says which.

**[B03] Stripes on a lit surface where the light reaches it are mended in the shadow read.** The fixture comes first: it says whether this is the terminator fault [F05] or something else. Then the read is mended there, for example by testing against the flat face's offset rather than the smooth normal's, or by widening the lean where the vertex normal and the face disagree.

Under that fix:
- the edge stays as soft as the light's `soft` says;
- a surface the light truly does not reach stays dark;
- `LightShadeTests` and `LightShadePictureTests` still hold.

**[B04] The reel's skin passages draw the skin that passed, not the bag.** The Skin, Shade and Occlusion passages draw the skull with its eye and brow skins as passed (B1, B2), with the phase-1 skin off. Nothing in the reel shows a placeholder as if it were the face. The reel's own text says what is drawn. The Shade passage's Before still, `reels/stills/lit-shade-before.png`, is drawn again from `reels/before-lit-shade.liven` with the same subject. The reel is drawn again with `just reel lit`, and its look `reel-lit`, if it has one, is accepted afresh.

**[B05] Nothing in `reels/props/skull.toml` is changed to hide a fault.** Where a fault is the model's, the reel's subject answers it [B04]. The skull's skin is changed only by the parts chain.

---

## Open Questions {#open-questions}

- **Which params draw the passed eye and brow skins together on the skull without the bag.** `eye_skin` is one. Whether the brow's skin has its own switch, and whether the two stand without the phase-1 loft beneath them, is read from `reels/props/skull.toml` and `notes/skin/brow-readings.md` at the arc's start. Answered: `muscles = 2, eye_bare = 1, brow_skin = 1`, the setting the brow's gate was judged on (`eye_skin` is on by default), with `skin` left at 0; the two skins stand over the muscles and bone with nothing under them, and the rest of the face shows its muscles and bone as what it is.
- **What the nasal bone is made of.** Answered by [F08]: a mesh of rings in space on a fine grid; [F05]'s guess does not hold ([F07]).

---

## Non-goals {#non-goals}

- **A better face.** The face is made by the parts chain (`docs/creatures.md` §4: the nose on the cage, then J1 and on to W2). This arc only stops the reel from showing a placeholder as the face.
- **Occlusion that follows a moving part.** That limit stays as `surface-occlusion` [B05] accepted it.
- **Retiring the phase-1 skin.** It stays in the file until W2 retires the old head (Z1).

---

## Exit {#exit}

One arc, `surface-light-mend`, on the *Naturalistic surfaces* cycle beside `cage-mesh`, `gpu-morph` and `cage-join`. It waits on nothing. It should land before the nose's Design step, which is judged under this light.

First steps:
1. The two fixtures and their numbers [B01].
2. The occlusion mend, or the finding that it is the model's [B02].
3. The stripe mend [B03].
4. The reel's subject, redrawn and its look accepted [B04].

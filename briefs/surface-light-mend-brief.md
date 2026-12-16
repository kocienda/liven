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

---

## Decisions {#decisions}

**[B01] Each fault is reproduced on a small fixture and judged in numbers before anything is changed.** The reel is a picture of many things at once, and one seen fault may have two causes.
- **Occlusion:** a ball half sunk through an open skin, with a hole cut in it. Read the open share of each of the ball's vertices: covered, uncovered, and along the line where the skin crosses.
- **Stripes:** a coarse, faceted wedge under a raking light. Count the bands across a face the light reaches.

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

- **Which params draw the passed eye and brow skins together on the skull without the bag.** `eye_skin` is one. Whether the brow's skin has its own switch, and whether the two stand without the phase-1 loft beneath them, is read from `reels/props/skull.toml` and `notes/skin/brow-readings.md` at the arc's start.
- **What the nasal bone is made of.** A slab, a loft or a shell, and at what grid. This decides whether [F05]'s guess can hold.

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

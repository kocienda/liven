<!-- tug-brief: c151e7c9 -->
# A cage that shades into the surface it meets

**Purpose:** A nose made as a cage has to meet the face's skin, which is made another way. Where the two meet, their normals differ, and under smooth light that shows as a line. A cage should be able to shade into a surface it meets so its border shows no seam.

---

## Purpose {#purpose}

The user, on the join first being left out: "the joint between a cage and the loft skin, which the nose is going to need. Why is that still left out?" It was left out because not everything the nose will need at the join is known; the part that is known is this brief. Shared findings and decisions are in `briefs/naturalistic-surfaces-brief.md` ([B07], [B08]). This brief waits on `briefs/cage-mesh-brief.md`, and the nose's Design step waits on it.

---

## Evidence {#evidence}

**[F01] A loft can already shade into a loft it crosses.** — A mesh's `into` names a mesh it crosses, and its grid normals are blended toward that one's within `meld` px of where they cross (`LoftSpec.Join`, `Loft.joined`), the reach measured to the crossed surface's triangles (`Loft.nearest(to:on:)`). **(read from `CLAUDE.md`; the code was not read this session)**

**[F02] That join refuses the surfaces a face's skin is made of.** — "a mesh's `into` naming a wrap refused" and "a mesh's `into` naming a cast sheet refused". **(read from `CLAUDE.md`)**

**[F03] The skull's skin is several makings.** — `reels/props/skull.toml`: "THE SKIN ... ONE LOFT on an upright axis", and round the eye a still skin written as a surface function (`stillskin`), with the brow's skin lapping over it. **(verified, read: the file's comments at about lines 1145 to 1320; which of them the nose's border will meet was not worked out)**

**[F04] The engine can find the nearest place on any triangles.** — `MeshRays` gives a point's nearest distance over a set of triangles. **(verified: its `nearest` elements were read; that it returns the triangle as well as the distance was not checked)**

**[F05] Two of the join's three parts exist or are briefed.** — Setting a cage's border points down on the skin is `briefs/cage-mesh-brief.md` [B02]. Opening the skin under the nose is an open relief or a cut, which exist. Shading across the border is the part that is missing.

**[F06] A seam shows more under a lit finish.** — Under stepped tones two surfaces whose normals differ a little usually fall in the same tone. Under a smooth ramp any difference is a visible line. **(a judgment from how each finish works, not a picture)**

---

## Decisions {#decisions}

**[B01] A cage may name surfaces it shades into.** By their `id`, as a loft's `into` does. Within a reach of where the cage meets a named surface, the cage's painted normals are blended toward that surface's at the nearest place on it, fully at the meeting and not at all at the reach.

**[B02] It reads the other surface as made triangles.** Not as a loft's smooth spec. That is what lets it shade into a loft, a wrap, a cast sheet, a mesh of rings in space or another cage alike [F02] [F03], through the nearest place on the surface [F04] and the painted normal there.

**[B03] It moves no point.** Only normals change. Where the border stands is landing's job; if the border has a gap, that is a fault of the model's landing and is fixed there.

**[B04] It is worked at rest, once.** As a loft's join is: with every turn none, through the rest skeleton where the two are in different parts, and it then turns with the cage's part. A join across two parts that move apart is not this brief's.

**[B05] The blend goes one way.** The cage takes the other surface's normals at the border; the other surface is not changed. The loft family is frozen, and a cage is the newcomer that fits itself in. Two cages may each name the other, each going half way, if a later part needs it.

**[B06] Occlusion and cast shade need nothing here.** Both read every surface of the use together.

---

## Open Questions {#open-questions}

- **Whether normals are enough.** A border where the two surfaces meet at an angle will still show a crease in outline and in cast shade, however the normals are blended. The nose's Design is where that is found. If it needs the positions made tangent, that is a further brief, written then.
- **The reach's default.** A few px at the written size, settled on the fixture.

---

## Non-goals {#non-goals}

- **Welding two surfaces into one mesh.** A loft's grid and a cage's faces share no points.
- **Giving a loft an `into` that names a cage.** [B05].
- **Moving the whole face skin to a cage.** That happens part by part, as the direction brief's [B07] says, and would make most joins disappear.

---

## Exit {#exit}

An arc, `cage-join`. Its shape: the key and its refusals; the nearest place and painted normal on any made surface [B02]; the blend over the reach [B01]; its place in the load after both surfaces are made, at rest [B04]; a fixture, a cage patch landed on a lofted ball and on a wrapped one, under the lit finish, held by reading the picture: no step in brightness across the border beyond a stated amount with the join, a visible one without, no point of the cage moved, a warm load equal to a cold one.

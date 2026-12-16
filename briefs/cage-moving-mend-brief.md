<!-- tug-brief: 08154414 -->
# A moving cage keeps its occlusion and its join

**Purpose:** A cage whose points move in time loses two things a still cage has: the darkening where its member closes it in, and the shading into the mesh it meets. The nose's skin is exactly such a cage, so both must hold before the nose is built on it.

---

## Purpose {#purpose}

The audit of the Naturalistic surfaces cycle (`d60cf281`) found four defects in the work as landed. The user: "let's do a fix up arc for issues one through four."

Two of them stand in the nose's path. The nose's skin will be a cage that is joined to the face skin, darkened in its nostrils by occlusion, and moved by its muscles. Today a cage that moves is drawn without its occlusion, and one that moves by the GPU blend is drawn without its join as well. The other two are small: a refusal that contradicts the tissue materials, and a parts page that still describes the cage as it was before the join landed.

Shared findings and decisions are in `briefs/naturalistic-surfaces-brief.md`; the features mended are those of `briefs/surface-occlusion-brief.md`, `briefs/cage-join-brief.md` and `briefs/gpu-morph-brief.md`.

---

## Evidence {#evidence}

**[F01] A moving cage is drawn with no occlusion, blended or rebuilt.** — `Scene.sized` gives a lit mesh its open shares through `Scene.opened` (`Sources/LivenKit/Meshes.swift`, `sized`). In `formDrawn` (`Sources/LivenKit/Forms3.swift`, the `MeshShape` case) a cage with a `frame.points` then has its mesh replaced, by `found.morph.base` where it is blended and by `cage.mesh(step:points:)` where it is rebuilt; neither mesh went through `opened`, and neither `CageSurface.morph` nor `SurfaceCache.mesh(for:levels:shares:joining:)` carries an `openShare`. Drawn in `scratch/audit/`: the joined patch of `Tests/LivenKitTests/Fixtures/cage-join/` given `occlusion` and a `frame.points` that moves nothing; still and rebuilt pictures are byte-equal with occlusion 0 and differ with occlusion 1. **(verified: read and drawn)**

**[F02] A cage that is joined and blended is drawn with no join.** — The join is a pull on the mesh's normals, `CagePull.applied(to:)`, put on by `SurfaceCache.mesh(for:levels:shares:joining:)`. The blended path bakes its surface by `CageSurface.morph(base:shapes:shares:)`, which takes no joining, and `morph_vertex` in `Sources/LivenEngine/Shaders.swift` makes each normal again from the blended tangents or fan sum, so a pull on the base mesh's normals would be discarded even if it were there. Drawn in `scratch/audit/`: the same patch blended shows a hard border, and rebuilt (its formula given `+ 0 * t`) is shaded in as the still one is. `liven check` printed `morph: joined/ball-joined blended on the GPU, 1 shape` for the first and `rebuilt in each frame: it reads t or the clock` for the second. **(verified: read and drawn)**

**[F03] No test holds a cage that is both joined and moved, or both occluded and moved.** — `Tests/LivenKitTests/CageMorphTests.swift` and `Tests/LivenEngineTests/SurfaceMorphTests.swift` name no `into`, `meld` or `occlusion`; the `cage-join` fixture's patches have no `frame.points`. **(verified: grep)**

**[F04] The pull and the open shares are per vertex and belong to the cage at rest.** — `CagePull` is "worked from the cage's mesh at rest" and kept by arrangement, level and joining (`cagePull(for:levels:joining:)`); a cage's vertices and triangles at a level depend on its arrangement alone (`CageSurface`: "the indices are the same for any points"). So a value worked on the rest mesh at a level has a place on every mesh of that cage at that level, whatever its points do. **(verified: read)**

**[F05] `scatter` written without `scatter_color` is refused though the material gives a color.** — `MeshShape.Finish.init` (`Sources/LivenKit/LitFinish.swift`) throws "tints the terminator toward `scatter_color`: give the mesh one" where `scatter` is above 0 and no `scatter_color` is written. `Finish.scatters` gives `flesh`, `muscle`, `cartilage` and `bone` a color each, and its own comment says "A written `scatter` or `scatter_color` wins over its material's, each alone." The initializer does not know the mesh's material, which is resolved later (`Scene.litFinish` reads `actors[n].madeOf`). Reproduced: `liven check` on a `flesh` mesh with `finish = "lit"` and `scatter = 0.5` printed the refusal. **(verified: read and run)**

**[F06] `parts/tools.md` describes the cage as it was before the join, and says nothing of the lit finish.** — Its "What the skin may be" ends "What a cage cannot take yet: … and shading into another mesh across its border", which `cage-join` (`bd75cd2e`) made untrue. The page has no mention of `finish = "lit"`, `occlusion`, the shade one surface casts on another, or that a lit surface has no tones for `liven measure` to read. A part's step reads this page and not the reference whole. `parts/steps/design.md`'s list of what a cage cannot take does not name the join and is true as written. **(verified: read)**

---

## Decisions {#decisions}

**[B01] A moving cage keeps the occlusion it has at rest.** Its open shares are cast once, on the cage's surface at rest for the drawn step, as a still cage's are, and every mesh of that cage at that level carries them: the rebuilt mesh and the blend's base alike. This is the limit `briefs/surface-occlusion-brief.md` already accepted, "static while parts move", applied to the one surface it missed; by [F04] the shares have a place on each such mesh with no new cast. Casting again as the points move is ruled out: it is the per-frame cost the bake exists to avoid.

**[B02] A blended cage is pulled toward what it is joined to as a rebuilt one is.** The pull is one vector a vertex, worked at rest [F04]. The blend keeps it beside each vertex's rest frame and the vertex function applies it to the normal it has just made, before the carriers turn it, which is the order the rebuilt path has. `SurfaceMorph.normals(amounts:)`, the same blend on the CPU, does the same, so the two stay held equal. A cage with no join pays nothing it did not pay. Falling back to the rebuild for any joined cage is ruled out: the nose's skin is joined, and it is the cage the blend was built for.

**[B03] `scatter` alone is taken where the mesh's material gives a color.** The refusal is made where the material is known, when the movie is read, and only where neither the mesh nor its material gives a color to tint toward; it still names `scatter` and still says to give a `scatter_color`. What the mesh writes still wins over its material, each alone.

**[B04] The parts page says what a cage and a lit skin can do now.** `parts/tools.md` drops the join from what a cage cannot take and says how it is written (`into` and `meld`, at rest, moving no point); and it gains a short entry on the lit finish for a part's skin: `finish = "lit"`, `occlusion` and its reach, that surfaces shade one another under the scene's light with its `soft`, that a tissue's `material` sets its highlight and scatter, and that a lit surface has no tones, so `liven measure`'s tone readings do not apply to it. `CLAUDE.md` and `docs/liven.md` are changed where this arc changes what they say.

**[B05] One fixture holds all three together.** A cage that is joined, occluded and moved by a param, drawn still, blended and rebuilt. The blended and the rebuilt pictures are held alike by look, as `CageMorphTests` holds them today; at the amounts the still one stands at, both are held to it; and the join and the occlusion are each shown to be there by the same cage drawn without them. [F03] is the reason: each feature passed its own tests and the pair was never drawn.

---

## Open Questions {#open-questions}

- **Whether shares cast at rest read well on a nostril that flares.** [B01] keeps the shares of the cage at rest. If a shape opens or closes a hollow far enough that the rest's darkening looks wrong, the answer is shares baked per shape and blended, which is a brief of its own. The nose's rounds will show it; nothing here can.

---

## Non-goals {#non-goals}

- **Occlusion that follows motion.** A closing lid and an opening jaw keep their rest shares, as before.
- **The limits the audit listed and did not call defects.** Uniform subdivision, how `frame.points` is written, one depth picture for the light, lamps on lit surfaces. Each is its own decision.
- **Art, shells, reliefs, regions or locks on a cage.** Entry 8 of the cycle, unbriefed.
- **A change to any look.** No existing fixture or reel holds a moving cage that is joined or occluded, so no reference should move; one that does is a fault of this arc.

---

## Exit {#exit}

An arc, `cage-moving-mend`. Its shape: the fixture and its failing tests first [B05], which reproduce [F01] and [F02]; the rest shares carried onto a moving cage's meshes [B01]; the pull kept with the blend and applied in the vertex functions and on the CPU [B02]; the `scatter` refusal moved [B03], with its test; the parts page and the reference [B04]; then the tests and the looks.

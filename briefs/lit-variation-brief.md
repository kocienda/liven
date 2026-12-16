<!-- tug-brief: 84b37a01 -->
# Variation, sheen and wet in the lit finish

**Purpose:** A lit skull's bone, cartilage and muscle still read as shiny plastic, because every part is painted one flat color under one highlight. Give the lit finish a surface of its own: color that varies across it, a sheen at grazing angles, and a wet highlight, each by the material a thing is made of.

---

## Purpose {#purpose}

The user, looking at the lit skull and its muscles: "The lit examples on skulls and muscles make them look like they're made of shiny material, which of course, they're not. So, what material choices do we have that would make these human parts look more authentic?"

The answer was that a material alone cannot do it. The plastic look has four causes: every part is one flat color, muscle and cartilage have no scatter, there is one Blinn highlight, and the colors are an anatomy model's. Two cheap steps were taken first: tissue colors and materials tried on the skull with no engine change, then three tissue materials added to the engine with scatter by material. The rest, the real feature, is this brief: procedural color variation in the lit finish, with mottle for bone's pores and skin, and fiber streaks for muscle, and then a grazing sheen and a wet highlight.

---

## Evidence {#evidence}

**[F01] A material changes almost nothing on the lit skull.** The skull drawn at 900 px under a raking light, lit, with its bone `stone`, its cartilage `rubber` and its muscles `flesh` with a dark red scatter, beside the same with no material, differs only in the tightness of a highlight that is weak to begin with. Drawn from a scratch copy of `reels/props/skull.toml` that gives each tissue's meshes a `material` param (`scratch/materials/tissue-before.png`, `tissue-after.png`). **(verified)**

**[F02] Color moves the look more than material does.** The same drawing with the muscles desaturated to `#8e3b36`, the bone ivory `#ddd2b8` and the cartilage `#d6c9c2` reads less like a model and more like tissue than any material change did (`scratch/materials/tissue-palette.png`). It still reads as smooth, poured plastic. **(verified)**

**[F03] Tissue materials with scatter by material are in the tree, uncommitted, and help a little.** `bone`, `cartilage` and `muscle` were added to Neomod's materials (`Sources/LivenKit/Styles/neomod/style.toml`, sixteen now) with highlights in `MeshShape.Finish.highlights` and a new `MeshShape.Finish.scatters`, by which `flesh`, `muscle`, `cartilage` and `bone` scatter where a mesh writes no `scatter` (`Sources/LivenKit/LitFinish.swift`). `./check-tests` is green at 4,972 tests and `./check-looks` at 94 looks with none differing. On the skull (`scratch/materials/tissue-engine.png`) the cartilage warms at its terminator and the muscle reads wetter, and the flat single color still dominates. **(verified)**

**[F04] The lit fragment has one color per row and nothing that varies it.** `SurfaceRow` (`Sources/LivenEngine/Shaders.swift`) carries one `color`. Under the lit flag the fragment lights it by a wrapped diffuse term, the sky, one Blinn highlight from `highlight` (size and strength) and the scatter. The toned finish's `pattern` (stripes, bands, checks) is set aside under the lit finish, where its first color stands in for the color. **(verified, read from the code)**

**[F05] The raster carries the world position and the loft address, not the surface's own position.** `SurfaceRaster` has `world`, read by the lit finish alone, and `address` (along as a share, around in degrees), which is zero off a loft: a cage's vertices have address zero (`CageSurface.swift`), and so do a slab's. Noise read from `world` would swim as the thing moves or bends; noise read from `address` has no meaning on a cage or a slab. The vertex functions do have the vertex's own position before its bones, its morph and its press. **(verified, read from the code)**

**[F06] The painter has no texture path for a surface's color, and nothing may be fetched to build.** A surface is painted from its row and its vertices alone. A procedural function evaluated in the fragment is the only way to vary its color that needs no new pipeline and no asset. **(verified for the painter; the no-fetch rule is the project's)**

---

## Decisions {#decisions}

**[B01] Variation is procedural noise evaluated in the fragment shader, with no texture.** A three-dimensional gradient or value noise of at most three octaves, written in the shader text beside `lit_banded`. It follows from [F06], and it keeps every picture drawable alone from the movie and its time, as the rule on frames asks.

**[B02] The noise is read in the surface's own space at rest, so it sticks to the surface.** The vertex functions pass the vertex's position before its bones, its morph and its press through the raster, and the fragment reads the noise there. A bent arm, a morphing cage and a pressed egg carry their mottle with them, and a turning or travelling use never swims through it ([F05]). The noise's size is written in px of the member's own space, so a use's scale and drawn size carry it as they carry `rim` and `hollow`. Each surface is seeded by its shape, as `Scene.wobbleSeed` seeds wobble, so two meshes of one color do not wear the same pattern.

**[B03] Two kinds of variation: `mottle` and `grain`.** `mottle` (0 to 1) is blotches of `mottle_size` px, darkening and lightening the color around itself in OKLab, for bone's pores, skin and stone. `grain` (0 to 1) is streaks stretched `grain_size` px long along the surface's own axis and narrow across it, for muscle fibers and wood. Both change the color before it is lit, in linear light, so the variation is lit, shaded, banded by `bands` and scattered exactly as the color is.

**[B04] A grain needs a direction, which a loft has and a cage does not.** On a loft the grain runs along the axis, read from the address's tangent. On a mesh with no axis (a cage, a slab, a mesh of rings in space) a `grain` is refused with the reason, unless the mesh writes `grain_way`, a direction in its member's space. This keeps [F05]'s zero address from drawing a grain with no meaning.

**[B05] A grazing `sheen`: light at the silhouette, for velvet, cloth and the fine hair on skin.** `sheen` (0 to 1) adds light where the surface turns edge-on to the eye, by a power of one less the normal's dot with the way to the eye, tinted toward `sheen_color` (white where it writes none), on the side the light reaches. It is a term of its own after the diffuse term, and it is banded with the light.

**[B06] A `wet` highlight: a second, tight lobe over the broad one.** `wet` (0 to 1) adds a small, bright Blinn lobe over the material's own highlight, for a film of water on muscle, a lip, an eye or cartilage. Its size is fixed narrow, and its strength is the written amount. With `wet` 0 the highlight is the one there is today.

**[B07] Each new key, where a mesh writes none, is its material's, and most materials have none.** A table beside `highlights` and `scatters` gives `bone` a mottle, `muscle` a grain and a wet highlight, `flesh` a faint mottle and a faint sheen, `cartilage` a faint mottle and a wet highlight, `cloth` a sheen, `stone` a mottle and `wood` a grain. A written key wins, 0 among it, as `scatter` does. Every material outside the table, and a thing made of none, draws exactly as today, so no posted Short and no look changes. The numbers are set by eye on the lit skull and the Lit reel, as the tissues' highlights were.

**[B08] Art laid over a lit mesh takes no variation of its own.** Art is its own paint: a mark keeps its color whole, as it keeps it whole over a `pattern`. Variation over art is a later call, if a picture asks for it.

**[B09] The new keys are keys of the lit finish alone.** They join `Finish.keys`, set aside under the toned finish as the other lit keys are, so a member may offer both finishes by one param. Each takes a field in the Property Inspector beside the bands, and `docs/liven.md`'s lit finish paragraph says each key, its default by material and its range.

**[B10] What it costs is measured, not assumed.** A surface whose variation, sheen and wet are all 0 pays one branch on a value that is uniform across its row. `liven timing` on the Lit reel and on the skull is read before and after, and the arc reports what a frame costs.

---

## Open Questions {#open-questions}

- **Which noise, and how many octaves, read as bone and as muscle at 900 px and at 240 px?** Gradient noise against value noise, and two octaves against three, is settled by drawing the skull at both sizes, by eye.
- **Does `grain` read along a loft's axis everywhere the skull's muscles have one, or do some muscles' fibers run across their lofts?** If some do, `grain_way` on a loft, or a turn of the grain about the normal, is needed. Settled by drawing the masseter, the temporalis and the orbicularis oris lit.

---

## Non-goals {#non-goals}

- **A texture or image pipeline for surfaces.** Rejected: [F06]. Procedural noise needs none, and nothing is fetched to build.
- **Retuning the skull itself.** Giving `reels/props/skull.toml`'s tissues their materials, keys and colors is creature work, done by the parts chain or a quest on the skull ([F01] and [F02] were drawn from a scratch copy for that reason). This arc gives the engine the means and proves it on a fixture and the Lit reel.
- **A much larger material library.** Agreed with the user as a to-do for afterwards, and recorded on the cycle as an unbriefed entry this brief promises: many more materials (more tissues, fabrics, metals, woods, stones, liquids), each with physics numbers and lit-finish numbers. It is a table's worth of work per material, best done once the keys this brief adds exist to be given.
- **Subsurface light that passes through a thin part**, such as an ear lit from behind. The scatter at the terminator stands in for it for now.

---

## Exit {#exit}

**An arc**, `lit-variation`. Its first steps, in order:

1. Carry the vertex's own position at rest through the raster to the lit fragment, and add the noise function to the shader text ([B01], [B02]).
2. `mottle` and `grain` with their sizes, `grain_way`, the refusal of a grain with no direction, and the material table, read in `LitFinish.swift` and carried in `SurfacePaint.Lit` to the row ([B03], [B04], [B07]).
3. `sheen` and `wet` ([B05], [B06]).
4. A fixture that holds each term by reading pixels: a lit tube whose mottle and grain move with it under a bend and a turn, a sheen brightest at the silhouette, and a wet lobe smaller than the broad one. Then the keys' tests, the inspector's fields and the docs ([B09]).
5. `./check-looks` with none differing, and `liven timing` before and after ([B10]). The Lit reel gains a passage of each term, Before beside After.

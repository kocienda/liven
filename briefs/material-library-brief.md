<!-- tug-brief: 73ec1799 -->
# A library of materials, as data

**Purpose:** Liven's materials are sixteen, and half of what a material is (how it looks lit) is compiled into Swift tables. Make materials data, one table each, written in families, and give Neomod a library of 72 more, as the `materials-library` spike drew them.

---

## Purpose {#purpose}

`briefs/lit-variation-brief.md` promised this as a to-do for afterwards: "many more materials (more tissues, fabrics, metals, woods, stones, liquids), each with physics numbers and lit-finish numbers… best done once the keys this brief adds exist to be given." That arc has landed.

The user settled how it is done, in the user's words:

- **Data, not code.** "They should move into a tabular format so that we're not compiling these things into the source code files themselves. They should be data. Materials are data."
- **For Neomod.** "I think we make these data available to Neomod."
- **Families.** "We need a good naming scheme so that we can expand and improve this over time." A material names its family and takes every number it leaves out from the family's table: "Sure! That sounds great."
- **The list as drawn.** Of the spike's 72: "These are excellent for now. We go with it. We'll be adding as we go." And after round 2: "Let's go with these!"
- **The register.** "Liven and the Neomod style do not strive for exact realism, but exist in a world of caricature."

---

## Evidence {#evidence}

**[F01] A material is split across two places today.** Its physics, `bounce`, `friction`, `give`, `ring` and `weight`, is data: `[material.<name>]` tables in `Sources/LivenKit/Styles/neomod/style.toml`, read by `Material.read` (`Sources/LivenKit/Materials.swift`), refusing any other key, and lent to every style by `Style.underlayMaterials`. Its look under the lit finish is four Swift tables keyed by its name in `MeshShape.Finish` (`Sources/LivenKit/LitFinish.swift`): `highlights` (size and strength, `plain` for a name not in it), `scatters` (amount and color), `variations` (mottle, grain and their sizes) and `glosses` (sheen, wet). A movie or a style can write a material's physics and cannot write its look. **(verified, read from the code)**

**[F02] Sixteen materials exist, and only `reels/styles/head.toml` writes material tables besides Neomod.** The sixteen: metal, glass, stone, plastic, wood, paper, cloth, rubber, flesh, bone, cartilage, muscle, leaf, clay, jelly, air. The Tooled preset writes none. **(verified, by grep)**

**[F03] Seventy-two materials, each a row of lit numbers, read as their materials in Neomod's caricature.** The spike `spikes/materials-library/` drew each on a lit ball, in six families of twelve: tissues, fabrics, metals, woods and stones, liquids and glass, ceramics and plastics. Each row is a color, a highlight's strength and size, a scatter and its color, an opacity, a mottle and its size, a grain and its size, a sheen and its color, and a wet highlight, handed to the ball by params from the movie's `[data] mats`. Round 2, after `lit-variation` landed, is in `out/r2/full/`, and its findings in the spike's `notes.md`. The user approved the list and its numbers. **(verified, drawn and looked at)**

**[F04] Two families fall short in ways no number fixes.** Gold, brass, copper, chrome and silver are colored plastic, because the highlight is always white and nothing is reflected. Water and glass are smoked plastic, because opacity shows what is behind them unbent. Marble wants veins, wood rings and knots, and denim and canvas a weave, which mottle and grain cannot draw. **(verified, drawn; notes.md, Round 2)**

**[F05] The spike's sizes are in px of a 120 px member.** `mottle_size` and `grain_size` are in px of the member's own space ([B02] of `briefs/lit-variation-brief.md`), and the spike's ball is 120 px tall, as the engine's own table is for the skull's tissues. So a size in the library means one thing on a member drawn 120 px tall and twice as fine on one written 240 px tall. **(verified, read from the code)**

**[F06] The inspector's Material pop-up lists every material by name, flat.** `ShapeFields.materials(in:)` (`Sources/LivenAppCore/ShapeFields.swift`) reads the style's names. At some eighty names, the sixteen and the spike's 72 less the seven they share, a flat list stops being usable. **(verified, read from the code)**

---

## Decisions {#decisions}

**[B01] A material is one table of data holding everything it is.** `[material.<name>]` takes, beside its five physics numbers, the lit finish's look keys: `highlight`, `highlight_size`, `scatter`, `scatter_color`, `mottle`, `mottle_size`, `grain`, `grain_size`, `sheen`, `sheen_color` and `wet`, with the same meanings and ranges as on a mesh. A key a table does not take is still refused, naming the file and the key. This is the user's rule that materials are data ([F01]).

**[B02] A material may carry `color` and `opacity`, which a lit mesh takes where it writes none.** The spike's materials are their colors as much as their numbers ([F03]), so `material = "oak"` on a lit mesh draws oak with nothing else written. The mesh's own key wins, as every key does. Only the lit finish takes them: a toned mesh and every flat kind draw as today, so no existing movie changes.

**[B03] A material may name its family with `like`, and takes every key it leaves out from it.** `[material.oak]` writes `like = "wood"` and what makes it oak. A key is found on the material, then on its family, then on that one's family, and last at the neutral value (physics as `Material.neutral`, the look as none and the highlight as `Finish.plain`). The word is `like`, already what Liven says for "start from this one and change what I write." A `like` naming no material, or a chain that comes back to itself, is refused with the chain named.

**[B04] A family is a material like any other.** `material = "wood"` keeps drawing and bouncing as wood. The sixteen of [F02] keep their names, and the general ones (metal, wood, stone, cloth, glass, plastic, paper, rubber, flesh) become the families the new materials are like. New families are added where the spike's rows need one with no existing material to stand on: `liquid`, `ceramic`, `hide` and `keratin`. Names are plain lowercase words, with a variety after its noun and a hyphen (`skin-fair`, `olive-oil`, `gloss-plastic`).

**[B05] The sixteen keep their numbers exactly.** Their physics is copied as it is, and their look is moved out of the four Swift tables into their tables unchanged, so the skull, the reels and every look draw as before. Where the spike drew a material of the same name with other numbers (`bone`, `muscle`, `cartilage`, `rubber`, `paper`, `jelly`, `glass`), the engine's numbers win. `./check-looks` with none differing is the proof.

**[B06] The 72 land with the spike's numbers, written as families allow.** Each of the spike's rows becomes a `[material.<name>]` with its family's `like` and only the keys that differ from that family. Its look keys come from the spike's row verbatim. Its physics comes from its family, with a key of its own only where the thing plainly differs (gold's weight, ice's friction, a liquid's bounce of 0). The spike's `family` column is the guide. Where it names a family that is not a material (`tissue`, `skin`, `eye`), the member is `like = "flesh"` or the nearer existing material.

**[B07] Neomod's materials live in a file of their own, `materials.toml`, in its style folder.** `Sources/LivenKit/Styles/neomod/materials.toml` holds every material: the sixteen, the new families and the spike's materials. `style.toml` keeps none. `StyleFolder` reads it as part of the folder, and it is lent to every style as the sixteen are today. A style or a movie may still write `[material.<name>]`, and may write one `like` a library material to change one key. Its name wins as today.

**[B08] The four Swift tables are retired.** `Finish.highlights`, `scatters`, `variations` and `glosses` go, and `Finish` reads a mesh's material's look through the material's chain. Only the neutral values stay in code. A `scatter` with no color is still refused where neither the mesh nor its material's chain gives one.

**[B09] What lists materials lists them by family.** `liven materials` prints each family with its members under it, each line its physics and the look keys it writes. `liven check`'s `material:` line names the chain, `oak ← wood`. The inspector's Material pop-up is a submenu per family ([F06]). `docs/liven.md`, "Materials", says the table's keys, `like` and how a key is found.

**[B10] Sizes stay in px of the member's own space ([F05]).** A material's `mottle_size` and `grain_size` are as a mesh's are, and the library's numbers are for a member about 120 px tall, as the spike drew them. `docs/liven.md` says so.

---

## Open Questions {#open-questions}

- **Each new material's physics.** Families give most of them, and the spike drew no physics. Which members need a number of their own is settled in the arc by dropping each family's members on the Materials reel's floor where the family's numbers look wrong. It changes no look.

---

## Non-goals {#non-goals}

- **A metal's highlight in its own color, and reflection.** [F04]. Engine work of its own, for a later brief. The library's metals land as drawn.
- **Refraction and reflection for liquids and glass.** [F04]. The liquids spike asks what they would look like, and its brief follows it. The library's liquids land with opacity, as drawn.
- **Structured patterns: veins, rings and knots, a weave, courses.** [F04]. The texture work after this: pattern kinds, bumps that catch the light, and gloss that varies. Mottle and grain stand in for now, which Neomod's caricature may find enough.
- **Retuning the sixteen.** [B05]. Their look is settled on the skull and the reels. Changing it is creature work or a later pass, not this move.
- **Materials for Tooled or the `tug` look.** They are lent Neomod's, as today ([B07]).
- **A material in a flat kind's paint.** [B02]. A `rect` named `oak` is not drawn as oak.

---

## Exit {#exit}

**An arc**, `material-library`. Its first steps, in order:

1. `Material` reads the look keys, `color`, `opacity` and `like`, with its refusals, and finds a key through the chain ([B01], [B02], [B03]).
2. The sixteen move into `neomod/materials.toml` with their numbers unchanged, and the four Swift tables are retired, with `./check-looks` showing none differing ([B05], [B07], [B08]).
3. The 72 are written into the same file from the spike's rows, by family ([B04], [B06]), and the spike's six sheets are drawn again from `material =` alone to show the library draws as the spike did.
4. `liven materials`, `liven check`, the inspector's pop-up and `docs/liven.md` ([B09], [B10]).

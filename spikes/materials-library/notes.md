# Materials library

## The question

What should a wide library of lit materials (tissues, fabrics, metals, woods and stones, liquids, ceramics and plastics) look like, each drawn lit on one ball?

It is answered when the user has looked at each family's sheet and said which materials to keep, which to change and what each family needs that the lit finish cannot draw yet. The answers feed the brief for entry 11 of the cycle *Naturalistic surfaces*, "A much larger material library", promised by `briefs/lit-variation-brief.md`. A second spike follows on its own question: whether liquids can be given reflection and refraction, and what they would look like.

## References

None.

## Round 1

Six movies, one a family, each twelve materials on a lit ball (`props/swatch.toml`, the reels' ball with more rings) under the Lit reel's light, sky and orthographic camera. Each movie keeps its materials as data rows (`[data] mats`), one row a material: its name, its family, its color, its highlight's strength and size, its scatter and the scatter's color, and its opacity. The rows are what a material table read by the engine would hold. 72 materials in all:

- **Tissues:** skin-fair, skin-deep, fat, muscle, tendon, cartilage, bone, enamel, nail, sclera, lip, hair.
- **Fabrics:** cotton, linen, wool, felt, silk, satin, velvet, denim, canvas, nylon, leather, suede.
- **Metals:** steel, iron, aluminum, chrome, silver, gold, brass, copper, bronze, pewter, titanium, rust.
- **Woods and stones:** pine, oak, birch, walnut, mahogany, ebony, marble, granite, slate, sandstone, limestone, brick.
- **Liquids and glass:** water, seawater, blood, oil, olive-oil, milk, honey, wine, coffee, mercury, ice, glass, over two bars far behind them so their opacity shows.
- **Ceramics, plastics and the rest:** porcelain, glaze, terracotta, plaster, matte-plastic, gloss-plastic, lacquer, rubber, wax, paper, cardboard, jelly.

What the sheets show:

- **Color does most of the work.** Each family reads as its family mostly by its color. Within one family the members are told apart by color alone. Oak, pine and birch are three browns. Cotton, linen and canvas are three creams.
- **The highlight sorts dull from glossy, and that is all it does.** Lacquer, glaze, gloss-plastic and satin read as glossy. Cotton, felt, sandstone and plaster read as matte. Nothing in between reads as a material of its own.
- **Metals read as painted plastic.** Every metal's highlight is the same white dot. A metal's highlight should take its own color (gold's is gold, copper's is copper), and a metal mostly shows what is around it reflected. Chrome, silver and aluminum are three near-identical gray balls. This is the weakest family by far.
- **Scatter is the one thing that makes tissue read as tissue.** Fat, lip, muscle and wax warm at the terminator and read as something light goes into. The same scatter on velvet and suede, used to fake their soft rim, reads as a warm edge and not as a sheen.
- **Liquids are tinted balls you can see through.** Opacity shows the bars behind, unbent, and nothing is reflected, so water and glass read as gray smoked plastic. Milk, blood and coffee are opaque or nearly, and read as glossy paint.
- **Grain, mottle, fibers and pores are absent everywhere.** Wood, stone, bone, muscle, denim and wool are all smooth. These wait on the `mottle`, `grain`, `sheen` and `wet` keys of `briefs/lit-variation-brief.md`, which has not landed.

The answer so far: a library this wide is easy to write as data. Each family reads by its color and its gloss. But four families need more than the lit finish has: metals need a colored highlight and reflection, liquids and glass need refraction and reflection, fabrics need a sheen, and wood, stone and tissue need the variation keys.

Questions for the user:

1. **The list.** Which of the 72 to keep, which to drop and what is missing? For example: more skin tones, eye parts (iris, cornea), more woods, concrete, more plastics, foods.
2. **The naming scheme.** These are drawn with one plain name and a family (`oak` in `wood`). Should a material name its family in the data and take every number it leaves out from the family's table? Then `oak` would write only its color and `wood` would carry grain, gloss and physics.
3. **The order of work.** Is the next round better spent on metals, given a colored highlight and a faked reflection so you can judge whether they read as metal? Or should the library wait for the variation keys?

### Answers (2026-12-16)

1. **The list:** keep all 72 for now. More are added as they are needed.
2. **Naming:** yes. A material names its family and takes every number it leaves out from the family's table; the scheme is to be broken down in the brief.
3. **Round 2** waits for `lit-variation` (entry 10) to land. It is then drawn again with every sheet larger, so each ball can be judged.

## Round 2

The same 72 materials, drawn after `lit-variation` landed (`1ae329db`), with its keys given to every row: `mottle` and `mottle_size`, `grain` and `grain_size`, `sheen` and `sheen_color`, and `wet`. Each sheet is drawn larger, 2400 by 1800 with twelve balls 380 px across, and each caption says what the material uses. The spike's own sheets are thumbnails (376 px wide), so each family is also drawn whole into `out/r2/full/`.

What the sheets show:

- **The variation keys carry most families from plastic to material.** Bone is porous, granite is flecked, and sandstone, limestone and brick are rough. Pine, oak, walnut and mahogany read as wood by their grain, with no other help. Muscle and tendon are fibrous. Skin has a soft mottle under its scatter.
- **Sheen gives fabric its nap.** Velvet, suede, wool and felt now read as cloth. Velvet is the clearest, with a light rim and a dark middle. Satin and silk read as sheened and glossy.
- **Wet makes liquids, lips, sclera and lacquer read as slick.** The tight second highlight sits over the broad one.
- **Metals are better but still the weakest family.** Brushed steel and aluminum read as worked metal, and rust reads as rust. Gold, brass, copper, chrome and silver are still colored plastic: their highlight is white, and they reflect nothing.
- **Liquids and glass are still smoked plastic.** Wet helps, but what shows through is unbent and nothing is reflected. That is the liquids spike's question.
- **Marble wants veins, not blotches.** A large mottle reads as clouded stone, not as marble. Wood has streaks but no rings or knots. Denim and canvas want a weave. Each of those is a structured pattern, which is the texture work after this.

The answer: a material is a row of data, and with the variation keys a library this wide reads as its materials in Neomod's caricature, everywhere but metals and liquids. Those two families need engine work of their own: a highlight in the metal's color and a reflection for metals, and refraction and reflection for liquids and glass.

## Faked

- **A material's lit numbers are read from the movie's data and handed to the ball by params.** The engine has no such table. Today a material's highlight and scatter are Swift tables (`MeshShape.Finish.highlights`, `scatters` in `Sources/LivenKit/LitFinish.swift`), and only its physics numbers are data (`[material.<name>]` in `Sources/LivenKit/Styles/neomod/style.toml`). The engine would have to read the lit numbers from the `[material.<name>]` table too, so one material is one table of data.
- **Liquids' and glass's see-through is opacity.** Nothing bends what is behind them, and nothing is reflected. The engine would need refraction (reading the picture behind a surface, displaced by its normal) and reflection (a sky or surroundings seen in its mirror direction), weighted by a Fresnel term. The liquids spike asks what that would look like.
- **Velvet's and suede's rim is a light scatter.** The engine would draw it with `sheen` (`briefs/lit-variation-brief.md`, [B05]).
- **Not drawn at all:** a metal's colored highlight and its reflection; grain for wood, muscle and denim; mottle for stone, bone and skin; a wet highlight for blood, lip and sclera. The last three are the keys of `briefs/lit-variation-brief.md`.
- **Physics numbers are not drawn.** This round is the look alone. Each material would also carry `bounce`, `friction`, `give`, `ring` and `weight`.

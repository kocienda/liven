# People and animals of the built-in cast, redrawn by the naming test

**Purpose:** The people and animals of the built-in cast were reviewed in all three styles as the tech members were. Tooled's read well; Default's and Neomod's people are told apart by color and hair alone, the same person is a different person in each style, and six animals are not named at sight. This brief records what was found and what the user decided.

---

## Purpose {#purpose}

The user, on 2026-11-27, after three rounds on the tech members: "apply the same rigor to people and animals that we did to the tech cast members. make suggestions of the oddities, inconsistencies you see between the styles, and any ideas you have to improve the cast members."

The review drew all fifteen people and sixteen animals in `default`, `tooled` and `neomod` at full size, at 72 px and 28 px, and in a sample of poses, and judged each by the test of `briefs/liven-rigged-cast-brief.md` [B18]: shown alone at 240 px with no label, a person names it at once and cannot mistake it for its neighbors. The user took every suggestion, "all in one round, but in a brief", and answered the four questions the review left open.

This is a round of drawing. The rig contract `Tests/LivenKitTests/CastRigTests.swift` holds, every part, pose, gesture, param and stride by name, stays as it is.

---

## Evidence {#evidence}

Every finding below was read off sheets drawn with this checkout's `liven still` from the three style folders' `props/` on 2026-11-27. **(verified by eye; no finding is a measurement)**

### People

**[F01] Tooled's people are the ones that read.** Each is told apart by what it wears and carries: the kid's hoodie pocket, the boy's stripes and freckles, the gent's rolled sleeves and pocket, the neighbor's bib and cap, the elder's knit and stick, the grandma's cardigan and handbag. They keep their hair and face at 72 px and at 28 px.

**[F02] The same person is a different person in each style.** The kid's top is yellow in Default, green in Tooled and turquoise in Neomod; the gent's blue, cream and green; the adult's purple, blue and blue; the elder's teal, red and green; the grandma's purple, green and gray. The grandpa has a full head of hair in Default, is bald with side hair in Tooled and wears a flat cap in Neomod. The neighbor's cap is blue and worn backward in Default and red and worn forward in the other two. Hair color differs for most.

**[F03] Rest stances disagree.** The three neighbors rest with hands on hips in every style, and the lady and the relative with one hand on a hip. But Neomod's boy rests with both hands on his hips and its gal and elder with one, where the other styles' arms hang; Tooled's grandpa's arms hang where Default's and Neomod's has a hand on the hip.

**[F04] Default's clothes are blank blocks.** The lady is one green slab with no neckline or waist. The adult and the elder wear a hem band parted from the pullover by the gap, which reads as a belt floating free. Nothing but color and hair tells the dude, adult, gent and neighbor-man apart below the neck.

**[F05] Three Default details misread.** The gent's collar reads as a harness and his cuffs as straps. The grandpa's white side hair, two brackets beside the face, reads as headphones. The relative's scarf reads as a dark letter J on the chest.

**[F06] Default's shoes and heads float.** Each shoe is parted from its leg by the gap, and the head from the neck. People were left out of Default's rule "the gap parts things, never one body" in the tech round.

**[F07] Neomod's torsos are too wide.** The dude, adult, gent, neighbor-man and relative are boxes wider than their legs are long, with heads small against them. The neighbor-man's dark yoke across a cream shirt reads as a crate carried against the chest. The lady's navy dress and the grandma's gray cardigan are close in value to the slate ground.

**[F08] Neomod's lamp has no rule on a person.** It is a square badge, a round stud, a diamond on a sweater, a belt buckle and a handbag's clasp. The clasp and the buckle read, because they are things that shine. At 72 px and 28 px the lamp is the largest feature on the figure.

**[F09] Default's small person has no identity.** At 72 px and 28 px each of the fifteen is a gray disc over a colored block over a dark block, with no hair. Neomod's keeps a slab of hair. Tooled's keeps hair, face and garment.

### Animals

**[F10] The butterfly is not named.** In all three styles it is drawn in profile with its wings half folded and reads as a sail or a leaf. Its `closed` pose is nearly the picture at rest. At small sizes it is a sausage.

**[F11] The snake is not named.** It is a thin strip along the ground with small vertical humps, about a fifth of its box high, and reads as a caterpillar. A snake bends side to side, which a side view cannot show.

**[F12] The hummingbird is the crow's body with a thinner bill.** Perched on its legs with a long tail it reads as a kingfisher or a magpie. Its `flight` pose, upright in a hover with the wings up, is the picture that names it.

**[F13] The duck is three birds.** Default's is white with a pointed orange bill and reads as a gull or a goose; Neomod's has a dark head; Tooled's is white with a brown wing. None has a duck's flat, round-ended bill.

**[F14] Default's and Neomod's dog is a table.** A slab on four long posts with a small head. Its legs are longer than the horse's at the same drawn height.

**[F15] The horse reads as a pony or a large dog.** Short in the neck and the leg in all three styles. Neomod's is maroon.

**[F16] Default's and Neomod's rooster is a white ball on stilts.** Tooled's has the sickle tail, the wattle, colored plumage and legs of a bird's length.

**[F17] Default's flamingo is in two pieces.** Its wing and body are two pink shards parted by the gap.

**[F18] Default's animals are one gray.** The dog, rabbit, wallaby, owl, hummingbird and the turtle's skin are all `steel`.

**[F19] Default's and Neomod's small forms are piles of discs.** At 72 px the cat is two discs, the crow and the hummingbird a disc with a stick, the rooster a ball with a stick, the owl two discs, the duck a pill and a disc, the dog a table with a ball. Tooled's small forms are simplified outlines of the animal and read.

**[F20] Smaller differences.** Only the dog, the cat and the flamingo have a brow. Neomod lights every animal's eye but the dog's, whose collar tag is lit. Tooled's clownfish is red where the other two are orange.

**[F21] Eight animals read well at full size** in all three styles: the cat, crow, owl, frog, rabbit, turtle, wallaby and clownfish.

---

## Decisions {#decisions}

**[B01] One round covers every finding, in all three styles.** The user: "all in one round". It is worked as the tech rounds were: one written spec, the three styles drawn side by side, each member looked at on its style's ground at 240, 72 and 28 px and in its poses, then the manners, the tests and the frame gate.

**[B02] The rig contract does not move.** Every row of `CastRigTests` holds as written: parts, slots, poses, gestures, params, strides and the `skin` param. Joints, pose values and gesture values may be retuned to the new drawings, and a gait retuned is checked as a strip of frames, as each manner's rule 10 says. A stride's number may change with a leg's length; the gaits that state one may not.

**[B03] A person is one identity across the three styles, and Tooled's is the table.** The user: "use tooled for the table. let's see how that goes." Each person keeps, in every style, the garment, the garment's color family, the hair's shape and color family, the accessory and the rest stance below. The table's colors are Tooled's; [B18] says how strictly a style holds them and [B19] gives each style's map.

| Person | Hair | Wears | Accessory or mark | Rests |
|---|---|---|---|---|
| `kid` | dark bowl cut | green hoodie with a pocket, brown shorts, sneakers | hood cords | arms down |
| `boy` | yellow cowlick | red striped shirt, blue shorts | freckles | arms down |
| `girl` | brown pigtails from a center part | pink short-sleeved dress to the knee, socks and red shoes | hair ties | arms down |
| `dude` | dark, one swept piece | red jacket, shirt and dark tie, dark slacks | jacket buttons | arms down |
| `gal` | dark high ponytail | yellow sweater, blue jeans, cream sneakers | hair tie | arms down |
| `adult` | brown, cut to the jaw, side part | blue crew-neck pullover, cream trousers | none | arms down |
| `gent` | dark, short, with a short beard and moustache | cream collared shirt with rolled sleeves and a pocket, belt, brown trousers | belt buckle | arms down |
| `lady` | dark bob | green dress | necklace | one hand on a hip |
| `neighbor` | dark, under a red cap worn forward | green bib overalls over a cream shirt | bib buttons | hands on hips |
| `neighbor-man` | brown, swept from a part | blue sweater, brown trousers | none | hands on hips |
| `neighbor-woman` | yellow round curls | red blouse with a round collar, blue skirt | blouse buttons | hands on hips |
| `elder` | white, short | red knit sweater, dark trousers | spectacles, a walking stick | arms down, stick in hand |
| `grandpa` | bald, white at the sides, a white moustache | brown vest over a cream shirt, red bow tie, dark trousers | spectacles, a cane | arms down, cane in hand |
| `grandma` | white, in a bun | green buttoned cardigan over a blouse, brown long skirt | spectacles, a red handbag | arms down, handbag in hand |
| `relative` | yellow, wavy, swept up | brown open overcoat over a shirt, red scarf, dark trousers | the scarf | one hand on a hip |

Skin is outside the table: each style keeps its own default `skin` role.

**[B04] A person's clothes show one garment feature.** In Default and Neomod each person gains the feature that names its garment in the table: a neckline, a placket and buttons, a pocket, a bib, a collar, a waist. Default's floating hem band goes; a hem is a tone change that touches. The three misreadings of [F05] are redrawn: the gent's collar as a collar, the grandpa's side hair as hair lying against the head, the relative's scarf wrapped at the neck with one end hanging.

**[B05] Default's rule of the whole body reaches a person's shoes.** A shoe touches its leg. The gap stays between garments, between a garment and bare skin, and under the head.

**[B06] Neomod's people are narrowed and lifted off the ground.** A torso is no wider than about one and a half heads' height and the legs read as legs. The neighbor-man's yoke goes. A garment close to the slate ground in value takes a lighter or more saturated role from the palette, within its color family in the table.

**[B07] Neomod's lamp on a person is a thing that shines.** A buckle, a clasp, a button, a pin, a pendant or a lens of the spectacles, chosen from the person's accessory in the table where it has one, small at full size and no larger than the head's eye at the small sizes. The one lit part stays one. A small form is a bust, so where the lamp's accessory lies outside it (the gent's buckle, the neighbor-man's watch, the grandma's clasp) the lamp keeps its place at the bust's lower edge, where the belt or the hand would be, on a small `hood` round, rather than leaving the bust unlit.

**[B08] A small form is a simplified outline, never a pile of discs.** For people in Default and Neomod: the hair's shape over the face over the garment's color, and the hat or bun where the person has one. For animals in Default and Neomod: the animal's own silhouette cut down, as Tooled's are, with the one feature that names it kept: the cat's ears, the crow's bill and tail, the rooster's comb and tail, the dog's ear and tail, the duck's bill. The butterfly's small forms are redrawn in all three styles from its new rest.

**[B09] The butterfly rests with its wings spread.** Seen from above, or near it, symmetrical, both pairs of wings open, in all three styles. `closed` folds them over its back, and `fly` beats between.

**[B10] The snake is drawn from above.** At rest it lies in a broad S that fills its box, the head lifted and turned, with a forked tongue. The twenty segments keep their names and order. `slither` runs the bends down the body side to side; its `stride` key stays, and its number is re-measured. `alert` raises the head.

**[B11] The hummingbird hovers at rest, and is small.** The user: "hummingbird should hover and you're right in how it needs to look smaller and more obviously like the little creature it is." Its written figure is the hover: a small upright body, a needle bill as long as the head and more, a short tail, the legs tucked, both wings raised and beating shapes. So the roles of its two poses turn round: `flight` is the figure as written, and `perch` is a real pose that folds the wings and sets it on its feet. Its `walk` and `sing` still play, and `take-off` and `land` still turn between the two. The comment on `CastRigTests.flight`, which says a bird's `perch` is its rest, is amended to name the hummingbird as the one bird that rests in `flight`. It is drawn well under the box's full height, since its size is part of what names it.

**[B12] The duck is a mallard.** The user's choice. A green head, a white collar, a brown breast, a gray body, a yellow flat bill with a rounded end, orange feet and an upturned tail, in each style's nearest roles.

**[B13] The dog, the horse and the rooster get their own bodies.** The dog: shorter legs, a chest and a tucked belly, and a warm coat. The horse: a longer neck and legs than the dog's, a fuller mane and tail, and a horse's color, so Neomod's maroon goes. The rooster in Default and Neomod: Tooled's sickle tail, wattle and plumage, on legs of a bird's length.

**[B14] Default's flamingo is one body**, its wing touching the body and parted from it by tone.

**[B15] Default's animals are not all gray.** The dog and the wallaby take a warm tone, as Tooled's do: `amber-dark`, Default's brown ([B19]).

**[B16] The eight animals of [F21] keep their full-size drawings.** Their small forms are still redrawn where [B08] applies.

**[B18] Shape is identity; color is a family.** The user chose this over holding every hue strictly and over leaving color free. A person's hair shape, garment, accessory and rest stance match exactly in every style. Its colors match Tooled's where the style has a body color of that family, and otherwise the style uses the one substitute [B19] writes down, the same every time. Strict hues were refused because Tooled has six paints, so its table repeats, four people in green and four in red, and holding the others to it would cost Default its violet, orange and teal people and make Neomod louder than its manner allows. Free color was refused because it is what [F02] found.

**[B19] Each style's map is written here, and a style with more colors may spend them where Tooled repeats one.** The family column is Tooled's. A cell says the role each style paints it with.

| Family, in the table | Tooled | Default | Neomod |
|---|---|---|---|
| green | `leaf` | `green` | `green` |
| red | `barn` | `red` | `red` |
| blue | `cobalt` | `blue` | `blue` |
| yellow | `sun` | `yellow` | `yellow` |
| pink | `peony` | `pink` | the new soft pink of [B21] |
| cream | `cream` | `paper` | `cream` |
| brown | `walnut` | `amber-dark` | the new brown of [B20] |
| dark cloth | `coal` | `graphite` | `hood` or `navy` |
| dark hair | `coal` | `graphite` | `black` |
| brown hair | `walnut` | `amber-dark` | the new brown of [B20] |
| yellow hair | `sun` | `yellow` | `brass` |
| white hair | `cream` | `paper` | `cream` |

Where Tooled gives several people one color, Default spreads them over its wider palette, each within reach of the family, and these are its only departures from the map:

| Person | Tooled's color | Default's |
|---|---|---|
| `lady`, dress | green | `teal` |
| `neighbor`, overalls | green | `blue-dark`, as denim |
| `neighbor-woman`, blouse | red | `orange` |
| `adult`, pullover | blue | `violet` |

Neomod follows the map with one departure, the dude's jacket ([B21]). The departures are few on purpose: the kid, the grandma, the boy, the dude and the elder take Tooled's color in every style, so most of the cast is the same at a glance. The first sheets of people are still looked at for fit, and a cell changed there is changed here in the same turn.

**[B20] Neomod gains one brown enamel.** The user agreed to add one over substituting `brass` and `maroon`. It is a bakelite or walnut brown, true to a console of the period, named `bakelite`, starting from about `#7a4a2c` and tuned by eye on the slate ground so that it reads as brown beside `maroon` and `brass` and stands off the ground. It paints the grandpa's vest, the relative's overcoat, brown hair, brown trousers and skirts, and the animals that are brown: the horse, the dog's or the wallaby's coat where they take it, the owl and the mallard's breast. It is added to the style's palette and to `docs/neomod.md` and its carried copy in the same change. Maroon hair goes with it.

**[B21] In Neomod a person may wear red or pink as a whole garment, and the dude keeps maroon.** The palette lists `red` as a cap's color and `pink` as a light's; for people, and only for people, `red` is also a body color. The girl's dress takes a new soft pink enamel, named `rose`, starting from about `#e9a0ae`, since the palette's `pink` is a neon tube's and stays a light. The dude's jacket stays `maroon`, the one person outside the map, because Neomod's manner names him by it. `docs/neomod.md` says each of these where it lists the roles.

**[B17] The lessons go into the cast's brief and the three manners.** `briefs/liven-rigged-cast-brief.md` [B18] gains four: a person is an identity held across styles; a small form is a simplified outline; an animal rests in the pose that names it; two animals never share a body. Each manner and its carried `manner.md` say what changed in their people and animals, the identity table once, in the brief, and each manner pointing at it.

---

## Open Questions {#open-questions}

None. How Tooled's table carries into the other two palettes was open when this brief was first written; the user settled it the same day, and [B18] to [B21] record it.

---

## Non-goals {#non-goals}

- **No change to any rig name.** No part, pose, gesture, param or stride is added, removed or renamed.
- **No change to skin.** Each style's default `skin` and the two tones stay.
- **No new member.** The round redraws the thirty-one that exist.
- **The small differences of [F20] are not taken up** beyond what a redraw touches: brows on some animals, the dog's lit collar tag and Tooled's red clownfish stay unless the user says otherwise.
- **A fresh identity table was not written.** It was offered and the user chose Tooled's.
- **No engine change.** If a drawing wants something the engine cannot do, it is drawn another way and noted under the manner's known gaps.

---

## Exit {#exit}

**An arc.** Its raw material, in the order the tech rounds found worked:

- A written spec from [B03] to [B16], one section a member, with the feature that names it.
- The people in Default and Neomod redrawn to the table, and Tooled's checked against it; then the first sheets shown, which answers the open question.
- The six animals of [F10] to [F16] redrawn in all three styles, the hummingbird's poses turned round, the snake's and the butterfly's gestures retuned and their strides re-measured, each gait checked as a strip.
- The flamingo, the warm coats and the small forms.
- The three manners and their carried copies, `CastRigTests`' comment, and the four lessons in the cast's brief.
- The cast and style tests, and `./check-frames` at `1149 frames, 0 differ`.

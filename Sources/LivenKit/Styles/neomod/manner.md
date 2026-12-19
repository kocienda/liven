# Neomod: Liven's mid-century manner

Neomod is a riff on the hardware of the 1950s and 1960s: the control panel of a console, enameled and screwed down, in the shapes of a roadside sign, each thing standing true, built of a few large blocks in two tones, and set off by one jaunty move done well. It is optimistic, solid and a little showy. Beside Tooled it is plainly another manner: Tooled is a line on the ground, and Neomod is solid parts with weight and a jaunt. It is a mood, never a copy: it takes the period's register and no sign's lettering, no designer's or studio's drawings, characters or marks, and nothing that reads as a film's or a studio's own.

Neomod is in the product as the style folder `neomod/` the engine carries (`docs/liven.md`, "Style folders"): its one look `neomod`, this text as its `manner.md`, its `manner.toml`, its `starter.toml`, the plate New Cast Member… writes in a movie in it, and in its `props/` a cast of its own, each member with its full, small and mark forms: every name of the built-in cast and none besides, rigged as the built-in cast is (`docs/liven.md`, "The built-in cast's rigs"). Neomod is the fallback: its folder heads the fallback chain, ahead of Tooled's, so a movie in a style with no cast of its own draws these members too, a movie whose style is missing is drawn in `neomod`, File ▸ New writes `neomod`, and a style with no manner of its own is told this one; a new member is drawn in this manner from the rules here, and the assistant is sent this text for a movie in `neomod`. The drawings the manner was settled on are kept as reference in `spikes/drawing-manner/neomod/`: `sheet.liven` (the nine things at 240 px), `sizes.liven` (each in its three forms), `motion.liven` (six things moving by their own parts), `tries.liven`, `beside.liven` and their cast members; the first nine rules of drawing were settled on a later spike, `spikes/drawing-manner/neomod/language/`, and the shine of rule 5 and rules 10 to 12, on finishes, bearing and marks, on `spikes/drawing-manner/neomod/finish/` (see "Drawing a thing"); and the light, which side of a body is in shade, what a scene does to a shadow and the one shade a face takes, on `spikes/lighting/` (see "Light"). Nothing in Liven reads from any of these spikes; the rules are all here.

## The rules

1. **A thing is a few solid parts fixed onto a body.** Each part is a simple solid in its own enamel: a plate, a disc, a rounded bar, a cap. Simplify to the parts that say what the thing is.
2. **A thing is jaunty in one way, done well.** **An angle**: a top cut on a tilt, sides that lean, a corner made sharp, on a thing with a straight edge to cut, as a sign's board is cut, its corners rounded 10 to 16 px at 240. **A lamp** (rule 4). **A turn, only where the eye sees its reason**: a hand mid-wave, a bird in flight, a hat cocked or a head tilted on a figure (5° at most, "Drawing a thing", rule 11), a flag at a slant on its pole, a lid tipped open, or a thing that lies where it is put, a key, a tool, a card, a note, a bolt, a paper plane. A turn is never a way on its own: a thing turned off true for no reason the eye can see is not jaunty but crooked, and stands true instead ("Drawing a thing", rule 1). A thing that cannot take an angle takes its way from the rules of drawing: a round or glossy body its two tones and its shine, a thing with a face the people's attitude, a thing with a line of action its swoop, and a thing that cannot carry an angle the company it stands on or in. One way is the norm. Two are drawn only where both belong, as a lit legend's tube on its tilted board; never more. Done well means it reads at 64 px and in the small form: a tilt of a degree or two, or a lamp a few pixels across, is no way at all. The footing, the line a thing stands, rolls, hangs or points on, is always true: wheels level on one line, a pin's point straight down, a stopwatch's crown straight up at twelve, nothing that stands tipped off its feet. A round thing stays round and is never cut, faceted or turned: a dial, a wheel, a pin's head, a flower's head, a crown of leaves, a face, an owl. It is jaunty by its two tones and its shine, by its lamp or by its company (see "Jaunty").
3. **No line.** A part is told from the part under it by its own color and by the hard shadow it casts. The only line in the manner is a lit tube.
4. **A thing has at most one lit part, and it is a dash: the part the thing already has.** A lamp is one of the three ways and is never required: a thing jaunty by its angle or its turn carries none unless a lamp is what it is for. Where a thing is lit, the lamp is its signal, the part that says what it is for or that it is on: a document's lamp on its clip, a folder's green button, a chat's three bulbs, a clock's lamp in its badge, a lock's keyhole, a gear's green center, a robot's eyes, a rocket's porthole and flame, the tube of a check, a cross or a play, an arrow's lamp in its head, a warning's border, a chip's lamp, the lines on a console's or a laptop's screen, a tree's apples, a cat's, an owl's or a frog's eyes, a watch's center, a person's pocket square or necklace. A dot where the thing has a dot, a short line where it wears one; never a tube run along a feature, round a rim or over a crown. A lamp too small to read at 64 px is no way at all: take it off and give the thing another way, rather than swell it into a spot. A flame is the one second lamp allowed, since a flame is its own signal.
5. **A lamp reads only against something darker than it.** A lamp or a tube sits on a dark part of its own thing, a navy plate, a black bezel or a clip. Where a body is pale, its lamp stands on a small `hood` plate of its own. A lamp on a pale part is not lit; it is drawn as flat enamel instead. The teal ground is dark enough that nothing lit reads against it alone, and a navy board sits close to it in value, so a board's tube keeps its halo, which is what parts the board from the ground.
6. **Hardware only where it does something.** A lamp sits in a black bezel or on a clip, and a dial has its bezel: that is the panel's share of a thing. No screw, rivet or row of bulbs is added as texture, and a halo stays close to its lamp; a screw that is what a thing is named by, as a rack's ears are screwed into it, is no texture. Nothing is drawn for its own sake.
7. **A starburst, lit, at most one to a sheet.** Where one is drawn it is part of the thing's shape and is its lit part, as the `sparkle`'s is; it is never an ornament added beside a thing.
8. **True moving and at rest.** The style's wobble is 0. Enamel and steel stay true while they move; a bent outline would read as soft clay.
9. **A moving part is a shape of its own.** Anything that moves is its own shape with its pivot where it turns, with an `id` that names it (see "Rigging").

## Drawing a thing

The rules above say what a thing is made of; these twelve say how it is drawn, and every member of the cast is held to them. Each rests on a drawing tried and chosen on a spike, the first nine on `spikes/drawing-manner/neomod/language/` (`rev2.liven` and its cast members) and the shine of rule 5 and rules 10 to 12 on `spikes/drawing-manner/neomod/finish/` (`shine.liven`, `marks.liven` and their cast members), whose drawings are the examples named here; nothing reads from either spike. The standard they were drawn from is the cast's people, its straight-edged things (the `browser`, `building`, `clapperboard`, `clipboard`, `clock`, `file-stack`, `laptop` and `notification`) and the shine on the glass of its screens.

1. **Stand true.** Nothing is turned without a reason the eye can see. A wave, a flight or a thing that lies where it is put (a key, a wrench, a paper plane) is a reason. A turn given a thing only to make it jaunty is not: `face-arc`, `heart-true` and `headphones-true` stand true where the cast had turned them.
2. **Fill the box, with few large parts.** A member is drawn as large as its box allows, from as few parts as name it. A plant or an animal fills its box as a person does, so its full form still reads at 64 px (`tulip-mod`, `cat-mod`).
3. **Build it from blocks, and keep it the thing.** Wedges, bars with round ends, lenses, fans and domes, as the people are built, never a traced outline. The blocks are the thing's own parts: a rose is built of petals, not of triangles. `crow-mod` is a lens of a body, a fan of a wing and a wedge of a beak; `thumbs-up-mitt` is a block of a fist, its thumb one piece with the back of the hand.
4. **Two tones to a body.** A lit tone and a shade tone one step darker, with a hard edge between. A straight-edged thing shows a side or an under plate, a round thing has its shaded side on the lower right, and a leaf, a petal or a beak is split down its middle. A face is one flat tone, and the one shade it takes is the light's swoop ("Light"). The shade is cut paper, never a gradient: the darker enamel the palette names for the body's role (rule 10), or a crescent of `black` at about 0.2 opacity clipped to the body (`target-shaded`, `cloud-shaded`).
5. **One shine: a pair of diagonal bands at the upper left, in a tint of the surface.** A long band and a short one beside it, each a stroke with round caps and no shadow, as the glass of the `laptop` and the `display` has always taken them, go on every surface rule 10 calls glossy. Three things hold for every shine. It is a tint of its surface and never white: turquoise on navy glass, pale pink on red, pale cream on yellow or brass, the `<role>-shine` the palette names for its role; on a body painted through a `paint` param it is `cream` at part opacity, a tint of whatever lies under it. It stays on one blank surface: it never crosses from one part to another and never lies over content, a dial, a screen's content or a word, so the `stopwatch`'s is on its brass case and not on its dial. And its form is judged case by case where the pair does not fit: a round shape in a tight spot keeps an arc that follows its curve with a dot past its end (the `moon`'s crescent, the `coffee`'s surface), and a long narrow part takes one straight piece down its length (the `thumbs-up`'s thumb). The pair is the default and these are the exceptions, each settled on the sheet. A shine is not a lamp: it needs nothing dark under it.
6. **Company, where it explains the thing.** A thing that cannot carry an angle stands on or in a thing that can: the target on its legs, the pin on its map, the coffee on its saucer. A thing that reads plainly alone stands alone: the headphones need no stand, and a thumbs up no sparkle.
7. **Attitude.** Anything with a face takes the people's: lids half down, one brow raised where it has brows, a mouth turned up at one end. The smirk is enough; nothing else is added to a face.
8. **One swoop.** Where a thing has a line of action, it is one bold curve: the arrow, a tail, a stem (`arrow-swoop`, `tulip-mod`'s stem, `cat-mod`'s hooked tail).
9. **Lamps are sparing.** A lamp where the thing has one. A neon tube is for a sign's legend on its board, and a neon frame round a thing that is not a sign is not used: `cloud-framed` and `face-framed` read as badges and were turned down.
10. **Every part has one of five finishes.** Enamel, metal, glass, matte or lamp, as the table below says. A finish is how a part is drawn, not a color and not what the part is made of: enamel is any solid colored body, never whatever is unlit. A shade is the `<role>-shade` the palette names for the body's role and a shine its `<role>-shine`, never a hex written by hand, so two red things are the same red in shade; a body painted through a `paint` param, which a named tone cannot follow, shades with its veil of `black` and shines in `cream` at part opacity. A face is one flat tone under the light's swoop (rule 4), which is a deeper tone of the skin itself and never the veil of `black` ("Light").
11. **Bearing: a head is level, and a raised part goes straight up.** A beak or a muzzle points straight to the side, never up: the duck, the rooster, the turtle, the flamingo, the snake and the crow rest with their heads level, and the hummingbird's head is level though its body leans into its hover. Attitude is in the lid and the mouth, never in the pitch of the head. A person's head tilts 5° at most, cocked rather than thrown. A raised part goes straight up: the `thumbs-up`'s thumb is vertical. A pose or a gesture turns a head as its move needs; the rest is level.
12. **Marks: a small part that recurs is drawn one way.** *One attention badge*: a red round with twelve short star points (a `star` with `points = 12`, `inner` about 0.82 and a small `radius`), its count in cream, or an amber lamp where it has no count to show; it is the same on the `app-tile`, the `notification` and the `clock`, where it takes the starburst's place. *An opening shows its inside*: a lit rim, an inner wall in a dark tone and the contents below it, as the `pin`'s eye, the `coffee`'s cup and the `coin`'s field set in under its rim show; it goes on any member with a mouth, a well or a recess that reads at 64 px. *A detail that does not read at 64 px is left out*: the horse carries no blaze.

The five finishes of rule 10:

| Finish | What it is | Shade | Shine |
|---|---|---|---|
| Enamel | any solid colored body: a heart, a pin, a button, a cart, a bloom, a shell | one tone darker, on the lower right | one, on its largest blank face |
| Metal | brass and steel: a bell, a coin, a key, a bezel | the same | one, along its rim or edge |
| Glass | a screen or a lens | none | one |
| Matte | paper, cloth, wood, fur, feather, and skin but for a raised finger or thumb | the same | none |
| Lamp | a round lamp or a tube | none | none |

## The palette

A few enamels for bodies, and color in small parts.

| Name | Value | Used for |
|---|---|---|
| `panel` | `#5f7b86` | the slate blue enamel of the ground; a drawing never paints with it |
| `cream` | `#f7ecd7` | the pale enamel: a sheet, a dial's face, a hull, a helmet |
| `plate` | `#d9d2bd` | putty: a faceplate, a board, a folder's front, a gear |
| `steel` | `#8d8e88` | bare metal: a shackle, an arm |
| `hood` | `#283846` | dark navy: a board, a nameplate, fins, whatever a lamp sits on |
| `black` | `#1d1b18` | a bezel, a hub, a hand, a clip |
| `brass` | `#c9a24a` | a hub, a terminal |
| `maroon` | `#4b1a38` | a second board color, for a thing whose body is a sign; the dude's jacket |
| `bakelite` | `#7a4a2c` | the one brown enamel, a radio's bakelite: a vest, an overcoat, brown hair, brown trousers and skirts, a cane, the horse, the mallard's breast |
| `rose` | `#e9a0ae` | a soft pink enamel, a body color for a person's garment; `pink` stays a lamp color |
| `blue` | `#1f5f9c` | a second board color, for a thing whose body is a sign |
| `navy` | `#2b3f63` | a second dark navy |
| `orange` | `#f89a2b` | a cap: a nose, a last line, a needle |
| `red` | `#e2262c` | a cap: a needle, an antenna's tip; for a person, and only for a person, also a whole garment |
| `yellow` | `#e9c531` | a cap |
| `gold` | `#ffd21f` | a bright sun yellow, the enamel of the `sun`, the `moon`, the `star`, the `face`, the `coin` and the `sunflower`'s petals |
| `amber` | `#f2b332` | a lamp: a round lamp, a bulb |
| `green` | `#3a8a58` | a lamp: a lit button, a round lamp |
| `pink` | `#ff5d86` | a lamp: a tube |
| `turquoise` | `#3fd0c2` | a lamp: a tube |
| `letter` | `#f4efe2` | names and titles, engraved white |
| `skin-gray` | `#9ca5b1` | a person's skin in gray: plainly a face, never a flesh color |
| `skin-yellow` | `#ffcc4d` | a person's skin in yellow, an emoji's face with no skin tone as one flat value |
| `skin` | `#9ca5b1` | a person's skin when a sprite chooses no tone: the gray |
| `white` | `#f7ecd7` | the shared role, mapped onto `cream` |
| `gray` | `#8d8e88` | the shared role, mapped onto `steel` |
| `ink` | `#1d1b18` | the shared role, mapped onto `black` |

A lamp's gradient and its halo are written as hex, not as roles (see "Lamps" and "Known gaps in the engine"). The shared roles every movie names are mapped onto the enamels, so a movie written for another look still draws in this one.

Each role that paints a body has a shade and a shine of its own, `<role>-shade` and `<role>-shine`, which a member names in place of a hand-written hex ("Drawing a thing", rules 4, 5 and 10), so two red things are the same red in shade and in shine. A shade is one tone darker; a shine is a tint of its role strong enough to read beside the glass's turquoise, and never white. A body painted through a param, a person's skin or a painted sign or bloom, shades with a veil of `black` and shines in `cream` at part opacity, since a named tone cannot follow a param. The lamp colors take neither.

| Role | Shade | Shine |
|---|---|---|
| `red` | `#b01e24` | `#ff9d94` |
| `orange` | `#c4761c` | `#ffd09a` |
| `yellow` | `#a88e23` | `#fff3a6` |
| `gold` | `#d9a414` | `#fff6b8` |
| `brass` | `#a6822f` | `#f6e3a4` |
| `cream` | `#bdb59d` | `#fff7dc` |
| `plate` | `#b3ac98` | `#fbf6e8` |
| `steel` | `#6f706b` | `#d4d6cf` |
| `black` | `#0f0e0c` | `#6a6862` |
| `hood` | `#1a2530` | `#3fd0c2`, the glass's turquoise |
| `navy` | `#1f2d48` | `#7d9ccf` |
| `blue` | `#174a7a` | `#7db8f2` |
| `maroon` | `#35122a` | `#b5578f` |
| `bakelite` | `#5a3520` | `#d9a27a` |
| `rose` | `#c98393` | `#ffd6de` |
| `green`, as an enamel body | `#2c6b45` | `#9fe0b4` |
| `turquoise`, as an enamel body | `#26a195` | `#c4fff6` |

### Materials

Beside its colors, Neomod's style writes sixteen materials: what a thing is made of, and so how it behaves when it meets another (`docs/liven.md`, "Materials"). A material sets nothing of how a thing looks; its finish (rule 10) is drawn and its material is felt. Every member of the cast names one at its top, and a part of another substance that moves on its own names its own: a tree's crown is `leaf` on a `wood` trunk, a cart's wheels `rubber` under `metal`. A member you draw names one too, the nearest of these to what it is. They are lent to every style, as the palette is.

| Material | For | `bounce` | `friction` | `give` | `ring` | `weight` |
|---|---|---|---|---|---|---|
| `metal` | a bell, a coin, a key, a lock, a cart, a rocket | 0.9 | 0.3 | 0 | 0 | 4 |
| `glass` | a screen, a lens, a bulb, an hourglass | 0.9 | 0.15 | 0 | 0 | 2 |
| `stone` | a building, a hearth, a pot, a cup | 0.6 | 0.6 | 0 | 0 | 3 |
| `plastic` | a phone, a keyboard, a controller, a case | 0.7 | 0.3 | 0.01 | 0.2 | 1 |
| `wood` | a table, a board, a trunk, a handle | 0.6 | 0.5 | 0 | 0 | 1.5 |
| `paper` | a document, a card, an envelope, a book | 0.1 | 0.5 | 0.03 | 0 | 0.3 |
| `cloth` | a sofa, a bed, a flag, a rug | 0.15 | 0.8 | 0.12 | 0.1 | 0.5 |
| `rubber` | a tire, a ball, a cable | 0.85 | 0.9 | 0.06 | 0.4 | 1 |
| `flesh` | a person, an animal, a hand | 0.3 | 0.7 | 0.08 | 0.5 | 1 |
| `bone` | a skull, a jaw, a tooth, a bone under skin | 0.55 | 0.5 | 0.01 | 0.3 | 1.9 |
| `cartilage` | a nose's and an ear's firm insides, a disc in a joint | 0.6 | 0.6 | 0.1 | 0.5 | 1.1 |
| `muscle` | the red meat under skin, a tongue | 0.2 | 0.75 | 0.12 | 0.6 | 1.05 |
| `leaf` | a leaf, a petal, a blade of grass, a feather | 0.1 | 0.4 | 0.1 | 0.7 | 0.2 |
| `clay` | the dead soft pole: what stays where it is put | 0 | 0.9 | 0.2 | 0 | 2 |
| `jelly` | the ringing soft pole: what quivers | 0.4 | 0.5 | 0.25 | 1 | 1 |
| `air` | a cloud, a flame, a sparkle, a thought, and the interface drawn as a picture of a screen | 0 | 0 | 0 | 0 | 0.05 |

The hard materials bounce high because a bounce is one side of a contact: a contact gives back the product of its two sides, so a steel plate gives a ball back nearly all it brought and cloth gives back almost nothing. `give` and `ring` are apart because clay and jelly are both soft, and one stays where it is put while the other quivers. The numbers were settled on the Materials reel (`reels/materials.liven`).

## One ground and its shadow

Neomod has one look, the built-in style `neomod`: a plain deep teal enamel ground, `#2f4f5a`, the panel itself, one flat color with no pattern, with the slate blue `#5f7b86` as a second ground a movie may take. It has no twin, so there is nothing to switch to.

The look casts one hard shadow, straight down 6 px at 240 with no blur, at alpha 0.28 (`[shadow]` with `dy = -6`, `blur = 0` and `alpha = 0.28`). Every solid part throws it, and a part that moves throws its own as it moves. It is the panel's shadow, the enamel standing off the panel, and never a shadow on a floor: a scene that states its light draws none of it (see the chapter on light).

The ground is a middle tone, so a lamp does not show as light against it: that is why a lit part always sits on a dark part of its own thing.

## Light

Two words, kept apart. **The light** is what falls on things: it decides which of a body's tones a surface takes and where a shadow lies. **A lamp** is a thing that glows: a bulb, a tube, a flame, a screen's lit lines. A lamp is a part of a thing and has its own chapter ("Lamps"); the light belongs to the panel or to a scene, and these are its rules. They were settled on the spike `spikes/lighting/` (its turnaround, its room, its two figures at a distance, and the stills `swoop` and `shine` of its two faces), which nothing reads. How a movie states a scene's light, and the keys that draw each rule below from it, are in `docs/liven.md`, "Light: a scene's own".

**On a panel the light is the manner's own, and it is fixed.** It comes from the upper left. A body's shade is on its lower right, its shine at its upper left ("Drawing a thing", rules 4 and 5), and every solid part throws the look's hard shadow straight down ("One ground and its shadow"). A member drawn alone, an icon, a sign, an overture and the whole of the cast are on a panel. Nothing here changes how any of them is drawn.

**A scene states its light, once.** A scene is a place things stand in: a room, a street, a field, a floor with a wall behind it. It has a sky of its own, never the look's teal ground, and a light with a direction and an amount. The direction is the manner's upper left unless the scene says otherwise, so a thing carried from a panel into a scene is the same drawing with its shade on the same side. The panel's hard shadow is not drawn in a scene, on anything in it, a member's own shapes included: the one thing that changes about a thing between a panel and a scene is its shadow. A scene lit from the upper right has every shade side and every shadow on the left.

**A scene is never gloomy.** Its subject stands in clear warm light. Its edges may be a tone dimmer, and its dimmest plane is still a warm tone. The least light a scene has is the manner's two tones as the palette gives them, no darker.

**A body reads the light in two tones with a hard edge**, the shade on the side away from the light. Which side that is comes from the light and is never carried round as a part turns:

- *A limb* has a strip of shade down its side away from the light, whichever way the limb lies, so a leg reads as a column.
- *A block*, a chest or a pelvis seen in depth, has its edge at its corner: of the two faces that show, the one toward the light is lit and the other is in shade. While both faces still face the light, the shade is a narrow strip at the far side.
- *A head* has a crescent of shade at its side away from the light, and the neck under the chin is in shade.

A figure turned from the light has its chest in shade. That is right, and it is accepted: the manner is not after realism.

**A figure in depth has three tones.** A limb behind the body from the light, a far arm or a far leg, takes a third tone: its lit side sits a little under the body's shade, and its own shade side is one tone deeper again, never so deep that it reads as an outline. On `cream` the three are the body's `cream` and `cream-shade` and the far limb's `#b3ab93` and `#857e69`. Three is the most: nothing is shaded four deep.

**Tone has two causes, facing and distance, and they are never mixed up.** *Facing* is everything above: a surface turned from the light takes its shade. *Distance* pulls every tone of a far thing, its third tone and its shadow among them, toward the scene's sky and takes its saturation down, the farther the more. A far figure is pale and gray and still has its shade on the side away from the light; a figure in the same tones at every distance is only a small near figure. The ground goes back by the same pull, in tones close enough together that they do not read as stripes.

**Three shadows, each with its own name.**

- *The panel shadow* is the look's: straight down, hard, on a panel only.
- *A contact shadow* is where a thing meets a floor: one ellipse under it in the floor's own deeper tone, never black, leaning to the side away from the light. In a scene every flat thing that stands on a floor has one, and one is enough. A figure in depth, a member whose parts stand in the world, casts its true shadow in place of the ellipse: its own silhouette laid along the light across the floor in the same deeper tone, never longer than about 1.7 times the figure is tall, so the light never rakes lower than 30° over the floor. It is the one long shadow the manner throws, and only on a floor. Under it, where the figure touches the floor, a contact patch a tone deeper still: what stands within a hair of the floor, a planted foot, a wheel, the base of a pot, cast straight down, so it never leaves the thing and comes and goes with a step. A soft thing that rests on a floor may give there by `press`, flattening a little at its foot and spreading as it does: a tire, a belly, an egg that has just landed.
- *A cast shade* is one part's shade on the part behind it: an arm's on the trunk, a nose's on a mannequin's blank head, a brim's on a forehead. It is the outline of the part in front, moved away from the light, in the shade tone of the part it falls on and clipped to it. It is what makes a hat a hat and not a headband.

**Skin takes one shade from the light, the swoop, and nothing else.** A face is one flat tone but for it. The swoop is one bold cut-paper shape with an angle to it, in the skin's one deeper tone, hard-edged and never two deep. It begins as a wedge under whatever stands over the forehead, a hat's brim or a hairline: a few pixels deep on the light's side and deepest on the other, its lower edge one slanting sweep. It is carried round and down the side of the face away from the light and tapers to a point at the jaw, one sickle. Under a brim it is the brim's cast shade; with no hat it is the hair's.

- It is a deeper tone of the skin itself, never a gray over it and never paler than what it lies on.
- It lies under the features: a brow, a lid, an eye, a mouth and the hair are drawn over it and are not toned by it.
- It stays off the middle of the face. Both eyes, the mouth and a blush on the lit cheek are clear of it.
- It is not thin where it starts: a wedge that runs a few pixels deep under a fringe reads as a thicker hairline.
- Nothing soft, and no amount: it is drawn or it is not. No wash, no shade in a socket, under a cheekbone or under a lip, no shade off the nose, and no face split into a lit half and a shaded half.

A raised finger or thumb keeps the shade the finishes table gives it; the swoop is a face's.

**The shine answers the light.** A hat, like hair, wears the manner's pair of diagonal bands on the side toward the light ("Drawing a thing", rule 5), which ties a head to the light that shades the face under it. How strong a shine is in a scene is one amount, from none to the role's own `-shine`: on a black hat about half reads as a glint, and the whole reads as two stripes.

**A lamp in a scene tones planes only, and never a figure.** A lit lamp with a place tints the wall near it toward its color in two flat steps with hard edges, and the top it stands on, and that is all: no figure, no face and no thing standing by is toned by it. Daylight through a window is drawn the same way: the wall it reaches one flat lighter tone with a hard slanting edge, the wall the window is in one tone dimmer, and a lighter patch on the floor. A scene has its light and at most one such lamp.

**Hard before soft.** Every shade, shadow and patch of light is a hard-edged shape in a flat tone. Nothing here blurs, fades or glows; a gradient remains a lamp's and its halo's ("Lamps").

**Fine light is shed by size.** A cast shade, the swoop and a contact shadow are the full form's and are dropped where a thing is drawn small, as the sizes table drops the panel's shadow under 80 px. The two tones stay at every size.

## Lamps

A lamp is the manner's one effect that glows, and every kind is made from a stroke's `core`, clear colors and radial gradients.

- **A round lamp** is a `disc` of a radial gradient, a hot near-white center in its color: amber is `{ stops = [[0, "#fff3cf"], [0.55, "#f2b332"], [1, "#e58a1c"]], radial = true }`, green `{ stops = [[0, "#e9ffe9"], [0.6, "#5fd08a"], [1, "#3a8a58"]], radial = true }`. Its halo is a larger disc of a radial gradient that ends clear, `{ stops = [[0, "#f2b33266"], [1, "#f2b33200"]], radial = true }`, and both say `shadow = false`.
- **A tube** is one stroke with a `core`: the color, and a narrower near-white line down it (`#fff0f4` in pink, `#fff3cf` in amber). Its halo is the same outline drawn again under it, wider and nearly clear (`#rrggbbaa`), once or twice.
- **A lit shape** is any outline painted with a lamp's radial gradient, as the `sparkle`'s starburst is, over a halo disc.
- **A row of bulbs** is a line dashed into dots (`dash = [0.1, gap]` with round caps), with a `core` for each bulb's hot center and a wider dotted line under it for the halo. It is a lamp, never texture, and is drawn only where it is a thing's one lit part.
- **A lamp that is out is still there.** Its glass is drawn dark where the lit lamp was, `#6e5220` for amber, and the lamp and its halo stand over it.
- **Lamps are sparing** ("Drawing a thing", rule 9). A lamp goes where the thing has one, and a tube is a sign's legend on its board. A neon frame round a thing that is not a sign reads as a badge and is not drawn. A shine is not a lamp: it is the enamel catching the light, unlit, and is drawn on what is glossy ("Drawing a thing", rules 5 and 10) whatever lies under it.


## Jaunty: one way, done well

Neomod's jauntiness is one way, done well (rule 2): an angle, a lamp, or one of the ways the rules of drawing give a thing that cannot take an angle, its two tones and shine, its company, the people's attitude or its swoop; a turn only where the eye sees its reason. A member needs one, drawn strongly enough to read at 64 px. A member with none, or with each faint, is not finished; a member that piles three up is trying too hard and gives one up. The angle, the lamp and the turn were settled on the spike `spikes/drawing-manner/neomod/jaunt/` (`judging.liven`, `judging-64.liven`, `walk.liven` and their cast members), and the rest on `spikes/drawing-manner/neomod/language/` (`rev2.liven` and its cast members), whose drawings are the examples named here. Nothing reads from either spike.

**An angle.** A thing with a straight edge takes its tilt in its body's top, never in its footing: `cart-jaunt`, a tub whose open top rises toward the front over a level chassis and two wheels on one line; `play-jaunt`, a navy board cut on a tilt under its tube; the cast's `folder`, `document` and `clipboard`, each a body cut on a tilt. A living thing is never cut or faceted: `horse-topped` and `horse-faceted` stand on the judging sheet as what was turned down.

**A turn, with a reason.** A part turned for what it is doing, or the whole of a thing with a reason to lie off true: the cast's `rocket` flying at 45 degrees, its `wrench`, `key` and `paper-plane` lying where they were put, the `globe` on its tilted axis, `bolt-jaunt`'s zigzag striking at a slant, a hand caught mid-wave. A turn is never given a thing only to make it jaunty: the face, the headphones, the heart and the shield were each once turned for their way, and each is drawn standing true (`face-arc`, `headphones-true`, `heart-true`). A living thing takes the people's attitude or a swooping tail or stem before any turn, and a figure's head cocked or hat tipped as a person's is. The footing never turns: the pin and the cart were first drawn tipped, and were turned down.

**A lamp.** One dash, the part the thing already has, on a dark part of its own (rules 4 and 5):

- *A thing.* A dot in its hardware: the cast's `watch`, its amber lamp lit at the hub; `house-jaunt`'s window lit amber in a black bezel. A thing with no lamp of its own takes none: the cast's `stopwatch`, `bell`, `coin`, `mouse` and `bug` are enamel, their hubs, buttons and wheels in steel or a cap color. A line along what it wears: `cart-jaunt`'s pink tube on the navy rim band of its tub.
- *A sign.* A tube bent into the sign on a navy board cut on a tilt (`play-jaunt`, a lit legend, which takes the angle with its tube), the sign itself lit where it is a lamp (`bolt-jaunt`, a zigzag painted with a lamp's gradient over a halo, on no board). A lit legend is a sign's custom, not its law: a sign that is not a legend on a board is enamel, jaunty by its two tones and its shine, as the cast's `heart`, `shield`, `star` and `pin` are.
- *An animal.* Its eyes, where they are lamps that read (`owl-dash`, the cast's `cat`, `owl` and `frog`). An animal whose eyes do not read as lamps carries no lamp and is jaunty by its two tones, its swoop and the people's attitude: the cast's `dog`'s collar is red enamel and its `horse`'s blanket plain navy.
- *A plant.* Its fruit, where it reads as a lamp (the cast's `tree`, its three red apples). A bloom is enamel, in two tones with a shine at its center, and a plant takes no added lamp; it is jaunty by its swoop and its split leaves.
- *A person.* A short line on something worn, in place of the small lamp of the old accessory, which does not read at 64 px: `dude-dash`'s turquoise pocket square at the lip of the breast pocket, `gal-dash`'s pink necklace under the sweater's neck. A tie bar, a hair band, a watch band would do the same. Or no lamp at all and a turn: a head cocked, a hat tipped. The small form, the bust, keeps its one way and draws it heavier, so it reads at 48 and 24.

**A shine.** A round or glossy body is jaunty by its two tones and its shine ("Drawing a thing", rules 4, 5 and 10): the pair of diagonal bands at its upper left in a tint of its surface, as the glass of the `laptop` and the `display` takes them, and as the cast's `heart`, `shield`, `sun`, `bell`, `bulb` and `button` take them in pale pink, cream or brass, with `face-arc`, a true yellow round with the people's face, among them; the `moon`'s crescent and the `coffee`'s surface keep the arc and its dot, a round shape in a tight spot. A round thing takes this before a lamp it does not have, and never a turn. A matte part, a fur, a feather, a cloth or a sheet of paper, takes none, however round.

**Company.** A thing that cannot carry an angle stands on or in one that can (rule 6): `target-shaded` on splayed hairpin legs with a dart in its bull, `pin-map` with its point on a map tile lying at an angle, the cast's `coffee` on its saucer. The company carries the angle, so the thing itself stands true.

**Attitude.** A thing with a face is jaunty by the people's face (rule 7): `cat-mod`'s half-lidded wedge of a head, `face-arc`'s raised brow and one-sided mouth.

**A swoop.** A thing with a line of action is one bold curve (rule 8): `arrow-swoop`, one curve pointing right with a lamp in its head; `tulip-mod`'s stem; `sprout-mod`'s stem out of its wedge of soil.

Two ways at once are drawn only where both belong, as a lit legend on its tilted board. On the spike `house-jaunt` keeps both its tilted front and its lit window, and `stopwatch-jaunt` two dots, which the user named; a new member is drawn with one. A lamp or a turned part goes on one part of the rig, never across two, so it moves with its part and the rig keeps its contract row. The check is the standard a lit legend is judged by, with its glyph drawn a little heavier than the cast's (`check-jaunt`, 27 px at 240).

## Shapes

- **A thing is a few large blocks filling its box** ("Drawing a thing", rules 2 and 3): wedges, bars with round ends, lenses, fans and domes, each one of the thing's own parts, never a traced outline.
- **A body has two tones**, a lit enamel and a shade one step darker with a hard edge between: a straight-edged thing its side or under plate, a round thing its shaded lower right, a leaf, a petal or a beak split down its middle, and a face one flat tone under its swoop (rule 4). A glossy body takes its shine at the upper left (rule 5).
- **A body that takes the angle is a `path` cut on a tilt**, its corners rounded by `radius`, standing on a board or plate of the same cut where the thing has one: a document is a cream sheet clipped to a putty board, a folder's front is cut on a bold tilt over its back, a chat is a tilted bubble.
- **A dial has its bezel**, a black ring round a cream face; hands are black, a needle may be a cap color.
- **Two figures.** A person, `dude`, is a console operator of the period: a maroon jacket cut wide at the shoulder, a cream shirt's V and a black tie, dark slacks, hair in one swept piece, the face every Neomod person wears, and his jacket's top button lit. A robot is a cream helmet with two lamps for eyes in a navy visor, a coverall with a number plate, steel arms, black boots under its hem, and no skin. A robot's face is hardware; a person's face is drawn ("People and animals").
- **A sign is a lit legend or enamel.** A check, a cross and a play are a lit tube bent into the sign, on a navy board cut on a tilt. A sign that is not a legend on a board is enamel in two tones with a shine, and nothing on it is lit: the heart true in its paint, its shaded side on the lower right; the shield rimmed in cream and halved into a blue and a navy half; the star's five points each split into a lit and a shaded half; the pin true in its paint with its point on a map tile lying at an angle. An arrow is a roadside sign's, one swooping curve in its paint, shaded and shined, with one amber lamp in a black bezel in its head. A warning is a yellow triangle with a black exclamation mark, a thin red tube of neon running round it on its navy rim. The legends, the heart, the star, the pin and the arrow each take their paint through `paint`, which paints the tube or the enamel. The emoji `face` is a true round in its paint with a shine and the people's deadpan, half-lidded eyes, a raised brow and a mouth turned up at one end, nothing lit: a sign, not a person. A face is never lit at its eyes, which reads as a glare.
- **Tech is a panel.** A chip is a navy package with brass pins and a green lamp in a bezel; a code console and a laptop are a putty case round a navy screen whose lines are lit in turquoise, the console's with an amber block for a cursor. Every device is drawn so: a putty case cut on a tilt round a navy screen, the screen the slot a movie fills and at rest plain navy glass with its shine, two short diagonal turquoise bands at its upper left, the second shorter, which is not a lamp, so a device whose glass shows nothing is jaunty by its case's tilt (lines of text stay on `code` and `terminal` alone), save a tablet, which shows a home screen of small steel tiles with a few lit, and a watch, which shows the time, a cream dial with twelve marks and black hands at 10:10 round an amber hub; a device shows the feature it is named by, a mouse its wheel and cord, a handset its two plain cups and a cord in one easy loop, laid on a slant, earbuds the two buds alone, one upright and one leaning across it, each a head on a long stem with a grille slit and no round on it, their case shown only in `closed`, a server its rack ears and vents, a microphone its grille in its yoke; a device with no screen carries a green lamp or turquoise tubes as its lit part, as the earbuds' case and the speaker's waves do, and a server's three lamps, which `blink` dims in turn, are one lit part, the row of them. A row of bulbs that has to keep its count at every size is drawn as one lamp disc a bulb, not as a dashed line (see "Known gaps in the engine").
- **An interface is lit in turquoise, and its siblings differ by their own.** A window and a browser are a putty case cut on a tilt with three black buttons in its bar over a navy pane, the slot `screen`, whose page is lit in turquoise, each told apart by what only it has, never by a different filling in the same frame: a window has a centered title, a steel sidebar with one row picked in cream and a grid of turquoise icons with their names; a browser has a steel tab strip with the open tab joined to a toolbar of back and forward arrows and a cream address field with its lock, over a page of a strip of links, a picture and text. A terminal is dark all through, a black case over a navy pane, with turquoise `$` prompts set in IBM Plex Mono, steel output and an amber block cursor. A line of text is a bar set to its board's tilt, `hood` or `steel` and unlit. **Where the word is the widget, it is a word**: a button's label, `OK`, and a field's typed text, `Hello`, are real `text` in the style's face, as a terminal's `$` and a badge's count are; prose, lists and output stay bars. The one lit part of a piece of interface is turquoise: a banner's sender tile in a black bezel, a field's focus tube and its caret, read as one lit field, a button's cap, a switch's track when `on`, a progress bar's fill, a menu's pick, an app tile's glyph of three solids on its navy tile, with a red badge and its count half off its corner, and the lamp of a pointer's head. A switch is a toggle, a cream knob on its steel side in a navy channel, a short turquoise tube, the I, lit on the dark half when off and a bar on the lit half when `on`; it stands level, its housing's top cut on a slight tilt. A banner comes from an app: its navy tile with the three solids and the red badge, a bold title over a body line, and a time stub at its top right. A progress bar is a barber pole, broad cream stripes on its turquoise fill, resting three fifths full. A menu is a navy title tab in a steel bar dropping a putty panel, with shortcut stubs at the right, a separator, a check and a submenu's chevron. A button's cap stands on a darker side drawn under it at the cast member's root, which alone carries the shadow, and `press` sinks the cap onto it.

## People and animals

**A person is the console operator's build.** Enamel clothing cut with a silhouette, the body's garment cut on a slight tilt as every Neomod body is: a jacket wide at the shoulder, a sweater, a dress fitted at the waist, a vest over a shirt, a tee, each showing the one feature that names it, a neckline, a placket and its buttons, a pocket, a bib, a collar or a waist. A torso is no wider than about one and a half heads' height, and the legs are long enough to read as legs, so a person stands up off the ground rather than squatting on it. A garment near the slate ground's value takes the lighter or more saturated enamel of its family. A neck, hair as one piece, hands as discs, shoes as small slabs. On a panel every solid part casts the one hard shadow straight down; a face's features cast none.

**Skin is one of two tones, gray or yellow, and never a flesh color.** Every person takes its skin through a `skin` param, painted `$skin` wherever skin shows (the face, the neck, the lids, the hands), whose default is the palette's `skin`, the gray; a sprite chooses the yellow with `with = { skin = "skin-yellow" }`, or the gray by name with `skin-gray`. One person's skin is one tone throughout.

**A person has a drawn face**, the same on every person, `dude` included: two black eyes under lids of skin, a brow raised, a mouth turned up at one end, Tooled's deadpan in enamel. Brows, lids and mouth are each one path, so a pose morphs them; the eyes are a part of their own, so `blink` closes them.

**A figure is jaunty in one way, and where it is lit, its lamp is on something dark of its own.** On a person the lamp is a short tube on something worn, a pocket square, a necklace, a tie bar, a hair band, a watch band, long enough to read at 64 px; a person with no lamp takes a turn instead, a head cocked or a hat tipped. On an animal the lit part may be its eyes, where they read: the cat's two green lamps with black slits, the owl's amber eyes, the frog's one amber eye. An animal whose eyes do not read as lamps carries none: the dog's collar is red enamel and the horse's blanket plain navy. A lamp is a radial gradient with a small halo behind it; one too small to read at 64 px is no lamp (rule 4), and an animal whose lamp does not read takes the people's attitude instead, or its tail in one swoop ("Drawing a thing", rules 7 and 8).

**People differ by clothes, hair and stance, not by face, and each is the same person in every style.** The cast's fifteen people, five pairs of a man and a woman and five drawn as neither, each keep the hair, the garment, the accessory and the rest stance of the identity table in `briefs/liven-rigged-cast-brief.md`, and the colors of its family map in Neomod's enamels: green `green`, red `red`, blue `blue`, yellow `yellow`, pink `rose`, cream `cream`, brown `bakelite`, dark cloth `hood` or `navy`, dark hair `black`, yellow hair `brass`, white hair `cream`. The one departure is the dude, whose jacket stays `maroon`, the color this manner names him by. Each takes its main color through a param of its own (`shirt`, `dress`, `jacket`, `top`, `shirt`, `dress`, `vest`, `cardigan`, `sweater`, `blouse`, and `hoodie`, `pullover`, `coat`, `sweater`, `overalls`), and stands with the stance the table gives it.

**An animal is a silhouette in profile, built of a few large blocks** as the people are, a wedge of a head, a block or a lens of a body, a fan of a wing, a tail in one swoop, filling its box. Its body is one color in two tones, lit and shade with a hard edge between, with caps of color, its parts told apart by their tones and their shadows: the wing over the belly, the near legs over the far legs in a darker tone. Its face wears the people's attitude: lids half down, a mouth turned up at one end. The cat stands with its head turned to us, so it can walk. Its face is plain but present.

**An animal rests in the pose that names it, and no two share a body.** The butterfly is seen from above and stands true, both pairs of wings spread, the forewings lit and the hindwings a tone darker; the snake lies straight along the ground, never arched, a thick tube with a darker underside, its big wedge of a head lifted at one end; the hummingbird hovers, drawn as large as its box allows, wings raised as two broad blades, its body leaning forward because it is in the air; the clownfish hangs level, a lens in two tones; the flamingo's neck is one bold S over a fan of a wing and a darker belly. The duck is a mallard with a `bakelite` breast. The dog is a `brass` block of a body with a head cut on a rise and a hanging ear, the horse, in `bakelite` with a `black` mane and tail each one swoop, a wedge of a neck on four sturdy legs, the rooster a bird's legs under its sickle tail: each its own body, never one quadruped or one bird recolored.

**A bird in the air casts the same shadow it casts perched.** The hard shadow is the enamel standing off the panel, not a shadow thrown on the ground below, so a flying bird's parts each throw it 6 px straight down as they move, the wings' over the body and the body's onto the panel just under it, and nothing falls on the ground beneath. A movie that wants a bird's height to read draws the ground and its shadow as things of its own.

**A near limb joins the body it grows from.** A near leg overlaps the body at its joint, so no ground shows between them and the animal reads as one. A gap of ground may part a head, an accent or a far limb from the body, never a near limb.

**Every figure is drawn ready to rig**, with the parts and joints of the built-in cast's people and animals.

**A member built from people draws them as their own files do, and the whole is jaunty in one way.** A bust, a crowd or a figure at a desk takes its person's head, hair and garment cut on the tilt from that person's file, at a larger size where the head is the subject; the people overlap as solid enamel parts, and the whole thing has at most one lamp, a person's dash on a bust or in a crowd, a lamp on the desk worker's laptop. A hand alone is built of blocks in its skin, a fist or a palm with bar fingers, out of the dude's maroon sleeve with a cream cuff and a brass link: the thumbs up a block of a fist, its thumb one piece with the back of the hand; the pointing hand its first finger a long bar straight up; the waving hand leaning mid-wave, two short turquoise arcs beside it its one lamp. A hand is caught in the middle of what it does: its measures are taken from a real hand, its thumb bends only as a thumb bends, and no two of its fingers are the same length or stand at the same angle.

**The smaller forms drop the shadow and the halo and enlarge a thing's lamp**, so the lit part still reads at 48 and 24 px. A person's dash is drawn heavier in the small form, as a thing's lamp is enlarged, so it reads at 48 and 24, and a person jaunty by a turn keeps the turn. A person's small form is a bust, the hair's own shape over the face, with the hat or the bun where it has one, over the garment's shoulders cut on their tilt, and its dash on the worn thing, or at the bust's lower edge when the worn thing lies outside it; its mark is the same bust with the eyes, brows and mouth shed. An animal's small form is its own silhouette cut down, keeping the one feature that names it and its lit part.

## Plants

**A plant is enamel masses on a stem, with the hard shadow and no line.** A trunk is `bakelite` and a stem `green`, its crown, leaves and petals solid parts in their own enamels, every part throwing the one hard shadow straight down (rule 3), so a mass is told from the mass behind it by its color and by the shadow it casts onto it, as a wing is told from a belly. A plant fills its box with few large parts, a large bloom, big leaves split down the middle and one stem that swoops (`tulip-mod`, `sprout-mod`, `rose-mod`). It keeps its own silhouette and is cut on no tilt, as the people and animals are; a pot under it is a body in two tones and stands true. Every plant stands on one foot line, y = 114 in the 240 box, 6 units above its bottom edge, at rest and in every pose.

**A trunk is one piece widest at its foot**, tapering to the fork and splitting into its limbs, each limb one piece with its twigs, the left climbing into the crown and the right running out under it to a `perch`. A stem is a part with round ends, or a path that widens where a leaf leaves it.

**A crown is one large mass, never a cluster of discs.** The tree's crown is one true round in two tones as cut paper is, its lit half on the left and its shaded half cut on a lean on the right, with the glass's shine on its lit half; the trunk runs up into it and forks into angular branches drawn over it, as the period's trees are. A bush is a low mound of lobes in two greens, and a pine a cone of three tiers, each split into a lit and a shaded half. A crown is never a cloud of balls: a lobe cut deep enough to be a half circle is a disc, while a shallow lobe, a quarter of a circle or less, is a clump of leaves.

**A leaf is one enamel piece with a point**, a lens, a teardrop or a blade, split down its midrib into a lit half and a shade half one step darker ("Drawing a thing", rule 4). A petal is one piece repeated in a ring, and two rings of the same petal in two enamels, `yellow` over `orange`, are a head.

**A plant's one lamp is the tree's fruit.** A plant has no part that is on, so it is lit only where a part reads as a lamp, on something darker than itself (rules 4 and 5): a tree's fruit is three apples, each a lamp lit red with a small halo, and in `blossom` the same three lamps lit pink. Every other plant is enamel: a sunflower's center is brown with a shine among its petals, a cactus's flower pink on its crown, a bush's berries red with a shine each, a seaweed's bladders `brass`. The crown and the stem are never lit, and a pose that turns the season recolors the enamel (`autumn` to `orange`, `yellow` and `bakelite`, `blossom` to `rose` over `maroon`) and never adds a second lamp.

**A painted bloom is enamel in two tones of its paint.** A flower, a tulip and a rose take their bloom's paint through a `paint` param, a daisy's `white`, a tulip's `pink` and a rose's `red` by default. A daisy's eight petals are each split into two tones of the paint round an amber center with a shine; a tulip's cup is three pointed petals in two tones with a shine; a rose's bloom is layered petals round a lighter curled heart. None is lit. A plant with no bloom is enamel too: a mushroom's cap is a red dome in two tones with cream spots and a shine. Every plant stands true at its foot and takes its way from its two tones, its swoop and its split leaves: the bush, the fern, the grass, the leaf, the pine, the seaweed, the sprout, and the potted plant above a pot that stands true. A fan of leaves or fronds, as the grass's and the fern's, is one upright drawing fanned by its parts' tilts, so the fan sways as it was drawn.

**A bud and a wilt are poses of the bloom, and the lamp goes with it.** `bud` hides the open head and shows a shut one in its place, in green enamel sepals, the leaves held up, so the bud is unlit; `wilt` hangs the head face down from its neck, the stem bent over and the leaves drooped, the tulip's petals parted and the rose's back petals dropped to the ground. Both change only opacity, color, tilt and scale, so a movie goes from one to another by `[[go]]`. A leaf's `autumn` turns its blade `orange` and folds its tip down.

**A plant is rigged as a body of parts, each jointed low on it** ("Rigging and motion"): the whole plant in its `stem`, jointed at its foot on the foot line, each leaf where it leaves the stem, a `bloom` at its neck, a tree's limbs at the fork and each mass of its crown a part of its own inside the `crown`, so `sway` leans the trunk from its foot, the limbs and the crown a beat behind and each mass later and a little further, the top one last, and the overlap holds at every lean so a crown never tears; each mass's shadow follows it. `grow` rises from the foot by scale, the stem first and the crown opening over it. A gesture can only dim what it plays on, so a leaf that `shed` drops rests behind the crown's lower edge, drawn before it and hidden by it, and is carried down, faded out near the ground and brought home unseen.

**The smaller forms drop the shadow and the halo and enlarge the lamp, and are the plant's own silhouette cut down, never a pile of discs.** At 48 px a tree is its trunk and fork under its round crown, with its apples larger lamps; at 24 px a thick trunk under the round and one lamp. A sunflower is its head of fewer petals round a larger center on its stem, then a ring of petals round the center on a stem.

## Faces

Titles are set in IBM Plex Sans Condensed Bold, the style's face (`[type] font = "IBMPlexSansCond-Bold"`), for the signs' block capitals. Names under things are small engraved capitals, white, widely spaced: IBM Plex Sans Medium capitals tracked 240 where a movie sets them as its own text.

## Sizes

Neomod was settled at 240 px, and that is its first register. A member has two forms at most, each drawn in the full form's 240 units, so a form is a redrawing rather than a scaling. The full form is always drawn and is the one form a member must have. A small form is drawn only for a member whose full form fails shrunk to 48 px, and it serves every height under 80, 24 px included. The mark is no longer required: the sizes sheets of the whole cast (`liven sheet --sizes`, 2026-11-28) showed a small form at 24 px reading as well as a mark at 24, and often better, since it keeps the lamp where it stands and the parts the mark merges. The marks the cast carries stay in their files until the tuning round says which go; a new member is drawn with no mark.

- **Full**, at 80 px and up, and at every height for a member that holds shrunk: every part, every lamp with its halo, the cast shadows, the name under it at 96 and up. Below 160 px the fussiest parts are shed with `shed_below`, as a robot's hands and the engraving on its number plate are. On the sheets the bell, the battery, the bug, the cursor, the database, the display, the camera and the button hold at 48 with no second drawing.
- **Small**, under 80 px, drawn at 48 and read down to 24: the body, one or two parts and the lit part, larger. No halo and no cast shadow. A document keeps its clip and lamp and two lines; a gear's green center grows; a person is a bust with its dash drawn heavier; a clock loses its hours and keeps two heavier hands and its badge with a larger lamp; a lock's keyhole grows; a robot loses its antenna and plate; a rocket's flame is one heavier tube. Every person needs one, since a standing figure at 48 px is a sliver; so do the browser, the chip, the desktop and the bar chart, whose full forms are noise at 48.
- **Mark**, under 32 px, drawn at 24, in the members that still carry one: the body's silhouette and the lit part as large as it goes. A document is a cream board, the clip with its lamp and one orange line; a folder its two parts and a green lamp on a navy round; a chat a bubble and three bulbs; a clock a plate, a face, two hands as one stroke and the badge with its lamp; a lock a body and a round lamp; a gear a wheel, a navy hub and a green lamp; a robot a helmet with two eyes over a coverall; a rocket fins, hull, nose, a lamp and a lit drop for a flame. Not drawn for a new member.

**The lit part is held in pixels, never under about 4 px across, and the smaller the thing, the fewer its parts.** The one way a thing is jaunty survives to 24 px and is kept: it is what still says Neomod when nothing else is left.

| | Large | 96 px | 48 px | 24 px |
|---|---|---|---|---|
| Parts | every part | every part, the fussiest shed below 160 | every part, or the small form's where the full fails | the small form's, read small |
| Halo | yes | yes | none | none |
| Cast shadow | 6 px | 2.5 px wanted | none | none |
| Lit part | as drawn | as drawn | larger | the small form's, at least 4 px |
| Name | 19 px | 10 px | none | none |

A cast member's file says it as Tooled's does (`docs/liven.md`, "A cast member's sizes"): its own `[[shape]]` is the full form, with `height = 240` and `lines = "scale"`, and `[form.small]` with `under = 80` gives its own shapes, drawn in the same 240 units, as does the `[form.mark]` with `under = 32` a member still carries. A sprite asks for its height with `size`, and the engine picks the form with the smallest `under` above it. `lines = "scale"` is needed though the manner has no line, because a corner's radius follows the sprite's size only with it. A small form and a mark say `shadow = false` on every shape, since the shadow does not shrink with the thing (see "Known gaps in the engine").

## The label

A thing carries its name under it at 96 px and up, as `label = true` on a sprite draws it: the cast member's `label` word in capitals, tracked 240, in `letter`, as the look's `[label]` says (`case = "upper"`, `tracking = 240`, `color = "letter"`). Below 96 px there is no name.

## Wobble

0, the style's `[drawing] wobble`, which is the only key Neomod's `[drawing]` sets, since the manner has no line. Hardware stays true while it moves: what gives a moving thing life here is its lamps, not a bent outline.

## Rigging and motion

Each moving part is a separate shape with its pivot where it turns: a clock's needles at the hub, a lock's shackle at its foot, an arm at the shoulder, a rocket's flame at the engine's bell, a folder's front at its hinge, a gear's wheel and hub about the center. Each carries an `id` that names it, so a movie's acts and formulas can reach it as `<use>/<id>`. A thing moves by those parts and nothing else:

- **A part turns about its own pivot**: the needles, the gear as one wheel, a robot's waving arm.
- **A part slides along its own line**: a lock's shackle lifts out of the body and drops back.
- **A part swells from where it leaves the body**: a rocket's flame flickers by its scale.
- **A lamp comes on and goes out.** This is the motion Neomod has that Tooled does not. A clock's lamp comes on in its badge and breathes, a gear's green center glows as it turns, a chat's three bulbs light one after another as someone typing, a lock's keyhole goes dark while the shackle is up, and a robot blinks. A lamp goes out by the `opacity` of the lamp and its halo over the dark glass beneath them.

The hard shadow follows each moving part, since a part is its own shape.

A member that moves is rigged in its file: its parts, `[group.<name>]` each with the `joint` it turns about, its poses, its gestures and its slots (`docs/liven.md`, "Rigging a member"). A rigged member is drawn to these rules:

1. Each part that moves is its own shape or group, never one path with another.
2. A limb is a part with round ends, or a part that overlaps its neighbor at a round joint, so a turn opens no gap; the overlap is a rule of draw order as much as of shape.
3. A face's brows, lids and mouth are single paths, so a pose morphs them.
4. A part seen hinged from the front is drawn foreshortened, with few lines running across the fold, or its outline morphed by `d`. An eye's lid is a part of its own clipped to the white, which `closed` brings down by its group's `at`, with a lash line across its edge so a shut eye reads as an eye.
5. Neomod has no light edge: a part is told from what lies behind it by its enamel's color, and by the hard shadow it casts as it moves.
6. The full form is rigged; the small and mark forms rest.
7. A limb bends wherever a real one does. A person's arm is an upper arm at the shoulder, a forearm at the elbow and a hand at the wrist; its leg is a thigh at the hip, a shin at the knee and a foot at the ankle, the shoe the foot's. An animal's leg is a thigh at the hip and a shin at the joint mid-leg, which holds the paw or the toes. A member is never given a limb in one stiff piece.
8. `walk` is one stride: a leg sweeps back planted at an even pace, its shin turned back against it so the foot stays level, and comes forward with its knee bent, the other leg half a stride behind, while the body sinks a little as the legs spread so the planted foot stays on the ground. A person steps toward the right and an animal the way it faces; an arm that rests on a hip or holds a thing does not swing. A gait that carries the member along states its `stride`, the px one play carries it drawn at 240, worked out from the leg that makes it, so a movie carries the sprite that far each `span` and the planted foot does not slide.
9. A bird flies by its two wings, each a part that turns at the shoulder. The far wing is drawn behind the body in an enamel the near wing is not (`steel` behind `maroon` or `navy`, `black` behind the flamingo's `pink`), hidden by the body at rest, so the two tell apart in the air by color and by the near wing's shadow on the far. A wing's folded and spread outlines are written along the one line out from the shoulder, so the morph between them in `flight` never twists. `flight` lays the body as the bird flies (level, tipped up to hover, stretched out), `fly` is one beat a movie plays with a count, and `take-off` and `land` are played as a go starts. Where turning a part cannot carry it where flight needs it, as a flamingo's S of neck drawn out level, the pose morphs the part by `d` and moves the parts at its end by `at`. A beak is two halves, the lower the part `mouth`, hinged at the gape, so `sing` opens it. The lit eye goes with the head wherever flight carries it.
10. An animal moves by its own gait, every limb taking part, and a gait is judged as a strip of frames rather than as a file. Four legs step in their real order: the horse's walk four beats a quarter apart, the turtle's crawl in diagonal pairs, the far legs `black` behind the near, each leg's shadow falling on the one behind it as it swings. Where a foot is down for more or less than half the stride, as in a gallop, its leg's tilt is a triangle written as `swing` accents whose sizes are its harmonics; where the gait is uneven by nature, a hop or a leap, `body` takes a horizontal `by` against the even carry, so the feet stand still while they are down. A swim runs a wave down the body to the tail with the fins working, and a slither runs humps down a body of rounds, each round a part of its own (`segment-1` behind the head), its `stride` the speed the humps travel back so each stands still on the ground. A body of many rounds casts one shadow: an under-layer of rounds carries it, and the rounds painted over them cast none, so the tube reads as one enamel piece rather than a string of beads. A stack of like parts that make one thing casts one shadow the same way, from its foot: a database's three discs touch at rest and only the lowest rim throws it, so the cylinder reads whole. A butterfly's wings beat by a two-number `scale` through edge-on; a rest cannot be restated by a pose, so its far wings are drawn already leaning back from the near. The lit eye goes with the head through every gait.
11. A thing on a screen moves by what it does, along its board's tilt. A fill that grows along a track is posed by its own `size` and `at`, never a scale, so its round end stays round, each pose's `at` climbing the tilt with the fill's middle, and its `empty` pose puts the part out too, so no sliver is left. A line that lengthens as it is typed is jointed at its left end and grown in overlapping steps of a two-number `scale`, the cursor riding its end. A pointer and a pointing hand are jointed at the point that clicks, so `click` dips them there. A gesture only goes out and back, so a step that should stay, as a menu's pick moved to another row, is a pose; `choose` steps the pick down a row along the tilt and back with a flash, and `launch` hops an app tile twice.

Every member shares a name with the built-in cast and carries its rigs, the same parts, slots, poses, gestures and params under the same names, so a movie written for `folder` or `laptop` in another style plays the same in `neomod` (`docs/liven.md`, "The built-in cast's rigs"; `Tests/LivenKitTests/CastRigTests.swift` holds them in all three styles). Where Neomod's drawing has no shape a part needs, the least is drawn that gives it one: the robot's boots, which its legs swing. The `rocket` flies up and to the right: it is written standing on its tail and its part `mark` turns the whole of it 45 degrees, its part `flame`, hung at the bell, is put out by pose `off` and lit again by a go back to `rest`, and `flicker` makes the flame leap. The `gear` has a part `wheel` that `turn` moves on by one tooth and back, and that a movie keeps turning by reaching it as `<use>/wheel`.

**How Neomod moves.** Neomod's `[motion] jaunt` is 0.25, a quarter of the laws' full measure (`docs/motion.md`, "The dial"). It was set from below on the spike `spikes/jaunt-neomod/`, six of the cast (the lock, the cart, the phone, the gal, the dog and the tree) making the same six moves at 0, 0.15, 0.25, 0.4 and 0.6: 0.25 is the least at which a wind and an arc are there at all, felt rather than seen. 0 and 0.15 read as the plain move; at 0.4 and 0.6 the wind and the arc are seen, and were passed over. Nothing in Neomod is ever set higher to make a movie feel more alive (`docs/motion.md`, "Restraint").

Neomod's style carries nothing (`[motion] carriage` is not written): each thing takes only what its move brings, `settle` on a landing, `roll` on a rolled thing and `face` on a dart, at their default amounts. `settle` as the style's default was passed over, since at 0.25 it adds under a degree to a living thing and nothing to metal, plastic or wood; `settle` and `lean` together were passed over, since `lean`, at the 0.5 it was drawn at, tipped every thing 6° to 11° at each start and stop, which is seen and is the opposite of standing true; its default came down to 0.25 on that sheet. No material was moved: nothing read as rubber or jelly at any setting drawn.

- **Hardware** moves by the laws that deform nothing. Its metal and plastic give nothing, so the dial changes only its time by weight, a short wind before it goes, the arc of a hop or a toss and a true stop. A heavy lock arrives a frame after a light thing; it never wobbles.
- **Living things** move the same way with a little give: a settle of under a degree where a person, a dog or a bird lands, by its material. Wood gives nothing, so a tree stands as hardware does. Squash, stretch and a ring are kept for what is truly soft or truly struck hard, and a movie gives them by a thing's own `carriage` or `behave`, never by the style.

The shared gestures follow the same laws at that setting, each by one rule written in its arithmetic, and each is the plain gesture at `jaunt` 0:

- `nod` winds back by `0.08 × jaunt` of its turn and settles after by a swing of `4 × jaunt × give` degrees over `0.3 + 0.5 × ring` s; ears or an antenna hung from the head take that settle `0.04 × jaunt` s later.
- `wave` winds the forearm as the nod winds; a hand beyond it follows `0.04 × jaunt` s later and swings a further `jaunt × give` of the forearm's swing.
- `pulse` and `take` wind back by `0.08 × jaunt` and settle after as the built-in `pulse` move settles, the parts kept together by a `by`.
- `shake` is unchanged: it is a swing with no wind, and it stops true. `blink` is unchanged: a lid closes and opens, with nothing to wind or settle.

`walk`, `flap`, `sway`, `grow`, `land`, `flicker`, `ring`, `wag` and `type` were each judged for intent, weight and settle on the spike `spikes/jaunt-gestures/` and passed as they were.

**A lit part is not a pose.** Each member's lit part is its signal, and it is on at rest in every form. A lamp coming on or going out is a movie's own act on the lamp and its halo, as `Examples/neomod.liven`'s pilot lamp is, and only the members whose contract names it carry `lit`, `chip`, `microphone`, `webcam`, `goggles`, `bulb` and `brain`: the chip's, the microphone's and the webcam's lamp, on at rest, at full with its glow out round it, the goggles' glass glowing from within, the bulb's lamp, on at rest, at full with its halo and its rays out round it, and the brain's folds in the lit color. The emoji `face`'s `blink` puts its eyes out over their dark glass, and the rocket's `off` puts out its flame.

## What Neomod does not do

- No outline and no light edge. Nothing is drawn in line but a lit tube.
- No wobble, no stitching, nothing made by hand. Every edge is true.
- No gradient ground. A ground is one flat color; gradients are for a lamp and its halo only, and a wall a lamp lights is flat steps of tone.
- No print effects: no grain, no overprint, no color off its register.
- No lettering from a sign: no script, no letters on discs. Names are engraved capitals.
- No lamp on a pale part. A lamp or a tube sits on something dark, or it is not lit.
- No more than one lit part to a thing but a flame, and no more than one starburst to a sheet.
- No thing with no way at all, and none that piles its ways up; and no tile under every thing: a thing has its own silhouette.
- No turn without a reason the eye can see, and no whole member turned as a device to give it a way.
- No neon frame round a thing that is not a sign. A neon tube is a sign's legend on its board.
- No shade on a face but the one swoop the light gives it: nothing soft, no shade in a socket, under a cheekbone, under a lip or off a nose, and no face split into a lit half and a shaded half. Nothing else on a face past the people's deadpan and, on a round one, its shine.
- No white shine, no shine on a matte part, and none over a dial, a screen's content or a word, or across two parts.
- No head pitched up or down at rest: a beak or a muzzle points to the side, and a person's head tilts 5° at most.
- No accessory that does not explain the thing: company stands under or round a thing only where it carries the angle the thing cannot.
- No screws, rivets or rows of bulbs added as texture, and no halo that reaches far from its lamp.
- No crown of discs: a crown is one large mass, or lobes that are shallow.

## A person's face

A person draws no eyes, lids, brows or mouth of its own in its full form. Its face is Neomod's face set, `face-set.toml` in the style folder: the parts' states and the expressions a movie names (`docs/liven.md`, "A person's face"). The set is the manner's, so every person takes the same expressions and a new one is drawn once, in the set, for all of them.

- **The set's parts.** Two round eyes; a lid over each, a block of the skin's paint that comes down over the eye; a brow over each, a short slab; and a mouth, one enamel shape that holds the smirk at rest and opens for a grin or a wail. The set is drawn in a box of 240 with the point between the eyes at its center.
- **Where it sits.** A person says where with `[face]`: `set = "neomod"`, `at` the point between the eyes in the person's own space, and `in = "head"`. The adults put it at `at = [0, -76]` and the children at `at = [0, -36]`; a member built from a person at another scale gives `scale` too (the bust `1.45`, the desk worker `1.2`, the round `face` `3`).
- **Among the head's shapes.** The face is drawn after the last shape of the full form unless `after` or `before` names a shape's `id`, or names one by part where hair, a beard or spectacles lie between the features: the gent's `after = { eyes = "beard", mouth = "moustache" }` puts his mouth over the moustache, and the elders' brows go over their spectacles.
- **A person's own features.** Where a person's resting brows, lids or mouth are not the set's, it gives them in `[face.own]` as outlines in the set's box, in the set's own commands for that part (a brow `M L L L Z`), as the elder's raised brows are; `[face.paint]` paints a part, as the elders' cream brows are. The eyes are never a person's own.
- **Small.** A small form draws the resting face itself, as its own shapes, and takes no expression.

Draw a person in `worried`, `laugh` and `asleep` before calling it done: the lids must cover the eyes whole, and nothing of the hair or a hat may cross a brow that rises.

## Known gaps in the engine

Each is something the manner wants and the engine does not give. Each is listed here, not worked round.

- **The cast does not glow yet.** The engine has a glow: a shape's `glow` blurs its own coverage round it in a color, at no offset, under it as light, and `frame.glow` brings it up and down (`docs/liven.md`, "Glow"), so a tube's halo can be one key in place of stacked clear strokes, which show as steps at 240 px and cost two or three shapes a tube. No member of the cast has been redrawn with it, so the rules of "Lamps" stand as written and a halo is still stacked strokes or a radial gradient, until the cast is redrawn and those rules with it.
- **A face's swoop is typed for each head.** It is a path written in the frame's pixels for one head at one size and tilt, drawn over the finished face as a veil that darkens the hair and brows a little too, where the rule is a shape under the features worked out from the skull, the hat's fit line and the hairline.
- **A shadow falls straight down because the look says so.** `[shadow]` takes `dx` beside `dy`, `blur` and `alpha`, so the engine can draw the raking shadow of hardware lit from one side, and this look keeps its shadow straight down (`dx = 0`) as "One ground and its shadow" says. It is still one black for every part and ground, and where two parts' shadows overlap the ground darkens once.
- **Only a figure in depth casts its true shadow.** A flat thing on a floor, a billboard among them, keeps its ellipse, though a cut-out laid along the light would give it a long one too: whether a cardboard figure's shadow suits the manner has not been seen. A true shadow falls on the floor alone and never climbs a wall or lies over another thing.
- **The engine offers more tones than the manner uses.** A mesh takes `tones` from 2 to 12, `smooth`, a cap of `shine` and a `pattern` (`docs/liven.md`, "Meshes"). Neomod draws a body in two tones with a hard edge ("Drawing a thing", rule 4) and a far limb in a third, and none of its rules changes because the keys are there; its shine is still the pair of bands of "Drawing a thing", rule 5, and whether a single cap reads as that shine on a turning surface is not settled.
- **A slab's edge is square.** A mesh extruded from a path (`docs/liven.md`, "A slab") has two flat faces and a wall, each one tone, so where two of them meet the light at about one angle they paint as one enamel with no line between them: the reel's car's roof merges with its near side, and the car reads by its outline, its glass and its turned windscreen. The manner's "solid enamel parts" would want a softened rim, which needs the outline inset and is not offered; until it is, a slab is lit low (`lit` about 0.35) so more of what turns from the light takes the shade.
- **A halo is a color written out.** A clear color is `#rrggbbaa` and cannot be a palette role, so every halo and every lamp's gradient names its color again as hex, and would not follow a change to the palette.
- **The cast shadow does not follow a thing's size.** `[shadow] dy` is one offset in frame pixels, so a member drawn at 96 px casts the 6 px shadow of a 240 px thing, two and a half times too deep, and a small form and a mark turn their shadows off shape by shape with `shadow = false`. The `[drawing]` table, which gives a line its width by size, has no row for a shadow.
- **A cast member's name casts the style's shadow on a panel.** `label = true` draws the name as a shape that takes the style's shadow, so on a panel, in a look with a hard shadow, every name is doubled; in a scene, which states its light, the style's shadow is drawn on nothing and the name is single. A `[label]` has no `shadow` key.
- **A cast member's name is set in the style's one face.** `[label]` sets case, tracking and color, not a face, so a cast member's own name is set in Plex Sans Condensed Bold, not the engraved Plex Sans Medium, without making Medium the face of every title too.
- **A row of bulbs dashed from one line keeps no count.** One bulb of the row cannot be lit alone; the row comes on only in order along the line, by `draw`. And the dashes do not hold their place as a member shrinks: an arrow's five bulbs drawn as one dashed line showed as three at 96 px and fell off the strip they stood on at 48. A row that has to keep its count is drawn as one lamp disc a bulb.
- **A member in this manner loads only in a look that has its roles.** `hood`, `plate`, `black`, `brass`, `maroon` and the rest are this palette's own and are not laid under other styles, so Neomod's cast is drawn only by a movie in `neomod`, and a member checks only with `--style neomod`.
- **A rect's or a path's radius scales only under `lines = "scale"`.** A cast member with no line still has to say it for its rounded corners to shrink with it.
- **A smaller form cannot reuse the full form's parts.** A form's shapes stand in the use with no parts, so a person's bust, which is its full head drawn larger, writes each piece of the head again with its place and size worked out by hand, and a change to the head is made twice. There is no way to say "these shapes of the full form, scaled about this point".

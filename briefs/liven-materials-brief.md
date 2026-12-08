<!-- tug-brief: f1bd8c5d -->
# Materials: what a thing is made of

**Purpose:** Liven has numbers for how a thing bounces, grips and flattens, each written by hand on the thing that needs it. Nothing says what the thing is made of, so nothing can work those numbers out, and nothing stops a brass bell from squashing like a rubber ball. This brief gives Liven a vocabulary of materials: a named material carries five numbers, a thing names its material, and every reader of those numbers takes them from one place.

---

## Purpose {#purpose}

Two pieces of work are about to want the same numbers. Motion (`briefs/liven-depth-motion-brief.md`) gives a plane its own bounce and friction and squashes a ball when it lands. After it, the user wants a pass on jauntiness of movement, working the twelve principles of animation into the built-in moves, behaviors and defaults, whose hard question is that Neomod is solid hardware that stands true: squash is wrong for a lock and right for a living thing.

The user's answer to both: "A material answers both. If a thing's material says how rigid it is, then how much it flattens at rest, squashes on a hit, overshoots and settles all scale by that, and enamel barely deforms because of what it is. There is no special rule for the manner and no conflict in the system."

The arc is thin in one way and not in another. It is thin in that nothing is simulated that is not simulated today: "This arc is only the vocabulary." It is not thin in its coverage. The user, on the first sketch: "we should do a good job now and give Neomod a variety of materials, a whole palette that can reasonably cover the kinds of cast members that we already have", "we do need to go back and apply these rules to the cast members that we have", "we need the engine support to create this mapping", and "we need excellent combining rules that foreshadow ... what we're going to want and need for jauntiness."

It runs after Grounding, which landed as `b25203c5`, and before Motion. Like those arcs it ends on a demo reel.

---

## Evidence {#evidence}

### The numbers as they are

**[F01] Bounce and friction are a colliding thing's own.** `physics = { collide = { bounce, friction } }` gives them, 0.5 and 0.2 where `collide = true` writes neither (`Sources/LivenKit/Physics.swift`, line 64). `mass` is 1 unless written. **(verified)**

**[F02] Two bodies already combine.** In `collide` (`Sources/LivenKit/Bodies.swift`, about line 199) a pair's bounce is the larger of the two and its friction the square root of their product. A body against the frame's edge takes its own numbers alone. **(verified)**

**[F03] `press` is a mesh's own, in px.** Grounding landed `press` on a mesh and `frame.press` beside it (`Sources/LivenKit/Meshes.swift`, line 216: `try t.number("press") ?? 0`), so an absent `press` and a written 0 read the same. A lock's own `press` is refused; it takes its host's. The Grounding reel's cast writes it by hand: the car's tires 3 px on rings 52 across, the serpent 6, the egg 8 at rest. **(verified)**

**[F04] Nothing records how hard a thing was struck.** `hit('a', ka, 'b', kb)` answers when two things first touched and no more (`docs/liven.md`). Motion's brief adds `impact` for a deep thing against a plane; nothing gives it for a flat body, a pair or the frame's edge. **(verified for `hit`; `impact` exists in no code)**

**[F05] No built-in move or behavior deforms a thing.** The accent `bounce`, the move `drop` and the physics `bounce` behavior move a rigid box (the user's reading of `BuiltInMoves.swift` and `BuiltInBehaviors.swift`; the `bounce` behavior's `collide = { bounce = "$bounce", friction = "$friction" }` verified, the rest taken as a lead).

### The word

**[F06] Neomod already uses "material", for a finish.** `docs/neomod.md`, rule 10: "Every part is one of five materials, and each has one finish. Enamel, metal, glass, matte or lamp ... A material is a finish, not a color." Its table gives each a shade and a shine. Matte is "paper, cloth, wood, fur, feather, and skin": five things that share a finish and differ most in how they give. Enamel is "any solid colored body: a heart, a pin, a button, a cart, a bloom, a shell", a coat over anything. So the five are how a part is drawn and say nothing of what is under the paint. The word appears in four places in that document and its copy `Sources/LivenKit/Styles/neomod/manner.md`, held equal by a test, and in no engine code. **(verified)**

### Where it would live

**[F07] A style is where named things of a look are kept, and the fallback's are lent to every style.** A style holds `[palette]`, `[gradient.<name>]`, `[shadow]`, `[drawing]`, `[label]` and `[pen]` (`Sources/LivenKit/Styles/neomod/style.toml`). A role a style's palette lacks is read from the carried folders (`Style.borrowed`), "so a cast member drawn in them, built in or the user's own, loads in any look". The palette's roles include `steel`, `brass` and `plate`. **(the tables verified; `Style.borrowed` from `CLAUDE.md`, not re-read)**

**[F08] The built-in cast is 166 members in six categories, none simulated anywhere and none holding a mesh.** People 20, animals 16, plants 16, things 27, tech 67, signs 20, each a file in `Sources/LivenKit/Styles/neomod/props/`, each rigged with parts. No example, look or fixture puts `physics` on a use of one: the six movies that simulate use discs and their own `firework`. Each member has a contract file in `Tests/LivenKitTests/Fixtures/cast/` (`kind`, `more_parts`, `more_gestures`, `own_words`) which `CastRigTests` holds. A member's top-level keys are a closed list (`CastMemberFile.keys`). **(counts, the simulated movies and the contract's shape verified; that no posted Short simulates a cast member is from `Looks/shorts/` holding no `physics`)**

**[F09] Hardware is true by the style, not by the thing.** `[drawing] wobble = 0.0` with the manner's rule 8: "Enamel and steel stay true while they move; a bent outline would read as soft clay." **(verified)**

---

## Decisions {#decisions}

### The words

**[B01] A finish is how a part is drawn; a material is what a thing is made of.** Neomod's five (enamel, metal, glass, matte, lamp) become its five *finishes*, which rule 10 already half says [F06]. `docs/neomod.md` and `manner.md` are reworded in those four places and nowhere else. "Material" is from here on the substance: what decides how a thing bounces, grips, gives and weighs.

**[B02] A material carries no finish.** The two do not line up: one finish covers many materials, and enamel coats any of them [F06]. A finish stays a rule of drawing, written by hand in a member's shapes. No key names one.

### What a material is

**[B03] A material is five numbers under a name.**

| Key | What it says | Range |
|---|---|---|
| `bounce` | how much speed it gives back as one side of a contact | 0 to 1 |
| `friction` | how much it grips as one side of a contact | 0 to 1 |
| `give` | how far it deforms, as a share of its size: under its own weight at rest, and in proportion when struck | 0 to 1 |
| `ring` | how a deformation ends: 0 eases back once and stops, 1 wobbles past true several times | 0 to 1 |
| `weight` | how heavy it is beside other things of its size; 1 is what every body weighs today | more than 0 |

`give` and `ring` are separate because clay and jelly are both soft: one stays where it is put and one quivers. `bounce` is separate from both because a rubber ball returns its speed and barely shows it.

**[B04] Materials are `[material.<name>]` tables in a style.** They sit beside the palette [F07]. A table writes any of the five; a key it leaves out is the neutral value, which is today's behavior: `bounce` 0.5, `friction` 0.2, `give` 0, `ring` 0, `weight` 1. A movie may write `[material.<name>]` tables of its own, over its style's by name.

**[B05] The fallback's materials are lent to every style, as its colors are.** A material a style does not write is read from the carried folders, so a member that says `material = "rubber"` loads in `tug` and in a user's own look. A name found nowhere is refused when the movie is read, with the names there are.

**[B06] Neomod's palette of materials is thirteen.** The numbers are where the arc starts; the reel settles them by eye [B19].

| Material | For | `bounce` | `friction` | `give` | `ring` | `weight` |
|---|---|---|---|---|---|---|
| `metal` | a bell, a coin, a key, a lock, a cart, a rocket | 0.9 | 0.3 | 0 | 0 | 4 |
| `glass` | a screen, a lens, a bulb, an hourglass | 0.9 | 0.15 | 0 | 0 | 2 |
| `stone` | a building, a hearth, a pot, a cup | 0.8 | 0.6 | 0 | 0 | 3 |
| `plastic` | a phone, a keyboard, a controller, a case | 0.7 | 0.3 | 0.01 | 0.2 | 1 |
| `wood` | a table, a board, a trunk, a handle | 0.7 | 0.5 | 0 | 0 | 1.5 |
| `paper` | a document, a card, an envelope, a book | 0.1 | 0.5 | 0.03 | 0 | 0.3 |
| `cloth` | a sofa, a bed, a flag, a rug | 0.15 | 0.8 | 0.12 | 0.1 | 0.5 |
| `rubber` | a tire, a ball, a cable | 0.85 | 0.9 | 0.06 | 0.4 | 1 |
| `flesh` | a person, an animal, a hand | 0.3 | 0.7 | 0.08 | 0.5 | 1 |
| `leaf` | a leaf, a petal, a blade of grass, a feather | 0.1 | 0.4 | 0.1 | 0.7 | 0.2 |
| `clay` | the dead soft pole: what stays where it is put | 0 | 0.9 | 0.2 | 0 | 2 |
| `jelly` | the ringing soft pole: what quivers | 0.4 | 0.5 | 0.25 | 1 | 1 |
| `air` | a cloud, a flame, a sparkle, a thought | 0 | 0 | 0 | 0 | 0.05 |

The hard materials' `bounce` is high because bounce is one side of a contact [B10]: a steel plate gives a ball back nearly all it brought. None is named for a palette role, so `metal` and not `steel` [F07].

### Who names one

**[B07] `material = "<name>"` is a key of a shape, a group, a cast member's part, a cast member's file and a use.** The nearest wins: a shape's own, else its part's and the parts above it, else its member's top-level `material`. A use's `material` in a movie stands in for the member's top-level one alone, so a movie can make the car's body `wood` and leave its `rubber` tires. In a movie's own shapes and groups it is the shape's, else the nearest group's above it.

**[B08] A thing with no material anywhere above it has none,** and every reader then does what it does today. No look, example, fixture or posted Short changes by this arc's engine work.

**[B09] A written number wins.** A written `bounce`, `friction`, `mass` or `press` is used in place of the material's. `press` absent and `press = 0` are told apart from here on: a written 0 keeps a `rubber` mesh rigid [F03].

### Who reads one

**[B10] A contact between two things that both have a material combines them by one rule.**

- **Bounce is the product.** Each side keeps its share of the speed, so the deader side rules: a `rubber` ball on `metal` returns 0.77 of its speed, on `cloth` 0.13, and `clay` on anything 0.
- **Friction is the square root of the product,** which is today's rule for a pair [F02] and is kept: grip takes both sides, so rubber on glass slides more than rubber on rubber.
- **Each side deforms by its own `give`,** in proportion to how hard it was struck [B12]. A hard thing on a soft one shows nothing itself.
- **Weight shares the contact** as `mass` does today, each body's `mass` being its material's `weight` where it writes none.

A written number stands in for the material's in the same rule [B09]. Where either side has no material, the contact is worked as it is today [F02], so no movie that exists changes. Against the frame's edge a body takes its own numbers alone, as today. These are the rules Motion's planes use, and the ones jauntiness reads a thing's response from.

**[B11] A mesh at rest gives by its material.** A mesh with no written `press`, whose material's `give` is more than 0, takes `give` times its height above its floor at rest [F03]. The Grounding reel's car, its tires `rubber` with no `press` written, is drawn as it was at `press = 3` to within what the eye sees.

**[B12] The bake records how hard each body was struck.** At every contact that is a bounce and not a rest, a simulated body's change of speed is kept with its time, for a pair and for the frame's edge alike. The reader `impact('<name>')` gives the latest at or before now as a list, `[when, speed]`, `when` being the movie's end plus one second before the first, as `hit`'s is [F04]. This is a record, as `hit`'s is; nothing new is stepped. Motion extends it to planes and to things in depth.

**[B13] `squash('<name>')` is the one curve of how a thing deforms after a hit.** It gives a share of the thing's size, signed: `give` times the speed it was struck at over a reference speed, held to a cap, then eased away over a fraction of a second, crossing zero and coming back `ring` times as that falls off. A thing with no material, or with `give` 0, gives 0 always. A thing never struck gives 0. Its reference speed, cap and times are constants settled on the reel [B19]. It deforms nothing itself: a `frame` formula reads it, and so will the moves and behaviors of the jauntiness work, and Motion's meshes.

**[B14] `material('<name>', '<key>')` reads a thing's material in a formula,** and with one argument, `material('<key>')`, the material of the thing the formula is on, which is how a move or a behavior put on a thing reads it. It gives the number the readers above use, the written one where there is one [B09], and the neutral value for a thing with no material [B04]. It is fixed for the movie and read once.

**[B15] `liven materials` prints the materials a movie may name,** as `liven curves` prints the curves, and `liven check` on a cast member prints its `material:` line after `rig:`. Both connections' instructions gain the same paragraph: what a material is, that a thing made in the cast names one, and the list.

**[B16] The Property Inspector shows a sprite's material.** A pop-up in the Arrange pane writes a use's or a shape's `material`, one edit, with "None" taking the key out.

### The cast

**[B17] Every member of the built-in cast names its material.** All 166 files of `neomod/props/` gain a top-level `material`, by this rule and its exceptions:

| Category | Material | But |
|---|---|---|
| people | `flesh` | |
| animals | `flesh` | |
| plants | `leaf` | `tree`, `palm`, `pine`, `cactus` are `wood` with `leaf` crowns; `potted-plant` is `stone` with `leaf` above |
| things | by the thing | `book`, `card`, `document`, `calendar`, `photo`, `notebook`, `file-stack`, `folder` are `paper`; `sofa`, `bed` are `cloth`; `building`, `house`, `fireplace`, `coffee` are `stone`; `hourglass` is `glass`; `clipboard`, `clapperboard` are `wood`; the rest `metal` |
| tech | `plastic` | tools and hardware (`bell`, `gear`, `hammer`, `key`, `wrench`, `chip`, `plug`) are `metal`; `bulb`, `goggles`, `magnifier`, `eye` are `glass`; cables, `earbuds` are `rubber`; `envelope`, `paper-plane` are `paper`; `cloud`, `sparkle`, `thought`, `chat`, `notification`, and the interface drawn as a picture of a screen (`window`, `browser`, `menu`, `cursor`, the charts) are `air` |
| signs | `metal` | `flame`, `bolt`, `sun`, `moon`, `star`, `music-note`, `question`, `plus`, `check`, `cross`, `play` are `air`; `flag` is `cloth`; `heart`, `face` are `rubber` |

A part names its own material only where the rig has a part of another substance that moves on its own: a tree's crown, a hammer's handle, a bell's clapper. The table is the rule; the arc decides each member under it and the user is shown the full list as a sheet before it is settled.

**[B18] The contract holds it.** Each member's contract file in `Tests/LivenKitTests/Fixtures/cast/` gains `material` and any part materials, and `CastRigTests` holds every member to its contract's [F08]. A member of the cast with no material fails the test.

### The reel

**[B19] The Materials reel is `reels/materials.liven`, five passages.** Side by side where one picture holds both.

1. **The palette.** Thirteen discs dropped at once on the frame's bottom, one of each material, each labeled, bouncing to its own height by `material` alone.
2. **What meets what.** A `rubber` ball, a `metal` ball and a `clay` ball, each dropped on a `metal` bar and on a `cloth` one: six landings, the combining rule read off them [B10].
3. **Give at rest.** One lofted wheel in `metal`, `plastic`, `rubber` and `jelly`, standing on the room's floor, then the car as Grounding left it beside the car with its tires `rubber` and no `press` written [B11].
4. **Squash.** Flat balls of `metal`, `rubber`, `clay` and `jelly` dropped together, each scaled by `squash` in one `frame` formula shared by all four: the metal one rigid, the rubber one flattening and recovering, the clay one flattening and staying low, the jelly one quivering [B13].
5. **A written number wins.** The `rubber` ball beside one with `bounce = 0.1` written, and the cast's `bell`, `dog` and `sofa` dropped as they are, landing as metal, flesh and cloth.

One frame of passage 4 is the look `reel-materials`.

---

## Open Questions {#open-questions}

- **Do the starting numbers hold?** [B06]. They were set by reasoning, not by looking. The reel's first two passages are where they are judged, and the jauntiness spike may move `give` and `ring` again once moves read them.
- **What is a mesh's height above its floor?** [B11]. A wheel's is its ring; a serpent's is its body's thickness, not its length. The measure may be the mesh's extent along the floor's normal at rest, or its rings' width; the arc picks the one that draws Grounding's car and serpent as they are.
- **Does `weight` as `mass` read right?** [B10]. A body's mass today is 1 whatever its size. A `metal` coin and a `metal` cart would weigh the same. Weight times the body's area is the truer rule and changes nothing that exists, since it applies only with a material; the arc tries both in passage 1 and says which it kept.
- **Is `squash` one curve or two?** [B13]. A flat thing takes it as a `scale` and a mesh as a `press`. Whether one signed share serves both is not known until Motion's ball reads it.
- **Does the inspector's field check hold a new key?** [B16]. The fields are "checked against `ShapeKinds.all`"; how a key every kind takes is declared there was not read.

---

## Non-goals {#non-goals}

- **Any new simulation.** No rigidity, viscosity, momentum, tumbling or stacking is stepped. When they come, they are keys of the same `[material.<name>]` table and readers of the same resolver [B14], and nothing else of them is designed here.
- **A material that sets a look.** [B02]. No finish, shine, tone or color comes from a material.
- **Moves and behaviors that read a material.** The `bounce` behavior, `drop` and the accents stay as they are [F05]. Changing them, and every default, is the jauntiness work; this arc gives it `material`, `impact` and `squash` to read.
- **Squash on a mesh in depth, and planes.** Motion's.
- **Tooled's cast.** The retired preset's members are not given materials. They load, since the fallback lends its materials [B05].
- **A floor that gives.** A thing deforms; what it lands on does not, whatever its `give`.
- **Sound.** A material says nothing of how a thing sounds when struck.

---

## Exit {#exit}

**An arc, `liven-materials`,** opened before `liven-depth-motion`. Its work in the order it would land:

1. The words: `docs/neomod.md` and `manner.md` say "finish" for the five [B01].
2. `[material.<name>]` in a style and a movie, the lending and the refusals [B03] to [B05]; Neomod's thirteen [B06]; `liven materials` [B15].
3. `material` on a shape, a group, a part, a member and a use, with the one resolver every reader asks [B07] to [B09], [B14].
4. The readers: a colliding body's numbers and its mass, the pair's rule where both sides have a material [B10], and a mesh's resting `press` [B11], with tests by numbers and every existing physics test and look untouched.
5. `impact` and `squash` [B12], [B13], tested by numbers: a body with no material squashes 0, a struck `rubber` one returns to 0, a `jelly` one crosses 0 more than once.
6. The cast: every member's material, the sheet shown to the user, and the contract [B17], [B18].
7. The inspector's pop-up and the instructions' paragraph [B15], [B16].
8. The reel `reels/materials.liven` and its look [B19], and the open questions settled.
9. The documents: `docs/liven.md` on materials, `docs/neomod.md` on its thirteen and what each is for, and `CLAUDE.md`'s layout, `reels/` among it.

It ends by rendering the reel with `just reel materials` and reporting the reel's two paths, `reels/out/materials.mp4` and `reels/out/materials.png`, with one sentence for each passage saying what to look at, the numbers the thirteen settled at, and how each open question settled.

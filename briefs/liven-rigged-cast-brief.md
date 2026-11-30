# The cast: 100 more members, rigged, in all three styles

**Purpose:** Liven needs a fuller inventory of cast members, tech above all: 100 more subjects, each rigged from the start and drawn in `tooled`, `default` and `neomod` under one name. All 100 have landed, in batches 1 to 12; none is left, and the built-in cast stands at 144, the same 144 names in all three styles, Neomod holding none of its own.

This brief was first written on 2026-11-25 for two styles, and its first part has landed: the arc `liven-rigged-cast` (`09ebd99`) rigged the 21 and drew them a second time in Default. This is the brief rewritten for what is left, the 100, after the styles changed under it. It stands on `briefs/liven-prop-rig-brief.md`, `briefs/liven-neomod-cast-brief.md` and `briefs/liven-figures-brief.md`, all landed, and was brought up to date on 2026-11-26 with what landed after them: the people grown to fifteen (`404bc4f`, `aab6722`), knees, ankles and elbows in the rig (`31ddfbd`), a second ground a style and one 240 px box (`e8be8f0`), the Cast panel's categories and search (`9eacdb0`) and Director's words in the app (`36f0bb8`). Animals are `briefs/liven-cast-animals-brief.md`, the thirteenth, landed in full (`864b7e9`, `b2d0414`). It was brought up to date again on 2026-11-27, after batches 1 to 3 landed (`1f8ffa5`, `a70135c`, `5c82781`) and three review rounds redrew what they made: the tech rounds (`71d48c7`, `7b94661`, `395caf0`, `e74855f`) and the people and animals round (`524c261`). What those rounds taught is [B18], and every batch from 4 on starts from it.

---

## Purpose {#purpose}

The user asked: "We need a more complete inventory of cast members that we can add to the `tooled` and `default` styles: more complete *tech* assets, like file, folders; chat bubbles; general computing devices; gadgets, hardware, and software for the Mac ecosystem; survey SF symbols and lucide icons.... what would be great to have? give me a top 100 that we can redraw in *our styles*, looking for ideas about what to draw, not how to draw it."

On order: "we can list the inventory now, but we should wait for the rigging, and then go completely over the cast members we have now to update and rig them, and then add the remainder of the inventory as rigged from the drop."

And on 2026-11-25, with the 21 done: "When do all the 100 cast members get done?", then "Redo and update that brief. If you need to parcel it out to multiple briefs, feel free to do so."

---

## Evidence {#evidence}

**[F01] None of the 68 left is drawn in Tooled or Default.** Each has the same 76 names and no other in its `props/` under `Sources/LivenKit/Styles/`: 15 people, 16 animals, 36 in `tech`, 5 signs and 4 things. **(verified by listing, 2026-11-27)**

**[F02] Neomod's three members of its own are now in all three styles.** Its `props/` held `chat`, `gear` and `rocket` beside the 76, rigged by their kind in `7a09812`; `chat` landed in all three with batch 1, `rocket` ahead of batch 7 and `gear` with batch 6, so Neomod holds no member of its own. **(verified by listing; the rigging read from `briefs/liven-neomod-cast-brief.md`, [B04])**

**[F03] There are three carried styles, each with one look.** `tooled`, `default` and `neomod`, none with a night twin (`CLAUDE.md`; the user's standing rule is one look to a style). A style may carry a second ground, its `second` color (`docs/liven.md`, "A style"), and a cast member opened alone may be shown on either. **(verified)**

**[F04] The contract is a table in a test, by kind.** `Tests/LivenKitTests/CastRigTests.swift` has one row a member: its kind, parts, slots, poses, gestures and params, held in `["tooled", "default", "neomod"]`. The kinds and their standard parts are Person, Device (`base`, `keys`, `lid`, `case`, `back`; slot `screen`), Container (`back`, `tab`, `flap`; slot `inside`), Sign (`board`, `mark`, `stand`; slot `face`) and Animal. A part outside its kind's list is the member's own word. `docs/liven.md`, "The built-in cast's rigs", prints the same table. **(verified)**

**[F05] A Sign pulses and shakes; a Device types; a Container opens.** Every Sign row has the gestures `pulse` and `shake`; `laptop` and `code` have `type`; `folder` and `lock` have the pose `open`. **(verified in the same table)**

**[F06] A member that is mostly a slot ships with a stand-in.** `document`, `laptop` and `code` each have a `content` part and a `stand_in` param that hides it, so the slot draws something alone and is emptied when a scene fills it (`testAStandInHidesByItsParam`). **(verified)**

**[F07] The tech in the cast was four members when the 100 were listed**, `laptop`, `code`, `robot` and `chip`. Batches 1 to 3 made it 36: the things of a conversation, the devices and the interface, all with `category = "tech"`. `document`, `folder`, `lock` and `clock` are `things`. **(verified)**

**[F08] The 100 are subjects, not sources.** The list was drawn up from what SF Symbols and Lucide cover most heavily, from memory of the two sets; neither was opened and counted.

**[F09] The people are landed: fifteen, in every style.** Five pairs of a man and a woman and five drawn as neither (`boy`, `girl`, `gent`, `gal`, `grandpa`, `grandma`, `neighbor-man`, `neighbor-woman`, `dude`, `lady`, `kid`, `adult`, `relative`, `elder`, `neighbor`), each taking its skin through a `skin` param over the roles `skin`, `skin-gray` and `skin-yellow`, each with elbows, knees and ankles in its rig (`forearm-`, `shin-` and `foot-` parts). **(verified by listing and in `CastRigTests`)**

**[F11] A cast member names its category, and the Cast panel groups by it.** A prop's top-level `category` is one of `people`, `animals`, `things`, `tech` and `signs` today, and the panel lists a part's members under a head for each, with a search box (`CastListing`, `9eacdb0`). **(verified by `grep` over `default/props/`)**

**[F12] Every member is drawn in one 240 px box in every style.** `height = 240` in a 240 by 240 box centered on the origin; Tooled's cast was shrunk to it in `e8be8f0`. **(verified in `default/props/dog.toml`; Tooled's read from the commit's subject)**

**[F13] The app calls a prop a cast member and a use a sprite.** `briefs/liven-director-words-brief.md`, landed as `36f0bb8`; the file keys `prop`, `use` and `props/` are unchanged. **(verified in `CLAUDE.md`)**

**[F10] An arc has carried about forty members before.** `liven-rigged-cast` rigged 21 and drew 21 more; `liven-neomod-cast` rigged nine and drew eight. The largest batch here is twelve subjects in three styles, 36 members. **(verified from the log)**

---

## Decisions {#decisions}

**[B01] The 100 are added rigged from the start.** None is drawn flat first. The user's order, and the 21 have already proved the rig.

**[B02] Every member is drawn in all three styles under one name.** The same params, parts, slots, poses and gestures in each; only the drawing differs. A member is not done until three exist, and its row joins the contract's table as it lands ([F04]). With all three complete, no built-in name falls back to another style's drawing.

**[B03] Each member is drawn by its style's manner, as written.** `docs/tooled.md`, `docs/default.md` and `docs/neomod.md`: in Tooled a cut line with a light edge and a bare part; in Default flat pieces parted by the gap with one signal color; in Neomod enamel parts with one hard shadow and one part lit. A rule a subject needs that a manner's text lacks is added to that text in the batch that meets it.

**[B04] Each member takes a kind, and the kind's names.** The five kinds of [F04] cover the list: a device is a Device, a thing that opens or holds is a Container, and a thing that is shown, a glyph, a tool, a place, a chart, is a Sign, which pulses and shakes ([F05]). A member's own moving parts beyond its kind's are its own words, kept few. A sixth kind is added only where a batch finds a class of several members no kind fits, and is said in that batch's record.

**[B05] Several asks are poses, not members.** A folder open, a lock unlocked, a bubble typing, a laptop closed, a battery low, a switch on, a bell ringing, a bulb lit are poses or gestures of one member, which is why the list has no "open folder".

**[B06] A member that is mostly a slot ships with a stand-in.** A window, a browser, a terminal, a display, a phone's screen, a bubble and a notification each take the scene's content in a slot, and carry a `content` part hidden by `stand_in`, as `document`, `laptop` and `code` do ([F06]). This settles the question the first writing left open.

**[B07] Hardware is a generic likeness.** A phone, a watch and earbuds are drawn as kinds of thing, with no maker's mark. The Mac ecosystem is served by the kinds of thing in it.

**[B08] The two icon sets give subjects only.** Nothing is traced or redrawn from a symbol; each member is drawn in the style's own manner from the thing itself ([F08]). `docs/tooled.md` already rules out "SF Symbols standing in for a drawing".

**[B09] The 100, by batch, with the name a scene writes.**

| Batch | Arc | Members |
|---|---|---|
| 1. Conversation (9), landed | `liven-cast-conversation` | `chat`, `thought`, `thread`, `envelope`, `bell`, `megaphone`, `microphone`, `handset`, `paper-plane` |
| 2. Devices (11), landed | `liven-cast-devices` | `phone`, `tablet`, `desktop`, `display`, `keyboard`, `mouse`, `watch`, `earbuds`, `headphones`, `speaker`, `server` |
| 3. Interface (12), landed | `liven-cast-interface` | `window`, `browser`, `terminal`, `app-tile`, `menu`, `cursor`, `pointing-hand`, `text-field`, `button`, `switch`, `progress`, `notification` |
| 4. Files and data (10), landed | `liven-cast-files` | `file-stack`, `archive`, `trash`, `clipboard`, `notebook`, `book`, `photo`, `table`, `database`, `cloud` |
| 5. Hardware (9), landed | `liven-cast-hardware` | `camera`, `webcam`, `printer`, `router`, `plug`, `memory-stick`, `battery`, `controller`, `goggles` |
| 6. Making software (9), landed | `liven-cast-making` | `braces`, `branch`, `bug`, `wrench`, `hammer`, `gear`, `crate`, `key`, `puzzle` |
| 7. Ideas and AI (8), landed | `liven-cast-ideas` | `bulb`, `sparkle`, `brain`, `wand`, `eye`, `target`, `magnifier`, `rocket` (landed ahead of its batch, 2026-11-27) |
| 8. Signs (8), landed | `liven-cast-signs` | `plus`, `question`, `warning`, `star`, `flag`, `pin`, `link`, `shield` |
| 9. Time, money, numbers (8), landed | `liven-cast-numbers` | `calendar`, `hourglass`, `stopwatch`, `coin`, `card`, `cart`, `bar-chart`, `line-chart` |
| 10. Media and everyday (8), landed | `liven-cast-media` | `play`, `music-note`, `clapperboard`, `sun`, `moon`, `bolt`, `flame`, `coffee` |
| 11. Places (3), landed | `liven-cast-places` | `globe`, `house`, `building` |
| 12. Hands and people (5), landed | `liven-cast-people` | `waving-hand`, `thumbs-up`, `bust`, `crowd`, `desk-worker` |

**[B10] Tech comes first, and one batch is one arc.** The order of the table is the order of work: conversation, devices, interface and files first, since tech is what the user asked for most ([F07]). One arc a batch is within what an arc has carried ([F10]) and keeps one brief governing all twelve, so a rule changed for one batch is changed for the rest.

**[B11] Neomod's `gear` and `rocket` are kept, as its `chat` was.** Their batches draw the Tooled and Default members to the contract Neomod's already hold ([F02]), and change Neomod's only where the three must agree on a part, a pose or a param. The `rocket` was drawn ahead of its batch, on 2026-11-27, at the user's ask ("Each style needs a rocket that flies up and to the right"): it is a Sign in all three styles, drawn heading up and to the right, with the parts `mark` and `flame`, the pose `off` and the gestures `pulse`, `shake` and `flicker`, and Neomod's was turned onto the same heading and given `mark`, `pulse` and `shake` so the three agree. Batch 7 draws the other seven. The `gear` landed with batch 6 in all three styles as a Sign: its toothed `wheel` turns on by one tooth at `turn` about its center while the hub stands still, as Neomod's did, and Neomod's was given `mark`, `pulse` and `shake` so the three agree.

**[B12] The full form is approved first, in each style in turn.** Within a batch the members are drawn full in one style, shown, then the next style, then the smaller forms of all three. The full form is rigged; the smaller forms rest (`briefs/liven-prop-rig-brief.md`, [B06]). *Revised by the sizes spike (`liven sheet --sizes` over all 160 in each style, 2026-11-28, `briefs/liven-cast-sheet-brief.md` [B07], [B08]): a member has two forms at most. The full form is always drawn; a small form, `under = 80`, is drawn only where the full form fails shrunk to 48 px and serves every height under 80, 24 px included; the mark is no longer required, since the small form at 24 read as well as the mark on the sheets. No mark was deleted; which go is the tuning round's to say. Every person needs a small form, a bust; of the animals in Tooled only the horse does; the members whose full form is noise at 48 are named in each manner's "Sizes".*

**[B13] Hands and people follow the people there are.** `pointing-hand`, `waving-hand`, `thumbs-up`, `bust`, `crowd` and `desk-worker` take the `skin` param and paint `$skin`. `bust`, `crowd` and `desk-worker` are built from the five people drawn as neither, with their style's shared head, face and build, and a `desk-worker`'s arms bend at the elbow as theirs do ([F09]). Where one of them is a person of the identity table in [B18], it is that person, with the table's hair, garment and colors. The two new hands are drawn from the `pointing-hand` as it now stands, its fingers as slim as that one's.

**[B14] The batches run one at a time.** Each adds rows to the one contract table and the one reference table ([F04]), so two at once would meet there.

*Reversed by `briefs/liven-cast-groundwork-brief.md` [B12], [B16]: the contract is now one file a member in `Tests/LivenKitTests/Fixtures/cast/`, and `docs/liven.md` lists the kinds, not the members, so batches no longer meet in a shared table and may run side by side.*

**[B16] Every member is drawn in the 240 px box and names its category.** The box of [F12]. A batch's members take an existing category where one fits, `tech` for devices and hardware, `signs` for signs, `people` for hands and people, `things` for files, as `document` and `folder` are, and a batch that fits none brings one new category word, said in its record, so the Cast panel's heads stay few ([F11]).

**[B17] A member is looked at on both of its style's grounds.** It is drawn and approved on the first, and checked once on the second, since a scene may be on either ([F03]).

**[B18] A member is drawn from the feature that names it.** The user's review of the tech members (2026-11-27) found the weak ones weak for one reason: each was drawn as its outline with a generic filling, a bar for its text, a disc for its glyph, a star for its screen, so it could be any of several things. The ones the user called good, `keyboard`, `display`, `laptop`, `phone`, `headphones`, `chip` and `robot`, each show the one feature a person names the thing by. So, before a member is drawn, its batch writes down that feature, and the drawing is judged by one test: **shown alone at 240 px with no label, a person names it at once, and cannot mistake it for its neighbors in the cast.** What the review settled:

- **Show the feature, not the outline.** A mouse has its cord and its wheel; a handset its two cups, their holes and a coiled cord; a server its rack ears, screws and vents; a microphone its grille and the yoke that holds it; earbuds are two large buds with a lid plainly lifted, not small discs on a bar.
- **Siblings differ by what sets them apart.** Members of one family are told apart by their own features and their silhouette, never by a different filling in the same frame: a window has a sidebar and icons, a browser its tabs, arrows and address field with its lock, a terminal is dark throughout with its `$` prompt.
- **A widget is its structure.** A menu is a title in its bar dropping a panel, with shortcuts, a separator, a check and a submenu's chevron; a list of rows is not a menu.
- **The word is the widget where the word is what it is.** A button's label (`OK`) and a field's typed text (`Hello`) are real `text` in the style's face. Prose, lists and output stay bars or struck lines, as each manner says.
- **A stand-in shows what the thing shows.** A watch shows the time, analog, at **10:10**, the canonical time, on a round dial with ticks and two hands. Tooled's compass star is an ornament, never a stand-in for a screen: a screen at rest shows its glass by a glint.
- **No pair reads as a body.** Two mirrored round shapes side by side, each with a dot or nub on it, read as breasts whatever they were meant to be. A pair of buds, eyes on a device or knobs is turned the same way, staggered or overlapped, and drawn in the shapes it really has: an earbud is a bean with a stem, in profile.
- **Calm beats complete.** A detail that repeats, holes in a cup, a cord coiled into a dozen rings, a plate of dots, makes a thing busy and can read as something else (Default's handset's hole plates read as chat bubbles). Keep the one detail that names the thing and draw it simply: a handset keeps its cord as one smooth curve.
- **A thing is whole.** In Default the gap parts separate things, never one body: a mouse's buttons, a plane's wings, a bubble's tail touch their body and are told apart by tone. In every manner a body broken into islands reads as several things.
- **Show what makes it what it is, in quantity where quantity is the sign.** A chip reads as a chip by its many pins on all four sides and its traces; a progress bar that runs is a barber pole of diagonal stripes; a button is pressable because it shows its depth under its cap.
- **Draw the thing, not its container.** Earbuds failed three times as buds standing in an open case and passed at once as the two buds alone, large; the case is kept for the `closed` pose. A member's rest is the thing itself at its largest, and what it is kept in, charged in or carried in belongs to a pose.
- **One idea a member across the styles.** The three styles draw one member differently, never as different ideas: a screen at rest is glass with a glint in all three, a chip has four pins a side and four traces in all three, a thought has three dots in all three. A batch looks at its members three across before it shows them.
- **A state reads without color.** A switch shows a ring on its dark half when off and a bar on its lit half when on, beside the knob's side and the track's color.
- **A person is one identity held across the styles.** The people round (2026-11-27) found the fifteen people drawn as different people in each style, with a different hair, garment, color and stance. Each person now keeps, in every style, the hair's shape, the garment with its one feature, the accessory and the rest stance of the table below. Shape is identity and color is a family: a person's colors are Tooled's where the style has a body color of that family, and otherwise the one substitute the map gives, the same every time.
- **A small form is a simplified outline, never a pile of discs.** A person under 80 px is a bust, the hair's shape over the face over the garment's color, with the hat or the bun where the person has one, read down to 24; an animal that needs one is its own silhouette cut down, keeping the one feature that names it, and most animals need none, their full form holding at 48 ([B12] as revised).
- **An animal rests in the pose that names it.** The butterfly rests with its wings spread, seen from above; the snake lies in a broad S, seen from above; the hummingbird rests in its hover, small in its box, and its `perch` is the pose it turns to.
- **Two animals never share a body.** A dog, a horse and a rooster drawn on one quadruped or one bird body read as one animal recolored. Each has its own: a dog's chest and tucked belly on short legs, a horse's long neck and long legs with a full mane and tail, a rooster's sickle tail, comb and wattle on a bird's legs, a hummingbird that shares nothing with the crow.
- **A member fits its box in every pose.** The user (2026-11-27): "some cast members are not contained in the bounds of their chip in the cast list. all must fit." A member drawn alone is framed by its shapes carried through its rig's parts (`PropDrawing.swift`, `e74855f`), so the Cast panel shows what the file holds. Each member is drawn alone at rest and in each pose, and nothing is cut or left small in a corner of its chip: a cord, a wave or a shadow drawn in a full-size box makes the thing itself small.
- **Thin where the thing is thin.** The pointing hand's finger was drawn too thick twice. A finger, a stem, a hand of a dial, a cord or an antenna is drawn at its real proportion to its body.
- **For the batches still to come**: a `controller` has its **d-pad** on the left and its four face buttons on the right, on a body with two grips; a `stopwatch`, a `clock` or any dial reads **10:10**; a `camera` has its lens and its shutter button, a `printer` its paper coming out, a `router` its antennas and lamps, a `plug` its prongs and cord, a `battery` its terminal nub and its charge, a `calendar` its rings and a day's number, a `coin` its rim and mark, a `card` its chip and stripe. A batch that finds a member weak by this test fixes it before showing it.

The people's identity, written here once, which each manner points at. The colors are Tooled's; the map below says each style's role for each.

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

| Family | Tooled | Default | Neomod |
|---|---|---|---|
| green | `leaf` | `green` | `green` |
| red | `barn` | `red` | `red` |
| blue | `cobalt` | `blue` | `blue` |
| yellow | `sun` | `yellow` | `yellow` |
| pink | `peony` | `pink` | `rose` |
| cream | `cream` | `paper` | `cream` |
| brown | `walnut` | `amber-dark` | `bakelite` |
| dark cloth | `coal` | `graphite` | `hood` or `navy` |
| dark hair | `coal` | `graphite` | `black` |
| brown hair | `walnut` | `amber-dark` | `bakelite` |
| yellow hair | `sun` | `yellow` | `brass` |
| white hair | `cream` | `paper` | `cream` |

Default departs from the map four times, spending its wider palette where Tooled repeats a color: the lady's dress `teal`, the neighbor's overalls `blue-dark` as denim, the neighbor-woman's blouse `orange` and the adult's pullover `violet`. Neomod departs once: the dude's jacket stays `maroon`, the color its manner names him by. Skin is outside the table; each style keeps its own `skin`.

**[B15] No posted Short's frame moves.** `./check-frames` prints `1149 frames, 0 differ` at the end of each batch.

---

## Calls you have not seen {#unseen-calls}

- The 100 names in [B09] are mine: lowercase, hyphenated, the shortest word that says the thing. A name that collides with a shape kind or a move (`star`, `type`) is changed by its batch and said there, unless the two never meet: `star` kept its name, since a sprite names a member by `prop` and a shape by `kind`, and `BuiltInPropsTests` holds a scene that draws both in all three styles.
- The speech bubble is `chat`, Neomod's present name for it ([B11]).
- The batches run in the table's order; the first writing put hands and people among the later groups, and they are now last so the figures' rules are well landed.
- It stays one brief with twelve arcs, not twelve briefs ([B10]); to have a brief a batch, say so.
- A thing with no obvious kind, a cloud, a globe, a sun, a chart, is a Sign ([B04]).
- `crowd` and `desk-worker` are members built from the people; they could be left to scenes.

---

## Open Questions {#open-questions}

- **Which poses each member has.** Settled a member at a time in its batch from [B04] and [B05]; the user sees the contract's new rows with each batch.
- **Whether the assistant's cast list grows too long.** Read with batch 12 landed, 2026-11-28: `CastList` (`PromptContext.swift`) sends every built-in member its full line and cuts only Shared, at `CastList.limit`, 100, to a name and a kind. So the built-in list stands at 144 lines, one a member, each a name, a kind, a part and a note, and nothing cuts it. It is left as it is: the lines are short, and a member the assistant cannot see is a member it cannot cast; a cut can be added at the same limit if a prompt proves too long.

---

## Non-goals {#non-goals}

- **Redrawing the 76.** They are done, and reviewed.
- **Animals.** `briefs/liven-cast-animals-brief.md`.
- **Logos, trademarks and named products** ([B07]).
- **Likenesses of public figures.**
- **A fourth style's cast.**
- **Flat members to be rigged later** ([B01]).

---

## Exit {#exit}

**Twelve arcs, one a batch, in the order of [B09]**, each opened on this brief under its batch's arc name. All twelve have landed, the last `liven-cast-people`. A gesture holds accents alone, and an accent returns to rest, so a gesture that would leave a part somewhere new is drawn as a dip and a return: batch 9 plays `bar-chart`'s `grow` as each bar sinking to the baseline and rising again, `line-chart`'s `draw` as each run drawn back to its start and out again, and `stopwatch`'s `tick` as three flicks of the hand; a scene that wants the bars or the line to arrive from nothing goes to `empty` and back to rest. A batch's first steps: read the three manners' texts, their sections on devices, the interface, and people and animals among them, and the nearest existing members of each kind as they stand after the review rounds; write down, for each member, the feature that names it ([B18]); settle the batch's contract rows, names, kinds, parts, poses, gestures and params, and show them; draw the full forms in Tooled, then Default, then Neomod, each shown alone on its style's ground before the next, and then the batch three across, a member a row, to hold one idea a member ([B18]); then the small and mark forms; check each on its style's second ground; add the rows to `CastRigTests` and `docs/liven.md`, the names to `BuiltInProps`, each member's `category`, and any new rule to its manner's text and carried copy. Each ends with every member passing `liven check` alone in its three forms in all three styles, the cast's tests green, and `./check-frames` printing `1149 frames, 0 differ`.

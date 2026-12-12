# The `#skin` run sheet

This is the one place that says what `#skin` still has to do, in what order, and where it stands. The detail of what was found and decided stays in `notes/liven-method.md`, under `#skin`; this file is only the order of work.

## How to use it

One prompt runs every step:

> Do the next open step of `notes/skin-run.md`.

To run a particular step, name it: "Do step S3 of `notes/skin-run.md`."

**Every step ends the same way**, and a session that does a step must end so:

1. **Look at:** the sheets it drew, by path, most important first. No more than four.
2. **Against the bar:** each line of the step's bar, passed or not, in a few words.
3. **Yours to answer:** at most four numbered questions, each answerable in a word or a sentence.
4. **Next:** the next open step's name and title, and its prompt as a `tugprompt` offer.

**A step that cannot be judged by looking is not a step.** From A1 on, the first sheet of every step is a whole head, before the step and after it, side by side, in three views, and where a person is drawn, beside the ruled photograph. A bar is about what the head looks like and measures as; "it covers" or "it follows" alone is never a bar.

Then it marks the step in the table below: `done` when the bar is met, `review` when it waits on the user's answers. The user's answers come back to the same session; fixes are made in the same step, and the step is `done` only on the user's word. A change to the order, or a new step, is written into this file in the same turn.

## Rules every step works under

The full rules are in `notes/liven-method.md` and the project's `CLAUDE.md`. The ones that decide most:

- A modeled person is judged against photographs and ruled numbers, never by eye alone. Photographs are looked at in `/tmp` only; none is kept in the tree.
- Facts are looked up, not remembered, and kept only as our own words and round numbers. Check a license before keeping anything. Nothing of the user's or the project's goes into a search.
- An engine gap is never worked round in the model. It is written as a brief (`/tugplug:brief`), the step is marked `blocked`, and the step's close names the `/arc` line.
- The skull's defaults draw what they drew before: a new param's default changes nothing. `./check-looks` holds it.
- `jobs` and `lincoln` keep their approved flat values. Never push a mark of illness, age or race; accuracy is not a push. A person is set by continuous measures, never a type.
- Commits are the user's. Say which files changed.
- Nothing approved is redrawn from scratch: the skull, its musculature and the six people's ruled measures are the base. The old head (`reels/props/head.toml`) is the surface this work replaces and retires in Z1; it is never the skin.
- The skin is one surface over bone, muscle and fat, read from the real meshes. A stand-in for a mesh is a workaround of an engine gap and is not written.

## Assumed until the user says otherwise

- Hair is built as solid masses with no strands, as Neomod builds everything. The trial (H0) settles its edge.
- Age is not one dial for a modeled person. Each thing age does (sag, creases, gray, thinning) is its own measure; `age` may set them together for an invented person.
- The work runs as rounds judged on sheets. Briefs and arcs are for engine gaps alone.
- A plain neck stump is drawn under every head from A1 on, because a head with no neck cannot be read. It is a stand-in; the neck's own work is still later.

## The steps

| Step | Title | State | Waits on |
|---|---|---|---|
| E1 | Engine: 64 carriers on one surface | done: landed as `7b5e5c49` | |
| S1 | The fit over bone and muscle | rejected 2026-12-12: a wrap, not a head. Replaced by A1; what it keeps is listed under S1 | E1 |
| A1 | One whole bald head, rough | rejected 2026-12-12: a second bag. Backed out. Replaced by E2 and W1 (the resettle in the method notes) | E1 |
| E2 | Engine: a loft wrapped over real meshes | done: landed by arc skin-wrap | |
| W1 | One whole head by the wrap (the gate) | open | E2 |
| A2 | The six, bald, against their photographs | open | W1 |
| S2 | Fat, by place | open | A2 |
| H0 | Hair's means, a trial | open | A2 |
| S3 | The nose | open | S2 |
| S4 | The lips | open | S3 |
| S5 | The lids | open | S4 |
| S6 | The ears | open | S5 |
| S7 | Motion: the mouth and jaw | open | S6 |
| S8 | Motion: the eyes and brows | open | S7 |
| S9 | Folds a pull makes, a trial | open | S8 |
| C1 | Skin tone and its zones | open | S8 |
| C2 | Creases at rest | open | S9, C1 |
| C3 | Marks and paint | open | C1 |
| H1 | The scalp: hairline and coverage | open | H0, S6 |
| H2 | The scalp: mass, length and curl | open | H1 |
| H3 | The scalp: gathered pieces | open | H2 |
| H4 | The brows' body | open | H0, S8 |
| H5 | The lashes | open | H4 |
| H6 | Facial hair | open | H0, S7 |
| H7 | Hair's color and gray | open | H3, H6 |
| P1 | Jobs | open | C3, H7 |
| P2 | Lincoln | open | P1 |
| P3 | King | open | P2 |
| P4 | Monroe | open | P3 |
| P5 | Kahlo | open | P4 |
| P6 | Mona Lisa | open | P5 |
| Z1 | Closing | open | P6 |

States: `open`, `review` (drawn, waiting on the user), `blocked` (waiting on an engine arc, named), `done`.

## What each step is

Every step works in `reels/props/skull.toml` unless it says otherwise, draws its sheets into `reels/out/`, and adds its sheet to `Scripts/make-pose-sheets.sh` where the sheet is one to keep.

### E1. Engine: 64 carriers on one surface

The user runs `/arc skin-carriers @briefs/skin-carriers-brief.md`. No session step.

### S1. The fit over bone and muscle

- **Make:** the skin's rings worked out from the skull's landmarks plus a tissue depth at each site, with the muscles under it, in place of the trial's hand-written `sk` tables. Look the depths up.
- **Sheets:** the six people and a plain person, bald, front, three-quarter and profile; the same with the skin faded over bone and muscle.
- **Bar:** nothing of bone or muscle stands outside the skin on any of them. The skin follows each casting's bone measures with no number written for that person. The outline, zoomed, has no step, kink or seam.

**Rejected by the user on 2026-12-12** ("a bag over the head"). What went wrong, so it is not done again:

- *The method.* The skin was built as padding round every bone and every muscle, joined. Skin does not do that: it bridges the temple and the hollow under the cheekbone, it does not hug them. Padding gave lumps that no tuning removes.
- *The bar.* "Nothing of muscle stands outside" made it worse: the muscles are schematic and wide, so covering them all blew the lower face out. And no line of the bar asked whether it looked like a head.
- *The order.* Five steps stood before the first sheet with a nose, lips, lids, ears or a neck on it, so none of them could be judged.

**Kept from it:** the looked-up depths and their source (method notes); the head's `skull_skin` param; the sheet `skin-fit` in `Scripts/make-pose-sheets.sh`; the forehead strips turned to lie on the bone; the field `skG`, cut down to the bone alone, as A1's number check that no bone stands outside the skin. **Dropped:** the padded surface and its `skfZ`, `skfJ`, `skfN` solids.

### A1. One whole bald head, rough (the gate)

Nothing after this step runs until the user says this head reads as a person.

- **Make:** on the plain person and on Jobs.
  1. *The surface, by pegs.* The way a face is built up over a skull by hand: about 30 pegs, each a bone landmark of this head plus the looked-up depth there, and a smooth surface through them. The surface is a few smooth curves (the middle line from nape over the crown to under the chin, and outlines across at the brow, the cheekbone, the mouth and the jaw's angle), each written `through` its pegs, so it is smooth between pegs by construction and bridges the hollows. No number is written for a person.
  2. *Every feature, rough, at once:* nose, lips, lids, ears, each placed and sized from the bone by a rule that is looked up (what the nose's opening and spine say of the nose, the teeth of the mouth's width, and so on), and a neck stump. Rough means right place and size, plain form.
  3. *Muscles do not shape the skin.* Where a schematic muscle stands outside a skin that is right at its pegs, that is noted as the muscle's fault and the muscle is left out of the picture; the skin is not grown to cover it.
- **Sheets:** (1) the plain person, bald, front, three-quarter and profile, large; (2) Jobs the same, beside his ruled photographs; (3) both with the skin faded over the bone, the pegs marked.
- **Bar:**
  - It reads as a human head in all three views, with no explaining. The user's call, and the gate.
  - The plain person's ruled proportions (looked up: eye line, nose base, mouth, chin, ear, head's width to height, profile's stand-offs) are within 5%.
  - Jobs's ruled front and profile are within 5% of his photographs on the same measures.
  - At every peg the skin stands at its depth within 1 mm, and no bone stands outside, by number.
  - The outline, zoomed, is one smooth line: no lump, pinch, step or seam.

**Rejected by the user on 2026-12-12** ("We just threw a 2nd bag over the top of this person's head") and backed out. Item 3 above, "Muscles do not shape the skin", was wrong: the skin is one surface over bone and muscle. The ovals through named points were a second workaround of the gap S1 worked round, that nothing in a member reads another surface. The record is in the method notes.

### E2. Engine: a loft wrapped over real meshes

The brief is written first; the user runs its arc. No session step. A mesh lofted from rings may take its rings from a wrap of named meshes of its member at rest, each with a depth, with hollows bridged by a ball of a stated radius.

Readings at landing, for W1:

- **The cost on the skull.** A scratch copy of `reels/props/skull.toml` whose `skin` wraps 23 meshes, the braincase, the face, the jaw's body, both arches, malars, rami, condyles and coronoids, the first two upper and lower teeth, and both masseters, temporalis, digastrics and pterygoids, each at depth 4, with `bridge = 20`, `stations = 48` and `around = 256`, drawn at 640 px, against the unchanged copy, by `liven timing --load`: a cold load of 429 ms wall and 1,584 ms processor against 212 ms and 401 ms, so the wrap adds 217 ms of wall time, nearly all in `build` (271 ms against 52). A warm load takes the wrap from the cache and costs what the unchanged copy does. Each `each` copy is named by its suffix, `arch-1`, `masseter-r-1`; the axis's ends were written where the refusals named the poles, `[0, -49.2, 0]` and `[0, 96.63, 0]`.
- **Is 256 round enough ([Q01]).** On the fixture's bridged skin (`Tests/LivenKitTests/Fixtures/wrap/`), worked again at 256 round, the largest stray of a chord between two neighboring columns from the cover cast at the chord's middle is 0.064 px; it was 0.103 px while the fixture's ridge tapered over 8 px. Around the ring 256 is ample on a skin like this one; a nose's wing on a head is W1's to read.
- **Along the axis.** A feature sharper than the space between stations sags between them: the fixture's ridge with an 8 px taper, rings about 6.5 px apart, left the skin's mesh 0.30 px inside the cover at the ridge's corner, measured square to the skin. At a 14 px taper it is within 0.25 px. A head whose landmarks are sharper than its stations' spacing wants more `stations` there, up to 128.

### W1. One whole head by the wrap (the gate)

Nothing after this step runs until the user says this head reads as a person.

- **Make:** on the plain person and on Jobs, in `reels/props/skull.toml` behind `skin`. The `skin` loft wrapped over the bone, the teeth, the muscles that have bulk, fat pads at a plain person's middle, and the measured nose, lips and lids at a thin depth, each with its looked-up tissue depth; the mouth's slit, the eyes' openings and the nostrils as reliefs; the nose tip's underside and the ears as melded locks; a neck. What the skin wholly covers is not drawn under it. No number is written for a person.
- **Sheets:** (1) the plain person, bald, front, three-quarter and profile, large; (2) Jobs the same, beside his ruled photographs; (3) both with the skin faded over bone, muscle and fat; (4) the outline of each, zoomed.
- **Bar:**
  - At depth 0 with no bridging, the skin's outline is the muscled skull's, by pixel.
  - Depth at about 20 landmarks is within 1 mm of the looked-up depth, by number.
  - It reads as a human head in all three views, with no explaining. The user's call, and the gate.
  - Jobs's ruled front and profile rows are within 5% of his photographs.
  - Each of nose, lips and lids either reads through the wrap or is named for rebuilding as reliefs in S3 to S5. A muscle that ridges the skin is named and mended as a muscle.

### A2. The six, bald, against their photographs

- **Make:** nothing new. The same means on all six. Each miss is named with the later step that owns it (fat, nose, lips, lids, ears) and its size, so those steps run largest miss first.
- **Sheets:** the six, bald, front and profile, each beside its ruled photograph; a table of misses.
- **Bar:** all six read as different people's heads. The table of misses is complete, and the order of S2 to S6 is confirmed or changed here.

### S2. Fat, by place

- **Make:** fat as pads under the skin, real meshes the wrap covers (the user's word, 2026-12-12): one overall fullness and a pad for each place fat sits: cheek, the cheek's apple, jowl, under the chin, upper lid, lower lid, temple. W1 draws them at a plain person's middle; this step gives them their range. Carry forward the measures already named in the method notes (`cheek_full`, `cheek_apple`, `jowl`, `cheek_fold`, `lid_full`). Look up where fat sits and how it fills and empties.
- **Sheets:** a plain person from lean to heavy in five steps, three views; each place alone, low and high.
- **Bar:** lean shows the cheekbone and the temple. Heavy softens the jaw's line and moves no bone landmark. Each place reads alone.

### H0. Hair's means, a trial

- **Make:** nothing to keep. Three cases on the fitted bald head: a cropped cap on the scalp, one brow, and a beard on a jaw that moves. Each tried as a shell, as melded locks and as toned art.
- **Sheets:** the three cases by the three means, front and turned; the beard with the jaw open and swung; each at 240 and 64 px.
- **Bar:** a recommendation of which means serves which length, how the hairline's edge is drawn, how direction shows without strands, what each costs a frame, and whether any meets the crossing limit. Any engine gap is a brief.

### S3. The nose

- **Make:** A1's rough nose refined, as reliefs with a melded tip: root, bridge, tip, wings, nostrils, by measures.
- **Sheets:** a variants sheet (each measure low and high); the six people in profile and front, ruled.
- **Bar:** each person's profile within 5% of the photograph's ruled proportions. The join to the face has no seam.

### S4. The lips

- **Make:** A1's rough lips refined, at rest: fullness of each, the bow, the width, the groove above and the groove below.
- **Sheets:** variants; the six people front and profile, ruled.
- **Bar:** lips surround the mouth's opening whole. Within 5% on the six.

### S5. The lids

- **Make:** A1's rough lids refined: upper and lower lids at rest with `lid_crease`, `lid_fold` and `lid_full`, on the eye's settled measures.
- **Sheets:** the eye rows of `Scripts/make-eye-types.sh` on skin; the six people's eyes, zoomed.
- **Bar:** any casting takes any amount of each measure. No gap between lid and eye in any view.

### S6. The ears

- **Make:** A1's rough ears refined, as melded locks: height, tilt, stand-off, lobe.
- **Sheets:** variants; the six people front and profile.
- **Bar:** the ear stands between brow and nose base where the photograph has it, within 5%. No seam at its foot.

### S7. Motion: the mouth and jaw

- **Make:** the mouth's regions as overlapping bands on all the lip's parts, the corners, the cheeks, the chin's pads and the nostrils' wings.
- **Sheets:** every mouth shape and every expression that moves the mouth, front and turned; each side alone.
- **Bar:** the opening ends at its corners. Lips stay whole when pressed, tucked, rolled in or pulled down. A lowered corner stays joined to the lower lip. No tent, no tear, at any strength.

### S8. Motion: the eyes and brows

- **Make:** the lids' and brows' regions as bands, the lower lids among them.
- **Sheets:** blink, wink, squint, each brow raised and lowered, each side alone, front and turned; every expression.
- **Bar:** a lid shuts fully. A raised brow does not ridge. One side moves alone.

### S9. Folds a pull makes, a trial

- **Make:** nothing to keep. The cheek's mound in a smile, the fold from nose to corner, the brow's lines and the lines at the eye's corner, each tried as form and as toned art that widens with the pull.
- **Sheets:** each fold both ways, at rest, half and full, at 240 and 64 px; the cost of each a frame.
- **Bar:** a recommendation of one way, with its cost. Any engine gap is a brief. Then it is built.

### C1. Skin tone and its zones

- **Make:** tone as a continuous measure of lightness and hue, carrying forward the old head's palette and Neomod's skin roles. Lips' color. One trial of a cheek zone.
- **Sheets:** a tone ramp on one head; lips light to deep; the cheek zone on and off, at 240 and 64 px.
- **Bar:** every tone keeps its three stepped shades readable. The user says whether zones beyond the lips belong in Neomod.

### C2. Creases at rest

- **Make:** the creases every face has (lid crease, the fold beside the nose, the groove under the lower lip) and the ones age adds, each its own measure, built the way S9 settled.
- **Sheets:** each crease low and high; one head young to old with every other measure held.
- **Bar:** each reads alone. None shows below the size the manner sheds it at.

### C3. Marks and paint

- **Make:** a mark as a place on the skin by address, a size, a color and whether it is raised; a freckle field as a density; lip paint, eye paint and a matte or shining finish.
- **Sheets:** each mark kind; a mark riding a smile; paint on and off.
- **Bar:** a mark stays on its place of skin through every expression.

### H1. The scalp: hairline and coverage

- **Make:** the hairline by measures (center height, temple recession, peak, sideburns, nape), carrying forward `hl_c` and `hl_r`; coverage and thinning at the crown.
- **Sheets:** variants on a cropped cap; the six people's hairlines front and profile, ruled.
- **Bar:** within 5% on the six. The edge reads at 64 px.

### H2. The scalp: mass, length and curl

- **Make:** hair's volume by region (top, sides, back), its length, and curl as a continuous measure that changes the outline.
- **Sheets:** variants; the outline of each, zoomed.
- **Bar:** the head's outline with hair is one clean line. A bone measure judged bald is not changed to suit the hair.

### H3. The scalp: gathered pieces

- **Make:** part, bun, braid, tail and set curls as constructions on the mass, carrying forward the old head's hairdos.
- **Sheets:** each construction front, three-quarter, profile and back.
- **Bar:** each reads from every view. Monroe's, Kahlo's and Mona Lisa's hair can be built from them.

### H4. The brows' body

- **Make:** the brow's body on its settled line, by the recorded measures (`brow_len`, `brow_head`, `brow_body`, `brow_tail`, `brow_gap`, `brow_lie`, `brow_dense`, `brow_color`, `brow_tuft`).
- **Sheets:** the brow rows of `Scripts/make-eye-types.sh`, plus thick, thin, tapered, joined, sparse and an animal's tuft; brows raised and lowered.
- **Bar:** the brow rides its regions. Kahlo's joined brow can be built.

### H5. The lashes

- **Make:** lashes on each lid's edge, by length and weight.
- **Sheets:** eyes open, half and shut, at 240 and 64 px.
- **Bar:** lashes follow the lid. Shed below the size they stop reading at.

### H6. Facial hair

- **Make:** facial hair by region (lip, chin, cheek, sideburn, neck) and by length, from stubble as tone to a full beard that changes the jaw's outline.
- **Sheets:** each region alone; lengths short to full; mouth open, smiling and swung.
- **Bar:** it rides the jaw and the lips with no gap at the corners. Lincoln's beard, King's mustache and Jobs's stubble can be built.

### H7. Hair's color and gray

- **Make:** a color each for scalp, brow and beard, with gray as a measure.
- **Sheets:** a color ramp; gray low to high.
- **Bar:** hair keeps its stepped shades in every color.

### P1 to P6. The six people

One person a step, in `reels/people-castings.liven`.

- **Make:** that person's skin, complexion and hair measures, from photographs found for the step. Where no color photograph exists (Lincoln, Mona Lisa), tone comes from written description, looked up, and the notes say it is less certain.
- **Sheets:** the person front, three-quarter and profile at 240 px and at 64 px; the ruled comparison.
- **Bar:** every ruled proportion within 5%. The whole outline, zoomed, clean. The caricature tests in the method notes passed.

### Z1. Closing

- **Make:** the old head's flat surface retired or put behind a param; the means handed to the animals; performance read; `./check-looks` and `./check-tests` green; the notebook, the method notes and a reel.
- **Bar:** the user closes `#skin`.

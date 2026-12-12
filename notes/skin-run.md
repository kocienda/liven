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

Then it marks the step in the table below: `done` when the bar is met, `review` when it waits on the user's answers. The user's answers come back to the same session; fixes are made in the same step, and the step is `done` only on the user's word. A change to the order, or a new step, is written into this file in the same turn.

## Rules every step works under

The full rules are in `notes/liven-method.md` and the project's `CLAUDE.md`. The ones that decide most:

- A modeled person is judged against photographs and ruled numbers, never by eye alone. Photographs are looked at in `/tmp` only; none is kept in the tree.
- Facts are looked up, not remembered, and kept only as our own words and round numbers. Check a license before keeping anything. Nothing of the user's or the project's goes into a search.
- An engine gap is never worked round in the model. It is written as a brief (`/tugplug:brief`), the step is marked `blocked`, and the step's close names the `/arc` line.
- The skull's defaults draw what they drew before: a new param's default changes nothing. `./check-looks` holds it.
- `jobs` and `lincoln` keep their approved flat values. Never push a mark of illness, age or race; accuracy is not a push. A person is set by continuous measures, never a type.
- Commits are the user's. Say which files changed.
- Nothing approved is redrawn from scratch: the old head (`reels/props/head.toml`) is carried forward where it serves.

## Assumed until the user says otherwise

- Hair is built as solid masses with no strands, as Neomod builds everything. The trial (H0) settles its edge.
- Age is not one dial for a modeled person. Each thing age does (sag, creases, gray, thinning) is its own measure; `age` may set them together for an invented person.
- The work runs as rounds judged on sheets. Briefs and arcs are for engine gaps alone.

## The steps

| Step | Title | State | Waits on |
|---|---|---|---|
| E1 | Engine: 64 carriers on one surface | open: `/arc skin-carriers @briefs/skin-carriers-brief.md` | |
| S1 | The fit over bone and muscle | open | E1 |
| S2 | Fat, by place | open | S1 |
| H0 | Hair's means, a trial | open | S1 |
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

### S2. Fat, by place

- **Make:** one overall fullness and an offset for each place fat sits: cheek, the hollow under the cheekbone, jowl, under the chin, upper lid, lower lid, temple. Carry forward the measures already named in the method notes (`cheek_full`, `cheek_apple`, `jowl`, `cheek_fold`, `lid_full`). Look up where fat sits and how it fills and empties.
- **Sheets:** a plain person from lean to heavy in five steps, three views; each place alone, low and high.
- **Bar:** lean shows the cheekbone and the temple. Heavy softens the jaw's line and moves no bone landmark. Each place reads alone.

### H0. Hair's means, a trial

- **Make:** nothing to keep. Three cases on the fitted bald head: a cropped cap on the scalp, one brow, and a beard on a jaw that moves. Each tried as a shell, as melded locks and as toned art.
- **Sheets:** the three cases by the three means, front and turned; the beard with the jaw open and swung; each at 240 and 64 px.
- **Bar:** a recommendation of which means serves which length, how the hairline's edge is drawn, how direction shows without strands, what each costs a frame, and whether any meets the crossing limit. Any engine gap is a brief.

### S3. The nose

- **Make:** the nose as reliefs with a melded tip: root, bridge, tip, wings, nostrils, by measures.
- **Sheets:** a variants sheet (each measure low and high); the six people in profile and front, ruled.
- **Bar:** each person's profile within 5% of the photograph's ruled proportions. The join to the face has no seam.

### S4. The lips

- **Make:** the two lips at rest: fullness of each, the bow, the width, the groove above and the groove below.
- **Sheets:** variants; the six people front and profile, ruled.
- **Bar:** lips surround the mouth's opening whole. Within 5% on the six.

### S5. The lids

- **Make:** upper and lower lids at rest with `lid_crease`, `lid_fold` and `lid_full`, on the eye's settled measures.
- **Sheets:** the eye rows of `Scripts/make-eye-types.sh` on skin; the six people's eyes, zoomed.
- **Bar:** any casting takes any amount of each measure. No gap between lid and eye in any view.

### S6. The ears

- **Make:** ears as melded locks: height, tilt, stand-off, lobe.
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

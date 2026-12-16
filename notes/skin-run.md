# The `#skin` run sheet

> **Frozen on 2026-12-15.** This file is the record of how the skin's work was run up to that day. It is no longer the place the work is picked up from, and its "How to use it", its closes and its steps' "Make" and "Bar" no longer govern. The charter, how the work is run, the playbook and the run are in `docs/creatures.md`; the mechanics of a quest are in `docs/quests.md`; each part is governed by its card, `notes/skin/<part>-card.md`. A step's text below is a starting point for that step's study and nothing more.

This is the one place that says what `#skin` still has to do, in what order, and where it stands. The detail of what was found and decided stays in `notes/liven-method.md`, under `#skin`; each part's rules are its rule sheet under `notes/skin/`; this file is only the order of work.

**Rewritten on 2026-12-12 with the user, after three whole-head rounds (S1, A1, W1) were each rejected as a bag over the head.** The record of those rounds is at the foot of this file and in the method notes.

## The method

The skull and the muscles went well because each bone and each muscle was built as one named part: its own rules, its own measures and ranges, its own catalog across people and creatures, ruled against references, on its own sheet, judged before the next part began. The skin is built the same way.

1. **The skin is broken into parts, like the bones.** Ten parts, listed below. Each has borders it shares with its neighbors, and each border is a named line placed from the skull.
2. **Each part gets a rule sheet before anything of it is drawn.** A file under `notes/skin/`, written to the template in `notes/skin/README.md`: what the part anchors to on the skull and muscles we have, its forms, its creases and lines, its measures and their ranges, what it does on each creature, how each measure is read off a photograph, and how the muscles under it move it.
3. **Each part is built in a step of its own, with its own sheet and its own gate.** The part is drawn on the skull and muscles, front view first, on the plain person, across its measures' range, on the creatures, and on Jobs ruled against photographs.
4. **Photograph fitting is part of every build.** A measure is not finished until it has been read off a photograph and the drawn part ruled against it.
5. **The whole head comes last.** It is the assembly of parts that have each passed. No whole head is drawn before then.

**One rule never covers two parts.** A rule that is applied to the whole head (an offset, an envelope, a padding, a wrap, an oval through points) is how each of the three rejected rounds was made. A session that finds itself writing one is to stop and say so.

## Build steps are quests

**From 2026-12-13, on the user's word, every build step of this sheet is run as a quest** (`docs/quests.md`), starting with B2, and no step of it is run on an arc. A quest has one goal, stated as a picture; one judge sheet of the real skull, drawn the same way every round; rounds of one idea each, looked at before anything else and kept or taken out by what the picture shows; a diagnosis before a third guess at one fault; and no stop between rounds. A step's bar below is what its goal must cover, and it is met when the picture meets it to the user's eye, never because its lines were worked through. Tests, documents and the commit come at the quest's end, from what worked. The prompt for a step is `/quest B2`. **A step marked done stays open** (`docs/quests.md`, "Earlier results stay open", on the user's word of 2026-12-14): when a later step shows that a done step blocks its goal, the done step is reopened at its root, passes again on its own sheet, and its row here is marked reopened; no step waits to ask. Where this sheet's "How to use it" and a step's "Make" differ from `docs/quests.md` on how the work is run, `docs/quests.md` governs.

## How to use it

One prompt runs every step:

> Do the next open step of `notes/skin-run.md`.

To run a particular step, name it: "Do step B3 of `notes/skin-run.md`."

There are two kinds of step for a part, and they close differently.

**A rules step (R)** writes one rule sheet and draws nothing. It closes with:

1. **Read:** the rule sheet's path.
2. **The measures:** the sheet's table of measures, each with its range and how it is read off a photograph.
3. **Yours to answer:** at most four numbered questions, each answerable in a word or a sentence.
4. **Next:** the next open step's name and title, and its prompt as a `tugprompt` offer.

**A build step (B)** builds the part its rule sheet describes and closes with:

1. **Look at:** the sheets it drew, by path, most important first. No more than four.
2. **Against the bar:** each line of the step's bar, passed or not, in a few words.
3. **The fitting:** the table of Jobs's measures for this part, each read off a photograph and ruled on the drawing.
4. **Yours to answer:** at most four numbered questions.
5. **Next:** the next step's prompt as a `tugprompt` offer, only if the writer's own reading is that the part passes.

**How a close is honest.** A bar line is "passed" only when it is met in full; anything else is "not passed", with the number. A sheet that does not read as the part it draws is said so in the first sentence. A step whose sheet fails offers no next step: it stops, says what failed and why, and waits. A step is `done` only on the user's word.

Then the session marks the step in the table below: `review` when it waits on the user, `done` on the user's word. The user's answers come back to the same session; fixes are made in the same step. A change to the order, or a new step, is written into this file in the same turn. A change to a part's rules is written into its rule sheet in the same turn.

## Rules every step works under

The full rules are in `notes/liven-method.md` and the project's `CLAUDE.md`. The ones that decide most:

- **Front view first.** The front is the view all three rejected rounds failed in. Every build's first sheet leads with it.
- **A part is drawn on the skull and muscles it sits on**, with the bone and muscle around it showing, so that its anchors can be seen. No whole head of skin is drawn before W2.
- **The skin is built from the skull and musculature we have.** Each part's rules read the real bone and muscle of this head: landmarks, edges and surfaces already in `reels/props/skull.toml`. No number is written for a person; a person is the measures.
- **Creases and lines are forms, not paint added later.** Each belongs to one part's rule sheet, with where it runs, what it is tied to and how deep it is.
- **Every rule is a rig.** Each form is set by named measures with ranges, a plain person at the default, and the same measures carry the part to a dog, a cat, a horse, a cow and a mouse. Where a creature needs a form a person does not have, the rule sheet says so and names it.
- A modeled person is judged against photographs and ruled numbers, never by eye alone. Photographs are looked at in the quest's ignored `scratch/<quest>/photos/` only (never `/tmp`, on the user's word of 2026-12-14), each license read first; none is kept in the tree's record.
- Facts are looked up, not remembered, and kept only as our own words and round numbers. Check a license before keeping anything. Nothing of the user's or the project's goes into a search.
- An engine gap is never worked round in the model. It is written as a brief (`/tugplug:brief`), the step is marked `blocked`, and the step's close names the `/arc` line.
- The skull's defaults draw what they drew before: a new param's default changes nothing. `./check-looks` holds it.
- `jobs` and `lincoln` keep their approved flat values. Never push a mark of illness, age or race; accuracy is not a push. A person is set by continuous measures, never a type.
- Commits are the user's. Say which files changed.
- Nothing approved is redrawn from scratch: the skull, its musculature and the six people's ruled measures are the base. The measures already taken from photographs for the nose, the lips and the lids are carried into their parts' rule sheets. The old head (`reels/props/head.toml`) is the surface this work replaces and retires in Z1; it is never the skin.

## Assumed until the user says otherwise

- Each part is two steps, its rules and then its build, so that pictures come steadily. All ten rule sheets are not written before the first build.
- The first rule sheet (R1, the eye) is the pattern. The user judges its level of detail before any other is written.
- The parts are joined early, not only at the end: J1 joins the first three as one surface, so that a problem in joining is found on three parts and not on ten.
- How a part is made in the engine (a loft, reliefs, shells, locks, pads as real meshes, carried regions) is settled in that part's rule sheet, under "Means", and proved in its build. What E1 and E2 landed is there to be used where a part's rules call for it and nowhere else.
- The creatures on every build's sheet are the five the skull already casts in `reels/skull-castings.liven`: horse, cow, mouse, dog and cat.
- Hair is built as solid masses with no strands, as Neomod builds everything. The trial (H0) settles its edge.
- Age is not one dial for a modeled person. Each thing age does (sag, creases, gray, thinning) is its own measure; `age` may set them together for an invented person.
- Briefs and arcs are for engine gaps alone.

## The parts

| # | Part | Holds | Rule sheet |
|---|---|---|---|
| 1 | Eye | the socket's hollow, the upper lid and its fold, the lower lid and the bag under it, both corners | `notes/skin/eye.md` |
| 2 | Brow, forehead and temple | the brow's ridge of skin, the forehead, the temple's hollow, the lines of each | `notes/skin/brow.md` |
| 3 | Nose | the root, the bridge, the tip, the wings, the nostrils, the crease behind the wing | `notes/skin/nose.md` |
| 4 | Cheek | the apple, the hollow under the cheekbone, the fold from the nose's wing to the mouth's corner | `notes/skin/cheek.md` |
| 5 | Mouth | both lips, the corners, the groove under the nose | `notes/skin/mouth.md` |
| 6 | Chin | the chin's pad and the fold under the lower lip | `notes/skin/chin.md` |
| 7 | Jaw | the jaw's line, the jowl, under the chin | `notes/skin/jaw.md` |
| 8 | Ear | the ear and its join to the head | `notes/skin/ear.md` |
| 9 | Vault | the scalp over the braincase, to the nape | `notes/skin/vault.md` |
| 10 | Neck | the neck's column and its join under the jaw and at the nape | `notes/skin/neck.md` |

## The steps

| Step | Title | State | Waits on |
|---|---|---|---|
| K0 | Clear the ground | done 2026-12-12: W1 backed out on the user's word | |
| R1 | The eye's rules (the pattern for every rule sheet) | done 2026-12-12, on the user's word: `notes/skin/eye.md`, eight skin measures, two engine briefs that B1 waits on | K0 |
| B1 | The eye, built | **gate reopened 2026-12-15 by the pupils quest and passed again**: the socket turned in to 43.5 at an orbit of 0.085 and the eye made 0.8 for Leonardo's pupils, and the still skin closed 1 px of bone behind a facet of the nasal bones from the outer three-quarter; the bones sampled 48 along, the gate reads 0 px in all nine pictures (`notes/skin/eye-plain-readings.md`, "Reopened 2026-12-15"). Before that, **reopened 2026-12-14 by the B2 quest and passed again**: the eye stood about 8 mm too far forward in the bone, so the socket was set back (`orbit_set`, `orbit_turn`, `eye_proud`) and the still skin's edge brought to 0.2 mm off the lids' ball (`pst`); its gate reads 0 px at the eye in nine whole pictures, set `scratch/brow/out/eye-q116/set.png`, in `notes/skin/eye-plain-readings.md`, "Reopened 2026-12-14". The carry check's creatures and Jobs were not drawn again. Before that: done 2026-12-13, on the user's word, by the arc `skin-eye-plain` (`briefs/skin-eye-plain-brief.md`): the eye is built into `reels/props/skull.toml` for both eyes as what the craft builds, the eyeball, the skull's two lid caps as lids of skin that turn over it, the upper lapping the lower, and a still sheet of skin a side whose inner edge rests on the lids and tucks under them at the corners and along the lower lid, the fold that edge over the upper lid with its line painted, the lash line, the lower crease and the groove painted, a blink the lids turning; the eye seated by the bone, on the line through the orbital rim's corners and stood out until its corners clear the bone; the same parts and measures on every creature, so a mix of two castings is an eye. One folding sheet, a rolled fold, skin at bone depth and edges that meet exactly are withdrawn. It is drawn wherever the eye is (`eye_bare`, `muscles = 2`), `eye_skin = 0` leaves the still skin out, and a head hands its skull both, so a movie turns it on for a cast person with no change to the casting. Every term of the bar passed: the plain eye open, half shut and shut from the front, from below and from the outer three-quarter view, the strip of lid 2.0 mm, its blink, and the carry check on the horse, the mouse, Jobs's skull, `lid_crease` 0, `lid_hood` 1.2 and the half-way mix of person and horse (`notes/skin/eye-plain-readings.md`, each with its picture and number). Its cost: a skull that draws no eye loads as it did; the drawn eye loads in 463 ms cold against 211 for the bare caps, a blink frame paints in 6 to 9 ms. Deferred: `lid_hood` 1, `lid_crease_in`, `lid_hood_out`, `lid_fold`, `lid_full` and `lid_bag` to the first casting that needs one; the profile and the inner three-quarter view to R2 and J1; the still skin's outer border to the neighbor's skin; the creatures' and Jobs's eyes to likeness to B1c and B1j, with the proposals for B1j and the plain person's `lid` (0.1) in the readings, no casting changed. The construction is `notes/skin/eye.md` sections 5 and 9. `mesh-soften` landed the same day (`cc48984803`) and answers the tone patches. The account before the recast: the band's trial ran on 2026-12-13 and has not passed. The engine's new surface landed (`98ed4b12`) and the eye was built on a scratch skull as one band of rings in space from the lid's edge on the ball to the orbital rim, both lids part of it. What holds: nothing shows through the opening from the front, from below or from the outer three-quarter view (0 px, where the fourth round had 16,800 of bone at the looked-up depths); the margin is on the lid's ball within 0.22 mm; the fold's edge is within 0.2 mm of where `lid_hood` puts it at a crease of 0.6; the band is 57,825 vertices of 262,144; a mesh of rings in space takes carried regions with nothing built. What fails: in profile 78 to 84 px of the band's inside and up to 40 of bone show through the opening, and the picture reads as a mask stood off the face; the platform's strip is 1.6 to 2.4 mm at a hood of 0.6 and still 0.85 to 1.6 mm over the lid's outer tenth at 1 and 1.2; `lid_hood` does nothing below 1 at a crease of 0; the fold's tone edges at its outer end are blotches; the opening is 0.91 iris widths high against the photographs' 0.62, which is the skull's `lid` and no skin measure; and the blink by carried regions fails: shut, the margins meet but for 0.2 mm, the fold does not unfold, the lid's skin stretches from 7.2 to 10.0 mm in the two deepest tones, and at a crease of 0 the lid does not shut. Not measured: the border's depth, since no section can be cut through a mesh of rings in space. Whether it reads as an eye from the front is the user's call and is open. The whole account, each term with its picture and number, is in `notes/skin/eye.md` section 10, the profile in sections 5 and 9, and what is open in section 12. B1 builds nothing until the user's word. Before it, on 2026-12-12, the hood trial's fourth round failed, on the scratch model and its means, with no engine fault found. Both engine arcs had landed (`e92e6b35`, the opening's wall; `1c633283`, a wrap's tone edges) and both hold on the skull: the under side from below is one whole band, and the tone edges no longer step. What fails: bone shows through the opening at the inner corner from the outer three-quarter view and from below, and the background at the outer corner from the inner three-quarter view, at every skin depth tried; at the looked-up depths (read 6.7 to 7.2 mm above and 6.6 to 7.0 below) the skin stands 4 to 6 mm off the lids and bone shows from the front too; the strip of lid is 2.9 mm at its outer end against 2; and the fold's outer end is a slab and specks. The user said on sight that it looks bad. The whole account is in `notes/skin/eye.md` section 10. The means is changed on the user's word the same day: the eye's skin is one band built outward from the lid's edge on the ball to the orbital rim, both lids part of it, and no hole in a sheet. It waits on two arcs in order: `/arc skin-rings-in-space @briefs/skin-rings-in-space-brief.md`, the engine's new surface, then `/arc skin-eye-band-trial @briefs/skin-eye-band-trial-brief.md`, the trial. B1 builds nothing until that trial passes on the user's word. Before it, the third round failed on the engine (`briefs/skin-relief-wall-brief.md`, since landed): term 1 fails (the fold's under side, the opening's `rim` wall, is drawn in pieces from below), term 4 fails (the fold's pointed tail is drawn in stair steps, with no `meld`, `into` or toned art in it), term 2 is not passed (a wedge of bone at the inner corner was the scratch model's and is closed from the front; two views were not read by pixels), term 3 was not judged, term 5 passes at the size drawn (about 102,000 vertices at 1,600 px). The bone was wrapped at 2.5 mm, not the looked-up depths. Both failures are shown on the relief edges egg alone. The whole account is in `notes/skin/eye.md` section 10; the trial runs again when the arc lands, and B1 builds nothing until it passes on the user's word. Its history: both engine briefs landed; the blink's cost is closed; the hood roll's engine work landed and drew no hood. The hood trial on the skull's orbit (`notes/skin/eye.md`, sections 9 and 10) found the means with the engine as it stands, the fold as the skin's own edge over the skull's lid caps, and called for no brief. Set beside four photographs it holds in its main forms and within the range of its one number; its corners, rolled edge, lit platform and the lower lid's margin are not drawn and are B1's. The user's answers that day: one more round to prove it out, the upper lid is the lid cap, the `into` work is kept. That round, on the rolled edge and the two corners, failed: the lid cap shows as a strip ending halfway across the iris, the three-quarter view runs in under the fold to bare bone, and the edges are ragged for a cause not yet found. The ragged edges, isolated on a plain egg, are the engine's: `briefs/skin-relief-edges-brief.md`. That brief's arc landed the same day (`8700e83a`): a taper fall's tone edges draw as one curve, held on the relief edges egg and not yet on a host that is melded or joined, and the hole's bump was the scratch member's eyeball standing through the skin, not the engine. The trial's other two faults are B1's own to mend, by the four terms under "What B1 must do that the trial did not" in section 10 of the eye's sheet | R1 |
| R2 | The brow, forehead and temple: rules | review, 2026-12-13: `notes/skin/brow.md`, five skin measures (`brow_full`, `temple_full`, `temple_pit`, `fore_lines`, `frown_lines`), the part meant as one still sheet across both sides; four questions wait on the user, and no engine brief is called for before B2's first hour | B1 |
| B1c | The eye on the five creatures, each reading as that creature's | open; taken out of B1 on 2026-12-13, a brief of its own. B1's carry check shows the construction reaches a horse and a mouse; this step makes each creature's eye to likeness, with the forms a person does not have, each added as a measure every eye has, at 0 on a person, so every mix of two creatures stays an eye. Built on B1's eye as it stands in `reels/props/skull.toml`, with the measures B1 left unwritten (`notes/skin/eye.md` section 5) | B1 |
| B1j | Jobs's eye, ruled against photographs | open; taken out of B1 on 2026-12-13, a brief of its own. Each of the eye's measures read off photographs and set, each ruled row within 5%. Starts from B1's two proposals in `notes/skin/eye-plain-readings.md`, Step 6: the plain person's `lid` 0.1 against the photographs' opening, and Jobs's eye seated by reading his orbit's turn and cheek's width off photographs, since on his skull the clearance step stands the eye 10.1 mm out (`eye_gap` 0.30 the nearest single value, at the cost of lids turned 30 degrees out) | B1 |
| B2 | The brow, forehead and temple, built | **reopened 2026-12-15 by the pupils quest and passed again**: the socket's turn of 55.8 set the pupils 0.374 apart against Leonardo's 0.294; turned to 43.5 at an orbit of 0.085 with the eye 0.8, the outer orbital rim stood through the skin, and the skin's lower border was pushed clear of the bone at the outer corner and the nose's root; `Scripts/check-skin.sh` green at all five settings (`notes/skin/brow-readings.md`, "Reopened 2026-12-15"; `notes/skin/pupils-readings.md`). Before that, **done 2026-12-14, on the user's word, for the plain person**, as a quest of 120 rounds: readings in `notes/skin/brow-readings.md`. The plain person's forehead, brow and temple read as the upper third of a face from the front, three-quarter and profile, and the ridge is clean by measure and by sheet at five settings, the Neanderthal's among them. It reopened B1 and set the socket back in the bone. Its end: the trial params folded in, dead definitions removed, the creatures', the adult's and the heads' castings pinned to the defaults they were made on (each draws pixel for pixel what it drew), the gate `Scripts/check-skin.sh` written, `./check-tests` and `./check-looks` green. Accepted as it stands: a 0.3 mm barb in the shade at each brow's outer end, under where the hair will lie. Not done, each a quest after this one by its scope and none of them blocking R3: the measures low and high, the five creatures, Jobs. What it assumes of later parts is at the end of its readings. Earlier, through q96 (2026-12-13): **Reopens B1** (2026-12-14, on the user's word): the eye stands about 8 mm too far forward in the bone beside Leonardo's profile, and the socket's depth is to be set in the bone, with the eye's skin passing again on its own sheet. Earlier: built on the plain person behind `brow_skin` in `reels/props/skull.toml` and not passed (2026-12-13). The five creatures fail, `brow` = 0.03 shows bone and muscle through the sheet, the measures sheet is framed too close to read, and Jobs is not fitted. Sheets by `Scripts/make-brow-sheets.sh` | R2 |
| R3 | The nose's rules | review, 2026-12-14: `notes/skin/nose.md`. Rewritten the same day on the user's answers: the nose is built from the inside out, its bone corrected and its cartilages modeled first (step B3a, added) and then one skin over the whole nose (B3); the existing form's measures are kept as the outer nose's and its drawn surfaces are replaced. Five skin measures (`wing_crease`, `wing_above`, `tip_notch`, `nose_groove`, `nose_thick`) and three of the frame (`dome_gap`, `nose_spine`, `nose_spine_up`) beside the twenty-six carried. Two findings read off the skull: the brow's border stands 6 mm ahead of the form's back at the root, and the nasal bones stand 12 mm under the nose's back at their end. All four questions are answered (at the sheet's end): one skin over modeled cartilage, the bone reopened, the notch and the lower line built in and no false nostril, and B3 may stand the eye's inner edge out. Four engine questions are named for B3's first hour, none briefed | B2 |
| B3a | The nose's frame: its bone corrected and its cartilages modeled, on bare bone | **done 2026-12-14, on the user's word** (first marked review after 13 rounds with faults still open, which the user sent back the same day; 14 more rounds, a14 to a27, closed them): readings in `notes/skin/nose-frame-readings.md`. The frame draws under `nose_frame` (off by default): leaning nasal bones ending 3.0 mm under the back, an arched opening, the spine, the middle wall, two upper side cartilages, two lower cartilages with their legs and bends, the grains and the pad; 39 of 39 sizes of form 0 in range by formula; the outer nose unmoved and the castings pinned at 0 px; `Scripts/check-skin.sh` 19 of 19, `./check-tests` green, `./check-looks` 0 differ. **Reopened 2026-12-15 by the quest `nose-ring` (`notes/skin/nose-ring-readings.md`) and passed again:** two of its passes had been read off a formula's named number rather than the surface. The outer leg's plate measured 0.17 to 0.61 mm thick square to itself and crossed itself, and is now 0.7 laid square under `nose_ring = 1` with no crossing. The outer leg measured 13.05 mm wide across its middle, and is now narrowed at its root to 11.03 mm. All 39 sizes are in range on the surface, and `Scripts/check-skin.sh` 23 of 23. One thing for the user: the frame at form 0's sizes puts the outer legs' rear and the grains outside the existing nose's side wall, which is too narrow to hold them, so B3's skin is wider there; the user settled this the same day: the frame stays true to form 0. Added 2026-12-14 on the user's word, that the cartilage is modeled before any skin. `notes/skin/nose.md`, section 3's form 0 and sections 9 and 10 | R3 |
| B3 | The nose, built: one skin over the frame | open | B3a |
| J1 | Three parts joined: eye, brow and nose as one surface | open | B3 |
| R4 | The cheek's rules | open | J1 |
| B4 | The cheek, built | open | R4 |
| R5 | The mouth's rules | open | B4 |
| B5 | The mouth, built | open | R5 |
| R6 | The chin's rules | open | B5 |
| B6 | The chin, built | open | R6 |
| R7 | The jaw's rules | open | B6 |
| B7 | The jaw, built | open | R7 |
| R8 | The ear's rules | open | B7 |
| B8 | The ear, built | open | R8 |
| R9 | The vault's and the neck's rules | open | B8 |
| B9 | The vault and the neck, built | open | R9 |
| W2 | The whole head, assembled (the gate) | open | B9 |
| A2 | The six, bald, against their photographs | open | W2 |
| A3 | The five creatures, whole | open | W2 |
| M1 | Motion: the mouth and jaw | open | A2 |
| M2 | Motion: the eyes and brows | open | M1 |
| M3 | Folds a pull makes | open | M2 |
| C1 | Skin tone and its zones | open | A2 |
| C2 | What age adds | open | M3, C1 |
| C3 | Marks and paint | open | C1 |
| H0 | Hair's means, a trial | open | A2 |
| H1 | The scalp: hairline and coverage | open | H0 |
| H2 | The scalp: mass, length and curl | open | H1 |
| H3 | The scalp: gathered pieces | open | H2 |
| H4 | The brows' body | open | H0, M2 |
| H5 | The lashes | open | H4 |
| H6 | Facial hair | open | H0, M1 |
| H7 | Hair's color and gray | open | H3, H6 |
| P1 | Jobs | open | C3, H7 |
| P2 | Lincoln | open | P1 |
| P3 | King | open | P2 |
| P4 | Monroe | open | P3 |
| P5 | Kahlo | open | P4 |
| P6 | Mona Lisa | open | P5 |
| Z1 | Closing | open | P6 |

States: `open`, `review` (waiting on the user), `blocked` (waiting on an engine arc, named), `done`.

## What each step is

Every build works in `reels/props/skull.toml` unless it says otherwise, behind params whose defaults draw nothing new, draws its sheets into `reels/out/`, and adds each sheet worth keeping to `Scripts/make-pose-sheets.sh`.

### K0. Clear the ground

- **Make:** nothing new. Decide with the user what of W1 stays in `reels/props/skull.toml`, which is uncommitted: the wrapped `skin` loft, the two fat pads, the `hide` and `opacity` formulas on every wrapped mesh, and `reels/skin-wrap*.liven` with their case in `Scripts/make-pose-sheets.sh`. The recommendation is to back all of it out, as A1 was, so that B1 starts from the committed skull; the record stays in the method notes.
- **Bar:** the tree holds no skin that was rejected. `./check-looks` passes. The user has said what was kept.

**Done on 2026-12-12.** The user committed W1's work with the rewritten run sheet (`263037fa`) and asked for it backed out. `reels/props/skull.toml` and `Scripts/make-pose-sheets.sh` are again what they were before W1 (the skull the same bytes as `63340f0e`), and `reels/skin-wrap.liven` and `reels/skin-wrap-through.liven` are removed. Nothing of W1 is kept in the tree; its record is in the method notes. `./check-looks`: 90 looks, 0 differ.

### R1. The eye's rules (the pattern)

- **Make:** `notes/skin/eye.md`, in full, to the template in `notes/skin/README.md`. Look up what the template asks: where the lids' skin is tied to the orbit's rim, the upper lid's fold and what makes a hooded, a creased and a single lid, the lower lid's bag and the groove under it, the corners and the fold over the inner corner, how deep the eye sits under the brow, and what each of the five creatures does differently. Carry forward the lids' measures already taken from photographs and the measures the method notes hand to the skin (`lid_full`, `lid_crease`, `lid_fold`). Draw nothing.
- **Bar:** every section of the template is answered for the eye, with its sources. Each measure has a range and a way to read it off a photograph. The user says the level of detail is right; if it is, this sheet is the pattern for the rest, and anything the user changes in it is changed in the template in the same turn.

### B1 to B9. A part, built

Each build step is the same shape. Its rule sheet says what is particular to it, under "The build's sheets and bar".

The eye is the exception, on the user's word of 2026-12-13: B1 is the plain eye, its blink and a carry check, built as an eyeball, two turning lids and still skin (`briefs/skin-eye-plain-brief.md`), and the creatures and Jobs below are B1c's and B1j's for that part. A3 and P1 wait on those two for the eye.

- **Make:** the part, as its rule sheet's forms, lines and measures, anchored as the sheet says, on the plain person. Then the same rules on the five creatures by their measures. Then Jobs: each of the part's measures read off photographs and set.
- **Sheets:** (1) the part on the plain person, on the skull and muscles, front, three-quarter and profile, large, front first; (2) each measure low and high; (3) the part on the five creatures; (4) Jobs's part beside his ruled photographs (the photograph side in the ignored `scratch/` only).
- **Bar:**
  - It reads as that part of a living face from the front, with no explaining. The user's call, and the gate.
  - Each crease and line of the rule sheet shows where the sheet says it runs.
  - Each measure reads alone, low and high, and breaks nothing at either end.
  - On each creature the part reads as that creature's.
  - Jobs's ruled rows for this part are within 5% of his photographs.
  - The part's borders stand on the lines its rule sheet names, ready for its neighbors.
  - The skull's defaults draw what they drew: `./check-looks`.

A build that needs to change its rule sheet changes it in the same turn and says so in its close.

A build is run as a quest (`docs/quests.md`), never on an arc. It runs `Scripts/check-skin.sh` (`just skin`) before its first round and after its last: the script holds every part built so far to the numbers its quest passed on, the surfaces by `liven measure` over `reels/measure/` and the eye by picture, so a part that opens an earlier one again is seen to. At its close a build adds its own surface's measure file and bounds to that script, and pins any casting its new defaults would move.

### R2 to R9. A part's rules

Each is R1's shape for its part, to the template, drawing nothing. Each names the borders it shares with parts already built and takes those lines as they stand. What each must look up, beyond the template:

- **R2, brow, forehead and temple:** the skin's depth over the brow ridge and the forehead; the temple's hollow and what bounds it; the forehead's lines and the lines between the brows, at rest; a creature's brow.
- **R3, nose:** what the nose's opening, its bones and the spine under it say of the nose's length, width and tip; the wing and the crease behind it; the nostril's shape; the measures already taken from photographs; a creature's nose pad and nostril.
- **R4, cheek:** where the cheek's fat sits and what ties the skin down round it; the apple; the hollow under the cheekbone; the fold from the nose's wing to the mouth's corner; the measures `cheek_full`, `cheek_apple` and `cheek_fold`; a creature's cheek, and a grazer's long one.
- **R5, mouth:** what the teeth and the jaw say of the mouth's width and the lips' height; each lip's fullness, the bow, the red's edge, the corners, the groove under the nose; the measures already taken from photographs; a creature's lips and a split upper lip.
- **R6, chin:** the chin's pad over the bone, the fold under the lower lip, a cleft; a creature's chin, where there is one.
- **R7, jaw:** the skin along the jaw's line, the chewing muscle under it, the jowl (`jowl`) and what holds it, under the chin to the neck; a creature's jaw.
- **R8, ear:** the ear's place against the brow and the nose's base, its height, tilt, stand-off and lobe, and its join to the head; each creature's ear, which differs most of all.
- **R9, vault and neck:** the scalp's depth over the braincase; the nape; the neck's column, the muscles that show in it, the larynx, and its joins under the jaw and behind the ear; a creature's neck.

### J1. Three parts joined

- **Make:** the eye, the brow and the nose, already passed, joined as one surface along the borders their rule sheets name. This step exists to find a problem in joining while there are three parts and not ten.
- **Sheets:** the middle of the face on the plain person and on Jobs, front, three-quarter and profile; each border zoomed.
- **Bar:** no seam, step or gap on any border, in any view. Nothing of the three parts looks different from its own build's sheet. Whatever was learned about joining is written into the template, for the parts still to come. If the parts cannot be joined with what the engine has, that is a brief, and the step is `blocked`.

### W2. The whole head, assembled (the gate)

- **Make:** nothing new. The ten parts joined, on the plain person and on Jobs.
- **Sheets:** (1) the plain person, bald, front, three-quarter and profile, large; (2) Jobs the same, beside his ruled photographs; (3) both with the skin faded over bone and muscle; (4) the outline of each, zoomed.
- **Bar:**
  - It reads as a living person's head in all three views, with no explaining. The user's call.
  - Jobs's ruled front and profile rows are within 5% of his photographs.
  - No border between parts shows.
  - Nothing of bone or muscle stands outside the skin, by number.

### A2. The six, bald, against their photographs

- **Make:** each of the other five people's measures for every part, read off photographs as each rule sheet says.
- **Sheets:** the six, bald, front and profile, each beside its ruled photograph; a table of misses by part.
- **Bar:** all six read as different people's heads. Each ruled row within 5%. Each miss is named with the part whose rules it calls into question, and those rule sheets are mended.

### A3. The five creatures, whole

- **Make:** nothing new beyond what each part's build drew on the creatures: the ten parts joined on the horse, the cow, the mouse, the dog and the cat.
- **Sheets:** each creature, front, three-quarter and profile, beside a ruled photograph of its kind.
- **Bar:** each reads as that creature, alive. Each form a creature needed that a person does not have is in its part's rule sheet.

### M1. Motion: the mouth and jaw

- **Make:** what the mouth's, the chin's, the cheek's and the jaw's rule sheets say under "Motion", built: the muscles under those parts moving their forms and their lines.
- **Sheets:** every mouth shape and every expression that moves the mouth, front and turned; each side alone.
- **Bar:** the opening ends at its corners. Lips stay whole when pressed, tucked, rolled in or pulled down. A lowered corner stays joined to the lower lip. No tent, no tear, at any strength.

### M2. Motion: the eyes and brows

- **Make:** what the eye's and the brow's rule sheets say under "Motion", built.
- **Sheets:** blink, wink, squint, each brow raised and lowered, each side alone, front and turned; every expression.
- **Bar:** a lid shuts fully. A raised brow does not ridge. One side moves alone.

### M3. Folds a pull makes

- **Make:** the folds that are not there at rest: the cheek's mound in a smile, the deepening of the fold from nose to corner, the brow's lines and the lines at the eye's corner under a pull. Each rule sheet names its own; this step builds them.
- **Sheets:** each fold at rest, half and full, at 240 and 64 px; the cost of each a frame.
- **Bar:** each fold grows from the line its rule sheet names and returns to it. Any engine gap is a brief.

### C1. Skin tone and its zones

- **Make:** tone as a continuous measure of lightness and hue, carrying forward the old head's palette and Neomod's skin roles. Lips' color. One trial of a cheek zone.
- **Sheets:** a tone ramp on one head; lips light to deep; the cheek zone on and off, at 240 and 64 px.
- **Bar:** every tone keeps its three stepped shades readable. The user says whether zones beyond the lips belong in Neomod.

### C2. What age adds

- **Make:** each part's creases already stand at rest by its rules. This step adds what age does to them and to the pads, each its own measure: deeper lines, sag at the lids, the cheek and the jowl.
- **Sheets:** each measure low and high; one head young to old with every other measure held.
- **Bar:** each reads alone. None shows below the size the manner sheds it at.

### C3. Marks and paint

- **Make:** a mark as a place on the skin by address, a size, a color and whether it is raised; a freckle field as a density; lip paint, eye paint and a matte or shining finish.
- **Sheets:** each mark kind; a mark riding a smile; paint on and off.
- **Bar:** a mark stays on its place of skin through every expression.

### H0. Hair's means, a trial

- **Make:** nothing to keep. Three cases on the assembled bald head: a cropped cap on the scalp, one brow, and a beard on a jaw that moves. Each tried as a shell, as melded locks and as toned art.
- **Sheets:** the three cases by the three means, front and turned; the beard with the jaw open and swung; each at 240 and 64 px.
- **Bar:** a recommendation of which means serves which length, how the hairline's edge is drawn, how direction shows without strands, what each costs a frame, and whether any meets the crossing limit. Any engine gap is a brief.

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
- **Bar:** the brow rides its skin. Kahlo's joined brow can be built.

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

- **Make:** that person's complexion and hair measures, and a last ruling of every part's measures, from photographs found for the step. Where no color photograph exists (Lincoln, Mona Lisa), tone comes from written description, looked up, and the notes say it is less certain.
- **Sheets:** the person front, three-quarter and profile at 240 px and at 64 px; the ruled comparison.
- **Bar:** every ruled proportion within 5%. The whole outline, zoomed, clean. The caricature tests in the method notes passed.

### Z1. Closing

- **Make:** the old head's flat surface retired or put behind a param; performance read; `./check-looks` and `./check-tests` green; the notebook, the method notes and a reel.
- **Bar:** the user closes `#skin`.

## What came before, and why it is not done again

Three rounds each drew one whole head by one rule, and each was rejected by the user on 2026-12-12 as a bag over the head. The full record is in `notes/liven-method.md` under `#skin`.

| Step | What it was | Why it failed |
|---|---|---|
| E1 | Engine: 64 carriers on one surface | done: landed as `7b5e5c49` |
| S1 | The fit over bone and muscle: padding round every bone and muscle, joined | Skin does not hug every hollow. No line of the bar asked whether it looked like a head |
| A1 | One whole bald head, rough: ovals through about 30 pegs, with rough features | "We just threw a 2nd bag over the top of this person's head." Backed out |
| E2 | Engine: a loft wrapped over real meshes | done: landed by arc skin-wrap |
| W1 | One whole head by the wrap: the outer envelope of about 140 meshes, each at a depth | "A complete horror show", a third bag. The muscles are a diagram of pulls, not the bulk of a face, and an envelope fills every hollow a face is made of. Its close also reported a failed gate as a draft |

What all three share: the whole head in one step, by one rule, with the features and the creases left for later. The steps this file once listed after them (A2, S2 to S9) are replaced by the parts above.

**Kept from them, for a part's rules to use where they call for it:** the looked-up tissue depths and their source (method notes, under S1); the head's `skull_skin` param; the forehead strips turned to lie on the bone; E1's carried regions and E2's wrap in the engine.

**E2's readings at landing**, kept for any part that wraps:

- **The cost on the skull.** A scratch copy of `reels/props/skull.toml` whose `skin` wraps 23 meshes, each at depth 4, with `bridge = 20`, `stations = 48` and `around = 256`, drawn at 640 px, against the unchanged copy, by `liven timing --load`: a cold load of 429 ms wall and 1,584 ms processor against 212 ms and 401 ms, nearly all in `build`. A warm load takes the wrap from the cache. Each `each` copy is named by its suffix, `arch-1`, `masseter-r-1`.
- **Is 256 round enough.** On the fixture's bridged skin, at 256 round, the largest stray of a chord between two neighboring columns from the cover is 0.064 px.
- **Along the axis.** A feature sharper than the space between stations sags between them. A head whose landmarks are sharper than its stations' spacing wants more `stations` there, up to 128.

**W1's readings**, kept for the same reason: a wrap's axis end must stand on the cover's pole, so a straight axis never ends open and a neck is ended by a `cut`; a wrap refuses a source with `hide`, and a source at `opacity = 0` draws nothing and hides nothing; W1's full wrap cost a cold load 1,570 ms against 388.

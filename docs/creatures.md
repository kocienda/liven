# Creatures

This is the one document for the work of modeling living things in Liven: what the work is for, how it is run, what it has taught, and where it stands. A session that touches a skull, a face, a body or any part of a creature reads this first. Written 2026-12-15 with the user. It replaces `notes/liven-method.md` and `notes/skin-run.md`, which are kept as the record of how the work got here and are no longer the place to pick it up from.

## 1. The charter

The charter is the user's. It changes only on the user's word, and every card (section 2) is written to serve it.

**What we are making.** Models that render the skulls, heads and faces of generic humans and animals, and of specifically recognizable people (Jobs, King, Monroe and others), as high-quality, fully rigged puppets that can be animated and looked at from any view.

**One model for each thing.** There is one model for skulls, one for eyes, one for noses, one for mouths, and the same for skin, hair and aging. Each carries all the variation the known cases need, and is built to take cases not yet named. A person, a creature and a recognizable individual are each a setting of the same model, never a model of their own.

**How it is made, and what it is judged by.** The models are sculpted, a step at a time: complicated math and procedure, within what the engine can do, applied until the result is naturalistic (the user's words, 2026-12-15). Naturalistic means that a person shown the picture cold, with no caption, takes it for the real thing. That is the measure of every step, and nothing stands in for it: a step that improves a number, tidies a surface or completes a detail while the picture still does not look real has not moved the work. The large forms come first, at the proportions of real subjects; detail is laid only on a whole that already looks right. Where the engine or the model as it stands cannot give a naturalistic result, the engine or the model is changed.

**Where it goes.** The face is the start. The same models and the same way of working go on to whole bodies in motion, and then to birds, insects, reptiles and plants: the whole natural world, built from flexible, parameterized, rigged models.

**What the work is really for.** It lays down a process and an approach that makes all of that possible. With each part we get better at designing, building, skinning, rigging and customizing a component of a creature, and what each part teaches is written down (section 3) so the next part starts ahead of the last.

**The four questions.** Every part is held to them, and every card answers them:

1. Is this one model, and not a special case?
2. Is every form a named measure with a range, with the plain person at its default?
3. Does it hold from any view, and when it moves?
4. Does it carry to a creature, and to a named person, by measures alone?

## 2. How we work

Work whose result is judged by looking is a quest (`docs/quests.md`, the `/quest` skill). A quest is run in seven steps, and the user touches it at two of them.

### The loop

| Step | What happens | Who |
|---|---|---|
| 1. Study | Research and exemplary photographs. Produces the part's rule sheet, a reference board, a pair photograph for each view of the judge sheet, and the proportions and numbers measured off them. Draws nothing of ours. | Claude, in a visible session |
| 2. Card | One page: the goal, the reference board, the construction, the acceptance list, the default answers. | Claude drafts; **the user approves** |
| 3. Proof | The whole part is blocked in, coarse, and must pass the cold look: a fresh agent shown only the sheet says it reads as the real thing. | Claude and a fresh agent |
| 4. Rounds | One idea a round, unattended, whole before detail. Each round's sheet sets every view beside a photograph and is given the cold look. | Claude and a fresh agent each round |
| 5. Gate | The numbers are clean, and a blind critic finds nothing wrong. | Claude and a fresh agent |
| 6. Review | One sheet beside its reference. "Approved", or faults named. | **The user** |
| 7. Close | Cleanup, tests, documents, this file's run and playbook, the next card drafted. | Claude; the commit is the user's |

The mechanics of each step are in `docs/quests.md`. What follows is the agreement between the two of us.

### The user's two touches

- **At the card.** The user reads one page and looks at photographs of real subjects. Nothing of our model is shown for approval at this point, since at the start of a part it is always wrong. The user's answer is "go", or changes to the card.
- **At the review.** The user sees a sheet that has already passed the gate, beside the reference it is judged against, with one sentence. The answer is "approved", or a list of faults. Faults are added to the card's acceptance list and the rounds resume in the same session, with no discussion needed.

The user may look in at any time, and the readings are kept current so that there is always something true to look at. But nothing is asked of the user between the two touches.

### What is the user's, and what is Claude's

**The user decides:** the charter; each card; the final look; a rule of the project; a license question; every commit.

**Claude decides, and never asks:**

- the study's scope and its sources;
- the construction, within the playbook;
- reopening an earlier part that blocks the goal (`docs/quests.md`, "Earlier results stay open");
- engine changes in the working tree, isolated on a small member first;
- a conflict between two rules or two instructions: the more naturalistic and more flexible result is taken, and the choice is recorded in the readings;
- every question the card's defaults answer, and every question that can be answered by looking it up or measuring it;
- keeping this file, the card and the readings current.

A question that comes up mid-run and is not truly the user's takes its default and one line in the readings under "Parked". Parked lines are listed at the review. They never stop a run.

### When a run may come back to the user

Five ways, and no others:

1. **The gate has passed.** This is the review.
2. **The proof failed twice.** Two constructions have been tried on the block-in and neither passes the cold look. Claude returns with a diagnosis and a changed card. It does not return with a picture to approve.
3. **The means are exhausted.** Thirty rounds have moved no item of the acceptance list, the diagnoses have been run, and nothing left to try follows from them. Said plainly, with what was learned.
4. **The card itself is wrong.** The goal cannot be met as written, or meeting it would break the charter. This is a change to the card, which is the user's.
5. **The ground is in the way.** The engine lacks a capability the part needs and it is too large to mend in passing, or the model as earlier parts left it cannot take this part without recasting much of what has passed. Claude returns with the gap shown on a small member, what the change would make possible, what it would cost and reopen, and a drafted brief where it is engine work. This is the escape hatch, and Claude leans toward using it: the choice of a large investment in the engine or the model is the user's.

Stopping to report progress, to show a picture that fails, to ask whether to continue, or to list known issues is not one of them.

### What a hand-over is

- The first sentence says the gate passed.
- One judge sheet, by path, and the reference board beside it. Both already looked at by Claude and by the critic.
- The acceptance list, every item met. An item that is not met means the work is not handed over.
- The parked questions, each with the default that was taken.
- Nothing called a draft, a start, progress, a blemish or a known issue.

### Photographs

On the user's word of 2026-12-15:

1. Any photograph may be fetched to look at and to measure. Its license does not have to permit reuse, because it is not reused.
2. It lives only in the ignored `scratch/<quest>/photos/`, and is deleted when the part closes. None is ever checked in, shown in a product or drawn from directly.
3. Only numbers, in our own words, enter the tree. The source's address may be kept, so that a measure can be taken again. Nothing is traced from a single photograph; a measure is a ratio or a distance, and is better taken over several.
4. **A site whose terms bar this use is not used.** That holds always, whatever the photograph's own license.
5. Text, figures and data taken from papers and books stay under the project's MIT rule: facts only, in our own words and round numbers, each with its source, anything unconfirmed marked.
6. A recognizable person's likeness is a question about what we publish, and no photograph's license answers it. It is for a lawyer before anything commercial.

Nothing of the user's or the project's goes into a search: a request names anatomy and species only.

### Engine work and arcs

An arc suits work whose answer is known before it is built. That is engine and tool work, and it stays on the sketch, brief and arc path. A quest never runs on an arc.

- An engine gap a part meets is never worked round in the model. A small one is mended in the working tree during the quest, isolated on a small member first, with `./check-looks` run after. A large one is a brief Claude writes and the user runs as an arc.
- The same holds for the model: a skull, a frame or an earlier part that does not accommodate the part in hand is changed at its root, never built round. A small change is a reopening within the quest; a recasting is the user's to choose.
- The question is forced, not left to chance: `docs/quests.md`, "The ground check", says when it must be asked. A workaround is never taken as a default and never parked. (The nose's rounds stepped round two engine limits, a relief on packed rows and a cast for the skirt, and parked both: 2026-12-15.)
- When one kind of fault keeps recurring, or a round is slow for a reason a tool would remove, Claude writes a brief for the tool. `liven measure` was such a tool, and it paid for itself the day it landed.

### Where things live

| What | Where |
|---|---|
| This file | `docs/creatures.md`: the charter, the agreement, the playbook, the run |
| A part's rule sheet (the study) | `notes/skin/<part>.md`, to the template in `notes/skin/README.md` |
| A part's card | `notes/skin/<part>-card.md` |
| A part's readings | `notes/skin/<part>-readings.md` |
| Rounds, trials, pictures, photographs | the ignored `scratch/<quest>/`, never `/tmp` |
| The gate that holds every part already passed | `Scripts/check-skin.sh` (`just skin`) |
| The record before 2026-12-15 | `notes/liven-method.md` and `notes/skin-run.md`, frozen |

The prompt for any step is `/quest <part>`. The card and the readings carry everything else; a long prompt written by hand is where stale directions come from.

## 3. The playbook

What the work has taught, as rules. A card is written from these, and a part that learns something new adds it here at its close, with the part and the date. An entry is changed when later work shows it wrong, by the same rule that reopens any earlier result.

### Design

1. **Parts, never wholes.** A face is built as named parts, each with its own rules, measures, sheet and gate, as the bones and muscles were. The whole comes last, as the assembly of parts that have each passed. One rule never covers two parts. (Three whole heads by one rule, S1, A1 and W1, were each a bag over the skull: 2026-12-12.)
2. **From the inside out.** Bone, then cartilage and muscle, then skin. Skin laid over a form that is neither has nothing true under it. (The nose, 2026-12-14.)
3. **One architecture across species.** A person's part and a creature's are settings of one list of parts and measures. A form a creature has and a person lacks is a measure every head has, at 0 on a person, so that any mix of two castings is still a valid part. (The eye, B1; the nose's architecture, `notes/skin/nose-architecture.md`.)
4. **A person is the measures.** No number is written for a person. A recognizable individual is a set of values read off photographs, each ruled row within 5%.
5. **Continuous measures, never types.** A person is never set by a category. Each thing age does is its own measure. No mark of illness, age or race is pushed; accuracy is not a push.
6. **A result says what it assumes.** A part's readings end with what it assumes about work not yet done. The next part reads those lines first.

### Building

7. **Skin is a written surface, and the structure under it checks it.** The surface's shape is designed, as a formula of place, piece by piece, and blended into one surface. The bone, cartilage and muscle beneath are what `liven measure` reads its depth against. The skin is never computed as an envelope of what lies under it: a wrap, a cast, an offset or a padding copies every edge and gap beneath into the skin, fills every hollow a face is made of, and cannot make a form that has nothing under it, such as a wing's lobe. (Rejected on sight five times: S1, A1, W1, and the nose's two casts of 2026-12-14 and 2026-12-15. The eye and the brow, which passed, are written surfaces.)
8. **An envelope is allowed in one place:** a skirt, where a written surface runs out onto one smooth surface, such as bare bone. A cast moves a point only outward along the way its sheet faces, so the skirt's rows must face away from what they are cast onto; the back of a ring that closes round a part faces into the head and cannot be cast. (The nose, 2026-12-15.)
9. **A part that passes is a few plain pieces.** What the skull already has, made skin. Skin that does not move, written once at rest as rings in space. `soften` for patches of tone. No edge asked to meet another exactly: the two lap. A band of shade cured by the surface's shape, never by more smoothing. Rings stepped evenly where a sheet goes from one depth to another. (B1 and B2.)
10. **What moves is a part that turns or slides,** carried by the bone or muscle that moves it. A surface is never worked again in each frame.
11. **An opening is an open relief with a rim.** The lining inside it is a mesh of its own. A relief needs rows laid evenly under it: on a cap that packs its last rows into a few px, any relief folds. (The nose, 2026-12-15.)
12. **Mend at the root.** A later part is never bent to hide an earlier part's fault. The eye stood 8 mm too far forward; the socket was moved, and the brow was not raised to cover it. (B2 reopening B1, 2026-12-14.)
13. **Muscles sit on the frame as it now stands.** A muscle placed for an older outer form is reseated when the frame under it changes. Skin is not bent out over it.
14. **Nothing approved is redrawn from scratch.** Its files are carried forward and changed only where they are wrong.
15. **Defaults draw what they drew.** A new param's default changes nothing. A casting that a new default would move is pinned. `./check-looks` holds it.
16. **A generated setting is never typed.** It is written by its script, which is kept. (The nostril ring, `Scripts/nose-ring/setting.sh`.)

### Measuring and judging

17. **The table before the sheet.** A surface's faults are read as numbers by `liven measure` in seconds before anything is drawn. A table passes nothing; it earns the drawing.
18. **Read the surface, not the formula's name for it.** A size is passed when it is measured on the drawn surface. Two of the nose frame's passes were read off a named number and were wrong on the surface. (The quest `nose-ring`, 2026-12-15.)
19. **A real reference, with numbers.** A part is judged beside photographs of real subjects at the same views, and against distances ruled on them. The plain person's head is measured from Leonardo's Windsor profile. A modeled person is never judged by eye alone.
20. **The front view first.** It is the view the rejected rounds failed in, and the view a face is known by.
    - (20a) **The question is absolute.** "Shown cold, is this a naturalistic example of the real thing?" decides a round. "Better than the last round" decides nothing: twenty-three rounds of the nose's skin were kept on falling fold counts while the picture was a muzzle. (2026-12-15.)
    - (20b) **Whole before detail.** The large forms are blocked in at the photographs' proportions and pass the cold look before any lobe, opening or edge is worked. The nose's proof was run on a nostril from below while the whole was wrong.
    - (20c) **The model is never looked at alone.** The judge sheet sets every view beside a photograph of the real thing at the same view, crop and size, and a verdict is given on the whole sheet, never a crop or a chosen view.
    - (20d) **A round carries out a line of the card.** The nose's card said the wings are walls round the nostril's air; the rounds built a bump on the back's rings, and nothing asked which line they were carrying out.
21. **A part is drawn on what it sits on,** with the bone and muscle round it showing, so that it reads as a part and its anchors can be seen.
22. **The worker's own look is not the last look, and not the first verdict.** It is lenient toward its own work, and worst in the middle of it. A fresh agent that has seen nothing takes the cold look every round, and a critic who has seen none of the rounds looks before the user does.
23. **Every passed part stays under the gate.** `Scripts/check-skin.sh` holds each part to the numbers it passed on, so a part that moves an earlier one is seen at once.

### Research

24. **Facts are looked up, never recalled.** Each with its source; anything unconfirmed marked; nothing guessed without being called a best guess.
25. **Research is done where it can be seen,** in the session, never by background agents.
26. **A study names what it did not find.** A gap is closed by a measurement, a source read in full or a best guess recorded as one. It is never left as an open issue for the build to trip on.
27. **What is on record is used before anything is sought.** A study begins with the stock (`docs/quests.md`, "The study"): every note, folio and scratch folder of the part read whole, and a table of what each already gives. Nothing is fetched or measured but for a gap that table names. The nose taught it: with ten notes, twenty-six carried measures, six people's rows ruled off photographs and some seventy photographs of the four views on hand, a session was told two things were "missing" and went to search for photographs.
28. **A hand-over says what is owed from the stock, never from memory.** A prompt, a run row or a "where this stands" that calls a thing missing names the files that were read to find it so.

## 4. The run

One row a step. A cell holds a state and a line; the detail is in the part's card and readings. States: `study`, `card` (waits on the user), `proof`, `rounds`, `gate`, `review` (waits on the user), `done`, and `open` for a step not yet begun.

### The face's skin, part by part

| Step | What | State | Where |
|---|---|---|---|
| Eye: rules | R1 | done 2026-12-12 | `notes/skin/eye.md` |
| Eye: built | B1 | done 2026-12-13; reopened and passed again 2026-12-14 and 2026-12-15 | `notes/skin/eye-plain-readings.md` |
| Eye: the five creatures, to likeness | B1c | open | |
| Eye: Jobs, ruled against photographs | B1j | open | |
| Brow, forehead, temple: rules | R2 | done in effect: B2 was built on it; its four questions were overtaken | `notes/skin/brow.md` |
| Brow, forehead, temple: built | B2 | done 2026-12-14 for the plain person; reopened and passed again 2026-12-15. Still open: the measures low and high, the creatures, Jobs | `notes/skin/brow-readings.md` |
| Pupils on Leonardo's rule | | done 2026-12-15 | `notes/skin/pupils-readings.md` |
| Nose: rules | R3 | done 2026-12-14 | `notes/skin/nose.md` |
| Nose: frame of bone and cartilage | B3a | done 2026-12-14; reopened and passed again 2026-12-15 | `notes/skin/nose-frame-readings.md` |
| Nose: the lower cartilage as a nostril ring | B3b | done 2026-12-15 | `notes/skin/nose-ring-readings.md` |
| **Nose: the skin** | B3 | **card** 2026-12-15: the study finished, the second card waits on the user's go (the first's proof failed as a muzzle) | `notes/skin/nose-card.md`, `notes/skin/nose-skin-readings.md` |
| Nose: the creatures' frames, then their skin | | open; order in `notes/skin/nose-architecture.md`, section 5 | |
| Eye, brow and nose joined as one surface | J1 | open | |
| Cheek | R4, B4 | open | |
| Mouth | R5, B5 | open | |
| Chin | R6, B6 | open | |
| Jaw | R7, B7 | open | |
| Ear | R8, B8 | open | |
| Vault and neck | R9, B9 | open | |
| The whole head assembled, plain person and Jobs | W2 | open | |

Each part is a study and then a build. A study draws nothing, so the study of the next part or two may run in a second session while a build runs.

### After the parts

| Step | What | State |
|---|---|---|
| A2 | The six people, bald, against their photographs | open |
| A3 | The five creatures, whole | open |
| M1 to M3 | Motion: the mouth and jaw; the eyes and brows; the folds a pull makes | open |
| C1 to C3 | Skin tone and its zones; what age adds; marks and paint | open |
| H0 to H7 | Hair: its means, the scalp, gathered pieces, brows, lashes, facial hair, color and gray | open |
| P1 to P6 | Jobs, Lincoln, King, Monroe, Kahlo, Mona Lisa, each to likeness | open |
| Z1 | The old flat head retired; the face closed by the user | open |

What each of these was first meant to make is in the frozen `notes/skin-run.md`. It is a starting point for that step's study, and the step's card governs.

### Beyond the face

From the frozen `notes/liven-method.md`, in its order: what is worn (`#face-worn`); the six people on the new head (`#head-round-3`); the walk (`#walk`); the head on a body (`#body`); everyone (`#everyone`); poses and the turn (`#poses`); held things (`#held-things`); the Jobs demo (`#jobs-demo`); the individual into Neomod's cast (`#graduate`); the cast's things in depth (`#cast-in-depth`); the other scenes (`#scenes`).

Beyond those, by the charter and not yet scoped: whole bodies of the creatures in motion; birds; insects; reptiles; plants.

## 5. Decisions

Dated, one line each, newest last. A decision that changes a rule is also written where the rule lives.

- 2026-12-12. The skin is built part by part, each with a rule sheet before it is drawn. The whole head comes last.
- 2026-12-13. Work judged by looking is a quest, never an arc.
- 2026-12-14. Every earlier result stays open, and is reopened at its root when it blocks a later goal.
- 2026-12-14. The nose is built from the inside out: bone, cartilage, then skin. Its frame stays true to the looked-up sizes where that makes the nose wider than the old outer form.
- 2026-12-15. One general nose: a person's and each creature's are settings of one architecture.
- 2026-12-15. The nose's skin is written piece by piece and the frame checks it. No cast is used on the nose but at its skirt.
- 2026-12-15. The loop of section 2: a study, a card the user approves, a proof, unattended rounds, a gate with a blind critic, one review, a close. Nothing that fails is shown for approval.
- 2026-12-15. Any photograph may be fetched to measure and then deleted. A site's terms that bar it are honored.
- 2026-12-15. This file replaces `notes/liven-method.md` and `notes/skin-run.md`.
- 2026-12-18. The innards need not be real. Cartilage and muscle are plausible pieces in Liven's manner, judged only by whether the skin reaches its form at rest and moves rightly when they pull. The skull's are the standard.
- 2026-12-18. Skin is judged by one plain test from a part's block-in on: it reads as skin, and no one is plastic. Skin, flesh, fat, cartilage and bone are drawn in the engine's materials of those names.
- 2026-12-18. A named person is a caricature, by these rules, each amount a slider of its own: (1) the head is stretched across or up and down, never both, the way chosen for each person to accentuate the shape they already have; (2) the nose or the mouth is made bigger or smaller, as the person has it, never both, chosen the same way; (3) the eyes are made bigger, for nearly everyone; (4) the ears are made bigger or smaller, by the person. What is unusual in a person is read as ratios and angles ruled off photographs and set against the part's yardstick; reading a person's measures in millimeters from photographs is parked (`spikes/outside-in/README.md`, step 9g).

- 2026-12-18. The creatures' noses and heads are deferred while the person's are made, and nothing made for the person may cut them off: a part stays one model of which a person and each creature are settings, its params and named places are not tied to MakeHuman's mesh or to human-only measures, and MakeHuman's data is a judge of the person's setting only.

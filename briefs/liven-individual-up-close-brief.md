<!-- tug-brief: f8bbdd2f -->
# The hand in depth

**Purpose:** The individual's hand reads at a figure's size and fails up close: a fist is not a fist, and the hand cannot turn over or follow an arm that turns. A prototype of a hand built from joints in depth draws a fist that reads, and the user approved it. This brief carries that prototype into a hand that moves in time and replaces the rig's hand.

*Revised 2026-12-05. This brief was "The individual, up close", and held the hand, a light, a face's planes, two measures, a hat and two likenesses. It is now the hand's brief alone, item 1 of the one ordered list in `notes/liven-method.md`, "Next". The labels are kept so that the documents that cite them still read: a label whose subject moved out says where it went.*

---

## Purpose {#purpose}

The user's words:

- From the review of round 8 of the target frames spike (`spikes/target-frames/`): "This is much improved, and the hand at rest at the visual distance where we're seeing a full figure is really actually pretty okay. But if we zoom in on hands and look at, say, a fist, it doesn't look at all like a fist yet. And so we still need to refine what we're doing for hands. And I think if we do, then all states will wind up looking better."
- Of the proposal made from the prototype, in the review of round 9: "I want all this."
- On 2026-12-05, of the prototype's pictures: "looks great! We need to pick this up and run with it." And: "we half dropped the ball on the excellent prototype... Let's not do that again. We need to phase this in."
- The rule over all of it, from round 6: "everything must be rigged. This is not about making specific changes for specific individuals. We need a way to systematize this work."
- The standing rule, from the review of the depth mannequin's round 3: approved work is carried forward as its own files, shapes and code, and never redrawn "in its measures".

---

## Evidence {#evidence}

**[F01] Today's hand is a flat skeleton.** Every bone turns in the picture's plane, and a curl seen from the back is a finger drawn shorter and blunter (`spikes/target-frames/props/individual.toml`, the header's THE HANDS, line 50: "seen from the back it is a finger that shows shorter and blunter"). Its view is one of its eight settings, from 1, its back flat to us, to 0.16, its thumb's edge (line 383); it has no palm side. A fist is fingers folded in depth; nothing flat says so. At a figure's size the hand at rest is good, and the user said so. **(verified: the header and the block from line 374 were read on 2026-12-05)**

**[F02] A hand built in three dimensions draws a fist that reads.** The prototype is `spikes/target-frames/hand-prototype/`, moved out of the ignored `reference/` on 2026-12-05 so git keeps it. Its model, in `body.bingo`: joints as points in the hand's own space (x across the palm, y along the fingers, z out of its back, the hand 25 long); each finger a knuckle on an arc that cups as the hand closes and three bones that bend toward the palm in one plane, the last following the middle one at two thirds; a thumb whose root goes out, across and rolls; one view, a turn about the forearm's axis (0 its back, 90 its thumb's edge, 180 its palm) and a tip; a tone for each bone from how it faces. A word is thirteen numbers in `presets.txt`, its own view among them. From its back the fist shows a scalloped crest of knuckles over the deeper faces of the first bones; from the front, the thumb across four curled fingers with its nail. Open to fist holds through six steps, a staff sits between fingers and palm, a hand turns through five views, and the wrist bends two ways. **(verified: `body.bingo`, `presets.txt` and `gen.sh` were read whole and all seven pictures in `final/` looked at full size on 2026-12-05)**

**[F03] The prototype is rough, and at rest it is busier than today's.** Fingers are capsules with no taper and no webs between them; the fist from the thumb's side is a lobe (`A-fist-three-views.png`, middle); `grip` from the thumb's edge and the views past the edge are muddled (`D-grip-point-thumb.png`, `E-five-views.png` at 135); lines are heavy, and break into dashes in the edge view (`B-open-to-fist.png`, lower row). `C-relaxed-vs-today.png` sets the two side by side: today's relaxed hand is the cleaner shape. **(verified by looking, 2026-12-05)**

**[F04] The prototype stood on tricks, and what they stood in for has landed.** It faked depth order with twelve slots that each pick a bone by a number and with the thumb and the palm each written twice, one copy off; it turned a shape off with a division by zero (`fn zz` in `body.bingo`); it passed every value down chains of functions because a `let` was worked out at every read; and `gen.sh` writes each chain three times, for a path, a tone and a nail. The four tools of `briefs/liven-rig-engine-tools-brief.md` landed in `fbd7ea78`: a word `if` that works out one branch, a block parsed once, a `let` kept for a use, `hide` by formula, and `z`. Draw order in time (`40173529`), a `let` kept once a frame (`3c1315c7`), outlines by formula with lists (`d473f552`) and params in time (`c1b9e391`) landed after them. The engine tools are no longer a prerequisite of anything here. **(verified: the five commits by `git log`; the tricks by reading `body.bingo` and `gen.sh`)**

**[F05] Moved out.** The hats that read as bands: item 5 of the list, the revision of `briefs/liven-face-swoop-brief.md`.

**[F06] Moved out.** What the two portraits show: items 5 and 8 of the list.

**[F07] Moved out.** Lincoln and Napoleon, and the two measures the rig lacks: the lid's weight to item 5, the nose's profile to item 7, the head in depth.

**[F08] Moved out.** Round 5's "no shade on the skin": governed by `briefs/liven-lighting-plan-brief.md`, [B07] and [O03].

**[F09] A shape of the individual can already be shed by the size a figure is drawn at.** This finding said the rig had no way to do it within one form. That was wrong. A shape of any form may carry `shed_below`, the height a sprite is under when the shape is left out (`docs/liven.md`, line 1955), and the individual states `height = 240` and `lines = "scale"` (its lines 370 and 371), so its sprites' heights are known. The height that sheds is worked out when the movie is read, from the sprite's `size` or scale and the written scale of every group above it; a scale an act reaches counts as 1, so a camera that zooms in time does not shed. A kept shape whose `clip` or `of` names a shed one is refused. **(verified by reading both files, 2026-12-05)**

**[F10] The prototype loads unchanged on today's engine, and the engine alone has made it cheaper by the clock and not by the work.** A scratch copy under `/tmp`, release build: all six sheets check, and `fa.liven` draws the picture in `final/A-fist-three-views.png`. A hundred distinct hands check in 0.32 s of wall time, against 2.53 s at round 9, and in 2.55 s of processor time, which is the same 25 ms a hand: the load now runs across the cores, and the prototype, written to do without kept `let`s, gains nothing from them until its block is rewritten to use them. A hundred hands alike check in 0.20 s. **(measured 2026-12-05)**

**[F11] As it is written, the prototype's flesh cannot move in time.** Every outline is a `d` string joined together by a formula, and a `d` is read once, when the movie is read; `d` is not among the keys a `frame` formula sets (`docs/liven.md`, "In each frame: frame"). A `[[go]]` whose `params` move the prototype's `turn`, `blend` or `curl` is refused, each with a clear message: "`$turn` is a param this use moves in time, and it is read here once... read it in a `frame` formula, or in a `let` only `frame` formulas read". **(verified: three scratch movies, 2026-12-05)**

**[F12] The same geometry moves in time when a bone's flesh is a `limb` and a patch is a path `through` points.** The prototype's capsule is a round about each end joined by two straight sides, which is what a `limb` is, and a limb's `from`, `to`, `width` and `swell`, and any shape's `color`, `opacity` and `z`, are `frame` keys. A scratch member built four fingers of three limbs each from the prototype's own formulas (its knuckle places, bone lengths and radii, its view and its bends), each finger worked out once a frame as a `let` that holds a list, with a nail as a path `through` four points, clipped to an `op` union of the twelve limbs. Two gos eased `curl`, then `turn` and `tip`: the fingers closed, then the hand turned from its back to its palm with the bones changing order and tone, in 2.3 ms a picture under Core Graphics. The check was of the mechanism and drew nothing worth keeping. **(verified: the scratch movie's strip was looked at and its frames timed, 2026-12-05)**

**[F13] What moves in time and what does not.** A number or a point param moves; a word never does (`docs/liven.md`, "A param that moves"). So a hand's `_blend`, `_curl`, `_spread` and `_thumb`, and a turn and a tip, can be eased by a go or set by a pose, and a hand's word and its `_to` are fixed for a use: a hand closes in time by its blend toward a `_to` written on the sprite. `hide` by formula is worked out when the movie is read, so a nail that shows only from the back is a `frame.opacity`. A path built by `op` takes one written color and no `frame.color`. A slot's `at` takes no formula, and a slot takes no `z`. **(read in `docs/liven.md` and in the inventory of `notes/liven-method.md`, "What the engine was found to do"; the refusal of a moved `right_curl` was tested there)**

**[F14] The hand the new one replaces.** In `spikes/target-frames/props/individual.toml`: fourteen bones a hand, each a part (`r-i1` to `r-t2`, `l-i1` to `l-t2`) under `hand-right` or `hand-left`; the flesh as hidden paths `palm-flesh-*`, `f0-*` to `f3-*` and `thumb-flesh-*`, the skin as their `op` union (`mitt-*`, `skin-*`), and `over-*`, the fingers drawn a second time over what the hand holds. The params are the words `right` and `left`, and `right_to`, `right_blend`, `right_curl`, `right_spread`, `right_thumb` and the `left_` five (lines 991 to 1003), with `bones`. The header says of the five numbers: "a pose cannot set them, and they do not change in time" (line 80). The slots `held-right` and `held-left` stand at a place typed for the build as written, `[24.5, 81.6]` (line 1931). The left hand is the right's drawing inside the mirror `side-left`. A pose that raises a hand turns it over by a flip, `hand-right = { scale = [-1, 1] }` (lines 82, 1973, 1989, 1997). It is 47 shapes a hand by the count made at round 9, against the prototype's 56. **(verified by reading, 2026-12-05; the 56 was counted again and the 47 was not)**

**[F15] A part is posed whole by formula, and the skeleton in depth gives what a hand's part needs.** A part takes `frame` formulas for `at`, `tilt`, `scale`, `opacity` and `z`; on a byte copy of the flat individual its real `hand-right` part, 32 shapes with its children, moved, turned and scaled whole by moving params, fingers intact. The depth skeleton gives each wrist, the forearm's direction on screen, the scale by nearness and which way the back of the hand faces (`AL`, `AR`, `HNL`, `HNR` in `spikes/depth-mannequin/props/individual.toml`). What a mounted flat hand cannot do is change its view, which is fixed for a use. **(tested on throwaway files on 2026-12-05 and recorded in `notes/liven-method.md`, "Where the pieces do not join"; not run again for this brief)**

**[F16] The sheet checks in 3 s.** `liven check spikes/target-frames/individual.liven`, 310 uses and twelve stills, release build: 3.04 s of wall time and 16 s of processor time today. It was 12.1 s at round 9, with no change to the file since. **(measured 2026-12-05; the inventory's reading the same day was 2.9 s)**

---

## Decisions {#decisions}

**[B01] The hand is rebuilt from joints in depth and replaces the rig's hand.** [F02] shows the model is right and [F01] that nothing short of it draws a fist. The four engine tools it was to stand on have landed ([F04]). The alternative, keeping the flat hand and drawing a fist for it, breaks "nothing special to a word" and still could not turn or hold.

**[B02] Every hand word and every hand param stays.** The words `relaxed`, `cupped`, `open`, `point`, `grip`, `fist` and `thumb`; `right_to` and `right_blend`; `right_curl`, `right_spread` and `right_thumb`; the `left_` set; the slots `held-right` and `held-left`; `bones = 1`, which draws the new joints. A word gains a view of its own, as the prototype's presets have. Two params are new for each hand, a turn and a tip, and each is added to its word's view as `_curl` is added to its word's curl, 0 by default, so a go can ease a hand from its word's view to any other. This changes one thing from the first writing of this decision, where a turn and a tip replaced the word's view: a value that replaces has no place to ease from. Every movie and template that names a hand today draws without being edited.

**[B03] The hand's flesh is shaped, not capsules.** Fingers that taper with pads and a round tip; webs between the fingers; a thumb with its ball and a broad last joint; a palm with its two pads and its heel; knuckles as bumps in the outline that grow with the bend; a nail on each finger when the back shows; and the fist from the thumb's side, which the prototype did not draw. This is what [F03] lacks, and it is the user's point from round 7: flesh between the bones and the skin. A limb's `width`, `swell` and `belly` are the taper and the pad, and a path `through` points is a web or a pad ([F12]).

**[B04] Moved out.** A figure's light: `briefs/liven-lighting-plan-brief.md`, [B04], [B06] and [B08], and the scene light that landed in `ac2c7ff7`.

**[B05] Moved out.** The light's amount on skin: the lighting plan's [O03], and `briefs/liven-face-swoop-brief.md`.

**[B06] Struck.** A face's planes for the light to read were drawn in the lighting spike and refused; the swoop brief's [B07] replaces this.

**[B07] Moved out.** The lid's weight goes to item 5 of the list, the swoop brief's revision; the nose's profile to item 7, the head in depth, where a profile is first seen.

**[B08] Moved out.** Lincoln and Napoleon against their portraits: item 5, bare-headed and front on, and item 8, at every heading.

**[B09] Moved out.** A hat that clips the hair it covers: item 5.

**[B10] Fine detail sheds by the size a figure is drawn at, by `shed_below`.** Finger lines, nails, knuckle marks and the palm's creases carry `shed_below`, so a standing figure's hand is as clean as today's, which the user accepted. The mechanism is the engine's and needs nothing new ([F09]); the height below which each kind of mark goes is settled on a sheet that draws one hand at several figure sizes. A hand's fill is never shed, and no kept shape may clip to a shed one, so the outline the lines clip to is kept at every size. Shedding is decided when the movie is read; a figure that grows under a camera in time is the camera's brief's to answer (item 9), and until then such a figure keeps the detail of the size it is written at.

**[B11] The load cost stays at or under today's, and a moving hand's cost is measured.** The sheet checks in 3.0 s with 310 uses ([F16]); the new hand must not raise it. It is measured each round and reported with two more numbers: a hundred distinct hands, against the prototype's 0.32 s of wall and 2.55 s of processor time ([F10]), and the time to read and draw a picture while one hand closes and turns. If a round finds the hand cannot hold the sheet's time, that is said with the numbers before the rig's hand is replaced.

**[B12] What is approved does not change.** The structure of a face and its pages, the expression rig, the sit and its weight, the feet, the trousers and their cuts, the hand's size, the randomizer, caricature as an amount, the eight types, and Jobs's `with`. When the new hand goes into the rig, the twelve stills are drawn before and after, and every difference lies inside a hand: each is looked at and named.

**[B13] The work is a spike of its own, `hand-in-depth`, and then one round of the target frames spike.** This replaces "rounds of the target frames spike": the hand is a question of its own (does a hand built in depth read up close, in every word and view, and move in time), and that spike's sheet of 310 figures is the wrong place to iterate on it. The rounds are drawn as rounds have been: a direction written into the spike's notes first, the stills looked at before anything is reported, findings and what was faked written into the notes, and a stop for review. Outside pictures stay in an ignored `reference/`; Liven stays MIT.

**[B14] The spike starts from the prototype's own files.** Round 1's member begins as a copy of `spikes/target-frames/hand-prototype/props/hand3.toml`, and its movies as copies of `fa.liven` to `ff.liven`. Carried as they stand: the hand's space and its measures (`kx`, `ky`, `kz`, `fl`, `fr`, `rk`, `bl`), the thirteen numbers of each of the seven words, the fingers' and the thumb's chains of joints, the coupling of the last bone, the cupping palm, the view, the tone of a bone from its facing, the nail's and the web's and the knuckle's geometry, the staff, the wrist's two bends, and the six sheets with their cells and labels. Nothing of the model is worked out again from a description of it. The test is the prototype's own pictures: round 1 draws the six sheets beside the seven in `final/`, and each reads as well or better.

**[B15] The flesh is written as limbs and as paths through points, because that is the only way it moves.** [F11] and [F12]. A bone's capsule becomes a `limb` whose ends, widths, tone and `z` are `frame` formulas; a nail, a web, a knuckle's arc and a crease become paths `through` points. Each finger and the thumb are worked out once a frame, as a `let` that holds a list. This is a change to how the prototype's outlines are written, and it is made on the carried file: the functions that join a `d` string (`cap1`, `capl`, `caps`, `nl1`, `wb2`, `mc2`, the `sil` chain) give way to the points they already work out. With it the tricks of [F04] go, with nothing built to replace them: a bone that is its own shape with its own `z` needs no slot that picks a bone, no second copy of the thumb or the palm, and no `zz`; a shape that is off is `hide` or a `frame.opacity`; a word is chosen once by a word `if`. A thumb partly in front of the fingers and partly behind, which the prototype could not order as one piece, is ordered bone by bone. The user confirmed on 2026-12-05 that this rewriting sits inside the standing rule: the model is carried, and the prototype's own pictures are the test.

**[B16] The member's file is its source.** `gen.sh` wrote the prototype's member from `presets.txt` and `body.bingo` to work round what the engine lacked: a table of words as chains of `if`s, and every chain three times. A list a formula takes apart by place and a `let` kept for a frame end both needs. The spike's member is edited as a cast member's file is, a word's thirteen numbers are a list in its block, and the generator stays behind in `hand-prototype/` with the rest of the record. A spike's folder holds movies, cast members and styles and nothing else (`spikes/README.md`).

**[B17] A hand's turn, tip, curl, spread, thumb and blend are read under `frame`.** Each is read by `let`s that only `frame` formulas read, so a go eases any of them and a pose sets any of them ([F13]): a hand closes in a shot, turns over as it is raised, and follows a wrist. The header's "a pose cannot set them, and they do not change in time" ([F14]) is ended by this. A hand whose params no go and no pose moves is at rest throughout and is worked out once, as any resting thing is, which is what [B11] leans on for the sheet. A hand's word and its `_to` stay fixed for a use, since a word never moves.

**[B18] A hand's deeper tones are form, read from the light.** The prototype tones each bone by how it faces, and that is what makes its fist read from the back: the first bones' faces are a step deeper than the knuckles. It is carried as approved. Its own `light` param and its `deep` color give way to the scene's light (`light_from`) and the engine's `shade` of the person's skin, so a hand is lit as its figure is and its deeper tone is the skin's own, never gray. Each bone is one flat tone with a hard edge. The swoop brief's "nothing else is drawn on a face" is about a face. The user confirmed this reading on 2026-12-05.

**[B19] The hand is built to be mounted on a wrist in depth, and exposes four things for it.** Item 6 of the list puts the flat individual on the depth skeleton, with these hands following the arms ([F15]). So, from round 10 on:

- *It lives wholly inside its part.* Every shape of a hand is in `hand-right` or `hand-left`, or in a part under one, with the wrist at the part's origin and the forearm's line as its axis, so the part posed whole carries the hand.
- *Its view is one value a hand.* Everything a hand draws reads its turn and its tip through one `let`, which in the flat rig is the word's view plus the use's params, and which item 6 can give from the skeleton's wrist where `depth` is 1 without touching a shape.
- *Its handedness is in its own formulas.* The left hand is today the right's drawing inside a mirror ([F14]), and a mirror is not a hand in depth. A hand takes a sign, and is the right or the left by it.
- *Its order is its own.* Its bones sort among themselves by `z` inside the part, and the part takes one `z` among the body's parts, so a hand goes behind a thigh or in front of a chest whole.

---

## Open Questions {#open-questions}

- **Whether one outline for the lines survives the move to limbs.** The prototype's lines show only where a nearer piece lies over a farther one, by clipping every stroke to one hidden outline of all the flesh. With limbs that outline is an `op` union, which follows its limbs in each frame, and the scratch check clipped to one ([F12]). It did not draw the lines themselves: a limb's stroke goes all round it, and a parting line is two sides only. Round 1 finds the way to write it and says what it cost.
- **How a held thing gets between the palm and the fingers.** Today a slot stands after the skin and the fingers are drawn a second time over it ([F14]). With every bone ordered by `z`, what a movie puts in the slot has to sort between the palm and the curled fingers, and a slot takes no `z` and its `at` no formula ([F13]). If a slot's things take the middle of the hand's order when the palm's side is given a lower `z` and the fingers' a higher one, nothing is needed; if not, it is a small engine tool, named when found. The first round that draws `grip` settles it.
- **The heights at which detail goes ([B10]).** Numbers for the sheet to give, not for this brief.
- **Whether the poses that flip a hand keep the flip.** Three poses turn a hand over with a scale of `[-1, 1]` ([F14]). A hand that has a palm can be turned over truly, by a pose's params. Doing so changes approved stills inside the hands, which [B12] allows. The user agreed on 2026-12-05 that this is judged on round 10's sheet, which draws those poses both ways.
- **How the cost of a moving hand compares with a resting one's.** [F12] timed twelve limbs and four nails, not a hand of some sixty shapes with its lines.

Answered since this brief was first written, and no longer open: where the light comes from (a scene states it; `ac2c7ff7`), whether a turned head carries a face's planes (there are none), and hands in time ([B17]).

---

## Non-goals {#non-goals}

- **The light on a face, a hat that clips, a lid's weight, a nose's profile, and the likenesses.** Each moved out above, with where it went.
- **A hand's word that changes in time.** A word never moves ([F13]). A hand goes from one word to another by its blend toward a `_to` written on the sprite, which covers a hand that opens or closes in a shot. A hand that visits three words in one shot wants more, and nothing asks for it yet.
- **The wrist's bend toward the palm, in the rig.** The prototype bends its wrist two ways and draws a forearm and a sleeve for its sheets, and the spike keeps them. The flat individual's forearm has no depth to bend in; the bend to a side is the hand part's tilt, as today. The bend toward the palm comes with the arm in depth, item 6.
- **Mounting the hand on the depth skeleton.** Item 6. This brief builds what it needs ([B19]) and no more.
- **A fist drawn by hand for the flat hand.** Rejected in [B01].
- **A fresh hand "in the prototype's measures".** The standing rule, and [B14].
- **Realism.** Flat tones and a sparing line. The user's photographs of hands in the target frames spike's `reference/hands/` are for structure, never for rendering.
- **The scenes.** `demo.liven`, `pythia.liven` and `delphi.liven` wait for item 12.
- **Engine code.** A spike writes none. If a round finds the engine short, the need is written into its Faked list and said at the review.

Struck from this list: "Body angles. The figure faces front, side and back." The amendment to decision 3 of `notes/liven-method.md` overtook it: a body on a skeleton in depth stands at any angle.

---

## Exit {#exit}

**A design spike, `spikes/hand-in-depth/`,** then one round of `spikes/target-frames/`. They are items 2, 3 and 4 of the list. Its question: does a hand built from joints in depth read as a hand up close, in every word and from every side, and close and turn in time, at a cost the individual can carry?

Each round ends in a review. What each shows, and its size:

| Round | What it does | What it shows the user | Size |
|---|---|---|---|
| `hand-in-depth` 1: the prototype, moving | The prototype's member and six sheets copied in ([B14]); its flesh written as limbs and paths through points and its tricks gone ([B15], [B16]); its params read under `frame` ([B17]); its tones from the light ([B18]) | The six sheets, each beside the prototype's picture of it, to be judged as good or better and not yet improved. Two strips of a hand in time: open to fist, and a fist turned from its back to its palm. The three costs of [B11]. How the lines are written and whether a held thing sorts, from the first two open questions | About a session. The risk is the lines |
| `hand-in-depth` 2 and on: the flesh | [B03], on the moving hand: taper and pads, webs, the thumb's ball, the palm's pads and heel, knuckles, nails, lighter and unbroken lines, the fist from the thumb's side, `grip` and `point` and the views past the edge cleaned up | The same six sheets; a large fist from five sides; the hand at rest at a figure's size beside today's, with a row of figure sizes for the shedding heights ([B10]); a staff held; the two strips again. Rounds continue until the user approves a fist up close and the hand at rest at a figure's size | One to three rounds. The flat hand took rounds 6, 7 and 8 |
| `target-frames` 10: into the rig | The approved hand replaces the rig's in `props/individual.toml`: every word, param and slot of [B02], both hands, `bones = 1`, the four things of [B19], the old hand's shapes and its block taken out. `hand-in-depth` closes, its findings pointing here | The twelve stills before and after with every difference inside a hand ([B12]); `hands_faces` and `body` large; the poses that raise or flip a hand; the sheet's time against 3.0 s | A session, perhaps two. Two hands, a mirror to take out and ten poses to look at |

After round 10 the list goes on to its item 5, the swoop brief's revision, and this brief is done.

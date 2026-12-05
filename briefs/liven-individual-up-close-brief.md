<!-- tug-brief: f8bbdd2f -->
# The individual, up close

**Purpose:** The individual reads well as a whole figure and fails when looked at closely: a fist is not a fist, a hat reads as a headband, and Napoleon and Lincoln do not look enough like their portraits. All three are one gap, a structure with nothing reading its surfaces, to be closed with a hand built in depth and a light for each figure.

---

## Purpose {#purpose}

The user's words, from the reviews of rounds 8 and 9 of the target frames spike (`spikes/target-frames/`):

- The hand: "This is much improved, and the hand at rest at the visual distance where we're seeing a full figure is really actually pretty okay. But if we zoom in on hands and look at, say, a fist, it doesn't look at all like a fist yet. And so we still need to refine what we're doing for hands. And I think if we do, then all states will wind up looking better." And of the proposal that followed: "I want all this."
- The hat: "My wife also commented that Lincoln looks like he's wearing a headband. Heh. We need better lighting effects".
- The likenesses: "Napoleon doesn't really look enough like he does in real images", and "we could probably capture Abe Lincoln's facial structure better too", each with a portrait.
- On shade, which an earlier round ruled out: "We just need to be subtle about the effects, eh? This is art, not science."
- The rule over all of it, from round 6: "everything must be rigged. This is not about making specific changes for specific individuals. We need a way to systematize this work."

---

## Evidence {#evidence}

**[F01] Today's hand is a flat skeleton.** Every bone turns in the picture's plane, and a curl seen from the back is a finger drawn shorter and blunter (the member's header, THE HANDS: "seen from the back it is a finger that shows shorter and blunter"). A fist is fingers folded in depth; nothing flat says so, and the fist is a soft mitt. At a figure's size the hand at rest is good, and the user said so. **(verified: the header was read and the stills looked at, `hands_faces` and `body`)**

**[F02] A hand built in three dimensions draws a fist that reads.** The prototype (`spikes/target-frames/reference/hand-prototype/`, pictures in `final/`): joints as points in the hand's own space, each finger a knuckle on an arc that cups as the hand closes and three bones that bend toward the palm, the last following the middle one at two thirds; a thumb whose root goes out, across and rolls; one view, a turn from back to thumb's edge to palm and a tip; a word as thirteen numbers with a view of its own. From its back the fist shows a scalloped crest of knuckles over the shaded faces of the first bones; from the front, the thumb across four curled fingers with its nail. Open to fist holds through six steps, a staff sits between fingers and palm, and one pose turns through five views. **(verified: `A-fist-three-views.png`, `B-open-to-fist.png` and `C-seven-words.png` were looked at in this session)**

**[F03] The prototype is rough, and at rest it is worse than today's.** Fingers are capsules with no webs; the fist from the thumb's side is a lobe; `grip`, `point` and the views past the edge are muddled; lines are heavy, and break into dashes in the edge view; a thumb partly in front and partly behind cannot be ordered as one piece. The hand at rest is busier than today's, which is the cleaner shape at a figure's size. **(verified by looking; the agent's own list agrees)**

**[F04] It costs 25 ms a hand and stands on tricks.** 56 shapes against today's 47; about 11 s more on the sheet's 12.1 s check. Depth order, a shape that is off, and a word chosen by number are each faked. The four tools of `briefs/liven-rig-engine-tools-brief.md` are what remove the cost and the tricks. **(measured by the prototype's agent)**

**[F05] The hats are worn and still read as bands.** Since round 9 every hat sits on a fit line worked out from the skull (`hat_fit`) and is as wide as the head at the temples. The stovepipe's band and brim lie flat on Lincoln's forehead with no shade under them, in one tone with nothing behind: a headband. A hat covers hair and does not clip it, and was looked at only over the two hairdos these men wear. **(verified on `lincoln` and `napoleon`)**

**[F06] What the two portraits show that the rig does not draw is where shade falls.** Kept in the spike's ignored `reference/`, both in the public domain. `napoleon/portrait-bare-head.png` (David, 1812): a broad full face on a short neck, eyes deep in shaded sockets under a heavy lid, a strong straight nose with a shaded side, a small firm mouth, a full round chin, thin dark hair with short locks on a wide forehead. `lincoln/photograph-1863.png` (Gardner, November 1863): sockets in deep shade under a heavy ridge, high cheekbones over sunken cheeks, deep folds from nose to mouth, a long nose with broad wings, a wide straight mouth with a heavy lower lip, a beard on the chin and under the jaw with the cheeks bare, large ears standing out. In both, the face's form is carried by shade in the sockets, down the nose's side, under the cheekbone, under the lower lip and under the jaw. **(my reading of the two pictures)**

**[F07] Lincoln holds and Napoleon half holds, as `with`s of the general individual.** Lincoln reads at once, bare head included. Napoleon's bare head is a mature stern man of his type, not unmistakable. The round found two measures the rig lacks: a nose's profile, since front on an aquiline nose cannot be told from a long one, and a lid's weight as a measure of the person, since a heavy lid is today an expression's state and has to be carried into each mood by hand. **(verified on the stills; the two missing measures are the agent's finding, which I agree with)**

**[F08] "No shade on the skin" is a rule of round 5.** It was one of the rules that turned faces from "homely and ugly" to attractive, when shade was patches painted on a face by hand. A lean face's hollow has been a thin wash of the deeper tone since round 8, the one shade the rig draws. **(verified in the spike's notes, round 5 and round 8)**

**[F09] The rig has no way to shed detail by a figure's size within one form.** A cast member's forms and `shed_below` choose shapes by the height a use is drawn at (`docs/liven.md`, and `flamingo.toml` in `Examples/props/`). The individual states no forms. At a full figure's size the prototype's finger lines and nails are noise. **(the engine's side is verified; that the individual uses none of it was read in its file's head)**

---

## Decisions {#decisions}

**[B01] The hand is rebuilt from joints in depth, on the four engine tools, and replaces the rig's hand.** [F02] shows the model is right and [F01] that nothing short of it draws a fist. The alternative, keeping the flat hand and drawing a fist for it, breaks "nothing special to a word" and still could not turn or hold.

**[B02] Every hand word and every hand param stays.** `relaxed`, `cupped`, `open`, `point`, `grip`, `fist` and `thumb`; `right_to` and `right_blend`; `_curl`, `_spread` and `_thumb`; the `left_` set; the `held` slot; `bones = 1`. A word gains a view of its own, and a turn and a tip are new params that override it. Every movie and template that names a hand today draws without being edited.

**[B03] The hand's flesh is shaped, not capsules.** Fingers that taper with pads and a round tip; webs between the fingers; a thumb with its ball and a broad last joint; a palm with its two pads and its heel; knuckles as bumps in the outline that grow with the bend; a nail on each finger when the back shows. This is what [F03] lacks, and it is the user's point from round 7: flesh between the bones and the skin.

*Light is now governed by `briefs/liven-lighting-plan-brief.md` (2026-12-05). [B04] and [B05] below are replaced by its [B04], [B06], [B07] and [B08]; [B06] stands and reads that plan's light. This brief is to be revised once round 2 of `spikes/depth-mannequin/` has been judged, since the hand and the body will build on that skeleton in depth.*

**[B04] A figure has a light: one direction and one amount.** A surface turned from it takes the deeper tone, and a thing that stands over the skin casts a soft shade on it: a brim on a forehead, hair on a brow, a nose on a lip, a lower lip on a chin, a chin on a neck, a sleeve on a wrist. The hand and the face read the same light. This is what [F05] and [F06] ask for, and it is one thing, not a shade drawn for each case.

**[B05] The light is subtle, and its amount is low by default.** The user: "We just need to be subtle about the effects, eh? This is art, not science." The rule of [F08] becomes: no shade that is not the light's. The people on the sheet's approved pages must stay as attractive as they are, which is the test of the default; a person may ask for more, as an older lean face does.

**[B06] A face gets planes for the light to read, worked out from the skull's landmarks.** The eye sockets, the nose's side, the hollow under the cheekbone, the underside of the lower lip and the underside of the jaw. They come from measures the rig has (`ridge`, `eye_deep`, `cheek`, `cheek_y`, `full`, `nose_l`, `bridge`, `jaw_w`), so a deep-set eye shades more and a lean cheek hollows more with no new number.

**[B07] Two measures are added: a nose's profile and a lid's weight.** Both from [F07], both general, both with a default that changes nobody. The lid's weight is the person's, and every mood's lid starts from it.

**[B08] Lincoln and Napoleon are drawn again against the two portraits, as `with`s only, and judged bare-headed.** Anything either needs that the rig lacks is added to the rig as a measure or a word with a default, as round 9 added the hat, the coat and the beard. Jobs's `with` is approved and does not change, except by what the light does to everyone.

**[B09] A hat clips the hair it covers,** and is checked over every hairdo and on a head pushed by a caricature, since [F05] found it only covers.

**[B10] Fine detail sheds by the size a figure is drawn at.** Finger lines, nails, knuckle marks and the finer shade drop out below a drawn height, so a standing figure's hand is as clean as today's, which the user accepted. Whether that is the engine's forms and `shed_below` or an amount worked out from the drawn size is open, below.

**[B11] The load cost stays at or under today's.** The sheet checks in 12.1 s with 310 uses; the new hand and the light together must not raise it, which is what the engine brief's tools are for. It is measured each round and reported.

**[B12] What is approved does not change.** The structure of a face and its pages, the expression rig, the sit and its weight, the feet, the trousers and their cuts, the hand's size, the randomizer, caricature as an amount and the eight types. The stills of those pages change only by what the light adds, and each such change is looked at and named.

**[B13] The work is rounds of the target frames spike,** drawn as the rounds have been: a direction written into `spikes/target-frames/notes.md` first, a background agent for each piece briefed with the user's words and with what is approved, the stills looked at before anything is reported, findings and what was faked written into the notes, and a stop for review. Outside pictures stay in the ignored `reference/` and are described in the notes; Liven stays MIT.

---

## Open Questions {#open-questions}

- **How detail sheds ([B10]).** The engine's forms choose whole sets of shapes by drawn height; the individual has none and is 4,500 lines. An amount the rig works out from its drawn size would shed gradually. Which it is depends on whether a member can read the height it is drawn at, which the first round should find out before it builds on either.
- **Where the light comes from.** One fixed direction for every figure in the look, upper left as an enamel's shine would have it, or a param of the use so a scene can light its people from its own window or lamp. The scenes will want the second; the sheet only needs the first. The spike's own Faked list already asks for a light with a place.
- **Whether the turned head carries the planes.** The individual's head turns three quarters. Planes worked out for a head seen front on have to follow it, and how far that goes in a first round is not settled.
- **Hands in time.** A hand that closes in a shot needs a pose or a `[[go]]` that sets a param, which neither brief builds. Until then a hand changes by switching poses.

---

## Non-goals {#non-goals}

- **The scenes.** `demo.liven`, `pythia.liven` and `delphi.liven` wait, as agreed, for the individual to be approved and for a brief of their own.
- **A pose that sets a param.** Named above; its own brief, with the engine work it needs first.
- **A fist drawn by hand for the flat hand.** Rejected in [B01].
- **Realism.** Two tones and a sparing line. The portraits are for structure and for where shade falls, never for rendering.
- **More known people.** Three are enough to test the design; a fourth is a `with` once the rig holds.
- **Body angles.** The figure faces front, side and back; three quarters is for the head only, as decided on 2026-12-04.

---

## Exit {#exit}

**A design spike: more rounds of `spikes/target-frames/`,** opened once `briefs/liven-rig-engine-tools-brief.md` has landed.

The rounds as they look from here, each ending in a review:

1. **The hand.** The prototype moved into the rig on the new tools ([B01], [B02]), then its flesh ([B03]), with pages for the fist in three views, open to fist, the seven words and a turn. The first thing the round settles is how detail sheds ([B10]).
2. **The light and the face.** The light and its default ([B04], [B05]), the planes ([B06]), the two measures ([B07]) and the hat that clips ([B09]), with a page that shows one face at several amounts of light and the approved people at the default.
3. **The likenesses.** Lincoln and Napoleon against their portraits ([B08]), bare-headed first.

The spike's question is unchanged, and its exit is still to graduate: its rules into a world chapter of `docs/neomod.md`, its drawings into the cast, and its Faked lists into engine briefs.

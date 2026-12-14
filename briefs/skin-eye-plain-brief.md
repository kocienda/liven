<!-- tug-brief: be4b2cc1 -->
# The eye: three plain pieces that shut, blink and carry

**Purpose:** B1, the eye built, has been blocked for a day of rounds on a problem harder than the one animation studios solve. This brief redefines the eye as what they build: an eyeball, two lids that turn over it, and still skin around them, with the fine lines painted. It asks for that eye open, shut and blinking, and shown to carry to a modeled person, to the creatures and to the mixes between them.

---

## Purpose {#purpose}

The goal is the user's, in the user's words, all of 2026-12-13, and nothing else is the goal.

"We've been struggling with eyes now for hours and hours with round after round. We need to find our way out of this wilderness so that we can continue the eye work, and then all the rest of this face work. We have dozens of additional steps planned out, and we have been stuck in the mud on B1... We need to break this log jam."

"The priority here is to produce a successful eye. Goal is not just to execute the brief as written. Because if the brief as written, does not produce a successful eye that unblocks B1, then we're just stuck in the same log jam... We need a path out of the wilderness here."

"We do not need to stay limited to the engine features or the definition of the problem and its solution as it stands now. We should be free to change the methodology, to drive through, to get the simplest possible and highest quality renditions of eyes. That's the goal. Do not get confused. Do not get diverted. Don't get sidetracked onto goals that are anything other than what I'm saying. A high quality eye that is flexible. That renders correctly, and has the flexibility so that we can rig it, and have it play the role that it needs to in the system that we're building."

On the blink: "we probably need to add the animated blink here because otherwise we're just going to wind up passing a test that doesn't actually give us what we need with sufficient confidence."

On what the eye is for: an eye rigged "not only for the base person, but for the modeled individuals, and for the other animals that we have in the system, the dog, the cat, the horse, the cow, the mouse."

On the method: "I don't have any desire to solve a problem that is more difficult than the state of the art. So can we redefine this problem down so that we can use methodologies that we're more confident in to get us past this blockage?"

And on the creatures: "we should be able to have some way to understand how these things relate to each other so that we can essentially tween to go from one to the other, and come up with a math and methodology for doing so."

This replaces `briefs/skin-eye-band-second-trial-brief.md`, whose arc was discarded the same day with no round landed, and the earlier text of this brief, which left the method open.

---

## Evidence {#evidence}

**[F01] The problem B1 set itself is harder than the one the craft solves.** Every construction tried so far made the eye's skin one continuous sheet, shaped by a formula, that had to fold into a crease when open, unfold as it shut, meet its other half exactly edge to edge, and stand at the skin's anatomical depth over bone. A rigged eye in an animated film is not built that way: the lids are their own pieces of surface that ride the eyeball and turn about it by a joint or a blend of sculpted shapes, the upper lid's edge laps over the lower's so no gap can open, the lash line hides the join, each creature's lids are shaped for that creature, and a toon shader is given smoothed normals. **(the model's account of common practice, from general knowledge; what was then read is [F11] to [F17], which bear out the first two points and say nothing of a lapped edge or a lash line)**

**[F02] The skull already has the lids that shut.** `reels/props/skull.toml` draws, on the bare bone, an eyeball and two lids, each a cap of a ball a hair larger than the eyeball, each in a part of its own that turns about the level line across the eye (`lidR`, `lidU`, `lidL`). The upper rests `lid` of an orbit's radius above the eye's middle and the lower `lid_low` below; the ring round the eye, `orbicularis_oculi`, draws the upper down and the lower up to meet it, the lifter `levator_palpebrae` opens it wider, and `eye_tilt`, `eye_roll`, `lid_peak` and `eye_open` shape the opening. The lower lid's ball is 1.5% larger, so where the two caps overlap past the corners one lies cleanly over the other. Each creature's casting in `reels/skull-castings.liven` already sets these. **(verified, by reading the file; the caps shut showing no eyeball in the skull's own sheets, by this session's earlier reading, not drawn again today)**

**[F03] A lid that turns as a part is cheap.** The blink fixture, `Tests/LivenKitTests/Fixtures/blink/`, an opened, carried host with a moving rise, costs 16 to 25 ms a frame, and a part that only turns lofts nothing: the surface is made once and its part's place changes. A warm frame of a still eye is 4 to 7 ms. **(verified, `notes/skin/eye.md` section 9 and `scratch/band1/readings.md`)**

**[F04] The band, the last construction tried, reads as an eye open and is not one shut.** In the ignored `scratch/band1/`: open at `lid_hood` 0.6 and `lid_crease` 0.6, nothing shows through the opening from the front, from 35 degrees below or from the outer three-quarter view, and `out/t1-sheet.png` reads as an eye. Shut (`out/s-sheet.png`), at all eight settings tried there is no line from corner to corner, slivers show in the sheet's `inside` color where it folds over, and a dark wedge stands at the inner upper side. It does not blink: its formula is sampled when the movie is read, about 11 s an eye, and the one blink tried, by carried regions, left the fold folded and stretched the lid's skin from 7.2 to 10.0 mm. **(verified, both sheets looked at 2026-12-13; `scratch/band1/readings.md`)**

**[F05] Tone is answered.** `mesh-soften` joined main on 2026-12-13 as `cc48984803`: a mesh's `soften` is a distance in px, or the name of a `fn <name>(round, along)` giving the distance at each place (`docs/liven.md`). On the band it removed every tone patch that was not a form. **(verified, by that arc's pictures)**

**[F06] A skin edge over the lid caps has been tried once, and failed at the corners.** The hood trial's third and fourth rounds drew the fold as the skin's own edge over the skull's lid caps. Its main forms held against four photographs; then the lid cap showed as a strip ending halfway across the iris, the three-quarter view ran in under the fold to bare bone, and at the looked-up skin depths (6.6 to 7.2 mm) the skin stood 4 to 6 mm off the lids. **(verified, `notes/skin-run.md` B1's row and `notes/skin/eye.md` section 10)** That the cause was the skin standing at bone depth instead of on the lids is the model's reading of that record and has not been tested. **(believed)**

**[F07] The skull morphs between creatures by mixing its measures, and a morph in a movie is a flipbook.** `reels/skull-morph.liven` turns a person's skull into a horse's by one mixing number over every measure of the two castings. `reels/skull-morph-motion.liven` says in its header that a measure shapes surfaces when the movie is read and cannot move in time, so its morph is 24 whole skulls shown in turn. **(verified, by reading both files' headers)**

**[F08] What each creature's eye is, is already written as measures.** `notes/skin/eye.md` section 6 gives the horse, cow, mouse, dog and cat each its values: every one has `lid_crease` 0 and a lid close on the ball; the dog's `third_lid` is 0.12 and a person's 0. Its rule is that a creature is the person's rule with the measures at other values, not a second rule. No creature's eye has been drawn in skin. **(verified, by reading the sheet)**

**[F09] The opening's height is the skull's `lid`, no skin measure.** As cast (`lid = 0.36`) the opening is 0.91 iris widths high with 6% of the iris covered, against the photographs' 0.62 and 38%; at `lid` 0.2 it is 0.64 and 31%. **(verified, the band's first trial)**

**[F10] Two views cannot be judged yet.** In profile and from the inner three-quarter view an eye's skin with no brow's or cheek's skin beside it reads as a mask stood off the face. **(verified, the band's pictures)**

**[F11] A film studio moves lid skin on a ball about the eye's center.** Disney's account of its eye rig for a feature (Pinskiy and Miller, 2009; [Sources](#sources)) says the skin's travel over the eyeball is the main motion of a blink, and makes it in spherical coordinates about the eye's center, holding the skin at the eyeball's radius plus the skin's thickness. The lid's edge is a blend between a few key shapes: neutral, closed, surprised and ones between. The skin between brow and lid unfolds as the lid comes down, at a pace of its own. Where the two edges meet, the flesh is pushed out a little, square to the blink. The cornea's dome is a sphere fitted to it that pushes the lid outward as it passes beneath. Apart from the blink, the lid follows the eye up and down, a follow that fades out as a blink takes over, and the opening's almond changes a little with where the eye looks. It is packaged as one deformer meant to be put on any creature's face. **(verified, by reading the one-page talk; it gives no numbers and says nothing of which lid lies over the other)**

**[F12] A research rig that runs in a browser drives everything from the lid's edge.** Neog and others (2016; [Sources](#sources)) give each eye two numbers for its opening, how far the upper edge's middle stands above the plane where the shut lids meet and how far the lower stands below it; a resting opening that follows where the eye looks, scaled by one closing number for a blink; each edge as a curve of 17 to 22 points; and the skin round the eye moved from the four edges, sliding along the head's surface and never off it. The edge's thickness is kept as a fixed distance out from the eyeball. Wrinkles are a bump texture and not form. In a blink the lower lid moves toward the nose. One person's model is carried to another character's mesh by a mapping. Its animation costs 0.13 ms a frame. **(verified, by reading the paper)**

**[F13] A blink's numbers on a person.** The upper lid does most of the closing, about 75 to 100 ms down and about twice that back up; the lids are shut 10 to 50 ms; the whole is 250 to 450 ms. The lower lid moves 3 to 5 mm toward the nose as the upper comes down. The eyeball turns down and toward the nose at the start and is back before the blink ends. **(verified, the readable first third of a 2023 review under CC BY 4.0; [Sources](#sources))** The upper lid's travel was given as up to about 21 degrees in a search result for a paper that could not be opened. **(unverified)**

**[F14] The upper lid's fold is one feature on every face, set by a number.** A 2024 study of fitting a face model to scans ([Sources](#sources)) puts the crease on the same loop of the mesh on every face, and measures how hooded a lid is as a share from 0 at the brow's line to 1 at the lid's edge, which can pass 1; on a hooded eye the lid's lower part is tucked behind the fold and shows when the eye shuts or looks down. It does not model a blink. **(verified, by a reader's report of the whole paper)**

**[F15] What was not found.** No source under a license MIT can carry was found that documents a production lid rig. Blender Studio's lessons on rigging lids refused an automated read, as did a forum thread of riggers and a search-coil paper on lid motion. No source read says which lid's edge lies over the other's when shut, or how far the lower lid rises. MakeHuman's shapes are AGPL and are not used. Blender's Human Base Meshes are CC0 and hold an eye and heads whose lids could be looked at in Blender; that was not done. Nothing was found on a horse's, a dog's or a mouse's blink. **(verified, by the fetches' answers)**

**[F16] Measured on real lids, the part by the edge turns as a rigid piece, and the fold lies over it.** Disney Research's capture of lids from seven cameras (Bermano and others, 2015; [Sources](#sources)) found: the strip of lid that lies on the eyeball takes its shape from the eye under it and, as the lid opens, mostly just rotates, sliding on the eye, while the rest of the lid wrinkles; the skin above rolls and folds inward as the eye opens, on a path round the eye's center, and stretches out over the eyeball as it shuts; in the fold, skin farther from the eye always lies over skin nearer the eye; open, a large share of the lid is folded in and unseen; fully shut, the wrinkles are gone and the cornea's dome shows as a slight swell on the lid. The pose they model a lid in is shut with the brows raised, where the whole lid shows and its skin is least pressed. Folds differ much between people and between one person's two eyes, one fold or two. Their method fails where skin under a fold bulges outward instead of folding in. It is a capture for replay, with no rig. **(verified, by reading the paper whole from the user's copy)**

**[F17] A blink timed at 600 frames a second.** On 25 people blinking on request (Kwon and others, 2013; [Sources](#sources)): the opening is 7.4 to 12.8 mm high, 9.8 on average; the lids close in about 76 ms, stay shut about 58 ms, are 97% open again about 300 ms from the start, and take as long again over the last half millimetre, 572 ms in all; the lid's peak speed is about 243 mm/s closing and 157 opening. It measures the gap between the two edges' middles, so it does not say how the travel is shared between the lids. **(verified, by reading the paper whole from the user's copy)**

---

## Decisions {#decisions}

**[B01] The eye is judged by four things, and every other sentence here serves them.**

- **High quality.** It reads as an eye, open, shut and moving between, in pictures the model has looked at.
- **Renders correctly.** Nothing drawn in front of what should cover it, no back of a surface showing, no patch that is not a form, no broken line.
- **Flexible, so it can be rigged.** Its lids are moved by a small number of controls; it reaches every stage of a blink by those controls alone; and the same parts, by their measures at other values, make a modeled person's eye, a creature's, and any mix of two.
- **Simple.** No part of it is harder to make than what the craft makes ([F01]).

What is not the goal: passing a gate, executing this brief's steps as written, keeping work because it exists, or any tidy stopping point short of that eye. Where a sentence of this brief and the goal part ways, the goal decides: the arc does what produces the eye, says so in its report, and writes the change here in the same turn.

**[B02] The eye is three kinds of piece, and nothing is asked to be more than one of them.**

1. **The eyeball**, as the skull has it.
2. **Two lids**, each a shell of skin that rides a ball just over the eyeball and turns about the level line across the eye, in a part of its own. They are the skull's lid caps ([F02]), given the skin's color and tones, a thickness at the edge, and `soften`. This is the studio's own choice of where lid skin goes, on a ball about the eye's center at the eyeball's radius plus the skin's thickness ([F11]), and it is what a real lid's edge strip was measured to do, keep its shape and rotate ([F16]). The lids' ball clears the cornea's dome wherever the eye looks. A lid is shaped in its shut pose, where all of it shows ([F16]), and open is that lid turned back under the skin. The upper lid's edge laps over the lower's along the whole shut line, so shut is an overlap and never two edges that must meet exactly. The skull's caps overlap the other way past the corners today; which lid lies over which there is settled by the shut picture, and the rule is only that one always does.
3. **Still skin round the opening**, one ring from the orbital rim inward that does not move in a blink. Its inner edge rests on the lids, standing off them by the skin's own small thickness, and not at the skin's anatomical depth over bone ([F06]). The upper lid slides under that edge as it opens and out from under it as it shuts.

**The fold is the still skin's edge over the upper lid.** `lid_hood` is how low that edge comes over the lid; `lid_crease` is how far up the lid tucks under it, the strip of lid that shows between the lashes and the edge. At `lid_crease` 0 the edge sits at the lid's top and the lid is close on the ball, which is every creature's eye ([F08]). Nothing folds or unfolds: when the lid comes down, more of it is drawn out from under the edge. On a real lid the skin above rolls inward round the eye's center as the eye opens, the skin farther from the eye always over the skin nearer it, and much of the lid is hidden in the fold when open ([F16]); a lid turning in under a still edge hides the same skin by the same path, without the roll.

**The fine lines are painted.** The lash line along each lid's edge, the lower lid's crease and the groove under the eye are toned art on the lid and the skin, or a shallow relief where a tone edge is wanted. The lash line lies over the join between the lids. The one working rig read that draws wrinkles draws them as texture and not as form ([F12]).

**[B03] A blink is the two lids turning, and nothing else moves.** It is driven by the one control a casting already uses, the skull's `orbicularis_oculi`, with the lifter opening the eye wider, eased in time as any go is. No surface is lofted, sampled or stood again in a frame ([F03]).

It moves as a person's does ([F13]): the upper lid does most of the travel and the lower rises a little, so the shut line lies low on the eye; the lower lid may also slide toward the nose as it rises, by a measure that is 0 where it is not wanted; and the blink's movie comes down in about 0.08 s, holds shut about 0.06 s, is nearly open again by 0.3 s and eases the last of the way after ([F17]). If the shut line wants a small swell where the edges press ([F11]), or the shut lid the slight swell of the cornea under it ([F16]), each is a measure too. A lid's turn is a number, so the things a rig adds later, the upper lid following the eye up and down and fading out under a blink ([F11], [F12]), are sums on that number and need nothing more of the construction. They are a later step's and no term here.

**[B04] What this gives up, named so nobody goes back for it.**

- **One unbroken sheet of skin from lid to brow.** The lid and the still skin are separate surfaces with an overlap between them.
- **A fold that is a real rolled lip of skin**, with a true under side seen from below. From 35 degrees below the reader sees the still skin's edge with a thickness, and the lid going in under it.
- **Skin at its anatomical depth over the orbit.** The skin by the opening stands where the lids are.
- **Two lid edges that meet exactly.** They overlap.

Each was a term of an earlier bar and is withdrawn on the user's word of 2026-12-13 ([F01]). None of them is a term of the goal in [B01]: the eye is still required to read as an eye in every picture, and if giving one of these up makes a picture read wrong, that picture fails and the fault is mended, by whatever means, and is not excused by this list.

**[B05] The parts and the measures are the same on every creature.** This is a rule of the construction and it is what makes a tween between creatures plain arithmetic ([F07]); it is also how the craft does it, one deformer for any creature's face ([F11]) and one fold on the same place of every face, set by a number ([F14]):

- **Every creature has every part.** A feature one has and another lacks is a measure that goes to 0, never a part that appears or vanishes, as `third_lid` already is.
- **Every measure is a continuous number.** A size, an angle, a place or an amount. No count and no switch that changes what is built; where one is wanted, it is written as an amount.
- **No creature has a construction of its own.** A horse's eye that needs something the person's does not gets it as a measure every eye has, at 0 on the person.

So the eye at any mix of two castings is the eye built from the mixed measures, as the skull under it is. A morph that plays in a movie is a flipbook of such eyes, as the skull's is; measures that move live in a frame are engine work no step of the eye needs, and are not this arc's.

**[B06] The way is fixed; the fixes within it are free, and the goal is never lowered.** The arc builds [B02] and does not go back to one formula-driven sheet. Within it, anything that makes the eye better or simpler is in scope, an engine feature included, with `./check-looks` and `./check-tests`. A fault gets its cause named by changing one thing at a time, then one mend, then the picture looked at; a mend that has not worked is not tried again with other numbers. The known risk is the corners and the three-quarter view ([F06]), so they are drawn first, before any tuning of the front view. If the construction fails there twice by two different mends, the arc stops and reports what each showed, with the pictures, and what it would change about the construction. No term of the bar is lowered, deferred or set aside to get B1 through.

**[B07] The bar. Every term is required, and each is reported passed or failed with its picture and number.**

*The plain eye* (`lid_crease` 0.6 and `lid_hood` 0.6, every other skin measure at its default; the rule sheet's "creased lid, plain"), from the front, from 35 degrees below and from the outer three-quarter view, open, half shut and shut:

1. Nothing shows through or round the eye that should be covered: 0 px of bone, inside color or background in the opening, at the corners, or between a lid and the still skin.
2. The pupil and iris are covered wherever a lid is over them, and are never drawn over a lid.
3. Shut, the lids meet in one clean line from corner to corner, unbroken.
4. No back of a surface shows anywhere, at any stage.
5. No tone patch that is not a form, and no step of tone where a lid passes under the still skin's edge other than the edge's own shadow.
6. Open, the lid's edge, the fold and its shadow, the strip of lid under the fold and the lower lid's crease each read where the rule sheet puts them; from the front the strip is 2 mm within 0.5 mm of spread.
7. It stays under the vertex cap, and the eye's load is reported; the aim is well under a second an eye.

*The blink*, a movie in which the plain eye blinks, open to shut to open, by [B03]:

8. Every frame passes terms 1 to 5.
9. The motion is continuous: no frame where a line or a tone edge jumps from where the frames beside it put it, and no gap opening or closing between a lid and the still skin as the lid slides.
10. It is cheap enough to play: a frame of the blink is timed with `liven timing` and the number reported. The aim is a frame within the movie's own frame time on the Stage, both eyes.

*The carry check*, the same parts with nothing rewritten, driven only by measures and casting values already written down ([F08]):

11. On the horse's skull and on the mouse's, the two creatures most unlike a person, by section 6's values for each.
12. On Jobs's skull as his casting stands, each skin measure not yet read from a photograph left at its default.
13. At the plain person's far settings: `lid_crease` 0, and `lid_hood` 1.2.
14. At the half-way mix of the person and the horse, every measure of the eye and of the skull under it mixed at 0.5 ([B05]).

Each of 11 to 14 is drawn open and shut from the front and the outer three-quarter view and blinked once, and is judged on terms 1 to 5, 8 and 9 alone. It is not judged for likeness: a horse's eye need not yet read as a horse's, nor Jobs's as his, and the half-way eye need read as no creature at all. What the check asks is whether the construction breaks when it is carried or mixed. Where a creature needs a form the parts do not yet give (a horse's hollow above the eye), that is named in the report as B1c's, as a measure every eye will have ([B05]), and is no failure; a lid that tears, shows its back, will not shut or will not blink is a failure.

**[B08] The model looks at every picture before the user sees any.** Is anything drawn in front of what should cover it, is an inside color where skin should be, is a lid a slab, is there a gap at a corner, does it read as an eye. For the blink, a strip of the whole of it, no fewer than twelve frames from each of the three views, and the movie played. A fault seen is isolated and mended, or named first in the report. A term's number passing never stands in for its picture. A failed term is reported as failed, never as a draft.

**[B09] On the user's word the eye is built into `reels/props/skull.toml`, both eyes, and B1 is done.** The arc works on a scratch copy of the skull in the checkout's `scratch/`, draws the set, reports by term and stops for the word. On it, the eye is written into the skull for the right eye and mirrored for the left: the lid caps become the lids under skin, the still skin is added, and `notes/skin/eye.md` and B1's row in `notes/skin-run.md` say so. It is on by default if its load is cheap enough that the skull's other work does not feel it; if not, it is drawn by a param and the report says what the load costs. The skull's defaults with the skin off draw what they drew: `./check-looks`.

**[B10] B1 means this brief's bar, and the eyes to likeness are later steps.** The run's rule for a built part asks for the five creatures reading as themselves and Jobs within 5% of his photographs. For the eye those are two steps of their own, each with its own brief, after B1 and waited on by nothing in the face's middle: **B1c**, the eye on the horse, cow, mouse, dog and cat, each reading as that creature's, with the forms a person does not have, each added as a measure every eye has; and **B1j**, Jobs's eye, each measure read off photographs and ruled within 5%. B1 proves by the carry check that the construction reaches them and the mixes between them; B1c and B1j do the reaching.

**[B11] The `lid` that matches the photographs is found and proposed, and no casting is changed.** ([F09])

**[B12] Deferred, each to where it belongs.**

- Profile and the inner three-quarter view: judged when the brow's and cheek's skin exist (R2, J1). No stand-in neighbor is drawn ([F10]).
- Each remaining setting and measure to its full bar (`lid_hood` 1, `lid_crease_in`, `lid_hood_out`, `lid_fold`, each measure low and high reading alone): the first casting that needs one. Term 13 only shows the far settings do not break.
- The still skin's outer border over the rim: with the neighbor's skin, where the border matters.
- The creatures' eyes and Jobs's eye, to likeness: B1c and B1j ([B10]).
- Measures that move live in a frame: no step of the eye's ([B05]).

**[B13] Housekeeping.** `briefs/skin-eye-band-second-trial-brief.md` is removed in the arc's opening round; `briefs/skin-eye-band-trial-brief.md` stays as the record of the first trial. `scratch/band1/` stays as evidence and nothing is built on it. Scratch work stays in the checkout's `scratch/`, never `/tmp` and never an arc's folder. `notes/skin/eye.md` sections 5 and 9 are rewritten to this construction when the eye is built, and the measures `lid_hood` and `lid_crease` keep their names and their ranges with the meanings of [B02].

---

## Sources {#sources}

Read on 2026-12-13 for how a lid is rigged and how a blink moves. Facts only were taken, each in our own words; no text, figure, data or code of any source is in the tree or is to be put there. Searches named the subject alone. None of these is a license MIT can carry text or figures from except the one marked CC BY, and nothing was copied from that one either.

| Source | License | Taken from it |
|---|---|---|
| Pinskiy and Miller, "Realistic Eye Motion Using Procedural Geometric Methods", SIGGRAPH 2009 Talks, Walt Disney Animation Studios. Read whole, one page | © Disney, all rights reserved; facts only | [F11] |
| Neog, Cardoso, Ranjan and Pai, "Interactive Gaze Driven Animation of the Eye Region", Web3D 2016, doi 10.1145/2945292.2945298. Read whole | © the authors, publication rights ACM; facts only | [F12] |
| Bermano, Beeler, Kozlov, Bradley, Bickel and Gross, "Detailed Spatio-Temporal Reconstruction of Eyelids", ACM Trans Graph 34(4), 2015, doi 10.1145/2766924. Read whole, the user's copy | © the authors, publication rights ACM; facts only | [F16] |
| Kwon and others, "High-speed camera characterization of voluntary eye blinking kinematics", J R Soc Interface 10: 20130227, 2013. Read whole, the user's copy | © the authors, published by the Royal Society, all rights reserved; facts only | [F17] |
| Willett, Maenner and Mayo, "The perceptual consequences and neurophysiology of eye blinks", Front Syst Neurosci 2023, doi 10.3389/fnsys.2023.1242654. First third read | CC BY 4.0, as the search's result and the reader's summary gave it; not seen on the page itself | [F13] |
| Petikam, Hewitt, Saleh and Baltrušaitis, "Eyelid Fold Consistency in Facial Modeling", arXiv 2410.13760, 2024. Read whole by a reader | CC BY-NC-SA 4.0; facts only | [F14] |
| Lyu and Xu, "High-quality Animatable Eyelid Shapes from Lightweight Captures", arXiv 2410.01360, 2024. First part read by a reader | arXiv non-exclusive license; nothing taken | a lid learned as a field from video, driven by where the eye looks; no use here |

---

## Open Questions {#open-questions}

- **Whether the still skin's edge holds at the corners and from the three-quarter view.** It failed there once, at bone depth ([F06]). Drawn first ([B06]).
- **What the still skin is made of.** A mesh of rings in space from the rim in to an edge landed on the lids' ball, a shell on a host, or a plain loft: whichever draws the edge cleanly and loads fast. The band's outer rings may serve; its lids do not.
- **Where a lid's edge gets its thickness.** A `rim` on the cap's open edge, a second narrow surface, or painted. The half-shut picture from below says.
- **Whether a lid needs more than a turn to shut cleanly on a creature.** A mouse's bead and a horse's wide eye may want the lid's ball or its reach to follow a measure. The carry check says, and it is run as soon as the plain eye shuts and blinks, not at the arc's end.

---

## Non-goals {#non-goals}

- **One continuous sheet that folds and unfolds.** Withdrawn ([B04]).
- **Every lid setting, view and measure to its full bar in one gate.** That gate blocked B1.
- **Round after round on one mend.** ([B06])
- **A lowered bar.** The shut eye, the blink and the carry are goals and are not given up or handed on.
- **A stand-in for the brow's and cheek's skin.**
- **Likeness on the creatures and on Jobs.** B1c's and B1j's.
- **A live tween of measures in a frame.** ([B05])
- **New photographs under unclear licenses.** The repo is MIT.

---

## Exit {#exit}

**An arc**, `skin-eye-plain`, planned. Its raw shape: the discarded brief removed; on a scratch copy of the skull, the lid caps given skin, an edge and `soften`, with the upper lapping the lower; the still skin made with its inner edge on the lids; the corners and the outer three-quarter view drawn and looked at first, open and shut ([B06]); the fold's two measures wired to the edge; the lines painted; the plain eye brought to terms 1 to 7; the blink's movie made and timed, terms 8 to 10; the carry check run on the horse, the mouse, Jobs's skull, the far settings and the half-way mix, terms 11 to 14, as soon as the plain eye shuts and blinks; the `lid` that matches the photographs found; then the whole set drawn, every picture looked at by the model, and the report by term. It stops there for the user's word. On it: the eye built into `reels/props/skull.toml`, both eyes; `notes/skin/eye.md` and the rows of B1, B1c and B1j in `notes/skin-run.md` updated with what was built and what was deferred and to where; `./check-looks` and `./check-tests` green.

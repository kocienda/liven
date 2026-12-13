<!-- tug-brief: be4b2cc1 -->
# The eye: one that renders, shuts, blinks and carries

**Purpose:** B1, the eye built, has been blocked for a day of rounds. This brief asks for the eye the rest of the face and the cast can be built on: high in quality, correct in every picture, shut and blinking as well as open, and made in a way that carries to a modeled person and to the creatures. How it is made is open; that it is made is not.

---

## Purpose {#purpose}

The goal is the user's, in the user's words, all of 2026-12-13, and nothing else is the goal.

"We've been struggling with eyes now for hours and hours with round after round. We need to find our way out of this wilderness so that we can continue the eye work, and then all the rest of this face work. We have dozens of additional steps planned out, and we have been stuck in the mud on B1... We need to break this log jam."

"The priority here is to produce a successful eye. Goal is not just to execute the brief as written. Because if the brief as written, does not produce a successful eye that unblocks B1, then we're just stuck in the same log jam... We need a path out of the wilderness here."

"We do not need to stay limited to the engine features or the definition of the problem and its solution as it stands now. We should be free to change the methodology, to drive through, to get the simplest possible and highest quality renditions of eyes. That's the goal. Do not get confused. Do not get diverted. Don't get sidetracked onto goals that are anything other than what I'm saying. A high quality eye that is flexible. That renders correctly, and has the flexibility so that we can rig it, and have it play the role that it needs to in the system that we're building."

On the blink: "we probably need to add the animated blink here because otherwise we're just going to wind up passing a test that doesn't actually give us what we need with sufficient confidence."

And on what the eye is for: an eye rigged "not only for the base person, but for the modeled individuals, and for the other animals that we have in the system, the dog, the cat, the horse, the cow, the mouse."

This replaces `briefs/skin-eye-band-second-trial-brief.md`, whose arc was discarded the same day with no round landed.

---

## Evidence {#evidence}

What exists is one construction, the band: the eye's skin as one mesh of rings in space from the lid's edge on the eyeball out to the orbital rim, both lids part of it. It is in the main checkout's ignored `scratch/band1/`, its reading in `scratch/band1/readings.md`, and the account in `notes/skin/eye.md` sections 5, 9, 10 and 12 and B1's row of `notes/skin-run.md`. It is evidence and a place to start, and no more than that ([B02]).

**[F01] Open, the band reads as an eye from three views.** At `lid_hood` 0.6 and `lid_crease` 0.6, from the front, from 35 degrees below and from the outer three-quarter view: nothing shows through the opening (0 px of bone, inside color or background); the margin is on the lid's ball within 0.22 mm; the fold's lowest point at the lid's middle is 1.9 mm above the lashes against 2.0 asked; the band is 57,825 vertices of 262,144. The platform's strip from the front is 1.6 to 2.4 mm against 2 mm with 0.5 of spread. **(verified, by pixels and by the formula, first trial; `scratch/band1/out/t1-sheet.png` looked at 2026-12-13)**

**[F02] Tone is answered.** `mesh-soften` joined main on 2026-12-13 as `cc48984803`: a mesh's `soften` is a distance in px, or the name of a `fn <name>(round, along)` of the member's `bingo` block giving the distance at each place (`docs/liven.md`, beside a mesh's light keys). Drawn on the band with 96 mm everywhere but 1.5 mm along the middle of the lower lid, between 1 and 3 eighths of the way along: open, the tone patches are gone, the fold's shadow and the lid's edge read, and the lower crease is one clean line; shut, every patch of tone is gone. **(verified, by that arc's pictures as `briefs/mesh-soften-brief.md` [B06] records them; not drawn again here)**

**[F03] Shut, the band is not an eye.** It is an open eye bent shut by its formula and held at 0.86 of the blink, where its two margins meet. `scratch/band1/out/s-sheet.png` shows, at all eight settings tried, no line from corner to corner, scattered dashes along where the line should be, and a dark wedge at the inner upper side. With tone softened, what remains is shape: slivers in the band's `inside` color where the sheet folds over and shows its back, and a broken dark line where the two lids' edges do not meet. Half shut, the lid covers the pupil and no eyeball, inside color or slab shows (by eye, `y-half-sheet.png`; no pixel count). **(verified, `s-sheet.png` looked at 2026-12-13; the slivers by `briefs/mesh-soften-brief.md` [B06])**

**[F04] The band does not blink.** Its formula is sampled when the movie is read, about 11 s an eye, so working it again in a frame is no blink at all; a warm frame of a still is 4 to 7 ms. The one blink tried, by carried regions over the band, failed: shut, the margins met but for 0.2 mm, the fold did not unfold, the lid's skin stretched from 7.2 to 10.0 mm, and the pupil was drawn over the lid where the strip came down over the iris. **(verified, `liven timing` and `scratch/band1/readings.md`, steps 3 and 4 and "Found after the join")**

**[F05] The opening's height is the skull's `lid`, no skin measure.** As cast (`lid = 0.36`) the opening is 0.91 iris widths high with 6% of the iris covered, against the photographs' 0.62 and 38%; at `lid` 0.2 it is 0.64 and 31%. **(verified, first trial)**

**[F06] Two views cannot be judged yet.** In profile and from the inner three-quarter view the band reads as a mask stood off the face, because no brow's or cheek's skin is drawn beside it; that skin is R2's and later. **(verified, the first trial's pictures)**

**[F07] What each creature's eye is, is already written.** `notes/skin/eye.md` section 6 gives the horse, cow, mouse, dog and cat each its measures and casting values: every one has `lid_crease` 0 and a lid close on the ball, the horse a very large eye on the side of the head, the mouse a bead standing proud of a shallow orbit with a thin rim tight round it. Its rule is that a creature is the person's rule with the measures at other values, not a second rule. The castings are the templates of `reels/skull-castings.liven`. No creature's eye has been drawn in skin. **(verified, by reading the sheet; nothing drawn)**

**[F08] What blocked B1 was the way of working, three times over.** A bar that held every setting, view and measure in one gate; round after round of numbers on one method; and a hard-patch fault of the painter's since mended ([F02]). **(verified, by the rounds' record in `notes/skin-run.md`)**

**[F09] The scratch band holds unjudged edits.** `scratch/band1/lets.txt` carries three switches added on 2026-12-13, each off by default (`ebft`, `ebfc`, `ebtw`); `lets.trial2-start.txt` and `params.trial2-start.txt` are the band before them. **(verified)**

---

## Decisions {#decisions}

**[B01] The eye this arc delivers is judged by four things, and every other sentence here serves them.**

- **High quality.** It reads as an eye, open, shut and moving between, in pictures the model has looked at.
- **Renders correctly.** Nothing drawn in front of what should cover it, no back of a sheet showing, no patch that is not a form, no broken line.
- **Flexible, so it can be rigged.** Its lids are moved by a small number of controls; it reaches every stage of a blink by those controls alone; and the same construction, by its measures at other values, makes a modeled person's eye and a creature's.
- **Simple.** Of two ways that give that eye, the simpler is taken, in what it asks of the engine and of whoever writes the next face.

What is not the goal: passing a gate, executing this brief's steps as written, keeping work because it exists, or any tidy stopping point short of that eye. Where a sentence of this brief and the goal part ways, the goal decides: the arc does what produces the eye, says so in its report, and writes the change here in the same turn.

**[B02] How the eye is made is open.** Nothing that stands now is a limit: not the engine's present features, not a mesh of rings in space, not the band's formula, not the framing of the problem in any earlier brief. An engine feature that makes the eye simple and good is built in this arc, with `./check-looks` and `./check-tests`. A method an earlier brief records as tried and failed (carried regions for the lids, a mask with a hole) is evidence of what that attempt showed; it is not repeated as it was, and nothing of it is ruled out in a better form. The work starts from `scratch/band1` because what holds there ([F01], [F02]) is worth carrying, and where another construction gives a simpler or better eye the band is replaced and what it taught is kept. The three unjudged switches ([F09]) are judged or taken out.

**[B03] The construction is chosen for how it moves, and the shut eye and the blink come first.** They are the terms farthest from passing ([F03], [F04]) and they are one problem: a construction is right when it travels cleanly from open to shut and back, and the stills are frames of that motion. So the arc begins there, before any tuning of the open eye, by finding the cause: one thing changed at a time on the shut picture until what breaks the line and what folds the sheet over are each named. If the band as an open eye bent shut cannot close cleanly, the lids are written so that shut is a state they are made to reach, the two margins on one shared line, and open is that line parted; or another way not yet named. A construction that gives good stills and no blink has failed.

**[B04] The method is bounded, never the goal.** A way of making the eye gets one honest attempt: the cause named, one mend made, the picture looked at. If it has not worked, the arc does not try the same mend with other numbers; it changes the way. If two different ways have each failed at the same term, the arc stops and reports what each showed and what it would try next, with the pictures, so the user chooses the way with the evidence in hand. No term of the bar is lowered, deferred or set aside to get B1 through.

**[B05] The bar. Every term is required, and each is reported passed or failed with its picture and number.**

*The plain eye* (`lid_crease` 0.6 and `lid_hood` 0.6, every other skin measure at its default; the rule sheet's "creased lid, plain"), from the front, from 35 degrees below and from the outer three-quarter view, open, half shut and shut:

1. Nothing shows through the opening: 0 px of bone, inside color or background.
2. The pupil and iris are covered wherever a lid is over them, and are never drawn over a lid.
3. Shut, the lids meet in one clean line from corner to corner, unbroken.
4. No back of a sheet shows anywhere on the skin, at any stage.
5. No tone patch that is not a form, with `soften` as a distance at each place where the construction is a lofted mesh ([F02]).
6. Open, the lid's edge, the fold and its shadow, the platform's strip and the lower lid's crease each read where the rule sheet puts them; the strip from the front is 2 mm within 0.5 mm of spread and the margin is on the lid's ball.
7. It stays under the vertex cap.

*The blink*, a movie in which the plain eye blinks, open to shut to open, driven by the one control a casting will use (the skull's `orbicularis_oculi`, or what replaces it), eased in time as any param is:

8. Every frame passes terms 1 to 5.
9. The motion is continuous: no frame where a line, a tone edge or the fold jumps from where the frames beside it put it. The fold and the crease travel with the lid; the shut lid does not hang under a ledge, and the lid's skin does not stretch as it closes.
10. It is cheap enough to play: a frame of the blink is timed with `liven timing` and the number reported. The aim is a frame within the movie's own frame time on the Stage, both eyes.

*The carry check*, the same construction with nothing rewritten, driven only by its controls and by measures and casting values already written down ([F07]):

11. On the horse's skull and on the mouse's, the two creatures most unlike a person, by section 6's values for each.
12. On Jobs's skull as his casting stands, his eye's carried values as they are and each skin measure not yet read from a photograph left at its default.
13. At the plain person's far settings: `lid_crease` 0, and `lid_hood` 1.2.

Each of 11 to 13 is drawn open and shut from the front and the outer three-quarter view and blinked once, and is judged on terms 1 to 5, 8 and 9 alone. It is not judged for likeness: a horse's eye need not yet read as a horse's, nor Jobs's as his. What the check asks is whether the construction breaks when it is carried, since a construction that makes one clean plain eye and cannot make a mouse's is not the eye. Where a creature needs a form the construction cannot give by its measures (a third lid, a horse's hollow), that is named in the report as a later step's and is no failure; a lid that tears, shows its back, will not shut or will not blink is a failure.

**[B06] The model looks at every picture before the user sees any.** Is anything drawn in front of what should cover it, is an inside color where skin should be, is a lid a slab, does it read as an eye. For the blink, a strip of the whole of it, no fewer than twelve frames from each of the three views, and the movie played. A fault seen is isolated by changing one thing at a time and mended, or named first in the report. A term's number passing never stands in for its picture. A failed term is reported as failed, never as a draft.

**[B07] On the user's word the eye is built into `reels/props/skull.toml`, both eyes, and B1 is done.** The arc draws the set, reports by term and stops for the word. On it, the eye is written into the skull for the right eye and mirrored for the left, with the lid caps left out under skin, and `notes/skin/eye.md` and B1's row in `notes/skin-run.md` say so. It is on by default if its load is cheap enough that the skull's other work does not feel it; if not, it is drawn by a param and the report says what the load costs and what would bring it down. The skull's defaults with the eye off draw what they drew: `./check-looks`.

**[B08] B1 means this brief's bar, and the eyes to likeness are later steps.** The run's rule for a built part asks for the five creatures reading as themselves and Jobs within 5% of his photographs. For the eye those are taken out of B1 and made two steps of their own, each with its own brief, after B1 and waited on by nothing in the face's middle: **B1c**, the eye on the horse, cow, mouse, dog and cat, each reading as that creature's, with the forms a person does not have; and **B1j**, Jobs's eye, each measure read off photographs and ruled within 5%. B1 proves by the carry check that the construction reaches them; B1c and B1j do the reaching. `notes/skin-run.md` says the same in its table.

**[B09] The `lid` that matches the photographs is found and proposed, and no casting is changed.** ([F05])

**[B10] Deferred, each to where it belongs.**

- Profile and the inner three-quarter view: judged when the brow's and cheek's skin exist (R2, J1). No stand-in neighbor is drawn ([F06]).
- Each remaining setting and measure to its full bar (`lid_hood` 1, the hood with no crease, `lid_crease_in`, `lid_hood_out`, `lid_fold`, each measure low and high reading alone): the first casting that needs one. The carry check's term 13 only shows the far settings do not break.
- The border's depth over the rim and `land`'s refusal on six bone meshes: with the neighbor's skin, where the border matters.
- The creatures' eyes and Jobs's eye, to likeness: B1c and B1j ([B08]).

**[B11] The discarded brief is removed in the arc's opening round.** `briefs/skin-eye-band-second-trial-brief.md` goes, this brief names what replaced it, and `briefs/skin-eye-band-trial-brief.md` stays as the record of the first trial. Scratch work stays in the checkout's `scratch/`, never `/tmp` and never an arc's folder.

---

## Open Questions {#open-questions}

- **What makes the marks along the shut line.** Whether they are the two square edges touching, the spline overshooting at the margin's close knots, or the first ring's landing is not known. One thing changed at a time on the shut picture says.
- **Where the sheet folds over and shows its back.** Which rings cross, at which stage of the blink they first do, and whether it is the fold's overhang or the margin's close knots is not known. The stages before shut say.
- **How the surface moves in a frame.** A surface blended between sampled stages, lids carried by parts, a surface worked again cheaply, or a way not yet named. It is part of choosing the construction ([B03]), not something added after.
- **Whether one construction serves both a creased human lid and a creature's lid close on the ball.** The rule sheet says it is one rule at other values ([F07]); nothing drawn has shown it. The carry check is what says, and it is run as soon as a construction shuts and blinks on the plain eye, not at the arc's end.

---

## Non-goals {#non-goals}

- **Every lid setting, view and measure to its full bar in one gate.** That gate blocked B1 ([F08]). The carry check asks only that the construction does not break.
- **Round after round on one method.** A way that has not worked after one honest attempt is changed ([B04]).
- **A lowered bar.** The shut eye and the blink are goals and are not given up or handed on.
- **A stand-in for the brow's and cheek's skin.** Throwaway work to judge two views that are judged properly later.
- **Likeness on the creatures and on Jobs.** B1c's and B1j's ([B08]).
- **New photographs under unclear licenses.** The repo is MIT.

---

## Exit {#exit}

**An arc**, `skin-eye-plain`, planned. Its raw shape: the discarded brief removed; on `scratch/band1`, the shut eye's two causes named ([B03]); a construction chosen for how it moves, the band mended or another way taken, with whatever the engine must gain built in the tree; the plain eye brought to terms 1 to 7; the blink's movie made and timed, terms 8 to 10; the carry check run on the horse, the mouse, Jobs's skull and the far settings, terms 11 to 13, as soon as the plain eye shuts and blinks; the `lid` that matches the photographs found; then the whole set drawn, every picture looked at by the model, and the report by term. It stops there for the user's word. On it: the eye built into `reels/props/skull.toml`, both eyes; `notes/skin/eye.md` sections 5, 9, 10 and 12 and the rows of B1, B1c and B1j in `notes/skin-run.md` updated with what was built and what was deferred and to where; `./check-looks` and `./check-tests` green.

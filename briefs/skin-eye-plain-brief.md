<!-- tug-brief: be4b2cc1 -->
# The plain eye: B1 narrowed to one eye that passes

**Purpose:** B1, the eye built, has been blocked through six rounds because its bar asked one gate to pass every lid setting, five views, a blink and every measure before any eye was built. This narrows it to one eye, judged where it can be judged, so the face's work can go on.

---

## Purpose {#purpose}

The user, 2026-12-13: "We've been struggling with eyes now for hours and hours with round after round. We need to find our way out of this wilderness so that we can continue the eye work, and then all the rest of this face work. We have dozens of additional steps planned out, and we have been stuck in the mud on B1... We need to break this log jam." And on the recast: "narrow down the work as you suggest and then proceed."

This replaces `briefs/skin-eye-band-second-trial-brief.md`, whose arc was discarded the same day with no round landed.

---

## Evidence {#evidence}

The band is in the main checkout's ignored `scratch/band1/`, its reading in `scratch/band1/readings.md`, and the account so far in `notes/skin/eye.md` sections 5, 9, 10 and 12 and B1's row of `notes/skin-run.md`. The blotches' findings are [F01] to [F05] of `briefs/mesh-soften-brief.md`.

**[F01] The logjam has three causes, and the band is none of them.** The painter draws sub-millimetre bumps as hard patches (`briefs/mesh-soften-brief.md`). The bar of [B07] of the discarded brief held every setting, view and measure in one gate. And two of its five views cannot be judged: in profile and from the inner three-quarter view the band reads as a mask because no brow's or cheek's skin is drawn beside it, and that skin is R2's and later. **(verified, by the rounds' own record in `notes/skin-run.md` and the pictures of the first trial)**

**[F02] What already holds for the plain eye.** At `lid_hood` 0.6 and `lid_crease` 0.6: nothing shows through the opening from the front, from 35 degrees below or from the outer three-quarter view (0 px of bone, inside color or background); the margin is on the lid's ball within 0.22 mm; the fold's lowest point at the lid's middle is 1.9 mm above the lashes against 2.0 asked; the band is 57,825 vertices of 262,144. **(verified, by pixels and by the formula, first trial)**

**[F03] The band written from the lids as they stand shuts.** With `eblv = 1`, half shut and shut, the lid covers the pupil and no eyeball, inside color or slab shows from those three views. The band is held at 0.86 of the blink, where its two margins meet. **(verified, by eye on `scratch/band1/out/y-half-sheet.png`, `y-shut-c0.6-sheet.png`; no pixel count)**

**[F04] What is still wrong for the plain eye, in those three views.** Shut, the lids do not meet in one clean line: thin marks lie along it at every setting tried, and they are geometry, the two margins meeting. Open, the platform's strip from the front is 1.6 to 2.4 mm against 2 mm with 0.5 of spread allowed. The tone patches are `briefs/mesh-soften-brief.md`'s. **(verified, `scratch/band1/out/s-sheet.png` and the first trial's measure)**

**[F05] The opening's height is the skull's `lid`, no skin measure.** As cast (`lid = 0.36`) the opening is 0.91 iris widths high with 6% of the iris covered, against the photographs' 0.62 and 38%; at `lid` 0.2 it is 0.64 and 31%. **(verified, first trial)**

**[F06] A picture of the band costs a load of about 11 s, each eye.** The band's formula is sampled when the movie is read; it was about 3.7 s before the fold was written by the height the front sees. A warm frame is 4 to 7 ms. **(verified, `liven timing`, first trial)**

**[F07] The scratch band holds unjudged edits.** `scratch/band1/lets.txt` carries three switches added on 2026-12-13, each off by default (`ebft`, `ebfc`, `ebtw`); `lets.trial2-start.txt` and `params.trial2-start.txt` are the band before them. **(verified)**

---

## Decisions {#decisions}

**[B01] B1 is one eye: the plain person's, `lid_crease` 0.6 and `lid_hood` 0.6, every other skin measure at its default.** It is the rule sheet's "creased lid, plain" (`notes/skin/eye.md` section 5) and the setting most of the first trial's terms already hold at.

**[B02] It is judged from three views: the front, 35 degrees below, and the outer three-quarter view; open, half shut and shut.** These are the views in which the band can be judged without a neighbor's skin.

**[B03] The bar, each term passed or failed with its picture and number.** Nothing shows through the opening (0 px of bone, inside color or background). The pupil and iris are covered wherever a lid is over them, half shut and shut. Shut, the lids meet in one clean line from corner to corner. The platform's strip from the front is 2 mm within 0.5 mm of spread. No tone patch that is not a form: with `soften` at the distance `briefs/mesh-soften-brief.md` states. The margin is on the lid's ball. The band stays under the vertex cap. A failed term is reported as failed.

**[B04] The model looks at every picture before the user sees any.** As [B03] of the discarded brief: is anything drawn in front of what should cover it, is an inside color where skin should be, is a lid a slab. A fault seen is isolated by changing one thing at a time and mended or named first in the report. A term's number passing never stands in for its picture.

**[B05] The work starts from `scratch/band1` as it stands.** Nothing of the band is written again from nothing. The three unjudged switches ([F07]) are judged or taken out. Scratch work stays in `scratch/`, never `/tmp` and never an arc's folder.

**[B06] On the user's word the eye is built into `reels/props/skull.toml`, both eyes, and B1 is done.** The arc draws the set, reports by term and stops for the word. On it, the band is written into the skull for the right eye and mirrored for the left, with the lid caps left out under skin, and `notes/skin/eye.md` and B1's row in `notes/skin-run.md` say so. B1 is unblocked by the user's word alone.

**[B07] The band is off by default in the skull until its load is cheap.** Two eyes at 11 s each ([F06]) would slow every load of the skull. It is drawn by a param, off by default, and the arc brings the band's sampling cost down where a cheaper formula does it (the fold's height worked once a column, not once a knot); what remains is named for the blink's own engine arc.

**[B08] The `lid` that matches the photographs is found and proposed, and no casting is changed.** As [B06] of the discarded brief.

**[B09] Deferred, each to where it belongs.**

- Profile and the inner three-quarter view: judged when the brow's and cheek's skin exist (R2, J1). No stand-in neighbor is drawn.
- The other settings (`lid_hood` 1 and 1.2, `lid_crease` 0, the hood with no crease) and the three unread measures (`lid_crease_in`, `lid_hood_out`, `lid_fold`): the first casting that needs one.
- The border's depth over the rim and `land`'s refusal on six bone meshes: with the neighbor's skin, where the border matters.
- A blink in a movie: an engine arc of its own, a `surface` worked again in a frame or blended between sampled stages. Stills of any stage of a blink already draw.

**[B10] Engine changes are in scope where they are the simplest way through.** The user's word of 2026-12-13. If the clean line shut or the strip is cheaper to get from the engine than from the band's formula, it is done in the engine in this arc, with `./check-looks` and `./check-tests`.

**[B11] The discarded brief is removed in the arc's opening round.** `briefs/skin-eye-band-second-trial-brief.md` goes, this brief names what replaced it, and `briefs/skin-eye-band-trial-brief.md` stays as the record of the first trial.

---

## Open Questions {#open-questions}

- **What makes the marks along the shut line.** The two margins are held where they meet at 0.86 of the blink; whether the marks are the two square edges touching, the spline overshooting at the margin's close knots, or the first ring's landing is not known. One thing changed at a time on the shut picture says.

---

## Non-goals {#non-goals}

- **Every lid setting, view and measure in one gate.** That was the bar that blocked B1 through six rounds ([F01]); the rest is deferred by [B09], not dropped.
- **A stand-in for the brow's and cheek's skin.** Throwaway work to judge two views that are judged properly later.
- **Carried regions for the lids, and the mask with a hole.** Tried and failed, as the earlier briefs record.
- **The creatures and Jobs.** B1 is the plain eye on the skull.
- **New photographs under unclear licenses.** The repo is MIT.

---

## Exit {#exit}

**An arc**, `skin-eye-plain`, after `mesh-soften` has landed. Its raw shape, on `scratch/band1`: the discarded brief removed; the band drawn with `soften` at the stated distance and the three unjudged switches settled; the marks along the shut line isolated and the line made clean; the platform's strip brought within its spread; the band's load brought down; the `lid` that matches the photographs found; then the set drawn, the plain eye open, half shut and shut from the three views, every picture looked at by the model, and the report by term. It stops there for the user's word. On it: the eye built into `reels/props/skull.toml` behind its param, both eyes, `notes/skin/eye.md` sections 5, 9, 10 and 12 and B1's row in `notes/skin-run.md` updated with what was deferred and to where, and `./check-looks` green.

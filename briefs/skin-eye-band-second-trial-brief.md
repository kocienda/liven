<!-- tug-brief: 31e75317 -->
# The eye's band, a second trial: from a band that closes to an eye that passes

**Purpose:** B1, the eye built, is still blocked. The first trial of the eye's skin as one band did not pass, and the pictures it handed the user were wrong in ways the model should have seen first. This is the trial that takes the band from where it stands to one the user can pass.

---

## Purpose {#purpose}

The user, 2026-12-13, on the first trial's blink picture, the pupil drawn over the lid: "This is obviously wrong... This is clearly wrong in the most basic way possible. You shouldn't be submitting these to me. You should be able to look at these yourself and understand that they're wrong." And on where the work goes: "We really actually need to get B1 unblocked. Eventually. Let's get there."

The band itself is not in question: it closed the corners that four rounds of skin with a hole in it could not (`briefs/skin-eye-band-trial-brief.md`, [F02] there). What is in question is everything between a band that closes and an eye that reads as an eye from every side, open and shut.

---

## Evidence {#evidence}

All of it is in `scratch/band1/` (git-ignored, in the checkout), its reading in `scratch/band1/readings.md`, and `notes/skin/eye.md` sections 5, 9, 10 and 12.

**[F01] What the first trial left holding.** Nothing shows through the opening from the front, from 35 degrees below or from the outer three-quarter view, at all five settings (0 px). The margin is on the lid's ball within 0.22 mm, by the formula. The fold's edge is within 0.2 mm of where `lid_hood` puts it at a crease of 0.6. The band is 57,825 vertices of the cap's 262,144. **(verified, by pixels and by the formula)**

**[F02] The blink by carried regions cannot work, and the fault is not the engine's.** A carried region turns its strip rigidly about the ball's middle. It cannot unfold the fold, hold the skin's length, or lift the strip's inner edge over the cornea, which stands about 1.1 mm proud of the eyeball with the iris and pupil laid on it: so the shut lid was a dark slab under a ledge, and the pupil was drawn over the lid. With `cornea = 0` the lid cut the pupil; with the pupil's `frame.scale` removed nothing changed. **(verified, by pictures: `out/x-c0.png`, `x-c0-nocornea.png`, `x-c0-noscale.png`)**

**[F03] The lid not shutting at crease 0 was the region's own writing.** A region's flat outline is measured by the surface's scale at its one address, linear in the share along (`SurfaceHeight.flat`, `Loft.flatWays`). The band's knots are 0.8 mm apart by the margin at crease 0, so the scale there is small and the 4 mm `lip` covered the whole region. **(verified, read in the engine; the numbers not printed)**

**[F04] The band written from the lids as they stand shuts.** With the band's formula reading the lid muscles, the margin and every knot measured from it follow the lid, the fold's share is let out as the lid comes down, and the first ring is landed on the eyeball where the lid now is. Half shut and shut, at creases 0.6 and 0, the lid covers the pupil and no eyeball, inside color or slab shows from the front, from below or the outer three-quarter view. The skull's lid caps overlap when shut; the band's two margins meet at 0.86 of the blink and the band turns inside out past it, so it is held there. **(verified, by eye on `out/y-half-sheet.png`, `y-shut-c0.6-sheet.png`, `y-shut-c0-sheet.png`, `w-shut-sheet.png`; no pixel count yet)**

**[F05] That blink costs a load a picture.** The band's formula is sampled once when the movie is read, 256 by 225, about 11 s, all of it in `expand`. A still of any stage of a blink is one load; a blink in a movie would be 11 s a frame. A warm frame with the band kept is 4 to 7 ms. **(verified, `liven timing`, first trial)**

**[F06] What is still wrong, seen in the pictures.**

- In profile and from the inner three-quarter view the band is a mask stood off the face: its border stands 6.5 to 7 mm off the bone with no neighbor's skin drawn, the band's inside color shows under it (78 to 84 px through the opening in profile, 0 to 40 of bone), and there is a spike at its lower outer border where the landed ring jumps between meshes.
- Tone blotches at the fold's outer end at every setting with a fold, a dark dash to the nose's side of the inner corner, and, shut, stray tone marks on a plain disc of skin with no clean line where the lids meet. No cause found.
- From the front the platform's strip is 1.6 to 2.4 mm at a hood of 0.6 (0.5 mm of spread allowed), and 0.85 to 1.6 mm over the lid's outer tenth at a hood of 1 and 1.2, where the two lids' knots are mixed and there should be none.
- At a crease of 0, `lid_hood` does nothing below 1, since its share is of the crease's height.
- The opening is 1.91 iris widths long and 0.91 high with 6% of the iris covered, against the photographs' 2.1, 0.62 and 38%. The height is the skull's own `lid` (at 0.2 it is 0.64 high, 31% covered) and no skin measure; the length does not move.

**(verified, by pixels and by eye, first trial and the pictures of [F04])**

**[F07] What was never measured.** The border's depth over the rim: a mesh of rings in space refuses `cut`, as does a loft bent through parts, so no section was drawn. The under side of the fold from below was seen and not measured. Only the front was set beside photographs: no free photograph from below or at three-quarters was found, and the one free profile shows nothing of the lid at its scale. **(verified, that they are missing)**

**[F08] `land` refused the border on the six bone meshes of the rim.** On six it stands "in the crease of `orbit-bar-1` and `face`, 0.06 px inside `face`'s cover" at every border radius from 1.0 to 1.16; on five, in the crease of `malar-root-1` and `malar-1`. It lands on three (`braincase`, `face`, `malar-1`). Not isolated on a small member. **(verified, the refusals; the cause not)**

**[F09] Three measures are not read.** `lid_crease_in`, `lid_hood_out` and `lid_fold` enter the band's profile nowhere. **(verified, read in `scratch/band1/lets.txt`)**

---

## Decisions {#decisions}

**[B01] The work starts from `scratch/band1` as it stands, with `eblv = 1`.** Nothing of the band is written again from nothing: its knots, its landing and its scripts are carried forward and mended. The carried-region version is kept beside it (`lets.carried.txt`) as the record of what failed.

**[B02] A blink is the band written from the lids as they stand.** Carried regions are dropped for the eye's lids ([F02]). This reverses [B04] of `briefs/skin-eye-band-trial-brief.md`, which said to try carried regions first; they were tried. What the band's formula reads is the lids' muscles, and the fold is the skin's slack, let out as the lid shuts.

**[B03] The model looks at every picture before the user sees any.** Each picture is read and judged as a viewer would judge it: is anything drawn in front of what should cover it, is an inside color where skin should be, is a lid a slab. A fault seen is isolated by changing one thing at a time, and mended or named first in the report. Nothing known to be wrong in a basic way is offered for judgment, and a term's number passing never stands in for its picture.

**[B04] Scratch work lives in `scratch/`, in the checkout.** Never `/tmp`, which a restart wiped mid-trial, and never an arc's folder, which a join clears. The notes cite `scratch/band1/`.

**[B05] The band is judged with its neighbor drawn.** The profile's mask is the band's border standing off bare bone ([F06]). The trial draws a plain stand-in for the skin round the border, a wrap over the bone at the border's own depths, shaded into nothing and claiming nothing of R2's forms, so that the profile and the three-quarter views can be judged at all. How the band truly meets the brow's and cheek's skin stays J1's.

**[B06] The opening's height is settled on the skull's `lid`, and said so.** The photographs' 0.62 is reached by `lid`, not by a skin measure ([F06]). The trial finds the `lid` at which the plain person's opening matches and reports it as a change proposed to the casting; it changes no casting.

**[B07] The bar is the first trial's, with three terms added.** Every term of [B06] of `briefs/skin-eye-band-trial-brief.md` stands, open and shut. Added: at half shut and shut, from every view, the pupil and iris are covered wherever a lid is over them; shut, the lids meet in one clean line from corner to corner; and the three unread measures ([F09]) each move the band where the rule sheet says, or the sheet is changed to say they do not. A failed term is reported as failed. B1 is unblocked by the user's word alone.

**[B08] What the engine lacks is described and not built.** The blink's cost ([F05]), the section that cannot be cut ([F07]) and `land`'s refusal ([F08]) are each isolated on a small member before being called the engine's, and each that is becomes a brief of its own after this trial. The trial itself draws stills.

---

## Open Questions {#open-questions}

- **Where the tone blotches come from.** At the fold's outer end, by the inner corner, and on the shut lid. They may be the band folding close on itself where the two lids' knots are mixed, the sampling of a formula with corners in it, or the engine. Isolating them on a small band is the first thing that would say.
- **What `lid_hood` means with no crease.** A hood over a lid with no crease is the commonest form of the photographs' eye, so it must do something; whether it lowers a fold of its own or the rule sheet's section 5 changes is the trial's to try and the user's to see.
- **Whether a blink in a movie needs the engine.** A cheaper formula (fewer knots, or the fold sampled apart from the rest) may bring a load near a frame's budget, or the engine may need to work a `surface` again in a frame. The trial measures the first before anything is briefed.
- **How the border's depth is read.** With no `cut`, by a ray from the formula to the bone meshes, or by a picture from a view that grazes the rim. Either is the trial's own tooling, in Swift or shell.

---

## Non-goals {#non-goals}

- **B1.** The eye is not built in `reels/props/skull.toml`, the creatures are not drawn and Jobs is not measured.
- **Carried regions for the lids.** Tried and failed for a reason that is their nature ([F02]). Not tried again in another shape.
- **The mask with a hole, in any form.** As the first trial's brief has it.
- **Engine work.** Described for briefs ([B08]), not built here.
- **The brow's and cheek's real skin.** The stand-in of [B05] is a backdrop for judging the band; R2 and J1 own the forms.
- **New photographs under unclear licenses.** The repo is MIT; a view with no free photograph is judged against the rule sheet's figures and said to be so.

---

## Exit {#exit}

**An arc**, `skin-eye-band-second-trial`. Its raw shape, on `scratch/band1`: the blotches isolated on a small band first, since they touch every view; the stand-in neighbor and the border's spike, then the profile and inner three-quarter views looked at; the mixing of the two lids' knots at the outer tenth and the platform's strip; `lid_hood` with no crease and the three unread measures; the `lid` that matches the photographs; the clean line shut, with pixel counts for half shut and shut from all five views; the border's depth read; the cost of a blink with a cheaper formula; then the whole set drawn, every picture looked at by the model, the report by term, `notes/skin/eye.md` sections 5, 9, 10 and 12 and B1's row in `notes/skin-run.md` updated, and what the engine lacks named for briefs. Then it stops for the user's word.

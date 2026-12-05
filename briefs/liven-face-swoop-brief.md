<!-- tug-brief: 68fb3c8c -->
# A face's swoop and shine

**Purpose:** The one shade a Neomod face takes, the swoop, was approved on two faces and typed by hand for each: a path in the frame's pixels for one head at one size and tilt, laid over the finished face. It is to be worked out by the individual's rig from the head it already measures, under the features, in the skin's own shade, with the shine on a hat or hair as one amount.

---

## Purpose {#purpose}

The user's words, from the reviews of the `lighting` spike (`spikes/lighting/`, closed 2026-12-05):

- Of round 1's washes: "It doesn't look like lighting. It looks like a bug … Needs to be quirky/jaunty in some way and not look like a bug or glitch."
- Of the shine: "Just a little quieter. Make this a knob we can tune."
- Of round 3: "For the woman, the `swoop` by itself is best. `swoop_nose` and `split` are too much. I think *plain* `swoop` is the right amount of lighting quirkiness I want for this style."
- And after it: "drop the nose's triangle and the split from the style."

The rule is written in `docs/neomod.md`, "Light", and governed by `briefs/liven-lighting-plan-brief.md`, [O03], [O04] and [O08]: the swoop and the shine, and no other shade on a face, "are to be worked out from the skull's landmarks, the hat's fit line and the hairline, which the individual's rig has, and not typed for each head as the spike typed them."

This is the second of two briefs from the spike's Faked tables. It reads the light of the first, `briefs/liven-scene-light-brief.md`.

---

## Evidence {#evidence}

**[F01] The swoop that was approved is one shape.** A wedge under whatever stands over the forehead, a few pixels deep on the light's side and deepest on the other, its lower edge one slanting sweep, carried round and down the side of the face away from the light to a point at the jaw: one sickle, hard-edged, in one deeper tone of the skin. On Lincoln it is the stovepipe's brim that throws it (`face.liven`, still `swoop`); on the woman, her fringe (`woman.liven`, still `swoop`). **(verified: both stills were drawn and looked at in this session, and approved by the user)**

**[F02] Each was typed for its head.** A `path` in the 900 px frame's own coordinates, for a head drawn at `size = 2600` with `tilt = -4`. Nothing of his carried over to hers but the rule. Neither follows the head if it moves, turns or is drawn at another size. **(verified: the two `d` strings in `face.liven` and `woman.liven`)**

**[F03] It is laid over the finished face, as a veil.** `#5a2e14` at opacity 0.26, clipped to `abe/skull` or `eve/skull`. That gives the skin's deeper tone (`#b98763` on Lincoln's `#d9a47e`) and can only darken, but it darkens a brow, a lid and the hair a little too, and it is drawn after every feature. Round 1's washes over hair turned it paler. **(verified: `[template.shade]` in both movies; the notes' rounds 1 and 2)**

**[F04] The rig already measures what the swoop is cut from.** In `spikes/target-frames/props/individual.toml`: the skull's outline is a function of the head's measures (`fn skull`, line 576) and is a shape with `id = "skull"` (line 2813); a hat sits on a fit line worked out from the skull, `hat_fit` of the way from the brow line up to the crown (lines 158, 1098, 3663); the brow line, the temples, the cheek and the jaw are measures (`brow_y`, `temple`, `cheek`, `cheek_y`, `jaw_w`, `jaw_y`). **(verified by reading those lines, 2026-12-05)**

**[F05] A hairline is a drawing, not a measure.** Each haircut is a silhouette with a hairline of its own (the file's lines 3512 to 3555: "crop: … a square hairline with round corners", "curly: … its edge and its hairline both scalloped"). No number says where the hairline is at a given place across the forehead. **(verified by reading)**

**[F06] So the swoop's upper edge need not be worked out at all.** Drawn on the skull and under the hair and the hat, the swoop is covered above by whatever stands over the forehead, and its upper edge is that thing's own lower edge, brim or fringe, exact for every haircut and hat. Only the lower edge, the outer side and the point at the jaw are the rig's to place. **(inference from [F04] and [F05]; the spike's shapes were drawn over the hair and could not test it)**

**[F07] A wedge that starts thin reads as a hairline.** On the woman the swoop's upper edge ran a few pixels deep under the fringe for its first third and read "as a thicker hairline rather than shade"; an earlier draft left a pale sliver at the hairline until the curve was widened. **(verified: the notes' round 3, and the fix made in this session)**

**[F08] The swoop stayed off the middle of the face, and that is why it did not turn her homely.** Both eyes, the mouth and the blush on the lit cheek are clear of it in the approved stills. Round 5 of the target frames spike had ruled shade off skin because patches on a face made it homely. **(verified on the stills; the round 5 rule is the lighting brief's [F07])**

**[F09] The neck is the one place the two faces differed, and it takes nothing.** Lincoln's beard's shade on the neck was drawn in the group that held the nose's triangle, which is dropped; the approved neck already has a band of its own, so a shade of the light's made three tones. The woman's neck took none. **(verified: `face.liven`'s `nose` group; the notes' rounds 2 and 3)**

**[F10] The shine is a number in one movie's block.** `let SHINE = 0.5` in `face.liven`, read as the opacity of two bands in `black-shine` drawn by hand on the hat's upper left: 0.7 read as two stripes, 0.5 as a glint. The rig's bob already wears the manner's shine at its upper left, drawn long before the spike. **(verified: `face.liven`; the notes' round 3)**

**[F11] The built-in people's skin has no deeper tone of its own.** A body painted through a param shades with a veil of `black` (`docs/neomod.md`, "The palette"), which grays a skin. The swoop's rule is a deeper tone of the skin itself. **(verified by reading)**

**[F12] The individual states no forms, and its head turns three quarters.** A member's forms and `shed_below` shed shapes by drawn height; the individual has none ([F09] of `briefs/liven-individual-up-close-brief.md`). Its head turns three quarters and its body does not (that brief's non-goals). **(read in that brief; not re-verified)**

---

## Decisions {#decisions}

**[B01] The swoop is a part of the individual's rig: one path on the skull.** It is drawn after the skull's skin and before every feature, the hair and the hat, clipped to the skull. So it lies under a brow, a lid, an eye and a mouth and tones none of them, which ends the veil of [F03], and its upper edge is whatever covers it ([F06]). It moves, tilts and scales with the head because it is the head's.

**[B02] Its outline is worked out from the skull and the light, and nothing is typed for a person.** From the skull's outline and the measures of [F04]: it starts at the temple on the light's side at the height of what covers the forehead, sweeps down across the forehead to its deepest at the far temple, follows the skull's far side down, and tapers along the cheek to a point at the jaw. A person changes it only by having a different skull. If a case needs a number the rig lacks, it is added as a measure with a default that changes nobody, as the rig's rule is.

**[B03] It keeps clear of the middle of the face, by rule.** Its inner edge stays outside the far eye, the mouth and the nose at every head the rig can make, the widest and the leanest of its types and a caricature among them ([F08]). Where a head would bring it onto a feature, the swoop gives way, not the feature.

**[B04] It is never thin where it shows.** The wedge has a least depth below what covers it, so it does not read as a second hairline or leave a sliver ([F07]). Where the cover is a fringe whose edge the rig cannot measure ([F05]), the least depth is taken from the lowest place a haircut's hairline can reach, and each haircut and hat is looked at.

**[B05] Its color is the skin's own shade.** The shade function of `briefs/liven-scene-light-brief.md` ([B04] there) on the person's `skin`, never a veil of `black` and never gray on a flesh tone ([F11]). It is one tone, drawn once: never two deep.

**[B06] It takes its side from the light.** It reads the light's direction through the readers of the scene's light brief ([B02] there): the manner's upper left on a panel, the scene's own in a scene. A light from the right draws the same swoop on the other side, by the rig's formulas and not by mirroring the head.

**[B07] Nothing else is drawn on a face.** No nose's triangle, no split, no wash and no amount: the swoop is drawn or it is not. No shade in a socket, under a cheekbone or under a lip. The neck takes no shade of the light's ([F09]). This replaces [B06] of `briefs/liven-individual-up-close-brief.md`, the face's planes for the light to read, which the spike's round 1 drew and the user refused.

**[B08] A hat's and hair's shine read one amount.** The hat gets the manner's pair of bands on the side toward the light, as hair has them, each as a part of the rig and in the `-shine` of its color. Their strength is the light's `shine` ([B10] of the scene's light brief), which a use may give for one head. The default is the strength approved on a black hat, about half.

**[B09] The swoop sheds by size.** Below a drawn height it is not drawn, with the cast shade and the contact shadow, as the manner's "Fine light is shed by size" says. How the individual sheds anything is the open question of [B10] in `briefs/liven-individual-up-close-brief.md` and is settled there, not twice.

**[B10] The approved faces are the test.** Lincoln in the stovepipe and the woman in her bob, drawn by the rig, are set beside the spike's stills `swoop` (and `shine` for the hat's bands alone): the same reading, not the same pixels. Then every haircut, each hat, the bare head, the eight types and a face in `worried`, `laugh` and `asleep`, where a brow rises and a lid comes down over a swoop that must not show through either.

**[B11] What is approved does not change.** The structure of a face, its expressions, the hats' fit and the people's `with`s stand, as [B12] of the individual's brief says. A face changes only by gaining its swoop, and each such change is looked at.

---

## Open Questions {#open-questions}

- **Whether a person on a panel wears the swoop.** The panel's light is the same light, from the upper left, so the rule says yes and [B06] is written that way. But the built-in cast's fifteen people have flat faces and are not to be redrawn, so on a panel an individual would be shaded where they are not. The user has not seen the two side by side.
- **Whether the turned head carries it.** At three quarters ([F12]) the far side of the face is narrower and the swoop's side may be the near one. Both approved faces were front on, tilted 4 degrees. This wants a still before a rule.
- **Whether the built-in people ever take it.** Out of scope here and in the manner ("This changes no drawing"). If they do, they need a skull to cut it from, which their heads do not measure.
- **What covers a bald head.** With no hat and no hair nothing gives the wedge its upper edge ([F06]). The crown's own curve is the likely answer, and nobody has drawn it.

---

## Non-goals {#non-goals}

- **The nose's triangle and the split.** Drawn in the spike and dropped from the style by the user on 2026-12-05. Not options, not stronger settings.
- **A wash at an amount, hard or soft.** Refused in round 1: "It looks like a bug."
- **The face's planes** (sockets, the nose's side, the cheek's hollow, under the lip, under the jaw). [B07].
- **A lamp's light on a face.** A lamp tones planes only.
- **The scene's light itself,** the shade function and the shadow a scene turns off. `briefs/liven-scene-light-brief.md`.
- **The hand, the likenesses, the two new measures and a hat that clips hair.** They stay in `briefs/liven-individual-up-close-brief.md`.
- **Redrawing the built-in cast.**

---

## Exit {#exit}

**A round of the individual's rig,** opened after `briefs/liven-scene-light-brief.md` has landed its first two parts, the light's readers and the shade function, since [B05], [B06] and [B08] read them. The individual lives in `spikes/target-frames/`, so today this is that spike's round on the light and the face, the second of the three its brief lists, drawn and reviewed as its rounds are; if the individual has moved into a cast by then, it is an arc on the member's file.

Its shape: the swoop as a part under the features ([B01]), cut from the skull for the front view ([B02] to [B04]), in the skin's shade and on the light's side ([B05], [B06]); the hat's bands and the one amount ([B08]); then the sheet of [B10], with the first two open questions drawn as stills on it for the user to judge. `briefs/liven-individual-up-close-brief.md` is revised in the same round: its [B06] struck for [B07] here.

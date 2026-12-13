# The eye's skin: rule sheet

Step R1 of `notes/skin-run.md`, written on 2026-12-12 to the template in `notes/skin/README.md`. Nothing is drawn by this step. It is the first rule sheet and the pattern for the other nine.

Lengths are given two ways: in mm on a real adult head, as looked up, and in orbit radii, the skull's own ruler (`qor`; on the plain person 0.1 of the skull's length, 18 mm on a skull 180 mm long). A number with no source beside it in sections 3 and 4 is from the sources of section 11; where a number could not be found, the entry says "not found" and section 11 lists it.

## 1. What it is, and where it ends

The eye's skin is everything between the edges of the two lids and the bony rim of the orbit: the upper lid with its crease and the fold of skin that hangs over it, the hollow or fullness between that fold and the bone above, the lower lid with the bag under it and the groove under the bag, and the two corners. It is the thinnest skin of the face, it has no fat under it on the lids themselves, and it is tied to bone all the way round the rim. So it is a drape hung from a ring of bone onto a ball, and almost every form in it is made by where the drape is tied down and where fat pushes it out.

The eyeball, the iris, the pupil, the third lid and the lids' pale plates are already built (`#muscle-eye`, `#muscle-features` 7) and are not this part's. This part is the skin over and round them.

**Borders.** Each is a line placed from the skull. None is built yet; the eye is the first part, so it sets them and its neighbors take them.

| Border | Where it runs | Placed from | Shared with |
|---|---|---|---|
| Upper | along the orbit's upper rim, from above the inner corner to the rim's outer side | `orS(a, 1.04, h, s)` for `a` from 150 to 30 degrees: the face's own surface one orbit radius and a hair from the orbit's middle, the same line the eye's ring `rgP` stands on | brow (R2) |
| Outer | down the rim's outer side, where the bar behind the orbit stands | `orS(a, 1.04, h, s)` for `a` from 30 to -40; the bar is `zb(s, k)` | brow's temple above the outer corner, cheek below it (R2, R4) |
| Lower | along the rim's lower edge, over the cheekbone's body | `orS(a, 1.04, h, s)` for `a` from -40 to -150; the bone under it is `malar` (`kZa`) | cheek (R4) |
| Inner | up the side of the nose's root, from the lower rim's inner end to above the inner corner | `orS(a, 1.04, h, s)` for `a` from -150 round to 150, held outside the nose's own side wall | nose (R3) |
| The opening | the two lids' free edges, corner to corner | the edges of `lid-upper-$n` and `lid-lower-$n` as they stand, ending at `cnC` and its outer twin | the eyeball; nothing of skin |

`h` on every border is the skin's depth over the rim there (section 3, form 1). The four outer borders together are one closed line round the orbit, a hair outside the bone's rim, so a neighbor meets the eye on bone and never over the hollow.

## 2. Anchors

Everything the part reads. All are in `reels/props/skull.toml` today unless the last column says "to add".

| What | Name in `reels/props/skull.toml` | What the part takes from it |
|---|---|---|
| The orbit's radius | `qor` | the ruler for every length of this part |
| The rim's plane: its middle, the way it faces, up and level in it | `eO`, `en`, `eV`, `eL` | the frame the rim and the borders are written in |
| A point of the rim's plane | `orP(a, r, h, s)` | points inside the opening, behind the rim |
| A point of the face's surface round the orbit | `orS(a, r, h, s)`, `orD(a, r)`, `orV(dv, h, s)` | the borders, and every place the skin lies on bone |
| The ring round the eye, on the rim | `rgP(a, s)`; mesh `eye-ring-$n` | the muscle the skin outside the lids lies on; the borders stand on its line |
| The bone's rim and brow ridge | meshes `orbit`, `orbit-rim`, `orbit-hollow`, `brow`; params `orbit_rim`, `brow`, `orbit_deep` | how far the bone overhangs the eye above, and how deep the socket's hollow is |
| The bar behind the orbit and the cheekbone's body | `zb(s, k)`, mesh `orbit-bar`; `kZa`, `zm(s, k)`, mesh `malar` | the outer and lower borders' bone; the hold at the orbit's outer rim |
| The nose's root | mesh `nasal-bones`; `nzu` and the root's measures (`nose_root_at`, `nose_root_w`) | the inner border, and how high the bridge stands between the eyes, which the inner corner's fold goes by |
| The eyeball: middle, radius, the way it looks | `eC`, `eR`, `eG`, `eGv`, `eGl`; meshes `eyeball-r`, `eyeball-l` | the ball the lids' skin lies on; how far the eye stands forward of the rim |
| The lids' frame | `eK`, `eKv`, `eKl` | the way the lids, the corners and so the skin's opening face |
| The lids' ball | `lR` (upper), `lRl` (lower) | the surface the lid skin rides, a hair outside it |
| Where each lid's edge rests, in degrees about the eye | `lur`, `llr`, with `eyk` (`eye_open`), `eyt` (`eye_tilt`), `eye_roll`, `lsd` | the opening's shape at rest |
| Each lid's turn | `lidU(a, s)`, `lidL(a, s)`, `luA(oc, lp, ob)`, `llA(oc, ob, zy)`; groups `lidcap-u-r`, `lidcap-l-r`, `lidcap-u-l`, `lidcap-l-l` | what carries the lid's skin in a blink (section 8) |
| The lids' plates | meshes `lid-upper-r`, `lid-lower-r`, `lid-upper-l`, `lid-lower-l` | the edge the skin ends on; the skin never stands inside them |
| The lids' soft points | `luP(s)`, `llP(s)`; `er(1)` to `er(4)`; groups `lid-u-r`, `lid-l-r`, `lid-u-l`, `lid-l-l` | where each lid's middle rests and goes |
| The inner corner | `cnI`, `cnD`, `cnC`, `cnR`, `cnL`; mesh `eye-corner-$n` | the corner's place and its pink body, which the inner fold covers by a share |
| The outer corner | **to add**, as `cnO`: `eC + lR * unit(cnL * (0 - cnI) + lqk * eK)`, the inner corner's twin on the outer side | the corner's place, the start of the lines at the outer corner, and the hold to the rim behind it |
| The third lid | meshes `third-lid-$n`, `third-lid-sweep-r`, `third-lid-sweep-l`; `tlA` | a creature's inner corner, which the skin leaves room for |
| The upper lid's lifter | `lpO(s)`; mesh `lid-lifter-$n`; pull `levator_palpebrae` | what makes the crease: the line its sheet reaches the skin on (section 4, line 1) |
| The brow's three points | `brI(s)`, `brM(s)`, `brE(s)`; `er(5)` to `er(10)` | where the fold above the eye is hung from, and what lifts it (section 8) |
| The frowner and the one between the brows | meshes `corrugator-$n`, `procerus` | named for motion only |
| The trial's pieces | `skin-eye-r`, `skin-lid-u-r`, `skin-hold-orbit-r` and their left twins | the first use of an open relief, a carried region with a seam and a held region for this job (section 9); their numbers are not kept |
| Skin's depth over the rim | none; **to add** as `let`s, with one mm written `U / 180` (the trial's `sU` is the skin's own scale and is not this): 7 mm over the orbit, 6.5 under it | the borders' `h` |

## 3. Forms

Thirteen forms. The first eight are everyone's; 9 to 11 are there by a measure; 12 and 13 are creatures'.

**1. The rim's cover.** Skin over the bone's rim, all the way round: the part's outer band and its borders.
- *Under it:* bone, then the eye's ring (`eye-ring-$n`), then a little fat.
- *Where:* on `orS(a, 1.0 to 1.1, h, s)`.
- *Depth:* about 7 mm over the upper rim and 6.5 under the lower on an adult (the looked-up depths already in the method notes). Thinnest at the outer rim, where the skin is held to bone.
- *Meets:* its neighbors on the borders, smoothly; the forms inside it softly.

**2. The upper hollow, or the brow's roll.** The stretch of skin from the upper rim down to the crease. It is one form with two ends of a range: lean, it sinks in under the rim and shows the rim's underside as a hollow; full, it bulges and hangs. It is what `lid_full` sets.
- *Under it:* the thin sheet that closes the orbit (it is fastened to bone right at the rim's edge), and behind that the fat that sits in front of the lifter's sheet. Toward the outer side the fat under the brow adds to it.
- *Where:* from the rim (`orS` at `a` from 30 to 150) down to line 1.
- *Size:* the upper lid's plate is about 10 to 12 mm high at its middle (two cadaver series put it near 11 on European lids and 9 on Japanese ones; read by turning the lid over in East Asian patients it is given as 5 to 8), and about 29 mm long. On a lid with a crease the sheet closing the orbit joins the lifter's sheet a few mm above that plate (one source gives about 4, another 5 to 10), so the fat stays above the crease. On a lid with no crease the join is low, at or below the plate's upper edge by most accounts, about 2 mm above the lid's edge by one, and the fat comes down with it over the plate's front: the whole lid is fuller and thicker to its edge. One study of Japanese lids found the join high after all, with the sheet thin below it and the fat bulging forward and down; the sources do not agree, and the form is the same either way. Fat lies in up to four layers here: under the skin, on the plate, under the ring's muscle, and behind the closing sheet; the layer under the muscle runs up into the fat under the brow.
- *Skin:* about 0.3 mm by the lashes, 0.8 over the plate and 1 to 1.3 just under the brow in one Korean series: it thickens steadily upward, so the step from lid skin to brow skin is real.
- *Meets:* the rim's cover softly; the lid's platform along the crease (line 1), sharply when there is a fold.

**3. The fold over the crease.** The loose skin of form 2 where it drapes over the crease and hides part of the lid below it. Present on most adult lids to some degree.
- *Under it:* nothing but its own doubled skin, and the fat of form 2 behind.
- *Where:* its lower edge runs roughly level, from near the inner corner to past the outer; highest above the lid's high point.
- *Size:* it leaves a strip of lid showing between the lashes and itself, read from the front with the eye open. Measured series put that strip at about 1.5 to 2 mm in men and 3 in women on European faces, 4 in a Malay series and about 2.5 in a Chinese one, each with a spread of 1 to 2 mm. When the fold hangs to the lashes the strip is gone, which is a hooded lid. From the lashes up to the brow's lowest hairs is about 11 to 12 mm in the two Asian series; the figures for European faces disagree too widely to use.
- *Meets:* the platform under it as an overhang, the sharpest line of the part.

**4. The upper lid's platform.** The skin on the lid's plate, from the lashes up to the crease: smooth, tight to the plate, moving with the lid.
- *Under it:* the ring's thin lid part, then the plate (`lid-upper-$n`).
- *Where:* on the lids' ball `lR`, a hair outside it, from the lid's edge up to line 1.
- *Size:* the crease stands about 7 mm above the lashes at the lid's middle on lids that have one, measured on the shut lid: 6 to 7.5 in European series, about 8 in a Malay one, 4 to 6 in East Asian men and 6 to 8 in women by one review. It is highest at the middle on the commonest European shape and nearer the edge at both ends. Seen from the front with the eye open it is shorter, because the plate leans back 40 to 50 degrees: 7 mm on the shut lid shows as about 5.
- *Depth:* under 1 mm of skin, the thinnest of the body; thinnest at the lashes. No fat under it.
- *Meets:* the lid's edge squarely; the fold along the crease.

**5. The lids' edges.** The square rim of each lid where the lashes root: a narrow flat band facing the other lid.
- *Under it:* the plate's own edge.
- *Where:* the free edges of the four lid meshes. At rest the upper edge covers the iris's top (about 3.5 mm above the pupil's middle) and the lower stands at the iris's lower edge (about 5 mm below it); the opening is about 30 mm long and 9 to 11 high (`#muscle-features` 7's research).
- *Size:* the band's width was not found; it is to be read off photographs in B1. About 100 lashes in two or three rows above and 50 below. The opening is highest at the pupil's line and tapers to both corners.
- *Meets:* the eyeball with a thin wet line; the platform at a right angle. The lids lie on the ball at the outer corner and stand off it at the inner, where the tears pool.

**6. The lower lid.** A low, nearly flat strip under the opening, tight to the ball.
- *Under it:* the ring's lid part and a small plate, 4 to 5 mm high. It is much the same on every people.
- *Where:* on `lRl`, from the lower edge down to line 3.
- *Meets:* the bag below it along the lower lid's crease, softly.

**7. The bag under the lower lid.** A soft bulge between the lower lid's crease and the groove on the rim. Flat on a young lean face, never quite absent; it is the fat of the orbit's floor showing through.
- *Under it:* the fat of the orbit's floor, behind the thin sheet that closes the orbit below. Where that sheet and the lid's front are slack the fat comes forward. It lies in three pads, inner, middle and outer, each in a thin wrap of its own, with one of the eyeball's small muscles passing between the inner and the middle. (The upper lid has two, inner and middle; the tear gland takes the outer place.)
- *Where:* between line 3 and line 4, widest under the pupil.
- *Size:* set by `lid_bag`. It shows first under the pupil, because the tie along the rim under it is weakest at its middle.
- *Meets:* the groove under it (line 4) as its lower limit: the bag ends where the skin is tied to bone, which is why it is a bag and not a slope. On a slack face the cheek below bulges too, and the profile runs bag, groove, mound: two swells with the tie between.

**8. The inner corner.** A small rounded lake where the lids meet toward the nose, holding a pink body (`eye-corner-$n`) and beside it a small crescent of membrane, which is all a person has of a third lid.
- *Under it:* the band that fastens both lids' plates to the bone of the inner wall, on the two crests either side of the tear sac's hollow.
- *Where:* at `cnC`. The skin dips in toward the nose's side wall here, the deepest place of the part's outline seen from above.
- *Meets:* the nose along the inner border; the lids' edges as they round into the lake.

**9. The outer corner.** A plain sharp angle where the lids meet. It stands a little higher than the inner: about 2 mm by the usual statement, 1.35 mm on average in one measured series, from 2 below to 4 above. (Our own six people read 4.5 to 7 degrees, outer corner up.)
- *Under it:* a band from both plates to a small bump of bone on the inner side of the orbit's outer wall, 4 to 5 mm behind the rim's edge by one source and about 10 by another, just below the seam between the brow's bone and the cheekbone.
- *Where:* at `cnO` (to add). Because the band goes back inside the rim, the corner sits in a shallow dip between the eyeball and the rim's outer edge.
- *Meets:* the rim's cover across that dip. The skin over the rim's outer edge is held to bone (the skull's `skin_points` already mark "the orbit's outer rim" as held).

**10. The fold over the inner corner** (by `lid_fold`; none on the plain person). Skin of the upper lid that runs down across the inner corner toward the lower lid and covers some of the pink body.
- *What makes it:* skin slack across a low bridge between the eyes, with a fuller ring of muscle and fat round the eye. It is common in small children of every people before the bridge grows, and stays in many adults, most often in East, Southeast, Central and North Asia, among peoples of the Pacific and the Americas, and some of Africa and northern Europe.
- *Its kinds, by where the fold starts:* from the brow; from above the upper lid's plate, running to the lower rim; from the crease itself, the commonest on East Asian lids; and, rarely, from the lower lid's skin running up over the corner. The first three are one fold starting higher or lower, which the crease's own measures already place. The fourth is its own form and is not given a measure (section 12).
- *How common:* in some form on 40 to 90% of East Asian lids by one review, on every baby, and on about 2% of other adults.
- *Size:* by `lid_fold`, our own measure from the method notes: the share of the pink body it covers. One surgeon's rule is the same: a fold that does not hide the pink body is not counted as one.
- *Meets:* the upper lid's fold or crease above, as one line continuing; the lower lid softly.

**11. The upper lid with no crease** (by `lid_crease` at 0). Not a separate form but what forms 2 to 4 become when line 1 is absent: one smooth, full surface from the rim to the lashes, the lashes pointing more downward under its weight. Written as its own entry because it must be drawn on purpose, not arrived at by accident.

**12. A creature's lid, close on the ball** (horse, cow, mouse, dog, cat). Their eye fills its orbit and the skull's brow line lies on the rim's own edge (`brow_out` about 1.1 against a person's 1.41), so there is no stretch between rim and lid for forms 2 and 3. The lid is one short, haired band from the rim straight to its edge, and the opening shows iris from corner to corner. A horse's and a cow's upper lid carries a few wrinkles parallel to its edge when the eye is open; a horse's upper lid is the larger and does most of the moving.

**13. The hollow above a horse's eye.** A pit behind the orbit and above the cheekbone's arch, which holds a pad of fat that is one with the fat behind the eyeball. It is the horse's own, shows as a dimple above and behind the eye, and deepens when the pad is lean. On the skull it lies behind the bar (`orbit-bar`), outside this part's outer border: it is named here and handed to R2, the temple's sheet.

## 4. Creases and lines

**1. The upper lid's crease.** 
- *Runs:* from above the inner corner to above the outer, on the upper lid's ball, at `lid_crease` above the lashes at the lid's middle and falling toward both ends.
- *Made by:* strands of the lifter's sheet that pass forward through the ring and fasten in the skin along the upper edge of the lid's plate. When the lifter pulls, that line of skin is pulled in and up and the skin above it folds over.
- *Depth and sharpness:* a true tuck: with the eye open it is the deepest, sharpest line of the part, hidden under form 3 as far as that hangs. With the eye shut it opens out to a fine line.
- *On everyone?* No. By `lid_crease`: 0 is none. A review gives about half of East Asian adults as having none. Measured series spread widely: every one of 103 Malay adults had a crease on both eyes, 70% of 97 Malaysian Chinese, and other series of East Asian adults run from a quarter to more than four fifths. It is a place in the range either way.
- *Its shapes, as places in the range:* running level with the lid's edge along its whole length and clear of the inner fold (a "parallel" crease); converging on the lid's edge over its inner third (a "tapered" one); highest at the middle and nearer the edge at both ends; rising a little at its outer third. Against an inner fold it runs under the fold's start, on it, or above it.

**2. The fold's edge.** The lower edge of form 3. It is the line seen in a photograph of an open eye, and it is not the crease: the crease is behind it, higher. Where the fold hangs to the lashes this line replaces the lid's edge as the eye's upper outline.

**3. The lower lid's crease.** 
- *Runs:* under the lower lid, roughly level with its edge, about 5 to 7 mm below it at the middle. The one figure read whole is indirect: a surgeon's cut 6 to 7 mm below the edge is said to follow a crease there.
- *Made by:* the lower edge of the small plate, where the lower lid's own retracting sheet joins. No source read says so in as many words.
- *Depth:* faint: a change of slope, the same on everyone, with no measure of its own. A fine line on an older lid is C2's.

**4. The groove under the bag, in two stretches.**
- *Inner stretch (the tear trough):* from the inner corner, down and outward along the rim to under the middle of the pupil, about 20 mm long. Here the ring's muscle rises straight from the bone of the rim, by a short stiff band that starts just under the inner corner's fastening; there is almost no fat under the skin, none under the muscle below the line, and the skin is thin, so it reads as a dark, sunk line even on a young face. It is where the lid's loose tissue meets the cheek's denser tissue.
- *Outer stretch (the lid's meeting with the cheek):* on from there along the rim to its outer side. Here the muscle is tied to the rim by a longer band that stretches, most at its middle, and ends in a thickening at the rim's outer side; so this stretch is faint in youth and deepens later, as the cheek drops and the tie does not.
- *Where on the bone:* on or just under the lower rim, 2 to 3 mm below its edge by one review: on `orS(a, 1.0 to 1.1, …)` for `a` from about -150 to -40. It is this part's lower border, which is why the border is placed there.
- *By measure:* `lid_groove`. The inner stretch is there on everyone a little; deepening with age is C2's.

**5. The lines at the outer corner** (crow's feet). Not there at rest on the plain person. They fan from `cnO` over the rim's outer side, square to the ring's fibers, when the ring's outer part pulls. Marked for **M3** (under a pull) and **C2** (held at rest by age).

**6. The lines under the lower lid.** Fine level lines across form 6 and 7 when the cheek pushes up in a smile. **M3**, and **C2**.

**7. The hooding at the outer side.** With age the fold of form 3 lengthens most at its outer end and can run past the outer corner. It is `lid_hood` with a lean toward the outer side; the age that adds it is **C2**, the form is here.

## 5. Measures

The eye already has its measures of shape and place from the bone and muscle stages. They are carried, not renamed, and the skin reads them; it writes none of them again.

**Carried, set by earlier stages** (`reels/props/skull.toml`, plain person's value in brackets): `lid` (0.36), `lid_low` (0.42), `eye_open` (0.88), `eye_tilt` (5), `eye_roll` (0), `eye_len` (0.95), `lid_peak` (12), `eye_corner` (0.14), `eye_size` (0.7), `iris` (0.46), `eye_up` (0), `eye_apart` (0), `eye_proud` (0), `third_lid` (0); and the bone's `orbit`, `orbit_turn`, `orbit_deep`, `orbit_rim`, `brow`. From the head, a person's own: `own_lid`, `own_lid_low`, `own_eye_open`, `own_eye_roll`, `own_eye_size`, `own_iris`, `own_eye_up`.

**The skin's own.** Three were named by the method notes (`lid_full`, `lid_crease`, `lid_fold`) and keep their names. Five are new. Heights are in iris widths, because the iris is close to one size in everyone (about 12 mm) and is the ruler the people's eyes were already measured by.

| Measure | What it changes | Range | Plain person | Moves |
|---|---|---|---|---|
| `lid_full` | the fat between the upper rim and the crease: from a sunk hollow that shows the rim's underside, through level, to a full roll | 0 to 1 | 0.4 | form 2; form 3's thickness; how far a lid with no crease stands out |
| `lid_crease` | the crease's height above the lashes at the lid's middle, in iris widths. 0 is no crease (form 11) | 0 to 1 | 0.6 (about 7 mm) | line 1, forms 3 and 4 |
| `lid_crease_in` | where the crease goes at its inner end: -1 runs down into the lid's edge before the corner, 0 meets the corner, 1 stays level above it | -1 to 1 | 0 | line 1's inner third |
| `lid_hood` | how far the fold hangs below the crease, as a share of the crease's height seen from the front with the eye open: 0 no fold, the crease bare; 1 the fold at the lashes | 0 to 1.2 | 0.6 (a strip of about 2 mm showing of the 5 a crease at 7 mm shows from the front) | form 3, line 2 |
| `lid_hood_out` | the fold's lean: how much farther it hangs at its outer end than its inner | -0.5 to 1 | 0.1 | form 3, line 7 |
| `lid_fold` | the fold over the inner corner: the share of the corner's pink body it covers | 0 to 1 | 0 | form 10 |
| `lid_bag` | the bulge under the lower lid | 0 to 1 | 0.15 | form 7 |
| `lid_groove` | the groove under the bag: depth of the inner stretch, with the outer stretch following at half | 0 to 1 | 0.25 | line 4 |

Types as places in the range, as examples only:

- *A creased ("double") lid, plain:* `lid_crease` 0.6, `lid_hood` 0.6.
- *A hooded lid:* `lid_hood` 1 or more, with `lid_full` 0.6 and up; often `lid_hood_out` high.
- *A lid with no crease ("single"):* `lid_crease` 0, `lid_full` 0.7 to 1; often with `lid_fold` above 0.3.
- *A low, tapered crease:* `lid_crease` 0.25, `lid_crease_in` -1.
- *Deep-set:* not a skin measure. It is the bone's `brow` and `orbit_rim` high with `eye_proud` low; the skin then shows as `lid_full` low because the same fat has farther to span.
- *A high bare crease, the lid's whole platform showing:* `lid_crease` 0.8, `lid_hood` 0.2, `lid_full` 0.1.

No measure here is a mark of a people, an age or an illness by itself: each is continuous and any person takes any amount of each.

## 6. Across the creatures

The castings are the templates of `reels/skull-castings.liven`. "Looked up" facts are from section 11; the rest is what the casting already holds.

| Creature | What the part is | Measures and values | Forms a person does not have |
|---|---|---|---|
| Person | all of sections 3 and 4 | the plain values of section 5 | none |
| Horse | a very large eye on the side of the head, the iris filling the opening; a short haired lid close on the ball (form 12), the upper lid larger and the one that moves; prominent lashes on the upper lid and none below, only fine hairs by the lower lid's front edge; a few long feeler hairs above the upper lid's inner end and a row under the lower lid; a third lid at the inner corner | `lid_crease` 0, `lid_hood` 0, `lid_full` 0.5, `lid_fold` 0, `lid_bag` 0, `lid_groove` 0.1; the casting's `lid` 0.5, `lid_peak` 0, `iris` 0.97, `brow_out` 1.15 | the wrinkles along the upper lid (form 12); the hollow above the eye (form 13, handed to R2); the feeler hairs (H5) |
| Cow | as the horse, the ball a little more prominent; lashes on both lids, in two or three rows, fewer below (one small study) | as the horse; `lid_full` 0.6 | the upper lid's wrinkles |
| Mouse | a dark bead standing proud of a shallow orbit, with the lens taking up most of the ball; lids a thin haired rim tight round it, with a plate and its glands inside as a person's have; a group of feeler hairs above the eye, as rodents have. Nothing on the opening's size or shape was found in two rounds of searching | `lid_crease` 0, `lid_hood` 0, `lid_full` 0.2, all the lower measures 0; the casting's `eye_size` 0.85, `lid` 0.6, `eye_corner` 0 | none; it has the fewest forms of any |
| Dog | a brown iris nearly filling an almond opening, a little white at the corners; lashes in two or more rows on the upper lid and none on the lower; a third lid that does not usually show at rest; a muscle at the eye's inner side that raises the brow's inner end hard, which a wolf has only as a few strands, and which makes the eye look larger; another that draws the outer corner back toward the ear | `lid_crease` 0, `lid_hood` 0.2, `lid_full` 0.5, `lid_bag` 0, `lid_groove` 0.15; the casting's `lid` 0.5, `lid_peak` 4, `third_lid` 0.12, `brow_round` 50 | a loose lower lid that can hang and show its lining in a heavy-faced dog: named, not built until a casting asks for it |
| Cat | a large forward eye, the iris filling a rounder opening; no true lashes on either lid, the first row of fur doing their work; a third lid at the inner corner; a dark line of bare skin round the lids' edges | `lid_crease` 0, `lid_hood` 0, `lid_full` 0.3, lower measures 0; the casting's `eye_size` 0.8, `iris` 0.92, `lid` 0.5 | the dark rim (C3, as paint on form 5) |

What carries across unchanged: the borders (the same `orS` ring on every skull), forms 1, 5, 6 and 8, and the motion of section 8. What a creature turns off is the stretch between rim and lid (forms 2 to 4), because its eye fills its orbit. That is one rule with the measures at other values, not a second rule.

## 7. Reading a person from photographs

The iris is the ruler: every height is read as a share of the iris's width in the same picture. Views: F is a level front with the eyes open at rest and looking at the lens; P is a true profile.

| Measure | View | Ruled between | Written as | Spoiled by |
|---|---|---|---|---|
| `lid_crease` | F for whether it is there; a picture with the eyes lowered or shut for its height | the lashes' line and the crease, above the pupil | height over iris width | an open eye with a fold over it hides the crease: never read it from the fold's edge. Make-up drawn in the crease |
| `lid_hood` | F | the lashes' line and the fold's lower edge, above the pupil: the strip of lid that shows | 1 minus (strip over the crease's height as the front shows it, which is about 0.7 of its height on the shut lid) | raised brows (they lift the fold: read with the brow at rest); a head tipped back, which shows more lid |
| `lid_hood_out` | F | the same strip above the iris's inner edge and above its outer edge | (inner strip minus outer strip) over iris width | a turned head |
| `lid_full` | P first, then F under side light | in P, how far the skin between rim and crease stands behind or before the straight line from the brow's front to the lid's edge; in F, whether the rim's underside throws a shadow | depth over iris width, set against the range's ends | flat front light hides it entirely; a brow held up empties it |
| `lid_crease_in` | F | the crease's height above the lashes at a quarter of the opening from the inner corner, against its height at the middle | the ratio | an inner fold over it |
| `lid_fold` | F | the pink body's width, and how much of it the fold covers | covered share | a head turned even a little toward that eye; small pictures |
| `lid_bag` | P, or F under top light | how far the bulge stands before the line from the lower lid's edge to the groove | depth over iris width | a smile (the cheek pushes up and fills it); tiredness on the day; a low camera |
| `lid_groove` | F under top light, three-quarter | the groove's shadow from the inner corner: its length toward the pupil's line, and how dark | length over the opening's length; depth by eye against the range's ends | flat light; retouching; a smile |

What spoils every reading: a lens too near (under about 1.5 m the nearer forms swell), a head turned more than about 5 degrees for a front row, any expression, and retouching. A measure that no picture shows cleanly is left at the plain value and the table says "blank", as Monroe's eye tilt was.

**The rows B1 rules on Jobs.** Already taken and carried: the opening's height over iris width, the upper lid's share of it, and the corners' tilt (4.5 degrees on photographs, drawn 4.9). New in B1, each from his two CC BY 2.0 pictures or better ones found for the step: the strip of upper lid showing over iris width; the fold's lean; the crease's height, if a picture with lowered eyes is found; the inner corner's fold (expected 0); the bag's depth and the groove's length. Each ruled row within 5% of the photograph, and where a row is a judgment against the range's ends (`lid_full`, `lid_groove`'s depth) the sheet says so and shows the photograph's shadow beside the drawing's.

## 8. Motion

Built in M2 and M3. Written now so the build leaves the right things free.

| Muscle or pull | Moves | How | Must stay whole |
|---|---|---|---|
| The ring's lid part, `orbicularis_oculi` (a blink) | the upper lid's platform, edge and crease down; the lower lid a little up | the platform's skin goes with the lid's part (`lidcap-u-$n`, by `lidU` and `luA`); the crease unfolds as it goes and the fold above is drawn out flat, so a shut eye is one smooth curve from brow to lashes with a fine line where the crease was | the lid shuts fully, edge to edge, corner to corner; no gap at either corner; the fold never crosses the lower lid |
| The upper lid's lifter, `levator_palpebrae` | the upper lid up, and the crease in and up with it | the crease deepens and the fold over it thickens; the strip of lid showing gets shorter, not longer | the crease stays one line; the fold does not ride up over the rim |
| The ring's outer part, `orbicularis_orbital` (a squint) | the lower lid up nearly half way, the upper down a little, the brow's outer end down | the bag is squeezed up into a roll under the lower lid; the lines at the outer corner appear (line 5, M3) | the outer corner stays a point |
| The cheek's lifter, `zygomatic` (a smile) | the lower lid up by the cheek under it | the groove fills and the bag bunches; fine lines under the lid (line 6, M3) | the lower border moves with the cheek, with no step |
| The forehead's lifter, `frontalis` and its inner and outer parts | the brow's points up, and the fold with them | the fold is hung from the brow: lifting the brow draws the fold up and shows more lid; an inner or outer lift does it at that end only | the upper border goes with the brow's skin; the crease does not move |
| The frowner, `corrugator`, and `procerus` | the brow's inner end in and down | the fold's inner end hangs lower and thickens; the inner corner's fold, where there is one, deepens | the inner corner |
| The eyeball's turn, `look_up`, `look_side` | nothing of skin but the upper lid, which follows the eye down and up | when the eye looks down the lid follows and the crease opens out, which is why the crease is read off such a picture | the lid's edge stays on the ball |
| A creature's third lid, `nictitans` | nothing of skin | the skin leaves the inner corner open enough for it to pass | the inner corner |

Held and free, as the skull's own `skin_points` already say: the orbit's outer rim is held to bone; the brow's three points are held loosely; the four lid edges are free. This part adds: held along the groove (line 4), hardest at its inner stretch; held along the crease to the lifter, not to bone.

## 9. Means

**The means below are set aside, 2026-12-12, on the user's word after the hood trial's fourth round failed.** Every trial built the eye as skin stood off the skull with a hole cut in it and the lids as plates behind the hole, and every one could be seen past from the side. The means now is one band of skin built outward from the lid's edge: its first ring the margin, a loop on the lid's ball along both lids' edges; its last ring the border, on the orbital rim at the looked-up depths; and between them a profile on each line from margin to border (platform, crease, fold and the skin under the brow above; lower lid, bag, groove and the cheek's edge below) that the measures of section 5 shape. Both lids are part of the band; the skull's lid caps are not drawn under skin, and their parts carry the band's inner strips in a blink. The fold is the surface doubling back, and no relief. The engine cannot draw such a surface yet: `briefs/skin-rings-in-space-brief.md` adds it, and `briefs/skin-eye-band-trial-brief.md` is the trial that must pass on the user's word before B1. What follows is kept as the record of what was tried, and is rewritten to the band when the trial shows its profile.

How each form is made. A ring of a loft is an ellipse (`size = [w, h]`), so the detail of this part is carried by reliefs and regions on a plain host, not by the rings. The means below were tried twice on 2026-12-12 on scratch members in `/tmp` (one eye on an egg, nothing in the tree): a first trial of the upper lid alone, and a second of the whole eye, both lids, the crease, the fold, the bag, the groove and the inner fold, drawn from the front, from below, at three-quarters and in profile, open, half shut and shut, and timed. What they found is written in. Two means wait on the engine, and each has a brief.

- **The host.** One loft a side, `eye-skin-$n`, in the head's still part: a rounded body with an upright axis (along `eKv`) standing behind the eye, its front face the skin and its back taken off by a `cut`. Its rings' sizes give the profile from brow to cheek, and its axis may bend. The eye's part of it is a patch on its side at an address of real width, never at a pole. It lies on the bone at the looked-up depth along the border, and runs a little past the border as a skirt, so that a neighbor can cross it and be shaded into it by `into` and `meld` (J1 proves this). A shallow dish about the gaze, which this sheet first proposed, is dropped: it would put the opening at a pole, where a relief cannot be addressed.
- **Written open.** The host is written with the eye open at rest, the pose people are measured in, and a blink carries the upper lid down. The trial showed why: a region carried toward skin that stays put crushes the skin between, the reliefs in it break up, and the surface turns inside out in spots. Carried away from it, the skin between stretches cleanly.
- **The opening.** An open relief (`open = true`, with a `rim`) over a closed region written `through` points that are formulas of the lids' own edges and the two corners. The lid plates and the eyeball show through it.
- **The upper lid's platform and the lower lid.** *The upper lid is the skull's own lid cap, painted skin and seen through the opening; the user's call, 2026-12-12. What follows is the earlier means, kept for the lower lid, which is still untried both ways.* Carried regions (`kind = "region"`) with `carrier = "lidcap-u-$n"` and `"lidcap-l-$n"`, both with `seam` the opening's relief. In the second trial the upper region turned 26 degrees down and the lower 5 up about the ball's middle shut an almond opening edge to edge, with no tear, from every view. Two specks of the host's inside color stayed at the opening's two ends through the blink, and one at the middle when shut, each under a fifth of a px of the member's own size; wider regions did not close them. The lashes' line lies over all three. B1 closes them or says so.
- **The crease (line 1), the lower crease (line 3), the groove (line 4).** Each a relief written as an open line with a `width` and a negative `rise`, its points formulas of the measures. The crease's `frame.rise` eases it out as the lid shuts.
- **The fold over the crease (form 3) up to about half of `lid_hood`, the upper hollow or roll (form 2), the bag (form 7).** Reliefs over regions, with a signed `rise` from the measure and `swell`s for where each is fullest. The fold has `edge = "round"` on its lower side and a `frame.rise` that flattens it as the lid shuts. In both trials a fold and a crease written so read as a lid's from the front and from three-quarters, and went flat with the blink. Without the `frame.rise` the fold rides the lid down whole and stands on the shut lid as a lump, so the reliefs must move. The bag read from the front and three-quarters as a soft swell with the groove under it.
- **The heavy fold, `lid_hood` past about a half.** A relief cannot do it: its rise is along the surface's own normal, so it has a slope where a hood has a lip. Drawn at full rise the lid's platform still showed under it from the front, and from below it showed nothing. A short loft laid along the fold, a roll, was the next thing tried, and it is not the means. The first scratch roll was judged a hood on one small drawing and should not have been. Built as a fixture (`Tests/LivenKitTests/Fixtures/hood/`, 7 by 9 px on a 48 px ball, shaded `into` the skin, in a part that follows the lid) it is a thin fold from the front, unseen from below and a bump in profile. A second scratch trial, 2026-12-12, found three things. Set lower and made larger (18 px tall, 13 deep, its lower edge 7 px below the opening's upper edge), the roll does read as a hooded eye from the front: it hides the lid whole and cuts the top of the opening. In profile the same roll is a sausage standing off the skin, since a ring is an ellipse and bulges above as much as below, where a hood is flush with the brow above and has a lip only below. And nothing shades the lid under it: a mesh casts no shade on its host, so the only dark is the roll's own under side. Both trials were on a bare egg, with no socket and no brow for a fold to hang from. A third scratch trial, the same day, on a copy of the skull itself (`eye_bare = 1`, its own eyeball and lid caps, the caps painted skin), found the means, and it is no roll and nothing new of the engine. **The fold is the skin's own edge.** A patch of skin stood off the bone (7 mm ahead of the upper rim, fuller under the brow than at the eye's level) with the eye's opening cut through it as an open relief with a `rim`: the opening's upper edge hangs in front of the lid cap, which lies 2 to 5 mm behind it on the ball. `lid_hood` is how low that edge is written: 9 mm above the eye's middle leaves the lid's platform showing with the edge as its crease, 5.5 leaves a 2 mm strip, 3.5 puts the edge at the lashes and 2.5 below them. Drawn at those four, open and shut, from the front, from 35 degrees below, at three-quarters and in profile: from the front the skin hides the lid and its under edge draws as one dark line; from below the edge's under side shows as a band a tone deeper with the lid going up under it; in profile the skin is flush with the brow and the lid is tucked under it; shut, the lid cap slides down under the edge and the edge stays. No roll, no `into`, no carried region and no moving relief was needed for it. What it leaves open: the trial's lids were the skull's caps and not carried regions of the host, so the upper lid's means above are in question (section 12); the patch was a scratch surface that crossed the nose's bone and showed the lower lid's cap past the opening's outer end. Set beside four photographs (section 11) at the same scale, by the iris: on a lid with no crease the photograph's opening is 2.1 iris widths long and 0.62 high at the iris with 38% of the iris covered from above; the trial's is 2.0 long, and 0.52 high with 33% covered at 2.5 mm, 0.59 high with 26% covered at 3.5. So the means reaches the photograph's figures within the range of its one number, and is not yet fitted to them. In profile, against a hooded lid photographed square from the side, the brow's overhang, the shade under it, the edge running down and back to the outer corner and the eye as a small wedge under it are all there. What the photographs show and the trial does not: the fold's edge is soft and rolled, where the trial's is a hard dark line; it runs on past the outer corner and at the inner corner turns down over the pink body, where the trial's stops at both corners with a dark notch at the outer and the pink body bare at the inner; the lid's platform, where it shows, is lit skin, where the trial's is a dark band; and the lower lid has a lit flat margin the trial lacks. Each is B1's to draw, and none was seen to need the engine changed: a `round` edge and a `lip` on the opening are the rolled edge, untried.
- **The inner corner's fold (form 10).** The opening's own outline, drawn in at its inner end by `lid_fold` so that the pink body is covered, with a low ridge of relief along the new edge. A ridge alone, tried at 3.5 px, hardly read and covers nothing.
- **No shell.** A shell's rise cannot move in time, and a shell stays where the written surface put it when a relief under it moves. The fold is a relief for that reason.
- **No pads as meshes.** The fat here is thin and is shown by reliefs; a separate mesh under the skin would be the envelope method again. The hood is the host's own edge and no mesh.
- **One host for the eye alone.** The trial's host with five reliefs, drawn close (the member at 6.7 times its written size), took 258,948 of the 262,144 vertices a relieved loft may have. The eye's host carries the eye's reliefs and no neighbor's.
- **Borders.** The host's skirt, on bone, as above.

**Engine gaps, each with a brief.** The first two briefs have landed, 2026-12-12. The first gap is closed. The second brief's engine work landed and did not give a hood. A third gap was found the same day, a relief's edges drawn ragged (`briefs/skin-relief-edges-brief.md`), and its arc landed the same day (`8700e83a`). No engine gap is open.

1. *A blink is slow.* A frame in which only the lids' carriers move paints in 4 to 12 ms. With the crease's and the fold's `frame.rise` moving it takes 300 to 560 ms. The rise itself is cheap (15 to 50 ms on a host with no opening and no regions); the opening adds about 90 ms and the carried regions 250 to 400 more, and one moving relief costs what two cost. `briefs/skin-blink-cost-brief.md`. *Closed:* its fixture's blink frames now paint in 16 to 25 ms (`Tests/LivenKitTests/Fixtures/blink/blink.liven`, `liven timing`).
2. *A hood cannot overhang.* A mesh is not shaded `into` a host that carries regions, and `into` names a mesh of its own part only, so the roll can neither join the skin nor ride the lid. `briefs/skin-hood-roll-brief.md`. *Landed:* both refusals are lifted and the join is sound. The hood itself is not drawn; see the heavy fold above.

**The gaps this sheet named before, and where each stands:**

1. *A shell that must unfold in a blink.* Cleared: no shell is used.
2. *A host on a dish.* Cleared: the host is a cut body with an upright axis.
3. *An overhang.* Judged, and it is a gap: gap 2 above.

**Seen in the trials and not a gap:**

- Where the crease runs under a tall fold, the line between two tones along it is ragged. It is there at every size tried and is worst at `lid_hood` 1 as a relief, which the roll replaces. B1 looks at it again on the real host.
- Under an orthographic camera, a member drawn past about eight times its written size loses whatever of it stands more than about 700 px toward the viewer: the skin went and the eyeball showed alone. A head is not drawn at that scale; it is noted in case a close-up is.
- Three-quarter views showed the host's inside color beside the eyeball at the outer corner, because the scratch ball was smaller than its socket. The skull's eyeball and corner meshes fill that place.

**What the trials did not show:** a real skull under the host, the host lying on bone within 1 mm at the border, the opening written `through` points that are formulas of the skull's own lid edges, a creature's values, or a bend in the host's axis. They were crude eyes on an egg; they prove which means run and which do not, not that the eye reads.


## 10. The build's sheets and bar

Beyond the build step's shape in `notes/skin-run.md`:

- **Views.** Front first and largest: one eye at 600 px across the opening, on the skull with its ring, lids and brow muscles showing round it, then both eyes with the nose's root between. Then three-quarter, profile, and from above (the view that shows the inner corner's dip and how far the ball stands before the rim). Each also with the eye shut, so the crease and the fold are seen unfolded.
- **The variants sheet.** Each of the eight measures low and high alone. Then the six places in the range of section 5 by name. Then two pairs that must not be confused: a fold from `lid_hood` against one from `lid_full`, and no crease against a crease wholly hidden.
- **The test from the front.** With the bone and muscle round it and nothing else of the face, a person shown the sheet says "an eye" and can say which of two neighbors is hooded, which has no crease and which has bags, with no caption. A lid that reads as a visor, a goggle or a hole in a mask fails, whatever its numbers.
- **Numbers.** The skin over the rim within 1 mm of 7 mm above and 6.5 below, read by a `cut`. The crease's height and the strip showing, on the plain person, within 5% of the values of section 5. No lid plate or eyeball outside the skin anywhere but the opening, by pixel. Jobs's rows within 5%. `./check-looks` unchanged.
- **The creatures.** Each of the five with its own values from section 6, close up, beside the same eye with the person's values, so that it is seen that the measures and not a second rule make the difference.
- **The first hour.** B1 does not start until a hood trial has passed. The trial is on the skull's own orbit and brow, at `lid_hood` 0.6, 1 and 1.2, open and shut, from the front, from below, three-quarters and in profile, each view drawn alone and large and set beside a measured photograph. It passes when the fold hides the lid from the front, shows an under side from below and is flush with the brow in profile. What it cannot do with the engine as it stands is a brief; nothing is briefed before it is drawn. Then the heavy hood is drawn first in B1 by the means the trial settled, and a blink is timed. The close says whether both held. *The trial, 2026-12-12:* three of its four terms passed by eye on a scratch copy of the skull (section 9, the heavy fold), with the engine as it stands and no brief called for. The fourth, the photograph beside it, was done the same day against four photographs (section 11), and the differences are listed in section 9: the fold's means holds, and its corners, its rolled edge, the lit platform and the lower lid's margin are not drawn. *The round after, the same day, asked for by the user to prove the rolled edge and the two corners, failed, and the user said so on sight.* On the same scratch patch, a cylinder of skin stood off the bone, the opening was reshaped with a tail past the outer corner and a turn down over the inner, and the roll was a crescent of raised relief over the upper edge. From the front it read as a fold over the eye, but the skull's lid cap showed as a strip that ends halfway across the iris, because the opening was drawn by hand and the cap's edge is an arc of its own. Three-quarters it was plainly wrong: the patch stands about 10 mm off the eye at the inner corner, so the view runs in under the fold to bare bone; the edges of the opening and of the roll's tones were ragged; and the patch's shade crossed the nose's bone as a dark band. The ragged edges were not explained: the host stood at 210,000 to 255,000 vertices against the engine's cap of 262,144, and they stayed at the smaller count. So the trial has not passed, nothing here shows that the engine needs no change, and B1 does not start. What the next trial must have: a skin that follows the bone and the eye, as the wrapped skin does, never a cylinder; the opening's upper edge worked from the lid cap's own arc; and the ragged edges isolated on a small member, where they are either the scratch patch's or a brief. *Isolated, the same day:* they are the engine's. On a plain egg, one relief with a `taper` edge has a tone edge drawn in stair steps several px deep at any size, a hole changes its outline where a second relief lies over its edge, and a `round` edge takes its host to the vertex cap at every size. The brief is `briefs/skin-relief-edges-brief.md`. *Mended, the same day* (`8700e83a`): a taper fall's tone edges draw as one curve at 900 and 3,000 px (`ReliefEdgeTests`), proven on the egg and not yet on a host that is melded or joined; the hole's bump was the scratch member's eyeball standing through skin sunk 3 px, so a lid cap 2 to 5 mm behind a sunk opening can show through the same way; toned art over a taper fall keeps the old steps, a named follow-on of the engine. The trial is run again under the four terms below, and B1 builds nothing until it passes on the user's word. *The third round, 2026-12-12, failed, and B1 is blocked on the engine.* Built on a scratch skull in `/tmp/hood3` under the four rules below: the skin a wrap over the bone, the lid caps, the eyeball and the pink body (64 around, 32 stations, bridge 8 mm); the opening an open relief written `through` 19 points that are formulas of the two lid caps' edges, set off by one number; the fold a raised `taper` relief (3 mm over a 7 mm lip) with pointed tails; every view alone with no `--scale`. By term: (1) **fail**: from below the fold's under side, which is the opening's `rim` wall, is drawn in pieces with gaps; from the front the same wall shows as slabs at the fold's two ends; flush with the brow in profile held by eye at one setting. (2) **not passed**: from the front a wedge of bone showed at the inner corner, because the lid caps end about 3 mm apart short of the corner and the opening ran past them; ending the opening at 0.85 of the caps' length closed it from the front and from the inner three-quarter view by eye; the outer three-quarter view and the view from below were not read by pixels. (3) **not judged**: the strip was not measured, since the wall's pieces lie over it. (4) **fail**: the fold's outer tail is drawn in stair steps on the wrapped host, with no `meld`, no `into` and no toned art in it, and the same pointed relief on the plain egg has a polygonal tone edge 2 to 3 px off a curve. (5) **pass at the size drawn**: the host is about 102,000 vertices (grid 398 by 245, step 8) at 1,600 px; with a 3 mm rise over a 3 mm lip it stood at the cap at every size. One rule was not kept: the bone is wrapped at 2.5 mm, not the looked-up 6.5 to 7, because at the full depth the wrap bridged over the inner corner and the opening ran to bone; the depth over the rims is still to be added and measured. The full set of settings, the shut pose and the photographs beside them were not drawn, since the under side fails at the first setting. Isolated: on the relief edges egg with nothing changed but the opening's `rim` made 4, the wall is drawn from one corner to a little past the middle of the upper edge and stops, with a line through it at the relief's own `around`. That and the pointed relief's edge are the engine's: `briefs/skin-relief-wall-brief.md`. The trial runs again when its arc lands. *The fourth round, 2026-12-12, failed, on the scratch model and its means and not on the engine, and the user said on sight that it looks bad.* Both arcs had landed (`e92e6b35`, the wall; `1c633283`, a wrap's lofted sources read smooth). Built in `/tmp/hood4` from the third round's scratch with one key added, `hollow` on the host; all ten wrapped sources are lofts. Drawn at the strip set to 2, 0 and -1 mm (`lid_hood` 0.6, 1 and 1.2), open and shut, from the front, from 35 degrees below, at three-quarters from both sides and in profile, each alone at 1,600 by 1,200 with no `--scale`, 17.6 px to the mm. By term: (1) **fail**, read by pixels against the same view with the opening closed. With the bone wrapped at 2.5 mm, bone shows through the opening at the inner corner from the outer three-quarter view (about 9,100 px) and from below (about 1,100 px), and the background shows through at the outer corner from the inner three-quarter view (about 440 px); from the front nothing shows. The skin's edge at the inner corner stands 7.6 mm ahead of the pink body, by its shift between the front and the three-quarter view. Neither the bridge (8, 4, 2, 0 mm), nor closer sampling (128 by 64, 256 by 96), nor a deeper wall (9 and 13 mm) moved it; the depth does: 16,800 px at 7 and 6.5 mm, 13,700 at 4.5, 5,100 at 1, and 865 with the skin at no depth at all. Moving the host's axis toward the temple brought it to 0 only by covering the pink body, which changes the eye and is not a mend. (2) **fail at 2 mm, pass at 0 and -1**: at 2 mm the strip of lid reads 1.7 to 2.3 mm across the eye and 2.9 mm in its outer 40 px, where the two caps' ends stand apart; at 0 mm slivers of at most 0.4 mm show; at -1 mm none. (3) **fail**: the fold's tone edges no longer step, and its inner end draws as a clean point, but its outer end is a cluster of flat pieces: the opening's outline closes there with a straight edge about 3 mm long between the two caps' ends, its wall shows from the front as a square slab in two tones, and the fold's tip past it carries specks of 2 to 4 px. The slab is the scratch outline's; the specks were not isolated. (4) **pass**. The trial's own bar: from below the under side is one whole band at every setting, open and shut, with no gap and no slab, a tone deeper than the skin throughout with `hollow` (without it the half toward the light is painted as lit skin, as the reference says), its tone stepping two to three times along it; in profile the skin runs from the brow in to a hollow and out to the fold's lip, which was not measured; shut, the cap slides down under the edge and the edge stays. The depths, read on a section through the eye's middle: 2.4 to 2.6 mm at the trial's setting; at the looked-up setting 6.7 to 7.2 mm over the upper rim and 6.6 to 7.0 over the lower, within the 1 mm asked, but the skin then stands 4 to 6 mm off the lids all round the opening and bone shows from the front as well (549 px). The orbit's opening is about 40 mm wide and the eye's about 28, so skin stood 7 mm off the rim all round reaches in past both corners: a single depth for the bone cannot be both the looked-up depth at the rims and the lids' at the corners. The host is 204,646 vertices of the 262,144 allowed (grid 570 by 339, step 16); the load is 420 ms cold. Against the photographs' figures (section 9: 2.1 iris widths long, 0.62 high, 38% of the iris covered from above): the trial's opening is 2.2 long, and 0.84 high with 10% covered at 2 and 0 mm, 0.76 high with 18% covered at -1 mm, so the range of the one number does not reach the photographs' eye. The pictures were not set beside the photographs on one sheet. What the round shows: the wall and the tone edges are sound on the skull; the fault is that the skin is a surface stood off the bone and the lids are plates behind a hole in it, so any view from the side sees past the lids at both corners. B1 does not start.
- **What B1 must do that the trial did not.** These four are B1's bar for the fold, on the user's word of 2026-12-12 that B1 is given enough guidance to mend the trial's faults.
  - *The skin follows the bone and the eye.* It is the wrapped skin of section 9's host, lying on the bone at the looked-up depths and on the lids at the corners, never a cylinder or any surface stood off the eye by a guess. At the inner corner it comes down to the pink body, and at the outer it lies on the ball. The test: at three-quarters from either side and from 35 degrees below, nothing shows through the opening but the eyeball, the lids and the pink body. No bone, no muscle, no inside color.
  - *The opening's upper edge is worked from the lid's own edge.* It is written `through` points that are formulas of the upper lid cap's edge, the arc `lidcap-u-$n` turns, set off from it by one number, the strip of lid that shows (0 for a hood at the lashes, negative below them). It is never drawn by hand. The test: from the front the strip of lid showing is one width from corner to corner within 0.5 mm, or none of it shows; it never ends partway across the eye.
  - *Edges are `taper`.* No `round` edge on the skin. The fold's fullness is a raised relief over the opening's upper edge whose ends run out to points past both corners, never a line with a `width`, whose round ends draw as hooks.
  - *Every view is drawn alone at the size it is judged at, with no `--scale`.* A picture magnified by `--scale` is drawn on the smaller picture's grid and shows faults that are not there at true size, and hides none that are.
- **Cost.** A frame of a blink at the first view's size within three times the frame that moves the lids alone.

## 11. Sources

Facts only were taken, each put in our own words and round numbers. No text, table or figure of any source is in the tree. Searches named anatomy alone; nothing of the project or its people went into one.

| Source | License | Taken from it |
|---|---|---|
| "Global facial soft tissue thicknesses for craniofacial identification (2023)", Int J Legal Med 138(2):519–535, doi 10.1007/s00414-023-03087-x | CC BY 4.0 | skin's depth over and under the orbit (already in the method notes) |
| Lu and others, "Prevalence of double eyelid and 3D measurement of orbital soft tissue in Malays and Chinese", Sci Rep 2017. Read whole | CC BY 4.0 | measured crease heights, the strip of lid showing, lashes to brow, and the share with a crease, in two peoples; its table of other series' figures (European, African American, Malay, Chinese, Korean) |
| Kiranantawat, "The Asian eyelid: relevant anatomy", Semin Plast Surg 2015. Read whole | © Thieme, all rights reserved; facts only | what makes a crease and what a lid without one has instead; the plates' heights; the skin's thickness from lashes to brow; the layers of fat; that the lower lid differs little between peoples; that the sources disagree on where the closing sheet joins |
| Nguyen, Hsu and Dinh, "Asian blepharoplasty", Semin Plast Surg 2009. Read whole | © Thieme, all rights reserved; facts only | the crease's shapes; about half of East Asian adults with no crease; the inner fold's four kinds and how common it is |
| Chen, "Techniques, principles and benchmarks in Asian blepharoplasty", PRS Global Open 2019. Read whole | CC BY-NC-ND 4.0; facts only | the plate's lean with the eye open and what that does to the crease seen from the front; the upper edge's place on the cornea; the rule that an inner fold hides the pink body |
| StatPearls, "Anatomy, Head and Neck, Eyelid". Read whole | CC BY-NC-ND 4.0; facts only | the lid's layers; the plates' heights and length; the fat pads' count above and below; the lashes' count |
| Espinoza and Holds, "Evaluation and treatment of the tear trough deformity in lower blepharoplasty", Semin Plast Surg 2007. Read whole | © Thieme, all rights reserved; facts only | the groove's course and what lies under each stretch; what a bag is; the two swells with the tie between |
| Three photographs of lids with no crease or a low one, on Wikimedia Commons: "Epicanthic Fold.jpg" by RebeccaLi292; "Epicanthic KR02.jpg" and "Epicanthic KR07.jpg" by Sarang. Looked at in `/tmp`, none kept | CC0; public domain; public domain | the hooded lid from the front: the opening's length and height in iris widths, how much of the iris the fold covers, the soft rolled edge, the fold over the inner corner |
| "Calvin Coolidge, head-and-shoulders portrait, right profile", John H. Garo, Library of Congress, on Wikimedia Commons. Looked at in `/tmp`, not kept | public domain | a hooded lid square from the side: the fold hanging from the brow, down and back to the outer corner, the eye a small wedge under it |
| Turvey and Golden, "Orbital anatomy for the surgeon", 2012 (author's manuscript). Read whole | © Elsevier, all rights reserved; facts only | the orbit's opening about 40 mm wide and 35 high; the outer rim the least forward; where each corner's band fastens; the opening highest at the pupil; a lower lid crease at 6 to 7 mm |
| Park and others, exophthalmometer against CT in thyroid eye disease, Clin Ophthalmol 2019. Read whole | CC BY-NC 3.0; facts only | that the line from the upper rim to the lower lies ahead of the line across the outer rims; its distances are of swollen eyes and are not used as a healthy person's |
| Liew and others, "Lower eyelid dark circles: a stepwise assessment framework", Aesthet Surg J 2024, read through a fetch | CC BY 4.0 | the inner tie stiff and the middle one stretching; the eye's set judged by a line dropped from the cornea to the rim |
| Guyomarc'h and others, on placing the eyeball in the orbit from CT scans of 375 adults, J Forensic Sci 2012, abstract only | abstract, by arrangement with Wiley; one fact | the eyeball sits above and outward of the orbit's middle |
| Klećkowska-Nawrot and others, on the lowland tapir's lids, Animals 2023. Read whole | CC BY 4.0 | what it reports of the horse: lashes above, fine hairs below, a plate in both lids |
| Kaminski and others, "Evolution of facial muscle anatomy in dogs", PNAS 2019. Read whole | CC BY 4.0 (one figure credited apart, not used) | the dog's two muscles by the eye and what each does |
| A study of the outer corner's band (PubMed 10630937), abstract | abstract; facts only | the outer corner's height above the inner, measured |
| Reviews of exophthalmometry, through search summaries only | not confirmed | the cornea about 15 to 17 mm ahead of the orbit's outer rim in health; still unread whole |
| A study of a mouse's lid glands (PMC4996271), through a search summary only | not confirmed | a mouse's lid has a plate and its glands |
| Wikipedia: Eyelid, Epicanthic fold, Equine vision, Nictitating membrane, Whisker | CC BY-SA 4.0; facts only, no wording | who has the inner fold and what goes with it; the horse's lid and eye; third lids; a rodent's feeler hairs above the eye |
| Merck Veterinary Manual, owner's pages on the horse's, dog's and cat's eye | all rights reserved; facts only | where the third lid rests |
| Dechra's page on the upper and lower lids | no license stated; facts only | lashes on a dog and a cat |
| A veterinary nomenclature entry on the horse's supraorbital fossa (IMAIOS) | all rights reserved; one fact | the hollow above a horse's eye and its fat |
| A histology of the cow's lid (one small study) | not confirmed | lashes on both of a cow's lids |
| The project's own earlier research under `#muscle-features` (7) and the people's rulings in `notes/liven-method.md` | ours | the opening's size, where the lids rest on the iris, the six people's tilts and openings, each creature's catalog |

Ten of these were fetched by the user as copies and read whole on 2026-12-12; they are marked "Read whole". Five of the ten allow no commercial reuse or reserve all rights. Only single facts were taken from them, in our own words, and where the same fact stands in an openly licensed source that source is the one named beside it in the sheet.

**Not used, by its own terms.** EyeWiki, the American Academy of Ophthalmology's wiki. Its terms forbid putting its content into an AI program. Two of its pages were read once before that term was seen. On the user's word of 2026-12-12 its terms are respected: the three facts that rested on it alone (the inner fold's kinds, its grading by thirds, and the count of fat pads under the lower lid) are struck from this sheet, the measure `lid_fold_low` went with the first, and it is not to be read again in this work.


**Looked for twice and not found.** These are not guessed at in the sheet. On the user's word of 2026-12-12 they are no longer looked for: each is measured on photographs, and on the skull where the skull has it, which is accuracy enough for this work.

- *How far the upper and lower rims stand ahead of or behind the cornea, on a healthy adult, in mm.* The forensic papers that measure it (Stephan and Davidson 2008; Stephan, Huang and Davidson 2009; Guyomarc'h and others 2012) sit behind publishers' walls, and their public abstract pages gave no numbers to a fetch. Search summaries of them say about 4 mm from the cornea's front back to the line joining the two rims' middles, and the eyeball 1 to 2 mm above and outward of the orbit's middle; those figures are unconfirmed and are not used. The one paper read whole that measures the same line is of swollen eyes. The skull's own eyeball and rim are measured instead: B1 reads how far `eyeball-$n` stands ahead of the line from the upper rim to the lower by a `cut`, and the sheet shows the number.
- *The distance from the lower lid's edge down to the groove, and the bag's size, in mm.* A search summary gives 8 to 12 mm in a young adult and 15 to 18 later for the outer stretch; no paper read whole states it. The border is placed on the rim, which is where every paper read puts the groove, and B1 rules the distance on photographs.
- *The lid edge's width; the pink body's and the crescent's sizes.*
- *A mouse's opening, its size and shape, and each creature's opening in numbers.* Two rounds of searching found only that its lid has a plate and glands.

## 12. Open questions

The profile of the band (section 9's first paragraph) is open until its trial: how each measure enters it, and whether the skin's length is held through a blink. The hood trial's question, whether the upper lid is the skull's own lid cap painted skin or a carried region of the host, was answered by the user on 2026-12-12 as the lid cap, and that call was reversed by the user the same day: both lids are part of the one band. The lower lid is still to be tried both ways. The hood roll's `into` work, which the fold's means does not use, is kept as capability, also on the user's word that day.

Answered on 2026-12-12:

- The level of detail is "a great start".
- EyeWiki's terms are respected (section 11).
- The horse's hollow goes to R2.
- Every engine gap is plugged before the rules are called complete: section 9's three briefs, all landed 2026-12-12.
- Eight skin measures, five of them new. `lid_low_crease` is cut: no paper read treats the lower lid's crease as differing from person to person. `lid_hood_out` is kept.
- The inner fold that starts from the lower lid has no measure.
- What no source gave is measured on photographs. Published figures are not needed: within a couple of percent of what a larger measured series would give is enough.




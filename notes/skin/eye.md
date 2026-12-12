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
- *Size:* the upper lid's plate is 10 to 12 mm high at its middle, and the sheet closing the orbit joins the lifter's sheet a few mm above that plate on a lid with a crease (sources give 4, and 5 to 10), so the fat stays above the crease. On a lid with no crease that join is low, down on the plate's own front, and the fat comes down with it: the whole lid is fuller and thicker to its edge.
- *Meets:* the rim's cover softly; the lid's platform along the crease (line 1), sharply when there is a fold.

**3. The fold over the crease.** The loose skin of form 2 where it drapes over the crease and hides part of the lid below it. Present on most adult lids to some degree.
- *Under it:* nothing but its own doubled skin, and the fat of form 2 behind.
- *Where:* its lower edge runs roughly level, from near the inner corner to past the outer; highest above the lid's high point.
- *Size:* it leaves a strip of lid showing between the lashes and itself. One study of adults measured that strip at about 1.5 mm in men and 3 mm in women at rest; when the fold hangs to the lashes the strip is gone, which is a hooded lid.
- *Meets:* the platform under it as an overhang, the sharpest line of the part.

**4. The upper lid's platform.** The skin on the lid's plate, from the lashes up to the crease: smooth, tight to the plate, moving with the lid.
- *Under it:* the ring's thin lid part, then the plate (`lid-upper-$n`).
- *Where:* on the lids' ball `lR`, a hair outside it, from the lid's edge up to line 1.
- *Size:* the crease stands about 7 mm above the lashes at the lid's middle on lids that have one (one study: 6.9 in men, 7.3 in women), lower toward both corners.
- *Depth:* under 1 mm of skin, the thinnest of the body; thinnest at the lashes.
- *Meets:* the lid's edge squarely; the fold along the crease.

**5. The lids' edges.** The square rim of each lid where the lashes root: a narrow flat band facing the other lid.
- *Under it:* the plate's own edge.
- *Where:* the free edges of the four lid meshes. At rest the upper edge covers the iris's top (about 3.5 mm above the pupil's middle) and the lower stands at the iris's lower edge (about 5 mm below it); the opening is about 30 mm long and 9 to 11 high (`#muscle-features` 7's research).
- *Size:* the band's width was not found; it is to be read off photographs in B1.
- *Meets:* the eyeball with a thin wet line; the platform at a right angle.

**6. The lower lid.** A low, nearly flat strip under the opening, tight to the ball.
- *Under it:* the ring's lid part and a small plate, up to 4 mm high (3.5 to 5).
- *Where:* on `lRl`, from the lower edge down to line 3.
- *Meets:* the bag below it along the lower lid's crease, softly.

**7. The bag under the lower lid.** A soft bulge between the lower lid's crease and the groove on the rim. Flat on a young lean face, never quite absent; it is the fat of the orbit's floor showing through.
- *Under it:* the fat of the orbit's floor, behind the thin sheet that closes the orbit below. Where that sheet is weak the fat comes forward. How many pads it lies in, and where they part, is to be confirmed from a source the user is fetching.
- *Where:* between line 3 and line 4, widest under the pupil.
- *Size:* set by `lid_bag`. It shows first under the pupil, because the tie along the rim under it is weakest at its middle.
- *Meets:* the groove under it (line 4) as its lower limit: the bag ends where the skin is tied to bone, which is why it is a bag and not a slope.

**8. The inner corner.** A small rounded lake where the lids meet toward the nose, holding a pink body (`eye-corner-$n`) and beside it a small crescent of membrane, which is all a person has of a third lid.
- *Under it:* the band that fastens both lids' plates to the bone of the inner wall, on the two crests either side of the tear sac's hollow.
- *Where:* at `cnC`. The skin dips in toward the nose's side wall here, the deepest place of the part's outline seen from above.
- *Meets:* the nose along the inner border; the lids' edges as they round into the lake.

**9. The outer corner.** A plain sharp angle where the lids meet. It stands a little higher than the inner: about 2 mm by the usual statement, 1.35 mm on average in one measured series, from 2 below to 4 above. (Our own six people read 4.5 to 7 degrees, outer corner up.)
- *Under it:* a band from both plates to a small bump of bone just inside the orbit's outer rim, 4 to 5 mm behind the rim's edge by one source and about 10 by another, and about 11 mm below the seam between the brow's bone and the cheekbone.
- *Where:* at `cnO` (to add). Because the band goes back inside the rim, the corner sits in a shallow dip between the eyeball and the rim's outer edge.
- *Meets:* the rim's cover across that dip. The skin over the rim's outer edge is held to bone (the skull's `skin_points` already mark "the orbit's outer rim" as held).

**10. The fold over the inner corner** (by `lid_fold`; none on the plain person). Skin of the upper lid that runs down across the inner corner toward the lower lid and covers some of the pink body.
- *What makes it:* skin slack across a low bridge between the eyes, with a fuller ring of muscle and fat round the eye. It is common in small children of every people before the bridge grows, and stays in many adults, most often in East, Southeast, Central and North Asia, among peoples of the Pacific and the Americas, and some of Africa and northern Europe.
- *Size:* by `lid_fold`, our own measure from the method notes: the share of the pink body it covers.
- *Meets:* the upper lid's fold or crease above, as one line continuing; the lower lid softly.

**11. The upper lid with no crease** (by `lid_crease` at 0). Not a separate form but what forms 2 to 4 become when line 1 is absent: one smooth, full surface from the rim to the lashes, the lashes pointing more downward under its weight. Written as its own entry because it must be drawn on purpose, not arrived at by accident.

**12. A creature's lid, close on the ball** (horse, cow, mouse, dog, cat). Their eye fills its orbit and the skull's brow line lies on the rim's own edge (`brow_out` about 1.1 against a person's 1.41), so there is no stretch between rim and lid for forms 2 and 3. The lid is one short, haired band from the rim straight to its edge, and the opening shows iris from corner to corner. A horse's and a cow's upper lid carries a few wrinkles parallel to its edge when the eye is open; a horse's upper lid is the larger and does most of the moving.

**13. The hollow above a horse's eye.** A pit behind the orbit and above the cheekbone's arch, which holds a pad of fat that is one with the fat behind the eyeball. It is the horse's own, shows as a dimple above and behind the eye, and deepens when the pad is lean. On the skull it lies behind the bar (`orbit-bar`), outside this part's outer border: it is named here and handed to R2, the temple's sheet.

## 4. Creases and lines

**1. The upper lid's crease.** 
- *Runs:* from above the inner corner to above the outer, on the upper lid's ball, at `lid_crease` above the lashes at the lid's middle and falling toward both ends.
- *Made by:* strands of the lifter's sheet that pass forward through the ring and fasten in the skin along the upper edge of the lid's plate. When the lifter pulls, that line of skin is pulled in and up and the skin above it folds over.
- *Depth and sharpness:* a true tuck: with the eye open it is the deepest, sharpest line of the part, hidden under form 3 as far as that hangs. With the eye shut it opens out to a fine line.
- *On everyone?* No. By `lid_crease`: 0 is none. About half of East Asian adults have none or a low one, by the usual figure, which was not found in a source this round and is not relied on; it is a place in the range either way.
- *Its shapes, as places in the range:* running level with the lid's edge to the inner corner (a "parallel" crease); converging on the lid's edge toward the inner corner (a "tapered" one); running into the inner fold (form 10) and hidden under it, or starting above it.

**2. The fold's edge.** The lower edge of form 3. It is the line seen in a photograph of an open eye, and it is not the crease: the crease is behind it, higher. Where the fold hangs to the lashes this line replaces the lid's edge as the eye's upper outline.

**3. The lower lid's crease.** 
- *Runs:* under the lower lid, roughly level with its edge, 5 to 6 mm below it at the middle, nearer at the inner end.
- *Made by:* the lower edge of the small plate and the lower lid's own retracting sheet.
- *Depth:* faint: a change of slope, a fine line on an older lid. By `lid_low_crease`.

**4. The groove under the bag, in two stretches.**
- *Inner stretch (the tear trough):* from the inner corner, down and outward along the rim to under the middle of the pupil, about 20 mm long. Here the ring's muscle is fastened straight to the bone of the upper jaw by a short band that starts just under the inner corner's fastening; there is almost no fat under the skin and the skin is thin, so it reads as a dark, sunk line even on a young face.
- *Outer stretch (the lid's meeting with the cheek):* on from there along the rim to its outer side. Here the muscle is tied to the rim by a longer, looser band, which lets go most at its middle; so this stretch is faint in youth and deepens later.
- *Where on the bone:* on or just under the lower rim, 2 to 3 mm below its edge by one review: on `orS(a, 1.0 to 1.1, …)` for `a` from about -150 to -40. It is this part's lower border, which is why the border is placed there.
- *By measure:* `lid_groove`. The inner stretch is there on everyone a little; deepening with age is C2's.

**5. The lines at the outer corner** (crow's feet). Not there at rest on the plain person. They fan from `cnO` over the rim's outer side, square to the ring's fibers, when the ring's outer part pulls. Marked for **M3** (under a pull) and **C2** (held at rest by age).

**6. The lines under the lower lid.** Fine level lines across form 6 and 7 when the cheek pushes up in a smile. **M3**, and **C2**.

**7. The hooding at the outer side.** With age the fold of form 3 lengthens most at its outer end and can run past the outer corner. It is `lid_hood` with a lean toward the outer side; the age that adds it is **C2**, the form is here.

## 5. Measures

The eye already has its measures of shape and place from the bone and muscle stages. They are carried, not renamed, and the skin reads them; it writes none of them again.

**Carried, set by earlier stages** (`reels/props/skull.toml`, plain person's value in brackets): `lid` (0.36), `lid_low` (0.42), `eye_open` (0.88), `eye_tilt` (5), `eye_roll` (0), `eye_len` (0.95), `lid_peak` (12), `eye_corner` (0.14), `eye_size` (0.7), `iris` (0.46), `eye_up` (0), `eye_apart` (0), `eye_proud` (0), `third_lid` (0); and the bone's `orbit`, `orbit_turn`, `orbit_deep`, `orbit_rim`, `brow`. From the head, a person's own: `own_lid`, `own_lid_low`, `own_eye_open`, `own_eye_roll`, `own_eye_size`, `own_iris`, `own_eye_up`.

**The skin's own.** Three were named by the method notes (`lid_full`, `lid_crease`, `lid_fold`) and keep their names. Six are new. Heights are in iris widths, because the iris is close to one size in everyone (about 12 mm) and is the ruler the people's eyes were already measured by.

| Measure | What it changes | Range | Plain person | Moves |
|---|---|---|---|---|
| `lid_full` | the fat between the upper rim and the crease: from a sunk hollow that shows the rim's underside, through level, to a full roll | 0 to 1 | 0.4 | form 2; form 3's thickness; how far a lid with no crease stands out |
| `lid_crease` | the crease's height above the lashes at the lid's middle, in iris widths. 0 is no crease (form 11) | 0 to 1 | 0.6 (about 7 mm) | line 1, forms 3 and 4 |
| `lid_crease_in` | where the crease goes at its inner end: -1 runs down into the lid's edge before the corner, 0 meets the corner, 1 stays level above it | -1 to 1 | 0 | line 1's inner third |
| `lid_hood` | how far the fold hangs below the crease, as a share of the crease's height: 0 no fold, the crease bare; 1 the fold at the lashes | 0 to 1.2 | 0.7 (a strip of about 2 mm of lid showing) | form 3, line 2 |
| `lid_hood_out` | the fold's lean: how much farther it hangs at its outer end than its inner | -0.5 to 1 | 0.1 | form 3, line 7 |
| `lid_fold` | the fold over the inner corner: the share of the corner's pink body it covers | 0 to 1 | 0 | form 10 |
| `lid_bag` | the bulge under the lower lid | 0 to 1 | 0.15 | form 7 |
| `lid_groove` | the groove under the bag: depth of the inner stretch, with the outer stretch following at half | 0 to 1 | 0.25 | line 4 |
| `lid_low_crease` | the lower lid's crease, from none to a clear line | 0 to 1 | 0.2 | line 3 |

Types as places in the range, as examples only:

- *A creased ("double") lid, plain:* `lid_crease` 0.6, `lid_hood` 0.7.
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
| Horse | a very large eye on the side of the head, the iris filling the opening; a short haired lid close on the ball (form 12), the upper lid larger and the one that moves; lashes on the outer two thirds of the upper lid and few or none below; a few long feeler hairs above the upper lid's inner end and a row under the lower lid; a third lid at the inner corner | `lid_crease` 0, `lid_hood` 0, `lid_full` 0.5, `lid_fold` 0, `lid_bag` 0, `lid_groove` 0.1; the casting's `lid` 0.5, `lid_peak` 0, `iris` 0.97, `brow_out` 1.15 | the wrinkles along the upper lid (form 12); the hollow above the eye (form 13, handed to R2); the feeler hairs (H5) |
| Cow | as the horse, the ball a little more prominent; lashes on both lids, in two or three rows, fewer below (one small study) | as the horse; `lid_full` 0.6 | the upper lid's wrinkles |
| Mouse | a dark bead standing proud of a shallow orbit, with the lens taking up most of the ball; lids a thin haired rim tight round it; a group of feeler hairs above the eye, as rodents have. Nothing else about its lids was found | `lid_crease` 0, `lid_hood` 0, `lid_full` 0.2, all the lower measures 0; the casting's `eye_size` 0.85, `lid` 0.6, `eye_corner` 0 | none; it has the fewest forms of any |
| Dog | a brown iris nearly filling an almond opening, a little white at the corners; lashes in two or more rows on the upper lid and none on the lower; a third lid that does not usually show at rest; a muscle that raises the brow's inner end, which a wolf lacks | `lid_crease` 0, `lid_hood` 0.2, `lid_full` 0.5, `lid_bag` 0, `lid_groove` 0.15; the casting's `lid` 0.5, `lid_peak` 4, `third_lid` 0.12, `brow_round` 50 | a loose lower lid that can hang and show its lining in a heavy-faced dog: named, not built until a casting asks for it |
| Cat | a large forward eye, the iris filling a rounder opening; no true lashes on either lid, the first row of fur doing their work; a third lid at the inner corner; a dark line of bare skin round the lids' edges | `lid_crease` 0, `lid_hood` 0, `lid_full` 0.3, lower measures 0; the casting's `eye_size` 0.8, `iris` 0.92, `lid` 0.5 | the dark rim (C3, as paint on form 5) |

What carries across unchanged: the borders (the same `orS` ring on every skull), forms 1, 5, 6 and 8, and the motion of section 8. What a creature turns off is the stretch between rim and lid (forms 2 to 4), because its eye fills its orbit. That is one rule with the measures at other values, not a second rule.

## 7. Reading a person from photographs

The iris is the ruler: every height is read as a share of the iris's width in the same picture. Views: F is a level front with the eyes open at rest and looking at the lens; P is a true profile.

| Measure | View | Ruled between | Written as | Spoiled by |
|---|---|---|---|---|
| `lid_crease` | F for whether it is there; a picture with the eyes lowered or shut for its height | the lashes' line and the crease, above the pupil | height over iris width | an open eye with a fold over it hides the crease: never read it from the fold's edge. Make-up drawn in the crease |
| `lid_hood` | F | the lashes' line and the fold's lower edge, above the pupil: the strip of lid that shows | 1 minus (strip over crease height) | raised brows (they lift the fold: read with the brow at rest); a head tipped back, which shows more lid |
| `lid_hood_out` | F | the same strip above the iris's inner edge and above its outer edge | (inner strip minus outer strip) over iris width | a turned head |
| `lid_full` | P first, then F under side light | in P, how far the skin between rim and crease stands behind or before the straight line from the brow's front to the lid's edge; in F, whether the rim's underside throws a shadow | depth over iris width, set against the range's ends | flat front light hides it entirely; a brow held up empties it |
| `lid_crease_in` | F | the crease's height above the lashes at a quarter of the opening from the inner corner, against its height at the middle | the ratio | an inner fold over it |
| `lid_fold` | F | the pink body's width, and how much of it the fold covers | covered share | a head turned even a little toward that eye; small pictures |
| `lid_bag` | P, or F under top light | how far the bulge stands before the line from the lower lid's edge to the groove | depth over iris width | a smile (the cheek pushes up and fills it); tiredness on the day; a low camera |
| `lid_groove` | F under top light, three-quarter | the groove's shadow from the inner corner: its length toward the pupil's line, and how dark | length over the opening's length; depth by eye against the range's ends | flat light; retouching; a smile |
| `lid_low_crease` | F | whether a line shows 5 to 6 mm under the lower edge | 0 to 1 by eye | a smile deepens it |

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

How each form is made, with what the engine has today. A ring of a loft is an ellipse (`size = [w, h]`), so the detail of this part is carried by reliefs and regions on a plain host, not by the rings. The means below were tried on 2026-12-12 on a scratch member in `/tmp` (one eye on an egg, nothing in the tree), and what that trial found is written in.

- **The host.** One loft a side, `eye-skin-$n`, in the head's still part: a rounded body with an upright axis (along `eKv`) standing behind the eye, its front face the skin and its back taken off by a `cut`. Its rings' sizes give the profile from brow to cheek, and its axis may bend. The eye's part of it is a patch on its side at an address of real width, never at a pole. It lies on the bone at the looked-up depth along the border, and runs a little past the border as a skirt, so that a neighbor can cross it and be shaded into it by `into` and `meld` (J1 proves this). A shallow dish about the gaze, which this sheet first proposed, is dropped: it would put the opening at a pole, where a relief cannot be addressed.
- **Written open.** The host is written with the eye open at rest, the pose people are measured in, and a blink carries the upper lid down. The trial showed why: a region carried toward skin that stays put crushes the skin between, the reliefs in it break up, and the surface turns inside out in spots. Carried away from it, the skin between stretches cleanly.
- **The opening.** An open relief (`open = true`, with a `rim`) over a closed region written `through` points that are formulas of the lids' own edges and the two corners. The lid plates and the eyeball show through it.
- **The upper lid's platform and the lower lid.** Carried regions (`kind = "region"`) with `carrier = "lidcap-u-$n"` and `"lidcap-l-$n"` and `seam` the opening's relief. In the trial a region turned 26 degrees about the ball's middle shut an almond opening to a sliver, with no tear.
- **The crease (line 1), the lower crease (line 3), the groove (line 4).** Each a relief written as an open line with a `width` and a negative `rise`, its points formulas of the measures. The crease's `frame.rise` eases it out as the lid shuts.
- **The fold over the crease (form 3), the upper hollow or roll (form 2), the bag (form 7), the inner corner's fold (form 10).** Reliefs over regions, with a signed `rise` from the measure and `swell`s for where each is fullest. The fold has `edge = "round"` on its lower side and a `frame.rise` that flattens it as the lid shuts. In the trial a fold and a crease written so read as a lid's from the front and from three-quarters, and went flat with the blink.
- **No shell.** A shell's rise cannot move in time, and a shell stays where the written surface put it when a relief under it moves. The fold is a relief for that reason.
- **No pads as meshes.** The fat here is thin and is shown by reliefs; a separate mesh under the skin would be the envelope method again.
- **Borders.** The host's skirt, on bone, as above.

**The three gaps this sheet first named, and where each stands after the trial:**

1. *A shell that must unfold in a blink.* Cleared: no shell is used. Moving reliefs on a carried region do the job with what the engine has.
2. *A host on a dish.* Cleared: the host is a cut body with an upright axis, as the trial's was.
3. *An overhang.* Not an engine gap as far as the trial went, and still to be judged. A relief cannot fold a surface back under itself, so a fold drawn this way never truly hides the lid under it. From the front that makes no difference: a hooded lid is a fold whose edge stands at the lashes. It can only show from below and in the profile's outline, on a heavy hood. B1 draws exactly that case first. If it reads wrong there, that is a brief (a surface that may fold under itself), and B1 is `blocked`.

**What the trial did not show:** the lower lid, either corner, a real skull under the host, the host lying on bone within 1 mm at the border, or the cost a frame of two moving reliefs an eye. It was one crude eye; it proves the means run, not that the eye reads.

## 10. The build's sheets and bar

Beyond the build step's shape in `notes/skin-run.md`:

- **Views.** Front first and largest: one eye at 600 px across the opening, on the skull with its ring, lids and brow muscles showing round it, then both eyes with the nose's root between. Then three-quarter, profile, and from above (the view that shows the inner corner's dip and how far the ball stands before the rim). Each also with the eye shut, so the crease and the fold are seen unfolded.
- **The variants sheet.** Each of the nine measures low and high alone. Then the six places in the range of section 5 by name. Then two pairs that must not be confused: a fold from `lid_hood` against one from `lid_full`, and no crease against a crease wholly hidden.
- **The test from the front.** With the bone and muscle round it and nothing else of the face, a person shown the sheet says "an eye" and can say which of two neighbors is hooded, which has no crease and which has bags, with no caption. A lid that reads as a visor, a goggle or a hole in a mask fails, whatever its numbers.
- **Numbers.** The skin over the rim within 1 mm of 7 mm above and 6.5 below, read by a `cut`. The crease's height and the strip showing, on the plain person, within 5% of the values of section 5. No lid plate or eyeball outside the skin anywhere but the opening, by pixel. Jobs's rows within 5%. `./check-looks` unchanged.
- **The creatures.** Each of the five with its own values from section 6, close up, beside the same eye with the person's values, so that it is seen that the measures and not a second rule make the difference.
- **The first hour.** The heavy hood of section 9's third gap is drawn first, from below and in profile, on a scratch copy, and the close says whether it held.

## 11. Sources

Facts only were taken, each put in our own words and round numbers. No text, table or figure of any source is in the tree. Searches named anatomy alone; nothing of the project or its people went into one.

| Source | License | Taken from it |
|---|---|---|
| "Global facial soft tissue thicknesses for craniofacial identification (2023)", Int J Legal Med 138(2):519–535, doi 10.1007/s00414-023-03087-x | CC BY 4.0 | skin's depth over and under the orbit (already in the method notes) |
| Reviews of upper lid anatomy on PubMed Central (PMC4536062, PMC6571304, PMC2884917), read through search summaries; the articles' own pages refused an automated read | per article, not confirmed this round | what makes the crease; where the orbit's closing sheet joins the lifter's sheet with and without a crease, and that sources disagree on the height; the plate's height in East Asian lids |
| StatPearls, "Anatomy, Head and Neck, Eyelid" (NBK482304), through search summaries | CC BY-NC-ND 4.0; facts only | the plates' heights; the lower lid's crease at 5 to 6 mm |
| A cadaver study of the upper plate (Surg Radiol Anat, doi 10.1007/s00276-018-2064-7), through its summary | publisher's copyright; facts only | 10.6 mm at the middle |
| Cartwright and others, as tabled in a later open paper (PMC5665901) | per article, not confirmed | the crease's height and the strip of lid showing, by sex |
| Wong and others, "The tear trough ligament", and Haddock and others, "The tear trough and lid/cheek junction" (PubMed abstracts 22634656, 19337101) | abstracts; facts only | the two stretches of the groove and what ties each |
| A study of the outer corner's band (PubMed 10630937) and a review (PMC3566239), through summaries | abstract; per article | the outer corner's height above the inner, measured; where its band fastens |
| Reviews of exophthalmometry (PMC6683962, PMC4336939 and others), through summaries | per article | the cornea stands about 15 to 17 mm ahead of the orbit's outer rim on average, 10 to 20 in health, a little more in men; how the eye's set against the upper and lower rims is judged in profile |
| Wikipedia: Eyelid, Epicanthic fold, Equine vision, Nictitating membrane, Whisker | CC BY-SA 4.0; facts only, no wording | who has the inner fold and what goes with it; the horse's lid and eye; third lids; a rodent's feeler hairs above the eye |
| Merck Veterinary Manual, owner's pages on the horse's, dog's and cat's eye | all rights reserved; facts only | where the third lid rests |
| Dechra's page on the upper and lower lids | no license stated; facts only | lashes on a dog and a cat |
| A veterinary nomenclature entry on the horse's supraorbital fossa (IMAIOS) | all rights reserved; one fact | the hollow above a horse's eye and its fat |
| A histology of the cow's lid (one small study) | not confirmed | lashes on both of a cow's lids |
| Kaminski and others, "Evolution of facial muscle anatomy in dogs", PNAS 2019 (PMC6642381) | open access; per article | the dog's inner brow muscle |
| The project's own earlier research under `#muscle-features` (7) and the people's rulings in `notes/liven-method.md` | ours | the opening's size, where the lids rest on the iris, the six people's tilts and openings, each creature's catalog |

**Not used, by its own terms.** EyeWiki, the American Academy of Ophthalmology's wiki. Its terms forbid putting its content into an AI program. Two of its pages were read once before that term was seen. On the user's word of 2026-12-12 its terms are respected: the three facts that rested on it alone (the inner fold's kinds, its grading by thirds, and the count of fat pads under the lower lid) are struck from this sheet, the measure `lid_fold_low` went with the first, and it is not to be read again in this work.

**Looked for and not found.** These are not guessed at in the sheet:

- how far the upper rim stands ahead of the cornea, in mm (only the outer rim is measured clinically; one forensic note says the old rule of thumb from the two rims puts the eye about 4 mm too far back);
- the distance from the lower lid's edge to the groove, and the bag's size in mm;
- the lid edge's width, and the skin's thickness as one agreed number (reports run from 0.3 to 0.8 mm);
- the share of East Asian adults with no crease, from a source;
- the pink body's and the crescent's sizes;
- anything on a mouse's lids, and the shape of each creature's opening in numbers.

Each is to be read off photographs in B1 where it matters, or looked for again there.

## 12. Open questions

Answered on 2026-12-12: the level of detail is "a great start"; EyeWiki's terms are respected (section 11); the horse's hollow goes to R2.

1. **Nine skin measures for the eye, six of them new: keep all, or cut?** The ones most easily folded into another are `lid_hood_out` and `lid_low_crease`.
2. **The sources read only through summaries** (section 11) are to be read whole from the copies the user fetches, and this sheet corrected from them, before R1 closes.


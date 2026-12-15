# One nose: a general architecture, on paper

Written 14 December 2026. This is a design and a proof on paper. Nothing in `reels/props/skull.toml` was changed, nothing was modeled, and the person's frame (B3a, `notes/skin/nose-frame-readings.md`), eye and brow stand as built.

It answers the failure of folios 6 to 10 of the nose notebook: the five skin rules of `notes/skin/nose.md` section 9 drew five people's noses and no creature's, because a creature's casting has no frame past the bone. The design below is one frame of bone and cartilage that a person's nose and a dog's, cat's, cow's, horse's and mouse's are settings of.

- **The drawings:** `notebooks/nose/11-parts.liven` (the parts, named) and `notebooks/nose/12-six-settings.liven` (the six, four views each), drawn by `just notebook nose 11 12`.
- **The tools:** the ignored `scratch/nose-architecture/` (`probe.sh`, `cut.sh`, `Model.swift`, `main.swift`).
- **The facts:** `notes/skin/nose-study-human.md`, `nose-study-range.md` and `nose-study-creatures.md`, with what was looked up again for this note in section 1.

Every fact is marked `confirmed` (read in the source), `unconfirmed` (a search summary or an abstract only) or `setting` (a number chosen on the drawing, with no source). Liven is MIT: facts and measures only, in our own words, nothing copied.

## 1. The shared anatomy, part by part

Source keys are those of the table in `nose-study-creatures.md`; the three used most here are S (Sisson 1910, Project Gutenberg, not protected by US copyright, local copy read), HR13 and HM14 (Haidarliu and others on the rat's and mouse's nose, © Wiley, facts only, local text read).

**Nasal bones and how far they reach.**
- Person: short, ending about a third of the way down the nose; the rest of the back is cartilage (`confirmed`, human study).
- Horse: long and triangular, the tip pointed and thin; the front third of each outer edge is free and makes a deep notch with the upper jaw's front bone (S, `confirmed`).
- Cow: little more than half the horse's length; the front end is broader and split by a notch (S, `confirmed`).
- Dog: long, wider in front; the two front ends together make an almost half-round notch (S, `confirmed`). In one series of 25 middle-headed dogs the skull is 177.7 mm, the nasal bones 50.1 and the snout 69.8, so the bones end about 20 mm behind the jaw's front, 11% of the skull's length (`unconfirmed`, a search summary; the subtraction is ours).
- Mouse and rat: the nasal bones and the upper jaw's front spine end about level (HR13, `confirmed`).
- **What this corrects.** The rule sheet said a creature "needs nasal bones to near the tip". The sources say the opposite: on a horse, cow and dog the bony roof truly ends well behind the tip, as the castings have it. The dog's casting ends its roof 27 units behind the jaw's point, 12% of the skull's length, against the 11% above. No casting needs more bone.

**The upper jaw's front bone and the bony opening.**
- Person: a pear-shaped hole in the face with a spine at its foot.
- Muzzle: the open, slanted end of a tube. The front bone's upper process makes its side edge (S, dog, `confirmed`). On a rat the edges flare like a funnel (HR13, `confirmed`).

**The middle wall.**
- One plate of cartilage in every member, from the bones' end and the upper jaw's point forward.
- Horse: its back runs about 5 cm past the nasal bones' tips; it is about 1 cm thick below and 2.5 mm in the middle (S, `confirmed`).
- Dog: it runs past the upper jaw's bone and is much thickened at its end (S, `confirmed`).
- Mouse and rat: it is the middle of a cartilage cylinder that is telescoped into the bony opening and can slide in it (HR13, HM14, `confirmed`).
- Pig, for the record: a small bone of its own at the wall's end (S). Not one of the six.

**Roof and side cartilages.**
- Person: the upper side cartilages, a pair, under the bones' end and down the back.
- Horse: narrow plates that curl out from the wall's back, wider toward the nostrils, "partly making good the defect in the bony roof" in Sisson's sense (S, `confirmed`).
- Cow: the upper pair prolong the nasal bones and carry the nostril's cartilages on their front ends; a lower pair lie along the upper jaw's front bone (S, `confirmed`).
- Dog: an upper and a lower pair given off by the wall's thick end, curling toward each other (S, `confirmed`).
- Rat: a roof cartilage fixed to the nasal bones overhangs the opening and covers the rear half of the cartilage nose (HR13, `confirmed`).

**Cartilage round the nostril, and which wall it stiffens.**
- Person: the lower cartilage: an inner leg in the strip, a bend at the tip, an outer leg that climbs away from the rim. The rim's rear and outer part has no cartilage.
- Dog: the upper pair curls over the top into the upper outer wall; a grooved plate lies in the floor (S, `confirmed`). The lower outer wall, where the slit runs, is soft.
- Cow: a plate and a horn that curls out and up into the outer wing, with a cross bar (S, `confirmed`). Stiff nearly all round.
- Horse: a plate above and a horn curving down, tied to the wall's end so loosely that a joint may form (S, `confirmed`). It stiffens the inner side; the outer wing is soft.
- Mouse and rat: cup-shaped cartilages at the front with a side process below (HR13, `confirmed`).
- Whether a person's lower cartilage is the same part by descent as a creature's is not settled in what was read. A study of the unborn nose in eight mammals (HU18, `confirmed`) finds one process of cartilage at the nostril in nearly every mammal, absent in two rodents only, which holds the nostril open and takes the muscles of the face; it says the adult cartilages are hard to match across species because the nostril's place and facing vary so much, and that they go by different names. So the design's one ring is backed as one part by what it does and where it starts, and not as one adult shape. The same study gives the link from that process to the fold inside as what regulates the air at the entrance, which backs the fold as a part.

**The nostril's shape.** An oval on a person; a round head with a slit running out and back on a dog and cat (the comma); a wide oval with a short slit out and up on a cow; a tall comma, wide below, on a horse; small, with a slit, on a mouse. Seen in the photographs of `scratch/nose-rules/photos/`, and measured there (section 3); no written source gives a size for the horse's or the mouse's nostril, at rest or open.

**The bare pad, the plate and the furrow.** Dog, cat and mouse: bare skin over the end and round the nostrils with a furrow down the middle into a split lip. Cow: a bare plate from above the nostrils down the whole upper lip. Horse and person: none; the skin is haired or plain.

**What moves, and by what.** As the studies give it: a horse widens its nostril by the muscles of the outer wing and the horn's dilator, from comma to circle; a cow's is nearly fixed; a dog's wing lifts up and out; a rat's whole cartilage nose is slid and turned on the bone, and one deep muscle widens the nostril (HR13, `confirmed`); a person flares the wing.

## 2. The architecture

### One frame of reference

The skull member already has it: along the face, off the roof, and across (`nzP(u, h, x)`). A person's face is a muzzle that points straight down (`muzzle_drop` 90). So a person's nose seen from in front is a muzzle's seen from above, and a person's nose seen from below is a muzzle's seen from in front. Every part below is stated in that frame, which is why one list serves all six.

### The landmarks, from each casting's bone

Read off the bone as cut on the middle plane (`liven measure --section`), in the cut's unit, 1/222.2 of the skull's length (a person's mm).

| | bones' end to tip | jaw's point to tip | nostril's center, out from the middle |
|---|---|---|---|
| person | 33.1 | 18.3 | 7.4 |
| dog | 35.1 | 12.5 | 7.9 |
| cat | 42.4 | 16.3 | 9.1 |
| cow | 62.5 | 15.0 | 13.9 |
| horse | 50.1 | 16.3 | 11.1 |
| mouse | 28.0 | 11.5 | 4.6 |

The stretch from the bones' end to the tip is what cartilage must carry. It is the same order on a person and a dog.

### The parts every nose has

A measure at 0 leaves its part out. Ranges are across the six as drawn on folio 12. Except where a source is named, every number is a `setting`.

| # | Part | Its measures | Person | Across the creatures |
|---|---|---|---|---|
| 1 | Nasal bones | `nasal`, `nasal_lean`, the end's form (`snout_notch`) | 0.36, square end | 0.6 to 0.8; pointed and free (horse), notched (cow, dog) |
| 2 | Bony opening and jaw's point | `nose_open`, `nose_open_l` or `snout_open`, `nose_spine`, `nose_spine_up` | a hole with a spine | an open slanted end, no spine |
| 3 | Middle wall | how far its back runs from the bones' end to the tip; how far its lower edge runs from the jaw's point; thickness behind and at its end | 0.82; 0.45; 1.4 and 2.2 | 0.45 (horse, from S's 5 cm) to 0.95; 0.75 to 0.9; end up to 3.2 (dog, thick by S) |
| 4 | Roof cartilages | share of the wall's back; overlap under the bones; width behind and in front; how far they curl | 0.8; 4; 9 to 4; 55° | 0.92 to 1; 0 to 2.5; as wide behind as the opening, in front as the nose less its wing; 50° to 100° |
| 5 | Floor cartilages | share of the wall's lower edge; width; curl | none | 0.3 (horse) to 0.9 (mouse) |
| 6 | Ring cartilage | the stiff arc of the rim, by a clock (0 the long axis's end, 90 the middle's side, 270 the outer side); its depth; and, where it leaves the rim, the strip stated point by point: clock, how far out from the rim, the depths of its two edges | -100 to 150, ten points read off B3a (section 3) | dog and cat -70 to 190; cow -60 to 250; horse -10 to 200; mouse -40 to 200; it hugs the rim, no points |
| 7 | Nostril's air | which way it faces; long axis; half sizes; depth; tail (where it leaves, direction, length, how far it curves) | faces along the face; 5.5 by 3.0; no tail | faces forward and out; 1.3 by 1.1 (cat) to 8.6 by 2.5 (horse, at rest; 4.3 open), set from photographs (section 3); tail 1.6 to 5.5, curving 30° to 50° |
| 8 | Inside fold | how far it narrows the air; where on the rim | 0 | 0.25 (cow) to 0.6 (dog, the casting's `nostril_hook`) |
| 9 | Wing | the soft arc's wall, solved from the width as rule 3 solves it | 3.4 body, 5.3 with skin | 1.0 to 3.2 |
| 10 | Bare pad or plate | its outline on the end, as half widths at heights off the tip; how far back over the top; thickness | none | dog a rounded cap 1.36 times as wide as tall; cat a bar over a stem a third as wide; cow a plate waisted between the nostrils and down the whole lip; horse none |
| 11 | Furrow | half width; length; joins `lip_split` | the lip's groove only | 0.4 to 0.6 wide, 5 to 9 long; none on cow and horse |
| 12 | Tip | the tip's cover; a pad of fat between the bends | 3.2; pad 2.2 | cover 1.0 to 3.0; no pad of fat |
| | Skin | depth on bone, on cartilage; reach | 3.0; 2.6; 5 | 1.3 to 3.0; 1.0 to 3.0; 3 to 8 |

The clock of each rim was read from the descriptions in section 1 and set against the photographs. It was not measured.

### What becomes of each existing param

| Param | Fate |
|---|---|
| `nasal`, `nasal_lean`, `nose_h`, `nose_open`, `nose_open_l`, `nose_from`, `nose_open_from`, `nose_spine`, `nose_spine_up`, `snout_open`, `snout_notch` | kept. They are parts 1 and 2. A creature keeps `nasal_lean` 0 and `nose_spine` 0 as pinned today. |
| `nose_frame` | kept as the switch, and made to mean the same on every casting: the frame is drawn. |
| `dome_gap` | kept; it is the ring's two bends' distance on a person. On a creature the ring has no paired bends and it is 0. |
| `nose_at`, `nose_slide`, `nose_tip`, `nose_deep`, `nose_w`, `nose_tip_w`, `nose_dome`, `nose_turn`, `nose_root`, `nose_root_at`, `nose_root_w`, `nose_line`, `nose_hump_at`, `nose_ridge`, `nose_fair`, `nose_crook`, `nose_lean`, `nose_point` | kept as the outer nose's measures. They already span all six. The frame is solved inward from them, as B3a solved the person's. |
| `nose_wing`, `wing_crease`, `wing_above` | kept; they are the wing, part 9. |
| `nostril`, `nostril_long`, `nostril_turn`, `nostril_at` | kept; part 7's head. |
| `nostril_hook` | kept and given its meaning: the inside fold's fullness, part 8. Added to by where the fold stands on the rim. |
| `nose_pad` | kept as the switch; added to by the pad's four extents. |
| `lip_plate` | kept; it becomes the pad's reach down the lip on a cow. |
| `nose_cleft`, `lip_split`, `lip_groove` | kept; one line, the furrow, from between the nostrils to the lip's edge. |
| `nose_thick`, `tip_notch`, `nose_groove`, `nose_bare` | kept; the skin's own. |
| the built `nose` and `nose-pad` forms on a creature (the whole muzzle's roof as one body) | replaced, when a creature's frame is built, by skin laid on its frame. |

### What a creature's casting must newly state

Eleven things, none of which it states today:

1. the middle wall's reach along the back and along the floor, and its end's thickness;
2. the roof cartilages' reach and curl (their widths are solved from the opening and the nose's width);
3. the floor cartilages' reach and curl;
4. the ring's stiff arc, two clock angles, and its depth;
5. which way the nostril faces;
6. the nostril's tail: where it leaves the rim, which way and how long;
7. where the inside fold stands;
8. the pad's outline on the end and how far it runs back;
9. the pad's thickness;
10. the skin's depth on bone and on cartilage, and its reach;
11. for the mouse alone, how far the cartilage nose slides.

### The five rules on a creature

- **Cover.** Unchanged. It now has something to lie on past the bone: the wall, the roof cartilages and the ring. No creature's depth of skin was found in any source, so every cover on folio 12 is a setting.
- **Reach.** Unchanged, but one creature leans on it hard: a horse's skin spans the soft stretch between the free edge of the nasal bones and the nostril's cartilage, where there is no frame at all. The drawing used a reach of 8 there. Unmeasured.
- **Body.** The wing, as on a person. On a horse it is half the rim.
- **Fold.** The rim's round, as on a person, and one thing more: the inside fold that makes the comma is a body inside the opening, not a bend of the rim.
- **Join.** To the lip and the muzzle's side. On a cow the pad runs on into the lip with no join.
- **Does the bare pad need a rule of its own? No.** It is cover with its own depth, its own color and its own grain, over a stated region; its edge with haired skin is a join. What it needs is measures (item 8 and 9 above), and its grain is paint, a later step.

### What is rigged

The stiff arc is the hinge and the soft arc is what moves. That one statement covers all six.

| | Moves | About what | What carries the skin |
|---|---|---|---|
| person | the wing flares | the ring's outer leg's end | the existing nostril parts, by the pulls already named |
| dog, cat | the upper outer wall lifts up and out | the ring's end over the nostril | the same parts, on a creature's ring |
| cow | almost nothing | | |
| horse | the outer wing and lower corner swing out, comma to circle | the ring's two ends | the same parts; the largest travel of the six, and unmeasured |
| mouse | the whole cartilage nose slides and turns on the bone | the bony opening | a part of its own holding parts 3 to 8 |

## 3. The proof on paper

**How it was drawn.** Each casting's landmarks were read by formula and its bone cut on five planes. The parts were built in space from the landmarks and that member's settings, and painted where each plane cuts them. Skin was laid by the rules: bone grown by its cover, cartilage by its cover, the wing and pad of fat as bodies, a closing by the reach, the air and furrow kept open.

**What the numbers say.** The distance from the laid skin's line to the nose as built today, median and the bound nine in ten points lie within:

| | profile | cut across | by a nostril |
|---|---|---|---|
| person | 1.6, 3.7 | 1.6, 2.8 | 1.6, 3.0 |
| dog | 1.3, 2.8 | 2.1, 4.8 | 2.7, 6.6 |
| cat | 2.1, 4.1 | 4.6, 8.4 | 4.9, 10.1 |
| cow | 0.8, 1.4 | 1.9, 5.8 | 3.2, 5.4 |
| horse | 1.4, 3.0 | 2.0, 3.2 | 1.3, 4.0 |
| mouse | 0.8, 2.0 | 1.3, 2.5 | 1.4, 2.8 |

The dog's and the cat's two cuts off the middle read farther from the nose as built than they first did (the dog's were 1.3, 4.4 and 2.1, 6.0; the cat's 2.5, 6.8 and 3.0, 9.3). That is meant: the design now stands their nostrils where photographs have them, and the nose as built still has them where the casting does (below).

The nose as built on a creature is a placeholder, so these numbers say only that the frame stands where the casting's outer nose is. They do not say the result looks like the animal.

**The person, against the frame as built.** The first drawing's ring hugged the rim with one lift, and met none of the 120 cut points of B3a's lower cartilage beside the nostril. Read in the rim's own frame (`nose leg` in the scratch tool), B3a's lower cartilage does not hug the rim:

| Clock | Out from the rim, mm | Depth above the rim, mm | What it is |
|---|---|---|---|
| -100 to -60 | -0.4 to -0.1 | 7.3 to 17.3 | the outer leg, a strip 10 wide in the side wall |
| -60 to -40 | 1.5 | 10.7 to 17.1 | its turn toward the bend |
| 20 to 40 | 4.8 | 4.0 to 7.6 | the bend, in front of the rim |
| 40 to 60 | 3.6 | 3.5 to 7.4 | the middle leg |
| 60 to 80 | 2.3 | 2.0 to 5.8 | the middle leg, at the strip between the nostrils |

So the general ring gained one measure: where a ring leaves the rim it is a strip stated point by point round the clock. With the person's ten points set from this table (two joined across, where no plane cut it), the design's cartilage lies within 1.5 mm of the lower cartilage as built at 70 of 70 cut points in profile, 367 of 390 across, and 107 of 120 beside the nostril. Of all B3a's cartilage it is 311 of 677 in profile and 436 of 490 across; the misses in profile are the upper cartilages, which the design draws as a plain curled strip. The person's frame is not changed: B3a stands, and the ring is general enough to state it.

**Nostrils, measured on photographs.** Three square-on photographs a creature from `scratch/nose-rules/photos/` (dog 09, 10, 12; cat 06, 13, 17; cow 04, 08, 10; horse 01, 11, 13), points picked by eye, each length as a share of the end's width in the same picture. Good to about 0.03. No mouse photograph is square and close enough to measure.

| | Photographs | The first drawing | Now |
|---|---|---|---|
| horse: nostril's height | 0.49 to 0.57 | 0.26 | 0.57 |
| horse: its width, seen from in front, at rest | 0.17 to 0.20 | 0.14 | 0.23 |
| horse: between the nostrils | 0.36 to 0.61 | | 0.42 |
| cow: nostril's size | 0.12 to 0.18 | 0.12 by 0.16 | 0.15 tall and across; 0.21 across with its slit |
| cow: plate between the nostrils | 0.32 to 0.41 | | 0.36 |
| dog: the round head | 0.16 to 0.17 (one open, 0.30) | 0.21 | 0.16 |
| dog: pad's width over its height | 1.36 (one) | | 1.36 |
| dog: between the nostrils | 0.24 to 0.25 | | 0.25, the design's; the casting's 0.42 |
| cat: the slit's length and height | 0.24 to 0.38 by 0.08 | an oval 0.21 by 0.16 | 0.23 long |
| cat: stem between the nostrils | 0.32 to 0.36 | | 0.37, the design's; the casting's 0.63 |

Three things follow.
- The horse's nostril was drawn at half its size. It is now set from the photographs. A horse's upper corner curls toward the middle, not outward as first drawn.
- A cat's nostril is a low slit beside the stem of its pad, not an oval.
- **The dog's and the cat's castings stand their nostrils too far apart.** The design reads the nostril's center from the casting (`nostril_at`), and on the dog it leaves 0.42 of the width between the nostrils against 0.25 in photographs; on the cat 0.63 against 0.34. This is a fault of those two castings' settings, to be mended when their frames are built: the dog's nostril comes in by 2.3 of the unit and the cat's by 3.7. The design is now drawn with them there, and the cut by a nostril stays on the casting's plane. The cow's and horse's agree.

**Depth of skin.** Sought a fourth time, and one figure is now at the nose itself: the skin just inside a zebra's nostril, read in the paper. No source gives the muzzle's roof on any creature. A casting is drawn in a unit of 1/222.2 of its skull's length, so a real depth is turned into that unit by the skull's real length before it is set beside a setting. The first table of this note set real millimeters beside the settings, which was wrong; this one corrects it.

| | Skin, real mm | Site | Skull's length, mm | In the casting's unit | Setting | Mark |
|---|---|---|---|---|---|---|
| cow | 4.32 ± 0.34; bulls 5.25, cows 3.40 | head, 12 native Bangladeshi cattle | 486 to 491 (Holstein and Simmental; a native cow's is shorter, not found) | 2.0 or a little more | 2.5 | both `confirmed`, read |
| horse | 3.01 ± 0.67, of which the outer layer is 0.06 | the skin just inside the nostril of a Grant's zebra | 536 ± 26 (Standardbred horses; a zebra's not found) | about 1.3 | 3.0 | both `confirmed`, read; a zebra is a near relation, not a horse |
| horse | 3.8 average, 1.2 to 7.0; the outer layer over 0.2 mm at the lips and nostrils | whole body, as the zebra paper cites others | 536 | 1.6 | 3.0 | `confirmed` as cited there |
| dog | 1.3 to 1.4 in beagles; the bare pad's outer layer up to 0.59 | whole body; the pad | 177.7 | 1.7; the pad's outer layer 0.7 | 2.2; on cartilage 1.4 | `unconfirmed`, search summaries |
| cat | 0.4 to 1.9 | whole body | 89.4 ± 4.5 (European shorthair) | 1.0 to 4.7 | 2.0 | `confirmed` |
| mouse | not found | | 19.8 to 22.4 (`unconfirmed`) | | 1.3 | |

Skin alone is not the cover: the cover is skin and what lies under it down to bone. So these are floors under the settings, and every setting stands on or above its floor. The cow's 2.5 does not need to rise, as this note first said. Still without a figure: the mouse, and the roof of any muzzle.

**How far a horse's nostril opens.** No source gives a number, so it was measured: photographs 11 and 13 at rest and 01 open, taken to be open by its round rim, each as a share of the end's width.

| | At rest | Open |
|---|---|---|
| the nostril's width, seen from in front | 0.17 to 0.20 | 0.34 |
| its height | 0.57 to 0.58 | 0.53 |
| width over height | 0.30 to 0.35 | 0.64 to 0.75 |

The nostril about doubles in width and does not grow taller: it rounds, and is still not a circle. One open photograph of one horse, so `unconfirmed` as a range. The setting is drawn at rest, a short half size of 2.5; open it is 4.3.

**The mouse's nostril.** No mouse photograph serves. One rat's does, from in front and a little to one side (r17), and one from the side (r08): the nostril is a slit about three times as long as tall, 0.27 of the bare pad's width long, lower toward the middle, with 0.45 of the pad's width between the two; from the side it curls back as a comma. A rat's nostril is given as about 1 mm across (`unconfirmed`), which at a skull of about 45 mm is 4.9 of the casting's unit; 0.27 of the mouse casting's end is 5. The two agree, and they say the bare pad is nearly the whole end. The mouse was drawn with a round nostril 3.5 across on a pad 6 wide; it is now a slit 5 by 1.7 on a pad 18 wide. From a rat, not a mouse, and one photograph: `unconfirmed`.

**The comma's tail.** Read on photographs: a dog's (09) is about 2.5 of the round head's width long and turns some 80 to 90 degrees up round the wing, reaching the pad's edge; a cat's (13) turns about 45. The horse's upper corner and the mouse's tail are still set by eye.

**Against the photographs.** Set beside `scratch/nose-rules/out/small/` (dog, cat, cow, horse, mouse):
- right in kind and now in measure: the horse's two tall nostrils at the end's corners with no pad; the cow's plate, waisted between the nostrils and running to the lip; the dog's rounded pad with its furrow; the cat's bar and stem;
- still wrong or unproved: the horse's upper corner and the mouse's tail curve by eye; the mouse rests on one photograph of a rat; the lips and a muzzle's sides are not the nose's and no casting has them as a surface, so they are not drawn and the cuts across still look like masks.

**The pictures, judged.** Both folios were redrawn. The six rims, cut, read badly and are gone, as is the row cut from above: in their place each member's end is drawn as a camera in front of it sees it, which is the view the photographs give. Folio 11 now names the parts on four drawings, the person's and the dog's side and end, with no crowding at the tip. The lists in both columns are set as points, each under a bullet (`docs/folios.md`). On folio 11 the person's two rings were called a cross at the middle; looked at again, they are right: each ring stays on its own side, the two inner legs meet at the middle as the frame as built has them, and their feet flare apart below. What is still weak: on folio 12 the horse's cut across and cut by a nostril are mostly air and hard to read, though true; the mouse's end has a lobed lower edge that is the upper jaw's bone under the cover, with no lip to hide it; and no lips are drawn.

## 4. What the design reaches and what it does not

**Reaches.**
- One list of twelve parts draws all six, each part present or absent by a measure.
- No casting needs more bone. The creatures' missing piece is cartilage.
- The person's lower cartilage as B3a built it is a setting of the general ring: 107 of 120 points beside the nostril, where the first drawing met none.
- Nostril sizes and the pad's outline on dog, cat, cow and horse are set from measured photographs, not read from descriptions.
- Every existing nose param is kept; one (`nostril_hook`) gains a meaning; one built form is replaced on creatures.
- The pad needs measures, not a sixth rule.
- One statement of rigging: stiff arc hinges, soft arc moves.

**Does not reach.**
- A depth of skin on the roof of any muzzle, or anywhere on a mouse: not found in four searches. One figure is at the nose itself, a zebra's nostril; the rest are head and body figures. Each stands under its setting as a floor, in the casting's unit (section 3).
- The mouse's nostril measured on a mouse: it is set from one photograph of a rat, which agrees with one written figure.
- A horse's open nostril as a range: measured on one photograph only, twice the resting width.
- The dog's and cat's `nostril_at` in the castings themselves: the design is drawn with the nostrils where photographs have them, and the castings still stand them wider.
- Whether the ring is one part by descent in all six: the source read says the adult cartilages are hard to match. The design does not depend on it.
- The lips and the muzzle's sides, which join the nose and are not part of it.
- Whether the result looks like the animal. That is a judgment of a modeled head, which this session did not make.

## 5. The order to build the creatures' frames in

1. **The person's ring, restated.** Before any creature: express B3a's lower cartilage as the general ring's setting and show it lands on B3a's meshes. This is the gate that proves the ring is general.
2. **Dog.** The most sources, the casting's bone already right, and it exercises every part: wall, both pairs, ring, comma, fold, pad, furrow. Its first act is to bring `nostril_at` in to what the photographs measure.
3. **Cat.** The dog's setting, smaller. It has the fewest sources of its own, so it should follow the dog and not lead.
4. **Cow.** Adds the plate running into the lip and the nearly fixed rim.
5. **Horse.** No pad, the longest unsupported stretch and the largest motion. Its nostril's size is measured from photographs at rest, and from one open.
6. **Mouse.** Last: the sliding cartilage nose is a rig of its own and the smallest thing on the head.

## Sources added for this note

| Source | Where | License | How much was read |
|---|---|---|---|
| S, Sisson 1910 | Project Gutenberg; local copy | not protected by US copyright | the passages on the nasal bones, the nasal cartilages and the nostrils of the horse, ox, pig and dog |
| HR13, HM14, Haidarliu and others 2013, 2014 | local text | © Wiley; facts only | the passages on the cartilage nose and the bony opening |
| a series of 25 dog skulls, Braz J Vet Res Anim Sci 2013 | a search summary | not read | three lengths only, `unconfirmed` |
| a comparative review of the outer nasal cartilages, Vertebrate Zoology 2024 | a search summary | not read | its existence only |
| HU18, Hüppi and others 2018, the front of the unborn nose's cartilage in mammals, Zoological Letters | Europe PMC full text, PMC6260904 | CC BY 4.0 | the passages on the process at the nostril |
| skulls of horses and donkeys, Animals 2020 | Europe PMC, PMC7341236 | CC BY 4.0 | the skull's length |
| skulls of Simmental and Holstein cattle, 2024 | Europe PMC, PMC11274299 | CC BY 4.0 | the total length |
| the European shorthair cat's skull by CT, 2021 | Europe PMC, PMC8402625 | CC BY 4.0 | the skull's length |
| a study of the skin of the nose's bare pad in four mammals, J Morphol 2021 | a search summary; not open | not read | one thickness, `unconfirmed` |
| a key to British rodents' skulls | a search summary | not read | the mouse's skull length, `unconfirmed` |
| `notes/skin/nose-study-range.md` | this tree | ours | its closing table, for the person's ranges |
| Histomorphometry of the skin of native cattle of Bangladesh, Am J Med Biol Res 4(3) | the journal's page, read | open access | the head's and the sexes' thickness |
| a study of the Grant's zebra's nasal diverticulum, J Vet Sci 2026 | Europe PMC full text, PMC13655569 | CC BY 4.0 | the skin's thickness inside the nostril, and the horse figures it cites |
| reviews of horse and dog skin | search summaries | not read | whole-body ranges, `unconfirmed` |
| two reviews of the rat's nasal airway | search summaries | not read | the nostril's width, `unconfirmed` |
| photographs of dog, cat, cow and horse noses | `scratch/nose-rules/photos/`, each with its `SOURCES.md` | Wikimedia Commons, each its own; kept in ignored scratch only | proportions measured, nothing copied |

Sought again and not found in writing: how far a horse's nostril opens, as a number; the cat's bony opening; the mouse's nostril outline; a mouse's skin; any creature's depth of skin over the muzzle's roof; the length of a horse's nostril cartilage (a donkey's plate is 2.5 to 3 cm and its horn 1.5 to 2, `unconfirmed`).

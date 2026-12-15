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
- Whether a person's lower cartilage is the same part by descent as a creature's is `unconfirmed`: a comparative review exists and was not read. The design does not depend on it; it treats them as one part by what they do.

**The nostril's shape.** An oval on a person; a round head with a slit running out and back on a dog and cat (the comma); a wide oval with a short slit out and up on a cow; a tall comma, wide below, on a horse; small, with a slit, on a mouse. Seen in the photographs of `scratch/nose-rules/photos/`. No size was found for the horse's or the mouse's nostril, at rest or open.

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
| 6 | Ring cartilage | the stiff arc of the rim, by a clock (0 the long axis's end, 90 the middle's side, 270 the outer side); its depth; how far its outer leg stands in from the rim | -80 to 150; lift 8 | dog and cat -70 to 190; cow -60 to 250; horse -10 to 200; mouse -40 to 200; lift 0 |
| 7 | Nostril's air | which way it faces; long axis; half sizes; depth; tail (where it leaves, direction, length) | faces along the face; 5.5 by 3.0; no tail | faces forward and out; 1.3 by 1.0 (mouse) to 5.4 by 3.0 (horse); tail 1.6 to 7 |
| 8 | Inside fold | how far it narrows the air; where on the rim | 0 | 0.25 (cow) to 0.6 (dog, the casting's `nostril_hook`) |
| 9 | Wing | the soft arc's wall, solved from the width as rule 3 solves it | 3.4 body, 5.3 with skin | 1.0 to 3.2 |
| 10 | Bare pad or plate | width; how far up the end, down it, back over the top; thickness | none | dog, cat, mouse a cap; cow down the whole lip; horse none |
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
8. the pad's extents: up, down, back;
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

| | profile | front | by the nostril |
|---|---|---|---|
| person | 1.6, 3.7 | 1.3, 2.4 | 1.7, 3.1 |
| dog | 1.4, 2.8 | 1.5, 4.1 | 1.6, 5.3 |
| cat | 2.2, 4.1 | 2.0, 6.0 | 2.8, 8.3 |
| cow | 0.8, 1.4 | 1.8, 5.8 | 3.2, 5.4 |
| horse | 1.4, 3.0 | 1.7, 3.8 | 1.8, 4.7 |
| mouse | 0.8, 2.0 | 1.2, 2.4 | 1.4, 2.7 |

The nose as built on a creature is a placeholder, so these numbers say only that the frame stands where the casting's outer nose is. They do not say the result looks like the animal.

**The person, against the frame as built.** Of the cut points of B3a's cartilages, the design's cartilage lies within 1.5 mm of 274 of 677 in profile and 169 of 490 from the front. Beside the nostril it is 0 of 120: the design's ring does not put the outer leg where B3a has it. So the design does not change the person's frame and is not a reason to: B3a stands, and the general ring must take B3a's outer leg as its person's setting, which needs the leg's path stated by more than the one lift used here.

**Against the photographs.** Set beside `scratch/nose-rules/out/small/` (dog, cat, cow, horse, mouse):
- right in kind: the dog's and cat's pad over the end with the furrow; the cow's nostrils far apart with the plate between; the horse's two large nostrils at the end's corners with no pad; the mouse's small tip;
- wrong or unproved: the comma's tail is a straight slit here and a curve in every photograph; the horse's nostril size is a guess from pictures; the cow's plate is drawn as a thin band and not as the broad face it is; the muzzle's lips and sides are not the nose's and are not drawn, so the front views look like masks.

**The pictures, judged.** Folio 12 is readable and does what it was for. Folio 11's upper windows name the parts; its dog window is crowded at the tip, where seven leaders meet. Folio 11's rims are the weakest drawings: the person's window carries a stray piece of the airway, and the dog's and cat's pad is patchy. They show the stiff and soft arcs and no more.

## 4. What the design reaches and what it does not

**Reaches.**
- One list of twelve parts draws all six, each part present or absent by a measure.
- No casting needs more bone. The creatures' missing piece is cartilage.
- Every existing nose param is kept; one (`nostril_hook`) gains a meaning; one built form is replaced on creatures.
- The pad needs measures, not a sixth rule.
- One statement of rigging: stiff arc hinges, soft arc moves.

**Does not reach.**
- The person's outer leg (above).
- Any creature's skin depth, the horse's and mouse's nostril size, how far a horse's nostril opens: sought and not found.
- The comma's curve.
- The lips and the muzzle's sides, which join the nose and are not part of it.
- Whether the result looks like the animal. That is a judgment of a modeled head, which this session did not make.

## 5. The order to build the creatures' frames in

1. **The person's ring, restated.** Before any creature: express B3a's lower cartilage as the general ring's setting and show it lands on B3a's meshes. This is the gate that proves the ring is general.
2. **Dog.** The most sources, the casting's bone already right, and it exercises every part: wall, both pairs, ring, comma, fold, pad, furrow.
3. **Cat.** The dog's setting, smaller. It has the fewest sources of its own, so it should follow the dog and not lead.
4. **Cow.** Adds the plate running into the lip and the nearly fixed rim.
5. **Horse.** No pad, the longest unsupported stretch and the largest motion, with the least measured. It needs the nostril's size found or measured from photographs first.
6. **Mouse.** Last: the sliding cartilage nose is a rig of its own and the smallest thing on the head.

## Sources added for this note

| Source | Where | License | How much was read |
|---|---|---|---|
| S, Sisson 1910 | Project Gutenberg; local copy | not protected by US copyright | the passages on the nasal bones, the nasal cartilages and the nostrils of the horse, ox, pig and dog |
| HR13, HM14, Haidarliu and others 2013, 2014 | local text | © Wiley; facts only | the passages on the cartilage nose and the bony opening |
| a series of 25 dog skulls, Braz J Vet Res Anim Sci 2013 | a search summary | not read | three lengths only, `unconfirmed` |
| a comparative review of the outer nasal cartilages, Vertebrate Zoology 2024 | a search summary | not read | its existence only |
| `notes/skin/nose-study-range.md` | this tree | ours | its closing table, for the person's ranges |

Sought again and not found: the horse's nostril size and how far it opens; the cat's bony opening; the mouse's nostril outline; any creature's depth of skin over the muzzle.

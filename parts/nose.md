# Nose

**Region:** none · **State:** Visualize · **Sits on:** no batons yet; the skull (`reels/props/skull.toml`), the eye (B1), the brow (B2), the nose's frame of bone and cartilage (B3a) and its nostril ring (B3b), each in its readings (Appendices) · **Next asks the user at:** Visualize

## The charter

We make high-quality, fully rigged puppets of people and animals, seen from any view and animated. Each component is one model, flexible and parameterized; a person, a creature and a named individual are each a setting of it. Each is built **from the inside out**: bone, then cartilage and muscle, then skin, and whatever moves is moved by a muscle pulling on bone, cartilage or skin. It is a caricature of the anatomy and never a copy of it: an inner piece is there only because it makes a form seen on the surface or drives a motion, the least that moves as the real thing moves. A model is sculpted a step at a time, by math and procedure within what the engine can do, toward a naturalistic result. Every step is measured by one question: **shown cold, with no caption, does the picture look like the real thing?** Large forms come first. A step that improves a number while that answer is still no has not moved the work. Where the engine or an earlier part is in the way, it is changed, not worked round.

## 1. Gather

**The photographs on hand.** One row a view, an end of the range or a creature. Two short names are used below:
- `nose-rules/` is `scratch/nose-rules/photos/`. Its sources are in its `manifest.md` and in each folder's `SOURCES.md`.
- `nose/` is `scratch/nose/photos/`, fetched in this step. Its sources are in `nose/manifest.md`.

| Row | Folder | How many | Manifest |
|---|---|---|---|
| Front | `nose-rules/human-front` | 10 | `SOURCES.md` |
| Three-quarter | `nose-rules/human-three-quarter`, and profile's c19 and c24 | 11 + 2 | `SOURCES.md` |
| Profile | `nose-rules/human-profile` | 26 | `SOURCES.md` |
| From below | `nose-rules/human-base` 09 and 12, and `nose/below` | 2 + 3 | `SOURCES.md`; `nose/manifest.md` |
| Front, side-lit | `nose/side-lit` | 3 | `nose/manifest.md` |
| Narrow | `nose/narrow` | 3 | `nose/manifest.md` |
| Broad | front 15 and 22, three-quarter 10, and `nose/broad` | 3 + 1 | `nose/manifest.md` |
| Upturned and small | profile c01 and c20, and `nose/upturned` | 2 + 4 | `nose/manifest.md` |
| Long and fleshy | profile c03, c04 and c05, and three-quarter 08 | 4 | `SOURCES.md` |
| Dog | `nose-rules/dog` | 17 | `SOURCES.md` |
| Cat | `nose-rules/cat` | 17 | `SOURCES.md` |
| Cow | `nose-rules/cow` | 17 | `SOURCES.md` |
| Horse | `nose-rules/horse`, and `horse-open` | 19 + 2 | `SOURCES.md` |
| Mouse | `nose-rules/mouse` | 12 | `SOURCES.md` |
| Flare, at rest and full | `nose/flare/face` 09, 13, 17; `nose/pinch/compressor` 08; `nose/flare/au38` 11 (two pairs from below and at three-quarters, no eyes); `nose/flare/angry` 20 (anger beside rest, from the front) | 6 pairs | each run's `manifest.md` |
| Sneer (wing and lip lifted) | `nose/sneer/disgust` 01, 04, 06, 17; `nose/sneer/bunny` 04, 07, 08, 13; `nose/sneer/closeup` 17; `nose/smile/comparison` 03; `nose/sneer/au9` 01 (FACS AU9 beside rest, from the front); `nose/flare/angry` 20 | 12, of them 5 pairs | each run's `manifest.md` |
| Pinch | `nose/pinch/compressor` 06 | 1 pair | its `manifest.md` |
| The root's line | `nose/root-line/procerus` 03, 06, 10, 17 | 4, of them 3 pairs | its `manifest.md` |
| Smile | `nose/flare/before-after` 11, 12, 13; `nose/sneer/bunny` 20; `nose/smile/comparison` 01, 02; fronts 20 and 23 | 8, of them 5 pairs | each run's `manifest.md` |
| Horse, flared | `nose/horse-flare/flared` 03, 05, 08, 10, 12, 20 | 6 | its `manifest.md` |
| Dog, snarling | `nose/dog-snarl/snarl` 02, 06, 07, 10, 12, 17, 20 | 7 | its `manifest.md` |

**What it is made of.** All of this is in `notes/skin/nose.md`; sizes are in mm on the plain person.

1. **Bone.** Under the upper third lie the two nasal bones. They are 21 to 26 long, about 7 thick at the root and about 2 at their end (form 0).
2. **Cartilage.** Under the middle third, the upper side cartilages stand on the middle wall. Under the tip are the two lower cartilages. Their outer legs stand 5 to 13 above the nostril's rim (form 0).
3. **The wing.** The wing's lobe has no cartilage. It is skin woven with muscle, with a little fat (forms 0 and 8; from abstracts, unconfirmed).
4. **Depth, bone to skin.** 6 at the root, 4.5 half way down the bones, 3 at their end, 13.5 under the nose and 10 beside the wing (form 1).
5. **The skin alone.** About 4 at the root. 1.9 at the bones' end, its thinnest place. 3.3 at the tip and on the strip (form 1; CT, one series of 60).
6. **What moves it.** `dilator_naris` flares the wing and `nasalis` pinches it in. `levator_alae` lifts the wing and the lip. `procerus` draws the root's skin down (section 8).
7. **Where it ends.** At the root, the brow's border. At the side walls, the eye's inner corner and the cheek. Behind each wing, the crease. Under the strip, the lip (section 1).
8. **The creatures.** The face runs on to the nose as its end, a dome as wide as the muzzle. A dog's and a cat's is a bare pad. A cow's is one wet plate with the lip. A horse's has soft wings and no pad (forms 10 and 11; `notes/skin/nose-study-creatures.md`).

**The layers,** inside out. Sizes in mm on the plain person; all from `notes/skin/nose.md` form 0 and `nose-study-human.md`.

| Layer | What is there | The form it makes on the surface | Source |
|---|---|---|---|
| bone | the two nasal bones, 21 to 26 long, and the opening under them with its spine | the root and the hard upper third of the back; the corner where the back's line can break | `nose.md` form 0 |
| cartilage | the middle wall; the two upper side cartilages on it; the two lower cartilages, each a U (outer leg, bend, middle leg) | the back's lower two thirds and the side walls; the tip (the two bends); the strip (the middle legs); the nostril's front and inner rim | `nose.md` form 0; B3a, B3b |
| muscle and fat | the wing's lobe, dense skin woven with muscle and a little fat, no cartilage; a pad of fat between the bends; fat just above the tip | the wings, whole; the tip's roundness; the soft fullness above the tip | `nose-study-human.md` (abstracts, unconfirmed) |
| skin | about 4 at the root, 2 at the bones' end (its thinnest), 4.8 just above the tip, 3.3 on the tip and strip; loose and sliding on the upper two thirds, thick and bound to what is under it on the lower third | it shows the bone and cartilage plainly where thin and rounds them where thick; the crease behind each wing, where the bound wing meets the loose cheek | `nose-study-human.md`; `nose.md` form 1 |

**The movers.** All from `nose.md` §8 and the skull's own notes on its nose muscles (`reels/props/skull.toml`); each stands in the skull now.

| Motion | The muscle | Pulls from, to | What the surface does | Source |
|---|---|---|---|---|
| Flare | `dilator_naris` | the face beside the wing, to the wing | each wing stands out and its nostril widens, 2.4 a side at full; the crease behind the wing opens a little | `nose.md` §8 |
| Sneer | `levator_alae` | beside the root, at the orbit's inner edge, to the wing and the upper lip | the wing rises by 0.24 of the end's length and out a little, the lip with it; the crease behind the wing deepens and rises; the side wall's skin gathers into slanted lines | `nose.md` §8 |
| Pinch | `nasalis` | the face on one side, over the bridge, to the face on the other | each wing drawn in by a quarter of the nostril's width; the side wall above it pressed | `nose.md` §8 |
| The root's line | `procerus`, the brow's (B2), leaned on | the nasal bones, to the skin between the brows | the root's skin comes down and one line forms across the root | `nose.md` §8; `brow.md` |
| Smile | `zygomatic`, the mouth's, leaned on | the cheekbone, to the mouth's corner | the wings widen by a tenth and rise a little; the tip dips about 2 | `nose.md` §8 (50 people measured) |

Left out: the tip's depressor (it may be absent on a person). The creatures have the same pulls at their own measures: a horse's soft outer wing flares far, a dog's wing lifts up and out in a snarl, a mouse's whole nose tips and slides (`nose-study-creatures.md`).

**Not found.** Two rows were short when this step began, and both are now filled from the web:
- A narrow nose, from the front, at rest: three photographs fetched.
- An upturned nose in profile: four photographs fetched.

Four things are on record as never found. Each has a best guess, recorded in `notes/skin/nose.md` (forms 1 and 11, section 6):
- The side wall's skin depth. Best guess: 3 beside the bones and 2.5 at the eye.
- The skin's thickness on the wing and just above the tip.
- How far a horse's nostril widens.
- Any depth on the five creatures. Each takes the person's depths, scaled by its skull's unit.

→ *Next must know:*
- The weakest rows are narrow and upturned, with four and six usable photographs. Most of the fetched ones are portraits with the nose small in the frame.
- Some photographs appear in two folders. Profile c01 is three-quarter 01, and c20 is three-quarter 03. Profile c02, c03 and c04 are close to three-quarter 04, 02 and 06.
- Front 20 and 23 are smiling.
- From below, only base 09 is square. Base 12 and the three in `nose/below` are 30 to 50 degrees off square, so only widths can be ruled on them. Base 08, 11 and 15 are turned. `scratch/nose-skin/photos/below` holds whole bodies with the head back and the nose tiny; none is used.
- Front 17 is not narrow (index 0.85, section 3) and is out of the narrow row.
- The motion rows were fetched on 2026-12-16 (eleven runs). Most pairs are clinic before-and-after pictures, where "before" is the motion at full and "after" is the same face at rest. Their sites' terms were not read; the manifests say so.
- Pinch has one pair only, and it was sought once: it is barely seen on a face. The smile run was cut short by the search's rate limit; its row is filled from other runs' pictures.
- Flare and sneer were sought again on 2026-12-16 and have spent their six runs each. The FACS and expression-study pictures (`sneer/au9/01`, `flare/angry/20`) are the squarest pairs on hand; the anger pair carries a flare and a sneer at once, so it cannot tell the two apart.

*Serves the charter by:* every view, every end of the range and every creature has real photographs on hand before anything is looked at or drawn.

## 2. Look

**The reference set.** One row a view, chosen from every photograph Gather lists. Each is cropped to the nose and its neighbors.

| View | Photograph | What it shows plainly |
|---|---|---|
| Front | `scratch/nose/pairs/front.jpg` | the back as a lit ridge narrowing up between the eyes; the round tip; a wing each side standing off the tip's lower half; the nostrils as two dark crescents under it |
| Three-quarter | `scratch/nose/pairs/three-quarter.jpg` | the near wing as a lobe with the crease behind it; the side wall running into the cheek; the far wing hidden by the tip |
| Profile | `scratch/nose/pairs/profile.jpg` | the back's line from root to tip; the tip's round; the wing's lobe and the crease behind it; the nostril as a dark slot; the strip just below the wing's rim |
| From below | `scratch/nose/pairs/below.jpg`, and at about 35 degrees `below-35.jpg` | two teardrop nostrils pointing to the tip; the strip between them; the wings' walls round each; the wings' feet meeting the lip |

**The large forms,** largest first:

1. **The back and side walls:** one long wedge from the root between the eyes down to just above the tip, a ridge on top, its sides sloping out into the cheeks. Narrow at the top, wider at the bottom.
2. **The wings:** two rounded lobes, one each side of the lower nose, from the back's foot down to the lip, each wrapped round a nostril, with a crease behind it where it meets the cheek.
3. **The tip:** a round lobe at the wedge's lower end, the most forward point, standing between and a little ahead of the wings.
4. **The base:** the underside, from the tip back to the lip: two nostrils as dark teardrops with the strip between them.
5. **The root:** the saddle between the eyes where the forehead's line turns into the back's.

**The motions, seen.** Pairs are in `scratch/nose/motions/`, each one picture with rest and full side by side.

| Motion | Photographs, at rest and at its end | What the surface does, in one plain line |
|---|---|---|
| Flare | `flare-a.jpg`, `flare-b.jpg` (`flare-c.webp` may be two noses; `flare-d.jpg` is a render) | each wing stands out sideways and a little up, the nostrils open from slits to rounded holes and more of them shows from the front; the groove above each wing deepens; the back and tip stay still |
| Sneer | `sneer-a.jpg`, `sneer-c.jpg` from the front; `sneer-b.jpg`, `sneer-d.jpg` at three-quarters | slanted lines fan over the side wall and the upper back toward the eye's inner corner, the strongest thing seen; the wing's top is drawn up and the fold from wing to mouth deepens at its top; the root bunches into a cross line; the nose reads shorter |
| Pinch | `pinch-a.jpg`, a render, one pair | the wings draw in a little and the nostrils narrow; on a face it is barely seen: a candidate to leave out |
| The root's line | `root-a.jpg`, `root-b.jpg`, `root-c.jpg`, and `sneer-a.jpg` | the skin between the brows comes down and one or two lines cross the root; in a frown the upright lines between the brows are stronger than it |
| Smile | `smile-a.jpg` and `smile-c.png` from the front, `smile-b.jpg` in profile, `smile-d.jpg`, `smile-e.webp` | the wings widen and rise, the nostrils flatten to slits seen from the front, the crease behind each wing runs on into the cheek's fold; in profile the tip dips a little |

**The ends of the range:**

- *Narrow to broad:* `scratch/nose/ends/narrow.jpg` (fetched, p8727441) against `broad.jpg` (front 15). Narrow: the wings sit close in under the tip, barely wider than it. Broad: the wings flare well out past the tip, and the base is nearly as wide as the gap between the eyes' inner corners.
- *Upturned and small to long and fleshy:* `scratch/nose/ends/upturned.jpg` (fetched, p7290081) against `long-fleshy.jpg` (profile c03). Upturned: a short back, the tip lifted, the nostril's opening seen from the side. Long and fleshy: a long back ending in a heavy tip that hangs to the lip.

**The creatures.** One row each; the same model at other settings.

| Creature | Photograph | What differs from a person, in one plain line |
|---|---|---|
| Dog | `scratch/nose/creatures/dog.jpg` | the nose is the muzzle's end: a bare black pebbled pad round two comma nostrils, a furrow down its middle to the lip |
| Cat | `scratch/nose/creatures/cat.jpg` | a small bare triangular pad at the muzzle's end, pink here (its color follows the coat), the nostrils commas at its sides |
| Cow | `scratch/nose/creatures/cow.jpg` | one broad bare wet plate across nose and upper lip, small nostrils at its sides |
| Horse | `scratch/nose/creatures/horse.jpg` | no pad: haired skin to large slanted oval nostrils set wide at a long muzzle's end, the wings soft |
| Mouse | `scratch/nose/creatures/mouse.jpg` | a tiny bare pink tip at the end of a pointed muzzle, whiskers beside it |

→ *Next must know:*
- The front photograph is taken a little from below with a close lens, which swells the tip.
- The three-quarter is about 40 degrees, with the head tipped slightly down.
- `below.jpg` is nearer 70 degrees than 60.
- `narrow.jpg` and `broad.jpg` are crops of whole-face portraits, so the nose is about 100 px across. `broad.jpg` is smiling a little, which widens the wings.
- `upturned.jpg` starts at the middle of the back, so its root cannot be ruled. Its length must be read on `nose/photos/upturned/p7552687.jpg` or `u-ks7b752oXhw.jpg`.
- The mouse is small in frame.

*Serves the charter by:* one plain example of each view and each creature sets the single target every later step is judged against.

## 3. Measure

Widths are over the width across the wings unless named. Carried rows name their note. The fronts ruled here are 15, 17, 07, `nose/narrow/p8727441` and `nose/broad/u-MphctUUI9vA`, and `nose/narrow/u-NTjSR3zYpsY`. Refused: 22 (rolled 15 degrees), 10 (turned), `u-FUcupae92P4` (a wing in shadow, the lens near), and for the root 15 and p87 (the back's edges unseen), and of a second fetch for it, `side-lit/u-X8xRBoeJ8xM` and p16762656 (one edge in shadow), `u-0fN7Fxv1eWA` (smiling), p3234369 (lit flat), p8727554, p6756275 and p3754430 (the lens near; the last rolled) and `u-vzc6DYsZQ8I` (too small).

| Proportion | Ruled between, in which view | Plain | Range | Read on |
|---|---|---|---|---|
| Index: width across the wings over height | the wings' outer edges; the root to the strip's foot. F | 0.73 | 0.59 to 0.91 | 5 ruled here; group means 0.64 to 0.88 carried (`nose-study-range.md`) |
| F8: width across the wings over the mouth's width | the wings' outer edges; the mouth's corners. F | 0.66 | 0.53 to 0.81 | 6 people carried (`nose.md` §5); 5 here read 0.67 to 0.81 |
| F9: the base's height | the eyes' line to the base, over the eyes' line to the mouth's line. F | 0.69 | 0.62 to 0.75 | 6 carried; 5 here read 0.67 to 0.74 |
| The root's width | the side walls' turn at the level of the eyes' inner corners. F, side light | 0.40 | 0.35 to 0.47 | 5 ruled here (17, 07, NTjSR, Mphct, `side-lit/p11830378`) |
| Nostril showing from the front | the nostrils' seen height. F | 0.09 | 0.03 to 0.10 | 6 ruled here |
| P1: the tip's stand-off | the tip forward of the base, over the eyes' line to the base. P | 0.30 | 0.17 to 0.56 | 8: 4 people carried (`nose.md` §5); 4 ruled here (c15, c05, `upturned/p7552687`, `upturned/p5178109`) |
| The tip's rise | the tip above the base, over the same. P | 0.26 | 0.17 to 0.29 | 8: 4 carried, 4 ruled here |
| The angle at the root | the brow's line down to the root, and the back's line. P | 136 degrees | 120 to 150 | 60 X-rays carried (`nose-study-range.md` §7) |
| The angle from strip to lip | the strip's line and the upper lip's. P | 100 degrees | 70 to 130 | 60 X-rays carried |
| The strip's width | the nostrils' inner rims at the strip's middle. B | 0.20 | 0.14 to 0.29 | 5 ruled here (base 09 and 12, the three in `nose/below`) |

On the model, Block reads each row between the same two things, in the same view, with the camera square to it, as the photographs were read.

**The contours.** One row a view, traced on 2026-12-17 by the grid; each drawn back over its photograph, `scratch/nose/out/measure/contours/over-<view>.png`, and lying on its form. Points in pixels are in `scratch/nose/contours/raw/`; `scratch/nose/tools/contour` writes the shares and the overlay from them.

| View | Photograph | What is traced | Unit and origin | File |
|---|---|---|---|---|
| Front | `scratch/nose/pairs/front.jpg` | each side from the eyes' level down the wall's foot and round the wing (13 and 12 points); the back's two edges; the two nostrils; the base's line; the tip's highlight | the width across the wings; from the middle of the line between the eyes' inner corners | `scratch/nose/contours/front.txt` |
| Three-quarter | `scratch/nose/pairs/three-quarter.jpg` | the far outline, back to tip to base (12); the near wing's lobe (15); the nostril's rim; the near wall's foot; the base's line | the eyes' line down to the base; from the base | `scratch/nose/contours/three-quarter.txt` |
| Profile | `scratch/nose/pairs/profile.jpg` | the outline from the root down the back, round the tip, along the strip and down the lip (28); the wing's lobe (23); the nostril (11) | the tip's stand-off (P1's upper term); from the base | `scratch/nose/contours/profile.txt` |
| From below | `scratch/nose/pairs/below.jpg` | the outline round the wings and tip (22); the two nostrils (13 and 12); the wings' feet beside the strip | the width across the wings; from the strip's foot | `scratch/nose/contours/below.txt` |

**The motions.** Each is ruled over the distance between the pupils, so that a pair's two pictures need not be at one scale. Grids are `scratch/nose/out/measure/m-*.png`.

| Motion | Ruled as | At rest | At its end | Read on |
|---|---|---|---|---|
| Flare | the width across the wings at rest and at full, each over its own scale (the gap between the eyes' inner corners, or the pupils'). F | 1.0 | 1.07 to 1.24 times wider; plain 1.15 | 3 pairs: `flare-b` 1.07 (over the corners, 1.24 to 1.33); `flare-e` 1.15 (one frame, from a little below, no eyes, so ruled direct; edges soft); `anger-a` 1.24 (over the pupils, 0.50 to 0.62; anger, so the sneer adds to it). Refused: `flare-a` (two lenses), `flare-c` (may be two noses), `flare-d` (a render), `flare/angry/12` (retouched) |
| Sneer | the eyes' line down to the wings' feet, over the gap between the pupils (by their glints where the eyes squint). F | 0.72 | 0.54 to 0.74; the wing rises 0.04 to 0.25 of its way to the eyes, plain about a sixth | 3 pairs: `sneer-c` 0.69 to 0.60; `sneer-e` (FACS AU9) 0.72 to 0.54; `anger-a` 0.77 to 0.74. `sneer-a` reads no rise within the grid's error (0.63 to 0.71 against 0.70) |
| Pinch | seen, not ruled | | | one render |
| The root's line | seen, not ruled: a line appears, nothing moves far enough to rule | | | 4 |
| Smile | the width across the wings, at a full smile over at rest. F | 1.0 | 1.10; the wings' joinings with the lip part by about 4 mm and the tip dips about 2 | 50 people, carried (`nose.md` §8) |

**The creatures.** From `nose.md` §6 and Look's photographs. A creature ends in a dome as wide as its muzzle, `nose_dome` 1, on every row.

| Creature | The measures that take a person to it | A form of its own |
|---|---|---|
| Dog | `nose_pad` 1, `nostril_hook` 0.6, `nostril_long` 1.8, `nose_cleft` 0.006, `lip_split` 0.6 | the bare pebbled pad, and its furrow to the lip |
| Cat | `nose_pad` 1, `nostril_hook` 0.5, `nose_cleft` 0.005, `lip_split` 1 | the small bare pad |
| Cow | `lip_plate` 1, `nose_w` 0.28, `nostril` 0.05, `nose_at` 0.97 | one wet plate shared with the lip |
| Horse | `nose_w` 0.22, `nostril` 0.06, `nose_at` 0.93, `wing_crease` 0.2, `wing_above` 0 | none built: haired skin, soft wings; no false nostril (the user, 2026-12-14) |
| Mouse | `nose_w` 0.1, `nostril` 0.018, `lip_split` 1 | none built; the nostril's shape was not found |

→ *Next must know:*
- **Firm:** the index, F8 and F9. The fronts ruled here agree with the record, but F8 reads a little higher.
- **Sent back to Gather** on 2026-12-15, for the base from below and the root's width. Five views from below were found and the base ruled as a width; one usable front was found, bringing the root to five. Every row now stands on five or more.
- **Still thinnest:** the root's width. Its five are one more than the floor, and its edges are soft on every front.
- **The base's length over its width** (0.93 on base 09) is left out of the table. Only 09 is square from below. The other views from below are 30 to 50 degrees off, which shortens a length but not a width, so the base row is ruled as a width.
- **Gather mislabeled front 17.** It is not narrow: index 0.85, F8 0.77. Its nostrils show at 0.10, so it reads as a short tip turned up. Look's narrow end, p87 (index 0.66), and broad end, 15 (index 0.91), hold.
- **One finding against the record.** The root's width on the skin is about 0.40 of the wings. The record's "two thirds" (`nose-study-human.md` §8) is a guess and is not borne out.
- **The motions rest on three pairs each, and they spread.** Flare reads 1.07 to 1.24 times wider and sneer lifts the wing 0.04 to 0.25 of its way to the eyes: the motions differ by person and by strength, so each is a param with a range, not one figure. The record's flare (2.4 mm a side, about 1.15 on a plain nose) sits at the middle and stands; its sneer (0.24 of the end's length) is the strong end. The anger pair mixes the two motions and is the widest on both; `flare-e` has no eyes and is ruled direct. Gather has spent all six runs on both rows.
- **In a sneer the lines matter more than the lift.** On both front pairs the wing's rise is small; what a stranger sees is the fan of lines on the side wall and the bunched root.

- **The contours are one nose a view, not the plain nose.** Each is its photograph's own shape, so Visualize takes shape from the contour and size from the rows, scaling where they differ. Sharp and sure: the profile's outline, the view from below, every nostril, the front's left side. Soft, good to about 0.03 to 0.05: the front's right side and the back's right edge (lit flat), the grooves above the wing in profile and at three-quarters. The front's head is turned a few degrees, so its two sides differ and their mean is used. The profile's crop does not hold the eyes' line, so its unit is the tip's stand-off.

*Serves the charter by:* ten numbers, each read on real faces, say the whole shape, so the folio and the block-in are judged against the real thing and not against memory.

## 4. Visualize

**In progress, 2026-12-18.** The aim is a maquette: one cage generated from section 3's contours, in `notebooks/nose/maquette/`. Its stills, overlays and judge sheet are in `scratch/nose/out/aim/` (`judge.png`, `check-front.png`, `check-profile.png`, `check-below.png`).

**The raw look, 2026-12-17** (the user's, in the ledger): "Much improved. The limitations called out are true. At this stage it is a sketch; nostrils as holes to the background may be okay for now."

**As it stands, looked at on 2026-12-18.** The profile reads as a nose. From the front the wings are weak and have no lobe, and there is no groove above the wing. From below the nostrils are holes to the background. `just parts next nose` says the next thing is `just parts check nose`, mended by what the raw look said. No cold look of the maquette is recorded yet, and the folio is not drawn from it.

**Stopped at the exam, 2026-12-18.** `exam score` of the maquette against `plain`: mean 0.958 mm, largest 4.382, against a mark of 0.287 and 1.201. No pass was made, because the largest mark cannot be reached by any nose whose nostril is a hole: the plain target itself, with each dish cut out along the rim through its four rim places and nothing else changed, scores mean 0.113 mm and largest 4.988 (`scratch/nose/tools/floor.swift`, `floor holes`; the pit stands 4.44 mm from the nearest rim point). The maquette's hole is the chain's (`parts/tools.md`, "an opening as a plain hole"; `views.spec`'s `edge` lines for the nostrils; the check's closed hole), and MakeHuman's nostril is a dish.

**Decided 2026-12-18 (the user's): the exam does not read inside the nostril's rim.** `atlas targets` writes `open` lines, the points inside each rim, and a face that touches one is out of the region for the exam and for the mark (`spikes/outside-in/README.md`, step 9h). The mark is now mean 0.285 mm and largest 1.201; the target with its open faces cut out scores 0.000 against itself. The maquette, unchanged, scores **mean 0.900 mm, largest 3.386** near the base.

**Stopped again, 2026-12-18, at the construction.** No pass was made on the cage. Three readings, all in `scratch/nose/tools/`:

- *The grid can hold the mean.* The maquette's own thirteen-by-eight grid, its points fitted freely to the plain target as bare numbers (`gridfit`), reads mean 0.12 mm and most 1.56 in the fit's frame, and 0.184 and 2.369 through the exam. So the grid is fine enough for the mean and not yet shown to reach the largest.
- *The traces are other noses.* The maquette's points read the photographs' contours, and the photographs are not the plain man: the traced profile, laid on the target's middle line as kindly as a turn, a size and a move allow, still stands 0.42 mm off at the mean, more than the whole mark, and on the measures the back is 4.2 mm short, the bridge 3.9 mm too wide at the top (section 3 rules the root at 0.40 of the wings, 13.5 mm; the plain target's is 9.1), the base angle 28 degrees open.
- *The check holds the maquette to the traces.* The profile outline passes the check at mean 0.031 and most 0.091 of a unit against a bound of 0.040 and 0.100, so the middle line has no room to move toward the target.

To pass the exam the maquette must be the plain target to a third of a millimeter, and by its construction it is the photographs' nose.

**Decided 2026-12-18 (the user's): the maquette stays the photographs' nose, and the exam moves to Block.** Visualize is judged by the check and the cold look, as its page says. The maquette's exam numbers (0.900 mm and 3.386 against `plain`) are a reading and gate nothing. The model built at Block, which names its own places and has params to reach a target, is what must pass `exam score`.

**Reversed the same day (the user's): the maquette is the target, drawn.** The traced maquette never read as a nose: its four photographs are four people's noses, and their tracings contradict one another in depth. A grid fitted to the plain target with the atlas's places pinned (`spikes/outside-in/tools/gridfit.swift`) passed the exam, mean 0.181 mm and largest 0.892, with all twenty measures inside their marks, and looked worse than the mesh it was fitted to: square nostril holes and crumpled skin at the wing's foot. So the nose's method is now `target` (`parts/nose.spec`, `parts/tools.md`, "The maquette"): `notebooks/nose/maquette/nose.toml` is the plain target's own 819 points and 746 faces as its cage, the atlas's 28 places its named points, written by `just parts cage nose` from `target.spec`. The check is the exam, through `just parts check nose`: mean 0.092 mm and largest 0.646 against 0.285 and 1.201, the gap being the engine's smoothing of the cage; one measure, the columella's share of base to tip, reads 0.605 against 0.633, 0.029 off where its mark is 0.027. `contours.spec`, `cage.spec` and `views.spec` are gone, and the tracings give the maquette nothing; the photographs are the judge sheet's other column only. Not done yet: the range and the motions as settings of this member (the axis targets and motion fields are this same mesh with its points moved), the list, the cold look and the folio. Known of the picture: the nostrils are MakeHuman's shallow dishes, the patch's border is ragged where it was cut from the head, and the views' movies still frame the old maquette, so the profile is cut at the top.

**Grounding made outside the chain** (`spikes/outside-in/README.md`, steps 9b and 9g). The nose's atlas, `spikes/outside-in/nose/nose.atlas`, names 28 places and 20 measures on MakeHuman's skin; the yardstick, `spikes/outside-in/nose/nose.yardstick`, gives each measure's plain value, spread and range over 400 sampled heads, and the eight measures and four main axes that tell one nose from another. Where it overlaps section 3 the two agree: width over height 0.72 against 0.73, the tip's stand-off 0.31 against 0.30, the strip-to-lip angle 92 against 100 degrees. The root's angle reads 148 against 136, the two ruled a little differently. The yardstick's range is MakeHuman's sliders', not people's.

**Decided 2026-12-18 (the user's).** The cartilage and muscles need not be real: they are plausible pieces in Liven's manner that move the skin when pulled, as the skull's are. The skin is judged from Block on by one plain test, that it reads as skin and not plastic, and it is drawn in the engine's materials (`skin-fair`, `skin-deep`, `flesh`, `fat`, `cartilage`, `bone`), as are the pieces under it.

**Carried to Design, 2026-12-18 (the user's).** Design must settle each of these, and Block is judged by them:

- **The atlas's places on our own nose.** The model's cage carries the atlas's 28 places as named points (`root`, `tip`, `base`, `wing-r`, and the rest in `spikes/outside-in/nose/nose.atlas`), so the 20 measures are read on it by name and the caricature's sliders have something to move. A place the cage cannot name is said, with what stands in for it.
- **The exam.** The nose is scored against the targets in `spikes/outside-in/nose/targets/` by a command that prints its distance from each in mm and fails over a mark; the innards' params are the handles that take it from one target to another.
- **The seam.** The nose sits in a head. Its skirt meets the skin around it along the atlas's region border, and the join must show no line in tone or outline from any view. How it is joined is proved on a small member before the block-in.
- **The muscles.** Each motion of section 3 has a param that pulls a part, checked against its motion field in `spikes/outside-in/nose/motions/` where MakeHuman has one, and against section 3's ruled pairs where it has none.
- **The creatures stay reachable.** They are deferred, not dropped: no param, named place or check may assume a human nose or MakeHuman's mesh.

**The flat attempt, 2026-12-16, superseded.** Folios `notebooks/nose/13-aim-views.liven` and `14-aim-motion.liven` were plotted from points chosen by hand and failed five cold looks, the readers contradicting one another from round to round. The chain changed on that evidence to the maquette. Their layers, cuts and measures windows may be carried over the maquette's stills; their views are not.


## 5. Design

## 6. Block

## 7. Refine

## 8. Vary

## 9. Close

## Sent back

- 2026-12-17, from Visualize to Measure: catching up with the template: the contours (Measure). The aim is now a maquette built from traced contours (`parts/steps/visualize.md`), and section 3 has none.

- 2026-12-16, from Visualize to Gather: catching up with the template: the layers and the movers (Gather), the motions seen (Look), the motions' table (Measure). Gather added the two tables and seven rows of photographs, fetched by `just imagefind` into `scratch/nose/photos/` (flare, sneer, pinch, root-line, smile, horse-flare, dog-snarl).
 Look added "The motions, seen". Measure added the motions' table.
- 2026-12-16, from Measure to Gather: the flare and the sneer each have one pair that can be ruled; three are wanted. Wanted for each: one person, one camera and distance, square from the front, at rest and at full, both eyes in the frame. Three runs of each row's six are spent. When they are ruled the state goes to Visualize.
 Fetched, three runs a row, all six now spent: flare `au38` (kept 11), `dilation` (none) and `angry` (kept 20); sneer `au9` (kept 01), `wrinkler` (none) and `levator` (none). Two square front pairs with both eyes came: `sneer/au9/01` and `flare/angry/20`, the second an anger that flares and lifts both, so it serves both rows. `flare/au38/11` is one nose at rest and dilated in one frame but shows no eyes. Refused: `flare/angry/12`, a video thumbnail whose flared half looks retouched.
 Measure ruled both rows on three pairs each (grids `m-sneer-e-*`, `m-anger-a-*`, `m-flare-e*`; pairs copied into `scratch/nose/motions/` as `sneer-e`, `anger-a`, `flare-e`), and the state went to Visualize.

## Appendices

- `notes/skin/nose.md`: the rule sheet (R3): borders, anchors, forms 0 to 12, creases, the 26 carried measures and six people's rows ruled off photographs, how each is read, motion, sources.
- `notes/skin/nose-study-human.md`: how skin lies on a person's nose; section 8 the outer-surface measures (widths, heights, the view from below).
- `notes/skin/nose-study-range.md`: the range across people; its last table each measure's range.
- `notes/skin/nose-study-creatures.md`: the five creatures' noses.
- `notes/skin/nose-architecture.md`: one nose for the person and the five creatures, on paper; the order to build the creatures' frames.
- `notes/skin/nose-frame-readings.md`: B3a, the frame of bone and cartilage, and what it assumes.
- `notes/skin/nose-ring-readings.md`: B3b, the lower cartilage drawn from the nostril ring, and what it assumes.
- `notes/skin/nose-readings.md`: the first skin quest, by cast, failed.
- `notes/skin/nose-skin-readings.md`: the second skin quest (B3): the bare cast sheet (a bag), the written surface's proof (a muzzle), the stock, the proportions and a small member showing a wing as a tube open at its nostril.
- `notes/skin/nose-card.md`: that quest's second card, written before this chain; not approved, and overtaken by it.
- `notebooks/nose/`: folios 00 to 12: the plain, narrow, broad, humped and snub person, dog, cat, cow, horse and mouse, the parts, six settings; drawn into its `out/`.
- `scratch/nose-rules/photos/`: the photographs, by view: human front 10, three-quarter 11, profile 26, from below 5, sections 13; dog 17, cat 17, cow 17, horse 19 (and 2 of an open nostril), mouse 12; sources in `manifest.md` and each folder's `SOURCES.md`.
- `scratch/nose-skin/`: the second skin quest's rounds, judge and measure scripts, the reference board (`board/board.png`, sixteen photographs), its pair crops (`pairs/`), 44 more from below and 2 others fetched before its stock (`photos/`), and the small members (`small/`).
- `scratch/nose/photos/`: the photographs Gather fetched from Pexels and Unsplash: `narrow/` 3, `broad/` 1 and `upturned/` 4, each with its page and license in `manifest.md`.
- `scratch/nose/`: Look's reference set (`pairs/`, `ends/`, `creatures/`), its contact sheets (`out/look/`) and `tools/montage`; also an earlier session's skull trial files.
- `scratch/nose-frame/`, `scratch/nose-ring/`: B3a's and B3b's judge, depth and number scripts.
- `scratch/nose-architecture/`, `scratch/nose-range/`, `scratch/nose-research/`: the architecture's proof, the range study's tools, and the sources' texts.

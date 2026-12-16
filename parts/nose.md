# Nose

**State:** Measure · **Sits on:** no batons yet; the skull (`reels/props/skull.toml`), the eye (B1), the brow (B2), the nose's frame of bone and cartilage (B3a) and its nostril ring (B3b), each in its readings (Appendices) · **Next asks the user at:** Visualize

## The charter

We make high-quality, fully rigged puppets of people and animals, seen from any view and animated. Each component is one model, flexible and parameterized; a person, a creature and a named individual are each a setting of it. A model is sculpted a step at a time, by math and procedure within what the engine can do, toward a naturalistic result. Every step is measured by one question: **shown cold, with no caption, does the picture look like the real thing?** Large forms come first. A step that improves a number while that answer is still no has not moved the work. Where the engine or an earlier part is in the way, it is changed, not worked round.

## 1. Gather

**The photographs on hand.** One row a view, an end of the range or a creature. Two short names are used below:
- `nose-rules/` is `scratch/nose-rules/photos/`. Its sources are in its `manifest.md` and in each folder's `SOURCES.md`.
- `nose/` is `scratch/nose/photos/`, fetched in this step. Its sources are in `nose/manifest.md`.

| Row | Folder | How many | Manifest |
|---|---|---|---|
| Front | `nose-rules/human-front` | 10 | `SOURCES.md` |
| Three-quarter | `nose-rules/human-three-quarter`, and profile's c19 and c24 | 11 + 2 | `SOURCES.md` |
| Profile | `nose-rules/human-profile` | 26 | `SOURCES.md` |
| From below | `nose-rules/human-base`, and `scratch/nose-skin/photos/below` | 5 + 44 | `SOURCES.md` in each |
| Narrow | front 17, and `nose/narrow` | 1 + 3 | `nose/manifest.md` |
| Broad | front 15 and 22, three-quarter 10, and `nose/broad` | 3 + 1 | `nose/manifest.md` |
| Upturned and small | profile c01 and c20, and `nose/upturned` | 2 + 4 | `nose/manifest.md` |
| Long and fleshy | profile c03, c04 and c05, and three-quarter 08 | 4 | `SOURCES.md` |
| Dog | `nose-rules/dog` | 17 | `SOURCES.md` |
| Cat | `nose-rules/cat` | 17 | `SOURCES.md` |
| Cow | `nose-rules/cow` | 17 | `SOURCES.md` |
| Horse | `nose-rules/horse`, and `horse-open` | 19 + 2 | `SOURCES.md` |
| Mouse | `nose-rules/mouse` | 12 | `SOURCES.md` |

**What it is made of.** All of this is in `notes/skin/nose.md`; sizes are in mm on the plain person.

1. **Bone.** Under the upper third lie the two nasal bones. They are 21 to 26 long, about 7 thick at the root and about 2 at their end (form 0).
2. **Cartilage.** Under the middle third, the upper side cartilages stand on the middle wall. Under the tip are the two lower cartilages. Their outer legs stand 5 to 13 above the nostril's rim (form 0).
3. **The wing.** The wing's lobe has no cartilage. It is skin woven with muscle, with a little fat (forms 0 and 8; from abstracts, unconfirmed).
4. **Depth, bone to skin.** 6 at the root, 4.5 half way down the bones, 3 at their end, 13.5 under the nose and 10 beside the wing (form 1).
5. **The skin alone.** About 4 at the root. 1.9 at the bones' end, its thinnest place. 3.3 at the tip and on the strip (form 1; CT, one series of 60).
6. **What moves it.** `dilator_naris` flares the wing and `nasalis` pinches it in. `levator_alae` lifts the wing and the lip. `procerus` draws the root's skin down (section 8).
7. **Where it ends.** At the root, the brow's border. At the side walls, the eye's inner corner and the cheek. Behind each wing, the crease. Under the strip, the lip (section 1).
8. **The creatures.** The face runs on to the nose as its end, a dome as wide as the muzzle. A dog's and a cat's is a bare pad. A cow's is one wet plate with the lip. A horse's has soft wings and no pad (forms 10 and 11; `notes/skin/nose-study-creatures.md`).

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
- `scratch/nose-skin/photos/below` mixes angles. Its steepest views are nearer 70 degrees than 60.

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

## 4. Visualize

## 5. Design

## 6. Block

## 7. Refine

## 8. Vary

## 9. Close

## Sent back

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

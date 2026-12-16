# The nose's skin: card

Step B3 of the run in `docs/creatures.md`; the quest `nose-skin`. Study: `notes/skin/nose.md` (the rule sheet), `notes/skin/nose-architecture.md`, `notes/skin/nose-study-human.md`, `nose-study-range.md`. Readings: `notes/skin/nose-skin-readings.md`. Drafted 2026-12-15; approved by the user's go the same day.

**Superseded 2026-12-15. Not a card to build from.** Its proof failed (`notes/skin/nose-skin-readings.md`, "The proof"), and `docs/quests.md` changed the same day: a card now needs a pair photograph for each view, the proportions ruled off the photographs as its first numbers, the cold look as item 1, and a block-in as the first line of its construction. The quest is back at the study for those. What below is still good is carried into the new card: the goal, the charter's answers, the board, items 2 to 18, the defaults and the scope. What is replaced: section 4's "hardest piece", and the proof run on it.

## 1. The goal

On the plain person's skull, with the eyes and the brow already round it and nothing else of the face, there is a nose of skin that a stranger calls a nose at once from the front, from three-quarters, in profile and from below, and that looks at home beside the photographs on the reference board.

## 2. The charter's four questions

1. **One model.** One skin over the one frame (B3a, B3b). No second nose for any person; the old outer form is what it replaces.
2. **Named measures.** The carried measures of the outer nose keep their names. The skin adds `nose_thick` and four reaches (`wing_crease`, `wing_above`, `tip_notch`, `nose_groove`), each with a range and the plain person at its default.
3. **Any view, and moving.** Judged from six views. Each wing is carried by its nostril's part, so a flare moves the wing and not the whole surface.
4. **Carries by measures.** A narrow, a broad, a thin-skinned and a thick-skinned nose are the same surface at other settings, and hold. The creatures need frames of their own first and are a later step.

## 3. The reference board

`scratch/nose-skin/board/board.png`, sixteen photographs of real noses, four a row:

| Row | View | What to see in it |
|---|---|---|
| 1 | Front | The back as a lit ridge, the tip as a round, a wing each side standing off the tip with a soft line above it, and the nostrils as two dark shapes under the tip |
| 2 | Three-quarter (the first cell nearer a profile) | The far wing hidden by the tip, the near wing as a lobe with the crease behind it, the side wall running smoothly out into the cheek |
| 3 | Profile | The back's line, the break above the tip, the strip hanging a little below the wing's rim, the nostril as a dark slot, the crease behind the wing |
| 4 | From below | Two open nostrils, each a teardrop with its point toward the tip, the strip between them, thin rims, and the wings' feet meeting the lip |

The photographs are in `scratch/nose-rules/photos/` and are deleted at the close.

## 4. The construction

**The skin is written piece by piece, and the frame checks it** (playbook 7).

- One surface, a mesh of rings in space whose formula is a sum of terms, one a piece, in the outer nose's own address (`nfW`, `nft`, `nfa`, `nfd`), blended by smooth weights so there is no seam.
- The pieces, from `notes/skin/nose.md` section 3: the back over the bones; the back over the upper cartilages; the side walls; the tip over the two bends and the pad; the strip; the wings, written outright as walls round the nostril's air, since a wing's lobe has no cartilage; the crease behind each wing; the sills and the underside; the nostrils' rims.
- The nostrils are open reliefs with a `rim` that turns in. Each wing is a region carried by its nostril's part.
- The nose's muscles are reseated on the frame, under the skin. This reopens their layout.
- The frame is read under each piece by `liven measure`, against the depths of the rule sheet's form 1.

**Ruled out:** a cast, a wrap, an offset or any other envelope over the frame or the muscles. A cast is used in one place, the skirt, where the outermost rows run out onto the bare bone of the face.

**The hardest piece, for the proof:** one wing with its nostril and the strip beside it, seen from 60 degrees below and from three-quarters, beside rows 2 and 4 of the board. It is where both casts failed, and where the surface has nothing under it to follow.

## 5. The judge sheet

The plain person's real skull with B1's eyes and B2's brow, by `scratch/nose-skin/judge.zsh`. Six views: front, three-quarter from each side, true profile, 35 and 60 degrees below. Upper row with the skin; lower row the same skull with the bare frame. Each cell 1000 px, the nose at its middle. Judged beside the reference board.

## 6. The acceptance list

Every item is met, or the work is not handed over.

**By looking, beside the board:**

1. From the front it reads as a nose with no caption: a back, a tip, and a wing each side. It is not a beak, a tent, a plate, a mask or a muzzle.
2. From below there are two open nostrils, dark inside, each a teardrop pointing toward the tip, with a strip between them and a thin rim round each.
3. Each wing is a rounded lobe with a crease behind it where it meets the cheek, seen at three-quarters and in profile.
4. In profile the back's line, the break above the tip and the tip's round read as on row 3, and the strip shows a little below the wing's rim.
5. The surface is smooth: no facet, step, seam, slash of shade, spike or loose patch, in any of the six views.
6. Nothing shows through or stands out of it: no bone, cartilage, muscle or inside color.
7. Its edges lie down: the skin runs out onto the cheek, the lip and the root with no edge in the air, and laps the brow's skin and each eye's with no gap.
8. The underside is finished: sills, the wings' feet and the strip's foot meet the lip, with no flat cap and nothing jutting under the nose.

**By number, read on the drawn surface:**

9. No crossing, and no fold past 120 degrees, by `liven measure`.
10. No vertex of the frame, the face's bone or a muscle through the skin from the six views; none by pixel over the whole picture.
11. Depth over each piece of the frame within 0.5 mm of form 1's table times `nose_thick`; within 1 mm at the border (6), under the nose (13.5) and beside the wing (10).
12. Across the wings 34.2 mm, and the tip and the base on the carried outline, each within 0.5 mm.
13. The root 9 to 14 mm ahead of the cornea and behind the brow's crest.
14. Items 9 and 10 also hold at four other settings: `nose_w` low and high, `nose_thick` 0.7 and 1.4. Each of the four is drawn once and looked at.
15. **The kinds sheet.** The named kinds of nose are each a setting of the measures and nothing else, by the places in the range of `notes/skin/nose.md` section 5 and `notes/skin/nose-study-range.md`: straight (Greek), humped (Roman), hooked (hawk), snub, upturned (celestial), broad (Nubian), fleshy or bulbous, and crooked. Each is drawn in profile and at three-quarters on one sheet. Items 5, 6, 9 and 10 hold on every one, and the blind critic, given the eight names and the eight unlabeled noses, matches at least six. A kind that fails for want of a measure gets the measure; none gets a form of its own.

**What must not move:**

16. With `nose_skin` at 0, `./check-looks` shows no look changed.
17. `just skin` is green before and after, the eye's, the brow's and the ring's bounds as they stand.
18. The skull with the nose drawn loads within twice the skull with the eyes and brow drawn. A frame in which only the wings move paints within three times a frame at rest.

## 7. Defaults

Taken without asking, and listed at the review.

- **Where the skin and the old outer form disagree,** the frame and the looked-up depths win. The user settled that the frame stays true to its looked-up sizes; the skin is wider over the wings' upper part.
- **Where a depth is off,** whichever is wrong is mended at its root, the skin's term or the frame. Mending the frame reopens B3a or B3b by the quest rules.
- **Where the eye's inner edge or the brow's border is in the way,** it is stood out or moved, and that part passes again on its own sheet.
- **Where a looked-up number was not found** (the side wall's depth, the wing's thickness), the value that reads right beside the board is taken and recorded as a best guess.
- **The nostril's shape** follows row 4 of the board, a teardrop, where the rule sheet's flat proof drew a blunt oval.
- **An engine gap** is mended in the working tree, isolated on a small member first, with `./check-looks` run after. The uncommitted change in `Sources/LivenKit/Wraps.swift` from the first hour stays and gets its test and its paragraph at the close.
- **The lip and the cheek beside the nose** are not built yet. The skirt runs onto bare bone at the neighbor's looked-up depth and is judged only for lying down; the cheek and the mouth will meet it later.

## 8. Out of scope

| What | Where it goes |
|---|---|
| The five creatures' noses | their frames first, by `notes/skin/nose-architecture.md` section 5, then a card of their own |
| Jobs's nose, ruled against photographs | a step of its own after this one |
| Each measure swept alone from its low end to its high (the variants sheet) | the same later step as the brow's and the eye's ranges; the named kinds are in this card, item 15 |
| The nose joined to the eye and brow as one surface | J1 |
| The lines a pull makes on the side wall and the root | M3 |

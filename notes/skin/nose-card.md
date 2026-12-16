# The nose's skin: card

Step B3 of the run in `docs/creatures.md`; the quest `nose-skin`. Study: `notes/skin/nose.md` (the rule sheet), `nose-architecture.md`, `nose-study-human.md`, `nose-study-range.md`. Readings, with the stock under "On record": `notes/skin/nose-skin-readings.md`. Drafted 2026-12-15, second card; it replaces the first, whose proof failed as a muzzle (the first is in git history).

## 1. The goal

On the plain person's skull, with the eyes and the brow already round it and nothing else of the face, there is a nose of skin that a stranger, shown it cold beside a photograph, takes for a real nose from the front, from both three-quarters, in profile and from below.

## 2. The charter's four questions

1. **One model.** One skin over the one frame (B3a, B3b), made of the same five pieces on every nose. The old outer form is what it replaces.
2. **Named measures.** The carried measures of the outer nose keep their names and set the pieces. The skin adds `nose_thick` and four reaches (`wing_crease`, `wing_above`, `tip_notch`, `nose_groove`), each with a range, the plain person at its default.
3. **Any view, and moving.** Judged from six views. Each wing is a piece in its nostril's part, so a flare moves the wing and nothing else.
4. **Carries by measures.** A narrow, a broad, a humped and a snub nose are the same five pieces at other settings (item 16). The creatures need frames of their own first and are a later step.

## 3. The reference board

`scratch/nose-skin/board/board.png`, sixteen photographs of real noses, four to a row:

| Row | View | What to see in it |
|---|---|---|
| 1 | Front | The back as a lit ridge, the tip as a round, a wing each side standing off the tip with a soft line above it, the nostrils as two dark shapes under the tip |
| 2 | Three-quarter (the first cell nearer a profile) | The far wing hidden by the tip, the near wing as a lobe with the crease behind it, the side wall running smoothly out into the cheek |
| 3 | Profile | The back's line, the break above the tip, the strip hanging a little below the wing's rim, the nostril as a dark slot, the crease behind the wing |
| 4 | From below | Two open nostrils, each a teardrop with its point toward the tip, the strip between them, thin rims, and the wings' feet meeting the lip |

## 4. The construction

**The skin is written, piece by piece, and the frame checks it** (playbook 7). Each piece is a mesh of rings in space, a `fn (round, along)` written in the outer nose's own address (`nfW`, `nft`, `nfa`, `nfd`) at form 1's depths over the frame. No edge meets another exactly: the pieces lap, each shaded `into` the one it crosses over `meld` px (playbook 9).

1. **The block-in: five large forms**, at the proportions of section 6, with no detail. The proof is run on these alone.
   - *The back and side walls*: one wedge from the root to just above the tip, narrow at the root (two thirds of the wings' width) and widening down to the bony base (80% of it), its back a rounded ridge, its flanks laid down into the face's bone and buried there.
   - *The tip*: a ball at the outer nose's tip, lapping the wedge's end.
   - *Two wings*: each a short tube round its nostril's air, its wall full at the back and outside (5.3 mm) and thin at the front and toward the strip (2.6), its upper end buried in the wedge and the tip, and its foot **open: the nostril is the tube's own open end**, its inside seen dark. Each is in its nostril's part.
   - *The strip*: a rounded bar from under the tip back to the lip, between the two wings' inner walls.
2. **The forms within**, the largest first: the crease behind each wing where it meets the side wall (`wing_crease`), the crease above it (`wing_above`), the break above the tip, the root's saddle, the bones' end, the tip's two domes (`tip_notch`).
3. **Openings, edges and joins:** the nostril's rim as the tube's open end with a `rim` wall and `hollow`, its outline a teardrop pointing at the tip; the sills and the wings' feet onto the lip; the upper edge under the brow's skin; the eye's still skin stood out along its inner border to lap under the side wall (R3, question 4); the flanks and the foot laid into the bone.
4. **Cleanliness:** folds, crossings, tone islands, depths, `soften`.

**Ruled out:** a cast, a wrap, an offset or any other envelope over the frame or the muscles, anywhere, the skirt included (the flanks are laid into the bone, as the brow's edges are); one closed surface for the whole nose with a cap under it (the first card's muzzle); a nostril as a relief or as art on a cap.

**What it leans on**, each tried before this card on a small member (`scratch/nose-skin/small/props/wing-tube.toml`) or by an earlier part:
- *A tube's open end as an opening.* A mesh of rings in space left open at its foot, with `rim`, reads from below as an opening with a wall round it and its inside dark, with no relief (`scratch/nose-skin/small/out/ground-tube-below.png`, `ground-tube-q.png`). This replaces both of the first card's leans: the relief on packed rows and the skirt's cast.
- *`into` and `meld` between two meshes of rings in space*: taken by the engine and drawn, on the same member.
- *Edges laid into bone*: the brow's (B2).
- *The frame*: B3a and B3b as they passed, the outer legs' rear standing 1.8 mm outside the old side wall by the user's decision of 2026-12-14, so the wings are fuller there than the old form.
- *The nose's muscles reseated on the frame* under the skin, which reopens their layout (`#muscle-nose-ears`).

## 5. The judge sheet

The plain person's real skull with B1's eyes and B2's brow, the old outer nose hidden, drawn by one script, `scratch/nose-skin/judge.zsh <round>`, into `scratch/nose-skin/out/<round>/judge.png`. Six views, each a 700 px cell with the nose at its middle, beside its pair photograph from `scratch/nose-skin/pairs/` at the same crop and size:

| View | Model | Pair photograph |
|---|---|---|
| Front | `f` | `f.png` (front 07) |
| Three-quarter | `q`, turned 40 degrees | `q.png` (profile folder c19, about 40 degrees) |
| The other three-quarter | `q2` | `q2.png`, the same photograph mirrored |
| Profile | `s` | `s.png` (profile c15) |
| 35 degrees below | `b35` | `b35.png` (base 12) |
| Steeply below | `b`, 60 degrees | `b.png` (base 09, nearer 70 degrees, the steepest on hand) |

The script prints the proportions of section 6 read on the model beside their ranges.

## 6. The acceptance list

Every item is met, or the work is not handed over.

**The cold look:**

1. Shown cold, with no caption, the sheet's model reads as a real nose: a fresh agent shown only the sheet answers "yes". It is not a beak, a tent, a plate, a mask or a muzzle.

**By looking, beside the board:**

2. From the front: a back, a tip, and a wing each side standing off the tip, with the nostrils showing as two dark shapes under it.
3. From below: two open nostrils, dark inside, each a teardrop pointing toward the tip, with a strip between them and a thin rim round each.
4. Each wing is a rounded lobe with a crease behind it, seen at three-quarters and in profile.
5. In profile the back's line, the break above the tip and the tip's round read as on row 3, and the strip shows below the wing's rim.
6. The surface is smooth: no facet, step, seam, slash of shade, spike or loose patch, in any view.
7. Nothing shows through or stands out of it: no bone, cartilage, muscle or inside color.
8. Its edges lie down: the skin runs out onto the face, the lip and the root with no edge in the air, and laps the brow's skin and each eye's with no gap.
9. The underside is finished: sills, the wings' feet and the strip's foot meet the lip, with nothing flat and nothing jutting.

**The proportions, read on the model as on the photographs** (the readings, "On record", say where each was ruled):

10. Width across the wings over the nose's height, root to the strip's foot (the index): 0.64 to 0.88; plain 0.73.
11. Width between the wings' feet over the width across the wings: 0.58 to 0.72.
12. The root's width over the width across the wings: 0.55 to 0.75.
13. P1, the tip forward of the base over the eyes' line to the base: 0.25 to 0.56; the plain setting's own value within 0.03.
14. The tip's rise over the same: 0.19 to 0.29.
15. From below: the strip to the tip's lobe, 1.5 to 2.2 : 1; the nostril to the tip's lobe, 1.6 to 2.4 : 1; the outline's length over its width at the wings, 0.7 to 1.0.
16. In profile: the strip showing 1 to 4 mm below the wing's rim; the angle at the root 120 to 150 degrees; the break above the tip 9 to 17 degrees.
17. From the front: the nostrils' seen height over the width across the wings, 0.02 to 0.12.

**By number, read on the drawn surface:**

18. No crossing, and no fold past 120 degrees, by `liven measure`.
19. No vertex of the frame, the face's bone or a muscle through the skin from the six views; none by pixel over the whole picture.
20. Depth over each piece of the frame within 0.5 mm of form 1's table times `nose_thick`; within 1 mm at the border (6), under the nose (13.5) and beside the wing (10).
21. Across the wings 34.2 mm, and the tip and the base on the carried outline, each within 0.5 mm.
22. The root 9 to 14 mm ahead of the cornea and behind the brow's crest.
23. Items 18 and 19 also hold at four other settings: `nose_w` low and high, `nose_thick` 0.7 and 1.4, each drawn once and looked at.
24. **The kinds sheet.** Straight, humped, hooked, snub, upturned, broad, fleshy and crooked, each a setting of the measures and nothing else, drawn in profile and at three-quarters on one sheet. Items 6, 7, 18 and 19 hold on every one, and the blind critic, given the eight names and the eight unlabeled noses, matches at least six. A kind that fails for want of a measure gets the measure; none gets a form of its own.

**What must not move:**

25. With `nose_skin` at 0, `./check-looks` shows no look changed.
26. `just skin` is green before and after, the eye's, the brow's and the ring's bounds as they stand.
27. The skull with the nose drawn loads within twice the skull with the eyes and brow drawn. A frame in which only the wings move paints within three times a frame at rest.

## 7. Defaults

Taken without asking, and listed at the review.

- **Where the skin and the old outer form disagree,** the frame and the looked-up depths win; the skin is wider over the wings' upper part.
- **Where a depth is off,** whichever is wrong is mended at its root, the skin's piece or the frame. Mending the frame reopens B3a or B3b by the quest rules.
- **Where the eye's inner edge or the brow's border is in the way,** it is stood out or moved, and that part passes again on its own sheet.
- **Where a looked-up number was not found** (the side wall's depth, the wing's thickness), the value that reads right beside the pair photographs is taken and recorded as a best guess.
- **A proportion whose range was ruled on few photographs** (items 12, 15's outline, 17) is widened to the photographs on hand if the cold look says "yes" and the number is just outside, and the widening is recorded.
- **An engine gap** is mended in the working tree, isolated on a small member first, with `./check-looks` run after. The uncommitted change in `Sources/LivenKit/Wraps.swift` from the first hour (a mesh of rings in space as a cast's source) is no longer leaned on; it is kept or taken out at the close, by whether anything uses it.
- **The lip and the cheek beside the nose** are not built yet. The skin is laid into bare bone at the neighbor's looked-up depth and judged only for lying down.

## 8. Out of scope

| What | Where it goes |
|---|---|
| The five creatures' noses | their frames first, by `notes/skin/nose-architecture.md` section 5, then a card of their own |
| Jobs's nose, ruled against photographs | a step of its own after this one |
| Each measure swept alone from its low end to its high (the variants sheet) | the same later step as the brow's and the eye's ranges; the named kinds are item 24 |
| The nose joined to the eye and brow as one surface | J1 |
| The lines a pull makes on the side wall and the root | M3 |

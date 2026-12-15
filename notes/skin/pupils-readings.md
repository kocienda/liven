# The pupils on Leonardo's rule: the quest's readings

A quest (`docs/quests.md`) from 2026-12-15. It reopens B2 (`notes/skin/brow-readings.md`), whose socket was turned to
`orbit_turn = 55.8` and set the pupils 0.374 of crown-to-chin apart, and with it B1's gate. Rounds are `p1`, `p2`, ...
under the ignored `scratch/pupils/out/`.

## The goal

Agreed with the user on 2026-12-15.

> The plain person's pupils stand on Leonardo's rule, 0.294 of crown-to-chin apart, and the forehead, brow and temple
> still read as B2 passed them, from the front, three-quarter and profile.

What that means in the picture:

1. **The pupils on their rule** on the skull notebook's measuring sheet (folio 3), ±151 px about the head's middle,
   with a gap of bone between the orbits over the nose's root.
2. **The brow's skin passes again as B2 passed it**: it reads as the upper third of a face, the brow's roll standing
   over the eyes and the skin falling back under it before the lid, nothing through it, no fold.
3. **The gate green**: `Scripts/check-skin.sh`, both skins at the five settings and the eye's nine pictures, at the
   new orbit and with no bound loosened.

## The judge sheet

`scratch/pupils/judge.sh <round>`: B2's judge sheet (`scratch/brow/judge.sh`) drawn from the quest's skull,
`scratch/pupils/props/skull.toml` (the tree's with the round's change; the other members are links to
`reels/props/`), the brow's skin on above and off below, from the front, the outer three-quarter and the side, 800 by
600 a cell. Beside it B2's last kept sheet, `scratch/brow/out/q120/judge.png`, and the tree's skull drawn the same
way, `scratch/pupils/out/tree/judge.png`.

`scratch/pupils/pupils.sh <round>`: folio 3 drawn with the quest's skull and the pupils found in its front view.

`scratch/pupils/gate.sh <round>`: `Scripts/check-skin.sh` run on the quest's skull, its measure files copied beside it
(`scratch/pupils/*.measure.toml`), its pictures in `out/gate-<round>/`.

The quest works on a copy of the skull so the tree's gate stays green for the sessions drawing the head meanwhile; what
passes is written into `reels/props/skull.toml` at the end.

## Rounds

### start. The orbit made smaller and turned in

`orbit = 0.085` (was 0.1), `orbit_turn = 43.5` (55.8), `eye_size = 0.82` (0.7), so the eye is the size it was.
Pupils ±152 and ±151 px, on the rule. `scratch/pupils/out/start/judge.png` beside `out/tree/judge.png`: the bare row is
right, two orbits with bone between them. The skin row fails: the brow's roll is flatter over each eye than the tree's,
the dark band of the brow's underside reaches down to the cheek at the sides from the front, and in profile the eye
sits deep under the brow. The gate: brow-skin shows 93, 99, 121, 87, 100 against 20, with folds past 120 degrees at
heavy-gaunt (128.8) and neanderthal (126.6); still-skin folds once at brow05 (124.5); the eye from the outer
three-quarter shows 1 px of the face's bone, open, half and shut. What shows through the brow's skin on the plain person is
75 vertices of the face, the orbit's rim above and outside each eye, up to 13.4 px (12.1 mm) in front of the skin,
11 of the procerus between the brows, as far, and a few of the temple's muscle and the eye's ring.

### Diagnosis (no change). Where the skin passes behind the rim

Tone maps from the front (`scratch/pupils/map.measure.toml`, `out/start/map.txt` beside `out/tree/map.txt`) and a
sweep of the three numbers one at a time: the turn alone does it (turn 43.5 at orbit 0.1 shows 53/54/38/52/55; the
orbit and the eye's size at turn 55.8 pass). With the orbit turned in, the eye's still skin moves 8 px toward the nose
(its outer edge from x 52 to 44), and the brow's skin, whose lower border below column 18 is a straight blend in space
from the arch to the still skin's lower-outer corner (`bwBp`), now passes behind the face's lateral orbital rim around
[50, -25, 77]: its skirt up to 6.8 px inside the bone.

### p1. The skirt below column 18 not tucked in (taken out)

The skirt's inward step (`bsd + 1` mm) faded out below column 18. Shows fell to 43–64 but the skirt crossed the
border's rings: 32–45 crossings, folds to 180 degrees. Halfway (`0.4` to `0.9` of the step): shows 68–91, folds past
120. Failed; out.

### p2. The border below column 18 stood off the bone (kept)

`bwout(p, k)`: the border's place pushed out along its line from the brow's center until it stands `bsd` over the bone
there (`bkr` and the face's stand `bfx`), by a share `k`, `pk` = 1 up to column 14 and fading to nothing by 18. Plain
shows 93 to 40, sharpest 117 to 98 degrees; no crossings at any setting.

### p3. The same at the nose's root (kept)

`bwout` on the root's stretch, columns 41 to 48, faded in over 41–44 (`pk2`). Procerus 11 to 3; plain 40 to 32.

### p4. The skirt hung lower at the corner (taken out)

The skirt below column 18 dropped 2–8 mm more toward the corner. It tears where it meets the eye's skirt at column 18:
84–154 crossings. Failed; out.

### p5. The stand-off carried onto the lap (kept)

The fade of `bwout` moved past column 18 by `pk4` columns, onto the first columns of the border that laps the still skin.
At `pk4` 1.4: shows 18/20/14/16/21, sharpest 87.7–90 degrees. At 1.6 neanderthal's sharpest rose to 102.

### p6. The stand-off faded in from the arch (taken out)

The temporalis that shows from the side in the gaunt settings (up to 26.8 px) is no part of the border: fading `bwout`
in over columns 2–8 changed nothing. It was there at the start. Out.

### p7–p9. The crease at column 19 (taken out, then a diagnosis)

One edge at ring 2.9, column ≈19, on the mirrored side, between the border and the step ring under it, creased past 95
degrees whenever the stand-off reached further onto the lap. Widening the fade's end (p7) cut shows to 9–14 but creased
it to 102–107; lifting the eye's skirt with the border (p8) changed nothing; a soft maximum in `bwout` (p9) cut shows
to 1–5 but creased it to 104–113, and even 0.5 mm of softness lifts the lapped border off the still skin and folds it
past 120. All out. The crease is where the skirt changes from the radial tuck to the eye's own surface over columns
18–21 (`bwlam`).

### p10. A millimeter more over the root (kept)

`pkp` = 1: the root's stretch lifted 1 mm more along its line from the brow's center, over the procerus that lies on the
nose's bones. Brow-skin passes at every setting: shows 15/18/14/14/18, sharpest 87.7–90, no folds, no crossings.
The gate then: still-skin brow05 folds once at 124.5 (its own inner corner, at the start too), and the outer eye 1 px.

### p11. `eye_size` 0.8 (kept, with p13)

The still skin's fold at brow05 comes with the eye's size alone: 0.74 to 0.8 are clean at every setting, 0.82 folds one
edge at the inner corner (the vertex count jumps there, 3,033 to 4,389). At 0.8 brow-skin neanderthal creased 100.8 at
the column-19 edge.

### p12. The stand-off's fade begun earlier (taken out)

Shows rose to 25–67 and every crease sharpened. Out.

### p13. The skirt's change eased over two more columns (kept)

`bwlam` from `smooth(18, 21)` to `smooth(17, 22)` (`pkl` = 1). Brow-skin passes at every setting and at every eye size
from 0.78 to 0.84: shows 15/19/14/16/18, sharpest 87.7–92. Still skin passes. Pupils on folio 3: −152.8 and 151.8
against ±151.4. `out/p13/judge.png` beside `out/tree/judge.png`: the eyes sit closer and the skin covers forehead, brow
and temples as before, with no bone or tear; the brow's overhang over the near eye in three-quarter and its roll in
profile are a little less than the tree's.

Left: the outer eye, 1 px of the face's bone, open, half and shut (`scratch/pupils/outer.sh`, the pixel at [215, 749]).
At 8 times (`out/outer/t-wide.png`, `noskin-wide.png`) it is a tooth on the lower edge of the nose's bridge, a facet of
the face's mesh, which the far eye's still skin now passes just under at the new orbit, closing one pixel of it off. No
param of the eye, the still skin or the orbit moves it; `nose_h` or `nose_from` changed by 0.002 either way clears it.

### p14. The nasal bones sampled 48 along (kept)

The diagnosis: `nasal_lean = 0` clears the pixel, so the tooth is the `nasal-vault` mesh's, not the face's. At
`stations = 12` a facet at the bones' open end hangs below the smooth surface, and the far eye's still skin, at the new
orbit, closes one pixel of bone behind it from the outer three-quarter. `stations = 48`, a sampling key no formula
reads, lays the end true and the pixel is gone. The gate (`scratch/pupils/gate.sh p14`) passes all 19 lines: brow-skin
shows 15/19/14/16/18, sharpest 87.7–92; still skin passes; every eye picture 0 px. The judge sheet
`out/p14/judge.png` is p13's.

### The nose's frame drawn again (no change)

Since B3a's nose-ring quest starts from the nasal bones, `scratch/pupils/nose-confirm.sh` drew nose-ring's judge sheet
with the lower row from this quest's skull (`out/nose/judge.png`): the frame matches B3a's in all four views by eye, and
only the orbits and the cheek beside them differ. `scratch/nose-ring/b3a/` should be copied from the tree again before
that quest's first round.

## The end, 2026-12-15

On the user's word that the goal is met.

- **Into `reels/props/skull.toml`**, the trial params folded away: the brow skin's lower border as `bwBr` (the old
  `bwBp`), pushed out to stand `bsd` over the bone by `bwout` with the share `bwBk` (all the way to column 15.4, off by
  19.4, and over the root from 41 to 44), 1 mm more over the root, `bwlam` eased over 17–22; `orbit` 0.085,
  `orbit_turn` 43.5, `eye_size` 0.8; the nasal vault's `stations` 48.
- **Castings.** `hu_orbit` 0.085 and `hu_orbit_turn` 43.5 in `reels/skull-castings.liven`; `eye_size` 0.7 pinned on
  `adult` and `dog`; `eye_size = "= mix(0.8, 0.7, $m)"` in `reels/skull-morph.liven` and `reels/skull-morph-motion.liven`.
- **Folio 3** notes the pupils on their rule (15 December) and draws them there.
- **Gate.** `Scripts/check-skin.sh` on the tree: 19 tests, none failed, the same numbers as p14.
- **Reopened and passed again:** B2 (`notes/skin/brow-readings.md`, "Reopened 2026-12-15") and B1's gate
  (`notes/skin/eye-plain-readings.md`, the same), with their rows in `notes/skin-run.md`.

What it assumes of later parts: the eye is 0.8 and its socket 0.085 at 43.5 on the plain person; a part built against
the eye's still skin or the brow's lower border starts from these.

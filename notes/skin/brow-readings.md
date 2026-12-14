# The brow, forehead and temple: the quest's readings

Step B2 of `notes/skin-run.md`, run as a quest (`docs/quests.md`) from 2026-12-13. Rounds are `q1`, `q2`, ... under the ignored `scratch/brow/out/`.

## The goal

Agreed with the user on 2026-12-13.

> With the eyes below it and nothing else of the face, the plain person's forehead, brow and temple read as the upper third of a living person's face from the front, three-quarter and profile, with no explaining.

What that means in the picture:

1. **It reads as flesh with thickness over a skull.** The brow's roll over the eyes, the forehead leaning back and turning at its sides, and the temple's shallow dish show as form in the tones, as on a real head under the same light.
2. **It looks like a forehead beside photographs of real ones**, looked at in `/tmp` only, each license read first, none kept.
3. **Nothing breaks the reading.** No bone or muscle through it, no fold, tear or loose shade, no edge in the air, the upper edge at the hairline, and it runs into the eye's skin as one face. These are faults that fail it; their absence is not a pass.

**It is the basis for what comes later.** Before the goal is called met, one proof sheet of the same surface, unchanged: a heavy brow and a gaunt temple by `brow_full` and `temple_full`; the forehead's and the frown's lines painted on it; a mole by address in all three views; a hairline band and a brow's body laid on it as stand-ins. A surface that looks right plain and falls apart there has not met the goal. The proof sheet is drawn at the end and when a round changes how the surface is made.

**Scope.** The plain person. The measures across their range, the five creatures and Jobs fitted are quests of their own after this one.

## The judge sheet

`scratch/brow/judge.sh <round> [props dir] [extra with]`. The real skull, `reels/props/skull.toml`, plain person, `muscles = 2, eye_bare = 1`: `brow_skin = 1` in the upper row, `brow_skin = 0` in the lower, from the front, the outer three-quarter (turn -40) and the side (-90). Each cell is drawn 1200 by 900 at skull size 1280 and kept in `scratch/brow/out/<round>/`; `judge.png` there is the six at 800 by 600. The round's `skull.toml` is copied beside it.

## Rounds

### start. The tree as B2 left it

`scratch/brow/out/start/judge.png`. Fails. A cap in nearly one flat tone: no roll, no turn, no dish. The upper edge is a wavy line on bare forehead bone; the rear edge a ragged upright cut far ahead of the ear with the temple's muscle bare behind it; the lower edge hangs over the cheek's arch and steps square across the root; a loose dark panel on the far temple from the front; flecks beside the eyes.

### q1. The upper border eased to its ring sooner

`smooth(0, 0.45, q)` in `bwTp`, so the border's rise beside the middle (0.6 mm, the scallops of the start sheet) would go. `scratch/brow/out/q1/judge.png`: a raised mesa across the middle with a step at each end, and a spike in profile. **Failed, taken out.** The scallop is the border running back up the dome faster than the dome falls away sideways; a level ring is not level from the front.

### q2. The upper border runs back slowly at first

`1 - pow(1 - min(1, q / 0.7), 3)` in place of the `smooth`, so the border leaves its ring as a cube and its height falls all the way from the middle (74.2 mm) to the rear corner (64.5), by probe. `scratch/brow/out/q2/judge.png`: from the front the upper edge is one arc, no scallop. In profile the middle 13 mm of the edge, on the ring, stands 1.5 mm above the rest as a small tab. **Kept.**

### q3. The turn of the forehead rounded

The skin's bridge from the brow's border up to the dome was a straight ramp ending in a corner `bsvc` of the way up (the face's bone stands 10 to 13 mm past the braincase's at the brow, by probe). `bwrmp` rounds the corner. `scratch/brow/out/q3/judge.png`: the kink in the three-quarter outline above the far brow is a soft curve; nothing else moved. **Kept.**

### q4. The corner in the temple's upper line rounded (a guess at the ragged shade on the far temple)

`bwLp` averaged round its corner at column 14. `scratch/brow/out/q4/crop-rt.png`: the shade's edge as ragged as before. **Failed, taken out.**

### Diagnosis of the ragged shade

Drawn from the front with one thing changed each time (`scratch/brow/out/dg-soft.png`, `dg-tf-sheet.png`): `bssoft` 0, 3, 20, 40, and the temple's bow off (`temple_full` 0.667). The edge is ragged at 0 and 3, straighter at 20, one clean line at 40; the bow changes nothing. So the surface itself is uneven there at the scale of a few mm. By probe the cause is the build: the border's own stand (`bwE`) jumps 2.1 mm between columns 18 and 19, where the lower border passes from the arch to the orbit's bar, because it is the difference of two things worked out apart (the border's radius and the face's solved stand); and each column bends at the temple's line, a 3D chord below it and a radial rule above.

### q5 to q8. The surface as one radial rule

One idea, reached in four tries; the files of each are kept.

- **q5.** Every column is a straight sweep of directions from its border to the upper edge (`bwd2`), and the surface is the dome's skin plus the border's whole stand (`bwX`, one smooth list) eased up the column, with no solve of the face. `scratch/brow/out/q5/judge.png`: the far temple's shade is one clean panel and the outline at the temple is narrower and more like a head, but bone and muscle show behind the orbit's outer rim. Failed as drawn.
- **q6.** The face's solved stand put back as a floor, read through a cubic in place of straight pieces (`bwfs`). Less bone, still a patch in the temple and slits over the forehead's strips. Failed as drawn.
- **q7.** The ease up the column is the rounded straight ramp of q3 (`bwrmp`), to the temple's line on a temple column and to `bsvc` on a forehead one. The slits go; the bone patch stays.
- **q8.** The bone patch was a slip of q5: the face's stand was still solved along the old bent columns. Solved along `bwd2`. `scratch/brow/out/q8/judge.png`: no bone anywhere in the three views; the far temple's shade is one panel with one notch at its top; the three-quarter outline is one curve. One red spot of muscle at each brow's tail. **Kept**, in place of the 3D chord and the bent columns (the old `bwspan`, `bwrd`, `bwdir` are now unread and go at the end).

### q9. The outer forehead strip ended inside the flesh

The red spot is the outer strip's lower end (it shrinks with `frontalis_w`, `scratch/brow/out/dg-fw-sheet.png`): the strip runs 4 mm past the brow's point, which stands 4 mm off the bone. While the skin draws, its end stops 1.2 mm past the brow's point and 2.5 mm deeper. `scratch/brow/out/q9/judge.png`: the spot is gone but for specks in a line by the outer rim in the three-quarter view, and two hairline creases over each outer brow stay. **Kept.**

## q10: bow every column from the arch to the orbit's top backward

Idea: the specks by each outer orbit rim are the sheet folding where columns 18 to 27 stack up the orbit's outer bar, so bow the columns 6 to 31 back by a quarter of their span. Seen: long arcs of fold across the temple, worse than q9. **Failed, taken out.** `scratch/brow/out/q10/`.

## q11: bow the bar's columns alone, most at the foot

Idea: the same bow on columns 18 to 27 only, `bsbend = 0.1`. Seen: one small dark wedge a side in place of the seam; 0.06 leaves hairlines and 0.16 is worse (`out/q11/bend3.png`). Kept for one round, then replaced by q12.

## Diagnosis of the seam by the outer rim

Two guesses made, so the columns' places were printed at two heights with no bow (`probe.sh`). At a seventh of the way up, columns 18 to 27 stand within 3 mm of one another across and in depth and differ only in height; a third of the way up, the order of the columns in depth turns round at column 18 and again at 27. The ten bar columns start stacked up the bar and all make for one short stretch of the upper edge, so their cells are sheared slivers that cross. The cause is the share of the upper edge each run of columns is given (`bwq`), not a bow.

## q12: give the bar's columns a wide share of the upper edge

Idea: the arch's eighteen columns take the rear 7.5% of the upper edge and the bar's nine take the next 37.5% (they had 33% and 12%), so the bar's columns fan out as they rise; no bow (`bsbend = 0`). Seen: the seam and the wedge are gone in the front and three-quarter views, nothing new by the rim (`scratch/brow/out/q12/rimcmp.png`, q11 left, q12 right). **Kept.** `scratch/brow/out/q12/judge.png`.

## q13: the upper edge rises to the hairline as one arc

Idea: the upper edge climbed to the hairline's height over the first 70% of its length and then ran level, which drew shoulders; let it climb over its whole length (`1 - (1 - q)^2.5`). Seen: one arc across the top from the front, no shoulders. **Kept.** `scratch/brow/out/q13/top3.png`.

## q14: end the temple's dish with no crease

Idea: the spiky top of the far temple's shade is the crease where the dish's bow stops. Seen: no change. **Failed, taken out.**

## Diagnosis of the spiky top of the far temple's shade

Drawn with one thing off each time (`scratch/brow/out/diag-temple.png`: q13, no bone term, no dish, shading smoothed over 30 mm). With the bone term off the edge is one clean diagonal; with the dish off the spikes stay; smoothed over 30 mm the edge is clean. The spikes are the skin following the bone's small bumps column by column.

## q15: lay the skin over the bone widened and then evened across columns

Seen: the shade's edge one diagonal, but a bump in the three-quarter outline above the brow and a taller island of shade by the outer rim. **Kept in part**: q17 keeps the evening and drops the widening.

## q16: smooth the skin's shading over 22 mm (was 10)

Seen: the far temple's shade has one clean edge with a small step at its top; the island by the rim is smaller. **Kept.** `scratch/brow/out/q16/t.png`, `top3.png`.

## q17: even the bone's stand across columns, not widened

Seen: the three-quarter outline above the brow is smooth again and the far temple's shade keeps its one edge. **Kept.** `scratch/brow/out/q17/top3.png`.

## q18: tuck the brow's skirt under the eye's skin

Idea: the outline drawn round each eye was the brow's skirt lying 0.3 mm on top of the eye's skin and ending there; send the skirt 1.5 mm under it instead, so the two skins cross at the border with no step. Seen: the ring round the eye is gone from the front and the three-quarter view; brow and eye read as one skin. **Kept.** `scratch/brow/out/q18/eyes.png` (q17 then q18, front and three-quarter).

## q19, q20: share the upper edge so the rear corner is not crowded

Idea: q12 left the arch's eighteen columns in 7.5% of the upper edge, and thin spikes of wall stood up at the skin's upper rear corner in every view. q19 gave them 16%: the spikes went but a hairline came back by the outer rim. q20 gives them 11.5%: no spikes and no hairline; a small tab of wall is left at the corner in profile. **q20 kept.** `scratch/brow/out/q20/corners.png`, `top3.png`.

## Proof sheet, first drawing

`scratch/brow/proof.sh` draws the skin as the cast member makes it with stand-ins laid on by address (a mole, two brows, a hairline band) and its own forehead and frown lines on: the plain person over a heavy brow with a gaunt temple. Seen (`scratch/brow/out/proof1.png`): the art lies on the skin in all three views and the mole keeps its place; with brows on, the plain row reads as a face's upper third. Two faults: with `temple_full = 0` bone and muscle came through the temple, and every line painted across the midline bends into a V there, because the lower border meets itself at the nasal root in a V.

## q21: a floor under the gaunt temple

Idea: whatever the dish, the skin stands at least `bsfloor` mm over the bone's own stand in its column (the unevened table). At 4 mm a dot of bone and of muscle still showed (`out/proof2.png`); at 5.5 mm nothing comes through (`out/proof3-low.png`). **Kept, `bsfloor = 5.5`.**

## q22: the lower border comes level into the nasal root

Idea: between the eyes the border ran straight from each eye's inner top down to the root, a V; let its height ease out so the two sides meet level (`bwrt`). Seen: a rounded dip between the eyes in place of the V cut, front and three-quarter (`scratch/brow/out/q22/top3.png`), and on the proof sheet the forehead's lines cross the midline as smooth curves that rise over each brow (`out/proof4.png`). **Kept.**

## A raking light, as a second look

`scratch/brow/rake.sh` draws the judge's three views under a low light from the side (`from = [-0.75, 0.35, 0.55]`). It is not the judge; it shows what form the surface holds that the judge's high light leaves in one tone. At q22 (`out/rake-q22/top3.png`) the forehead turns into shade at its far side along one line and deepens toward the temple, as a real one does, but a streak of light ran up through the shade above the brow's outer end, and nothing marks a roll along the brow.

## q23: fade the temple's dish out before the orbit's top

Idea: the streak is the dish stopping dead at column 27. Seen: no change at all. **Failed, taken out.**

## Diagnosis of the streak

Printed for each column three quarters of the way up: its stand over the braincase and the step to the next column. The stand falls from 8.8 mm at column 10 to 7.5 at column 18 while those columns stand a fifth as far apart as the ones after them, since each column fades its border stand by its own share of the temporal line: a 2 mm ridge over 5 mm, up the crowded rear columns.

## q24, q25: the rear columns share one fade toward the upper edge

q24 moved every rear column's fade to column 18's by three quarters of the way up: the streak went, but the skin sank enough at its upper rear for the temporal muscle to show red past its outline from the front. q25 moves it half way: no streak under the raking light, no red under the judge's. **q25 kept.** `scratch/brow/out/q25/both.png` (judge light, raking light).

## q26: the roll stands proud at its foot and the eye's rim rises to meet it

Idea: a heavy brow (`brow_full = 1`) showed in the outline and not at all in the tones, at any smoothing (`scratch/brow/out/q25/heavy.png`, `soft4.png`), because the roll began at nothing on the border and crested 7 mm up, so it had no underside. Now the roll stands `bsfoot` (0.7) of its height at the border, crests 4 mm up and is gone by 16 mm, and the eye's skin's upper rim is lifted by the same foot so the two still meet. Seen (`scratch/brow/out/q26/cmp.png`, heavy over plain): the heavy brow hangs over the eye with a band of shade under it from the front, hoods the eye in the three-quarter view and overhangs in profile; the plain person's sheet is as it was. **Kept.**

## Where it stands after q26

Judge sheet `scratch/brow/out/q26/judge.png`; proof sheet `scratch/brow/out/proof5.png` (drawn again after q26, which changed how the roll is made: art, mole, lines and the heavy and gaunt measures all hold). Stopped here for the user's look.

Still wrong, small: a tab of wall at the skin's upper rear corner in profile; a small step at the top of the far temple's shade from the front; under the raking light a knob on the forehead's shade edge. On the plain person the brow shows in the outline only: his roll is 1 mm, and the judge's high light leaves the whole forehead in one tone.

For the end of the quest: `bwspan`, `bwrd`, `bwdir`, `bwcl`, `bwpt`, `bwsp0`, `bwE` and `bsbend` (0, unread in effect) are left over in `reels/props/skull.toml`; `scratch/brow/out/q3/skull-kept.toml` is the file before the radial rule.

## The user's look at q26, 2026-12-13: the brow ridge is missing; reopen the upper socket

The user, beside the profile photographs: real brow ridges are far more prominent; ours has the forehead run straight into the eye with no visible ridge. The fault is in the eye's upper socket, and the eye's skin having passed is no reason to leave it. The goal gains one thing that must be true: **the brow stands forward as a ridge and the skin falls back under it into the socket before it reaches the lid, as in the photographs, from the side and the three-quarter view and as shade from the front.** The eye's skin (`psout`, `bwES` and what they rest on in `reels/props/skull.toml`) is now in the quest's reach.

## Measured against a real skull

Along the eye's facing, from the eye's center (ball radius 12.6 mm, so the cornea's front near +13): the bone's rim stands at +4.2 over the top of the orbit, +3.3 under it, -8.8 at the outer side, and the nasal root at +10.4. On a real skull the upper rim stands 8 to 10 mm in front of the cornea and the cornea about 16 mm in front of the outer rim. Ours has the upper rim 8.5 mm behind the cornea and the cornea 21 mm in front of the outer rim: no ridge in the bone, and the eye about 5 mm proud. The skin over the rim and the brow's crest both stood at +13.5, level with the cornea, which is why the forehead ran straight into the eye.

## q27: the bone's ridge (`brow`) from 2 mm to 9 mm, by `with` only

Seen (`scratch/brow/out/q27/top3.png`): the brow stands forward and the upper socket falls into shade over each eye from the front; in profile the brow juts and the eye sits back under it, as in the photographs. Broken: the bone's ridge is a straight bar across the whole face and comes through the skin at each temple, and the brow's muscles come through over each eye; the forehead runs as one slope into the jut, since the skin carries the ridge up 40% of its height. **The measure is kept; the next rounds make the skin and the bone carry it.**

## q28 to q30: the skin and the bone carry the ridge

q28: `brow = 0.05` as the plain person's own; the skin takes the ridge's height out of its border stand and puts it back as a ridge that fades above the rim (`bwRd`, `bwrdg`), so the forehead above keeps its own plane. Seen: in profile a forehead, a ridge and an eye set back; the bone's ridge shown up as a bar from ear to ear. q29, q30: the bone's ridge (the `brow` relief) shortened to end at the orbits' outer rims, and the skin's ridge let go more slowly (full to 11 mm above the rim, gone by 36). Seen (`scratch/brow/out/q30/top3.png`): the bar is gone from the temples; small ends of the brow's muscles still come through over each eye, and at 9 mm the far brow in the three-quarter view stands out like a shelf, more than any of the photographs. **Kept as the base; the height is too much.**

## q31 to q34: the ridge at 6.5 mm, and room for the brow's muscles

q31: `brow = 0.036` (6.5 mm), the skin's ridge at the bone's full height. The far brow no longer stands out like a shelf; in profile a forehead, a brow and an undercut to the eye. (`eye_proud` tried with it did nothing: see q35.) q32: a slower fade of the skin's ridge changed nothing, **taken out**. Diagnosis of the four dots of muscle left over each eye (`scratch/brow/out/diag-dots.png`): gone with the skin 2 mm thicker, gone with the second muscle layer off, so they are the frontalis and corrugator standing under 2 mm proud. q33: 2.2 mm of room for them between the ridge and the skin from 4 to 40 mm above the rim (`bwrdm`): the inner pair gone. q34: the outer frontalis's end drawn in by a share of the ridge: the outer pair gone but for one dark speck at the brow's outer end. **q31, q33, q34 kept.** `scratch/brow/out/q34/top3.png`.

## q35, q36: the eye set back

The eye's center is hung between its corners on the bone's rim and then pushed forward until the corners, widened by a quarter of the ball, clear the bone seen from 40 degrees off (`psseat`, `psba`, `psbr`); that seat undid any `eye_proud`. q35, `psseat = 0` alone: the seat was only 0.25 mm here, no change. q36: `eye_proud = -0.028` with `psba = 10`, `psbr = 0`, which leaves the eye 3 mm further back (cornea 18 mm before the outer rim; a real one 16). Seen (`scratch/brow/out/q36/top3.png`): from the front the whole upper socket falls into shade under the brow, as on the photographed man; in the three-quarter view and in profile the eye sits back under the brow. **Kept**, written as the plain person's measures.

## q37: the q36 measures as the plain person's own; proof sheet drawn again

`eye_proud = -0.028`, `psba = 10`, `psbr = 0` and `brow = 0.036` written as defaults. Seen (`scratch/brow/out/q37/judge.png`): as q36. Proof sheet `scratch/brow/out/proof6.png`: the brows, hairline, mole, forehead lines and frown lines all lie on the surface with the ridge in it, plain and heavy; the heavy brow overhangs the eye in profile. Still wrong: a red speck at each brow's outer end and one on the seam beside the eye's outer corner.

## q38 to q43: the red specks at the brow's outer end

q38: the muscles' 2.2 mm of room carried round the orbit's outer bar (columns 14 to 32) from 4 mm above the border. The upper speck gone, but the skin now stood off the eye's skin at the seam and showed a dark sliver of its own wall there. q39, q40: the outer room begun 9 and then 12 mm above the border: the sliver smaller, not gone. q41 (trial copy): the skirt tucked 2.4 mm under the eye's skin instead of 1.5, no change, **taken out**. Diagnosis (`scratch/brow/out/q40/dz.png`): the sliver stays with the muscles off, so it is the skin's own step and not a muscle; and with the room begun further in (q42, columns 19 to 32) the sliver goes and the red at the seam comes back, which beside the bare head (`scratch/brow/out/q40/bz2.png`) is the ring round the eye standing between the two skins. q43: the ring (`rgP`) sunk 1.3 mm when the brow's skin is on, with q42's narrower room. Seen (`scratch/brow/out/q43/judge.png`): no red anywhere on the skin from the three views; the ring round the eye also reads thinner at the inner corner. **Kept** (q38's room as narrowed in q42, and q43). Left: from the front a thin tick of shade on the seam above the far eye's outer corner (`scratch/brow/out/q43/zf2.png`).

## Where it stands after q43

Judge sheet `scratch/brow/out/q43/judge.png`; proof sheet `scratch/brow/out/proof7.png` (drawn after q43: brows, hairline, mole and lines lie on the surface, plain and heavy). Beside `/tmp/brow-refs/sheets/side.png` and `front.png`: in profile the forehead comes down to a brow that stands in front of the eye, with the skin falling back under it to the lid; from the front the upper sockets are in shade under the brow as on the photographed man; in the three-quarter view the far brow overhangs its eye.

Still wrong, small: the tab of wall at the skin's upper rear corner in profile (`scratch/brow/out/q43/zt3.png`), which is the upper edge's wall where the sheet closes round the back, under where the scalp's skin will lie; a thin tick of shade on the seam above the far eye's outer corner from the front; a step at the top of the far temple's shade from the front. The brow stands about 5 to 7 mm in front of the cornea, a real one 8 to 10 and more: 9 mm of bone (q30) read as a shelf in the three-quarter view, so 6.5 is kept.

The eye's measures this quest changed (`brow`, `eye_proud`, `psba`, `psbr`, and the ring's `rgP` with the skin on) will move other looks of the skull; `./check-looks` at the end says which.

## The user's word after q43 (2026-12-13)

The three small faults are not small: "Not done". The brow's ridge for the plain person is to be settled from Leonardo's profile, and the ridge is to be a measure that works for everybody, a Neanderthal's heavy ridge included. No fault that is plainly below the highest standard is to be handed over.

## q44, q45: the forehead stands upright (`fore_round`)

Measured on the Windsor profile (`reels/out/leonardo/B-windsor-proportions-profile-detail.jpg`, head 435 px tall): the forehead is nearly upright, falling back about 0.028 of the head's height at 0.2 of it above the brow (5 mm at 36 mm on a 180 mm head); the brow stands about 0.108 of the head's height in front of the eye's front (19 mm); the nasion is barely behind the brow's line. Ours fell back about 22 mm at 36 mm above the brow, four times his, which is why the forehead read as running into the eye whatever the ridge did. q44: the braincase's front half takes a roundness of its own, `fore_round` (0 takes `brain_round`), in `bf`, `bkA` and `bkr`. q45: `fore_round = 3` as the plain person's: the midline falls back about 7 mm at 50 mm up. **Kept.** In profile and three-quarter a forehead, a brow and an eye set back.

## q46, q47: the brow's muscles under the upright forehead

With the forehead upright the outer frontalis strip's edge tilted out through the skin as a red blob. q46, the three strips thinned to 0.45 under the skin (`bwft`): not enough alone. q47, the outer strip's lower rings narrowed under the skin: gone. **Kept.**

## q48 to q55: the dark sliver by the eye's outer corner was a pleat

Failed guesses, each **taken out** unless said: q48 the floor's margin faded; q49 the brow's line art hidden under the skin (kept, it is right, but not the cause); q50 the first ring made to meet the border exactly (`bwE0`, kept, no visible change); q51 a 4 mm dip; the lap at 0, -0.3, -0.6; `bsin` at 0.95 and 0.7. Diagnosis: the sliver's color is the mesh's `inside`, so it is the brow's skin seen from behind. `scratch/brow/fold.sh` draws the skin with its inside bright green from nine views and counts the green; it showed a pleat inside the skin just above the seam. Probes: columns 18 to 23 run up along their own border, the orbit's outer bar, and cross. q53: the ridge's profile along the bar changed (later undone, q63). q55: the columns by the bar lean back as they rise, `bsbend = 0.045` (0.04 to 0.05 clear; 0.06 and over fold higher up; 0.015 to 0.03 worse). **Kept.** No green near the eyes in any view.

## q56 to q62: no back face from any of nine views

q56: the judge's view moved (the head 14 units lower in the frame) so the taller forehead fits. q57 to q59: the hidden strip that closes the sheet through the head pulled inward, eased at its ends and turned forward: the flap at the upper rear corner smaller, not gone. Diagnosis (q60r, `bsrim = 0`): the flap is the wall the engine hangs at the sheet's open edges, twisting at the corner. q60, q61: the wall given up (`bsrim = 0`) and the skin itself rolled in at its rear edge (column 0, 8 mm) and at its upper edge (a last ring `bsd + 2` mm in). q62: the skirt turned inward at the cheek's arch and the nose's root. **Kept.** `fold.sh q62`: zero green in all nine views. Judge `scratch/brow/out/q62/judge.png`.

## q63 to q65: the far temple's blotches, in diagnosis

From the front the far temple showed a dark lozenge above the eye's outer corner, a thin lit line up the seam and a wavy edge to the temple's shade (`scratch/brow/out/q62-zf.png`). Switched off one at a time (`scratch/brow/out/d-zf.png`): the bend, the muscles' floor, the room at the outer bar, the smoothing: none is the cause. q63: the ridge taken off the outer bar (`bwRd` rises only from column 22): the lozenge narrower. **Kept.** q64: the skin brought down to the eye's border by its true distance to the bar (`bwdipb`): no change seen; kept as right in itself. q65: the temple's hollow tapered off before the bar: no change seen. Under grazing light with little smoothing (`scratch/brow/out/view-b65.png`) the faults are creases along column lines.

## q66 to q71: the creases were the grid, and the far temple comes clean

Measured (the second difference of the sheet's points across its columns, at three heights): kinks at columns 18, 27 and 41, where the columns' spacing jumped (0.8 mm to 3 mm at 18, 4.6 to 1.3 by the nose's root) and where the border turns a true corner. q66: the spacing eased at each change of stretch (`bwsi`, `bwarc`, a smooth `bwa` and `bwq`, the nose-root run paced evenly) and each column's start smoothed across its neighbors above the border (`bwUBs`): the kink at 27 gone, the others gone above 5 mm. q67: the border made to meet the midline square (it made a 3 degree roof down the forehead). q68: the border from the orbit to the nose's root made a curve with no corner (`bwrt` as a Hermite curve), and the ridge's height no longer kinked at column 41. Read flat-on under little smoothing (`scratch/brow/out/view-f3.png`), the crease left stood beside the outer bar. Dump of the grid there (`scratch/brow/gridn.awk`): rows and columns 16 to 38 degrees apart, the facing twisting 85, 38, 75 degrees within a few mm. q69: the upper border shared out more evenly (`bwq` 0.26, 0.5, 0.86) and the bend applied over the whole arch. q70: the border's stand faded by true distance behind the bar (`bwstd`, `bwstd2`). q70b, q71: the bend much stronger: 0.2 to 0.4 draw the far temple's shade as one clean shape with no fold from nine views; 0.5 folds. **`bsbend = 0.35` kept.** `scratch/brow/out/q70c-cmp.png`.

## q72 to q78: the lit oval and the last back face

A blue brow skin (`scratch/brow/out/d6-zf.png`) showed the shade under the brow lies on the eye's own skin, which flares out to meet the brow's; the lit oval by the far eye's outer corner was on it. Probed: beside the outer corner the eye's skin is dead flat for 2 mm (its forward cap) and its tilt sits on the edge between two tones. q72: an overlap of the brow's border, no use, **taken out** (q75). q73, q74: under the brow's skin that strip falls back 1.6 mm toward the bar (`psfwc`): the oval gone. **Kept.** `fold.sh` counts only whole green pixels, so slivers are looked for in the crops too: from 65 degrees a 3 px strip of the far eye's skin showed its back at the lid's crease (`efold.sh`, which marks every skin's back). q75: the skirt tucked 2.5 mm under the eye's skin (`bwdip`). q78: the eye skin's edge wall 1.6 mm deeper while the brow's skin is on. **Kept.** Judge `scratch/brow/out/q78/judge.png`: clean in all three views.

## q79 to q82: Leonardo's brow, measured, and what sets the eye's depth

On the Windsor profile the forehead's line stands about 0.107 of the head's height in front of the eye's front, 20 mm on our head (192 mm with its skin); a living man's glabella stands 14 to 18 mm in front of the cornea. Ours stood 9 mm. Landmark by landmark along the head's depth our lips and ear stand where Leonardo's do; only the eye is too far forward. q79: `brain_fwd` moves the face with the braincase, so it changes nothing between them, and it tore the eye's skin: **taken out**. `eye_proud` no longer moves the eye (the seat sets it). q81, q82: the face's roof narrowed (`roof_w` 0.5 to 0.66 with `orbit_turn` up to hold the eyes apart) sets eye and socket 1.4 to 5.6 mm deeper, but the eye's passed skin opens at its inner corner from the first step. **Taken out**: the socket's depth in the bone is the eye's own question (B1), not the ridge's to fake. The overhang is set by the ridge.

## q83 to q95: a ridge that scales, the bone's ridge reshaped, and the plain person at 7 mm

At `brow = 0.05` a red speck came through above each outer brow; at 0.1 bone and muscle came through at the temple and over each brow's ends. q83: the outer frontalis strip sunk by the ridge's whole height. q84: the skin's ridge rises from column 21 (it stood below the bone's along the outer brow). q85: the bar's stand counts the ridge in (`bwRdb`). The bone's own ridge was a straight bar past each orbit like a visor: q86 on, it arches over each orbit, ends over its outer third, and grows wider and rounder with its height (`brk`, `brW`, `brE0`, the `brow` relief's `through`, `width` and `lip`), a real torus at 0.1 and as slight as before at the plain setting (`scratch/brow/out/view-n.png`). q87: the eye's ring, the eye skin's edge and the bone take the ridge by one profile round the orbit (`brP`); q94: its outer side a sine, as it was when the eye passed. q88, q91: the skin rises from a low border within 8 mm (12 at the midline) and holds its ridge 14 mm higher at the midline, where the border lies lower. q92: the border from brow to nose's root no longer dips 3 mm behind the root (`bwM41`); that pit's roof was the blunt band of shade between the brows. q93: the inner brow's muscle attached at half the ridge's height under the skin. q95: a light ridge dips to 0.4 between the brows, a heavy one runs across whole (`bwgl`). **`brow = 0.04` (7.2 mm) kept as the plain person's**: the forehead's line about 10 mm in front of the cornea, read clean from front, three-quarter and profile (`scratch/brow/out/q95/judge.png`), no back face of either skin from nine views (`fold.sh q95`, `efold.sh q95`), proof sheet `scratch/brow/out/proof9.png`. At 0.05 a faint band of shade stands over each inner brow.

## Where it stands after q95

Met by the picture for the plain person: the forehead, brow and temple read as flesh over a skull from all three views; the brow stands forward and the skin falls back under it to the lid; nothing comes through, folds or shows its back; the three faults named after q43 are gone.

q96: `bwja`, which turns an angle round the orbit into a column, made the true inverse of the eased `bwa` (it kept the old spacing); right in itself, no change seen on the heavy person. Judge of the tree as it stands: `scratch/brow/out/q96/judge.png`; plain above a Neanderthal setting (`brow = 0.1, fore_round = 2.2`): `scratch/brow/out/q96-final.png`; proof `scratch/brow/out/proof10.png`.

Still wrong, and not to be handed over as done: (1) the heavy brow over a gaunt temple on the proof sheet (`brow_full = 1, temple_full = 0`) shows a lumpy edge to the shade under the near brow from the three-quarter view, a lit lobe at its upper outer end and a loose spot by the outer corner (`scratch/brow/out/p10h-q.png`); it was there on `proof8` too, and lies on the eye skin's flare where the heavy brow's extra foot comes on (columns 24 to 28); (2) at `brow = 0.1` nothing comes through and no fold is counted, but a dark hook of shade with a red tick of muscle stands under each brow's inner end (`scratch/brow/out/q94-zz.png`), where the eye skin's edge falls below a ridge that the bone keeps whole; (3) the gaunt person has not been drawn since q62. Known and measured, not a fault of the skin: the eye stands about 8 mm too far forward in the bone beside Leonardo's, which is B1's to reopen.

Other looks: `brow`, `fore_round`, `brP`, the bone's ridge, `psfwc` and the eye skin's `rim` under the brow's skin move the skull's other looks; castings that must keep theirs want pins (`fore_round = 0`, `brow`), and `./check-looks` at the end says which.

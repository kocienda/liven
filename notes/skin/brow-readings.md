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

## q97: B1 reopened, the socket set back in the bone (2026-12-14)

Measured first, in mm with z forward: eye center 80.7, cornea 93.3, the orbit's outer rim 75.8, its inner rim 91.0, the face's midline at eye level 86.0. The eye stood right against the outer rim (cornea 17.5 ahead of it); what was wrong was the face's ring, flat across its front, so the inner rim stood level with the cornea and the midline's bone behind it. Narrowing `roof_w`, the last session's lever, turns the face about the inner rim, which is why the inner corner opened. B1's own box gate (`scratch/brow/eyegate.sh`) was found failing in the tree as committed: about 1,100 px of the face's bone at the inner corner from the front, since q36 set the eye back.

The change, at the root: the face's ring is set straight back below the brow's margin and beside the nose's pier (`orbit_set = 0.039`, `orbit_set_in = 0.02`, the ring's radius worked as a fixed point, `fDd`, `fRm`), the orbit turned to hold the eyes apart (`orbit_turn = 55.8`), and B1's seat rule restored (`psba = 40`, `psbr = 0.25`, `eye_proud = 0`). First picture failed plainly: the eye skin's inner half was hidden. Bone colored (face magenta, braincase green): the braincase's lower front stood in front of the set-back face. Mended by a notch in the braincase under the orbits' roof (`bnn`, `bna`, `orbit_roof = 0.9`, the mesh's `cut` and `cut_and`).

After: eye center z 73.7, cornea 86.3, outer rim 67.1 (cornea 19.2 ahead), inner rim 80.3, the corner line about 20 degrees. B1's gate: 0 px from the front and below, open, half and shut; about 110 px of bone in the outer three-quarter view by the inner upper corner, still to mend. B1's set `scratch/brow/out/eye-q97/set.png` reads as an eye in all nine. **Kept**, as the root. B2's sheet `scratch/brow/out/q97/judge.png` failed: a blotch of shade with a red speck over each inner brow and a lit lip along the border.

## q98: the skin's floor under the cut-away braincase, and a fall that starts at once

Diagnosis (`scratch/brow/col.sh`, `vals.sh`, which dump a column and the stand's terms in one load; the skin blue, `scratch/brow/out/d98-z.png`; softening off, `d98s-z.png`): the blotch, the lip and the speck are all on the brow's skin. Over the inner brow the border now lies 9 to 14 mm behind the ridge's crest, and the skin stood on its floor for the first 4 mm (a flat lip) and then dived. The floor was measured from the braincase, which is cut away there. q98: the face's stand is kept signed under the orbits' roof (`bnin`, `bfx`, `bwN`, `bwNi`) and the floor goes by the real bone; the border's fall starts at once and runs a length that grows with the drop (`bsfall`, `bsfallk`, `bsfallp`). Column 41 now falls in a nearly straight line. Sheet `scratch/brow/out/q98/judge.png`: the speck over the brow gone, the lobe smaller; in profile the brow's lower edge was a sharp corner over a flat underside. **Kept.**

## q99: the eye's skin stops short under the brow (`brow_tuck`)

The corner was the seam: the brow's skin came straight down to its border and the eye's skin left it going back. q99: the eye's skin's upper edge stops `brow_tuck = 3` mm short of the brow's face (`pstuck` in `psout`), so the brow's own skin rolls under to meet it. Sheet `scratch/brow/out/q99/judge.png`, crops `q99/zf.png`, `q99/zq.png`: in profile the brow is round; from the front one band of shade runs under each brow, widest at the inner corner, as on the photographs. Still wrong: the band's upper edge is angular, thin lit streaks lie along the seam, a red slash of the eye's ring stands at each inner corner, and a red speck by the far brow's inner end from three-quarter view. **Kept.**

## q100 to q102: the frowner under the skin, the fall's length, and B1 passing again

q100: the red slash at each inner corner. First guess, the eye's ring sunk there: no change, **taken out**. With the skin off (`scratch/brow/out/q100-zb.png`) the slash is the frowner's (`corrugator`) lower end, which rose 2.9 mm off the bone and was 3 mm thick where the two skins now lie 3 mm over the bone. Under the brow's skin it rises from the bone and is thinner (`coO`, its rings). Gone: `scratch/brow/out/q100-z1.png`. **Kept.**

q101: the fall's least length 3 mm in place of 8 (`bsfall`), with no extra length toward the midline, so the skin under the brow is steep enough to take one tone and the lit wedges along the seam go. Sheet `scratch/brow/out/q101/judge.png`, crops `q101/zf.png`, `q101/zq.png`. **Kept.**

q102: B1's gate. The 110 px of bone in the outer three-quarter view was a gap between the upper lid's inner end and the still skin, with the orbit's inner wall seen through it (`scratch/brow/out/eye-q101/zs.png`). Tried on that one picture (`scratch/brow/eg1.sh`): `psbr` 0.15 and 0.35, `psba` 30, no change; `eye_proud` -0.004 worse (140 px), 0.004 leaves 9 px, 0.006 and up none. `eye_proud = 0.008`, the eye 1.4 mm in front of its bare seat. B1's gate: 0 px of bone or inside color in all nine pictures (**false, found at q116**: the gate counted inside a box that began 3 px right of a 75 px sliver of bone at the inner corner in the outer three-quarter view); its set `scratch/brow/out/eye-q102/set.png` reads as an eye open, half shut and shut from the front, from below and from the outer three-quarter view. Landmarks, mm: eye center z 75.1, cornea 87.7, outer rim 67.1 (cornea 20.6 ahead), inner rim 80.3, the brow's crest over the inner brow 104.5, so 16.8 in front of the cornea. **Kept.** B2's sheet on it: `scratch/brow/out/q102/judge.png`.

## q103: the tuck deeper, so the shade's upper edge lies on the brow's skin

At `brow_tuck = 3` the brow's skin over the eye's top still came down nearly straight (its border stood prouder than its base there, so the fall had nothing to take), and the band's upper edge was the seam itself, with streaks of the other tone along it. Tried 4.5 and 6 (`scratch/brow/out/q103.png`): at 6 the outer frontalis strip comes through at the brow's outer end; at 4.5 nothing does. `brow_tuck = 4.5`, its outer taper lengthened (5 to 85 degrees). Sheet `scratch/brow/out/q103/judge.png`, crops `q103/zf.png`, `q103/zq.png`: one band under each brow with its upper edge on the brow's own skin. Still wrong: the band's outer end flicks upward (front and three-quarter view), a notch in its upper edge over the pupil's inner side, darker streaks inside it. **Kept.**

## q104 to q106: the flick at the band's outer end, two guesses and a diagnosis

q104: the gentle fall kept beside the orbit's outer bar (columns under 25 to 32): hardly a change; left in, since the bar's columns lie side by side and a steep fall there has no use. q105: the tuck begun only over the eye's top (45 to 90 degrees): the band's outer half went blotchy, **taken out**. q106: the least fall 6 mm in place of 3 (`scratch/brow/out/q106/z.png`, above q104): no better, **not kept**. Diagnosis (the brow's skin blue from the three-quarter view, `scratch/brow/out/d104/zq.png`): from there nearly all the shade over the near eye lies on the eye's own skin, and the flick is where that skin's shade ends against its lit outer part, which is B1's form (its sheet shows the same lit patch at the upper outer corner); the brow's skin adds only a thin band along the seam above it.

## The proof sheet and the Neanderthal after q106, and the quest's new gate

`scratch/brow/out/proof11.png`: the plain person and the heavy brow over a gaunt temple both read as a strong-browed person; red specks low on the gaunt temple near the cheek's arch. `scratch/brow/out/q104n/judge.png` (`brow = 0.1, fore_round = 2.2`): **failed** plainly, cream lumps of bone through over each inner brow, lumpy shade, red under the brow in profile.

From here each round is gated by `liven measure` before it is drawn (`docs/liven.md`, "A member's surfaces as numbers"). `scratch/brow/brow.measure.toml` names the brow's skin over the bone and muscles under it, the judge's three views and its light; `scratch/brow/m.sh <tag> [surface]` measures five settings at once, a process each, in about 16 s (plain, heavy over gaunt, the Neanderthal, `brow = 0.05`, the gaunt person alone); `scratch/brow/sw.sh "<with>" <with>…` measures any list of settings side by side, six in about 10 s; `scratch/brow/cols.sh` dumps a block of the skin's grid in mm. One measure was added to the command for this: **shows through** (`Sources/LivenKit/SurfaceShows.swift`), the vertices of the surfaces under the skin that a view sees with the skin behind them. The signed clearance misleads here, since the bone's open edges and the hole between the ridges turn its sign (17 mm "under" at the midline where the picture shows skin); shows-through reads no normal.

The baseline the table gave of the tree as q106 left it, the brow's skin: shows through 20 (plain), 26 (heavy over gaunt), 330 (Neanderthal), 17 (`brow = 0.05`), 28 (gaunt); crossings 0, 305, 427, 0, 306; sharpest crease 142°, 179°, 176°, 143°, 180°. The 20 of the plain person are bone at the nose's root and the lower lid's ring, outside the skin's border, the same places in every setting.

## q107: the Neanderthal's ridge, the skin, the eye's edge, the ring and the brow's outer end follow the bone as it grows

The bone's ridge is a band that widens with `brow` about a fixed middle line (`brW`, 12.6 mm to `brow = 0.044`, 28.8 mm at 0.1), so its lower edge dropped below the skin's border and stood through (302 vertices of the face, the cream lumps). Each of these was found by a sweep of one number on the Neanderthal, read off the table, none drawn:

- `brow_lift = 0.5`: the ridge's middle line rises by half of what the band has grown, so its lower edge stays at the orbit's margin.
- `brow_reach = 1`: the skin's ridge fades as far up the forehead as the bone's band has grown (`bwrdg`). With the lift alone the bone's upper half stood through the forehead (542); with both, 2, the baseline.
- `brow_edge = 0.2`: the eye's skin's edge and the eye's ring ride that much less of a grown ridge (`brEf` in `psout` and `rgP`). Swept 0 to 0.8: under 0.2 the ring shows, over it the forehead's muscles do.
- `brow_ring = 0.2`: the ring sinks 0.2 mm for each mm the band has grown. Clears the thin red along the seam over each eye and the red blob in profile (30 vertices to 0).
- `brow_end = 0.3`: the brow's outer end (`brE`) rides that much less of a grown ridge, since the bone's ridge tapers there. Clears a red speck of the outer forehead muscle at each brow's outer end.

All five are 0 change at the plain person, since the band has not grown there. Neanderthal after: shows through 6. Picture `scratch/brow/out/q107n/judge.png`, crops `out/q107-s.png`, `out/q107-fq.png`: no bone, one band of shade under a heavy overhanging brow. **Kept.**

## q108 to q110: the temple's fold, found at its root in the grid

The table said what no picture had: the gaunt person and the heavy brow over a gaunt temple crossed themselves 305 times at the temple, the Neanderthal 427 times, and the plain person stood at a 142° crease in the same place. `cols.sh` showed why. Behind the orbit's outer bar eighteen columns of the skin's grid lie in a strip 8 mm wide, each slid along the last, and columns 9 to 14 ran backward over each other by half a millimeter, on every setting.

- q108: the temple's hollow (`bwbow`) was a share of each column's own length under the temporal line, so two points half a millimeter apart on neighboring columns were sunk 3.1 and 0.7 mm. It is now a field in space, the share of the way from the cheek's arch to the temporal line by distance (`bwdA`, `bwdL`, `bwwp`), and ends level at the line. Gaunt: crossings 306 to 0; plain: sharpest crease 142° to 101°.
- q109: a sloping forehead alone folded the same strip (`fore_round = 2.2`: 259 crossings; 2: 713). The grid's backward fan (`bsbend`) pushed the forward columns back onto the rear ones. Swept over four settings: 0.15 to 0.3 is clean everywhere (sharpest crease about 90°, no crossing), 0.35 was not. `bsbend = 0.22`. This also cleared the red specks of the temple's muscle low on the gaunt temple.

After q110, the brow's skin over all five settings: crossings 0; sharpest crease 89° to 92°; shows through at the baseline. Sheets, each looked at: plain `scratch/brow/out/q110/judge.png`, the Neanderthal `out/q110n/judge.png`, the gaunt person `out/q110g/judge.png`, heavy over gaunt `out/q110h/judge.png`; side by side `out/q110-a.png` and `out/q110-b.png`. Nothing comes through and nothing folds in any of them, and each reads as a brow over deep-set eyes. **Kept.** Still wrong in the pictures: the shade band's edges are wavy, on the plain person its upper edge is angular over the inner brows, and from the front a step of shade stands on the temple's side.

## q111: the shade band's ragged edges, two leads, neither kept

Close up (`scratch/brow/out/q110-z.png`) the plain person's band of shade under the brow is ragged: thin tongues at its upper edge over each inner brow, a flick at its outer end from the three-quarter view, darker streaks inside it. More rings in the skin (`bs_st` 49 and 65 for 33) changed none of the tone measures and only showed the sharp turn at the border, **not kept**. A wider softening (`bssoft` 30 for 22) read best in the table (5 islands and 9 edge runs for 7 and 14) and drew a little cleaner (`scratch/brow/out/q111-z.png`), with the same tongues and flick, **not kept**.

What the gate did and did not do, for whoever picks this up. Geometry: about seventy settings were measured for q107 to q110 and four sheets drawn, where the rounds before took a sheet a guess; the fold in the temple's grid had stood since the grid was made and no picture had shown it. Tones: the measures name where the ragged edge is (rings 1 to 2, over the inner brows) and do not tell a better band from a worse one; the roughest stray stayed near 3 px through every change. The band lies inside the skin's first two rings and on the eye's skin beside it, and its shape is still judged by eye alone.

As the tree stands, both skins over the five settings: no crossing, sharpest crease 89° to 91° on the brow's skin and under 119° on the eye's, shows through at the baseline. Trial params still in `reels/props/skull.toml` to be named or folded in at the end: `tgk`, `tga`, `tsp`, `tbs`, `bs_st`.

## The band of shade, diagnosed (2026-12-14, second session)

The arc `measure-tones` is joined (`e3c5ff20`), so the band was worked with the map and with close crops. `scratch/brow/zb.sh <tag> [props] [with]` draws the band from the front over the three-quarter view, each crop 75 mm wide (21 px a mm), into `scratch/brow/out/zb/`; the skull is drawn at 2,560 on a tall frame and the middle cut out, since a short frame brings the camera's near plane into the brow. `scratch/brow/lean.sh "<with>" "<columns>" [vmax] [steps] [props]` prints a column's profile up from the border: the height in mm and the profile's own N·L, whose passing 0 is the band's upper edge.

What the diagnosis showed, each by its picture:

- **Which surface.** The brow's skin tinted blue (`out/zb/d1.png`): from the front the band between the pupils is nearly all on the brow's skin; from the three-quarter view nearly all of the shade over the near eye is on the eye's skin, and the flick is the end of that skin's shade against its lit outer part.
- **Smoothing is not the cause, and not the cure.** `bssoft` 0, 8 and 60 (`out/zb/soft-f.png`): at 0 the band is a mound with a ragged outline and a lit sliver along the seam; at 60 it is one clean sweep that has lost its darker tone, with streaks left on the side turned from the light. A map of smoothing, wide in the band and 22 mm elsewhere (`out/zb/b-f.png`, q113), drew long streaks along the band: **failed, taken out**.
- **The cause, by profile.** Over the eye (columns 30 and 36) the skin fell steeply for 3 mm and then lay for 4 mm at an N·L of 0.14 to 0.20, a hair above the tone's edge, before turning to the forehead. Any turn of that stretch from the light, which the far brow has, takes it under the edge in patches: the tongues and streaks. The stretch was the 2.2 mm of room for the brow's muscles (q33), which came on between 4 and 14 mm above the border and leaned the skin 18 degrees forward all the way.

## q112: the muscles' room comes on from the border

The room rises from the border over `bsroom` = 5 mm at a full ridge, and over less where the ridge is lower (the length times the ridge's share to the power `bsroomp` = 2), so the skin under the brow falls steeply and then turns to the forehead at once. Profiles after: column 30 runs -0.26 to -0.40 for 4 mm, passes 0 at 4.6 mm and stands at +0.30 by 5.7; no stretch lies near the edge. Table, the five settings: crossings 0, sharpest crease 88.9° to 91.0°, shows through 20, 18, 7, 19, 20, the Neanderthal's one more a braincase vertex at the nose's root, the baseline's place. Crops `scratch/brow/out/zb/p20.png` beside `out/zb/q110.png`: from the front the band is one sweep with a darker tone inside it and its tongues over the inner brows are gone; from the three-quarter view the brow's own skin now carries an arch of shade along the brow. **Kept.** Still wrong: a lit sliver on the midline along the border, small streaks at the far brow's outer end, the arch's blunt outer end from the three-quarter view, and the eye skin's ragged edge under it.

## Tried between q112 and q114, each failed and taken out

- **A smoothing map on the eye's skin**, wider toward the brow on its upper half (`scratch/brow/t2/`, `out/zb/es-q.png`): the three-quarter edge barely moved and a hairline appeared by the outer corner.
- **The tuck starting later round the orbit**, at 30 and 45 degrees in place of 5 (`out/zb/k-q.png`): the arch grew a club end, the eye's skin a bump and a loose chip.
- **A floor on the room's rise at the midline** (0.3, 0.6): by profile the midline's overhang got weaker, not longer. Not drawn.
- **`bsroom` at 2, 1 and 0.3** (`out/zb/m-f2.png`): the midline's lit lens did not move, and streaks came at the outer ends. `bsroom` stays 5.
- **The room's ramp starting at full slope** (`out/zb/r1-f.png`, `r1-q.png`): the lens did not move and the arch's end got a notch.

Those last three said the lens was not in the written rings at all: by profile (`lean.sh`, 0.05 mm steps) the midline columns are dark from the border up.

## q114: the skirt steps down in three even rings

Idea: the lit lens along the border at the midline is the loft's cubic overshooting. The skirt ring stood 7 mm from the border ring and the next ring 0.7 mm, so the curve through them left the border heading forward and bulged before it came back. Two more rings between the skirt and the border, evenly spaced on the straight line between them, give the border a short, even neighbor (`bwSb`, `browskin`, `bs_st` 33 to 35).

Seen: the lens is gone from the front at every smoothing width, and from the three-quarter view the arch of shade ends in a clean round with no notch (`scratch/brow/out/zb/s2-f.png`, `s2-q.png`, before over after at `bssoft` 12 and 22). Uneven rings nearer the border (0.3 and 0.08 of the way) cleared the lens too but folded the skirt: 19 crossings, a 179 degree fold and specks of muscle by the outer corner. Even thirds measure as the tree did.

| setting | crossings | sharpest | shows through |
|---|---|---|---|
| plain | 0 | 88.9° | 19 |
| heavy over gaunt | 0 | 88.9° | 17 |
| Neanderthal | 0 | 91.0° | 7 |
| `brow = 0.05` | 0 | 88.9° | 18 |
| gaunt | 0 | 88.9° | 19 |

Verdict: **kept**. Judge sheet `scratch/brow/out/q114/judge.png`.

## The candidates shown to the user (2026-12-14)

The geometry is q112 and q114's; what differs is `bssoft`, how wide the skin's normals are smoothed. `scratch/brow/out/zb/cand-f.png` (front) and `cand-q.png` (three-quarter), top to bottom: q110, then `bssoft` 22 (the tree), 16 and 12.

- 22: the smoothest upper edge and the thinnest dark tone. A short forked streak at each brow's outer end from the front, and a thin dark line in the arch from the three-quarter view.
- 16: a two-tone band with a little more wave in its upper edge, a small notch at each outer end from the front, a clean round end from the three-quarter view.
- 12: the crispest two tones, the same small notches, and one short dark streak over the near inner brow from the front.

Not yet done on any of them: the judge sheets of the other four settings at 16 and 12, and B1's gate and sheet.


## q115: `bssoft` = 16, the user's choice (2026-12-14)

The user chose 16. All five settings drawn at it, each looked at: the plain person `scratch/brow/out/q115/judge.png` and close `out/zb/we16.png`; plain over the Neanderthal `out/q115-a.png`; gaunt, heavy over gaunt and `brow = 0.05` `out/q115-b.png`. Nothing comes through, nothing folds, the band is two tones with a clean round end from the three-quarter view on each. The measure table is q114's line for line, since smoothing moves no point. **Kept.**

Tried at 16 and taken out: the room's power `bsroomp` at 1 and 0.5 for 2. At 0.5 the lit lens at the midline came back; at 1 the band was no better. It stays 2.

Diagnosed and not found: at each brow's outer end from the front the dark tone's edge has a barb about 0.3 mm long, and on the side turned from the light the darkest tone ends in a small hook. Each of `brow_tuck`, `bsbend`, `bsfoot`, `bslap` and the temple's share switched to 0 alone left it there, so none of them makes it. It is under a pixel on the judge sheet and about 6 px at 21 px a mm; it is where the brow's hair will lie.

## q116: B1's gate was passing falsely, and passes now

Drawing B1's sheet again (`scratch/brow/eyesheet.sh`) with the holes counted over the whole picture and not a box: 75 px of the face's bone at the inner corner in the outer three-quarter view, x 679 to 688, in all three lid states. q102's set had it too (`scratch/brow/out/eye-q102/z.png` beside `out/eye-q115/z.png`); the box gate began at x 691. So B1 had not passed again at q102.

Cause, by sweep on that one picture: the still skin's inner edge stood 0.5 mm off the lids' ball (`pst`), and at the inner corner, with the eye set back, that left a slot between the edge and the lid's end. `pst` 0.4 leaves 28 px, 0.3 leaves 3, 0.25 and 0.2 none. Raising `eye_proud` only shrinks it slowly; `psc0`, `psci` and `psu` shrink it in part; `pstq`, `pscd`, `psbr`, `psba`, `eye_corner`, `eye_apart` and `psfwd` do nothing. `pst = 0.2`.

B1's gate, whole pictures, open / half / shut: front 0 / 0 / 0; outer three-quarter 0 / 0 / 0; from 35 degrees below 2 / 2 / 2 px of the face's bone at x 1059 to 1060, y 313 to 314. Those 2 px are not at the eye: they are a wedge between the still skin's outer edge and the braincase up by B1's stand-in brow, which that sheet draws because it draws no brow skin. With the brow's skin drawn the wedge is covered and from below reads 0 (`scratch/brow/out/eye-q117b/below-open.png`). B1's set `scratch/brow/out/eye-q116/set.png`, looked at: an eye open, half shut and shut from the three views, the lids' edges meeting the skin with no slot.

Both skins measured over the five settings after it. The eye's skin: 0 crossings, sharpest 107.0 to 119.8 degrees, shows through 33, 31, 16, 32, 33, which is its baseline before the change. The brow's skin: q114's table unchanged. Sheets: `scratch/brow/out/q116/judge.png`, close `out/zb/q116.png`, proof `out/proof116.png`, each looked at and the same reading as q115's. **Kept.** B1 is marked reopened in `notes/skin/eye-plain-readings.md` and its row of `notes/skin-run.md`.

## q117: the trial params folded in

`tgk` (1), `tga` (0), `tsp` (1) and `tbs` (0) are written into the formulas they switched (`bwtoff`, `bwbow`, `bwd2`) and gone from the params. `bs_st` is `bsrings`, the count of the skin's rings, 35. The judge sheet is the same file byte for byte as q116's (`scratch/brow/out/q117/judge.png`), the measure table unchanged, B1's gate unchanged.

## Where it stands at the close of the rounds (2026-12-14)

Against the goal, on the plain person, by the worker's look; the pass is the user's.

- Reads as a forehead, brow and temple from the front, three-quarter and profile: yes, `scratch/brow/out/q117/judge.png`.
- Flesh with thickness over a skull, form in the tones: yes; the brow's band is two tones, the temple one.
- Nothing breaks the reading: no bone or muscle through, no fold, no crossing, at all five settings by the table and by the sheets. The one mark left is the 0.3 mm barb above.
- The brow stands forward as a ridge and the skin falls back under it before the lid: yes, 7 mm of ridge on the plain person, and the Neanderthal's (`brow = 0.1, fore_round = 2.2`) draws clean, `out/q115-a.png`.

Of the run sheet's bar for a build step, this quest covers the first line and the borders. By its scope the measures low and high, the five creatures and Jobs are quests after it, and `./check-looks` is run at the end on the user's word.

Left in `reels/props/skull.toml` for the end's cleanup: `bwspan`, `bwrd`, `bwdir`, `bwcl`, `bwpt`, `bwsp0`, `bwE`, read by nothing drawn. Castings that must keep their look need pins for the defaults this quest moved: `orbit_set`, `orbit_turn`, `eye_proud`, `brow_tuck`, `bsbend`, `pst`.

## What this result assumes about work not yet done

- **The nose's skin covers the nasal root.** The brow's skin ends at its lower border between the eyes and a skirt stands in below it, down into the bone. The braincase shows at about [19.8, 0.5, 97.3] and [-19.8, 0.5, 97.3] px just outside that border, in every setting. B3's skin is to lap the border there; if it cannot, the border between the eyes is reopened.
- **The cheek's and the temple's lower neighbors take the lower border as it stands**, on the zygomatic arch's upper edge and the orbit's outer rim. Seen from 35 degrees below with nothing under it, the temple's shade stands in vertical strips (`scratch/brow/out/eye-q117b/below-open.png`); that view was not on this quest's judge sheet and is to be judged when the cheek is built.
- **The brow's hair lies over the band's upper edge and outer ends**, where the 0.3 mm barb is. If the hair is drawn thin or not at all there, the barb is reopened.
- **The eye's skin is tucked 4.5 mm short under the brow (`brow_tuck`) and stands 0.2 mm off the lids' ball (`pst`).** A heavy fold (`lid_hood` past a half) and the creatures' eyes (B1c) were not drawn at these values.
- **The skin is one still sheet.** A raised brow gathers up to 10 mm of forehead skin, and nothing here moves; the lines (`fore_lines`, `frown_lines`) are painted. Motion is M2's.
- **Only the plain person and four settings of the ridge and the temple were held.** Each measure across its range, the five creatures and Jobs are not drawn.


## The end of the quest (2026-12-14, on the user's word that the goal is met)

The user: the goal is met, and the barb is acceptable. Then, in order:

- **Cleaned up.** Out of `reels/props/skull.toml`: `bwspan`, `bwrd`, `bwdir`, `bwcl`, `bwpt`, `bwsp0`, `bwE`, and what they alone read, `bwLt`, `bwpf`, `bwVD` and the param `bsvd`. The judge sheet after it is the same file byte for byte (`scratch/brow/out/q120/judge.png` against q117's).
- **Castings pinned.** `adult`, `horse`, `cow`, `mouse`, `dog` and `cat` in `reels/skull-castings.liven`, and the head's use of its skull in `reels/props/head.toml`, write out the defaults they were made on: `eye_proud` 0, `pst` 0.5, `orbit_set` 0, `orbit_set_in` 0, `fore_round` 0, `brow_end` 0, `brow_edge` 0, `brow_lift` 0, beside the `brow` and `orbit_turn` each already gave. Two changes to the bone's ridge had no param and still moved the adult, the dog and the heads: its fall round the orbit and its relief's path and lip. They are behind `brow_arched` (1 the ridge as the quest left it, 0 as it was), and pinned at 0. Checked by drawing each with the skull of `2f9cf31a` and with the tree's, front and three-quarter, 800 px (`scratch/brow/pin.sh`): 0 px differ on all six castings and on four heads (`jobs-bone`, `lincoln-bone`, `kahlo-bone`, `mona-through`), and 0 again on four castings and a head with the eye built and the muscles drawn. `human` is not pinned; it is the plain person.
- **The gate, written from what the quest showed matters.** `Scripts/check-skin.sh` (`just skin`), with `reels/measure/brow-skin.measure.toml`, `reels/measure/still-skin.measure.toml` and the counter `Scripts/skin-holes.swift`. It holds both skins at the five settings (no crossing, no fold past 120 degrees, the brow's sharpest crease under 95, shows-through at most 20 and 34) and the eye's nine pictures with the bone inside the skin counted over the whole picture (0 from the front and the outer three-quarter view, at most 2 px from below). It passes on the tree, and fails when a bound is tightened under the reading. No test under `Tests/` reads `reels/`, so this is a script and not an XCTest.
- **Documents.** `notes/skin/brow.md` (the part as built), `notes/skin-run.md` (B2 done, the gate in the build step's shape), `notes/liven-method.md`, `CLAUDE.md`.
- **Checks.** `./check-looks`: 92 looks, 0 differ. `./check-tests`: 4,790 tests green.

## Reopened 2026-12-15, by the pupils quest

The socket's turn of 55.8 set the pupils 0.374 of crown-to-chin apart against Leonardo's 0.294. The pupils quest
(`notes/skin/pupils-readings.md`) turned it to 43.5 at an orbit of 0.085 with the eye at 0.8, and the outer orbital rim
then stood up to 13 px through the brow's skin. Mended at its root, the skin's lower border: pushed out to stand clear
of the bone beside the eye's outer corner and over the nose's root, 1 mm more over the procerus, and the skirt's
switch eased over columns 17–22. It passed again on this part's own gate at all five settings, shows 15/19/14/16/18
against 20, sharpest 87.7–92 against 95, and on its judge sheet the skin covers forehead, brow and temples with no bone
or tear; the brow's overhang is a little less than at q120.

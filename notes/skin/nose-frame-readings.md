# The nose's frame: the quest's readings

Step B3a of `notes/skin-run.md`, run as a quest (`docs/quests.md`) on 2026-12-14. Rounds are `a1`, `a2`, ... under the ignored `scratch/nose-frame/out/`. No skin is drawn in this step; the skin over the frame is B3.

**Reopened 2026-12-15 by the quest `nose-ring`, and passed again** (`notes/skin/nose-ring-readings.md`). Two passes below were read off a formula's named number rather than the surface it makes. *Outer leg, thick 0.7:* B3a's meshes measured 0.44 mm at the median square to the plate, down to 0, and crossed themselves 73 to 260 times a mesh, because of a corner and a crease in `lcE` at a 0.45 and each edge closed from one face. Under `nose_ring = 1` the plate is now 0.58 to 0.76 mm, median 0.700, with no crossing. *Outer leg, wide at its middle, 11.03:* that was the across-parameter, which `loP` lays about 1.18 times farther on the surface, so the leg was 13.05 mm straight across. It is narrowed at its root in `lhv` (`loVs`, the upper edge's arc solved on the surface) and now measures 11.03 as the arc and 10.84 straight, with the lower edge where it was. All 39 sizes are in range, re-measured.

## The goal

Agreed with the user on 2026-12-14.

> On bare bone and with no skin, the nose's frame reads as a plate of the nose's bone and cartilages that a person who knows them could name piece by piece, from the front, at three-quarters, in profile and from below.

What must be true of it:

1. **Every piece of form 0 is there, in its place**: the nasal bones leaning forward along the bridge, the opening under them, the spine, the middle wall's edge, the two upper side cartilages, the two lower cartilages each with its inner leg, bend, middle leg and outer leg, the grains at the outer legs' ends and the pad between the bends.
2. **Each size of form 0 is within its looked-up range** (`notes/skin/nose.md`, section 3), read by formula.
3. **The bones end 3 mm under the nose's measured back.**
4. **The outer nose does not move.** The existing nose's measures stay the outer nose's; the frame is sized from the outside in and stands inside it. The frame is behind a switch that is off by default, and every casting the corrected bone would move is pinned.

## The judge sheet

`scratch/nose-frame/judge.sh <round> [props dir] [extra with]`. The real skull, `reels/props/skull.toml`, plain person, at `size = 3200` (about 12 px a mm) under an orthographic camera, light from `[-0.3, 0.85, 0.55]`. Two rows of four cells, each 1000 px drawn and 800 on the sheet: the front, three-quarters (turn -40), profile (-90) and from below (pitch -60). The upper row is `nose_frame = 1`, the frame on bare bone; the lower row is `nose_bare = 1`, the outer nose as it stands, so a round that moves the outer nose shows. `scratch/nose-frame/numbers.sh` prints form 0's sizes beside their ranges, each read by formula through `probe.sh`, which traces a formula of the skull's own block on a scratch copy.

**A change to the sheet, said here.** The start sheet and `a1` were framed 12 px lower (`CY = -84`); from `a2` on the frame is centered at `CY = -72` so the bones' upper end is in the picture. Nothing else of the sheet changed. Each piece of the frame has a tint of its own from `a8` on (the middle wall slate, the upper cartilages the cartilage's own pale blue, the lower cartilages and the grains green, the pad yellow), since in one color the plates could not be told apart; the tints are the skull's, drawn only under `nose_frame`.

## Rounds

### start. The tree as R3 left it

`scratch/nose-frame/out/start/judge.png`. Bare bone under the nose: nasal bones as a low ridge on the face's roof 30 mm long, a pear-shaped opening 22.7 mm high that comes to a point at its top, no spine, no cartilage. `Scripts/check-skin.sh` green, 19 of 19.

### a1. The bones shortened and the opening lengthened. Kept

`nasal` 0.45 to 0.34 and the opening's length made a measure (`nose_open_l`, 0.62 to 0.67). So that the outer nose keeps its place, `nose_at` and `nose_root_at` are counted from `nose_from` (0.45, where the bones' end stood when the nose was measured) and no longer from the bones' own end. Seen: a taller opening under shorter bones; the lower row unchanged by eye.

### a2. The bones lean: a vault of bone along the bridge. Kept

`nasal_lean`: the bones leave the face's roof and run forward as a vault (`nasal-vault`, a mesh of rings in space) 7 mm thick at the root and 2 at its end, ending 3 mm inside the outer nose's back. Two faults mended inside the round: a parameter named `t`, which Bingo reserves, and the vault drawn inside out. Read: the bones' end 3.0 mm under the back, the bones 23.8 mm long.

### a3. The opening's top is an arch. Kept

The opening's outline (`nopn`, `piri`) has an arched top as wide as the bones' end in place of a point. Seen: a flask under the bones' end. Still wrong and left: from the front the vault shows no tone of its own against the face.

### a4. The nose's spine. Kept

`nose-spine`, a point of bone at the opening's lower rim, `nose_spine` forward and tilted up `nose_spine_up` degrees. At 5 degrees its line runs through the nose's tip, which is what the looked-up rule says of the spine's line. Seen in profile as a short point forward of the rim.

### a5. The middle wall's edge. Kept

`nose-septum`, a plate on the middle line from 7 mm under the bones down the back to its front corner, then down to 5 mm behind the spine's tip, its front edge bowing 4 mm. First drawn inside out; mended. Read: back edge 28.0 mm, front edge 23.4.

### a6. The two upper side cartilages. Kept after two mends

`nose-upper-r`, `-l`, plates wrapped round the bridge from the middle wall. First try failed: the width was turned into an angle by one radius, and the plate wrapped 268 degrees round the bridge. The arc round the bridge grows very unevenly with the angle (3 mm at 60 degrees, 11 at 130, 20 at 150), so the angle is now found by inverting the arc through three knots (`uinv`, `uarc`).

### a7. The two lower cartilages. Kept after one mend

One strip a side bent in a U (`lcC`): foot, inner leg, middle leg, bend, outer leg. The inner and middle legs are in the skull; the outer leg is a mesh of its own in its nostril's part (`nose-outer-leg-r`, `-l`), so it moves with the wing. The outer legs first drew inside out: round the fold of the U, the face of the inner leg toward the middle line is the face of the outer leg toward the skin. Mended.

### a8. The grains, the pad, and a tint a piece. Kept

Two grains a side at the outer leg's end, in the nostril's part; the pad of fat between the bends, by `dome_gap`. Seen: the plate now reads piece by piece.

### a9. Fit: the frame under the outer nose. Diagnosis

The lower row drawn with the frame switched on as well. **This reading was wrong, found at d1 below:** the judge script never passed the switch to the lower row, so the frame was not drawn in it. What it claimed, that nothing of the frame shows through the outer nose, was untrue of the outer legs and the grains. Also in this round: the bones lengthened toward the range's upper end, the upper cartilages' widest place set lower, and the outer legs lifted. Seen and wrong: the upper cartilages stood through the bone above the bones' end, as two horns.

### a10. The cartilages held inside the vault. Kept

Under the bones a cartilage is held below the vault's inner face (`nbin`, `nfUB`). The horns are gone.

### a11. The upper cartilages' sides set lower. Kept

By the looked-up rule the upper cartilage runs 7 mm under the bones on the middle line and 3 at its sides; written that way (`ush`), its side stands 4 mm lower, and its lower corner comes down to the outer leg's upper edge, which is where the rule puts it.

### a12. Every size into its range. Kept

The numbers table read three sizes out: the opening 23.4 mm across (24 to 26), the upper cartilage's width, and the middle leg 8.07 mm (7 to 8). Mended: `nose_open` 0.13 to 0.136, with the outer nose's foot still counted from 0.13 (`nose_open_from`); the upper cartilage's width set by the inverted arc; the middle leg's lower end moved. 39 of 39 sizes in.

### a13. The close

`scratch/nose-frame/out/a13/judge.png`, `scratch/nose-frame/out/a13/numbers.txt`. The upper cartilages' lower corners widened a little toward the outer legs; the castings pinned.

## Rounds after the first stop

The quest was stopped at a13 with five faults listed as left. The user sent it back the same day: a quest stops when the goal is met, and none of the five was the user's to decide. The rounds below work them.

### d1. The skin's depth over each piece. Diagnosis

`scratch/nose-frame/depth.sh` reads, with the outer nose and the frame both drawn, how many of each piece's vertices stand outside the outer nose (the `nose` mesh and its two lobes) and how deep the rest stand, and what a view sees of the frame through the nose from the sheet's four ways. Its table at a13 is `scratch/nose-frame/out/a14/depth-before.txt`: the outer leg 603 of 975 vertices outside, both grains wholly outside by 1.8 mm, 773 vertices of the frame seen through the nose. The picture agreed once the frame was truly drawn under the nose (`scratch/nose-frame/out/d1/both.png`): each outer leg stood out of the side wall as a plate, with its grains. a9's reading is struck above. The judge script now draws this check every round as `out/<round>/both.png`, beside the sheet and no part of it.

The cause, by formula: the outer nose's body is 7 to 9 mm from the middle line all the way down its end and back to the face (its radius 6.8 at 90 degrees round, 10.3 at 130, 16 at 150, where it has turned toward the face), and its lobes reach up only to y -30. a13's leg ended 11.1 mm from the middle line.

### a14. The outer leg laid on the outer nose's own surface, 3 mm inside. Kept for its shape, failed for its sizes

New in the skull: `nft`, `nfc`, `nfr`, `nfW`, `nfa`, `nfd`, the outer nose by a distance down its end and an angle round, and `loP`, the leg laid by that address. Seen: nothing of the frame shows through the outer nose; the leg is a convex plate that wraps back along the side wall, where a13's was a flat blade. But 4 sizes left their ranges: the leg's angle to the middle line 26.4 degrees (32 to 40) and its lower edge 9.0, 9.5 and 13.4 mm from the rim. `scratch/nose-frame/out/a14/judge.png`, `both.png`, `numbers.txt`.

**What the numbers show: the existing outer nose cannot hold a leg of form 0's size 3 mm under its skin.** The angle is the leg's sideways run over its run up the end. Its heights above the rim fix the run up the end at 10.5 to 12.6 mm; 32 degrees then needs its end 9.2 mm or more from the middle line; the wall there is 9.2 mm at its own surface and 7.9 at 3 mm deep. Inside the wall at 3 mm the most the angle can be is about 26 degrees, and at 1.3 mm about 28. A real nose is about 24 mm across above the wings; this one is 16 to 18. So the leg keeps a14's laying on the wall's curve and is set out from it where the wall falls short (`loE`), and B3b's skin, which is laid over the frame, is wider there than the existing nose. This is in "What this result assumes" below and is the one thing in this quest that is the user's to overrule.

**The judge sheet's numbers changed here.** The three rows "outer leg's lower edge above the rim" were straight distances to a point on the rim's outer side (`lrim`), which stands out on the lobe; with the leg where it belongs that distance measures the lobe's bulge. They are now heights up the nose's end, `nft` of the rim less `nft` of the leg's lower edge, which is what "stands above the rim" says.

### a15. The leg at the middle of its ranges. Kept

`lotL` 10.3 mm up the end from the bend, `loaL` 135 degrees round, `loE` 5.6 mm, the leg 10.6 wide. By formula: 19.0 long, 10.6 wide, 36.8 degrees, its lower edge 5.3, 7.2 and 11.7 above the rim (the sheet's "about 36", "about 5, 7, 11 to 13"). a13 had three of these at a range's end. Its end stands 10.4 mm from the middle line, 2.6 mm outside the existing wall. Seen: two broad plates spread from the bends; from below they are wings, no longer arcs on edge. Wrong: a row of dark dashes across each plate, and the second grain adrift in the opening. `scratch/nose-frame/out/a15/judge.png`.

### a16. The grains in a line off the leg's end; the leg cut finer. Kept, the dashes not mended

The grains are 2.1 and 5.5 mm off the end along the leg's own run. The dashes drew finer and stayed, so they are a crease in what the leg is laid on, not the mesh's cut. `scratch/nose-frame/out/a16/judge.png`.

### a17. The crease: the nose's body blended into its end. Kept

`nfr` stepped where the outer nose's body gives way to its end cap, and the leg crossed the step. It is blended over 2.5 mm each side. The dashes are gone. 39 of 39 sizes in range, `scratch/nose-frame/out/a17/numbers.txt`. `both.png`: the front three fifths of each leg is under the outer nose; its rear and the grains stand out of the wall, as a14 says they must. `scratch/nose-frame/out/a17/judge.png`.

### a18. The bone vault's end beveled shut. Kept, though the notch it was aimed at stayed

A dark notch showed under the bones' end at three-quarters. First guess: the vault's open end showing its inside. The inner arch now runs out to the outer over the last tenth (`nbev`). The end reads as a thin edge of bone, which is right, and the notch did not move. `scratch/nose-frame/out/a18/judge.png`.

### a19. The cartilages' hold under the bone eased in over 2.5 mm. Kept, the notch still there

Second guess: the step where the cartilages stop being held inside the vault (`nfUB`). Eased; the notch did not move. Two guesses failed, so the next round is a diagnosis.

### dg. Which piece makes the notch. Diagnosis

The notch drawn with each piece's inner face in a color of its own (`scratch/nose-frame/propsd/`, `out/dg*`). It is the upper side cartilages' inner faces, seen past their thin upper edges where they tuck under the bone, drawn in the hole's dark.

### a20. The upper cartilage's edge tapered, set under the middle wall, and every plate's inside its own color. Kept

The upper cartilage thins to nothing over the first fifth of its width from the middle line and sits 0.6 mm lower there, under the middle wall's edge; every plate's inner face is its own tint a third toward the dark, not the hole's dark. The notch is gone from all four views. `scratch/nose-frame/out/a20/judge.png`.

### a21. The seam between the two nasal bones as a groove. Failed, taken out

From the front the vault read as one hood of bone. A groove of relief down its middle did not show at this size in the face's flat tone. Taken out.

### a22. The seams as drawn lines. Kept

Three thin lines of art on the vault (`nasal-seam-m`, `-r`, `-l`): the seam between the two bones and each bone's seam with the upper jaw. From the front the vault now reads as two nasal bones. The eight pins and both morph reels 0 px different. `scratch/nose-frame/out/a22/judge.png`.

### a23. The bends set deeper, the legs fitted again. Kept

`depth.sh` had the bends 1.3 mm under the outer nose's tip, where form 0 gives the tip's skin 2.5 to 3.5. The bends are set 5.4 mm in from the tip's surface (were 3.3) and the middle leg's knee moved to keep its length; every vertex of the bends is now 2.5 mm or more under the skin and the pad more. 39 of 39. `scratch/nose-frame/out/a23/judge.png`.

### a24. The outer leg's upper side widened into a convex plate. Kept

The leg read as a strap. Its upper edge is bowed up 1.7 mm over its front two thirds (`lup`), so it is the broad convex plate of form 0, 11.0 mm wide at its middle. From below the two legs now read as wings. `scratch/nose-frame/out/a24/judge.png`.

### a25. The upper cartilage's lower edge under the outer leg's upper edge. Kept

The two met edge to edge. The upper cartilage's lower edge is carried 2 mm farther down at its side (`ulo`) and the leg's front lifted slightly. By probe the lap is 2.0 mm at the plate's middle and 2.7 mm toward the back, and comes to nothing at the front where the two part round the middle wall's corner, which is where the real ones part. 39 of 39; the upper cartilage 13.6 mm wide (12 to 14). `scratch/nose-frame/out/a25/judge.png`.

### a26. The legs' ends rounded. Kept

Close views (`scratch/nose-frame/view.sh`, `out/v25/c.png`) showed the inner legs' feet ending in a fishtail notch with sharp corners and the outer legs cut square. Each leg's width now closes round over its last 1.5 mm (`lend`), and the foot's flare is spread over more of the inner leg, so a foot is a rounded paddle. `scratch/nose-frame/out/a26/judge.png`, `out/v27/c.png`.

### a27. The lower cartilages' tones softened. Kept

The near plate's tone edge was ragged, with small steps where the outer leg's mesh overlaps the bend's. `soften = 3` on the four lower-cartilage meshes: one smooth tone edge, no steps. 39 of 39, `scratch/nose-frame/out/a27/numbers.txt`; depth counts `out/a27/depth.txt`; the eight pins 0 px different. `scratch/nose-frame/out/a27/judge.png`, close views `out/v27/c2.png`.

**A slow script, mended here.** `numbers.sh` read its 39 sizes one after another, a load of the skull each, about four minutes a round. It now puts every probe in one copy of the skull and traces them at once: 25 s, the same table.

## The result, against the goal

1. **Every piece there, in its place, and nameable:** met by the picture, `scratch/nose-frame/out/a27/judge.png`. From the front: the two nasal bones with their seams, the two upper cartilages as a shield under their end, the middle wall between and below them, the two outer legs as broad convex plates, the pad between the bends, the middle legs parting, the inner legs and their rounded feet. In profile: bone, upper cartilage lapped under the outer leg, middle wall, the leg with its two grains, the bend and the pad at the tip, the inner leg running back to its foot above the spine. From below: the two legs as wings round the opening, the inner legs and feet either side of the middle wall.
2. **Each size within its range:** 39 of 39, `scratch/nose-frame/out/a27/numbers.txt`. Among them: bones 25.7 mm long (21 to 26); opening 28.6 high, 24.5 across, 17.1 at its top; spine 5.4 forward; middle wall's back edge 26.8, front edge 23.7; upper cartilage 20.5 long, 13.6 wide; outer leg 20.5 long, 11.0 wide, 36.9 degrees to the middle line, its lower edge 5.4, 7.4 and 11.8 above the rim front to back; middle leg 7.8, the two parting at 32.9 degrees; bends 5.4 apart and 7.0 ahead of the middle wall's front corner; inner leg 10.3, feet 7.4 apart; pad 2.2.
3. **The bones' end 3 mm under the back:** 3.0 by formula.
4. **The outer nose does not move:** `./check-looks` 92 looks, 0 differ. The castings `adult`, `horse`, `cow`, `mouse`, `dog`, `cat` and the head's skull, with and without `bones`, each draw 0 px different from the committed skull, front and three-quarter (`scratch/nose-frame/pin.sh`, after a27); the two morph reels 0 px different after a22, and nothing since has changed anything outside the `nose_frame` switch. The plain `human`, which is drawn with no nose, takes the corrected bone and differs, as meant.
5. **Each cartilage the skin's depth inside the outer nose:** met for the upper cartilages, the middle wall's edge, the bends, the pad and the front three fifths of each outer leg (`out/a27/depth.txt`, `out/a27/both.png`). **Not met, and cannot be on this outer nose, for the outer legs' rear and the grains:** see the next section.

`Scripts/check-skin.sh` 19 of 19 before the first round and after the last. `./check-tests` 4,790 green. `./check-looks` 92 looks, 0 differ. No surface was added to the gate: this step draws no skin.

## The one thing that is the user's: the outer nose's side wall is too narrow for form 0's outer leg

The quest was told two things that a14's numbers show cannot both hold on the existing outer nose: the frame at form 0's sizes, and each cartilage the skin's depth inside the existing outline. The outer nose's side wall stands 7 to 9.4 mm from the middle line where the outer leg ends. A leg 17 to 23 mm long laid 3 mm inside that wall can reach 26 to 28 degrees from the middle line at most; form 0 says 32 to 40.

The frame is drawn true to form 0. Its outer legs follow the wall's own curve but are set out (`loE`), so the rear two fifths of each leg and its grains stand outside the existing wall, the leg's end by 1.8 mm, as `out/a27/both.png` shows in teal. That makes B3b's skin over the wings' upper part about 4.8 mm wider a side than the existing nose there, which is the wing's crease region the existing loft draws too narrow. The other choice is a leg at 27 degrees, out of form 0's range, inside today's nose. The first was taken because the bar names form 0's ranges and the existing nose's side wall was fitted to no cartilage.

**Settled by the user, 2026-12-14:** the frame stays true to form 0, as the more naturalistic and flexible result. B3's skin is laid on this frame and is fuller than the existing nose over the outer legs' rear; the existing nose's side wall there is not a target.

## What this result assumes about work not yet done

- **B3b's skin is wider than the existing nose over the outer legs' rear**, as above. If the user chooses the other way, `loE` goes to 0 and `loaL` to about 131, and the angle's row fails.
- **Depth is read to the existing outer nose** (`depth.sh`: `liven measure` clearance and what shows through from the sheet's four views). The clearance's sign is not reliable for thin plates near the lobes; what shows through is the reading trusted.
- **`nose_thick` is carried through every depth but was drawn only at 1.**
- **The outer leg's heights above the rim are heights along the nose's own line, read against a rim placed by formula** (`lrim`: the nostril's long line, set out half the nostril's width and 1.5 mm). When B3b gives the wing a real rim, read them again.
- **`nose_spine_up` at 5 degrees was set by the rule that the spine's line meets the tip, on the plain nose only.** The rule sheet found no measured direction.
- **Only the plain person was drawn.** The frame follows the outer nose's measures by construction, but no other nose's frame has been looked at; the creatures' castings are pinned to no lean and no spine and draw no frame that has been judged.
- **The pieces' tints, the seams' lines and `soften` on the lower cartilages are for reading the plate.** Under skin they do not show.


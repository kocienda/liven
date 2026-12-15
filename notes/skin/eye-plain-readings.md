# The plain eye: readings

The readings of the arc that builds the eye as three plain pieces, an eyeball, two skinned lids that turn and still skin round the opening (`briefs/skin-eye-plain-brief.md`). Each step's readings are by the bar's terms, with the picture each was read from. The pictures and the trial's files are in the main checkout's ignored `scratch/eye-plain/`, which outlives the arc.

## The scratch folder

- `build.sh` writes `props/skull.toml` from the arc's `reels/props/skull.toml`, with `lets.txt` at the end of its `bingo` block, `params.txt` at the head of `[params]`, `shapes.txt` at its end, and the right eye's two lid caps (`lid-upper-r`, `lid-lower-r`) rewritten as skinned lids. `props/skull-mark.toml` is a copy of the tracked one, which the skull uses.
- `shot.sh <name> <rx> <ry> <with> [s w h]` draws one view of the right eye; `views.sh <tag> <with> [views]` draws the views at 1,600 by 1,200 (17.6 px to the mm) and a sheet of them. The views: `front` (0, 0), `below` (35 degrees below) and `qm40` (the outer three-quarter view, 40 degrees).
- `px` reads a picture's pixels (`row`, `col`, `find <color>`, `diff`), and `sheet` lays pictures on one sheet.
- The `liven` drawn with is the arc worktree's, `.build/incremental/debug/liven`.

## Step 1: skinned lids that shut by overlap

**The lids.** Each of the right eye's caps keeps the skull's shape and turn, a cap of a ball about the eye's middle in a part of its own, and is given the skin's color (`$skin_color`) in three tones, `soften` 3 sU, and an edge: the cap is cut by a plane a hair inside its open end (`cut`, `cut_at`), so its `rim`, 1.6 sU, stands as a wall at the edge, toned a step deeper by a `hollow` of the same depth. A cap is rigid, so its shape is the one it has shut: open is the shut lid turned back.

**Which lid laps which: the upper over the lower, everywhere.** The upper lid's ball is 1.015 of the skull's lid ball and the lower's 1 (`epover` = 1), the skull's own order swapped. Shut, the upper lid's edge comes down to 22 degrees below the level line and the lower's up to 14 below, so the upper lies over the lower along the whole shut line and the line is the upper lid's edge, low on the eye. Past the corners, where the two caps cross, the upper lies over the lower too, so one lid always lies over the other.

**The shut line is the lash line.** Shut, with the lids alone, there was no line from the front: two lids of one color meet with nothing between them, and the edge's wall faces down and back once the lid has turned, so only the view from below saw it (`out/a-sheet.png`, bottom row). The brief's lash line, painted along the upper lid's edge over the join ([B02]), is the mend: a band of `#3b2622` 1 sU wide on the lid from its edge, laid over `lid-upper-r` at its edge's front (`lash-u-r`). It ran first to the corners and stopped square about 3 mm short of the outer end in the three-quarter view (`out/b-shut-qm40.png`). It now runs `eplx` (15) degrees round the edge past the corner and tapers to a point over its last quarter (`out/c-shut-qm40.png`). Open, the same band is the upper lid's lash line.

**The set** (`out/c-sheet.png`: open, half shut and shut, each from the front, from below and from the outer three-quarter view; every picture looked at):

- *Term 2, the pupil and iris covered under a lid.* Half shut, the upper lid cuts the iris and pupil at its edge in all three views (`out/c-half-*.png`); shut, 0 px of iris (`3f6f8f`) and 0 of pupil (`221f1b`) in all three views. Passed on the lids alone.
- *Term 3, one clean line from corner to corner, shut.* From the front, from below and from the outer three-quarter view the shut eye is one unbroken dark line from corner to corner, 12 px (0.7 mm) wide at the middle from the front, tapering at its ends (`out/c-shut-front.png`, `-below.png`, `-qm40.png`). Passed on the lids alone.
- *Term 4, no back of a surface.* No lid's inside shows in any of the nine pictures; from below, the edge's wall shows as a darker band under the lash line, which is the lid's thickness. Passed on the lids alone.
- *No eyeball through the shut lids.* 0 px of the eyeball's white (`fbfaf4`) in the three shut views.
- *What the lids alone leave to the still skin.* From the outer three-quarter view the orbit's lit inner wall (`f7ecd7`, bone) shows as a crescent between the lids' outline and the socket's dark wall, open and shut, and shut 5 px of the skull's pink corner piece (`d27372`) stand beside the inner corner (`out/c-shut-qm40.png`, x 656, y 635 to 639). Both are outside the lids, where the still skin's inner edge lies on them; neither is eyeball through a lid. They are Step 2's to cover, and terms 1 and 5, which want the still skin, are not read here.
- The lower lid shows its ball's form in three tones from the front, the light coming from above; `soften` takes no tone patch away there because each tone is the ball's own form.

`./check-looks` green with the tracked skull untouched.

## Step 2: still skin round the opening, corners first (stopped at the inner corner)

**The construction.** `still-skin-r` is a mesh of rings in space in the skull's own part (`shapes.txt`, `lets.txt`'s `ps…` lets, `params.txt`'s `ps…` params): 96 round by 16 rings, from an inner ring on the upper lid's ball (1.015 of the skull's lid ball) stood off it by the skin's thickness (`pst`, 0.5 mm), out to a ring on the orbital rim. The inner ring is worked from the lids at rest (`luA(0, 0, 0)`, `llA(0, 0, 0)`), so it does not move in a blink: round the upper lid's edge and back round the lower's, moved off each edge across the ball by the strip that shows (`psu` 2 mm at the upper middle, `psl` 0.8 mm at the lower, `psc0` 0.6 mm at the corners). Between, each point's direction from the eye's middle and its distance are blended from the inner ring to the outer. Edge `rim` and `hollow` 0.6 mm, `soften` as the lids, the skin's color in three tones. It loads with the skull, and from the front its outer side, its upper and lower spans and its outer corner cover what they should (`out/d-front.png`).

**The fault, at the inner corner.** From the front and from the outer three-quarter view, a crescent of the face bone shows inside the skin's outline beside the inner corner, between the lids' inner ends and the skin, open and shut (`out/d-front.png`, `out/d-qm40.png`; colored by `bone_face` in `out/i-front.png`, it is the `face` mesh). Along row 620 of the front view: 63 px of lit bone (`f7ecd7`) and 35 of its shade (`bdb59d`) between the skin's edge and the corner piece. It was there with the lids alone too (`out/c-open-front.png`, 117 and 35 px on the same row). The cause, by pictures: the skin runs behind the face bone's wall on the nose's side. Pushing the sheet 4 and 8 mm farther from the eye's middle moved the crescent's outer edge by nothing (`out/f-b4.png`, `f-b8.png`); pushing it forward along the way the eye faces narrowed it (`out/g-f4.png`, `g-f8.png`, `j-front.png`); colored, the bone in front is `face`. Near the inner corner the lids' ball itself lies behind that wall, which is how the skull hangs its lids ("the bone hides all of a lid but what crosses the opening"), so an edge that rests on the ball there is inside the bone.

**Mend 1: the sheet held forward of the bone**, and its inner edge with it near the inner corner (`psfwd` 8 mm along the eye's facing, peaking at the middle of the sheet; `psfc` 6 mm at the inner corner, falling off round the ring). From the front the crescent narrows to a wedge: on row 620, 24 px of lit bone and 35 of shade (`out/n1-front.png`); from the outer three-quarter view a band of the bone's wall still stands between the lids' inner ends and the skin, 29 px lit and 38 shaded on row 620, with two darker bands beyond (`out/n1-qm40.png`). The bone at the corner piece's side is unchanged by it: the wall there stands forward of any edge that rests on the lids' ball.

**Mend 2: the outer ring carried past the rim and landed on the bone** (`psor` 1.12 orbit radii, `land` of the last ring on `braincase`, `face` and `malar-1` at 1.5 mm, `reach` 0.5). It lands, with no refusal, and changes nothing at the inner corner: on row 620, 86 px of lit bone and 35 of shade from the front, 71 and 38 from the outer three-quarter view, shut as open (`out/n2-front.png`, `n2-qm40.png`, `n2-shut-qm40.png`). It also opens a notch with the skin's inside color at the lower inner side, where the landed ring meets the cheek (`out/n2-front.png`).

**Terms read.** Term 1 fails at the inner corner in both views with either mend (the numbers above). Term 4: the inside color shows at the lower inner notch with mend 2. Terms 2 and 3 are as Step 1 left them; the skin covers none of the iris and pupil and stands outside the shut line. The sheet of both mends beside the lids alone: `out/n-sheet.png` (top, front; bottom, outer three-quarter; left to right, the lids alone, mend 1, mend 2).

**What would change about the construction.** Near the inner corner the still skin cannot both rest on the lids' ball and lie in front of the bone, because the ball is behind the bone there. One of: the skin's inner edge leaves the lids near the inner corner and lies on the bone, landed on `face` at the skin's depth, with the lids' inner ends tucked under it, so the corner is the skin's edge over bone and not over a lid; or the eye and its lid ball stand forward of the face bone's wall at the inner corner (the skull's eye seat moved out); or the bone's wall beside the inner corner is cut back to lie under the skin's edge.

### Step 2 resumed: the skin onto the bone at the inner corner

The user's word: near the inner corner the skin's inner edge leaves the lids and lies on the bone, the lids' inner ends tucked under it (written into the arc's brief under [B02] item 3).

**Built.** The first ring is landed (`land`, `ring = "first"`, `reach` 0.4) on `lid-upper-r` and `lid-lower-r` at the skin's thickness (`pst`, 0.5 mm) and on `face` at `psbd`, so each point rests on the lids' ball and goes onto the bone only where the bone stands in front. The sheet is held forward of the bone along the eye's facing (`psfwd` 8, `psease` 1), the inner corner's points are started 4 mm forward of the ball (`psfc` 4, so they land on the bone's face and not in a crease), and the outer ring is the orbital rim (`psor` 1.04, no landing of the last ring).

**Readings** (a box x 560 to 700, y 500 to 740 round the inner corner at 1,600 by 1,200; `corner.sh`, and bone colored by `bone_face` magenta and `bone_brain` green to tell the meshes apart):
- `psbd` 0.5: a sliver of the face bone's shade along the inner corner, 11 px on row 620 (`out/o-front.png`). 0.15: wider, 21 px (`out/p0.15.png`). 1.2: the landing refused (crease of `lid-lower-r` and `face`, 2.5 px inside `face`). 2: no bone on row 620 from the front (`out/p2.png`).
- With `psbd` 2 and `psfc` 4: from the front, 0 px of either bone in the box and 500 px of the skin's inside color, the edge's wall in short dark ticks at the inner corner (`out/t-front.png`). From the outer three-quarter view, 1,024 px of `braincase` (the orbit's inner wall, seen past the lid's inner end), 482 of the face bone's shades and 368 of the inside color (`out/t-qm40.png`). From below, the face bone shows in the box outside the skin's outline (`out/t-below.png`).
- `psfc` 8: the edge stands off the lid and the bone shows between them from the outer three-quarter view (`out/r8-qm40.png`). `around` 192: the sheet folds at the inner corner and shows its inside color across it (`out/s-sheet.png`); 96 kept.
- Adding `braincase` to the first ring's landing: at depth 0.5 it is never the nearest and changes nothing; at 1.5, 2, 2.5 and 4 the landing is refused where it meets the upper lid's ball (crease of `braincase` and `lid-upper-r`, 1.2 to 1.6 px inside the lid, at 165 to 184 degrees round). A three-cover solve in `Landing.swift` was tried and diverged; it was taken out, and the engine is as it was.

**Still open at the inner corner:** from the outer three-quarter view the orbit's inner wall (`braincase`) shows between the bone-landed edge and the lids' inner ends, because at the corner the face bone and the lids' ball do not meet: there is socket between them, and an edge on the face bone cannot reach over it. Term 1 is not yet passed there.

**Further readings, same box, outer three-quarter view, bone colored.** The first ring is now landed on `eyeball-r` at the lids' ball radius plus the skin (`psrI - eR`, a closed smooth ball, so no cap's cut edge lies in the crease) and on `face` at `psbd`; the drawing settings are `eye_bare = 1, psfwd = 8, psease = 1, psor = 1.04, psreach = 0.001, psbd = 2, psfc = 4, psbb = 0.5`. With them: from the front 0 px of bone and 473 px of the inside color (`out/y0.5-front.png`); from the outer three-quarter view 1,046 px of `braincase`, 338 of the face bone's shades and 355 of the inside color (`out/y0.5-qm40.png`). That picture shows where the `braincase` is: inside the skin's opening, between the skin's inner corner and the lids' inner ends, with the corner piece in it. The skin's opening runs medial of where the lids visibly end.
- `braincase` in the first ring's landing at 2 beside the eyeball: refused, the crease of `braincase` and `face` 5.06 px inside `face`, at 176 degrees round, with the engine trying each blocking cover's crease in turn and a capped three-cover solve; neither settled, and both were taken out. `psbd` 3 with `psbb` 2 loads and shows more `braincase` (1,703 px).
- Pulling the skin's inner corner in along both lid edges (`psci`, degrees): 4 and 8 move the edge little, since its points land back on the bone, and tear the sheet below the corner (`out/ci8-qm40.png`: 1,569 px of `braincase`, 1,729 of the face bone's shades).

**What this settled** (the user's word, 2026-12-13; the arc's brief, [B02] items 3 and 4 and [B06]'s rules). The inner corner is where three things meet, the lids' ball, the face bone and the orbit's inner wall, and no surface's edge closes it. The still skin goes back to its plain form, its inner ring on the eyeball's ball alone and its outer on the rim alone, and the corner is closed by a fourth piece, a corner fill grown from the skull's `eye_corner` piece, gated by the colored-bone count in the three views, open and shut. The skin's edge landed on the bone is withdrawn.

### Step 2 by the corner's rules: the plain sheet and the corner fill

**The gate** (`gate.sh`, `px holes` in the scratch folder): each view open and shut, the face bone drawn magenta (`bone_face`) and the braincase green (`bone_brain`), and the bone and the skin's inside color counted where no path of bone or background reaches them from the picture's edge, so only what shows inside the face's outline is counted, each enclosed piece listed with its bounds. Zero passes.

**The plain sheet.** Inner ring landed on `eyeball-r` alone at the lids' ball radius plus the skin, outer ring on the rim (`psor` 1.04), held forward 8 mm (`psfwd`, `psease` 1), with no corner terms. Every hole is at the inner corner but two small bits at the outer corner from below: front 9,534 px (x 521 to 636, y 536 to 711), below 4,960 (and 46 and 35 at the outer corner), outer three-quarter about 16,600 of the face bone and 1,829 of the braincase; shut the same (`out/g-plain-*.png`). The colored pictures show the face bone standing in front of the eye's ball at the inner corner from all three views.

**The corner fill, scanned once at three values** of the skull's `eye_corner` (0.14 as cast): 0.3 and 0.5 change nothing from the front or below (9,546 and 9,531 px from the front), since the piece stays behind the bone; 0.8 draws it as a ball about 11 mm in radius over the iris and still leaves 3,663 px from the front, 1,937 from below and 3,866 from the outer three-quarter view (`out/h-sheet.png`). The count does not fall steadily, and the fill closes nothing at any size an eye's corner could be.

**The number.** From the front the face bone covers the eye's ball across a patch at the inner corner about 115 by 175 px, 6.5 by 10 mm, the far side of which is the skin's edge on the ball. A corner of an eye is a few millimetres. So, by [B06]'s rule, the eye is seated too deep behind the bone at its inner corner, which is a measure of the skull's, and the arc stops with it.

### Step 2 closed: the eye seated forward, the corner filled

The user's word after the stop: seat the eye forward ([B02], [B06] in the arc's brief). Each measure scanned once against the gate, every count from the outer three-quarter view unless said:

- **`eye_proud`** (U, about 180 mm): 0.01, 0.02, 0.035, 0.045, 0.055 give 9,534 → 7,173 → 5,211 → 1,815 → 86 → 0 px from the front, and 12,700 → 8,800 → 3,700 → 1,840 → 1,680 from the outer three-quarter view, where it stops. **0.055, about 10 mm forward**, is the least that clears the front and below.
- **What it leaves:** with the skin painted blue and then hidden, the remainder is the nose-side wall of the orbit passing through the skin just beside its edge. That wall runs front to back beside the eye, which is why moving the eye forward stops clearing it. The skin's edge offsets (`psci`, `psp`), its wall (`psrim`) and its forward hold (`psfwd`) each change nothing, so none is a number for it.
- **`eye_apart`**: 0.005 → 1,461, 0.01 → 1,403, 0.015 → 1,403. The skull holds it to the room its opening has. **0.01** is kept.
- **`psc0`**, the skin edge's offset at the corners: −0.5 mm closes the outer corner's two bits from below (95 → 0 px). Kept.
- **The corner fill** (`corner-fill-r`, `[B02]` item 4): an upright ellipsoid on the lids' ball at the skin's inner corner, long along the corner, in the skull's corner color. Centered on the ball it sat behind the bone. Stood 1 mm out from the ball (`psfo` 1; 2 and 3 go back up), its width does nothing (1.8, 2.4, 3 mm: 950, 942, 937 px), since what remains lies beyond its ends. Its height closes it steadily: 7, 9, 11, 13, 15 mm give 618, 343, 163, 78, 64 px. It lies almost wholly under the skin and shows only as a small pink corner, the size of a real one. **16 mm by 3.6 mm, 1 mm out.**
- **The last specks**, 2 to 3 px lines between the lid's edge and the white beside the corner: the gap under the lid, where the lid's ball stands about 2 mm off the eyeball and its edge wall was 1.4 mm. `eprim` 2, 2.4, 2.8 sU give 13, 3, 3 px. **2.4** is kept.

**The gate with these settings** (`gate.sh`, scratch defaults now: `eye_proud` 0.055, `eye_apart` 0.01, `psc0` −0.5, `psfh` 16, `psfo` 1, `psfw` 1.8, `eprim` 2.4): 0 px of bone, braincase and inside color in all three views, open, half and shut (`out/f-*.png`, `out/g-final-*.png`).

**Terms read** on the set in real colors (`out/fin-sheet.png`, every picture looked at):
- **1, nothing shows that should be covered:** passed, by the gate.
- **2, pupil and iris covered under a lid, never drawn over one:** half shut the upper lid cuts both in all three views; shut, 0 px of white, iris and pupil in all three.
- **3, shut in one clean line:** passed in all three views.
- **4, no back of a surface:** 0 px of the skin's inside color in all nine pictures.

**Left to Step 3:** tone. From the front the lower lid's ball shows as a darker band under the eye, and the still skin's own tones are not yet judged against term 5. The skull's default `eye_proud` and `eye_apart` move when the eye is built in ([B09]), and `./check-looks` will say which references move.

### Step 3: the plain eye to its terms

**The fold's two measures**, wired to the still skin's edge over the upper lid with the meanings of `notes/skin/eye.md` section 5: `lid_crease` is the crease's height above the lashes, c = 12 × crease × b mm with b the iris's width over 12 mm; `lid_hood` sets the strip of lid the front sees, e = (1 − hood) × 0.7 × c mm, and past a hood of 1 the edge hangs 5 × (hood − 1) × b mm below the lashes. The edge's height round the lids' ball at the lid's middle is worked so that the front sees e (`psuF` in the scratch `lets.txt`), and what it adds to the edge's resting height falls off toward the corners by a power, `psq`. At the plain eye's 0.6 and 0.6, e is 2.0 mm.

- **The strip, term 6's number:** from the front, through the pupil's column at 1600 × 1200 (`out/s3e-front.png`, the iris 203 px across, 16.9 px a mm), the worked height alone leaves 24 px, 1.4 mm, between the lash line's top and the skin's edge. A correction of 0.6 mm gives 32 px (1.9 mm), and **0.75 mm (`psfix`) gives 34 px, 2.0 mm**, which is kept.
- **The corners:** raising the edge across the whole upper side opened a sliver of face bone at the inner corner from the outer three-quarter view (x 577 to 579, y 509 to 514). With the added height held toward the middle by `psq`: 2 → 7 px, 4 → 1 px, 6 → 0 px. **6** is kept; the strip is unchanged by it.

**The lines below the eye.** Tried first as shallow dents in the still skin's own surface (the lower crease 0.4 mm deep, 6 mm out from the edge; the groove 0.75 mm deep, 3 mm in from the rim): under three tones neither reads, and from below the groove's dent broke the tone's edge into a ragged patch (`out/s3c-sheet.png`), so they were taken out. Then as toned art on the still skin, which a mesh of rings in space hosts at `[along, around]`: the lower lid's crease a band 0.7 mm wide and 24 mm long, 6 mm out from the skin's edge under the lid's middle, faint (a quarter of the way from the skin's color to `#5a3428`); the groove's inner stretch from the inner corner toward the pupil 1.4 mm wide and 18 mm long, 3 mm in from the rim, at `lid_groove` 0.25 a third of the way to that color, and its outer stretch at half the width and half the depth of color. Both lines read from the front, from below and from the outer three-quarter view (`out/s3d-sheet.png`). The lash line on the upper lid is Step 1's.

**The gate** (`gate.sh`, now with the half-shut stage): 0 px of face bone, braincase and inside color from the front, from below and from the outer three-quarter view, open, half shut and shut, nine pictures (`out/g-s3c-*.png`).

**Terms 1 to 7**, on the set in real colors (`out/s3-set.png`, every picture looked at):

- **1, nothing shows that should be covered:** passed, by the gate, 0 px in all nine.
- **2, pupil and iris covered under a lid, never over one:** passed. Half shut, the upper lid cuts the iris and pupil in all three views; shut, none of the white, iris or pupil shows.
- **3, shut in one clean line:** passed in all three views, the lash line running the shut line from corner to corner.
- **4, no back of a surface:** passed, 0 px of the skin's inside color in all nine.
- **5, no tone patch that is not a form:** passed. The darker tone under the lower crease is the sheet turning back to the rim, and the one above the fold is the fold's own shadow. The short dark line at the outer end of the lower lid, open and shut, is the still skin's edge where it passes over the lower lid, which is the edge's own shadow. The lower lid's darker band named at Step 2's close now reads as the bag between the lid and the crease.
- **6, each line where the rule sheet puts it; the strip 2 mm within 0.5:** passed. The strip is **2.0 mm**; the lid's edge, the fold with its shadow, the lower crease about 6 mm under the lower lid and the groove along the rim from the inner corner each stand where the sheet puts them.
- **7, under the vertex cap, the load reported:** passed. The still skin is 64,764 vertices at the drawn step (256 × 248 grid), each lid 6,929, under the cap of 262,144; the whole skull paints 1,053,852 triangles cold. `liven timing --load` on the front view: 645 ms cold, 404 ms warm after an edit, against 290 ms and 158 ms with the still skin and the corner fill off, so **the eye's load is about 0.36 s cold and 0.25 s warm**, under the aim of a second.

**Settings kept** (scratch defaults): `lid_crease` 0.6, `lid_hood` 0.6, `psfix` 0.75, `psq` 6, `pslc` 6, `pslw` 0.35, `psld` 0.25, `psgo` 3, `psgw` 0.7, `lid_groove` 0.25, with Step 2's unchanged.

### Step 4: the blink

**The movie** (`blink.sh`, which writes `out/bl-<view>.liven`): the plain eye at Step 3's settings, 60 fps, 0.6 s, with only `orbicularis_oculi` moving, given by a `with` formula of `t`. Nothing else is moved: the param turns the two lid groups (`frame.turn` of `lidU` and `lidL`), and the still skin is worked from the lids at rest, so no surface is lofted or stood again in a frame ([B03]).

**The timing.** The lids meet from `orbicularis_oculi` about 0.8 upward, since the upper lies over the lower, so a curve that holds the param at 1 for 0.06 s shows the eye shut for about 0.11 s (the first try, `out/bl-front-a.png` before it was redrawn: shut from 0.117 to 0.225 s). The curve is therefore timed by when the lids are seen to meet. From the blink's start at 0.05 s: down by a smoothstep over 0.08 s, then open by exp(−(y / 0.1175)^1.33) from the bottom, y the time past 0.13 s. So the lids are seen shut from 0.058 to 0.118 s after the start, 0.06 s, are 0.9 open (the param 0.1) at 0.30 s after it, and ease the rest of the way after. The exponent above 1 starts the opening at rest, so there is no kink at the bottom.

**The strips**, every frame of the movie in two strips a view, 0 to 0.383 s (24 frames) and 0.4 to 0.6 s (13 frames), from the front, from 35 degrees below and from the outer three-quarter view (`out/bl-front-a.png`, `-b.png`, `out/bl-below-a.png`, `-b.png`, `out/bl-qm40-a.png`, `-b.png`; every frame looked at). The movie rendered: `out/bl-front.mp4`.

- **Term 8, every frame passes terms 1 to 5.** *1:* the gate (`gate-blink.sh`, `out/gb-gate.txt`, the 111 frames in `out/gb-gate/`, the bone colored as `gate.sh` colors it) reads 0 px of face bone, braincase and inside color in all 37 frames from the front and from the outer three-quarter view, and in 33 of 37 from below. The other four from below (frames 6, 11, 18, 19) each hold 1 px of face bone at x 653 to 654, y 246 to 247, which is a pixel of the forehead's bone, anti-aliased and closed in between the brow mark and the still skin's outer edge (`out/gb-crop-6.png`, `out/gb-wide-6.png`): it is outside the eye, not in the opening, at a corner or between a lid and the skin, so not a term 1 fault, and it is no part of the skin built here. *2:* the upper lid cuts the iris and pupil in every frame it crosses them and is never drawn under them. *3:* each frame seen shut (0.117 to 0.167 s from the front) is one clean line from corner to corner. *4:* 0 px of the skin's inside color in all 111 frames. *5:* the lids keep their three tones as they turn, with no patch, and the still skin's edge over them does not change. Passed.
- **Term 9, continuous.** The lash line's top down the pupil's column, a frame at a time (px, front; from below; outer three-quarter): front 501, 501, 501, 501, 522, 573, 635, 683, 696 at frame 8 (shut), then 680, 660, 639, 619, 600, 584, 569, 557, 546, 537, 530, 524, 519, 515, 512, 510, 508, 506, 505, 504, 503, 503, 502, 502, 502, 501, 501, 501. From below 370 to 522 at frame 8 and back to 370 the same way. The outer three-quarter view reads the same numbers as the front, as an orthographic turn about the upright axis keeps every height. Each step is the curve's own, falling steadily open, with no frame out of step with those beside it, and the still skin does not move, so no gap opens between it and a lid: the gate's count is 0 there in every frame. Passed.
- **Term 10, cheap enough to play.** `liven timing out/bl-front.liven --frames 0..36` at the movie's 1,600 by 1,200: the first picture 555 ms, which is the drawing's first paint, making its 69 surfaces once; every frame of the blink after it **5.5 to 10.7 ms** (plan about 1.8 ms, the GPU 2.6 to 7.8 ms), each making 0 surfaces, of 1,053,852 triangles. The movie's frame time is 16.7 ms at 60 fps (33.3 at 30), so every frame is inside it. Both lids of both eyes turn in every frame; the left eye's still skin is not built yet, but it would rest as the right's does and be kept by the painter, made once and never in a frame. Passed, for the right eye skinned and both eyes' lids moving.

### Step 5: the carry check

**How it is drawn.** `carry.sh` places a casting's template with `like` from the file that holds it and lays the trial's measures over it, finds the right eye's pupil in a wide picture and draws the eye close at 1,600 by 1,200, open, half shut and shut. `carryset.sh` draws each subject from the front of its eye and from the outer three-quarter view, 40 degrees past it, in real colors and with the bone colored for the gate, a sheet a subject (`out/<tag>-<subject>.png`, real colors above, the gate's below) and the counts in `out/<tag>-gate.txt`. The scratch skull now takes the eye's seat as its defaults, `eye_proud` 0.055 and `eye_apart` 0.01, as it will when the eye is built in. `props/head.toml` is the tracked head with its skull handed `eye_bare = 1` and the same seat; `propsg/` is the same with the bone's gate colors, since the head takes neither.

- **The views are the eye's own.** A horse's and a mouse's eye face about 70 degrees round from the head's front: of the headings tried, the horse's iris is widest at −70 (`out/scan.png`), the mouse's eye faces the same way (`out/ms-sheet.png`), and the half-way mix's eye reads face-on at −75 and from its side at −35 (`out/c1-mix.png`). So the front of a creature's eye is −70, and its outer three-quarter view is −110. A person's front is 0 and the outer three-quarter view −40, as before.
- **The subjects.** The horse and the mouse by `notes/skin/eye.md` section 6 (the horse `lid_crease` 0, `lid_hood` 0, `lid_groove` 0.1; the mouse the same with `lid_groove` 0; `lid_full` and `lid_bag` enter no part yet). Jobs's skull as cast is `jobs-bone` of `reels/people-castings.liven`, the head's own skull. The plain person at `lid_crease` 0 and at `lid_hood` 1.2. And the half-way mix, `mix.liven`'s `[template.mix]`: the skull's measures mixed at 0.5 as `reels/skull-morph-motion.liven` mixes them, and each measure of the eye that the horse's casting gives mixed with the person's default at 0.5 (`eye_size` 0.71, `iris` 0.715, `lid` 0.43, `lid_low` 0.56, `lid_peak` 6, `eye_corner` 0.12, `third_lid` 0.225, `brow_out` 1.28, `eye_open` 0.94, `eye_tilt` 2.5, `eye_len` 0.975, the pupil's shape at half, `lid_crease` and `lid_hood` 0.3, `lid_groove` 0.175).
- **The control.** The plain person drawn through `like = "human"` draws Step 3's eye (`out/ca-hu-sheet.png`).

**The set before any mend** (`out/c1-*.png`, `out/c1-gate.txt`; every picture looked at):

- *The person's far settings* (`lid_crease` 0, `lid_hood` 1.2): 0 px of the eye's bone and inside color in either view, open, half and shut. The two counted pixels are at the frame's lower left, x 109 to 244, y 931, and the one at x 67, y 766, both far from the eye.
- *The horse*, from the front of its eye: it shuts in one line and blinks open, but the corner fill (`corner-fill-r`, 16 by 3.6 mm in the skull's units) stands out past the still skin's inner edge as a pink lozenge on the bone (`out/d-ho.png`, right, with the fill shrunk: it goes). From the outer three-quarter view the inner half of the opening is the still skin's inside color, 20,919 px, open and shut: with the still skin off it is gone (`out/d-ho.png`, middle), so it is the sheet's back. Terms 1 and 4 fail.
- *The mouse:* the corner fill and a dark band beside it stand out past the skin's inner edge, as on the horse (`out/c1-mouse.png`).
- *The mix*, from the face-on view: clean but for the corner fill standing a little out at the inner corner (`out/c1-mix.png`).
- *Jobs:* not drawn: the head takes neither `eye_bare` nor the bone's colors, so the scratch head above was made.

**The back of the sheet on the horse: the cause.** The still skin is held 8 mm forward along the eye's facing at the middle of its width (`psfwd`), which cleared the person's face bone at the inner corner. On an eye that stands out from the side of the head, that hold makes the sheet's inner half a funnel opening forward, and a funnel's inside is the sheet's back; an eye seen from past its side looks into it. With the hold at 0 the back falls from 20,919 px to 1,639 (`out/d-ho2.png`, left). The seat moved back to 0 makes it worse (10,690 px, the sheet standing off the ball, `out/d-ho2.png`, right).

- **Mend 1, the hold out along the sheet's own direction** from the eye's middle in place of the eye's facing (`psfr` 1, `lets.m1.txt`): the sheet balloons into a wide disc and tears at both corners, the back showing in wedges there, 41,412 px on the horse, and it opens a patch of the face bone above the person's eye from the front (`out/m1-sheet.png`). It failed, and was taken out.
- **Mend 2, the hold capped:** a point is held forward along the eye's facing no farther than its own line's inner edge stands (`pscap` 1, `psbs` and `psfwc` in `lets.txt`), so the sheet never rises in front of its edge. The person's gate stays 0 from the front and the outer three-quarter view, open, half and shut; from below 2 px of bone, at the head's outline beside the brow mark and outside the eye, as in Step 4 (`out/m2-crop-below.png`). On the horse the back falls to 1,561 px, a strip at the inner corner (`out/m2-sheet.png`), but the still skin now leaves the bone showing inside its outline at the eye's outer corner from the front of the eye, and its outline is torn at the outer corner from the outer three-quarter view (`out/c2-horse.png`).

**The set after mend 2** (`out/c2-*.png`, `out/c3-jobs.png`, `out/c2-gate.txt`, `out/c3-gate.txt`):

- *Terms 13, the person's far settings:* unchanged, clean.
- *Term 14, the mix:* clean from the face-on view and from its side but for the corner fill standing a little out at the inner corner.
- *Term 12, Jobs* (drawn at five times the base size, since a head's `size` is its whole figure's): a sliver of the face bone between the still skin's edge and the lids at the inner corner, from the front and from the outer three-quarter view, open, half and shut, and from the front a pale crescent of bone there in real colors. It is Step 2's fault back on a deeper-set eye: the seat that cleared the plain skull's inner corner does not clear Jobs's.
- *Term 11, the horse:* the back of the sheet at the inner corner (1,561 px), the bone at the outer corner and the corner fill standing out. *The mouse:* the corner fill and the dark band standing out at the inner corner.

**The corner fill standing out: the cause.** The fill's length, width and standoff are written in millimetres fixed for every eye (16, 1.8 and 1 mm). A horse's or a mouse's lids' ball is smaller in the skull's units than a person's, since its orbit is, so a fill of the person's millimetres reaches past that eye's skin.

- **Mend 3, the fill measured by its own eye:** its millimetres are taken as shares of the lids' ball, whose radius is 14.87 mm on the plain person (Step 3's iris, 12.0 mm across at `iris` 0.46, gives the eyeball 13.04 mm and the lids' ball 1.14 of that), so the person's fill is as it was (`psfm` in `lets.txt`). The person's gate is unchanged (`out/g-m3-*.png`: 0 from the front and the outer three-quarter view; from below the same 2 px beside the brow mark). On the horse the fill is narrower and stands only a little out past the skin's edge; on the mix it lies under the skin; the mix now reads clean from the front of its eye, open and shut (`out/c4-real.png`). The pale pink disc beside the mouse's eye is its left eye's bare lid caps, seen across the narrow skull, and no part of this eye.
- **What is left after mend 3** (`out/c4-crops.png`): from the outer three-quarter view a thin strip of the sheet's back at the inner corner on the horse and on the mix (the counts of the inside color there, 1,555 and 1,049 px, take in the third lid's dark membrane beside it as well); on the horse from the front of its eye, the fill still a little past the skin's edge, and at the outer corner the eyeball's white showing between the lower lid and the skin.

**Jobs's inner corner: what it is.** From the front the patch of bone is 6,537 px, 67 by 160 px, which at his iris of 179 px across (12 mm) is about 4.5 by 10.7 mm; from the outer three-quarter view 6.4 by 10.9 mm: the size the plain skull's patch was before the eye was seated forward. The seat reaches his skull through the head: with his head's `own_eye_proud` at 0 the patch is 15,175 px, at the seat's 0.055 it is 6,538, and at 0.1 it is 473 (`out/j-p*.png`). His orbit is deeper than the plain skull's, so a seat that clears the plain skull's corner does not clear his. By [B11] his casting is not changed here; the mend wanted is in the construction, a seat that stands the eye out from its own orbit by the same amount on any skull.

**Jobs's inner corner: the cause.** The skull seats the eye from its rim's middle, `eO`, the mean of four points of the rim. Read along the gaze by a probe shape (`liven trace`), the skin's outer ring at the inner corner, 1.04 orbit radii out, stands ahead of the rim's middle by 6.28 mm on the plain person, 13.13 on Jobs, 12.57 on the horse, 11.05 on the mouse and 13.68 on the mix. Jobs's orbit has its nose side 6.85 mm farther forward, so a seat that clears the plain skull's inner corner leaves his behind the wall.

- **Mend 4, the seat by the inner rim:** the eye stands out by however far its own inner rim stands ahead beyond the plain person's 6.28 mm (`psst`, `psseat`, `psrimref`; `build.sh` adds `psst * eG` to the skull's `eC`). The person's gate is unchanged, since 6.28 is the person's own. Jobs's bone falls from 6,538 to 1,704 px from the front and from 10,646 to 1,920 from the outer three-quarter view, the rest still at the inner corner, where the bone stands in front of the corner fill: seated far out (`own_eye_proud` 0.3) the corner reads as it should with the fill showing (`out/c5-jcrops.png`), so the wall that hides it is nearer the eye than the rim point measured. On the mix it does harm: the eye stands 7.4 mm farther out and the corner fill now stands well past the skin's edge from the front of its eye, where it lay under the skin before (`out/c5-mcrops.png`, right).

**The set after mend 4** (`out/c5-*.png`, `out/c5-gate.txt`, `out/c5-crops.png`, `out/c5-mcrops.png`; every picture looked at):

- *Term 13, the person's far settings:* passed, 0 px at the eye in every picture.
- *Term 12, Jobs:* failed; bone at the inner corner, 1,704 px from the front open, 1,920 from the outer three-quarter view.
- *Term 11, the horse:* failed; from the front of its eye the fill a little past the skin's edge and a sliver of the braincase between the lower lid and the skin at the outer corner; from the outer three-quarter view a strip of the sheet's back at the inner corner (1,318 px of the inside color with the third lid's membrane). *The mouse:* failed; from the outer three-quarter view bands of the sheet's back along the inner and lower edges (2,515 px).
- *Term 14, the mix:* failed after mend 4; the fill past the skin from the front of its eye and a strip of the sheet's back at the inner corner from both views.
- Blinks of the subjects were not drawn: a subject that fails open and shut fails its blink by term 8.

**Where this stops.** Each of the four mends was one named cause and one change: the hold out along the sheet (failed, taken out), the hold capped (kept), the fill by its eye (kept), the seat by the inner rim (mends Jobs in part, harms the mix). What is left is at the two corners on every subject but the plain person: the meeting of the lids' ends, the still skin's edge, the fill and the bone there, whose places the construction writes from the plain person's measures. The arc stops here for the user's word, as Step 2 stopped at the inner corner.

### Step 5 resumed: the seat from the bone at the corners

The user's word after the stop: the corners are placed from the bone (written into the arc's brief beside [B06]'s Step 2 paragraph).

**Mend 5, the seat from the bone.** The skull's default seat goes back to 0 and the eye is seated by `psst` (`lets.txt`), worked out from each skull's own bone: the face's surface about the orbit, `fP`, with the orbit's relief sunk in it (its ellipse, depth and lip as the skull writes them) and the rim's relief stood out on it, sampled on a 30 by 30 grid 1.3 orbit radii each way. Each corner is the point on the lids' ball where the still skin's edge meets the lids' ends, `psrI` out from the eye's middle as the skull first seats it. A sample counts for a corner by how far it stands ahead of the corner along the way the lids face, if it is within the corner's own reach of its line of sight, 0.25 of the lids' ball's radius (`psbr`). The eye stands out along its gaze by the greatest of these, over both corners, so both stand in front of the bone. No number of the plain person's is in it. To take the greatest of a list worked out in a formula, Bingo's `most`, `least`, `total` and `count` now read a list made by `list`, or held by a `let`, as they read a data list (`Sources/LivenKit/Bingo.swift`, `workedListCall`; `BingoMathTests.testTheListFunctionsReadAListWorkedOut`, red before the change). The search adds nothing to the skull's load that a reading shows (a probe's trace 1.3 to 1.9 s, as before).

- **The seats it gives:** the plain person 7.86 mm (the gate found 9.9 in Step 2), Jobs 20.55 mm (0.1 of the skull's length, 18 mm, left 473 px), the horse 13.74, the mouse 11.18, the mix 6.80.
- **Widened to the bar's views:** counting also every sample within 40 degrees of each corner's line of sight beyond that reach (`psba`) gives exactly the same seats, so no bone off the line of sight within the views the bar takes is ahead of a corner. Taken alone, without the reach, the cone gives smaller seats (the person 5.96 mm), since a corner is not a point: its fill and the skin's edge reach a few millimetres about it.

**The set under it** (`out/c6-*.png`, `out/c6-gate.txt`, `out/c6-look.png`, `out/c6-crops.png`, `out/m5-oc-sheet.png`; every picture looked at; the person's gate `out/g-m5-*.png` with the old seat taken out of `gate.sh`):

- *Term 12, Jobs:* passed for term 1: 0 to 2 px of bone at his eye from the front and from the outer three-quarter view, open, half and shut, where mend 4 left 1,704 and 1,920. The corner reads with its fill showing. The skin's inside color counted (291 px from the front, 57 from the outer three-quarter view) is the lid caps' and the still skin's dark edge walls at the inner corner, read in `out/c6-look.png`.
- *The plain eye and term 13, the person's far settings:* no bone at the eye in any view, but a hairline of the still skin's back, 2 px wide and about 20 px long, along a fold at the skin's outer edge by the rim, open, half and shut, from the front (12 px) and the outer three-quarter view (16 to 21 px) (`out/m5-oc-sheet.png`). It is not there at the old seat of 9.9 mm: seated 2 mm less forward, the sheet folds over where it meets the rim. Term 4 fails.
- *Term 11, the horse:* from the front of its eye, at the outer corner, the braincase and the bone show in a gap between the lower lid's edge and the still skin's edge, and a small tear in the skin beside it (`out/c6-crops.png`, left). *The mouse:* bands of the sheet's back along the inner and lower edges from its outer three-quarter view, as before (2,670 px).
- *Term 14, the mix:* from its outer three-quarter view, slivers of bone at the inner corner between the still skin's edge and the lids, above and below (497 and 159 px; `out/c6-crops.png`, right).

**What is left is not the seat.** The gaps on the horse and the mix are openings between a lid's end and the still skin's edge, with the socket showing behind, not bone standing in front of the corner. The seat closes the last and cannot close the first.

**Mend 6, each corner's fill spanning its skin's opening** (`lets.m6.txt`, `shapes.m6.txt`): the inner fill laid along the chord of the still skin's inner edge from 0.08 of the way round above the corner to as far below, and a fill of the skin's color at the outer corner laid the same way. On the plain person the inner fill comes out shorter than its 16 mm and opens the bone at the inner corner from the outer three-quarter view (369 px open, `out/g-m6-open-qm40.png`; `out/m6v-sheet.png`), where there was none. It failed, and was taken out; the person's gate is back as mend 5 left it (`out/g-m5c-*.png`).

**Where this stops again** ([B06]: twice failed by two different mends). Under mend 5 the eye is seated from its own bone at both corners with no number of the person's in it, and Jobs's corner is clear. Still failed: term 4 on the plain eye and the far settings (the hairline of the sheet's back at its fold by the rim, which the old seat 2 mm farther forward did not show), term 11 (the horse's outer corner, open to the socket between the lower lid's edge and the skin's edge, with a small tear in the skin; the mouse's sheet showing its back along the inner and lower edges from the outer three-quarter view) and term 14 (the mix's inner corner, open to the bone above and below the fill from the outer three-quarter view). What it would change about the construction: the openings are where a lid's end, the still skin's edge and the fill fail to meet, so the still skin's inner edge at each corner would be carried over the lids' ends to where it meets the bone, as one surface, in place of resting on the lids' ball and leaving the meeting to a fill.

## The reading of the bone about the eye (2026-12-13, after the stock-take)

Taken on the user's word, to find one idea that closes the corners on every skull. `scratch/eye-plain/reading.sh` reads, by probe shapes and `liven trace`, where each skull's orbital rim stands about its eye in the eye's own frame: mm along the level line (outer side positive), up, and ahead the way the lids face, from the eye's middle as the skull seats it before the bone seat (`out/reading-four.txt`). The outer corner of the rim is `psout(0)` and the inner `psout(0.5)`; the line through the two is the corner line.

| | Jobs | person | horse | mouse | mix |
|---|---|---|---|---|---|
| Rim's outer corner: along, ahead | 14.1, -2.0 | 14.5, 0.2 | 12.0, 9.7 | 14.7, 8.0 | 12.9, 10.3 |
| Rim's inner corner: along, ahead | -17.7, 22.8 | -19.6, 15.3 | -17.6, 10.3 | -14.0, 3.5 | -20.6, 10.5 |
| Corner line's turn from the level line | 38° | 24° | 1° | 9° | 0° |
| Corner line's length; lids' ball's diameter | 40.3; 30.9 | 37.2; 28.7 | 29.6; 23.0 | 29.0; 26.2 | 33.5; 25.9 |
| Bone seat (mend 5), along the gaze | 20.55 | 7.86 | 13.74 | 11.18 | 6.80 |
| The seated eye's middle from the corner line, ahead | 9.1 | 1.1 | 0.5 | 4.0 | -5.1 |
| The seated eye's middle from the corner line's middle, along it (inner side negative) | -4.8 | 2.3 | -6.0 | -7.5 | -0.5 |
| The eye's front ahead of the rim's outer corner | 36.0 | 20.3 | 11.0 | 12.1 | 6.3 |
| Carry check under mend 5 | passed | hairline | failed | failed | failed |

**What it shows.**

- *The seat slides the creatures' eyes sideways.* The bone seat moves the eye along its gaze, and on the horse, the mouse and the mix the gaze stands 40° off the way the lids face (their dot is 0.77). So 13.74 mm of seat on the horse is 10.6 mm ahead and 8.8 mm toward the inner corner. Seated, the horse's inner lid end stands 3.4 mm past the rim's inner corner, over the bone, and its outer lid end 8.6 mm short of the rim's outer corner, with the socket open between: the gap seen in `out/c6-crops.png`. The mouse's are 7.0 mm past and 8.1 mm short. The search also judged each corner where it stood before the slide.
- *The mix's eye sits 5.1 mm behind its corner line*, so the rim's inner corner stands ahead of the lids' end: the slivers of bone seen there.
- *Jobs passes by standing far out.* His eye's middle is 9.1 mm ahead of his corner line and its front 36 mm ahead of the rim's outer corner, where a person's measures 12 to 21 mm. The gate is clear and the eye would not hold to his photographs.
- *The plain person, the one skull the trial was tuned on, has its eye's middle 1.1 mm from its corner line.*

**The finding.** What tells the passing from the failing is where the eye's middle stands from the line through the rim's two corners, and the present rules put it there by chance. Nothing in the construction reads that line: the eye's middle comes from the rim's mean and a seat along the gaze, and the lids' axis from the level line through that middle.

## The corner line, tried in scratch (2026-12-13, on the user's word; the arc stopped)

**The idea** (the brief's "The eye hangs on its corner line"): the eye's frame is taken from the bone. `ecO` and `ecI` are the rim's outer and inner corners; the lids' axis `eKl` is the line through them; the lids face `eK`, the skull's own facing squared to that line; the eye's middle stands on the line at its middle, moved only by the casting's `eye_up`, `eye_apart` and `eye_proud`. The seat from the bone and its search are out of the eye's middle. Nothing else of the construction is changed: the lid caps, the still skin and the fill follow the frame (`lets.k1.txt`, `build.k1.sh`).

**Round k1, the frame alone** (`out/k1-*.png`, `out/k1-gate.txt`; every sheet looked at). The horse's eye sits in its orbit and the open socket at its outer corner is gone; the mix is clear of bone from the front (0 px, where mend 5 left slivers); Jobs's eye no longer stands out of his head. One fault is left on the person, Jobs and the horse alike, and it is the same fault: at the outer corner the lid caps' ends stop at the ball's pole, short of the rim's corner, and the bone shows in a sliver between the lower lid's edge and the still skin (the person 352 to 612 px from the front, where mend 5 had none; Jobs 244 to 411 from the outer view; the horse about 2,000).

**Round k2, the lids' ends** (`lets.k2.txt`, `shapes.k2.txt`, `out/k2-*.png`, `out/k2-gate.txt`). Past each end of the lids' ball a still cone about the corner line, from a ring on the ball just outside the still skin's corner (`pkin` 0.95 of the corner's place along the axis) out to the bone under the rim's corner. It is a surface about the lids' own axis, so it looks the same however the lids turn and stands still.

| Bone at the eye, px, open / half / shut | front | outer three-quarter |
|---|---|---|
| person, `lid_crease` 0 | 0 / 0 / 0 | 0 / 0 / 0 |
| person, `lid_hood` 1.2 | 0 / 0 / 0 | 0 / 0 / 0 |
| Jobs | 1 / 0 / 0 | 0 / 0 / 0 |
| mouse | 0 / 2 / 0 | 0 / 0 / 0 |
| mix | 0 / 0 / 0 | 3 / 3 / 4 |
| horse | 22 / 22 / 22 | 940 / 934 / 932 |

The skin's inside color counted: the person 0 in all twelve; Jobs 0 from the front and 75 from the outer view; the mix 5 and about 455; the horse 52 and 268; the mouse 145 and about 1,580.

**Looked at, and not yet an eye that passes:**

- *The cones show.* On the mouse and the horse the outer cone stands in the open eye's outer corner as a flat wedge of skin with a seam; on Jobs, shut, it reads as a small notch at the outer end of the shut line.
- *The sheet's back.* The still skin still shows its inside along folds from the outer view on the mouse, the mix and the horse.
- *The horse from the outer view* counts 932 to 940 px of bone, not yet placed in the picture.
- *The opening is turned with the corner line.* On the person (24°) and more on Jobs (38°) the lids now face outward of the gaze, so from the front the iris sits toward the inner corner with the white to its outer side. That is a matter of likeness the bar does not judge, and it would be judged at B1 for the person.
- Not drawn under this frame: the plain eye's own set (terms 1 to 7), the blink (8 to 10), and the subjects' blinks.

**The skull's facing is kept** (the user's word, 2026-12-13, on seeing round k2's turned opening). The lids face and turn as the skull has them; the corner line places the eye's middle and the lids' ends.

**Round k3, the skull's facing, the middle on the corner line, the ends started inside the skin's corner** (`lets.k3.txt`, `out/k3-*.png`, `out/k3-gate.txt`). Each end is now a skew cone, a mesh of rings in space from a ring on the lids' ball about its pole to the bone under the rim's corner, and its ring was started at 0.6 of the way from the pole to the skin's corner so it would never show in the opening. The person, the far settings and the mix: 0 px of bone. The horse 873 to 883 from the front and the mouse 51 to 157: ends that small do not close their corners. Jobs 6,187 to 9,898: his inner rim stands 12 mm ahead of his eye's middle and covers the inner part of the opening. His lids' ball is 30.9 mm across and his orbit's rim 31.8, so with the eye's middle on the corner line his corners cannot clear his bone. It is his casting, an eye as wide as its orbit, and not the construction.

**Round k4, the ends started just outside the skin's corner again** (`pkin` 0.95 as in k2; `lets.k4.txt`, `out/k4-*.png`). The horse from the front 409 to 417, the mouse 9 to 16, the person 0, Jobs as k3. The ends' size is what closes the creatures' corners.

**Round k5, the clearance step** (`lets.k5.txt`, `build.k5.sh`, `out/k5-*.png`, `out/k5-gate.txt`; every sheet looked at). Mend 5's search is kept as a second step after the corner line, and mended in the two ways the reading found: it starts from the eye's middle on the corner line, and it moves the eye along the way the lids face, not along the gaze, so nothing slides sideways. The eye stands out only as far as its two corners need to clear the bone within the 40° cone.

| | person | Jobs | horse | mouse | mix |
|---|---|---|---|---|---|
| Clearance step, mm ahead of the corner line | 0.24 | 10.12 | 0 | 2.59 | 0 |
| The eye's front ahead of the rim's outer corner, mm | 20.4 | 36.0 | 11.1 | 11.8 | 12.4 |
| Bone at the eye, px, front (open / half / shut) | 0 / 0 / 0 | 2 / 0 / 1 | 417 / 409 / 412 | 16 / 3 / 1 | 0 / 0 / 0 |
| Bone at the eye, px, outer three-quarter | 0 / 0 / 0 | 0 / 0 / 0 | 372 / 322 / 322 | 0 / 0 / 0 | 0 / 0 / 1 |
| The skin's inside color, px, front; outer | 0; 7 | about 300; 19 to 69 | 53; about 780 | 565 to 707; about 2,200 | 0; about 530 |

The far setting `lid_hood` 1.2 reads as the person's row. The step is nothing on the skulls whose eyes fit their orbits and 10 mm on Jobs, whose eye then stands where mend 5 put it; that his eye stands 36 mm ahead of his outer rim is his casting's doing and is for his likeness step.

**Looked at, and still wrong under k5:**

- *The horse's outer corner*, from both views: a sliver of bone inside the skin's opening between the lid's edge and the skin (`out/k5-horse-front-g-open.png`). Round k2's cone about the turned axis closed it to 22 px; the skew cone does not.
- *The sheet's back* shows along folds on the mouse, the horse and the mix from the outer view, and on Jobs as a ridge at the inner edge from the front.
- *The ends' look.* Where an end shows in an open corner it is a flat wedge.
- Not drawn under this frame: the plain eye's own set (terms 1 to 7), the blink (8 to 10) and the subjects' blinks.

## The corner line, rounds k6 to k13: the edge tucked (2026-12-13)

The user's word after k5: keep running rounds until the eye is closed on every subject, every count at zero and nothing poorly drawn.

**The cause found (k6).** What was left on the horse was not a missing part. The still skin's inner edge stands off the lids' ball by its thickness (0.5 mm over the upper lid, about 0.7 over the lower). Where the edge runs out to a pole of the lids' ball, as at a creature's corner, the sheet meets the ball end on, and the stand-off is seen past the ball as a sliver with the socket behind it. From the far side of any opening the same stand-off is looked under. Every corner part tried so far, the fill, the cones, was plugging that gap from behind.

**The mend: the edge goes under the lids' ball where it cannot stand on it.** In `lets.txt`, `pstk`: the edge's distance from the eye's middle falls from the skin's own (`psrI`) to 0.985 of the lids' ball's radius, inside both lids, by a weight that is 1 where the edge points within about 18° of the lids' axis and 0 beyond about 32° (`pstc`). Both lids cover their poles however they turn, so nothing of it moves in a blink. The landing of the first ring on the eyeball is taken out, since the ring is written on the ball already.

| Round | What changed | Result |
|---|---|---|
| k6 | The edge tucked at the corners | Horse front 417 to 1 px of bone; the inside color falls everywhere (mouse about 2,200 to 600, mix 530 to 50, Jobs 300 to 17) |
| k7 | The lid-end cones taken out | Every count the same as k6. The cones are not needed and are gone |
| k8 | The edge's wall 0.6 to 1.2 mm deep, so it reaches into the lids | Mix 0 in all six; horse outer 100 to 40; mouse about 600 to 90 |
| k9 | The edge tucked all along the lower lid, which on a real eye has no free edge of skin over it; the fill cut to 5 mm | Horse 0 to 2 px of bone, 0 to 3 inside |
| k10 | The edge deeper by 0.06 of the ball's radius at the corner points, so the sheet never folds over the point | Jobs's inside color 62 to 0; mouse 71 to 12 |
| k11 | The corner fill taken out, leaving the skull's own corner piece | Every count the same as k10; the plain eye's corner reads as a corner with a small caruncle, where the fill had sat on the skin as a ball |
| k12 | The upper edge taken under over a shorter stretch | No change on the mouse. Failed, taken out |
| k13 | The sheet's outer edge sunk 0.7 mm into the bone | Mouse front 7 to 1, but the mix's bone through the sheet near the brow, 55 to 63 px. Failed, taken out |

**Where it stands, round k11's construction** (`lets.k14.txt`, `params.k14.txt`, `shapes.k14.txt`, `build.k14.sh`; `out/k11-*.png`, `out/k11-gate.txt`, `out/pk11-*.png`; every sheet looked at):

| px, open / half / shut | bone, front | bone, outer | inside color, front | inside color, outer |
|---|---|---|---|---|
| plain eye (front, below, outer) | 0 / 0 / 0 | 0 / 0 / 0 | 0 | 0 |
| person, `lid_crease` 0 | 0 / 0 / 0 | 0 / 0 / 0 | 0 | 0 |
| person, `lid_hood` 1.2 | 0 / 0 / 0 | 0 / 0 / 0 | 0 | 0 |
| Jobs | 0 / 0 / 0 at the eye | 0 / 0 / 0 | 0 | 0 |
| mix | 0 / 0 / 0 | 0 / 0 / 0 at the eye | 0 | 0 |
| horse | 0 at the eye | 0 / 0 / 0 | 0 | 0 |
| mouse | 0 to 2 | 0 / 0 / 0 | 7 | 18 |

The plain eye from below is 0 as well. Counts of 1 or 2 px that the gate reports on Jobs, the horse, the mix and the plain eye from below are single pixels away from the eye (at the brow, the jaw and the skull's edge), read from their places in `out/k11-gate.txt`.

**The eye is now four things, and two parts are gone:** the eyeball; two lids that turn; the still skin, its upper edge standing over the upper lid as the fold and the rest of its edge under the lids' ball; and the skull's own corner piece. The corner fill and the lid-end cones are out. The eye's middle is on the corner line, with the clearance step along the lids' facing (0 to 0.24 mm on the person, the horse and the mix, 2.6 on the mouse, 10.1 on Jobs).

**Still open:**

- *The mouse, 7 and 18 px of the skin's inside color*: a line 1 px wide along the still skin's outer edge at the outer corner, seen from behind where the mouse's orbit has no bone behind it (`out/crop-l.png`), and a few at its inner edge.
- The blink (terms 8 to 10) and the subjects' blinks under this construction.

## Rounds k15 and k16, the blinks, and the way that works (2026-12-13)

**Round k15, the tuck's weight eased**: no change on the mouse. Failed, taken out. Three guesses at the mouse's last line had now failed or traded (k12, k13, k15), so it was diagnosed and not guessed at again: the mouse's outer view drawn six times with one feature of the sheet switched off each time. Without the edge's wall 63 px, without the forward hold 374, without the cap on the hold 14, without the deeper corner 89, without the lower tuck 38, and **without the sheet's bulge 0**.

**Round k16, the bulge as a share of the sheet's width** (`lets.k16.txt`, `params.k16.txt`, `shapes.k16.txt`, `build.k16.sh`). The sheet stood out between its two edges by a fixed 1 mm. At a creature's corner the sheet is about 1 mm wide, so it ballooned and folded over itself. The bulge is now the lesser of 1 mm and 0.08 of the sheet's own width at that place (`psbw`).

| px at the eye, open / half / shut | bone, front | bone, outer | inside color, front | inside color, outer |
|---|---|---|---|---|
| plain eye (and from 35° below) | 0 / 0 / 0 | 0 / 0 / 0 | 0 | 0 |
| person, `lid_crease` 0 | 0 / 0 / 0 | 0 / 0 / 0 | 0 | 0 |
| person, `lid_hood` 1.2 | 0 / 0 / 0 | 0 / 0 / 0 | 0 | 0 |
| Jobs | 0 / 0 / 0 | 0 / 0 / 0 | 0 | 0 |
| horse | 0 / 0 / 0 | 0 / 0 / 0 | 0 | 0 |
| mouse | 0 / 0 / 0 | 0 / 0 / 0 | 0 | 0 |
| mix | 0 / 0 / 0 | 0 / 0 / 0 | 0 | 0 |

(`out/k16-gate.txt`, `out/pk16-*.png`, `out/k16-all.png`, `out/pk16-sheet.png`; every picture looked at; each reads as an eye.) The gate also reports single pixels that are not at the eye's opening, the same in every state: 1 to 2 px of bone at the horse's jaw (921, 850), above Jobs's brow (740, 376), at the upper rim of the mouse's skin (606, 352), beside the mix's skin (753, 644) and at the skull's edge on the plain eye from below; and 1 px of inside color at the lower rim of the horse's skin from the outer view (1036, 781). They are where the still skin's outer edge or the brow's art meets the bone.

**The blinks.** The plain eye's blink, every frame at 60 fps from the front, from below and from the outer view (`out/bk11-gate.txt`, 111 frames): 0 px of bone and 0 of inside color at the eye in every frame, under the construction before k16's change to the bulge; the strips read as a blink, shut in one clean line (`out/bk11-front-strip.png`, `out/bk11-qm40-strip.png`). Each subject blinked once under k16, from both views, eight frames gated (`blinkset.sh`, `out/k16-blink-gate.txt`): the horse, the mouse and the mix 0 at the eye in all sixteen frames each; strips looked at (`out/k16-blinks.png`). Jobs's skull is held by his head, and a value that moves in time cannot be handed down to a held member by `with`, so his blink is eight stills at the blink's own lid values (0.113 to 0.991 and back to 0.358): 0 in all sixteen (`out/k16-jobs-front-blink.png`, `out/k16-jobs-outer-blink.png`).

**The checks owed for the change to Bingo's list functions**: `./check-tests`, 4,707 green; `./check-looks`, 92 looks, 0 differ.

**The way that works, in the order it places things:**

1. *The corner line.* The orbital rim's outer and inner corners are read off the bone; the eye's middle stands at the middle of the line through them, moved only by the casting's own `eye_up`, `eye_apart` and `eye_proud`.
2. *The clearance step.* The eye then stands out along the way its lids face, only as far as its two corners need to clear the bone within 40° of that way. It is nothing where an eye fits its orbit.
3. *The lids* face and turn as the skull has them. A blink is the two lids turning.
4. *The still skin's inner edge* stands over the upper lid as the fold, with a wall 1.2 mm deep that reaches into the lid. Everywhere else, at both corners (deeper at the corner points) and all along the lower lid, it goes under the lids' ball.
5. *The sheet's bulge* is held to 0.08 of its own width.
6. *Gone:* the corner fill, the lid-end cones, the seat along the gaze, and the landing of the first ring. The skull's own corner piece is the caruncle.

**What it has not been held to:** the plain eye's terms 2 to 7 have been looked at but not measured again (the 2.0 mm strip of lid among them); Jobs's eye stands 36 mm ahead of his outer rim because his eye is as wide as his orbit, which is for his likeness step; and the trial is still the right eye in scratch, not built into `reels/props/skull.toml`.

**The plain eye's blink, gated again under k16** (`out/bk16-gate.txt`, 111 frames at 60 fps from three views): 0 px of bone and 0 of inside color at the eye in every frame from the front and the outer view; from below, 1 to 2 px in nine frames at the brow and the skull's edge (y 238 to 305, the eye at about 600), as before.

## Step 5's verdict: the carry check, terms 11 to 14

Under round k16's construction, the scratch trial confirmed at that state (`scratch/eye-plain/lets.txt`, `params.txt`, `shapes.txt` and `build.sh` equal to their `.k16` copies). Each subject is judged on terms 1 to 5, 8 and 9 ([B07]), from the record above: `out/k16-gate.txt`, `out/k16-blink-gate.txt`, `out/k16-all.png`, `out/k16-blinks.png`, `out/k16-jobs-front-blink.png` and `out/k16-jobs-outer-blink.png`, every picture looked at.

| Term | Subject | 1, nothing shows | 2, pupil covered | 3, shut line | 4, no back | 5, no false tone | 8, every blink frame | 9, continuous | Verdict |
|---|---|---|---|---|---|---|---|---|---|
| 11 | horse | 0 / 0 at the eye, both views, open, half, shut | yes | one clean line | 0 inside color | none seen | 0 at the eye, 16 frames | strips continuous | **passed** |
| 11 | mouse | 0 / 0 at the eye | yes | one clean line | 0 | none seen | 0, 16 frames | strips continuous | **passed** |
| 12 | Jobs as cast | 0 / 0 at the eye | yes | one clean line | 0 | none seen | 0, 16 stills at the blink's lid values | the stills step evenly; no movie, see below | **passed**, with the note below |
| 13 | person, `lid_crease` 0 | 0 / 0 | yes | one clean line | 0 | none seen | not blinked alone; the plain eye's blink, the same parts, 0 in 111 frames (`out/bk16-gate.txt`) | the plain eye's strips continuous | **passed** |
| 13 | person, `lid_hood` 1.2 | 0 / 0 | yes | one clean line | 0 | none seen | as above | as above | **passed** |
| 14 | mix at 0.5 | 0 / 0 at the eye | yes | one clean line | 0 | none seen | 0, 16 frames | strips continuous | **passed** |

**Notes on the verdict.**

- *Jobs's blink is stills, not a movie.* His skull is held by his head, and the engine refuses a value that moves in time handed down to a held member by `with`. The eight stills at the blink's own lid values (0.113 to 0.991 and back to 0.358) show every stage, but term 9's continuity between frames is judged on stills, not on the frame-to-frame movie. How the skinned eye is switched on and driven where a skull is held by a head is settled when the eye is built (Step 7).
- *Term 13 was not blinked on its own.* The far settings move the still skin's upper edge, not the lids; the blink is the lids turning, gated on the plain eye at 0 in every frame. Step 6 measures the plain eye's terms again and the far settings with it.
- *Single pixels away from the eye.* The gate still counts 1 or 2 px of bone at the horse's jaw, above Jobs's brow, at the mouse's upper rim and beside the mix's skin, and 1 px of inside color at the horse's lower rim from the outer view; none is in the opening, at a corner or between a lid and the skin, so term 1 as written passes. Each is run down by its picture and cause in Step 6 ([B09], "The word is given").
- *Forms a creature wants, for B1c* ([B07], [B10]): the horse's and the mouse's eyes read as eyes but not yet as theirs. Named, no failure.
- *Jobs's eye stands out.* The clearance step stands it 10.1 mm proud, its front 36 mm ahead of his outer rim, because his lids' ball is as wide as his orbit. It passes the carry check; the casting value that would seat it is proposed in Step 6 for B1j.

## Step 6: the plain eye measured again, the gate run down, and the two proposals

Under rounds k17 to k19, the scratch trial's last state being k19 (`scratch/eye-plain/lets.k19.txt`, `params.k19.txt`, `shapes.k19.txt`, `build.k19.sh`). Every picture named here was looked at.

**What changed from round k16.**

- *k17, the lower tuck eased* (`pslow` 1 to 0.8). The horse's 1 px of inside color from the outer view (1036, 781) was the still skin's back where the lower tuck folds the sheet under the lid: scanned on that view it fell steadily, 3 px at 1.4, 1 at 1, 0 at 0.9, 0.8 and 0.7. At 0.8 no other subject gained a pixel (`out/k17-gate.txt` against `out/k16-gate.txt`).
- *k18, the fold drawn.* The strip of lid was there, 2.0 mm from the front, but nothing marked the fold over it: the lid and the still skin are one color and one tone at the edge, so from the front neither the fold nor its shadow read (shown by drawing the still skin green, `out/c6-dbg.png`; Step 3's picture had it, `out/c6-cmp.png`). It is drawn now as toned art on the still skin over the upper lid, a line at the edge (`fold-line-r`, 0.35 mm half-width, 0.6 of the way to `pslk`) and a softer shade above it (`fold-shade-r`, 1.2 mm, half as dark), each 26 mm long and ending in points (`fdw`, `fds`, `fdl`, `fdd`). Art changes no surface, so the gate is unchanged.
- *k19, the load.* The plain eye loaded in 2.25 s cold against 0.63 s with the still skin off. The cause was in the engine: a `let` that reads a list function of a list worked out, as the eye's middle does through `most(psbn)`, was never kept, so the eye's middle and everything reading it were worked out again at every read, the still skin's samples among them. The keep rule now keeps a list function of a kept list (`KeptLets.swift`, `KeptLetTests.testAListFunctionOfAKeptListIsKept`, red first). Beside it the list functions now read a worked-out list of two or three numbers, which Bingo makes a point (`BingoMathTests`; `most(list(k, 3, 2 * k))` was refused). The still skin's two edges are worked out once a use at its 96 places round (`psRI`, `psRO`) and read between them. The pictures are the same to the pixel (`px diff`, 0 differing, front and outer view).

**The gate's pixels away from the eye, each found and named** (crops `out/c-s6-a.png`, `out/c-s6-b.png`, `out/c-hj.png`, `out/c7-all.png`, `out/c7-b17.png`, `out/c-l1.png`):

| Where | What it is | Case ([B09]) |
|---|---|---|
| plain eye from below, (903, 238), and the mouse (606, 352), Jobs (740, 376) | bone closed in where the brow's mark meets the still skin's outer edge | the outer border, [B12]'s |
| plain eye from below, (1036, 260) and (1063, 305) in the blink | a pixel of braincase or face bone where the brow's tail meets the skull's edge against the ground | the skull's own art |
| person, `lid_crease` 0 and `lid_hood` 1.2, front, (112 to 247, 931) | braincase along the top of the nasal opening, far from the eye | the skull's own art |
| the horse from the front, (917, 852) | face bone between the still skin's lower border and the jaw, which the gate leaves uncolored | the outer border, [B12]'s |
| the mix, outer view, (751, 647) and (1007, 262) | bone where the skin's outer edge meets the skull's edge, and under the brow's tail | the outer border, [B12]'s |
| the horse, outer view, (1036, 781), inside color | the still skin's back at the lower tuck | the eye's own: mended, k17 |

**The gate about the eye.** `px holes eye` finds the enclosed piece at the frame's middle (the still skin, the eye, the brow where it touches) and draws its bounds in by 15% on every side; `eyegate.sh` counts the enclosed bone and inside color in that box. Under k17: 0 in 42 of the 45 pictures of the plain eye and the six carried subjects, open, half and shut; the other three are the horse's (917, 852), whose box takes in its jaw because the gate leaves the jaw uncolored (`out/k17-eyegate-15.txt`). The plain eye's blink: 0 in all 111 frames inside the box (`out/bk17-eyegate.txt`); counted on the whole picture, 102 of 111, the other nine being the pixels from below in the table.

**The plain eye by term**, `lid_crease` 0.6 and `lid_hood` 0.6, from the front, from 35 degrees below and from the outer three-quarter view, open, half shut and shut (`out/s6-set.png`, `out/f1.png`, the fold drawn):

- **1, nothing shows that should be covered: passed.** 0 px at the eye in all nine (`out/k19-plain-gate.txt`, the box gate 0 in all nine); the two pixels from below are in the table.
- **2, pupil and iris covered under a lid, never over one: passed.** Half shut the upper lid cuts the iris and pupil in all three views; shut, none of them shows.
- **3, shut in one clean line: passed** in all three views, from corner to corner.
- **4, no back of a surface: passed.** 0 px of inside color in all nine.
- **5, no tone patch that is not a form: passed.** The fold's line and shade are the fold's; the bands under the lower lid are the crease and the sheet turning to the rim, as at Step 3.
- **6, each line where the rule sheet puts it, the strip 2 mm within 0.5: passed with k18.** Down the pupil's column from the front (`out/f1-front.png`, the iris 200 px across, 16.7 px a mm): the fold's line ends at y 467 and the lash line starts at 502, a strip of 34 px, **2.0 mm**. The fold, its shade, the lid's edge, the lower crease and the groove each stand where the sheet puts them (`out/c6-fold.png`).
- **7, under the vertex cap, the load reported: passed with k19.** The still skin is 63,222 vertices at the drawn step (a 256 × 242 grid), each lid 6,929, under the cap of 262,144; the skull paints 1,086,716 triangles. `liven timing --load` on the front view: **628 ms cold, 444 ms warm** after an edit, against 532 ms and 384 ms with the still skin off, so **the eye's load is about 0.1 s cold and 0.06 s warm**.
- **8, every frame of the blink passes 1 to 5: passed.** 0 at the eye in all 111 frames from the three views (`out/bk17-gate.txt`, `out/bk17-eyegate.txt`); the strips, sixteen frames a view from 0.03 to 0.45 s, read as a blink with the fold still above the lid (`out/bk19-front-strip.png`, `-below-`, `-qm40-`).
- **9, continuous: passed.** The lash line's top down the pupil's column, frame by frame: from the front 502, 502, 502, 502, 522, 574, 636, 684, 696 (shut), 681, 661, 640, 620, 601, 585, 570, 558, 547, 538, 531, 525, 520, 516, 513, 511, 509, 507, 506, 505, 504, 504, 503, 503, 502, 502, 502, 502; from below 390 to 542 and back to 391 the same way. The still skin does not move.
- **10, cheap enough to play: passed.** `liven timing out/bk19-front.liven --frames 0..36` at 1,600 by 1,200: the first picture 570 ms (its surfaces made once), every frame after it **5.7 to 9.0 ms**, inside 16.7 ms at 60 fps.

**The carry check, terms 11 to 14, under k19** (`out/k19-gate.txt`, `out/k19-sheet.png`): the same counts as k17 in every picture, the horse's inside color gone; the blinks of the horse, the mouse and the mix under k17 count only the pixels in the table (`out/k17-blink-gate.txt`), Jobs's eight stills 0 at the eye from both views (`out/k17-jobs-blink.txt`). Each still passes, as at Step 5.

**Proposal for [B11], the `lid` that matches the photographs: `lid` 0.1.** Measured from the front, the opening's height at the iris's column and the share of the iris covered: `lid` 0.36 (as cast) 0.90 iris widths and 6%; 0.25, 0.79 and 17%; 0.2, 0.73 and 23%; 0.15, 0.67 and 30%; **0.1, 0.62 and 37%**, against the photographs' 0.62 and 38% ([F09]). At 0.1 the gate about the eye is 0 in all nine pictures (`out/lid01-gate.txt`; the one whole-picture pixel from below is the brow's tail at the skull's edge, `out/c-l1.png`), and it reads as an eye (`out/lid01.png`). [F09]'s 0.2 was read under the construction before the corner line. No casting is changed.

**Proposal for B1j, what would seat Jobs's eye.** The clearance step is not Jobs's alone: every skull a head holds stands its eye out, Jobs 10.1 mm, Kahlo 8.1, Lincoln 7.8, King 5.0, Monroe 4.8, Mona 3.8, against the plain person's 0.24. His own eye and orbit measures do not move it: `own_eye_size` 0.7 to 0.58 gives 10.1 to 9.6 mm; `eye_deep`, `own_orbit_deep` and `ridge` give 10.1 at every value; `own_orbit` 0.1, which is the plain person's orbit and lids' ball exactly (18 mm and 14.36 mm), still gives 9.4, so it is not his size. What moves it is the orbit's turn, which the head works out from the face's width at the cheek (`sk_orbit_turn` from `kZ`, which `cheek` shapes): `cheek` 0.86 gives 10.1 and 0.7 gives 0, `eye_gap` 0.25 gives 10.1, 0.28 gives 4.0, 0.29 gives 0.85 and 0.30 gives 0.07. Of his casting's eye measures, **`eye_gap` 0.30 seats his eye**, drawn once (`out/jg.png`, as cast beside it): 0 at the eye from the front, open, half and shut, and at the eye from the outer view. But it seats the eye by turning the orbit, and his lids then face about 30° out from his gaze (`dot(eG, eK)` 0.85 against 1), so from the front his eye looks aside under lids turned out, and shut is a slanted line. `own_orbit_turn` alone does not fall steadily (38° 4.2 mm, 44° 6.5, 50° 8.5, 56° 10.4, 62° 4.7), so by [B06]'s fifth rule this is no one number's problem. **The proposal is therefore for B1j to read the orbit's turn and the cheek's width off Jobs's photographs and to seat his eye there, with `eye_gap` 0.30 as the nearest single value and the turned lids as its cost.** No casting is changed.

## Step 7: the eye built into the skull

The eye of round k19 is written into `reels/props/skull.toml` for both eyes, from the scratch trial's files less what the rounds took out: the corner fill and its lets and params, the lid-end cones and theirs, and the fill's term in the sheet's forward hold (`psfc`, 0 in every round). The build is `scratch/eye-plain/build7/build.sh` over `lets.txt`, `params.txt` and `shapes.txt` there; the still skin's switch `pss` is named `eye_skin`. The left eye is the right's mirror: its lid caps take the same patches with the side's sign, its still skin is `fn stillskinl(round, along) = mx(stillskin(1 - round, along), -1)`, its way round turned back so its outside stays out, and each line on it stands at 360 degrees less the right's. A head hands its skull `eye_bare` and `eye_skin` of its own and the trial's `eye_apart` default, 0.01, so a movie turns the eye on for a cast person with no change to the casting.

**The built eye against round k19** (every picture looked at):

- The right eye from the front and from 35 degrees below is the same to the byte as k19 (`out/s7a-k19-*.png` against `out/s7e-*.png`). From the outer three-quarter view the only differing pixels are the left eye at the frame's edge, now in skin (`out/s7a-qm40-cmp.png`).
- The left eye from the front, from below and from its own outer three-quarter view reads as the right's mirror (`out/s7b-l.png`). Its gate, open, half shut and shut: 0 px of bone and of inside color from the front and the outer view; from below 2 px half shut at (695, 238) and 2 shut at (563 to 696, 238 to 260), the mirrored places of the right eye's pixels from below, the brow's mark and tail at the skull's edge, [B12]'s and the skull's own (`out/gl7-*.png`).
- Both eyes together, open, half shut, shut and turned 30 degrees: one line each when shut, and each lid cuts its iris half shut (`out/s7b-both.png`, `out/s7f.png`).
- Jobs as cast, through the tracked head with `eye_bare = 1`: his right eye is the same as the trial's, his left now in skin (`out/s7j-cmp.png`).

**The skull's defaults draw what they drew.** The skull with no `with`, with `muscles = 1` and with `marks = 1`, from the front and at 40 degrees, is the same to the byte before and after (`out/d7-base-*` against `out/d7-new-*`). With the skull's own skin layer (`skin = 1`), which cuts its eye opening from the eye's seat, 1,254 px differ from the front, the opening's edge moved by the default `eye_apart` of 0.01.

**The load, found and mended in the build.** Built as the trial had it, the skull with its eye hidden loaded in 530 ms against 215: the eye's seat samples the bone on a 30 by 30 grid (`psbat`, 388 ms), and every `let` that can be kept is worked out once a use whether anything reads it or not (`Scope.keepingLets`), so every skull paid for the grid. Mended in the file: a skull that draws no eye keeps the seat it had (`eC` reads `nofe`) and takes one sample of the grid and one place round the still skin's edges, not 900 and 97; and each sample's face point, which the grid worked out four times over, is worked once (`psbq`, `psbk`), no number changed. Now (`liven timing --load`; the eye hidden, the plain skull at 2× on a 1,600 by 1,000 frame, `out/d7-new-x-f.liven`; the eye drawn, the right eye close at 5× on 1,600 by 1,200 with `eye_bare = 1`, `out/s7a-b7-front.liven` and `out/s7c-off.liven`):

| The skull | cold | warm |
|---|---|---|
| eye hidden, before | 215 ms | |
| eye hidden, built | 223 ms | 69 ms |
| eye drawn, the bare lid caps before | 211 ms | 83 ms |
| eye drawn, built, `eye_skin = 0` | 324 ms | 183 ms |
| eye drawn, built | 463 ms | 322 ms |

So the still skin is about 0.14 s and the seat's grid about 0.11 s, paid only where the eye is drawn; the skull's other work does not feel it, and the still skin is on by default. A blink frame paints in 6 to 9 ms, as at Step 6.


## Reopened 2026-12-14, by the B2 quest

**Why.** Beside Leonardo's profile and a measured skull the eye stood about 8 mm too far forward in the bone, so no brow could overhang it. The cause was here and not in the brow: the socket's depth. The rounds are in `notes/skin/brow-readings.md`, q97 to q102 and q116.

**What changed in the eye.** The socket is set back in the bone (`orbit_set`, `orbit_turn`), and the eye stands 1.4 mm in front of its bare seat (`eye_proud = 0.008`). The still skin stops 4.5 mm short under the brow where the brow's skin draws (`brow_tuck`). The still skin's inner edge stands 0.2 mm off the lids' ball where it stood 0.5 (`pst`): with the eye set back, 0.5 left a slot at the inner corner through which the face's bone showed in the outer three-quarter view.

**How it passed again.** By this file's own gate, drawn as Step 6 draws it (front, from 35 degrees below and the outer three-quarter view, each open, half shut and shut), with the holes counted over the whole picture: 0 px of bone or inside color at the eye in all nine. From below 2 px of the face's bone are counted at x 1059 to 1060, y 313 to 314, in each lid state; they are between the still skin's outer edge and the braincase by the stand-in brow, away from the eye, and are covered when the brow's skin is drawn. The set, looked at: `scratch/brow/out/eye-q116/set.png`. The eye's skin measured over five settings of the ridge and the temple: no crossing, the sharpest crease under 120 degrees.

**A false pass on the way.** The first pass recorded, at q102, was false: the gate then counted inside a box, and a 75 px sliver of bone at the inner corner lay 3 px outside it. A gate for this part counts the whole picture.

**What was not drawn again.** The carry check's horse, mouse and mix, Jobs, and `lid_hood` past a half, at the new values. They are B1c's and B1j's, and they start from this eye.

## Reopened 2026-12-15, by the pupils quest

The socket turned in to 43.5 at an orbit of 0.085 and the eye made 0.8 (`notes/skin/pupils-readings.md`) moved the
still skin; at the new orbit it closed 1 px of bone behind a facet at the nasal bones' open end from the outer
three-quarter. The bones were sampled 48 along in place of 12, and the gate reads 0 px at the eye in all nine pictures
again. At an eye of 0.82 the still skin folded 124.5 degrees at brow05's inner corner; 0.74 to 0.8 are clean.

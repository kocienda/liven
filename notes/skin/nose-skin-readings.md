# The nose's skin: readings (B3, quest `nose-skin`)

Step B3 of `notes/skin-run.md`: one skin cast over the nose's modeled frame in `reels/props/skull.toml`, B3a's bone and cartilages with the lower cartilage drawn from B3b's nostril ring (`nose_ring = 1`). Rule sheet: `notes/skin/nose.md`; its bar is section 10. Rounds, trials and pictures are in the ignored `scratch/nose-skin/`.

All places below are in the skull member's space (`psmm` = `U / 180`, 1.111 px a mm), on the plain person with `muscles = 2, eye_bare = 1, brow_skin = 1, nose_frame = 1, nose_ring = 1`.

## The tools

- `scratch/nose-skin/mk.sh <round>` copies `reels/props/*.toml` to `rounds/<round>/props/` and puts the round's trial into the copied `skull.toml`: `trial/<round>/lets.txt` at the end of the `bingo` block, `params.txt` after `[params]` and `shapes.txt` at the end. Every trial name starts `qk`, which the skull does not use.
- `scratch/nose-skin/judge.zsh <round> [", extra with"] [views]` draws each view as its own still, at skull size 3200 in 1000 px cells (orthographic, light from `[-0.3, 0.85, 0.55]`, sky `#d9cdb4`, `neomod`). The upper row has the trial skin (`qk_skin = 1`) and the lower row does not. The cells are tiled 700 px a cell into `out/<round>/judge.png`. Views: `f` front, `q` three-quarter (turn y −40), `q2` the other three-quarter (+40), `s` profile (−90), `b35` from 35° below, `b` from 60° below.
- `scratch/nose-skin/nose-skin.measure.toml`, run by `scratch/nose-skin/m.sh <round>`, measures the surface `nose-skin` over the face's bone, every piece of the frame and the nose's six muscles. It reads from the judge's four views (front, three-quarter, side, 60° below) under the judge's light.

## The first hour

### The engine change: a cast onto a mesh of rings in space

Every piece of B3a's frame but the grains and the spine is a mesh of rings in space (`nasal-vault`, `nose-septum`, `nose-upper-*`, `nose-lower-*`, `nose-outer-leg-*`, `nose-tip-pad`). The engine refused any of them as a source of a cast, with "a mesh of rings in space is made after the meshes it is landed on or cast onto and is wrapped by none". The rule was wider than its reason. Only a mesh of rings in space that is landed or cast waits for the second pass of `Scene.rootedMeshes`; one that does neither (`FreeSurface.waits` false) is lofted when it is read, so it exists before any cast is made.

**Changed:** `Sources/LivenKit/Wraps.swift`, `sourceMesh`. Now only a mesh of rings in space that `waits` is refused as a source, with the reason in its words. The change was isolated first on a small member, `scratch/nose-skin/small/props/plate-cast.toml`: a curved plate written as rings in space, `th` px thick, under a tube cast onto it at 3 px. Before the change the member was refused; after it, it draws (`scratch/nose-skin/small/out/dbg.png`). `./check-looks` after the change: 92 looks, 0 differ. Still owed at the quest's end: the paragraphs of `docs/liven.md` that say a sheet is never cast onto a mesh of rings in space, and a test.

### Q4. Is a plate under 1 mm sound to cast onto? Yes.

- **On the small member**, at plate thickness 0.7, 0.3 and 0.1 px: no fold past 120° (sharpest about 81°), 0 crossings, 0 shows-through. The least clearance is 2.17 px at depth 3, short only at the plate's open edges.
- **On the skull** (round `s2`, the bare sheet), measured over the lower cartilage and its outer legs alone (the legs 0.7 mm thick): 0 vertices of them show through from the four views. One vertex reads under 0, at −33 mm on the far side. That is the signed clearance's known artifact at open edges (`notes/skin/brow-readings.md`, before q66); shows-through reads no normal.

### Q1. Does a cast take a different depth and bridge at different places? Depth yes, bridge no.

- **Depth.** Each entry of `cast` has its own `depth`, so depth varies by source: 2.5 mm on the face's bone, 3 on the vault, 2.2 on the upper cartilages and the septum, 2.8 on the lower cartilage, 1 on the muscles. Within one source, depth varies by place through `cast_offset`, a `fn (round, along)` of px added out along the sheet, walked so that no point comes nearer a source than that source's depth. Round `s0` and after use it for form 1's extra: 3 mm at the root over the bones, 2.6 above the tip, 7.5 beside the wing and 11 under the nose.
- **Bridge.** One radius for the whole sheet: `SheetCast.closed` rolls one ball over it. The side wall wants a reach of about 14 mm and the crease behind the wing about 5, so the two cannot both be had from one cast. A bridge by place (a `fn`, as `soften` has its grid) would be an engine change; none is made yet.
- **The bridge on the skull** (rounds `s2b5`, `s2b10`, `s2b14`, `s2b14h20`, `s2h20`; pictures `out/s2b5/judge.png`, `out/s2b14/judge.png`): 5 mm changes the table a little (12,957 crossings against 11,999 at 0); 10 and 14 mm change nothing measured, with `behind` at 12 or 20. On the engine's own fixture (`Tests/LivenKitTests/Fixtures/sheet-cast`, `scratch/nose-skin/small/bridge/m.measure.toml`), bridges of 0, 6, 12, 24 and 48 px all work: least clearance 2.42 to 3.52 px, 0 crossings, 0 folds past 120°, the tone edges calmer as the ball grows (roughest 2.13 px at 0 to 0.69 at 48). **So the bridge is sound, and the bare sheet as written defeats it** (below).

### Q2. Does a cast hold a sharp tuck behind the wing? A crease yes, a tuck no.

Small member `scratch/nose-skin/small/props/tuck-cast.toml`: the 0.7 px plate with a ball of radius 12 standing `wz` px proud of it, as the wing on the cheek, and the tube cast onto both at 3 px.
- With the ball 4 px proud: the sharpest fold is 103.7°, 0 crossings, 0 shows-through.
- With the ball 8 px proud, read along the profile through the ball's middle (`--grid 24..24 0..16 --every`), the sheet runs over the ball to x 14.4, z 72.2, then drops 11.5 px in z over 0.9 px in x to the plate at x 15.3. That is a wall straight down at the ball's widest line plus the depth, and the sheet never comes back in under the overhang.
- **Why:** each point is set at the *farthest* exit along its own ray, so the hollow under an overhang is always filled. A crease as sharp as the covers' meeting is held; a true undercut is not.
- On the nose, the wing's lobe has no cartilage (skin, fat and muscle, `notes/skin/nose.md` section 3), so the frame offers no overhang for the crease to tuck under. The crease behind the wing is the meeting of the lobe's cover with the cheek's. Its lobe must come from the sheet as written or from `cast_offset`, and its sharpness from the two covers' angle. A tuck under the lobe, seen from below, would need the written sheet to carry it already (not confirmed on the skull: the bare sheet is a bag there).

### Q3. Can the skin turn in at a nostril's rim? Yes, as a wall.

On the same small member, an open relief on the cast sheet (`kind = "relief"`, `open = true`, `rise = -1`, `lip = 1.5`), with its `rim` 2 and 6 px. The hole opens through the cast sheet (`scratch/nose-skin/small/out/nostril.png`). Folds and crossings are unchanged (103.7°, 0). 18 vertices read under the wing, down to −4 px, which is the wall turning in through the skin's 3 px.
- The rim is a wall hung square to the rim's run, `rim` px deep, as on any loft (`Loft.opened`). It does not curl back as a lining. The lining inside the nostril is the vestibule, a mesh of its own if it is wanted.
- The cast alone cannot turn in: a ray from inside a nostril runs out through the far wall and is set beyond it.
- Not yet drawn on the skull: the hole's place on the sheet is the nostril ring's, which the rounds will read.

### The bare sheet alone: a bag (rounds `s0` to `s3`)

**How it is written** (`scratch/nose-skin/trial/s2/`):
- Its rings run across the face: over the outer nose 1 mm out of it (`nfW`) for the middle 60% of each half, then out to the flanks (17 mm at the root, 23 at the base) and closed through the head behind.
- Its stations run down the nose from the root (g 0.005; g 0 gives NaN in `nzwb`) to the end, then a cap onto the lip.
- It is cast onto the face's bone, every piece of the frame and the nose's muscles at the looked-up depths, with form 1's extra as `cast_offset`, over the rounds 24 to 97 of 120 round.
- The nose's muscles are named in the cast because row 49 of `notes/skin/nose.md` says they must not print through the side wall. Copies made by `each` are named with their index: `dilator-r-1`, `levator-alae-l-2`.

**The picture** (`scratch/nose-skin/out/s2/judge.png`, front, three-quarter, profile, 60° below; the frame alone under it): **failed, a bag.**
- From the front: one lumpy sheet much wider than the frame, built of flat plates with steps between them.
- Dark slashes beside the bridge and under each wing, where folds turn the sheet's inside out.
- Gray pieces at the root that the sheet does not cover.
- The profile is a run of steps.
- From below, the cap closes over both nostrils, with a ragged spike down the columella.

**Its table** (`rounds/s2/measure.txt`):
- 1,083 folds past 120°, the sharpest 179.9°.
- 11,999 crossings.
- 307 of 21,696 seen vertices under their sources, down to −18.9 mm.
- 6,364 vertices of `face` show through (those under the uncast part of each ring, through the head).
- 319 tone islands; tone edges stray 4.9 mm at worst.

**Where it breaks:**
- The sheet as written, uncast (round `sw`), has 4 crossings and 484 folds past 120°.
- Easing the cast in over 10 rounds at each edge (`s3`, `cast_round_reach`) still leaves 10,002 crossings.
- So the crossings are made by the cast. By Q2's rule, a point whose written ray leans toward the wing, or toward a muscle standing off the frame, is set beyond it. The sheet jumps over whatever its rays cross, and that is the bag.
- The nose's muscles add to it. They were placed for the old outer nose (`nzS`, `nzNO`, `nzDO`, `#muscle-nose-ears`), not on B3a's frame, and stand several mm off it (lower row of the sheet).

**Cost:** a front still with the sheet loads in 17.3 s (23.2 s of processor time), against 12.0 s (20.5) without it: 1.44 times, inside the bar's twice. One run of the measure file takes about 52 s.

**What the first hour teaches:**
1. A cast is an envelope along the written sheet's rays. A sheet cast onto a frame this busy must be written close to its final form already, its rays leaving every crease outward and crossing no other cover. The cast then only settles it to depth.
2. The nose's muscles are not seated on the frame, and the sheet cannot be told to pass under part of them.
3. The bridge is fine, and one radius a sheet.

## The tack changed (2026-12-15, the user's word): write the skin piece by piece; the frame checks it

The first hour's bare sheet **failed**, and it was wrong to stop on it as a starting picture for more casting. A cast is an envelope of what lies under it. The nose's frame is thin plates with free edges, gaps between them and muscles standing off them, and the wing's lobe has no cartilage at all, so an envelope copies every edge and step into the skin and finds no wing. This is the second time a cast has failed on the nose (`notes/skin/nose-readings.md` was the first). **No cast is used on the nose itself again.**

The evidence is `scratch/nose-skin/out/sw/judge.png`, upper row: the same sheet with the cast switched off, the written surface alone, 1 mm out of the carried outer nose (`nfW`). It is smooth and reads as a nose in profile and at three-quarters. It is not a pass: the muscles come through it, it has no wings, and its flanks and underside are unfinished.

The tack from here:

1. **The skin is written, piece by piece.** Each piece the rule sheet parts out (`notes/skin/nose.md`, section 3) gets its own term of one formula of place, at its looked-up depth over its own piece of the frame. The pieces are worked one at a time, a round each, and blended by smooth weights of the address so the whole is one surface with no seam.
2. **The frame is the check, never the source.** `liven measure` reads the skin's clearance over each piece against form 1's depth table. Where a depth is off, whichever is wrong is mended, the skin's formula or the frame.
3. **The wings, the crease behind them and the nostrils' rims are written.** The nostrils are cut as open reliefs with a `rim` (Q3 above).
4. **A cast is used only at the skirt**, where the skin runs out onto the cheek, the lip and the root over the face's smooth bone alone.
5. **The nose's muscles are reseated under the skin**, which reopens their layout (`#muscle-nose-ears`).

## The judge sheet from here (2026-12-15)

Two changes to `judge.zsh` and the measure file, so rounds from `w0` on are not compared with `s0` to `s3`:

- **The old outer nose is hidden in both rows.** With `muscles = 2` the existing form (`nose`, its lobes and its ovoid nostrils) drew under the trial skin and in the lower row, so the lower row was never the bare frame. `mk.sh` now rewrites the copied skull's `nzx` so a trial switch `qk_old = 0` hides everything `nzx` hides, the form, the lobes, the nostrils, the pad and the cleft, and nothing else; the nose's muscles still draw. The judge and the measure file pass `qk_old = 0`.
- **Six views:** front, three-quarter both ways (`q`, `q2`), profile, 35° and 60° below.

### w0. The starting picture: `trial/sw` as it stands

`scratch/nose-skin/out/w0/judge.png`; table `scratch/nose-skin/rounds/w0/measure.txt`. **Not a pass.** What is wrong:

- **The muscles come through.** `nasalis`'s band across the side wall and the dilators and wing lifters stand through the skin as red slabs in every view but the profile's back (shows-through: `nasalis` 3,106, the four others 2,928).
- **The outer legs come through.** Their rear two fifths and the grains stand outside the skin (14,563 and 14,843 vertices), as B3a's settled width said they would: the skin is written 1 mm out of the existing outer nose, which is too narrow there.
- **No wings, no crease, no nostrils.** From both views below, the underside is one flat cap closed to a point, the frame's lower cartilages inside it.
- **The cap pinches:** the 180° fold and the 4 crossings are all at the cap's close (along 0.99, under the end); 484 edges past 120° in all.
- **The flanks stop short of the cheek.** Bone shows beside the nose at three-quarter (`face` 18,762 through), and 5,685 vertices sit under their sources, to −11.6 mm, at the flanks.
- **No depth is the looked-up one.** The whole sheet is 1 mm out of `nfW`; nothing yet stands at form 1's depths over the frame.
- What does read: from the front and in profile the back from the root to the tip is smooth and reads as a nose's back; the root's top meets the brow's skin under its edge with no gap seen.

## The proof (2026-12-15): the wing, its nostril and the strip, rounds `p1` to `p18`

The card's hardest piece, drawn from 35° and 60° below and at three-quarters with the nose's muscles hidden (`qk_nm = 1`, the proof's switch, read by `mk.sh`'s rewrite of `nzm`). The surface is `nose-skin`, a mesh of rings in space whose `fn qksurf(round, along)` is written in the outer nose's own address (`nfc`, `nfr`, `nzd1`, `nzF0`): full rings round the axis from the root to the tip's end, the back buried in the face, then a cap that closes the end's ring. Each round's files are `scratch/nose-skin/trial/<r>/`.

| Round | The one idea | Verdict |
|---|---|---|
| p1 | Rings round the axis, the wing as an ellipsoid | Failed: drawn inside out; the rings now run `180 - 360 * round` |
| p2, p3 | The wing as an ellipsoid blended by a smooth maximum; finer stations | Failed: banded cliffs, since a ring's hits on the ellipsoid jump |
| p4 | The wing as a radial half-ellipse under a smooth maximum | Failed: flat discs about 50 mm across |
| p5 | The wing as an added bump with a groove before it | Failed: a level flange, since the rings run square to the back and the wing's underside lies along them |
| p6 | The wing held to the end, and a cap that draws the end's ring in sideways | **Kept**: the first that reads as a nose from below |
| p7 | The wing started 10 mm earlier to cover the lateral cartilage | Failed: a cone, and the groove too faint |
| p8 | Wing from −3 mm, a cover band, a deeper groove, open nostrils with `rim` 10 | Kept the band and groove; the rim a shelf, the leg still through |
| p9 | The rim rounded under on a quarter circle, the base flat, the strip dipped | Kept; the open reliefs' walls hang out as spikes |
| p10 | Closed sunk pockets for nostrils, `rise` −6 | Failed: 997 folds, 5,293 crossings at the pockets |
| p11 | Gentler pockets and dark toned art in them | Failed: the cap squeezes many rows into a few px, so any pocket there folds |
| p12 | **Nostrils as dark toned art alone, no relief** | **Kept**: clean, no fold at the nostrils |
| p13, p14 | The teardrop made 2:1 and turned so its point leans in toward the strip, set forward to around 60 and 300 | Kept p14: the inner edges run beside the strip as on the board |
| p15 | The front midline smoothed: the radius read through a smoothed angle, the quarter round shrunk with the base's width | Failed: the smoothing shrank every angle, so the back read at 165°, and the base's back dropped as a fang |
| p16 | The quarter round the same all round | Failed: the fang stayed, so it was not the quarter round |
| p17 | The angle smoothed near the front alone (`qksab`, the back still 180°), p15's quarter round kept | **Kept**: the midline light/dark split gone; folds 400 → 264, crossings 1,958 → 1,106 |
| p18 | The cover band moved back to −6 mm and raised to 6 (swept first) | **Kept**: the outer leg no longer shows through (17,003 vertices → 0) |

**The proof failed** (the user, 2026-12-15, on n5's front and three-quarter views: "This looks *bizarre*"). It was first written up here as a pass, judged from 35° below on shrunk crops alone. Seen whole from the front, the lower nose is a muzzle, which item 1 forbids: a broad bulb wider than the eyes' inner corners, a flat plate for an underside with the nostrils as slits on its front edge, no wing lobe or crease set off from the tip, and a tone seam down the tip. The rounds n1 to n5 below improved the measure's numbers on that muzzle and did not move item 1.

What the proof teaches:

- **A relief cannot sit on the cap.** The cap packs its last rows into a few px, so a relief there crosses rows that fold. The nostrils are dark toned art over the cap. A sunk nostril, if one is wanted, needs the cap's rows laid evenly first.
- **An `abs` of an angle in a radius is a crease** wherever the radius has a slope there. A smoothed angle must leave the far end where it was.
- **Sweep before drawing.** The cover band's place came from two sweeps, `--with qkst=… --with qksH=… --sweep qksw=…` (each `--with` a flag of its own).

Left for the rounds, against the board:
- the nostrils too large and too triangular;
- the strip too wide;
- a lump at the strip's foot;
- folds at the cap's end, the sharpest 180°;
- the grains at the wing's back edge, which the skirt will meet;
- the skirt itself, onto the face's bone alone;
- the muscles reseated;
- the depth items.

## Rounds (from 2026-12-15)

| Round | The one idea | Measure | Verdict |
|---|---|---|---|
| n1 | Each nostril 15% smaller and moved toward the tip (around 66 and 294), so its wide end clears the line that cut it flat | 264 folds, 1,106 crossings | **Kept**: ovals with a round wide end, as on the board's view from below |
| n2 | The angle smoothed at the back as well as the front: `qksab(ph) = (acos(cos(12) cos ph) − 12) · 180 / 156`, smooth and even at 0 and 180 | 247 folds, 1,220 crossings; grains no longer through | **Kept**: the lump at the strip's foot gone; the step on the strip from 35° below is a true tone step of a round strip |
| n3 | The body ends 2 mm short of the apex (`qkcut`, swept 0 to 3) and the cap's quarter round makes the tip | 136 folds, **0 crossings** | **Kept**: the end ring had pinched to 0.28 mm at the front, a cone's point |
| n4 | The strip's dip weighted by ((1 − cos ph)/2)², so it acts at the back and not at the tip's front | **54 folds**, 0 crossings | **Kept**: n3's small beak under the tip in profile gone |

## Where this stands (2026-12-15): back at the study

The proof failed, and `docs/quests.md` was changed the same day (the cold look every round, whole before detail, every view beside a photograph, a round names its line of the card). The card `notes/skin/nose-card.md` is superseded. Owed, in order:

1. **The stock** (`docs/quests.md`, "The study"), begun under "On record" below and to be finished by reading each note whole. This line first said the pair photographs and the proportions were "missing"; that was written from memory and was wrong, and it sent a session to search for photographs that are on hand. What the study still owes is a choice and a short table, both made from what is on record: one pair photograph a view picked from the photographs on hand into `scratch/nose-skin/pairs/`, and the handful of whole-shape proportions written out from the measures already ruled. Nothing is fetched unless the stock names a view the photographs on hand do not show.
2. **A new card**, for the user's go.
3. **The proof**: the whole nose blocked in, passing the cold look from the front and three-quarters.

**Nothing of rounds `p1` to `p18` and `n1` to `n5` is carried into the block-in.** Their surface is the muzzle. What is kept from them is the three lessons under "What the proof teaches", the diagnosis of the skirt (a cast cannot lay a ring's back onto the face), and the scratch tools (`mk.sh`, `m.sh`, `probe/mk-probe.sh`). `judge.zsh` is to be rewritten: it took a list of views, which is how the front went unlooked at.

**Two things for the new card's ground check** (`docs/quests.md`), each to be shown on a small member before the card is offered, since the failed rounds stepped round both: a relief folds where a mesh of rings in space packs its rows, so an open nostril needs either evenly laid rows under it or an engine change; and a cast cannot lay the back of a closed ring onto the face, so the skirt needs rows that face outward or an engine change. The line under "Parked" below was such a workaround and does not stand.

## The study finished, and the second card (2026-12-15, evening)

The stock below was finished by reading `nose.md` whole, the measure sections of `nose-study-human.md` (8, 9) and `nose-study-range.md` (6, 7, 8, 10 and its last table), and the "what it assumes" lines of `nose-frame-readings.md` and `nose-ring-readings.md`. Nothing was fetched: every row closed from what was on hand.

**The pair photographs**, cropped square from the photographs of `scratch/nose-rules/photos/` (their sources in that folder's `SOURCES.md` and `manifest.md`) and scaled to 700 px into `scratch/nose-skin/pairs/`: `f.png` front 07; `q.png` the profile folder's c19, a three-quarter at about 40 degrees, and `q2.png` the same mirrored; `s.png` profile c15; `b35.png` base 12; `b.png` base 09, which is nearer 70 degrees from below than 60, the steepest on hand. `scratch/nose-skin/photos/below/`, fetched before the stock was taken, is not needed.

**The proportions**, carried from the measures already ruled and written as the card's items 10 to 17:

| Card item | Proportion | Range | Where it was ruled |
|---|---|---|---|
| 10 | width across the wings over height, root to the strip's foot | 0.64 to 0.88 | `nose-study-range.md`, the index's group means 64 to 88; plain 73 (`nose.md` section 5) |
| 11 | width between the wings' feet over across the wings | 0.58 to 0.72 | `nose-study-human.md` section 8: 23.2 / 36.6 = 0.63 men, 20.2 / 31.2 = 0.65 women; the span a best guess from their spreads |
| 12 | root's width over across the wings | 0.55 to 0.75 | two thirds, `nose-study-human.md` section 8 (unconfirmed); the span a best guess |
| 13 | P1, tip forward of base over eyes' line to base | 0.25 to 0.56 | `nose.md` section 5, six people ruled |
| 14 | the tip's rise over the same | 0.19 to 0.29 | the same rows |
| 15 | from below: strip to tip's lobe; nostril to tip's lobe; outline length over width | 1.5 to 2.2; 1.6 to 2.4; 0.7 to 1.0 | `nose-study-human.md` section 8: 2 : 1 and 1.5 : 1 by people, about 2 : 1, an equilateral triangle (0.87); spans best guesses |
| 16 | strip showing below the rim; angle at the root; break above the tip | 1 to 4 mm; 120 to 150; 9 to 17 | `nose-study-human.md` section 8 (2 to 4 ideal, under 2 hidden); `nose-study-range.md` section 7, means ± 2 spreads |
| 17 | from the front, the nostrils' seen height over across the wings | 0.02 to 0.12 | the one not ruled before: read by eye on fronts 07, 10 and 04 as about 0.07, 0.03 and 0.08; a best guess |

**The ground check, on a small member** (`scratch/nose-skin/small/props/wing-tube.toml`, drawn by `small/g.zsh`): a body and a wing written as a tube round a nostril's air, open at its foot, each a mesh of rings in space. From below, the tube's open end with `rim` 4 reads as an opening with a wall round it, its inside dark (`small/out/ground-tube-below.png`; at three-quarters, `ground-tube-q.png`). The tube is shaded `into` the body with `meld`, which the engine takes for two meshes of rings in space and draws. So the nostril needs no relief on packed rows, and the skin needs no cast at its skirt: both of the first card's leans are gone from the construction rather than worked round. Its round sign was first written the wrong way (drawn inside out) and was turned; the body's open poles show a dot of inside color, which a closed piece will not have.

**The second card**, `notes/skin/nose-card.md`, for the user's go: the block-in as five pieces (the back and side walls as one wedge, the tip, two wings each a tube open at the nostril, the strip), lapping and shaded `into` one another; the cold look as item 1; the proportions as items 10 to 17; each view beside its pair photograph.

## On record (the stock, begun 2026-12-15, finished the same evening)

Finished: every row below is met or closed, as "The study finished" above says.

| The study owes | Already on record | Gap |
|---|---|---|
| The rule sheet | `notes/skin/nose.md`, twelve sections, with its three studies beside it: `nose-study-human.md`, `nose-study-range.md`, `nose-study-creatures.md` | none known; its section 12 lists open questions, to be read |
| How each measure is read off a photograph | `nose.md` section 7: a row a measure, with its view, what it is ruled between and what spoils it | none |
| Proportions, on real people | `nose.md` section 5: six people's rows ruled off photographs (F8 width over the mouth's width, 0.53 to 0.80; F9 the base's height, 0.62 to 0.74; P1 the tip's stand-off, 0.25 to 0.56; the tip's rise, 0.19 to 0.29; P3 the underside, about 6 degrees). `nose-study-human.md` section 8: width across the wings 36.6 and 31.2 mm, between the wings' feet 23.2 and 20.2, height 57, root to tip 48, root's width two thirds of the wings', bony base 80% of them, from below an equilateral triangle with strip to tip lobe 2 : 1 and nostril to tip 2 : 1, strip showing 2 to 4 mm in profile. `nose-study-range.md`, last table: the range of each against section 5's | closed: the card's items 10 to 17, tabled above; the nostril's show from the front read by eye, a best guess |
| Numbers for the acceptance list | `nose.md` section 10, "Numbers": depths, the outline within 0.5 mm, the root 9 to 14 mm ahead of the cornea, the laps, the cost. Carried by the superseded card's items 2 to 18 | none |
| The frame under the skin | `nose-frame-readings.md`, `nose-ring-readings.md`, `nose-architecture.md`, the folios in `notebooks/nose/`, `Scripts/nose-ring/` | none; read their "what it assumes" lines |
| Photographs, front | `scratch/nose-rules/photos/human-front/` (11) and ten cells in `scratch/nose-skin/board/cells/` | closed: `pairs/f.png`, front 07 |
| Photographs, three-quarter | `human-three-quarter/` (12), eleven cells | closed: `pairs/q.png` and `q2.png` (mirrored), from the profile folder's c19, the nearest to 40 degrees on hand |
| Photographs, profile | `human-profile/` (26), twenty-six cells | closed: `pairs/s.png`, profile c15 |
| Photographs, from below | `human-base/` (6), five cells; `scratch/nose-skin/photos/below/` | closed: base 12 at about 35 degrees, base 09 at about 70, the steepest on hand |
| Sources and licenses of the photographs | `scratch/nose-rules/photos/manifest.md` | none |
| The reference board | `scratch/nose-skin/board/board.png` and four contact sheets, a view each | none |
| Sections of real noses | `scratch/nose-rules/photos/human-section/` (14) | none |
| Earlier scratch work | `scratch/nose`, `nose-architecture`, `nose-frame`, `nose-ring`, `nose-rules`, `nose-research`, `nose-range` | carried: `mk.sh`, `m.sh`, the measure file; `judge.zsh` to be rewritten to the card's section 5 |

`scratch/nose-skin/photos/mug/` and whatever else was fetched on the evening of 2026-12-15 was sought before this stock was taken. It is kept under the photograph rule and used only if the stock shows a view it fills.

## Parked

- ~~The nostrils are art, not sunk reliefs.~~ Withdrawn: it was a workaround, and the second card makes the nostril a tube's open end instead.

# The nostril's ring, restated for the person: readings (quest `nose-ring`)

Build step 1 of `notes/skin/nose-architecture.md`, section 5: B3a's lower cartilage in `reels/props/skull.toml` (`lcE`, `lcR`, `lcmr`, `lcml`, `lcor`, `lcol`) restated as a setting of the general nostril ring, behind a param that is off by default. Run on 15 December 2026 in the main checkout's working tree, uncommitted.

## The goal

**As a picture:** on the judge sheet the lower row, with the new switch on, shows the same lower cartilage as the upper row in all four views, both legs on both sides, with no hole, no crossed or folded face and no part missing, differing from B3a only where the plate's thickness is mended.

**As numbers:**

1. With the switch at its default, off, nothing in the member moves, proved by measuring or drawing before and after.
2. With it on, the middle sheet of each of the four meshes lies within 0.1 mm of B3a's formula surface `lcE` everywhere, measured against the formula and not B3a's meshes.
3. The plate is 0.7 mm thick laid square to itself everywhere, inside form 0's 0.5 to 0.9, with no crossing.
4. Every size B3a's frame passed in `notes/skin/nose-frame-readings.md` still passes, re-measured.
5. The setting in the member is written by a script from the formula, not typed.

**Restated after r7, on the user's word "narrow it" (15 December).** B3a's outer leg was 13.05 mm wide across its middle on its own surface, out of form 0's 8 to 11.5 (see "Against the goal, at r7", 4). It is narrowed at its root, in B3a's formula, so the lower row now differs from the upper in the leg's width as well as the plate's thickness. Goal 1 now reads: with the switch off, the member draws B3a's formulas with the narrowed leg, and nothing outside the person's frame moves (every casting and the head as HEAD draws them). Goals 2 to 5 hold against the narrowed `lcE`.

## The judge sheet

`scratch/nose-ring/judge.sh <round> [extra with]`: the plain person's bare skull with `nose_frame = 1`, no muscle, eye or skin, from the front, three-quarter (turn -40), side (-90) and 60 degrees below, each cell 1000 px at skull size 3200 (12 px a mm). Upper row: B3a, from the copy in `scratch/nose-ring/b3a/`. Lower row: the tree's member with the round's `with`. Beside it, `scratch/nose-ring/both.sh` draws the same four views with the outer nose over the frame (`nose_bare = 1`), B3a above and the round below.

**The B3a copy was refreshed before round 1.** The copy in `b3a/` no longer equaled the tree: the pupils quest (`71682a4c`, `4f4b6c1d`) had since changed the orbit, the eye's size, the nasal bone's stations and a folio label. No nose formula differed. The old copy is kept as `b3a-dec14/`; `b3a/` is HEAD's.

## The measures

- `scratch/nose-ring/nose-ring.measure.toml`: the four meshes, judge views as `from`, `mm = 1.1111111` (the member's px a mm is exactly 10/9, traced), size 3200, `nose_frame = 1`, `nose_ring = 1`.
- `liven measure … --grid <rings> <round> --every` dumps every drawn vertex of a mesh of rings in space with its fractional ring and place. **`--every` is new in this quest** (`Sources/LivenKit/SurfaceMeasures.swift`, `MeasureFile.swift`, `Sources/liven/Measure.swift`, `main.swift`): `--grid` alone lists only vertices at whole rings and places, which hides the stretches between rings where B3a's meshes were known to stray. It is a reading only and draws nothing.
- `scratch/nose-ring/tool/check.swift` reads the dumps (`grids/<round>-<mesh>.txt`). **Middle:** each vertex and its partner round the tube (round r with 1 - r) averaged, against `lcE(1, a, k)` at the vertex's own a and k, by a cubic each way through `paper/tr`'s 241 by 17 samples, and over the strip's last 0.04 through a trace 40 times finer, since the strip's width rises from its end like a square root and the coarse cubic misses it by up to 0.13 mm there. **Thickness:** the partner's distance from the plane of the vertex's own face, read where the vertex stands 0.35 mm or more from the sheet's outline (its two edges and two ends), and the least by distance from the outline in 0.1 mm bins.
- `scratch/nose-ring/numbers.sh`: the lower cartilage's rows of B3a's table, each three ways: B3a's row by formula, the same size on `lcE`, and on the ring's middle sheet (the mean of its two faces).
- `scratch/nose-ring/depth.sh` and `both.sh`: B3a's depth reading with the switch.
- `scratch/nose-ring/pin.sh`: every casting and the head drawn against HEAD's skull.

## Rounds

### p. On paper: the setting, and why B3a's faces cross (diagnosis)

The paper proof (`paper/results.txt`) held: the middle sheet rebuilt from 45 stations by 9 places lands within 0.070 mm of `lcE`, 99 in 100 within 0.022. Laying 0.35 mm to either side along the sheet's exact normal folded the inner face at a 0.44 to 0.49. **The cause, read from `lcE` itself** (`tool/profile.swift`): B3a's sheet has a corner at a 0.450, where `lcCx` changes from one quadratic to the next (21 to 57 degrees, radius about 0.06 mm), and from it a crease running across the strip toward its upper edge (radius 0.13 to 0.2 mm at a 0.46 to 0.50). A face 0.35 mm off a sheet curved tighter than 0.35 must fold. That is B3a's crossing at its root.

Easing the sheet out of the crease was tried and failed: holding the middle within 0.1 mm cannot unbend it (the least easing that unfolds the face costs up to 0.177 mm at k 0 to 0.25). Kept instead: each face laid along the sheet's normal **blurred by distance** (gaussian, sigma 0.25 mm), farther where that way leans off the normal (by 1 / cos of the lean, held to a lean of 72 degrees), and the two faces closed as a half round over 0.35 mm at each end. On paper: no fold, middle within 0.071, thickness least 0.602, 1 in 100 under 0.673, median 0.700, most 0.787, the lean at most 40.5 degrees. The thinner places are on the crease's inside, where a plate held to this sheet must thin.

The setting is written by `scratch/nose-ring/tool/faces.swift write 0.25 grow` as `tool/ring.bingo` and put into the member between its `RING SETTING` markers by `tool/put.sh` through an edit program: `rgA`, 45 stations' a; `rgSO` and `rgSI`, the outer and inner faces, each 405 points [clock, out, depth] in the rim's frame, to 0.01 degree and 0.001 mm (goal 5). At the quest's end the four scripts were moved, on the user's word, to `Scripts/nose-ring/`: `sample.sh` and `ends.sh` trace into the ignored `.build/nose-ring/`, and `setting.sh` traces, builds `faces.swift`, writes and puts in one run, rewriting the setting number for number.

### r1. The ring in the member

`fn rgL`, `rgM`, `rgPt` (the rim's frame and a setting point in the member), the four face lists per side made once (`rgOR`, `rgIR`, `rgOL`, `rgIL`), a 960-cell station table, a cubic across nine places and a cubic along the stations, and `rgR(s, rr, a)`, which the four mesh functions call through `ncR` when `nose_ring` is on. Bingo's reserved `i`, `n` and `t` and a `list` count over 1,000 each needed a rename; nothing else.

Judge sheet `scratch/nose-ring/out/r1/judge.png`: the lower row the same as the upper in all four views. Measured: crossings 0, 0, 5 and 0 on the four meshes (B3a's: 260, 194, 89, 73). But the middle missed by 0.35 at the 99th percentile and the plate thinned to 0.03 along both edges. **Diagnosis:** the round-to-face rule both B3a and the ring used (`nfk`) gives one face both edge places and the other runs diagonally into them, so along each edge the plate closes from one side only. Kept as the base; the fault is the next round's.

### r2. Each edge closes from both faces

At `rr` 0 and a half, the plate's two edges, the ring stands at the middle of its two faces. Crossings 0 on all four. Middle 99 in 100 within 0.088 on the inner meshes, but up to 0.29 on the legs. Kept.

### r3. Twice the stations under the ring

The misses were at the bend (a 0.45) and the leg's end: 20 and 32 rings cannot follow the corner. `stations` became `= if ($nose_ring) > 0 then 40 else 20` and `64 else 32`, so B3a's meshes are untouched. The bend's misses went under 0.1. Kept.

### r4 to r6. The ends and the edges' bands

The leg at 128 stations; the remaining misses at its end were found to be the reference's (above), not the ring's. The inner meshes at 48 and then 96 places round, and the legs at 96: middle within 0.085 on all four. Each kept.

### r7. Rings toward the true ends

The setting closes each end as a half round of 0.35 mm, but the inner mesh's first ring interval was about 0.5 mm, so the plate thinned to 0.49 near the medial foot. Under the ring, `ncW` sets the rings closer toward the two true ends (the medial foot and the outer leg's end), a seventh as far apart there as at the middle. Inner meshes 64 stations by 96 round, legs 128 by 96.

| Mesh | Middle against `lcE`: median, 99 in 100, largest (mm) | Thickness 0.35 mm from the outline: least, 1 in 100, median, most | Crossings | B3a crossings |
|---|---|---|---|---|
| `nose-lower-r` | 0.006, 0.033, 0.056 | 0.638, 0.674, 0.700, 0.751 | 0 | 260 |
| `nose-lower-l` | 0.006, 0.033, 0.055 | 0.638, 0.675, 0.700, 0.753 | 0 | 194 |
| `nose-outer-leg-r` | 0.007, 0.061, 0.088 | 0.621, 0.686, 0.699, 0.751 | 0 | 89 |
| `nose-outer-leg-l` | 0.007, 0.061, 0.088 | 0.621, 0.686, 0.699, 0.751 | 0 | 73 |

Least thickness by distance from the outline, 0.1 mm bins (inner, then legs): 0.00 0.01 0.43 0.64 0.66 …; 0.00 0.05 0.33 0.59 0.65 …: the plate rounds off within 0.3 mm of its edges and ends, under half its thickness.

Judge sheet `scratch/nose-ring/out/r7/judge.png`: the lower row shows the same lower cartilage as the upper in all four views, both legs on both sides, no hole, nothing missing; close up (`out/r7/bend.png`), the ring's edges show as a band the plate's thickness wide where B3a's were a hairline. `out/r7/both.png`: the leg pokes through the outer nose's side wall at the same place and front edge as B3a's. **Kept.**

### r8. The outer leg narrowed at its root (B3a's formula reopened)

`loP` lays its across-parameter `v` farther along the outer nose's surface than `v`: traced at the middle line, 1.03 times at the bend, rising to 1.27 at u 0.9. The surface stretches more toward the upper edge. A first try that divided the upper half by the stretch at the middle line reached 12.23 mm as an arc: short, because the stretch is greater where the upper half lies. Kept instead: the lower edge stays at `v = lhw` as written, so the three rows that place it above the rim do not move. The upper edge stands at the `v` whose arc on the surface (`loArc`) is what is left of the leg's whole width, `2 lhw + lup`. That `v` is found by three steps that scale it by the arc it gives, and kept as a table `loVs` down the leg from a 0.4, read by `lhv` for k below 0. The paper samples and the end trace were taken again from the narrowed `lcE` (`paper/sample.sh`, new `paper/ends.sh`), and the setting was written again by `faces write 0.25 grow` and `put.sh`.

On `lcE` and on the ring: the leg is 11.03 mm wide as the arc and 10.84 straight (10.85 on the ring); the lower edge's rows are 5.36, 7.42 and 11.77 as before. Judge `out/r8/judge.png` (switch off): the leg is narrower from its upper edge in all four views, with more of the upper cartilage showing above it from the front. `out/r8/both.png`: the leg's patch showing through the outer nose's side wall is smaller. **Kept.**

### r9. The tables worked only where read

With `nose_frame = 1`, the load took 11.0 s against HEAD's 7.3. The ring's point tables (`rgOR`, `rgIR`, `rgOL`, `rgIL`, `rgI`) were worked even with the switch off (1.7 s), and r8's `loVs` cost 2 s. The ring's tables are now gated on `nose_ring` and `loVs` on `nose_frame`, each giving a list of zeros otherwise. `loVs` was thinned to 61 places a 0.01 apart, each arc in 4 chords. The load is now 7.9 s with the frame on and the ring off; the default head's load is 2.49 s against HEAD's 2.40. Thinning moved the sheet slightly, so the samples, the setting and every reading were taken again.

| Mesh | Middle against `lcE`: median, 99 in 100, largest (mm) | Thickness 0.35 mm from the outline: least, 1 in 100, median, most | Crossings |
|---|---|---|---|
| `nose-lower-r` | 0.006, 0.033, 0.053 | 0.638, 0.673, 0.700, 0.755 | 0 |
| `nose-lower-l` | 0.006, 0.033, 0.053 | 0.638, 0.674, 0.700, 0.755 | 0 |
| `nose-outer-leg-r` | 0.007, 0.055, 0.076 | 0.584, 0.683, 0.699, 0.751 | 0 |
| `nose-outer-leg-l` | 0.007, 0.055, 0.076 | 0.584, 0.683, 0.699, 0.751 | 0 |

The least thickness, 0.584, is at a 0.988, where the leg's end narrows to its point. The sharpest fold on `nose-outer-leg-r`, 179.7 degrees, is on the leg's open start edge (ring 0, a 0.47). That is the place r7 read 164.6, inside the overlap with `nose-lower`, which covers it.

Judges: `out/r9/judge.png` (switch off) and `out/r9on/judge.png` (ring on). Both show the narrowed leg on both sides in all four views, with no hole, fold or missing part. With the ring on, the plate's edges are smooth where B3a's thin edges were. `out/r9on/both.png`. **Kept.**

## Against the goal, at r9

1. **Met, as restated.** Every casting (`adult`, `horse`, `cow`, `mouse`, `dog`, `cat`) and the head with and without `bones`, front and three-quarter: 0 px different from HEAD. With the switch off, the frame draws B3a's formulas with the narrowed leg (`out/r9/`).
2. **Met.** Every drawn vertex's middle is within 0.076 mm of the narrowed `lcE`, on all four meshes.
3. **Met, with the plate's rounded edge read apart.** 0.58 to 0.76 mm square, median 0.700, more than 0.35 mm from the outline. No crossing on any mesh.
4. **Met.** All 39 rows of B3a's table, re-measured on the narrowed sheet (`scratch/nose-frame/numbers.sh`, `scratch/nose-ring/numbers/r9-all.txt`), are in range. The lower cartilage's rows read the same on the ring as on `lcE`, within 0.01 mm (`numbers/r9.txt`). The outer leg is now 11.03 mm wide.
5. **Met.** The setting is written into the member by `Scripts/nose-ring/setting.sh`, which traces the sheet, writes the faces by `faces.swift` and puts them between the member's `RING SETTING` lines; run after any change to `lcE`.

Depth with the switch off and on is within a few vertices of r7's. `just skin`: 19 of 19 after r9.

## Against the goal, at r7 (before the narrowing)

1. **Met.** Switch off: the judge sheet's four views byte-equal to B3a's (`out/off/`); every casting (`adult`, `horse`, `cow`, `mouse`, `dog`, `cat`) and the head with and without `bones`, front and three-quarter, 0 px different from HEAD (`pin.sh`). The off-values of `stations` and `around` are B3a's.
2. **Met.** Every drawn vertex's middle within 0.088 mm of `lcE`, all four meshes.
3. **Met, with the plate's rounded edge read apart.** 0.62 to 0.75 mm square, median 0.700, more than 0.35 mm from the outline; no crossing on any mesh. A closed plate rounds off at its edges and ends; here within 0.3 mm.
4. **Not met for one row, and the miss is B3a's own.** All rows read the same on the ring's sheet as on `lcE` (within 0.01 mm) and are in range but one: *outer leg, wide at its middle*, 8 to 11.5. B3a's row read 11.03 from its formula's across-parameter (`2 * lhw + lup`), but `loP` scales that parameter by `loar / loS` before it becomes a length: on B3a's own sheet the leg is **13.05 mm straight across** (13.41 as the arc), and on the ring 13.06. B3a's pass of this row was never true of its surface. Mending it means changing the leg's shape, which the goal's picture forbids (the lower row must show B3a's cartilage), so it is the user's choice.
5. **Met.** The setting is written by `tool/faces.swift` and put by `tool/put.sh`.

Depth (`depth.sh`, the shows-through reading B3a trusted): the inner meshes stand outside the outer nose about as B3a's (27 against 25 percent of vertices); the legs' counts are not comparable, since the ring samples the leg's rear, which B3a already left outside the side wall by the user's decision of 2026-12-14, far closer. The picture (`both.png`) shows nothing forward of B3a's patch.

`just skin`: 19 of 19 before round 1 and after r7. The member's load: 15 to 17 s, the same with the switch off and on.

## B3a's "thick 0.7" is reopened

B3a's readings pass the outer leg's thickness as 0.7 by formula. Measured square to the plate on its drawn meshes (`tool/check off`), B3a's is 0.44 at the median on the legs and 0.55 on the inner meshes, down to 0 more than 0.35 mm from the outline, and its faces cross themselves 73 to 260 times a mesh. The cause is the corner and crease of its own sheet at a 0.45 (round p) and the one-sided close of its edges (round r1). The ring mends both at the root and keeps B3a's middle sheet. B3a's readings and its run-sheet row are to be marked reopened at this quest's end.

B3a's "outer leg, wide at its middle" pass is reopened too: its 11.03 was read from the formula's across-parameter, while its surface measured 13.05 mm straight and 13.41 as an arc. Narrowed at the root in r8 and r9, it now measures 11.03 as an arc and 10.84 straight, and every other row of B3a's table still passes.

## What this result assumes

- **The middle sheet is `lcE`, without B3a's bow.** `lcRx` added a bow of 0.6 mm times `lcb(a)` times (1 - k²) to both faces before mixing into `loP`, up to about 0.15 mm at a 0.45. It is not part of `lcE`, the sheet the note restates, and is left out.
- **The outer leg's width is measured on the surface.** Its lower edge stands at `lhw` as B3a wrote it, and its upper edge takes the rest of `2 lhw + lup` as the arc on the outer nose. The arc is found in 4 chords at 61 places, good to about 0.01 mm against 8 chords at 121.
- **Mesh counts under the ring** (64 or 128 stations, 96 round, rings drawn toward the true ends) are this person's; a creature's ring states its own.

# The engine in depth

This folder is a record, not a spike: it has no `spike.toml`, asks no question to be answered by drawing, and nothing in the tree reads it. It holds the readings of the engine as it gains depth, starting with the painter: a camera, a 4 by 4 transform for each plan item and a depth buffer, which must leave every flat picture as it was and its speed where it was. The baseline below is taken before any change, on the same Mac and by the same commands as the readings that follow it.

## The baseline, before the painter gains depth

On an Apple M4 Max with 128 GB, macOS 27.0.1, at `a5b3c58b`, from a `./build --full --no-launch`, read by the bundled `liven timing` (`just liven timing …`) on 2026-12-06. `./check-looks` read 57 looks, 0 differ, and `./check-tests` 3,535 tests green, on the same tree.

The Mac was not quiet: another worktree's `liven` was running at about 90% of a core and the load average stood between 8 and 14 throughout. The readings are therefore slower than `spikes/gpu-painter/README.md`'s, taken on the same model of Mac the day before, and the GPU's share of each picture varies most. The comparison that matters after the change is with these readings, taken again under a like load, as well as with that record's ranges.

| Reading | Command | Cold | Warm |
|---|---|---|---|
| Target, every frame cold then warm (271 frames, 1920 × 1080), first run | `just liven timing spikes/target-frames/individual.liven --frames 0..270 --repeat 2` | 18.65 ms median, 5.79 to 120.52 ms | 18.75 ms median, 5.61 to 39.80 ms |
| The same, second run, load 8 to 14 | the same | 19.19 ms median, 5.38 to 125.20 ms | 16.85 ms median, 5.29 to 31.00 ms |
| Target, a kept sprite moved 40 px over (8.5 s), six runs | `just liven timing spikes/target-frames/individual.liven --at 8.5 --moved 40,0` | 177.25 ms (first run) | moved: 15.04, 16.79, 18.20, 22.97, 23.42, 23.49 ms; 20.6 ms median |
| The hand turning (11 frames, 632 × 700) | `just liven timing spikes/hand-in-depth/turning.liven --frames 10..20 --repeat 2` | 5.27 ms median, 4.61 to 15.71 ms | 3.53 ms median, 2.88 to 5.85 ms |

The record's ranges, for comparison: the target warm 8.3 ms median, 3.2 to 23.8 ms; moved 11 to 14 ms; the hand 4.3 to 13.1 ms cold and 2.9 to 6.0 ms warm. The hand sits inside its ranges; the target's warm median and its moved sprite sit above theirs on this busy Mac, before anything has changed. In the moved runs the plan, tessellation and encoding held at about 4, 0.01 and 4 ms each time, and the GPU's share alone ran from 5 to 13 ms, which is the load.

Each target frame is 3,261 to 8,035 items and 132,906 to 616,808 triangles; a moved picture is 7,337 items kept, 3,361 slots and 354,737 triangles.

## The readings after, with the painter in depth

On the same Mac, at `911f0e3a` with the tests below added, from a `./build --full --no-launch`, by the same commands, on 2026-12-06. The load average stood between 4 and 8, lighter than at the baseline, and no other worktree's `liven` was running.

| Reading | Command | Cold | Warm |
|---|---|---|---|
| Target, every frame cold then warm (271 frames, 1920 × 1080) | `just liven timing spikes/target-frames/individual.liven --frames 0..270 --repeat 2` | 17.54 ms median, 5.92 to 133.47 ms | 17.55 ms median, 5.79 to 33.68 ms |
| Target, a kept sprite moved 40 px over (8.5 s), six runs | `just liven timing spikes/target-frames/individual.liven --at 8.5 --moved 40,0` | 203.5 to 214.0 ms | moved: 18.10, 18.42, 18.74, 20.41, 22.01, 22.76 ms; 19.6 ms median |
| The hand turning (11 frames, 632 × 700), six runs | `just liven timing spikes/hand-in-depth/turning.liven --frames 10..20 --repeat 2` | medians 5.11 to 6.52 ms, 5.8 ms their middle; 3.43 to 16.91 ms | medians 3.24 to 4.44 ms, 3.8 ms their middle; 1.68 to 7.89 ms |

Against the baseline the target's warm median is 17.55 ms where it read 16.85 and 18.75 ms, and the moved sprite 19.6 ms where it read 20.6 ms: neither has moved past the noise of the Mac. The hand's warm medians, 3.8 ms across six runs, sit 7% over the baseline's single run of 3.53 ms and inside the record's 2.9 to 6.0 ms; its warm maxima, 6.4 to 7.9 ms, pass the record's 6.0 ms, and each is the GPU's wait alone: the same frame, t = 0.633, read 1.77 ms in one run and 7.84 ms in another, with its plan at 0.5 to 0.7 ms and its encoding at 0.2 to 0.3 ms both times. The CPU's share of every picture is where it was, so the larger row and frame uniform cost nothing that can be read here.

What the painter does differently is counted now: each picture says how many meshes it asked of the tessellation cache. A warm target frame asks 10, the moved sprite 6 where its cold picture asks 3,613, and the hand 96.

## The tests the painter in depth is held by

All in `Tests/LivenEngineTests/PainterInDepthTests.swift`, a 200 × 200 picture through a perspective camera 300 in front of the origin unless said:

1. `testACantedPlaneNarrowsTowardItsVanishingPoint`: a plane turned back by 60° covers each row as wide as its projected corners say, and lines ruled down it in their plane stand where they project.
2. `testNearAndFarAreDrawnAtTheirSizes`: a square 200 farther off is drawn at its smaller size, and the nearer shows where both cover, in either listing order.
3. `testAGradientOnACantedPlaneIsReadInPerspective`: a gradient across the canted plane has its ends' colors at the projected ends and its half mix at the projected middle of the plane, not of the screen.
4. `testTwoSolidsThatCrossEachShowWhereNearer`: two cards crossing at the origin each show on the side where it is nearer, in either listing order.
5. `testThingsOnOnePlaneKeepTheirOrder`: three overlapping squares on one plane show in their written order, the same in ten paints.
6. `testAStrokeKeepsItsWidthAsItsPlaneCants`: a stroke on a canted plane is as wide on screen as it was written, at its projected length, and one that `narrows` narrows with its plane.
7. `testACameraMoveCutsNothing`: kept things are drawn as they are painted afresh; a camera pan asks for no mesh and keeps the same triangles; a camera brought near draws them kept once, forgets one, and cuts it again in the next picture.
8. `testAKeptThingMovedUnderACameraLandsWhereItIsSeen`: a kept square set down moved by 20 stands within 1 px of where the camera shows it moved, with no mesh asked.
9. `testTheLayoutsAreTheShadersOwn` and `testAFlatPlanIsUnchangedByADeepOne`: the slot, frame and line rows are laid out as the shaders read them, and a flat picture is the same bytes before and after a deep one is painted.

Beside them, `Tests/LivenEngineTests/TessellatorTests.swift` holds a screen stroke's line rows (`testAScreenStrokeKnowsEachVertexsPlaceAcrossItsLine`) and the middle lines they are read from (`testPolylinesKeepAnOpenLineOpenAndCloseAClosedOne`), and `GPUPainterTests`' `testMoved` holds that a moved picture asks for no mesh a resting one does not.

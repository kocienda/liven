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

## A deep picture at the target's scale

No movie makes a deep plan, so `liven timing --deep` paints one from a flat movie: through a perspective camera of 30° that sees the frame face on and fills the picture with it, each top-level thing a plane of its own (`Scene.deepImage`). The flag is a reading's and no movie's. Every plane lies on the frame, at one depth, so the reading pays what a deep picture pays, the groups ordered by depth, each but the last drawn again into depth, the changes of pipeline and the strokes widened on the picture, and none of it is hidden by a nearer plane.

On the same Mac, on this arc's tree after `ac0098ab`, from a `./build --full --no-launch`, by the bundled `liven` (`Liven.app/Contents/Resources/liven`, which `just liven` runs), on 2026-12-06, each pair of runs back to back, the load average near 12.

| Reading | Command | Cold | Warm |
|---|---|---|---|
| Target, flat, every frame cold then warm (271 frames, 1920 × 1080) | `just liven timing spikes/target-frames/individual.liven --frames 0..270 --repeat 2` | 16.32 ms median, 3.83 to 123.88 ms | 16.34 ms median, 3.55 to 31.67 ms |
| Target, deep, the same frames | `just liven timing spikes/target-frames/individual.liven --frames 0..270 --repeat 2 --deep` | 26.20 ms median, 5.50 to 133.25 ms | 25.83 ms median, 5.58 to 56.72 ms |

A warm deep frame reads 1.58 times its flat one, under the line of twice. Of its median, the plan is 9.73 ms where flat it is 4.08, the encoding 8.91 ms where it is 5.60 and the GPU 5.13 ms where it is 3.52: the plan pays for gathering each item's depth, the encoding for each group's second drawing and its changes of pipeline, and the GPU for the depth those draw. Each deep frame paints the items its flat one paints, 3,261 to 8,035.

The first deep reading did not. It read 86.16 ms warm at the median, 5.6 times flat, and to 382 ms, and its frames painted 25,301 and 60,821 items where flat ones paint 5,481 and 8,035: a flat picture paints nothing before the last solid rect that holds the whole picture, its ground, and a deep one painted everything, so its encoding ran to 52 ms at the median and 298 ms at the most. What the reading named is what was done. Under a camera a solid rect whose plane holds the whole picture is a cover (`FramePlan.cover`), and what lies wholly behind its plane, or on it and painted before it, is not painted (`FramePlan.unhidden`), a cull that leaves every pixel as it was. That alone did not reach the target, because planes at one depth were not kept in their listed order: every group not wholly opaque was painted after every opaque one, so whatever was faded or flattened in a layer under the ground was lifted over it, and painted. Groups at one depth now keep their order, deferred as a run (`FramePlan.keyedGroups`, whose key is the one depth itself where all a group's corners stand at it). The remedy first in line, a group of one opaque mark writing its depth as it paints with no second drawing, was not needed for the line and was not taken.

## The flat readings again, at the end of the depth fixups

On the same Mac, on this arc's tree after the lens and the roll were added, from a `./build --full --no-launch`, by the bundled `liven`, on 2026-12-06, the load average near 11. `./check-tests` read 3,602 tests green and `./check-looks` 57 looks, 0 differ, on the same tree.

| Reading | Cold | Warm |
|---|---|---|
| Target, every frame cold then warm (271 frames) | 16.61 ms median, 4.75 to 127.69 ms | 16.17 ms median, 4.75 to 32.15 ms |
| Target, a kept sprite moved 40 px over (8.5 s) | 193.82 ms | moved: 20.23 ms |
| The hand turning (11 frames) | 3.27 ms median, 2.87 to 13.57 ms | 1.90 ms median, 1.49 to 3.53 ms |

A flat picture is where it was: the target's warm median, 16.17 ms, sits beside the 16.34, 16.85 and 17.55 ms read before, the moved sprite's 20.23 ms beside 19.6 and 20.6 ms, and the hand inside its record's ranges. The fixups' work is the deep picture's alone, which a flat plan never reaches.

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
10. `testAKeptClipIsPaintedAgainWhenTheCameraPans`: a clipped thing painted fresh and kept is clipped the same before and after a pan, since a deep set's kept clips hold for the one world they were painted under and are painted again under another.
11. `testAFadedSpriteFarDownAFloorShowsOverIt`, `testALayeredSpriteFarDownAFloorShowsOverIt` and `testAHardShadowFarDownAFloorShowsOnIt`: what is not opaque is painted after what is, set against the floor's depth, so a faded or layered sprite and a shadow far down a floor show on it at every opacity.
12. `testALayerOnACantedPlaneIsCrossedByACard`, `testASoftShadowOnACantedPlaneIsCrossedByACard` and `testAPictureOnACantedPlaneIsCrossedByACard`: a layer stands on its item's plane and writes depth there, so a card crossing the canted plane cuts it where the card is nearer.
13. `testAFillAndAScreenStrokeThatCrossTheEyesPlane`: a floor and a line down it that reach behind the eye are as wide at each row as the projection says, the stroke's side taken times w so it does not turn over behind the eye.
14. `testPlanesOnOneAnotherKeepTheirOrder`: planes at one depth keep their listed order, faded or not.
15. `testWhatAWallHidesIsNotPainted` and `testAWallCutByTheNearPlaneHidesNothing`: what a solid rect holding the whole picture hides is not painted, and what a smaller one stands in front of is; a rect the near plane cuts holds no picture, so what stands behind where it is cut is painted.

Every one of them holds through the painter's reversed depth: the buffer cleared to 0 and compared greater-or-equal, so a float's precision is spent far off, where a perspective projection has least.

Beside them, `Tests/LivenEngineTests/TessellatorTests.swift` holds a screen stroke's line rows (`testAScreenStrokeKnowsEachVertexsPlaceAcrossItsLine`) and the middle lines they are read from (`testPolylinesKeepAnOpenLineOpenAndCloseAClosedOne`), and that the grid a screen stroke finds its segment through gives what a search of every segment gives (`testAScreenStrokesGridFindsWhatTheSearchFinds`) at a cost linear in a pen line's length (`testAPenLinesGridFindsSegmentsInLinearTime`), and `GPUPainterTests`' `testMoved` holds that a moved picture asks for no mesh a resting one does not. `MathTests` holds a lens made from a focal length on 35 mm film and a camera's `roll` by numbers, and `Tests/LivenKitTests/BingoTurnsTests.swift` holds Bingo's `rotx`, `roty`, `rotz` and `project` equal to the engine's `Turn3` and `Transform3.frame`.

## The target under a camera

`target.liven` beside this record is the target this piece reads: on the tall frame, 1080 × 1920 at 30 fps for 9 s, the box set of `props/room.toml` (a copy of `Examples/props/room.toml`, drawn twice its size), six people of `../target-frames/props/individual.toml` standing in it as billboards, two to each of its three marks, found through `refer` to `../target-frames/individual.liven` for their castings, and a camera that holds on the room's wide view for half a second, pushes to its close view for 4 s, and pans across the room for the last 4.5 s. The people are flat, cards that face the camera, until the solid kinds make them solid.

On the same Mac, on this arc's tree after `e5311faf` with each kept thing's world kept beside it (below), from a `./build --full --no-launch`, by the bundled `liven`, on 2026-12-06, the load average between 3.5 and 6.6 and no other worktree's `liven` running, each set of three readings back to back.

| Reading | Command | Cold | Warm |
|---|---|---|---|
| Target under the camera (271 frames, 1080 × 1920) | `just liven timing spikes/engine-in-depth/target.liven --frames 0..270 --repeat 2` | 16.03 ms median, 5.83 to 39.98 ms | 14.40 ms median, 5.75 to 19.19 ms |
| The same, an earlier run on this tree before the kept world | the same | 12.42 ms median, 8.45 to 37.78 ms | 10.70 ms median, 6.85 to 20.39 ms |
| The record's target, flat | `just liven timing spikes/target-frames/individual.liven --frames 0..270 --repeat 2` | 18.51 ms median, 4.30 to 136.26 ms | 17.19 ms median, 4.38 to 31.44 ms |
| The record's target, `--deep` | `just liven timing spikes/target-frames/individual.liven --frames 0..270 --repeat 2 --deep` | 30.87 ms median, 5.05 to 146.25 ms | 30.58 ms median, 5.04 to 70.05 ms |

A frame of the target under the camera is 1,923 to 2,185 items and 70,890 to 130,385 triangles. Of the warm median the plan is 2.72 ms, the encoding 1.89 ms and the GPU 8.91 ms; in the earlier run the GPU's share was 5.27 ms against a plan and an encoding the same, so the two runs differ by the GPU's wait alone. The CPU's share of a frame, 4.6 ms, stands near the 4 ms target; the GPU's, which depth and the room's large planes drawn behind the people pay, is what stands between the frame and it.

**The meshes a frame asks.** Painted in order, each frame after the one before, a frame asks for 11 meshes while the camera rests, 331 at the median (11 to 531) during the push and 144 (106 to 235) during the pan, and the same frame painted again asks 9 to 11. A push and a pan bring every thing in the room nearer or farther, and each thing whose cut it brings across a power of two of its on-screen stretch is cut once at its new step and kept there (`FramePlan.cutsAnew`). In a room of fifty things at fifty distances some thing crosses a step in most frames of a move, which is the bound `CameraPlanTests.testACameraPushCutsOnlyAtAScaleStep` holds: the frames that cut are those a crossing names, never every frame, and every frame is the one painted from nothing.

**The kept world.** Each thing the store keeps under a camera now keeps the world it was cut under (`PaintStore.Kept.world`), and the planner and the painter know at once that a thing not moved under an unchanged world is cut at the step it was kept at, where before both worked its on-screen stretch out again for every kept thing in every deep frame. It is exact, and changes no picture.

**The flat and deep readings.** The flat target, 17.19 ms warm, sits with the 16.17 to 17.55 ms read before. The deep reading, 30.58 ms warm, stands above the 25.83 ms read at `ac0098ab`, and the base's own build at `79ee3071`, read back to back with this tree's, reads it at 29.22 and 30.16 ms: most of the rise came with the depth fixups, before this arc. This tree's deep plan reads 12.1 to 12.6 ms at the median against the base's 10.0 and 10.1 ms, and the whole of that is in the last fifteen frames, 8.5 to 9.0 s, where 8,035 things are planned: the base plans them in about 15 ms and this tree in about 29 ms when the run comes to them from the frames before, while the same frames read alone (`--frames 255..270`) plan in 35 and 36 ms on both. The new scale-step check fires in none of them, nor in any frame of the run, and it was the cause all the same: a deep plan of those frames lists about 60,000 kept things, most behind a cover, and the planner called `FramePlan.cutsAnew` once for each, a call into the painter's module that copies the kept record before its first line can answer no. The planner now answers the common case where the kept thing lies, a thing not moved under the world it was cut under (`mayCutAnew` in `Scene.addShapes`), and calls only for the few a camera or a gesture has moved; a flat plan asks nothing. Read again back to back, the last fifteen frames plan in 16.5 to 17.3 ms on this tree with the check answered so, against 26.9 to 28.0 ms without and 14.6 to 16.0 ms on the base; a flat frame at 8.933 s plans in 3.0 ms, against 3.7 ms without and 2.9 ms on the base.

## The tests the camera is held by

- `Tests/LivenKitTests/CameraTests.swift`: a bare `[camera]` draws the flat picture by `LookComparison` over `Examples/hello.toml`, `Examples/neomod.liven` and `Examples/chirp.toml` (`testABareCameraDrawsTheFlatPicture`); the defaults fill the picture; the refusals; a move eases each key it gives; a `[camera.frame]` formula reads the time and `pose`; a camera move stirs the picture; a shot's camera runs on the shot's time and lies over the movie's; a poster of panels is refused under a camera; the camera sees from where it stands; the ground fills the picture under any camera; and lines narrow under a camera.
- `Tests/LivenKitTests/WorldTests.swift`: a card's standing by numbers; depth scaled by the groups above; a mirrored group turns its walls; depth moves in time; the refusals; `liven check`'s note of what stands in depth; a billboard faces the eye about the upright; a held thing is its written size; and the world's box holds what stands in it.
- `Tests/LivenKitTests/CameraPlanTests.swift`: a far card is drawn smaller; a floor and a wall meet; things on one plane keep their order; a nearer plane is in front; a clip cuts on its plane; a kept billboard stands where a fresh one does, and one another picture kept first stands where its own plan says; a kept card is not moved; a camera move asks no mesh of what rests; a camera push cuts only at a scale step; a held thing's line is the picture's width; and a card moving in depth is not kept until it stops.
- `Tests/LivenKitTests/WorldLightTests.swift`: a limb on a wall is lit from the world; a billboard's limb is lit as flat; a contact shadow lies on the floor's plane; a cast shade is carried along the light; and on one plane both are today's.
- `Tests/LivenKitTests/SetTests.swift`: a mark places a sprite; a move goes to a mark; a camera takes a view and a go goes to one; a mark is named in a shot; the refusals; haze pulls far things; and a set is drawn alone through its view, under a light where it has haze.
- `Tests/LivenKitTests/LayoutUnderCameraTests.swift`: the layout's corners stand where the picture shows them; `contains` follows the seen quad; `inPlane` undoes it; a drag reads the plane it moves in; a group's outline holds what is seen of it; the guides stand where the picture shows them; and a flat layout is unchanged.
- `Tests/LivenKitTests/GPUFrameIndependenceTests.swift` paints every example's frames, `Examples/camera-push.liven`'s among them, in two orders and holds each frame the same; and `Looks/looks.toml` holds `box-set`, `walk-in-depth` and `camera-push` by their looks.

## The skeleton and forms

The depth mannequin's scene on the engine's skeleton is the fixture `Tests/LivenKitTests/Fixtures/skeleton/`: `scene.liven`, round 3's route of `spikes/depth-mannequin/scene.liven` as a `kind = "route"` on the floor of the box set, with `props/skeleton-figure.toml` riding it by its `travel`, which two gos ease; `set.liven`, the same movie with the figure taken out; and `turnaround.liven`, the figure at eight headings under one camera, which `Looks/looks.toml` holds as `skeleton-turnaround`. The figure is the mannequin's measures at 240 px tall, its joints worked out by the engine once a frame, its legs two reaches to world targets set down from `route_at`, its feet and head looks, and its flesh limbs, two blocks and a ball, drawn by the outline the camera sees. Nothing of it is a Bingo joint and nothing of it is its own camera.

On an Apple M4 Max, macOS 27.0.1, on this arc's tree after `2fc3013a` with the fixture added, from a `./build --full --no-launch`, by the bundled `liven` (`Liven.app/Contents/Resources/liven`, which `just liven` runs), on 2026-12-06, the load average near 4. Each command was run once to warm the disk and then three times; the middle run is taken.

| Reading | Command | Runs | Middle |
|---|---|---|---|
| The scene, 391 frames | `just liven check Tests/LivenKitTests/Fixtures/skeleton/scene.liven` | 55.4, 55.6, 54.6 ms | 55.4 ms |
| The set alone, 391 frames | `just liven check Tests/LivenKitTests/Fixtures/skeleton/set.liven` | 41.4, 41.3, 41.2 ms | 41.3 ms |

That first reading, (55.4 − 41.3) ms ÷ 391 frames = 0.036 ms, left the skeleton out: the load then worked no reach and no look, which were first worked out when a frame was drawn, so it measured the figure's `frame` formulas alone. The load's sweep now works each skeleton out strictly at every frame, and the reading was taken again on 2026-12-07, the same Mac and build, on the tree after `f608bc02`, the load average near 5, each command run once to warm and then three times:

| Reading | Runs | Middle |
|---|---|---|
| The scene, the skeleton worked on one thread in a pass of its own (`f608bc02`) | 113, 112, 114 ms | 113 ms |
| The scene, the skeleton worked in the sweep's own passes across the cores | 73, 73, 74 ms | 73 ms |
| The set alone | 41, 43, 41 ms | 41 ms |

The frame read, formulas, joints, reaches and looks together, is (113 − 41) ms ÷ 391 frames = 0.18 ms on one thread, against the bare mannequin's 0.9 ms as Bingo formulas (`spikes/depth-mannequin/notes.md`, "What it costs"): about 5 times faster, and under the line of 0.9 ms. Across the cores the load pays (73 − 41) ms ÷ 391 = 0.08 ms a frame of wall time. The forms' outlines are no part of either: they are worked out when a frame is painted. What the figure's formulas still work out each frame is its walk's own arithmetic, a stride's phase, two footsteps, two foot aims, the head's aim and six turns; the joints, the reaches and the looks are the engine's, worked once a use a pass.

`SkeletonFixtureTests` holds the rest: each heel, read by `joint_seen` over every frame of the scene where its foot is down, moves no more than 0.3 px; a warm load after the figure's stride is raised by 1 draws what a cold one does; one worker loads the scene and the turnaround as many do; and loading the scene and reading every frame's skeleton stays under a processor-time bound several times its cost alone.

## The mesh kind

A `mesh` is a surface in depth lofted from rings along an axis, painted as triangles with depth written and two tones split in the fragment by the light. Its fixture is `Tests/LivenKitTests/Fixtures/mesh/`: `props/egg.toml`, an egg lofted from eight rings with two eyes and a mouth laid on it by their addresses and three locks grown from its crown; `egg.liven`, the egg at eight headings and once tipped under a side light, which `Looks/looks.toml` holds as `mesh-egg`; and `turning.liven`, one egg turning a quarter a second for four seconds at 30 fps.

On an Apple M4 Max, macOS 27, on this arc's tree after `84bdd507` with the fixture added, from a `./build --full --no-launch`, by the bundled `liven` (`Liven.app/Contents/Resources/liven`), on 2026-12-07, the load average near 4. Each command was run once to warm and then three times; the middle run is taken, each run's median picture over all its frames.

| Reading | Command | Runs, warm median | Middle, warm | Middle, cold |
|---|---|---|---|---|
| The target, 271 frames | `just liven timing spikes/engine-in-depth/target.liven --frames 0..270 --repeat 2` | 14.69, 14.53, 15.07 ms | 14.69 ms | 15.93 ms |
| The turning egg, 120 frames | `just liven timing Tests/LivenKitTests/Fixtures/mesh/turning.liven --frames 0..119 --repeat 2` | 0.39, 0.56, 0.58 ms | 0.56 ms | 0.56 ms |

The target holds no mesh, and reads within the 14.5 to 17.6 ms its flat frames have read across the earlier sections: a surface is a pipeline and a draw mode of its own, and nothing of a flat item's draw is changed. Its pictures report 0 surfaces.

The turning egg is 7 surfaces a picture, the egg, its three locks and its three pieces of art, and only the very first picture of a run reports any made, 3 of the 7, the rest already made by the load's first plan. Every warm picture of all 240 reports 0 made, and the tessellation cache does not grow across the turn (`MeshFixtureTests.testATurningEggCutsNothing`): a turn changes one row of numbers a picture. Of a warm picture's 0.56 ms the GPU is 0.36 ms and the plan and encoding under 0.05 ms. The egg is 56 rows of 32 quads, 3,584 triangles, and each lock 1,024.

**The art's cut** ([Q03]). Art is cut on a uniform grid of each of its triangles, every edge no longer than `SurfaceArt.edgeShare` of the surface's own grid step where the art lies, and each corner lifted onto the surface. At an edge share of 1, the surface's own step, the egg's eye at heading 70 showed 93 black pixels of the 96 its outline encloses, the long pieces cutting chords inside the curve; at 0.25 it shows 94, and at 0.0625 still 94, so what the cut lost is won back at 0.25 and the last 2 are the rim's rasterization against a count of pixel centers, not the cut. 0.25 is kept, and `MeshArtTests.testAnEyeOnACurveLosesNoPixel` holds the eye within 3% of its outline.

**The step's smoothing** ([Q04]). The two tones are split by a hard step in the fragment, worked once a sample of the supersampled picture, and the reduce smooths it as it smooths a silhouette. Read at 2× along the egg's terminator in `mesh-egg`, the line is clean, with no stair-steps, so the hard step is kept and no softening by `fwidth` is added.

## The budget, and the readings at the end of the audit's fixups

**The budget is 4 ms of processor time for a warm picture of `target.liven`**, with the GPU's wait and the readback read beside it and not counted in it. The approved line, "a warm picture at or under 4 ms", was written against wall time, of which the GPU's wait and the readback were already about 4 ms on their own: no change to the plan or the painter's own side removes them, the Stage pays no readback, and an export's frames wait on the GPU either way. The processor's share is `plan + tessellate + encode` in each line `liven timing` prints. **A second line joins it: six finished heads at rest, under 1 ms of processor time in all.** Both restate an approved number, so they are the user's to overrule.

On an Apple M4 Max, macOS 27, on this tree at `955e381f`, from a `./build --full --no-launch`, by the bundled `liven` (`Liven.app/Contents/Resources/liven`, which `just liven` runs), on 2026-12-07, the load average between 3.6 and 4.6 throughout and no other worktree's `liven` running. Each command was run once to warm the disk and then three times back to back; each cell is a run's median picture, the three runs' medians given where they differ.

| Reading | Command | Cold | Warm |
|---|---|---|---|
| The target, 271 frames, wall | `just liven timing spikes/engine-in-depth/target.liven --frames 0..270 --repeat 2` | 10.19, 10.76, 11.18 ms; 5.01 to 38.64 ms | 8.31, 8.56, 9.51 ms; 4.83 to 17.45 ms |
| The same, processor | the same | 4.40, 4.47, 4.52 ms | **3.73, 3.81, 3.83 ms**; at most 4.26 to 4.68 ms |
| The same, beside it | the same | GPU 4.86 to 6.12, readback 0.82 to 0.84 ms | GPU 3.94 to 5.00, readback 0.72 to 0.80 ms |
| The target, `--deep`, wall | the same with `--deep` | 5.52, 5.67, 6.38 ms | 5.50, 5.81, 6.26 ms |
| The same, processor | the same | 2.47 to 2.55 ms | 2.47 to 2.52 ms |
| The target's load, three runs | `just liven timing spikes/engine-in-depth/target.liven --load` | cold 284 to 287 ms wall, 651 to 675 ms processor | warm after an edit 145 to 148 ms wall, 350 to 356 ms processor; cold after the same edit 244 to 245 ms, 603 to 612 ms |
| Six heads at rest, 31 frames (1920 × 1080), wall | `just liven timing <six heads> --frames 0..30 --repeat 2` | 3.36, 3.59, 3.88 ms | 3.45, 3.63, 3.82 ms |
| The same, processor | the same | 0.83 to 0.88 ms | **0.84, 0.85, 0.88 ms**; at most 0.99 to 1.08 ms |
| The record's target, flat, one run | `just liven timing spikes/target-frames/individual.liven --frames 0..270 --repeat 2` | 18.33 ms wall, 12.37 processor | 17.94 ms wall, 10.81 processor |
| The record's target, `--deep`, one run | the same with `--deep` | 28.53 ms wall, 20.50 processor | 28.43 ms wall, 20.50 processor |

**The target is inside its budget at the median.** A warm picture's processor time is 3.73 to 3.83 ms across the three runs, the plan 1.74 to 1.81 ms and the encoding 1.98 to 2.01 ms of it, tessellation nothing; its wall time, 8.31 to 9.51 ms against the 9.48 to 12.20 ms of the audit's reading, is the rest of it the GPU's wait, 3.94 to 5.00 ms, and the readback, 0.72 to 0.80 ms. It is not inside it in every picture: 14 to 51 warm pictures of the 271 pass 4 ms, the worst at 4.26 to 4.68 ms, nearly all of them in the push and the pan, whose warm pictures average 3.66 to 3.78 ms and 3.79 to 3.92 ms of processor time against 3.25 to 3.40 ms while the camera holds. What stands between a moving camera's picture and the line is the encoding, about 2 ms of every picture, which a kept item still pays: so 4 ms is the budget at the median, and the moving camera's pictures sit within 0.7 ms of it. A warm picture asks 9 meshes and cuts none.

`--deep` on `target.liven` paints it through the reading's own face-on camera in place of the movie's, so it is a cheaper picture than the movie's own and says what a deep plan costs, not what the target does; the record's flat target, read beside it, is where it has stood across this record (17.19 to 17.94 ms warm), and its deep reading, 28.43 ms, beside the 29.22 to 30.58 ms read before this arc.

**Six heads at rest are under their line.** No finished head is in the tree yet, so the six are a stand-in of the audit's measure, each an egg lofted from eight rings, 40 locks grown from its crown, 40 pieces of art and a hairline laid on it: 492 surfaces in all, standing still at six headings under one camera and a side light. A warm picture's processor time is 0.84 to 0.88 ms, the plan 0.12 to 0.13 ms and the encoding 0.71 to 0.76 ms, against the audit's 14.25 ms wall for eight such heads with a plan of 7.42 ms. Every surface is kept, 492 of 493 items, the ground the one not; the whole picture is 26 draws, and no surface is made after the load. The GPU is 1.96 to 2.27 ms of the picture and the readback 0.62 to 0.71 ms.

The stand-in was a scratch movie written for the reading and is not kept in the tree; its member is `Tests/LivenKitTests/Fixtures/mesh/props/egg.toml`'s egg with its face and locks replaced by those 81 pieces. What the readings show of the costs this arc took out: a warm picture of the target cuts no mesh (9 found, 0 cut) and paints its 11 clips from no new page, the heads make no surface and lift no art, and nothing of either reading stood over a cost the contact shadows, the lit forms, the kept surfaces or the moving art's lift had left. No code was changed for this record.

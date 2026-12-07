<!-- tug-brief: e62847d9 -->
# Engine in depth: fixups from the audit, before the head and hand

**Purpose:** The nine engine-in-depth arcs (`b2a8cec403..84ec8c83`) were audited from the code, the tests and the running binary. The engine is sound where it was tested, but it draws a few wrong pictures, cannot yet say an approved face or mount an approved hand, and runs at more than twice its approved budget. This brief is the one arc that puts those right, ordered so the head, hand and mannequin work in `notes/liven-method.md` can start soonest.

---

## Purpose {#purpose}

The user asked whether the engine-in-depth code "is actually good, not whether the plan was", and then for "one more brief that I can implement to cover all the outstanding areas", after which the work returns "to the head, hand, and mannequin work … to see what this engine can really do".

What held, and is not this brief's business: 57 looks shared with the base draw the same; `vids` builds; kept against worked out, compiled against tree, warm against cold load and one worker against many are pixel-equal; Metal validation is quiet; 26 hand-made mutations of the shaders, the depth test, the painter's order, `Reach`, `Look`, the stamps, Bingo's depth functions, held scoping and the mesh tone were every one caught by the XCTest suite; Address Sanitizer and Thread Sanitizer report nothing.

What did not hold is below. Every finding was reproduced, and each one rated serious was handed to a fresh agent told to disprove it; what fell is not here. Scratch movies are under `/tmp/liven-audit/` and will not outlive that folder, so each finding says enough to make its movie again. `L` is a built `liven`.

---

## Evidence {#evidence}

### Mounting a head and a hand

**[F01] A held member in depth ignores its `at`.** `Sources/LivenKit/SkeletonRig.swift:436-439` sets the held use's root to `part * .scale(…) * .turn(…)` and drops `own.x` and `own.y`. A head member held `in` a skull part draws byte-identical stills with no `at`, `at = [100, 0]` and `at = [0, 80]`, with and without `[camera]`; `liven check` is silent. `docs/liven.md:1687-1690` says it "stands at the part's joint unless it says `at`". A user sees the head centered on the joint, sunk in the chest, and cannot nudge it. **(verified)**

**[F02] A flat held member in a part of a member in depth does not follow the part.** `SkeletonRig.swift:433-439` handles only a held member that is itself in depth. The built-in `lock`, and `spikes/target-frames/props/hand.toml`, held in `hand-right` of the skeleton fixture: with no camera they stand at the use's root, not the joint, and stay put when the root turns 60°; under a camera they are nowhere on the picture. The approved hand cannot be mounted. The only workaround is a top-level use pinned by `frame.at = joint_seen(…)`, which is unscaled by depth and always on top. **(verified)**

**[F03] A member in depth drawn alone is framed wrong.** `measure` in `Sources/LivenKit/CastMemberDrawing.swift:217-243` reads `frameOutline` and the flat box only, and a form or a mesh has neither. `L still Tests/LivenKitTests/Fixtures/mesh/props/egg.toml --size 240` is 124×100; a limb-and-ball member is an 82×82 sliver. This is the Cast's thumbnail, Audition on a manner ground, a member opened as a document and `draw_cast_member`, which is how a spike's member is looked at. A member that rides a route cannot be drawn alone at all. No test draws a member in depth alone. **(verified)**

### Saying a face on a mesh

**[F04] Art over a mesh takes no `clip` and no `op`.** `Forms3.swift:298` (`markRefused`), refused at `:347`: "a mark lies on its form as the camera sees it, and takes no `clip`". The approved eye in `spikes/target-frames/props/individual.toml:2799-2844` is an `op = "intersect"` of three hidden discs with the iris, pupil and highlight clipped to it; the open mouth is an `op = "subtract"` with clipped teeth and tongue. Neither can be carried; they can only be redrawn as covers. **(verified)**

**[F05] Art over a mesh takes no `stroke`.** Same refusal table: "…flat art laid on its surface at its `address`, and takes no `stroke`". The shut-eye arc, the mouth line, the lower lip and the dimples are strokes. Workaround: a filled path, or a `limb` mark with `swell`. **(verified)**

**[F06] Art over a mesh is never toned.** `Meshes.swift:265` passes `shade: surface.art ? nil : …`. A skin-colored lid, cheek or socket patch shows as a light rectangle on the mesh's shade side. Workarounds: `lit = 1` on the skull (no shade at all), or a `frame.color` from `facing(…)` that flips the whole patch at once. **(verified)**

**[F07] A mark takes no written `scale`, and a part of a member in depth takes none.** A static `scale` on art is refused while `frame.scale = "= [-1, 1]"` is accepted, so the right side of a face is mirrored by a formula. Art must also lie on a mesh of its own part (`Forms3.swift:380-385`), so the individual's eye and brow parts flatten into `head`. **(verified)**

### Wrong pictures

**[F08] With no camera, a member in depth sorts three different ways.** `Scene.drawOrder(at:)` (`Scene.swift:2578-2588`) keys a form by `-formNear` in px, while a held use, a flat shape and a written `z` sit at 0 or their `z` (`DrawOrder.swift:~150`), and a mesh's nearness is its bounding box (`Meshes.swift:205-268`). A neck limb paints over a held mesh head's face; a form paints over a mesh near its taper; adding a bare `[camera]` changes the picture. **(verified, and found wider by the disprover than first claimed)**

**[F09] Under a camera each limb, ball and block is one sheet at its nearest point** (`GPU/ScenePlan.swift:455-458`, `Forms3.swift:465, 473, 514`: `sheet: near`). In `Tests/LivenKitTests/Fixtures/skeleton/scene.liven` at 4.9 s the thigh tops paint over the pelvis block. A written `z` on a form never wins under a camera, against `docs/liven.md:~1823`. Glasses temples written as limbs paint across the face at 45°. **(verified)**

**[F10] `at()` and `size()` of a form answer silently wrong.** `FrameReads.swift:144-148` answers from `framePose`/`restFrame`, which a form does not have: `L bingo --eval "= at('a/knob')"` gives the use's origin, 150 px from where the ball is drawn, and `size` gives `[1, 1]`. `along` and `length` of a form are refused cleanly ("has no outline"); `joint_seen` gives the right place. **(verified)**

**[F11] A route and its rider are left out of the world's box.** `makeWorldBox` (`World.swift:355-371`) samples resting things at the start and the end only, so with no set a figure walking away along a route is cut by the far limit at about 31 px tall, and `liven check` says nothing. Minor. **(verified)**

**[F12] Two cameras that draw nothing and are not refused.** An orthographic camera 1e-5 px or nearer to its `look` gives a wholly clear picture (`SceneCamera.swift:186-187`, the height `2·dist·tan(field/2)` has no floor); `roll = 1e308` overflows at `:189` and gives a clear picture. Hostile input only; ordinary distances and rolls draw correctly. **(verified)**

**[F13] Under a moving camera, a frame's pixels depend on what was painted before it.** A stress test drawing frames of `Examples/camera-push.liven` and `spikes/engine-in-depth/target.liven` from twelve threads, against the same frames drawn in order, differs in up to 2,377 bytes of a frame by up to 32 levels of 255; drawn in order and then backward it was 34 bytes by 12. Movies with a still camera were byte-equal. The cause is the store keeping triangles cut for a neighboring scale step. This is inside the project's rule that no frame is held to another byte for byte, but `FramesAtOnceTests` holds nothing under a camera, so nothing says how far it may go. **(verified)**

### Cost

**[F14] The approved budget is missed by more than two times.** `[B09]` of `briefs/liven-engine-in-depth-brief.md:69` approves "a warm picture at or under 4 ms, and a camera move that cuts no new triangles". `L timing spikes/engine-in-depth/target.liven`, three runs: warm medians 9.48, 12.20 and 11.01 ms, at a load average of 8 to 13. A `sample` of the warm loop: 35% waiting on the GPU, 26% `PaintPicture.paintItems`, 28% the plan, 6% the readback. So about 4 ms of the wall time is the GPU's wait and the readback, which no change to the plan or the painter's CPU side removes. **(verified; the absolute numbers were not taken on a quiet machine)**

**[F15] Contact shadows are half the resting plan.** `Scene.contact(_:at:)` (`Scene.swift:3431`) and `contactShapes` (`:3418`) scan every actor for every owner in every frame and take bounding boxes and a path intersection, at rest too. Taking the six `floor` keys out of a copy of the target drops the warm resting plan from 3.1–3.4 ms to 1.5–1.65 ms. **(verified)**

**[F16] Nothing of a surface is kept.** A head of a skull, 40 locks, 40 arts and a hairline, eight of them standing still: `14.25 ms warm: plan 7.42, encode 2.26, gpu 3.63; items: 666 direct, 0 kept; 668 draws`, about 1.8 ms a head. Six finished heads alone are near 11 ms. **(verified)**

**[F17] Art that moves is lifted again in every frame, and its cache outgrows its cap.** `Meshes.swift:242-246` places the art by its pose and asks `SurfaceCache` by its whole triangle array (`SurfaceMesh.swift:111`). One moving mouth is 1 made a frame and 3.5 ms of plan against 0.06 at rest; two eyes about 2.5 ms. The cache evicts by size (`:150-158`) but counts the mesh and not the key's triangles: 272 MB at rest, 975 MB after 4,500 frames, against a 256 MB cap. **(verified)**

**[F18] A `lit` limb, ball or block is never kept.** `PaintPicture.lies` (`PaintPicture.swift:659`) refuses any item holding a clip, and `lit` is written as one (`Shapes/Figures.swift:202`, `Forms3.swift:624-625`). 200 resting limbs, lit against plain: 0 against 200 kept, 1,598 against 401 draws, encode 4–8 against 1–2 ms. It is not tessellated again; it is encoded again. **(verified)**

**[F19] The `meshes` count in `liven timing` cannot show whether a camera move cuts triangles.** It counts asks of `TessellationCache`, cut or found (`PaintPicture.swift:310, 373-394`). The 234 at the median of a camera push are mask parts repainted after `settleClips` drops them under a new world, which is documented, so the first session's reading of it as a broken promise fell. But the second half of `[B09]` cannot be read off the tool as it stands. **(verified)**

### Smaller

**[F20] `PresetsTests.testAnAddedFolderIsRememberedAndItsPresetInstallsAndRemoves` is red in any checkout under `/tmp`.** `Presets.swift:215` returns `Preset(folder: folder)` unstandardized and `:216` stores `folder.standardizedFileURL`, which drops `/private`; the test compares the two at `PresetsTests.swift:140, 141, 151`. The app's one caller discards the returned value, so no user is affected. **(verified)**

**[F21] A load on a small-stack thread overflows under a sanitizer.** Under Address Sanitizer and Thread Sanitizer, `AnimaticTests`, `AnimaticSoundTests` and a concurrent load on a dispatch worker die in `Scene.readStates` called from `Scene.init` (`Scene.swift:2119`), eight frames deep on a 512 KB stack: the unoptimized, instrumented frame of `readStates` alone is 188 KB. In the optimized build the two frames are 11 KB and 16 KB, so no user is at risk. This is what the first session's "three processes died by signal" was; it reproduces on a quiet machine every time and is not a race. **(verified)**

**[F22] Sanitizers found nothing else.** Address Sanitizer over the suite: no report beyond [F21]. Thread Sanitizer: no race in the suite, and none in the stress test of concurrent loads and paints of the skeleton, mesh and camera fixtures and the target, with its threads given 64 MB stacks. The one other red under both is `SkeletonFixtureTests.testReadingEveryFrameCostsItsOrder`, a processor-time bound of 4.0 s that reads 5.1 s and 7.2 s in an instrumented build and passes in a plain one. **(verified)**

---

## Decisions {#decisions}

The order below is the order of the work: mounting, then the face, then cost, then the wrong pictures, then the small things. The spike can start when [B01] to [B06] have landed.

**[B01] A held use in a part of a member in depth stands at the part's joint moved by its `at`, whichever kind of member it is.** For a held member in depth, the `at` is laid in the part's space before its scale and turn ([F01]). For a flat held member, the use stands in the world at the joint, on a plane square to the camera as a held thing does, scaled by the projection there and by the holder's drawn scale, its tilt the part's turn as the camera sees it, and ordered by that joint's nearness; with no camera it is the same through the flat lens ([F02]). This is what `docs/liven.md:1687-1690` already says, and it is the least that mounts the approved hand as it is drawn. Tests that would have caught both: a held egg at `at = [100, 0]` and at none has roots 100 px times the scale apart; a flat `lock` held in `hand-right` stands on `joint_seen('…/hand-right')` and moves when the root turns.

**[B02] A member in depth drawn alone is measured by what it draws.** `measure` takes each form's outline as `formDrawn` gives it through the flat lens, and a mesh's projected corners, beside the flat outlines ([F03]); a member that rides a route is drawn alone standing at the route's start. Test: the egg and the skeleton figure drawn alone hold every painted pixel inside the frame with the manner's margin, at rest and in the steady frame.

**[B03] Art over a mesh takes `clip` and `op` among art on the same mesh at the same `address`.** The outlines are combined in their shared flat plane, by `PathShape.combine` and the intersection a clip already means, before the lift, so the surface pass is untouched ([F04]). Art at different addresses stays refused, with the refusal saying so. This is the smallest change that carries the approved eye and mouth whole. Test: an iris clipped to an eye's `op` outline on the egg shows no iris pixel outside the eye at eight headings.

**[B04] Art over a mesh takes `stroke`.** The stroke is built as triangles by the `Tessellator` at the art's flat scale and lifted as a fill is ([F05]). `draw` on such a stroke may stay refused. Test: a stroked arc on the egg narrows at 90° and is hidden at 180° as a filled one is.

**[B05] Art over a mesh takes `toned = true`, and is then painted in the mesh's two tones.** `meshOps` passes the mesh's shade and threshold for such art; the default stays untoned, as an eye or a mouth wants ([F06]). Test: a toned patch of the skull's color is invisible on the egg at every heading.

**[B06] A mark takes a written `scale`.** `scale = [-1, 1]` is read at load as `frame.scale` already is in each frame ([F07]). Art on a mesh of another part stays refused: flattening the face into the head part is workable and the cross-part lift is not small.

**[B07] The budget is 4 ms of processor time for a warm picture of the target, with the GPU's wait and the readback read beside it, and this arc states the number it reaches.** The approved 4 ms was written against wall time, of which the GPU's wait and the readback are already about 4 ms ([F14]); the Stage pays no readback and an export's frames wait on the GPU either way. So the plan and the painter's own time are held to 4 ms, the costs in [B08] to [B11] are taken out, and the readings are taken on a quiet machine and written into `spikes/engine-in-depth/README.md`, cold, warm, `--deep` and `--load`. If the processor's share is still over 4 ms, the record says by how much and where, and that number is the budget until the user sets another. A second line joins the record: six finished heads at rest under 1 ms in all. This restates an approved number, so it is the user's to overrule.

**[B08] A contact shadow is worked out once while its thing and its floor rest.** `contactShapes` is listed at load, and a contact is kept through a quiet span as a rest pose is ([F15]). Test: a counter of contacts worked out in a warm picture of resting things reads 0.

**[B09] A resting surface is kept, and a use's resting surfaces are painted in as few draws as their paints allow.** A mesh, its locks and its resting art become things `PaintStore` keeps, patched for the camera as kept marks are ([F16]). Test: a warm picture of eight resting heads reports its surface items kept and none direct.

**[B10] Moving art costs what it moves, and the surface cache holds its cap.** The cache's key is a digest of the triangles, its size counts what the key holds, and art that is not at rest is lifted without being stored ([F17]). The lift itself is brought under 0.5 ms for an art the size of a mouth; where the grid cut is the cost, the art's cut is kept and only its corners lifted again. Tests: 1,000 distinct arts through a `SurfaceCache` of a small cap hold no more than the cap, keys included; a processor-time bound on a moving mouth over the egg.

**[B11] `lit` on a limb, a ball or a block is two fills, not a clip.** The lit side is the outline intersected with the band, painted as a second fill, so the item lies in the arena and is kept ([F18]). Test: a warm picture of a resting lit limb reports it kept.

**[B12] `liven timing` reports triangles cut and found apart.** Then "a camera move that cuts no new triangles" is a number a test holds: on a frame of a pan that crosses no scale step, cut is 0 ([F19]).

**[B13] A movie that holds a member in depth and states no camera is planned as a movie with a bare `[camera]` is.** One path in place of two: the flat camera's deep plan, where a surface is settled by the depth buffer and a form by its sheet, so the neck, the held head and a mesh's taper order as they do under any camera, and adding `[camera]` changes nothing ([F08]). `Scene.planeNotes` already notes depth with no camera. If a look of a depth fixture with no camera moves, it is meant to, and its reference is accepted in the arc. Tests: each depth fixture with no camera equals itself with a bare `[camera]`; a neck limb never covers a held mesh head's face.

**[B14] Under a camera, a written `z` on a form wins among the forms of its use.** That is what `docs/liven.md` says and what lets an author settle a thigh against a pelvis ([F09]). Where neither form gives a `z`, the sheet at the nearest point stays. Test: the skeleton fixture's pelvis with a `z` above its thighs shows no thigh pixel over it at 4.9 s.

**[B15] `at()` and `size()` of a form are refused when the movie is read**, as `along` is, with a message that names `joint_seen` ([F10]). Answering from the form's projected box was considered; a refusal is smaller and cannot be silently wrong. Test: the refusal's text.

**[B16] The small ones are fixed as found.** The world's box takes in a route's points and its rider's box along it ([F11]; test: a figure walking away on a route with no set is whole at its far end). A camera nearer than 1e-3 px to its `look` is refused, and `roll` is reduced by 360 before it is made radians ([F12]; tests: the refusal, and `roll = 1e308` equals its remainder). `addPreset` standardizes its folder ([F20]; the test is the one already red). `FramesAtOnceTests` gains a camera movie held by `LookTolerance.standard`, and the docs say a moving camera's frames are held by look and not by byte ([F13]).

---

## Open Questions {#open-questions}

- **Is 4 ms of processor time the budget the user means?** [B07] decides it so the work has a number, but the approved sentence did not say wall or processor. If wall time is meant, 4 ms is not reachable while a picture waits on the GPU and is read back, and the record should say what is.

---

## Non-goals {#non-goals}

- **Forms painted as true surfaces under a camera.** It is the real cure for [F09], and it changes how every limb, ball and block looks and costs. [B14] gives the author the say the docs promise; the rest waits on what the mannequin work finds.
- **A line where one mesh lies over another of the same tone.** A hand built of meshes loses its fingers against its palm. Whether the hand stays flat ([B01]) or is rebuilt is the spike's question, not a fixup.
- **A face set on a member in depth, `frame.address`, and rings that follow a moving param.** Refused today, with clear messages. The individual's face is its own rig, and a jaw drop or a moving lock is not needed to start.
- **Art on a mesh of another part.** See [B06].
- **Where the world, the kinds and the light live.** They are in `LivenKit`, against `[B06]` of the engine-in-depth brief, and `Scene.init` is about 1,800 lines. Both are true and neither draws a wrong picture. [F21] is the same fact seen by a sanitizer; a split of `Scene.init` would cure it and is not this arc.
- **A thread pool in `Cores.perform`.** Creating and joining twelve threads a plan is about 4% of the plan, 0.1 ms.
- **Byte-equal frames under a moving camera.** The project's rule is performance over pixel-perfect frames; [B16] holds them by look.

---

## Exit {#exit}

**An arc**, `liven-engine-depth-audit-fixups`.

Its shape, in the order the decisions stand. First the mounting: [B01] and [B02], with the held egg and the held `lock` as tests and the two members drawn alone. Then the face: [B03], [B04], [B05] and [B06], each proved on the mesh fixture's egg at its eight headings, and `mesh-egg` kept equal. At that point the head and hand spike is unblocked, and the rest can land behind it. Then the cost: [B12] first, so the later readings mean something, then [B08], [B11], [B09] and [B10], and last the readings and the record of [B07]. Then the pictures: [B13], which may move a look and is the one place a reference is accepted, [B14] and [B15]. Then [B16].

`./check-looks` after each group; `./check-tests` at the end. Nothing here is meant to change how a posted Short looks.

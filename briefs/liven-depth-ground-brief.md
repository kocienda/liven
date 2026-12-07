<!-- tug-brief: ecf0c4a8 -->
# The ground: a shadow under everything in depth, and a camera that follows

**Purpose:** A figure built in depth walks through a set and casts no shadow at all, so it floats; and the camera that watches it can move only along a path written ahead of time, because a camera's formula may read no thing. This brief puts a true shadow on the floor under every form and mesh, and lets a camera read where a thing stands so it can follow.

---

## Purpose {#purpose}

This is the third of five arcs of quick wins for the engine in depth (`notes/liven-method.md`, "Quick wins for the engine in depth (2026-12-07)"), under the user's terms for all of them: "I don't want to re-architect anything", simple additions that "improve the quality of the animations that we're able to make, and really push on this interesting 2D+3D mix that we've established."

The sketch gave Ground two items:

- **Item 5, planar shadows.** "Each form and mesh drawn again, flattened onto its floor's plane, in the floor's shade, so everything in a set casts a shadow without a named caster and receiver."
- **Item 4, a camera that follows.** "A camera formula may read a thing's place, so a shot can track a walker. Today `[camera.frame]` reads no thing. The risk is ordering, since some things read the camera."

The notes marked both as the least certain of the nine, because the camera's formulas and the plan's walk had only been skimmed. They have now been read, and the findings below replace the sketch's guesses.

Like every arc of the five, this one ends on a demo reel, on the user's word: "In these upcoming changes I want to see, much more clearly what we're doing, what we're changing and seeing the benefits that hopefully we're bringing."

---

## Evidence {#evidence}

### Shadows

**[F01] A member in depth casts no shadow of any kind today.** A form casts the style's shadow only on a panel; under a scene's light that shadow is off. A mesh never casts it: `planned(of:)` in `Sources/LivenKit/GPU/ScenePlan.swift` says "A mesh casts none of the style's shadow". And `floor` on a use of a member in depth is refused when the movie is read: "a use of a member in depth takes no `floor`: a contact shadow under forms is not drawn yet" (`Scene.checkForm` in `Sources/LivenKit/Forms3.swift`). `floor` is also among `formRefused` on a form itself. **(verified)**

**[F02] The key, the color and the place a planar shadow needs already exist for the contact shadow.** `floor = "<id>"` on a shape, a group or a use names the shape it stands on; `Scene.floorShape` (`Scene.swift`, about line 1946) refuses a floor under no `[light]`, one with no outline and one not painted in one flat color, and keeps the floor's shade as the owner's `contactInk`. The plan lays the shadow as one item of its own, `FramePlan.Source.contact`, placed by the floor's standing and saying the floor's plane (`addShapes`, about line 511), so the painter draws it on the floor in listed order, after the floor. `ContactKeep` keeps it once the thing and its floor have stopped. **(verified)**

**[F03] A form is an outline worked out through a lens, so a second lens gives its shadow.** `Scene.formDrawn` (`Forms3.swift`) takes each form's points in the world and asks a `FormLens` where each falls (`seen(_:)` gives a point, the scale there and a distance). A limb is drawn from its two ends, a ball from its center and radius, a block as the hull of its eight corners. Nothing in it needs the lens to be a camera's. **(verified)**

**[F04] A mesh is a `SurfaceMesh` set down by one transform, apart from the transform its normals use.** `meshDrawn` (`Meshes.swift`) gives `solid`, the part's world, which the plan makes the item's place, and `SurfacePaint.toWorld`, by which the normals reach the world. `SurfacePaint` made with no shade paints one flat color. So the same mesh, placed by a transform that slides it along the light onto the floor, is its shadow, with no new geometry and nothing new uploaded. **(verified that the two transforms are separate; not verified that the painter is content with a place that is flat or nearly so, see [B05])**

**[F05] The geometry of sliding along the light onto another plane is already written, for flat things.** `Scene.carried(from:onto:light:center:at:)` (`World.swift`) takes a caster's points into the world, moves each along the light until it meets the receiver's plane, and returns them in the receiver's own coordinates. A cast shade uses it today. **(verified)**

**[F06] The default light is nearly level, so an honest projection would throw very long shadows.** `SceneLight.defaultFrom` is `[-0.3, 0.15, 0.8]`, made unit: about 10° above the floor, coming from the viewer's side. A thing's shadow along it is about 5.7 times as long as the thing is tall. The box-set examples and the walking fixture state `[light]` with a `sky` and no `from`, so they take this default. It was chosen for shading flat panels, not for casting. **(verified by reading; the length is arithmetic)**

**[F07] The shadow of a thing in depth does not depend on the camera.** It is worked from the use's joints and the light, both in the world. So unlike a form's outline, which is planned afresh whenever the camera moves, a resting use's shadow can be kept while the camera moves around it. **(inferred from [F03] and [F05]; nothing measured)**

### The camera

**[F08] A camera's formula is refused any read of a thing, in two places.** `CameraTrack.read` (`Sources/LivenKit/SceneCamera.swift`) throws when a formula `readsThings` or `callsReaders`: "a camera's formula reads the time and the movie's own values, never a thing". And `CameraTrack.values(at:)` works each formula out with a read that always throws. **(verified)**

**[F09] The camera is read before any thing exists.** `Scene.init` reads the camera's tracks at about line 749 of `Scene.swift`, before the templates and the uses are built, and `CameraTrack.read` works every formula out strictly at rest and at both ends of each move then. A formula that reads a thing cannot be checked there. **(verified)**

**[F10] The ordering risk is real and is one line: a walker's skeleton asks for the camera.** `Scene.skeleton(of:at:)` sets its root by `toWorld(.group(rig.use), at: t)` (`SkeletonRig.swift`, line 526). `toWorld` calls `camera(at: t)`, which works the camera's formulas out. So a camera formula that read `joint('walker')` would ask for the skeleton, which asks for the camera, without end. For a use that stands as a card the answer does not depend on the camera at all: only a billboard and a held thing turn with it. **(verified)**

**[F11] Three more readers ask for the camera only to learn whether there is one.** `lightFrom`, `restingWorld` and `onePlane` in `World.swift` each test `camera(at: t) != nil`. Each is on a path a thing's pose or outline can take (a lit limb, a contact shadow, a cast shade), and each would work the camera's formulas out to answer a yes-or-no question whose answer is fixed when the movie is read. **(verified)**

**[F12] Three things genuinely read the camera's values inside a pose or an outline.** `joint_seen`, through `formLens(at:)` (`SkeletonRig.swift`, line 725); a cast shade whose caster and receiver stand on different planes, through `carried` and `toWorld` (`Scene.swift`, about line 2985); and a flat use held in a part of a member in depth, through `heldFlatWorld`. A camera that read one of these would be a true loop, not an accident of the code. **(verified by grep of every caller of `camera(at:)`, `formLens(at:)`, `toWorld` and `seen`; a caller reached only through another name would have been missed)**

**[F13] A member in depth already says where it is in the world, and a flat thing does not.** `joint('<use>')` and `joint('<use>/<part>')` give a point in depth, `[x, y, z]` (`Scene.jointValue`). The flat readers `at`, `size` and `tilt` answer in the reader's own flat space, and `at` of a form is refused. Nothing gives the world's place of a billboard or a card, which is what a camera's `look` takes. The point a billboard stands at, `q` in `Scene.own` (`World.swift`), does not depend on the camera; only its turn about that point does. **(verified)**

**[F14] A camera with a formula that is not still stirs its whole stretch.** `Scene.cameraStirs` gives nil, the whole movie, for a movie's camera with such a formula, and every form stirs wherever the camera does (`ChangeSpans.swift`, `actStirs`). So a following camera written naively would leave a movie with no quiet span, even after its walker stops. **(verified)**

**[F15] A loop of reads is already found and refused when the movie is read.** `Scene.checkReads` builds `frameReadEdges`, each thing to the things its formulas read, joined by `rigReadEdges` for a use's reaches and looks, and refuses a loop with its chain named. The camera is not a node of it. **(verified that the mechanism exists; its code was not read line by line)**

### The reel

**[F16] One picture has one camera.** A camera is the movie's or a shot's (`SceneCamera.read`), never a group's. So the reel format's Before and After side by side in one picture, which the Light brief settled ([B10] there), cannot show two cameras, nor the same room seen twice from one eye. Lens met this and used pairs of stills, which cannot show motion. **(verified)**

**[F17] The reel's cast has no member in depth that walks.** `reels/props/` holds the egg, the two vases, the room and the bulb. The mannequin, `props/skeleton-figure.toml`, and its route are a test's fixture under `Tests/LivenKitTests/Fixtures/skeleton/`, and a reel reads no test fixture (`CLAUDE.md`, `reels/`). **(verified)**

---

## Decisions {#decisions}

### Shadows

**[B01] `floor` on a use of a member in depth draws its true shadow on that floor.** The refusal of [F01] is lifted and the key means for a member in depth what it has always meant: this thing stands on that shape. One key on the use covers every form and every mesh of it, the locks grown from its meshes among them, and what a held use in depth holds. It is the sketch's "without a named caster and receiver" in the form the language already has: the receiver is named once, on the thing, and no caster is named at all. `floorShape`'s refusals stand as they are [F02].

**[B02] The shadow is each form and mesh slid along the light onto the floor's plane, painted in the floor's shade, cut to the floor's outline.** It is drawn on the floor's plane, after the floor and before anything standing on it, at the use's opacity. It is one opaque color, the same `contactInk` a contact shadow takes, so where the shadows of two limbs, or of two figures on one floor, overlap they read as one with no further rule: this is Lens's "darkens once" met for free. A shadow never climbs a wall and never falls on another thing [see Non-goals].

**[B03] A form's shadow is its outline through a second lens.** The shadow lens takes a point of the world to where the light lays it on the floor, in the floor's own coordinates [F03], [F05]. A limb keeps its widths. A ball is drawn as the ellipse a sphere's shadow is, stretched along the light's lean. A block is the hull of its eight corners laid down, which is exact. Each is an ordinary fill, laid as the contact shadow's item is [F02].

**[B04] A mesh's shadow is the mesh itself, set down by a transform that slides it onto the floor, in one flat color.** No silhouette is worked out on the CPU, nothing new is cut or uploaded, and a resting mesh's shadow costs one more draw of what the painter already holds [F04]. It stands a quarter px over the floor along the floor's normal, as art stands over its mesh, so the depth buffer never has to choose between the two. It is cut to the floor's outline by the item's clip.

**[B05] The sliding transform is nearly flat, not flat.** A transform that lays every point exactly on a plane has no inverse, and the plan inverts places in a few spots. So the mesh is squeezed along the light to a thousandth of its depth rather than to nothing, which is the same picture and keeps every transform whole. If the painter proves content with the exact one the arc may use it; the brief does not rest on that.

**[B06] The light never casts from lower than 45° over the floor.** The shadow follows the light's own compass direction across the floor, but its rise is taken as no less than 45°, so no shadow is longer than its thing is tall. The default light of [F06] would otherwise run every shadow to the back wall. A `[light] from` that stands higher than 45° is honored exactly. The limit is one constant, tuned on the reel.

**[B07] A resting use's shadow is kept; a moving one is worked out in each picture.** It follows `ContactKeep`'s rule: once the use and its floor have stopped it is worked out once. Because it does not read the camera [F07], it stays kept while the camera moves, which a form's own outline cannot.

**[B08] Flat things keep the contact shadow they have.** `floor` on a flat shape, group or use draws the ellipse as before. A billboard's cut-out laid on the floor would be a cardboard figure's shadow, and whether that is wanted is a question of the look, not of the engine.

### The camera

**[B09] A camera's formula may read where a thing stands in the world.** The refusal of [F08] is lifted for the readers that answer in the world: `joint`, `joint_turn` and `joint_frame` of a use or a part, the route readers, and the new `world` of [B10]. The flat readers stay refused to a camera, with a refusal that names the one to use: `at('x')` is a point on a thing's own plane and says nothing of its depth.

**[B10] A new reader, `world('<name>')`, gives the point in depth where a flat thing's `at` stands.** It is `[x, y, z]` in the world's axes, y up: the frame's own point on z = 0 for a thing on the picture plane, and for a card, a billboard or a held thing the point its standing puts its `at`, which no camera changes [F13]. Any formula may call it, not the camera's alone, so a reach or a look can aim at a billboard too. Of a use in depth it gives what `joint` gives.

**[B11] Whether a movie has a camera is answered without working out any formula.** `lightFrom`, `restingWorld`, `onePlane` and the skeleton's root ask a fixed fact [F11], so they ask it of what was written. And a use that stands as a card takes its root from its standing with no camera in hand [F10]. After this, the place of a walker depends on the camera only where it truly does.

**[B12] A true loop is refused when the movie is read, with its chain named.** The camera becomes a node of the reads the load already checks [F15]: it reads what its formulas name, and a thing reads it where it calls `joint_seen`, is a cast shade across planes, is held flat, or stands as a billboard or a held thing and is asked for its joints [F12]. A camera that follows something whose place needs the camera is refused in words that say which thing and why. While a camera's formulas are being worked out in a draw, a read of the camera that slips through gives the camera as its moves alone leave it, so a picture is drawn and nothing recurses.

**[B13] A formula that reads a thing is checked after the things are built.** The strict check of [F09] stays where it is for a formula that reads none. One that reads a thing is checked in the load's sweep, at every frame of its camera's stretch, as a use's reaches and looks are (`Scene.sweepSkeletons`), refused with its moment where it fails, gives the wrong kind, or brings the camera to where it looks.

**[B14] A following camera stirs where what it follows stirs.** A formula that reads things and not the time stirs its camera over the stirs of what it reads, not the whole stretch [F14]. So when the walker stops the camera stops, the quiet spans return, and the painter keeps what has stopped.

**[B15] A camera's values are worked out once for each time in a pass.** `camera(at:)` is asked many times in one picture, and its formulas now cost a skeleton. Its values are kept in the pass's `PoseMemo` by time.

**[B16] `focus` follows by the same read.** `[camera.frame] focus` may read a thing as `at` and `look` may. With Lens's aperture this is a focus that stays on a walker as it comes toward the camera, and it needs nothing more than [B09].

### Both

**[B17] No picture that exists changes.** `floor` on a member in depth and a thing read by a camera are both refused today, so no movie that loads writes either. [B11] changes how a fact is asked and not its answer. `./check-looks` stays green with nothing accepted but the reel's own new look, and a look that moves is a bug in this arc.

### The reel

**[B18] A passage whose two halves need two cameras, or one room seen twice, is two shots back to back.** The Before shot and then the After shot, each the whole frame with its label, the same action played twice [F16]. This amends the reel format for such passages only; a passage that one picture can hold stays side by side. The sheet `Scripts/make-reel.sh` writes already lays shots two to a row, so on the sheet the pair still stands side by side.

**[B19] The reel's cast gains the mannequin, copied.** `reels/props/figure.toml` is a copy of the fixture's `skeleton-figure.toml`, and the reel's movie writes its own route in the room, as the fixture's scene does [F17]. Nothing is redrawn.

**[B20] The Ground reel is `reels/ground.liven`, four passages, each a Before shot and an After shot.**

1. **A shadow under a walker.** The mannequin walks its route in the room, seen wide. Before: no `floor`, and it floats. After: `floor` written, and its shadow walks with it, its legs' shadows crossing.
2. **Everything in the room casts.** The egg, turning, with its locks, and the two vases stand in the room as the mannequin walks between them. Before: none has a floor. After: each has, and where the walker's shadow crosses a vase's the floor darkens once.
3. **A camera that follows.** The same walk. Before: the room's fixed wide view, the walker shrinking into the back. After: the camera's `look` reads the walker and its `at` keeps a set distance from it, so the room turns around a walker held in the frame.
4. **A focus that follows.** The walker comes from the back mark toward the camera past the vases, with an aperture open. Before: focus fixed on the back, and the walker blurs as it comes. After: `frame.focus` reads the walker, which stays sharp while the room behind it softens.

One frame of the After shot of passage 3 is the look `reel-ground` in `Looks/looks.toml`.

---

## Open Questions {#open-questions}

- **Is 45° the right least rise for a shadow, and should the manner say so?** [B06] picks it so no shadow outruns its thing. A lower limit gives longer, more dramatic shadows and more of them lost behind the back wall. It can be judged only on the reel, and it is one constant. If the user wants shadows that follow the written light exactly, the other way out is to change nothing in the engine and have a set's movie write a higher `[light] from`.
- **Does a limb's shadow need its true widths?** [B03] keeps a limb's widths as drawn, though a limb lying along the light casts a longer and no wider shadow than one across it. At 45° and above the flaw is small. If the reel shows fat or thin legs' shadows, the fix is in the shadow lens's scale and stays inside this arc.
- **Does the painter take a mesh item with a clip?** [B04] cuts a mesh's shadow to the floor's outline by the item's clip. The surface's draw takes a stencil value (`PaintPicture.encode`), which suggests it honors one, but no mesh is clipped today and this was not traced. If it does not, the shadow of a mesh is cut where the room's walls hide it and runs past the floor's open front edge, and the arc either teaches the surface draw the clip or holds the reel's meshes back from that edge and says so.

---

## Non-goals {#non-goals}

- **Shadows on walls, or on other things.** A shadow lies on the one floor its thing names. Bending it up a wall or across a vase is shadow mapping, which is a new pass over the whole scene and the re-architecture the user ruled out.
- **Soft or blurred planar shadows.** The shadow is hard-edged, as Neomod's are. Lens's focus softens a far one with everything else at its distance, and that is all.
- **A shadow that fades with height.** A foot lifted high casts as dark a shadow as one planted. The contact ellipse does not fade either.
- **A cut-out shadow for flat things.** [B08]. A billboard keeps its ellipse until the user has seen a member in depth's shadow beside it and asks.
- **A set that names its floor for everyone in it.** A `floor` key on each use is one word and reads plainly. A set-wide default would save that word and add a rule about which things it reaches; it can come later if writing `floor` proves a chore.
- **A `follow` key or a built-in tracking behavior.** A camera follows by a formula, as everything in Liven moves by one. The reel's formulas are the worked example; a named shorthand waits until the same three lines have been written a few times.
- **A camera that reads a thing's flat place.** [B09]. `at`, `size` and `tilt` stay refused to a camera, since each answers on a plane the camera is not on.
- **A camera inside a group, or two cameras in one picture.** [F16]. The reel works around it [B18]; the engine keeps one eye a picture.
- **Smoothing or lag on a follow.** `ago` already reads a formula as of an earlier moment, so a camera that trails its walker is a formula today once [B09] lands. Nothing is added for it.

---

## Exit {#exit}

**An arc, `liven-depth-ground`.** Its work in the order it would land:

1. The camera's ground first, since it changes no picture and the rest of the camera work stands on it: whether a movie has a camera asked of what was written, and a card's skeleton rooted with no camera in hand [B11], held by `./check-looks` and the skeleton fixture's tests.
2. `world('<name>')` as a reader any formula may call [B10], with tests by numbers for a thing on the picture plane, a card, and a billboard under two cameras.
3. The camera's reads: the refusal lifted for the world's readers [B09], the camera as a node of the load's read check with its loop refusals [B12], the strict check moved into the sweep for a formula that reads a thing [B13], its stirs [B14] and its values kept a pass [B15]. Tests: a camera that follows a walker and one that follows a billboard, each loop of [F12] refused with its chain, and a movie whose walker stops having a quiet span after it.
4. The shadow of a form: `floor` taken on a use of a member in depth [B01], the shadow lens and the three forms' outlines [B03], the least rise [B06], laid and cut on the floor [B02], kept at rest [B07].
5. The shadow of a mesh: the sliding transform [B04], [B05], its lift over the floor and its clip, settling the third open question.
6. The reel: `reels/props/figure.toml` [B19], `reels/ground.liven` in before-and-after shots [B18], [B20], and its look.
7. The documents: `docs/liven.md` on `floor` for a member in depth, on `world` and on what a camera's formula may read; `docs/neomod.md`'s known gaps, with its style folder's `manner.md` kept equal; `CLAUDE.md`'s layout, `reels/` among it; and an example, the walk in depth followed.

It ends by rendering the reel with `just reel ground` and reporting the reel's two paths, `reels/out/ground.mp4` and `reels/out/ground.png`, with one sentence for each passage saying what to look at, and the least rise it settled on.

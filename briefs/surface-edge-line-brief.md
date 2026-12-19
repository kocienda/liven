<!-- tug-brief: 11eaadef -->
# The engine's edge line

**Purpose:** A member in depth has no way to draw a line where one of its surfaces ends in front of another, or where two cross, so a jaw and a neck of one tone run together. The spike `spikes/turning-views` faked the line twice and neither fake can draw it at the profile.

---

## Purpose {#purpose}

The user's review of round 5 of `spikes/turning-views`, looking at the turned Lincoln: something must set the jawline off the neck where both are one tone, a line between areas of the same tone. Round 5's review approved the faked line at the three-quarter views, "in weight and color", and set the real thing apart: "The engine's edge line, painted from the picture's depth and surfaces so it holds at the profile and in motion, is its own piece of work, apart from this spike." The review of round 6 found it had not been made: "it should if we need it!", and "let's do that work."

What is wanted, in the notes' words (`spikes/turning-views/notes.md`, round 5, "Needs the engine"): "A line painted where one surface ends in front of another, or where two cross, when the two sides are the same tone or always, at a width and color the member gives. It is found in the painted picture, from the step in depth or the change of surface from one pixel to the next, so it holds at every view, under a perspective camera and in motion, and needs no spin handed in."

The picture the user marked is the profile, where the neck comes out of the head's side. That is the case this work is judged by.

---

## Evidence {#evidence}

**[F01] Both fakes draw a rim behind an outline, and a rim cannot find a crossing.** Round 5 lofted the skull again 0.35 px larger in one dark tone and stood it 2 px behind the skull along the line of sight, with the spin handed in as a param `view`. Round 6 replaced that with a second use of the whole head that hides everything but the rim (`rim_only = 1`), set behind the first by the use's `depth` and given the same `frame.turn`; round 7 moved every sheet to it and deleted `view`. Either draws the jaw over the neck at 45° and 67.5°. At the profile either draws nothing: there the head does not end in an outline over the neck, the two surfaces cross, and nothing stands behind an outline. Read from `scratch/turning-r7/ring.png` and the notes' rounds 5, 6 and 7. **(verified)**

**[F02] The fakes draw a line nobody asked for.** The rim also shows round the far cheek against the ground (notes, round 5, item 4). A line wanted between two surfaces of a member is not a line wanted round the member. **(verified)**

**[F03] The fakes cost a second head.** Round 6's fake is two uses of one member for one head, each loaded and turned; round 5's doubled the skull's mesh and worked only on an orthographic sheet turned about the upright. **(verified)**

**[F04] The main pass has a depth for every pixel and throws it away.** `PaintPicture.paintMain` paints into `targets.color` (`rgba8Unorm`) with `depth32Float_stencil8` (`MetalPainter.depthStencilFormat`), the depth cleared to 0 and compared greater-or-equal. The depth's store action is `.dontCare` unless the picture is blurred about a focus, in which case it is stored into memory of its own (`MetalPainter.Focusing`) and read after the pass. **(verified, read in `Sources/LivenEngine/PaintPicture.swift` and `MetalPainter.swift`)**

**[F05] There is already a pass after the main pass that reads the kept depth.** `PaintPicture.blur` runs `focus_distance_fragment`, which reads the multisampled depth (`depth2d_ms`) and turns it into each pixel's distance from the camera by the camera's `near`, `far` and whether it is orthographic (`PaintFocus`), then `focus_fragment` over the reduced picture. So the painter can already read a picture's depth as a true distance under either lens. **(verified, `Sources/LivenEngine/Shaders.swift`)**

**[F06] There is already a second color attachment made only when a picture needs it.** A picture with a soft shadow paints the shadows' amount into `colorAttachments[1]` through pipelines of their own (`MetalPainter.Shaded`), the texture made "the first time a picture of the size holds a soft shadow" (`Targets.shade`). A picture with none pays nothing for it. **(verified)**

**[F07] A picture is painted at twice its pixels a side under four samples and reduced by a box.** `MetalPainter.supersample` is 2 and `multisample` 4; `PaintPicture.reduce` brings the resolved target down to the picture. Anything drawn into the supersampled picture before the reduce is smoothed by it. **(verified)**

**[F08] Nothing in the picture says which surface a pixel is.** A surface is painted from its `PaintSurfaceRow` (place, normals, light, tones, pattern, press, cut and the rest) into the one color; after the pass a pixel is a color and a depth. Two surfaces of one tone that cross at one depth leave no trace of where one ends, which is exactly the profile's jaw and neck. **(verified)**

**[F09] Art is painted where its host is nearest and writes no depth.** `SurfacePaint.art` and `host`: art is drawn over its host through the stencil's `hostBit`, at the host's depth. So for the purpose of "which surface is this pixel", art is its host. **(verified, `Sources/LivenEngine/SurfaceMesh.swift` and `PaintPicture.encodeHost`)**

**[F10] A movie that holds a member in depth always has a camera.** `Scene.impliedCamera` is true where a scene has a rig and states no camera, so such a movie's plan is deep. The flat path for surfaces is still in the painter: `PaintPicture.settleBands` gives each band of surfaces (`SurfacePaint.band`) a share of the depth range, a later band over every earlier one, and scales each band's own depths into its share (`PaintSurfaceRow.depthScale` and `depthOffset`). I did not find which plans, if any, still reach it with a surface. **(the first sentence verified; the last is the gap)**

**[F11] `edge` is taken.** A shell's and a relief's `edge` is `"wall"`, `"round"` or `"taper"` (`Shells.swift`, `Reliefs.swift`), and the paint key `edge = true` is Tooled's light edge. The spike's head uses `edge` as a param of its own for the fake's width. **(verified)**

**[F12] What a frame costs today.** The Lincoln movie at 1400 × 1900: a frame painted before, 9 to 20 ms, of which the GPU is 4 to 15 ms (`liven timing spikes/turning-views/lincoln-moves.liven`, round 7). The picture is 2800 × 3800 under four samples while it is painted. **(verified)**

---

## Decisions {#decisions}

**[B01] The line is found in the picture, after the main pass, and no member tells the painter where it is.** The painter keeps two things a pixel: its depth, and which surface it is. A line is drawn where neighboring pixels are different surfaces. This is what [F01] and [F08] ask for: a crossing has no outline to stand a rim behind, and no step in depth, so only the change of surface finds it. It holds at any turn, any pitch, under either lens and in every frame, because it reads the frame as painted and nothing else.

**[B02] Which surface a pixel is, is a second attachment of the main pass, made only for a picture that draws a line.** As the shadows' amount is ([F06]). A surface's draw writes a number for its mesh; a number of 0 is no surface. Art writes nothing there, so a pixel of art is its host ([F09]). A flat mark painted over a surface writes 0, so a line is never drawn through a thing that stands in front of it. A picture in which no surface asks for a line makes no attachment, keeps no depth and runs no pass: it is painted as it is today, and every look that has no line is unchanged.

**[B03] The step in depth says which kind of boundary it is.** Read as true distance, as the focus reads it ([F05]), so one threshold in px of the world serves both lenses.

- **One surface ends in front of another** (the distance steps): the line belongs to the nearer surface and is drawn outside its outline, over the farther one, its whole width. This is the rim the user approved at three-quarters ([F01]), the jaw's line lying on the neck.
- **Two surfaces cross** (no step): the line is centered on the crossing, half its width on each side.

**[B04] A mesh asks for the line with one key, `edge_line`, and only a mesh that asks draws one.** `edge_line = { width = 0.35, color = "<a color>", where = "same-tone" }`. `width` is in px of the member and scales with its use, as `rim` and `hollow` do. `color` is a role or a hex, or left out for the mesh's own deepest tone. `where` is `"same-tone"` (the default: only where the picture's color just either side of the boundary is the same within a small tolerance) or `"always"`. At a step the nearer surface's key decides; at a crossing either surface's does, and where both ask, the wider. The name is `edge_line` because `edge` is taken three times over ([F11]). Asking per mesh is what keeps the hairline, the beard's edge and the nose from being ruled round: on the spike's head only the skull asks.

**[B05] No line against the ground unless asked.** By default a line is drawn only where the thing on the other side is another surface of the same use. `edge_line`'s `outline = true` draws it against anything, the ground included. The default is the answer to [F02].

**[B06] The line is drawn into the supersampled picture before it is reduced.** So the reduce smooths it ([F07]), a focus blurs it with the picture, and a shutter's samples each carry it. It is painted over the picture at the pixels it covers, at the member's opacity there.

**[B07] The line is the painter's and reads nothing of the movie language.** `LivenEngine` gets a width, a color, a rule and a flag on `SurfacePaint`, carried on the row; `LivenKit` reads the key on a mesh with its refusals, as `MeshShape` reads `rim`, `hollow` and `soften`, and refuses it on a relief and a region, which are part of their host's surface. A shell and a lock may ask for a line of their own.

**[B08] It is held by a fixture read by numbers, a look, and the Lincoln ring.** A fixture under `Tests/LivenKitTests/Fixtures/`, two lofts of one tone that cross, and a third standing in front of them, at eight headings, under an orthographic and a perspective camera: the line present along the crossing and along the front one's outline at every heading, within a px of its written width, absent against the ground, absent with the key left out (the picture then byte for byte what it is today), and present at a turn in time with no param handed in. One heading of it is a look. The spike's ring, drawn with the skull asking and the second use gone, is what the user judges it on: the jaw over the neck at the profile.

**[B09] A frame that draws a line costs no more than 2 ms over one that does not, at 1400 × 1900.** Against [F12]. Read with `liven timing` on the Lincoln movie before and after. How the pass finds a line several px wide within that (a compare of neighbors and then a spread of what it marks, or one wider gather) is the arc's to settle by measuring.

**[B10] When it lands, the spike's head drops its fake.** `props/head.toml` loses `rim_only`, the part `rim`, the mesh `skull-edge`, the param `edge` and the two `hide = "= $rim_only"` lines, and its skull says `edge_line`; every movie in `spikes/turning-views` loses its second use. That is the next round of the spike and not this arc's work, since nothing in `Sources/` or `Tests/` reads a spike.

---

## Open Questions {#open-questions}

- **Does any plan still paint a surface flat?** ([F10]) If one does, the depth there is a band's share and not a distance: between bands every boundary is a step, and inside a band the row's `depthScale` turns it back into px. If none does, the line can be a deep plan's alone and say so. Settled by reading who calls `settleBands` with a surface in hand, and by a test either way.
- **How large the same-tone tolerance is.** Two tones of one stepped ramp are different tones and should draw no line under `"same-tone"`; two renderings of one tone through four samples should. A number to settle on the fixture, by eye on the ring.
- **Which mesh a joined draw is.** `PaintPicture.joinSurfaces` paints surfaces under one row as one draw. If two meshes that should be told apart can be joined, the number has to ride the vertices or the join has to keep them apart. Settled by reading `alike`.

---

## Non-goals {#non-goals}

- **A line inside one surface.** Where one mesh folds in front of itself there is a step in depth and no change of surface. Telling that step from a steep slope wants the surface's normal as well, and nothing asked for it: the jaw and the neck are two meshes.
- **A cast shade of one toned mesh on another, and more than five tones.** Round 5's other two needs. The line may make them unneeded; they are not this work.
- **A rim behind an outline, by any means.** Both fakes are this ([F01]). It cannot find a crossing.
- **A line the member places.** A param for the spin, a second use, a second mesh: the member says width, color and rule, and never where.
- **An outline for flat shapes.** A flat `path` has `stroke`. This is for surfaces.
- **The style's named widths.** `width` as `"line"`, `"detail"` or `"fine"` from a style's `[drawing]` would be natural later; Neomod draws no line, and the spike gives a number.
- **Changing the spike.** [B10].

---

## Exit {#exit}

**An arc**, `surface-edge-line`. A sketch of its steps, in the order they lean on one another:

1. Settle the first open question by reading: which plans paint a surface, and whether the flat path is in scope.
2. The engine's half: the surface number as a second attachment made on demand, the depth kept for a picture that draws a line, the row's new fields, and the pass that finds and paints the line before the reduce, with the engine's own tests by numbers.
3. The movie language's half: `edge_line` read on a mesh with its refusals, carried to `SurfacePaint`, and the key in `docs/liven.md` beside a mesh's other keys.
4. The fixture and its tests ([B08]), then the look.
5. The cost, read with `liven timing` and held to [B09]; `./check-looks` and `./check-tests`.
6. The Lincoln ring drawn with the skull asking, in the arc's scratch, as the picture the work is shown by. The spike's files are changed in the spike's next round, not here.

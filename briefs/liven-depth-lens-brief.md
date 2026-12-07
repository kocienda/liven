<!-- tug-brief: 7a52672c -->
# The lens: motion blur, glow, focus, and shadows that do not stack

**Purpose:** A Liven movie is drawn as if through a perfect lens with an instant shutter: nothing blurs when it moves, nothing glows, everything is sharp at every distance. And where two shadows overlap the ground is darkened twice, which the raking shadow of the Light arc put in plain view. This brief gives a movie a shutter, a glow and a focus, and makes a shadow darken a place once.

---

## Purpose {#purpose}

This is the second of five arcs of quick wins for the engine in depth, under the user's terms for all of them: "I don't want to re-architect anything", simple additions that "improve the quality of the animations that we're able to make, and really push on this interesting 2D+3D mix." The sketch gave Lens two items, motion blur by a shutter and glow and focus from the blur the painter already has, and called it the largest jump in how a finished movie looks.

The Light arc's reel added a third. On its raking-shadow passage, with `[shadow] dx = 24`, the robot's elbows cast a darker shadow than the rest of it. The user:

> The elbows cast a darker shadow. That doesn't make sense.

A real shadow darkens a place once, however many things stand between it and the light. The user put the fix with Lens, since it is painter work beside the glow's and the focus's.

As with every arc of this run, it ends on a demo reel that shows each feature before and after (`briefs/liven-depth-light-brief.md`, [B10], is the format).

---

## Evidence {#evidence}

**[F01] Every frame of an export is one picture at one instant.** `writeMovie(_:to:format:frames:progress:)` in `Sources/LivenKit/Output.swift` draws frame `n` as `drawing.image(at: t)` with `t` the frame's time, and hands that image to the writer. Nothing between the drawing and the writer combines pictures. **(verified)**

**[F02] A picture at a time between frames is drawn the slow way.** The load's sweep keeps each formula-moved thing's pose at the exact frame times, `k / fps`, and a picture at such a time works no formula out; a picture at any other time works them out afresh (`Scene.sweptIndex`, as `CLAUDE.md` describes the sweep). So a shutter's in-between pictures each cost more than a frame does. The stretches in which nothing changes are already known by time (`ChangeSpans`). How a simulated thing is posed between two steps of its bake was not read. **(the sweep and the spans read from the project's own description, not traced; the simulation not read)**

**[F03] The painter has one blur, and it blurs coverage, not color.** `MetalPainter.blur` (`blur_vertex`, `blur_fragment`) runs across and then down over the cells of a layer page, in `PaintPicture.paintLayerPages`, and its row's `channel` chooses the source's alpha or its red: one channel. A layer's shadow is then that blurred coverage in the shadow's color, at the shadow's offset, under the layer (`PaintPicture.layer`, slot kind 6). Each cell is blurred by one amount. **(verified)**

**[F04] A glow is already drawn, once, by exactly this.** The pile's lit cell is "a white line 3 px wide about the cell under a white glow": `PaintShadow(dx: 0, dy: 0, blur: Scene.lightBlur * scale, color: white)` on a layered item, in `Sources/LivenKit/GPU/ScenePlan.swift` near line 535. A shadow with no offset in a light color is a glow, and the painter needs nothing new to draw one. No movie key asks for it. **(verified)**

**[F05] Neomod has no glow and names the cost.** `docs/neomod.md`, "Known gaps in the engine": "No glow. Nothing blurs a shape or a line. A halo is stacked clear strokes, which shows as steps at 240 px and costs two or three shapes a tube." And: "A halo is a color written out", since a clear color is hex and cannot be a palette role. **(verified)**

**[F06] An item is one shape, and nothing flattens a group.** A `FramePlan` item is a shape's marks; the only layer is an item's own (`FramePlan.Item.route`, `.layered` or `.direct`), and `beginLayer` is written by two shape kinds for their own marks. There is no layer that holds a sprite or a plane whole. So anything done to "a plane's picture" as one thing, a blur of it among them, has nothing to stand on today. **(verified)**

**[F07] A deep picture has a depth buffer, and it is thrown away.** A plan with a camera is painted with reversed depth into a `depth32Float_stencil8` target that is `memoryless` on a Mac with unified memory and supersampled with the color (`MetalPainter.Targets`, `MetalPainter.swift` near line 342). The color is resolved and reduced to the picture; the depth is not kept. A shadow and a layer's soft edge write no depth. **(verified)**

**[F08] The stencil is a count of clips.** Every mark is drawn where the stencil equals the number of masks open (`MetalPainter.stencils`, modes `paint`, `push`, `pop`), eight bits wide. No bit of it is used for anything else. **(verified)**

**[F09] Shadows stack because each is painted alone over what is there.** The hard path (`PaintPicture.marks`, near line 471) draws each mark's own triangles a second time, moved by the shadow's offset, in the shadow's color, just before the mark. The soft path (`PaintPicture.layer`) draws each layered item's blurred coverage the same way. Both blend over the picture, so two shadows on one pixel darken it twice. A shadow straight down a few px hides the overlap under the shapes that cast it; a raking one moves it onto open ground. `dx` exposed the flaw and did not cause it. **(verified in the code; seen by the user on the Light reel)**

**[F10] The kept store remembers each mark's shadow.** A thing that has stopped is kept as its draws and slots, with `casts`, the rows that are shadows and how solid each mark is, patched when the ground changes (`PaintStore.Marks`, `castLog`, `castPatches`). Whatever changes how a shadow is drawn must hold for a kept mark as for a fresh one. **(verified)**

**[F11] Under a camera, what casts a shadow is painted late.** A deep plan paints its wholly opaque groups first, far to near, and then the rest, "so what fades or casts a shadow is painted after" (`PaintPicture.sequence`, `opaque`). A flat plan paints in listed order. Any rule about a shadow and the shapes painted after it must be right under both orders. **(verified for the comment and the two functions; not exercised)**

**[F12] The painter runs on Macs without an Apple GPU.** `Package.swift` sets macOS 13, and the painter chooses its storage by `device.hasUnifiedMemory`, so it paints on an Intel Mac today. Reading the picture's own color back in a fragment, which would make "darken once" simple and exact, is an Apple GPU feature. **(verified for the package and the storage choice; that no Intel Mac is still in use is not known)**

**[F13] The Light reel left what Lens's reel needs.** `reels/light.liven` and its cast in `reels/props/` (the egg, the room, two vases); `reels/light-shadow-raking.liven` and its still `reels/stills/light-shadow-raking.png`, tracked, which shows the robot's doubled shadow as today's painter draws it; `Scripts/make-reel.sh`, which draws each `reels/<arc>-*.liven` as a still, renders the reel and writes its sheet into the main checkout's `reels/out/`; and the look `reel-light`. **(verified)**

---

## Decisions {#decisions}

### The shutter

**[B01] A movie takes a top-level `shutter`, the share of a frame's time it stays open, from 0 to 1, and 0, the default, is today's picture.** 0.5 is film's half-open shutter. With it, a frame is the average of `samples` pictures spread evenly across its open time, starting at the frame's own time, `samples` a whole number from 2 to 32 and 8 by default. The pictures are averaged with their alpha premultiplied, so a moving thing over a clear ground blurs as it should.

**[B02] The shutter is for what is written out, and the Stage does not play it.** `liven render`, `liven export`, the app's Export Video… and Export Folder…, the shots' videos and the animatic honor it. `liven still` and Export Still honor it too, since a still of a moving moment should match the movie's frame. Playback in the app stays one picture a frame: the user's rule is performance over pixel-perfect frames, and eight pictures a frame is not playback. The app says so once where the key is shown.

**[B03] A frame in which nothing moves is drawn once.** Where a frame's open time lies inside one quiet span [F02], one picture is the average. So the shutter costs only where something moves, and a movie of mostly held frames exports nearly as fast as before.

### Glow

**[B04] A shape takes `glow`: a color, a `blur` in px and an `amount` from 0 to 1.** It is drawn under the shape as its blurred coverage in that color at no offset, which is what the painter already does for the pile's cell [F04]. The color is a role or hex, so a halo follows the palette, which closes both of Neomod's gaps in [F05]. A glow is drawn as well as the shape's shadow, not in its place, and it is light: nothing about shadows below counts it.

**[B05] `frame.glow` sets the amount in each frame,** so a lamp comes on and a sign pulses by formula. A glow also fades with its shape's opacity.

**[B06] A glow is one shape's.** A group or a sprite does not glow as one, because nothing flattens a group [F06]. A tube, a bulb and a sign's legend are each one shape, which is where the manner puts a lamp.

**[B07] No member of the built-in cast is redrawn.** The cast's lamps keep their stacked strokes in this arc. The reel shows a cast lamp beside the same lamp with `glow`, and moving the cast over is a later piece of work the user asks for on seeing it. `docs/neomod.md`'s known gaps are rewritten to say the engine has a glow.

### Focus

**[B08] A camera takes `aperture`, 0 by default, and `focus`, a distance from the camera that defaults to the distance to its `look`.** With an aperture, what stands at the focus distance is sharp and what stands nearer or farther is blurred, more the farther it is from that distance, up to a cap of 24 px at 1080. A camera's `move` eases either, so a rack focus is a move with `focus`, and the keys may be set by `[camera.frame]` formulas as its others are. A movie with no camera has no focus.

**[B09] Focus is one pass over the finished picture, by depth, and not a blur of each plane.** The picture's depth is kept [F07] and a final pass blurs each pixel by how far its depth stands from the focus. A blur of each plane as one picture would be the truer multiplane camera, but nothing flattens a plane today [F06], and building that is the re-architecture this run rules out. The pass weighs its samples by their own depth, so a sharp thing's edge does not smear into a blurred ground behind it.

**[B10] Focus is in every picture, the Stage's too.** It is one pass on the GPU, and a movie that states an aperture should look on the Stage as it exports.

### Shadows that do not stack

**[B11] A shadow darkens a pixel at most once, until a later shape is painted over that pixel.** Overlapping shadows on the ground read as one. A shadow that falls across a shape painted before its caster still shows, as the robot's head's does on its body, because that shape cleared the pixel when it was painted. This is the rule the user agreed, and it is the default for every picture: it is a flaw mended, not a key.

**[B12] The hard path keeps the rule in the stencil's top bit.** A mark's hard shadow is drawn where the bit is clear and sets it; a mark clears it where it paints. The clip count keeps the seven bits below, which is 127 clips deep. It is exact, costs no pass and no memory, and works on every Mac. It holds for a kept mark as for a fresh one [F10] and under both painting orders [F11].

**[B13] The soft path keeps the same rule, and looks the same on every Mac that paints.** A blurred shadow has no edge a bit can hold, so its rule is by amount: a pixel takes the larger of the shadows that reach it, not their product. How the painter does that is the open question below; what is decided is that it does, and that no picture depends on which GPU painted it.

**[B14] The looks this moves are named, shown and accepted by the user, not by the arc.** Wherever shadows overlap today a picture changes, the posted Shorts' blurred shadows among them. The arc runs `./check-looks`, lists every look that moved, checks that each differs only where shadows overlapped, and writes each one's reference, now and difference with `liven looks --sheets` into `reels/out/lens-looks/`. It does not run `--accept`. The user accepts after seeing the sheets and the reel. Every other look passes unchanged, since `shutter`, `glow` and `aperture` are absent from every file in the tree.

### The reel

**[B15] The Lens reel is `reels/lens.liven`, four passages, in the format the Light brief settled.**
- **Shutter:** something fast crossing the frame, a ball and a spinning thing, with no shutter beside `shutter = 0.5`. It is shown moving, and its sheet frame is taken mid-move.
- **Glow:** a lamp of the built-in cast with its stacked strokes beside the same lamp with `glow`, coming on by `frame.glow`, and a neon legend.
- **Focus:** the box set with figures at its three marks, all sharp beside a rack focus from the back mark to the front one.
- **Shadows:** the raking robot and bell, doubled beside single. The Before half cannot be drawn by the new painter, so it is the picture today's painter drew: `reels/stills/light-shadow-raking.png` is copied to a still of the reel's own before the painter is changed [F13], and the After half is the same movie drawn after.

---

## Open Questions {#open-questions}

- **How does the soft path take the larger of two shadows?** Two ways were found. Reading the picture back in the fragment is exact and small but works only on an Apple GPU [F12], which [B13] rules out unless Liven stops painting on Intel Macs, and that is the user's call: **does Liven still need to paint on an Intel Mac?** The other way keeps the shadows' amount in a target of its own, taking the larger by the blend, cleared where a shape paints, and darkens the picture by it when the picture is reduced; it works everywhere, costs one more target, and is slightly wrong where a half-clear shape lies over a shadow. The arc tries the second on the raking robot and a Short's blurred shadows before it commits, and takes the first only on the user's word.
- **Do the posted Shorts keep their look?** The project's rule is that a change not meant to alter a posted Short leaves it looking the same. This change is meant to alter overlapping shadows everywhere, and the user will see each Short that moved [B14]. If a Short should not move, the way out is a style's `[shadow] stack = true` that the Shorts' styles write, and it is built only if asked for.
- **How is a simulated thing posed between two steps of its bake?** [F02] did not read it. If it snaps to a step, a shutter's pictures of a bouncing ball are pairs of the same picture and the blur is coarse; the mend is to lay a pose between two steps for a shutter's time. The arc reads it before the reel's first passage is drawn.

---

## Non-goals {#non-goals}

- **Motion blur on the Stage's playback.** [B02]. A paused Stage showing the shuttered frame is a fair later ask and is not built here.
- **A blur of each plane as one picture.** The truer multiplane focus, and a whole sprite fading, glowing or blurring as one, all want a layer that holds a group [F06]. That is one piece of work with several uses and it is not a quick win.
- **A glow for a group or a sprite as one.** [B06].
- **Redrawing the cast's lamps with `glow`.** [B07].
- **Bloom over the whole picture, lens flare, grain, vignette.** Each is a pass over the finished picture as focus is, and each can follow once that pass exists; none was asked for.
- **Motion blur by stretching a thing along its velocity.** It is cheaper than a shutter and wrong for anything that turns, changes shape or is drawn; the shutter is exact because any moment can be drawn.
- **A shadow that stacks by choice,** unless the Shorts need it (Open Questions).

---

## Exit {#exit}

**An arc, `liven-depth-lens`.** Its work in the order it would land:

1. First, before the painter is touched: copy the raking robot's still as the reel's Before [B15], and write the looks sheets' folder plan [B14].
2. Shadows: the hard path's stencil bit [B12], then the soft path by the way the open question settles [B13], through the kept store and both painting orders, with tests of two overlapping shadows on open ground and of one falling across an earlier shape, hard and soft.
3. Glow: the `glow` key and `frame.glow` on a shape, through the plan as a second cast under the item [B04], [B05], in `liven shapes` and the inspector.
4. Focus: the depth kept, the final pass, `aperture` and `focus` on a camera, its moves and formulas [B08] to [B10], in `liven check`'s `camera:` line.
5. Shutter: `shutter` and `samples` read from a movie, the average in the one place every export and still draws a frame, the quiet-span shortcut and the simulated thing between steps [B01] to [B03].
6. The reel, `reels/lens.liven`, its look, and the looks sheets for every look the shadows moved.
7. The documents: `docs/liven.md` on the four, `docs/neomod.md`'s known gaps with its style folder's `manner.md` kept equal, and `CLAUDE.md`'s layout.

It ends by rendering the reel and reporting: the reel's two paths with one sentence a passage, the list of looks that moved with where their sheets are, and the one command that accepts them, which is the user's to run.

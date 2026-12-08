<!-- tug-brief: 972cbe0f -->
# Grounding: things in depth that sit on the floor

**Purpose:** The Shape reel's car and serpent look as if they hover. Their geometry touches the floor; nothing in the picture says so. This brief gives a thing in depth the three signs of contact a real thing has: a dark patch where it meets the floor, a light that lays its shadow at its foot, and a little flattening where the floor pushes back.

---

## Purpose {#purpose}

This arc was not in the sketch of five quick wins for the engine in depth (`notes/liven-method.md`, "Quick wins for the engine in depth (2026-12-07)"). It comes from looking at what the fourth, Shape, drew. The user, of that reel: "The serpent and car wheels from the previous step look unreal since they seem to hover above the surface they are placed on in an unrealistic way." And of the cause: "they don't have any *smoosh* or flattening the way that natural objects do when they meet the floor and feel the way the floor pushes back against them at 1 G."

It runs before Motion, the fifth arc, because a ball that bounces on a floor needs all three signs more than a car that stands on one, and because the flattening this arc adds is what Motion's ball squashes by when it lands.

It is held to the terms of the five: "I don't want to re-architect anything", and "I want to see, much more clearly what we're doing, what we're changing and seeing the benefits." It ends on a demo reel.

The user's longer want, "materials, viscosity, rigidity ... and then have gravity, acceleration, momentum, etc apply to them", is not this arc. This arc's flattening is a written number and a look. It is the first place a thing says how soft it is, and no more than that.

---

## Evidence {#evidence}

### Why they hover

**[F01] The car and the serpent touch the floor.** In `reels/props/car.toml` each wheel's joint stands at y = 26 and its rings are 52 across; in `reels/props/serpent.toml` the body's joints stand at y = 26 under rings of the same reach. The floor is at y = 0. **(verified)**

**[F02] A member in depth with `floor` casts its true shadow and nothing else.** `Scene.workedContact` (`Sources/LivenKit/Scene.swift`) hands a use of a member in depth to `formShadows` and returns: "A member in depth casts the true shadow of its forms rather than an ellipse." A flat thing gets the contact ellipse, sized from its footprint by `ContactShadow`'s `foot`, `spread`, `depth` and `lean` (`Sources/LivenKit/Shade.swift`). So a thing in depth has a cast shadow and no patch of dark at the place it stands. **(verified)**

**[F03] The cast shadow leaves the foot.** `FormShadows.swift` throws each form and mesh along the light onto the floor, from no lower than `ContactShadow.leastRise`, 30°. `reels/shape.liven` writes `[light] from = [-0.5, 0.8, 0.3]`, about 54° up and from the left, so a wheel's shadow lands to its right and behind it, where the wheel itself hides the part nearest the contact. Every other movie with a set writes no `from` and takes `SceneLight.defaultFrom`, `[-0.3, 0.15, 0.8]`: from the viewer's side and about 10° up, raised to 30° for the shadow, which throws it straight back into the room behind the thing. **(the numbers verified; that the wheel hides its own shadow's root was seen on `reels/out/shape.png`, not measured)**

**[F04] Shadows darken once.** Where two overlap, the floor takes the larger amount and not their sum (the Lens arc, `ShadowStackTests`). So a contact patch laid inside a cast shadow shows only if it is darker than the shadow. **(verified from the Lens brief and `CLAUDE.md`; the stencil's path for a second amount was not read)**

**[F05] Nothing deforms.** A mesh is "lofted once when the movie is read" and its `frame` takes `color`, `opacity` and `z` alone (`Scene.meshFrameKeys`, `Sources/LivenKit/Meshes.swift`). A wheel is a perfect ring that meets the floor along one line. **(verified)**

### What the earlier arcs left for it

**[F06] A mesh's vertices already pass through a stage that can move them.** Shape (`4ba03e04`) gave the surface pipeline two vertex functions, `surface_vertex` and `surface_bent_vertex` (`Sources/LivenEngine/Shaders.swift`), which share `surface_raster` after each has its position and normal in the mesh's own space; the row, `PaintSurfaceRow`, then places it in the world. A rule that moves a vertex by where it stands in the world is a few lines after that placing and one more value in the row. **(the functions read; no rule was tried)**

**[F07] A mesh's shadow is the mesh drawn again.** `Scene.sliding(onto:light:lift:)` makes a transform that slides the mesh along the light onto the floor, squeezed to `meshSqueeze` thick and lifted `meshLift`, and the mesh is painted through it flat in the floor's shade, clipped to the floor's outline. A shadow from a light straight overhead is the same call with another direction. A form's shadow is its outline through `FormLens(onto:light:back:k:)`, the same way. **(verified)**

**[F08] A use's floor is a shape, and its plane is known.** `Actor.floor` is the floor shape's index and `Scene.plane(of:)` gives the plane its items share. `floor` is written on the use in the movie; a mesh is written in the cast member's file, which cannot know what floor it will stand on. **(verified)**

**[F09] A set carries marks, views and a haze, and no light.** `SetFile.keys` is `["mark", "view", "haze"]` (`Sources/LivenKit/Sets.swift`). A movie's `[camera] view = "room.wide"` already takes a camera's keys from the set it names. A light is the movie's or a shot's alone. **(verified)**

**[F10] Art and locks ride their mesh.** Art laid on a mesh is lifted onto its surface by `SurfaceArt` and a lock is a mesh of its own rooted on its host. **(from `CLAUDE.md`; which vertex function each is painted through was not read, so whether a rule in that stage reaches them for nothing is not known)**

---

## Decisions {#decisions}

### The contact patch

**[B01] A use of a member in depth with `floor` lays a contact patch as well as its cast shadow.** The patch is the shadow of what stands near the floor, cast by a light straight overhead, so it lies directly under the thing and cannot leave it. It is drawn by the calls that draw the cast shadow [F07], with the direction changed.

**[B02] Only what is near the floor lays a patch.** A mesh or form lays one where its lowest point is within a small height of the floor, and the patch is of its lowest share and not its whole plan, as the flat ellipse is "what it draws in its lowest share" [F02]. A car's wheels lay four patches and its body none; a walker's planted foot lays one and its lifted foot none, so the patch comes and goes with the step. The height and the share are two constants beside `ContactShadow.leastRise`, settled on the reel as that was.

**[B03] The patch is a tone deeper than the cast shadow.** It is painted in the floor's shade a step deeper by `Shade`, so it shows inside the cast shadow under the rule that shadows darken once [F04]. Patch and shadow do not stack with each other either.

**[B04] No new key.** `floor` already asks for a thing's shadow on a floor, and the patch is part of that. Every picture with a member in depth on a floor changes: the walker in `Examples/follow-in-depth.liven`, the Ground, Lens and Shape reels and the skeleton and mesh fixtures that write `floor`. Those looks are accepted once, on sheets from `liven looks --sheets` that the user is shown. A flat thing's ellipse is untouched.

### The light

**[B05] A set may state its light.** A cast member that is a set takes a `[light]` table with a movie's keys but its lamps, `from` in the member's space with y up as its marks are. A movie whose `[camera] view` names that set takes the set's light under its own: a key the movie's `[light]` or a shot's writes wins, and a key it does not write is the set's [F09]. A movie that names no view of a set takes nothing.

**[B06] The example room states one, and the reels' room does not.** `Examples/props/room.toml` gains a `[light]`, so the four examples in the box set improve and their looks are accepted with [B04]'s. `reels/props/room.toml` stays as it is, so the four landed reels keep the light they were judged under; this arc's reel shows the set's light with a copy, `reels/props/room-lit.toml`.

**[B07] The light is high, from the left and a little toward the viewer.** High so the shadow is short and stays at the foot; toward the viewer so the faces the camera sees keep their lit tone. Its exact `from` is settled on the reel's first render; the first open question names the two candidates.

### Press

**[B08] A mesh takes `press`, a distance in px.** It is how far the mesh gives where it rests on its use's floor. The mesh is lowered that far toward the floor, and every vertex that would then be below the floor is laid on it. So a wheel with `press = 3` has a flat spot about 24 px long where it had a line, and its axle rides 3 px lower. `press` is 0 by default, refused below 0, and does nothing on a use that names no `floor` [F08].

**[B09] What is pressed bulges.** A vertex within a band above the floor moves outward, along the level part of its own normal, by a share of `press` that falls to nothing at the band's top. The tire spreads at its foot as it flattens. The band and the share are constants, settled on the reel.

**[B10] The rule is worked in the world, after the mesh is placed.** It reads the floor's plane, carried in the mesh's row, and is the last thing both vertex functions do [F06]. So the flat spot stays under a wheel that turns, a serpent's belly flattens wherever its bends put it on the floor, and a mesh lifted clear of the floor by more than `press` is not touched at all. Normals are left as lofted.

**[B11] `press` may be set in each frame.** `frame.press` joins `color`, `opacity` and `z` among a mesh's `frame` keys [F05]. It is a value in the row and re-lofts nothing. This is what a landing squashes by, and Motion's brief reads it.

**[B12] A mesh's art and its locks are pressed with it.** Art laid on a pressed mesh and a lock rooted on one take the host's `press` against the same floor, so an eye near the floor does not float off the surface under it [F10].

**[B13] A mesh's shadows are of the mesh as pressed,** since they are the mesh drawn again through the same stage [F07]. The contact patch under a pressed wheel is the flat spot's.

**[B14] Forms are not pressed.** A form is an outline the camera sees, with no vertices on a floor. The mannequin's feet stay rigid; the contact patch grounds them [B02].

**[B15] `press` changes no picture that does not write it.** At 0 the rule moves nothing and the row's new value is inert.

### The reel

**[B16] The Grounding reel is `reels/grounding.liven`, four passages, each a Before shot then an After shot,** as Ground's reel is. The Befores are Shape's own car and serpent as they landed, so the user sees the thing they objected to and then its answer.

1. **The patch.** The car standing, then driving its curve. Before: as Shape drew it. After: four dark patches under its wheels, travelling with them.
2. **The light.** The same drive. Before: the room's light as the movie wrote it. After: `room-lit`'s own light, the shadow short and at the car's feet.
3. **Press.** The car and the serpent. Before: patch and light, rigid. After: the tires flat at the floor and spread, the serpent's belly settled along its whole weave.
4. **A landing.** One shot: the egg lowered onto the floor by a move, its `frame.press` rising as it arrives and easing back, the patch appearing under it as it nears [B02], [B11].

One frame of passage 3's After shot is the look `reel-grounding`.

**[B17] The reel's cast gains `press` as a param.** `reels/props/car.toml`, `serpent.toml` and `egg.toml` each take a `press` param, 0 by default, given to their meshes, so the Shape, Light and Ground reels draw as they did but for [B04]'s patch.

---

## Open Questions {#open-questions}

- **Where exactly is the set's light?** [B07]. Two candidates: `[-0.4, 0.85, 0.35]`, close to the Shape reel's but higher, and `[-0.3, 0.9, -0.2]`, a little behind, which lays the shadow toward the camera where the thing cannot hide it but may put the faces the camera sees in their dim tone. Passage 2's After is drawn both ways as stills and the user is shown both before the reel is rendered.
- **How is a form's patch cut to its lowest share?** [B02]. A mesh's can be cut by height where it is painted. A form's shadow is an outline through a lens, which has no height to cut by; it may take a whole form or none by its lowest point, which is right for a foot and wrong for a long limb lying on the floor.
- **Do art and locks pass through the stage `press` is written in?** [F10], [B12]. If art is lifted on the CPU and painted by another function, it needs the rule there as well, or is pressed when it is lifted.
- **Does a pressed mesh stay kept?** A resting mesh is kept whole by `PaintStore`. `press` is a row value, so it should be, and a `frame.press` should cost what a `frame.color` does; neither was measured.

---

## Non-goals {#non-goals}

- **Materials.** Rigidity, viscosity, weight that decides how far a thing presses. `press` is written, not worked out. A system of materials under gravity is the user's stated want and a sketch of its own after Motion.
- **Pressing against anything but the use's floor.** No wall, no other thing, no thing resting on another.
- **Pressed forms** [B14], and a flat thing's ellipse, which stays as it is.
- **Soft shadows.** The patch is hard-edged in the manner's one hard shadow; a blurred one is the style's `[shadow] blur`, where it already is.
- **A light that moves, or a shot's set light.** A set's light is fixed for the movie as a movie's is [B05].
- **Volume kept exactly.** The bulge is a look [B09], not a measure.
- **Tire tracks, dents in the floor, or the floor giving.** The floor is rigid.

---

## Exit {#exit}

**An arc, `liven-depth-grounding`,** opened before `liven-depth-motion`. Its work in the order it would land:

1. The contact patch: the overhead cast for meshes and forms, the near-floor rule and its deeper tone, with the darken-once rule held between patch and shadow [B01] to [B03]; tests by numbers that a wheel on the floor lays a patch under its axle, a lifted one lays none, and the patch is darker than the shadow it lies in.
2. `press`: the floor's plane in the row, the rule in both vertex functions, the bulge, `frame.press`, and art, locks and shadows with it [B08] to [B13], [B15]; the third and fourth open questions settled; tests that a pressed vertex lies on the floor, that a turning wheel's flat spot stays down, and that `press = 0` paints the bytes it did.
3. A set's `[light]` and how a movie takes it [B05], with its refusals, `liven check`'s `set:` line and the example room's light [B06].
4. The reel's cast [B17], `room-lit`, the two stills of the first open question shown to the user, then `reels/grounding.liven` and its look [B16].
5. The changed looks accepted on sheets the user is shown [B04], [B06].
6. The documents: `docs/liven.md` on `floor` for a member in depth, `press` and a set's light, `docs/neomod.md`'s light section on the patch, and `CLAUDE.md`'s layout, `reels/` among it.

It ends by rendering the reel with `just reel grounding` and reporting the reel's two paths, `reels/out/grounding.mp4` and `reels/out/grounding.png`, with one sentence for each passage saying what to look at, the constants [B02] and [B09] settled at, and how each open question settled.

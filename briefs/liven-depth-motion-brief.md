<!-- tug-brief: c7a5a7b7 -->
# Motion: balls that bounce in depth

**Purpose:** Liven's physics is flat. A ball falls, bounces and collides in the picture's own plane, against the picture's own edges, however deep the set behind it runs. So nothing can be dropped into a room, bounce across its floor toward the camera, or strike its back wall. This brief gives a simulated ball a third axis, and a set's floor and walls a body.

---

## Purpose {#purpose}

This is the last of five arcs of quick wins for the engine in depth (`notes/liven-method.md`, "Quick wins for the engine in depth (2026-12-07)"), under the user's terms for all of them: "I don't want to re-architect anything", simple additions that "improve the quality of the animations that we're able to make, and really push on this interesting 2D+3D mix that we've established." The user's own list asked for it: "Extending the 2D physics model so that we can have objects collide in 3D and depth."

The sketch answered with one item and drew its line:

- **Item 7, balls in depth.** "Sphere bodies get a third axis, with a set's floor and walls as planes. Sphere against sphere and sphere against plane are the circle math with one more term. No rotation, no boxes that tumble."

Rigid bodies that tumble and stack were ruled out of the sketch as a re-architecture, and stay out.

It is last "because it is the largest and the least tied to the rest". Like every arc of the five, it ends on a demo reel the user is shown.

**Amended 2026-12-07, after Shape landed.** Shape's car and serpent looked as if they hovered, and a sixth arc, Grounding (`briefs/liven-depth-grounding-brief.md`), was put before this one to give a thing in depth a contact patch, a set its own light and a mesh its `press`. This arc runs after it and builds on it in two places the user asked for. Of whether a floor should have its own bounce and friction: "The answer must be yes, at least eventually, since I *do indeed* want to add materials, viscosity, rigidity to the system." And of what a thing does where it meets a floor: it has "*smoosh*". So a plane now states its own bounce and friction [B08], and a ball squashes when it lands [B19], [B20]. Materials as a system remain a later sketch.

**Amended again 2026-12-07, after Grounding landed.** A seventh arc, Materials (`briefs/liven-materials-brief.md`), now runs before this one. It gives a thing a named material of five numbers (`bounce`, `friction`, `give`, `ring`, `weight`), a rule for combining two of them at a contact, the record `impact`, the curve `squash` and the reader `material`. This arc no longer invents any of those. It takes them into depth: a plane has a material [B08], deep contacts combine by Materials' rule [B10], `impact` is extended to planes [B19], and a lofted ball squashes by itself [B20]. The user, of that last: "Yes, I think we should do this ... we need the engine support to create this mapping." Materials as simulation (rigidity, viscosity) remain later.

---

## Evidence {#evidence}

### The simulation as it is

**[F01] Everything the simulation carries is two numbers wide.** `SimulationState` (`Sources/LivenKit/SimulationStore.swift`) holds each thing's `x`, `y`, `vx` and `vy`, "in the frame's pixels and pixels a second". Gravity is a pair (`PhysicsSettings.gravity`, a thing's own in `Physics`), a spring's anchor is a name or a pair, and a `state` value is a number or a pair (`Sources/LivenKit/Physics.swift`). The store answers a place and a velocity as `(x, y)`. **(verified)**

**[F02] A step is short and in one place.** `Scene.step` (`Sources/LivenKit/Simulation.swift`, about line 340) does the handover from a thing's acts, gravity, a thing's forces, the flock, then `collide`, then each thing's `step` formulas. Each is a few lines of arithmetic on those pairs. It is "pure over the state and `k`", so a checkpoint re-stepped gives the bake's bits. **(verified)**

**[F03] A body is a circle or an unturned box, and a contact is a normal and a depth of overlap.** `BodyShape` (`Sources/LivenKit/Bodies.swift`) is a center, a radius or two half-sides. `BodyShape.contact` gives `(nx, ny, d)` for circle against circle, circle against box and box against box, 40 lines in all. `Scene.contact`, the one rule pairs and walls share, turns a closing speed back by `bounce`, takes friction along the contact, and stops dead a contact closing slower than `restingSpeed`, which is how a ball comes to rest. None of it depends on there being two axes: each is a dot product and a subtraction. **(verified)**

**[F04] The only walls are the picture's four edges.** `[physics] walls` names `top`, `bottom`, `left` and `right`, and `Scene.wall` pushes a body back inside the frame's rect. **(verified)**

**[F05] A thing that is moved by its acts and collides already exists.** `physics = { pushed = false, collide = … }` makes a pusher: it is not simulated, it pushes and is never pushed, and its speed is read from its pose a step apart (`collide`, the `simulation.pushers` loop). It can be written only on the thing itself. **(verified)**

**[F06] A simulated place reaches a pose as `x` and `y` alone.** `Scene.posed` (`Scene.swift`, about line 2960) sets `p.x` and `p.y` from `simulatedPlace` and says "Its acts keep everything else", so a simulated thing's `depth` is whatever it writes, its moves ease or a `frame.depth` gives. `handedBack` returns a place of two numbers at a thing's `until`. A simulated thing is refused a `frame.at`. **(verified)**

**[F07] The simulation works in the frame's space, and a simulated thing may stand in a group.** Its place is "taken into the space it is written in" through `intoSpace` [F06]. A simulated thing inside another simulated group is refused; one inside a group that stands on a canted plane is not. **(verified)**

**[F08] A form and a mark take no `physics`; a group does.** `physics` is in `formRefused` and `markRefused` (`Forms3.swift`) and among `Scene.groupKeys`. A use of a member in depth is a group, and its skeleton's root is its group's place carried into the world, its `depth` with it. So a lofted egg may well be simulated whole today by `physics` on its use, in the flat. **(the keys verified; no member in depth was run under `physics`)**

**[F09] A body with no `body` written is found from flat outlines.** `Scene.body` takes a disc's or a rect's size, or the bounds of a group's shapes' outlines in the frame (`placedBounds`). A form and a mesh have no flat outline to give. **(verified)**

**[F10] The pairs worth testing are found on a flat grid.** `Scene.gridPairs` tests every pair below 32 bodies and otherwise those in neighboring cells of a grid over `x` and `y`. Two spheres that touch in depth also overlap in `x` and `y`, so the flat grid misses none of them; it only offers some that a third axis rules out. **(verified by reading; the claim is geometry)**

**[F11] The bake already refuses what it cannot work out stably.** `checkStability` refuses a spring or drag too strong for the `rate`, naming the least rate that holds it, and `checkBounded` refuses a simulation that leaves the numbers. Nothing guards against a body passing through something thin between two steps, because the frame's edges are half-spaces and cannot be passed. **(verified)**

**[F12] The readers of a simulated thing answer in pairs.** `vel('x')` is a point, `at('x')` is a flat point, and `hit` and `overlaps` read the bake's record of pairs and the bodies as they stand (`Bodies.swift`, `FrameReads.swift`). `Drawing.run`, the guides' courses and `liven trace` read `simulatedPlace` as two numbers (`Runs.swift`, `Guides.swift`). **(verified by grep of `simulatedPlace`'s callers; each was not read through)**

### What the earlier arcs left for it

**[F13] `world('<name>')` gives where a flat thing stands in depth, from its pose.** The Ground arc landed it (`b8177546`), with a camera's formula allowed to read it. It reads the thing's pose, so once a simulated depth reaches the pose [F06] a camera can follow a bouncing ball with no further work. **(verified that the reader exists and reads the pose; a simulated thing was not followed)**

**[F14] A ball in the air already has the right shadow.** A flat thing with `floor` on another plane lays its contact ellipse "on the floor's plane at the place there nearest its foot" (`Scene.workedContact`), which is straight under it however high it is. A member in depth with `floor` casts Ground's true shadow, and after Grounding lays a contact patch only while it is near the floor, so the patch appears as a ball lands and goes as it rises. **(the shadow verified by reading, not drawn with a thing in the air; the patch is Grounding's [B02], not yet landed)**

**[F15] The box set names only its floor.** `Examples/props/room.toml` and the reel's copy give `id = "floor"` to the floor's plate; the back wall, the side walls and the ceiling have no `id`. Each plane is a rect on a group with a `plane` and a `depth`. **(verified)**

**[F16] Physics is the movie's, not a shot's.** `[physics]` is read once for the movie; a light and a camera may be a shot's own, physics may not. **(verified for `PhysicsSettings.read`; whether a shot's table could carry one was not explored)**

**[F17] Materials gives this arc its numbers and its squash.** Its brief decides a material's five numbers and who names one (its [B03], [B07]), the combining rule for two things that both have a material (its [B10]), a mesh's resting `press` from `give` (its [B11]), `impact('<name>')` for a flat body (its [B12]) and `squash('<name>')`, the one curve of how a thing deforms after a hit (its [B13]). **(decided in that brief; not yet landed)**

---

## Decisions {#decisions}

### Which things

**[B01] A thing is simulated in depth by `depth = true` in its own `physics`.** Without it a thing is simulated exactly as today, in the flat, against the frame's edges. The switch is the thing's and not the movie's for two reasons: no movie that exists changes, and one movie can hold flat things and deep things, which the reel needs [F16]. A deep body and a flat body never touch: they are two simulations side by side in one bake, and a `hit` or `overlaps` across the two is refused.

**[B02] A deep thing carries a third number, its `depth`, in the sense a thing's `depth` key already has.** Its state is `x`, `y` and `depth` with a speed for each, in the frame's px: `x` right, `y` down, `depth` away from the viewer. These are the axes a thing is written in, so a deep thing's `at` and `depth` are where it starts and nothing is converted. From its handover to its `until` its depth is the simulation's as its place is [F06], it takes no `frame.depth`, and it is handed back at rest at the depth it lay at.

**[B03] A deep thing's body is a sphere.** A disc's is half its larger side, a written `body = { radius }` is that, and anything else is a sphere about its bounds as a circle is today. A box body is refused beside `depth = true`: an unturned box in depth is a brick that never tumbles, which the sketch left out. A use of a member in depth has no flat bounds [F09], so it writes its `body`'s radius or is refused.

**[B04] A deep thing stands in the frame's own space.** It is at the top level, or in groups none of which has a standing of its own, so its three numbers are the world's by one fixed rule and no step has to carry them through a canted plane [F07]. Anything else is refused with the group named.

**[B05] No rotation.** A ball does not roll, spin or carry spin into a bounce. A thing that should look as if it rolls takes a `frame` formula from its speed [B11], which is how the reel's egg turns.

### What they meet

**[B06] `[physics] planes` names the shapes a deep thing bounces off.** It is a list of shapes' `id`s, as `floor` names one: `planes = ["room/floor", "room/back", "room/left", "room/right"]`. An entry is a name, or a table that names its `shape` and may give the plane a `material`, a `bounce` or a `friction` of its own [B08]. Each is the shape's box as it stands on its plane in the world. A movie cannot write `physics` into a cast member's shape, which is why a set's walls are named from the movie and not made pushers [F05]. Planes meet deep things only, and `walls` flat things only.

**[B07] A plane is its shape's box, not an endless sheet.** A ball that rolls past the floor's open front edge falls off it. The test is the one `circleBox` already makes, done in the plane's own two axes with the distance off the plane as the third term. A plane is solid from both sides, and a ball is pushed out on the side its center stands.

**[B08] A plane has a material.** It is its shape's, by Materials' rule of who names one, so a room whose floor says `material = "wood"` is a wooden floor to every movie. A `planes` entry may name another, or write a `bounce` or a `friction`, which wins as a written number does everywhere: `planes = [{ shape = "room/floor", material = "cloth" }, "room/back"]`. A ball and a plane that both have a material combine by Materials' rule [F17]: bounce is the product, friction the square root of the product, so one ball is lively on wood and dead on a rug. Where either has none, the contact takes the ball's own numbers, as the frame's edges do in `Scene.wall`. A plane does not deform, whatever its `give`.

**[B09] A ball cannot pass through a plane between two steps.** A center that was on one side of a plane at one step and is on the other at the next, having crossed inside the plane's box, is a contact at the crossing. Without it a fast small ball would tunnel through a floor that has no thickness [F11].

**[B10] Deep spheres collide with one another by the rule flat circles do.** `BodyShape.contact` and `Scene.contact` gain the third term and nothing else: the same passes, the same share by weight, the same resting speed, the same record for `hit` [F03], and the same combining of two materials that flat pairs have after Materials [F17]. A deep thing's `mass` is its material's `weight` where it writes none, as a flat thing's is. The flat grid still finds the pairs [F10]. A pusher with `depth = true`, a thing moved by its acts, pushes deep things as a sphere, its speed in depth read from its pose as its speed across is.

### What reads them

**[B11] `vel` stays a pair, and a new reader, `world_vel('<name>')`, gives a deep thing's speed in the world.** It is `[x, y, z]` in the world's axes, y up, the pair of `world('<name>')` [F13]. `at`, `vel`, `hit` and `overlaps` keep their answers for every flat thing, and `hit` and `overlaps` between two deep things read the deep bodies.

**[B12] In a deep thing's `step` formulas, `place` and `velocity` are three numbers.** They are `[x, y, depth]` as the state holds them [B02], and a formula that gives two for a deep thing is refused when the movie is read. A `state` value may be a triple.

**[B13] A spring on a deep thing pulls in depth.** Its anchor's depth is the named thing's, or the third number of a written point, 0 where two are written. Gravity stays a pair, down the picture: nothing falls toward the viewer.

**[B14] A deep thing's course, run and trace carry its depth.** `Drawing.run` offers `depth` among a deep thing's keys, `liven trace` prints it, and the guides draw its course where the camera sees it [F12].

**[B19] `impact` and `squash` reach into depth.** Materials records how hard each flat body was struck and reads it as `impact('<name>')`, `[when, speed]`, with `squash('<name>')` the curve of how the thing deforms after [F17]. This arc records the same for a deep thing: its change of speed at a contact with a plane or another deep sphere, in the three axes. Both readers then answer for a deep thing with nothing else changed.

**[B20] A lofted ball with a material squashes by itself.** A mesh in a simulated use, with no written `press` and no `frame.press`, is pressed in each frame by its resting give plus `squash` of its use, times its height: Materials' two numbers through Grounding's one rule. So a `rubber` ball flattens as it lands and recovers, a `jelly` one quivers, and a `metal` one does nothing, with no formula in the movie. A written `press` or `frame.press` wins and the engine adds nothing to it. A thing with no material is not squashed. A billboard disc is not a mesh and does not squash here [B03]; flat squash by `scale` is a movie's formula over `squash`, and the jauntiness work's to make a default. A ball squashes against its floor alone, not a wall.

### Both

**[B15] No picture that exists changes.** A thing that does not write `depth = true` and a movie that writes no `planes` take today's path through every step, and the flat simulation's bits are what they were. `./check-looks` stays green with nothing accepted but the reel's own new look, and the existing physics tests, the baked fireworks' fixtures among them, pass untouched.

**[B16] The bake stays one bake.** Deep and flat things share the store, the checkpoints, the budget and the rate. A deep thing costs three numbers where a flat one costs two.

### The reel

**[B17] The room's planes get names and materials.** `reels/props/room.toml` gives an `id` to its back wall, side walls and ceiling [F15] and a `material` to each plane, `wood` for the floor and `stone` for the walls, and `Examples/props/room.toml` the same, which changes no picture.

**[B18] The Motion reel is `reels/motion.liven`, five passages, each a Before shot then an After shot as Ground's reel is.** One movie holds both halves because the switch is the thing's [B01].

1. **A ball in a room.** Before: a ball dropped in front of the room, bouncing in the picture's plane off the picture's edges, the room a backdrop. After: the same ball, lofted and `rubber`, dropped at the back, bouncing forward across the floor and off a side wall, growing as it comes, its shadow under it, its contact patch appearing at each landing and the ball squashing there by its material alone [B20].
2. **A dozen balls.** Before: twelve balls poured into a flat heap against the frame's bottom. After: twelve poured into the room, four each of `rubber`, `metal` and `clay`, striking one another in depth and spreading across the floor, each coming to rest as what it is.
3. **What the floor is.** Before: a `rubber` ball dropped on the room's `wood` floor. After: the same drop with the floor's entry written `material = "cloth"`: it lands, squashes once and stays [B08].
4. **Off the edge.** One shot: a ball rolls forward across the floor, passes its open front edge and falls out of the picture.
5. **Everything together.** One shot: the lofted egg, `jelly`, dropped into the room among the vases, turning by its speed, squashing and quivering as it lands, its true shadow and patch under it, the camera following it by `world`, the shutter open.

One frame of passage 2's After shot is the look `reel-motion`.

---

## Open Questions {#open-questions}

- **Does a member in depth simulate today, in the flat?** [F08]. The keys allow `physics` on its use, but none was run. If its skeleton's root does not follow a simulated place, the arc makes it follow before any lofted ball can be drawn. The squash needs a lofted ball [B20], so there is no falling back to a billboard disc: if it proves more than a line, it is still this arc's work.
- **How should a ball look when it lands near the camera?** A billboard disc is a perfect sphere's outline from every side, flat-toned; the lofted ball is toned by the light and is the only one that squashes [B20]. Both are offered [B03]. The reel's first passage uses the lofted ball; which the dozen of passage 2 use is a look to settle on the first render, not in the engine.
- **Does a simulated use's `floor` follow it?** The ball's shadow, patch and `press` all read its use's `floor` as the thing stands in each frame. Ground and Grounding drew them under things moved by acts and routes; none was drawn under a simulated place.

---

## Non-goals {#non-goals}

- **Rigid bodies that tumble, stack or carry spin.** Ruled out of the sketch as a re-architecture: it needs orientation, inertia and a contact solver that holds a stack still.
- **Boxes in depth.** [B03]. An unturned brick is neither what a box does nor worth its own contact cases.
- **A flock in depth.** `flock` beside `depth = true` is refused. It is the same three rules with one more term and can follow, but it is a second feature with its own look to judge, and this arc is already the largest.
- **Deep things inside canted groups.** [B04]. A ball rolling on a tilted card's own axes is a change of space at every step.
- **Flat and deep bodies meeting.** [B01]. A rule for what a flat circle is in depth would have to change what flat movies do.
- **Gravity toward or away from the viewer** [B13], **and a plane that moves.** A plane is read where its shape stands at each step, so a slow door works by accident and a fast one tunnels; nothing is promised of it.
- **Squash from anything but a material's numbers.** A ball flattens by its `give`, its `ring` and how hard it struck [B20], against its floor alone. Rigidity and viscosity worked out in the simulation are later, and nothing of them is here.
- **Collision with a mesh's or a form's true shape.** A member in depth is a sphere of a written radius [B03]. The walker does not kick the ball.

---

## Exit {#exit}

**An arc, `liven-depth-motion`,** to be opened after `liven-materials` has landed, on the user's word. Its work in the order it would land:

1. The state's third number: `depth` and its speed in `SimulationState` and the store, carried through a step, the checkpoints and a re-step, with every flat thing's bits held equal by the existing tests [B02], [B15], [B16].
2. `depth = true` on a thing's `physics` with its refusals [B01], [B03], [B04], the handover and the handback in depth, and the simulated depth reaching the pose [B02].
3. Contacts in depth: sphere against sphere [B10], then `[physics] planes`, a plane's material and its written numbers combined by Materials' rule, the box test on a plane's own axes and the crossing between steps [B06] to [B09], tested by numbers: a ball dropped on a floor comes to rest on it, one thrown at a wall comes back, one rolled off an edge falls, a fast one does not pass through, and the same ball rises less from a `cloth` floor than from a `wood` one.
4. The readers: `world_vel`, a deep thing's `step` formulas and springs, `hit` and `overlaps`, the run, trace and course [B11] to [B14], `impact` and `squash` for a deep thing [B19], and a lofted ball's press from them, tested by numbers: a `metal` ball's press stays 0, a `rubber` one's rises at a landing and returns [B20].
5. The first and third open questions, a member in depth under `physics` and its `floor` following it, settled.
6. The room's `id`s and materials [B17], then the reel `reels/motion.liven` and its look [B18].
7. The documents: `docs/liven.md` on physics in depth, an example beside `Examples/bounce.liven`, `liven behaviors`' physics four checked for what they say, and `CLAUDE.md`'s layout, `reels/` among it.

It ends by rendering the reel with `just reel motion` and reporting the reel's two paths, `reels/out/motion.mp4` and `reels/out/motion.png`, with one sentence for each passage saying what to look at, and how each open question settled.

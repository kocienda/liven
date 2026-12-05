# depth-mannequin

## The question

Does a bare mannequin, built on a skeleton in depth with flat Neomod flesh, read well as it walks in from the side, turns toward the viewer and turns around on a flat 2D set, and what does a frame of it cost?

What would answer it: a turnaround in which every one of eight views is plainly the same solid body turned, with no view that reads as a flat figure squashed; a walk whose planted foot stays put and whose far limbs read as far; a scene in which the figure walks in in profile, stops, turns to face the viewer and turns away, with no frame of either turn reading wrong; and measured numbers for what the figure adds to reading a movie and to drawing a frame.

The figure is bare on purpose: no face, no clothes, no hair. An artist's jointed mannequin in enamel, on a set that is deliberately flat.

## References

None. No outside picture was used. The technique of a skeleton in depth seen through one view was taken from the hand prototype kept in `spikes/target-frames/reference/hand-prototype/` (`props/hand3.toml`), which was posed when the movie was read; this figure moves in time.

## Round 1

### What was built

`props/mannequin.toml`, one cast member of 45 shapes and 195 `frame` formulas.

- **A skeleton in the body's own space**, in heads: X to the figure's left, Y up from the floor, Z out of its front. Pelvis, waist, chest, neck and head on the spine; each side's shoulder, elbow, wrist and hand tip, and hip, knee, ankle, heel and toe. The figure is 7.5 heads tall with a head a little large for it.
- **A walk from a phase.** Each foot is planted for 0.6 of the cycle and in the air for 0.4; planted, it goes back under the body at exactly the body's pace, and in the air it is carried forward with its speed eased to nothing at both ends, so it meets the floor still. The knee is found from the hip and the ankle (two bones, bent forward), so it bends on the passing leg with nothing written for it. The hips rise over the planted leg and sink as the legs spread (0.2 head), the arms swing against the legs (21°, the forearm bent more on the forward swing), the chest turns 9° against the hips, and the trunk leans a little into the walk. A stand it blends to by one number.
- **One view.** A yaw about the vertical, a camera looking down 12°, and a small push of what is nearer away from eye height (`near`), up and down only. Both were tried with and without: with no pitch the feet lie on one line and a front view has no floor; with both, a foot nearer the viewer stands lower in the frame.
- **Flesh.** Limbs are round-ended bars, each bone a bar and a shorter, thicker bar over its top, which is the taper. The pelvis and chest are blocks whose shown width is `a·|cos| + b·|sin|` of the yaw, wide from the front and about 0.69 as wide from the side, each with a **front plate** in the lit enamel that crosses the block as it turns, narrows to nothing at the side and is gone from behind. The head is an egg with a face plate that does the same, and a nose that sticks out past the head in profile. A waist in brass between the blocks.
- **Tone.** Three tones and no line: `cream` for what is lit (the front plates, a near limb), `cream-shade` for a side and for a limb level with the body, `steel` for a far limb. So light means front and near, and the back view is all in the side tone.
- **A contact shadow**, one flat dark ellipse under the middle of the two feet, widening as they spread.
- **Three channels in time**, each up to five keys `[time, value]` eased from key to key: `x0…x4` where the root stands, `yaw0…yaw4` which way it faces, `walk0…walk4` how much it walks. The phase is the distance gone along `x` over the stride, so the feet are planted whatever the easing does. A walk of a whole number of half strides ends with one foot under the body and the other passing it, so stopping only sets a foot down.

### The three movies

- `turnaround.liven`: eight stills, `yaw_000` to `yaw_315`, one large figure each.
- `walk.liven`: twenty-four stills, eight phases each from the side (`side_0…7`), from three quarters (`quarter_0…7`) and toward the viewer (`front_0…7`).
- `scene.liven`: 10 s at 30 fps, 1920 by 1080. A flat set: wall, floor, a doorway, a window, a sideboard with a lamp, and a wing flat at the left. The figure comes out from behind the wing by the doorway in profile, walks two and a half strides, stops (3.4 s), turns to face the viewer (3.6 to 4.8 s), holds, turns round the other way to face the wall (6.4 to 8.2 s) and holds. Eleven stills.

### What the sheets show

Looked at: each movie's sheet and the index at full size, three stills of the scene at 1920 by 1080, and two close strips of the turns alone (12 frames of the turn toward, 18 of the turn away) drawn from a scratch movie.

**Reads well**

- **Three quarters, front and back three quarters.** These are the strongest views. The lit plate on the chest and pelvis sitting off to one side with a strip of side tone beside it reads at once as a block turned, not as a figure squashed; the near arm in cream over the side tone and the far arm in steel behind it settle which is which.
- **Which way it faces, from any yaw.** Front: lit plates and a lit face. Side: a nose and feet pointing one way, no plate. Back: no lit plate anywhere. Nothing needs a face.
- **The walk from the side and from three quarters.** The passing knee bends, the far leg and arm read as far by tone, the lean and the counter-swing of the arms are there. In the side view it is the best thing on the sheets.
- **The feet stay planted.** Read as numbers, not judged by eye: `liven trace scene.liven man/foot-l --key at` gives the left foot at x 221.6 from 0.1 s to 0.9 s to the hundredth of a pixel while the body travels about 180 px, and the right foot at 753.6 from 1.9 s to 2.7 s. (The first version scaled x by nearness about the root and the planted feet crept 3 px; that is why `near` is up and down only.)
- **Both turns in the scene.** Stepped through at 0.1 s: no frame reads wrong. An arm changes from before the body to behind it while it lies at the body's edge, so the change does not show.
- **The mix itself.** A turning solid figure in front of a flat wall, a flat window and a flat sideboard looks deliberate rather than mismatched.

**Weak**

- **The pure side view is a pole.** The chest block from the side is 1.08 heads wide and the arm hangs down its middle, so the profile is a column with a head; there is no chest, no seat, no shoulder mass. The blocks are symmetric front to back, so in profile only the nose and the feet say which way it faces. It wants a chest that is deeper high up and a pelvis that goes back.
- **The walk toward the viewer barely reads.** With a nearly flat view a step toward the viewer moves a foot a few pixels down, and the swing of the arms shows only as a small change of length. The eight `front` stills look much alike. It needs the figure to grow as it comes (the root's depth scaling it and moving it down the floor), which this round does not have.
- **The back view is one tone.** Everything is `cream-shade`, so the pelvis and the thighs merge into one mass and only the gaps beside the arms draw the figure. A second plate on the back, or a tone for the back between side and far, would fix it.
- **The taper is a step.** A thicker bar over the top of a thinner one gives a shoulder in the outline at mid thigh and mid forearm rather than a taper.
- **The turn is a turntable.** The figure turns about its vertical with both feet sliding round on the floor. A person steps round. Nobody would mistake it for more than a mannequin on a stand, which suits a mannequin and will not suit a person.
- **The nose is a peg.** It says the direction, and looks like a peg.
- **The arm at the top of its forward swing is stiff** in `side_1` and `side_2`.
- **No hip turn and no weight shift** from side to side, so the front walk has no sway.
- **The easing is one curve.** A channel eases in and out between every pair of keys, so the walk starts slowly and cannot be held at an even pace across three keys.
- **The contact shadow is faint** on the dark floor.

### What it costs

Release build, Apple M4 Max (16 cores), each figure the middle of three runs for `check` and the two runs of `render` agreeing to 0.01 s.

| Measure | With the mannequin | The set alone |
|---|---|---|
| `liven check turnaround.liven` (8 figures, 17 frames) | 0.89 s wall, 6.8 s CPU | |
| `liven check walk.liven` (1 figure, 49 frames) | 0.50 s wall, 4.3 s CPU | |
| `liven check scene.liven` (1 figure, 301 frames) | 3.08 s wall, 33.0 s CPU | 0.04 s wall, 0.02 s CPU |
| `liven render scene.liven` to H.264 (301 frames) | 7.47 s wall, 40.0 s CPU | 1.22 s wall, 0.8 s CPU |
| ms a frame, whole render | 24.8 | 4.1 |
| `pictures:` | 301 in 301 frames | none printed (one picture); 301 in 301 with a moving dot added, still 1.22 s |

So one mannequin adds, in the scene:

- **To reading the movie: 3.0 s of wall time, 33 s of CPU, for 301 frames.** That is 10 ms of wall and about 110 ms of CPU a frame, all of it the sweep that works every `frame` formula out at every frame. A 10 s scene with one figure takes 3 s to open where the set alone takes 0.04 s.
- **To drawing: about 10.8 ms a frame** more than the set (7.47 − 3.04 of reading − 1.22 of the set, over 301 frames), and about 23 ms of CPU a frame, though a frame is 45 small flat shapes.
- **Formulas:** 45 shapes, 195 `frame` formulas a frame. Each works the whole chain out for itself: three channels, then one or two joints of the skeleton through the view, about 60 to 110 function calls a formula, so some 15,000 to 20,000 calls a frame. Of the 195, 75 belong to the fifteen back copies of the draw-order fake and 15 more are the `opacity` on the copies that stay; with `z` a `frame` key the figure is 30 shapes and 120 formulas where only the limbs take a `z`, 135 where every shape does.

How it got there, since the dead ends are findings:

- **First version: joints kept in unseen things and read with `at(…)`.** Twenty invisible discs stood at the projected joints and the flesh read them. `liven check` of the turnaround took 11.4 s of wall and 70 s of CPU for 248 figure-frames, 280 ms of CPU a figure-frame, and the walk sheet had not finished after 22 minutes of CPU. A read is not kept for the frame: measured on a scratch movie, each `at('name')` costs about 20 µs and works the read thing's own formula out again, so a chain of reads multiplies.
- **Second: every formula works its own chain out.** Ten times faster at once (7 s of CPU for the same sheet).
- **Third: the channels.** As lists of points read by `sum` and `item` a channel of four keys cost about 0.7 ms a formula, most of the whole. As five point params read by an `if` that works out only the stretch the time is in, the scene's reading fell from 51 s of CPU to 33 s.
- A scratch movie of 200 shapes says a function call, built in or the file's own, costs on the order of 10 µs of CPU when the sweep is spread across the cores. That, times the calls above, is the cost.

## Round 2

Since round 1, five arcs landed that answer its Faked list: draw order in time (`frame.z`), a value of a frame worked out once (a `let` that reads `t` or a moving param is kept a frame), a limb's ends and widths and a path's points by formula with points in depth (`roty`, `rotx`), params moved in time (`[[go]]` with `params`), and a scene's own light (`[light]`, a limb's `lit`, `floor`, `shade`). Round 2 takes every round 1 fake out and rebuilds the figure on them, and takes on round 1's weak points.

### What was built

`props/mannequin.toml`, rewritten: 41 shapes (11 of them hidden outlines), 122 `frame` formulas, and a `bingo` block of 90 definitions.

- **The skeleton is `let`s, posed once a frame.** Every joint is a `let` that reads the moving params, so the engine works it out once a frame for the sprite and every shape reads it. A joint is kept as four numbers, `[sx, sy, d, k]`: where it is drawn, its depth toward the viewer, and how much its nearness enlarges it.
- **A camera with perspective.** The body is turned by its yaw, stood at its root `[x, 0, z]` in the world, looked at from `eye` heads up and `camera` heads away, pitched down 12°, and drawn smaller the farther it is. The root moves in the world, not in the frame, so a planted foot stays put however far the figure goes, and a figure walking toward the camera grows and comes down the floor. The world's origin is drawn at the sprite's place.
- **Depth for order and tone is taken before the pitch.** Taken after it, the pitch pushes every lower point back, and the first draw put the hips behind the chest and toned both legs far in the front walk.
- **Flesh is `limb`s by their ends**: a thigh, a shin, a foot, an upper arm, a forearm and a hand, each with a width at each joint scaled by its nearness, a swell on the thigh and shin, and `lit = 0.6`, so each is split along its bone into lit and shade by the light. A far limb (its root a third of a head behind the spine) takes the third tone, `shade('$skin', 1.25)`, whose shade side is a tone deeper again.
- **The chest and pelvis are solids.** Each is eight corners, a ring at the top and one at the bottom, so a block can be deeper at the top than the bottom: the chest is 1.0 head deep at the shoulders and 0.73 at the waist, and the pelvis's seat goes back 0.6 behind its front. Its five faces (front, two sides, back, top) are hidden paths `through` their corners as drawn; their union, rounded, is the block in its shade tone; and over it each face that is lit is painted, clipped to the union. Of the side faces that show, the one turned most to the light is lit and the others are in shade, which is Neomod's rule for a block; the top is lit where it faces the light at all.
- **The head** is an egg with a crescent of shade away from the light (the head less itself moved toward the light, by `op = "subtract"`), and a short nose that throws a cast shade on it (`cast`, `onto`, `reach`).
- **Draw order is each shape's depth**, by `frame.z`: a limb's is its middle's, a block's its corners' mean plus a bias (the pelvis is put a quarter head forward so a thigh at rest is behind it and a thigh swung forward comes over its lower edge), the nose's the head's plus how far its tip is ahead.
- **The contact shadow is the engine's**, `floor = "floor"` on the sprite.
- **The walk** adds a hip sway over the planted foot (0.07 head) and a pelvis that counter-turns against the chest. **A turn is taken on the feet:** `march` takes the stride out of the step and leaves the lift, and `steps` adds whole steps to the phase, so the feet lift one after the other while the yaw goes round; the hip drop and the arm swing are held down while marching.
- **What it does in time is params eased by `[[go]]`s**, each with its own curve: `x`, `z`, `yaw`, `walk`, `dist` (how far it has walked, moved in the same go as the root so the phase follows the distance), `steps` and `march`.

### The three movies

All three are scenes now, with `[light]` (the manner's upper left) and a floor.

- `turnaround.liven`: eight stills, `yaw_000` to `yaw_315`.
- `walk.liven`: twenty-four stills, eight phases each from the side, from three quarters and toward the viewer, each row a sprite walking on the spot.
- `scene.liven`: 11.5 s at 30 fps, the same flat set, lit. The figure comes out from behind the wing in profile at z -3 and walks seven half strides to the middle (0 to 3.4 s); steps round to face the viewer (3.6 to 4.8 s); walks three half strides toward the camera to z 2.7 (5.2 to 7.6 s), growing from 0.86 to 1.07 of its size; and steps round the other way, two steps, to face the wall (8.2 to 9.8 s). Twelve stills.

### What the sheets show

Looked at: the index and each sheet at full size, three turnaround stills and four scene stills at full size.

**Reads well**

- **The blocks read as solids at every yaw.** In three quarters the lit side and the shaded front meet at a hard edge, which is Neomod's block and reads at once as a box turned. The chest deeper at the top and the pelvis's seat fix round 1's pole: the profile has a chest and a seat.
- **Tone says near and far by itself.** The far leg and far arm in the third tone, the near ones lit, each limb with its shade strip: with no line anywhere, the side walk reads as clearly as round 1's best sheet, and now has a body.
- **Toward the camera reads in the scene.** The figure grows and comes down the floor as it walks; the eight `front` stills of the walk sheet, on the spot, still look much alike, which is what a walk toward the viewer on the spot looks like.
- **The front walk's thigh comes over the pelvis** as it swings forward, and goes back behind it, from the order alone.
- **The stepped turns** read as a person stepping round, not a figure on a turntable.
- **The feet stay planted**, read as numbers: `liven trace scene.liven man/foot-l --key from --every 0.0333` holds the left heel at x -492.97, y -95.12 from 1.47 to 1.73 s, to the hundredth of a pixel, and at each plant of the walk in and the walk toward.
- **The contact shadow** sits under the feet and widens as they spread.

**Weak**

- **Front and back are the same tones.** The light comes from the viewer's side, so the back of a figure turned away is lit as its front was; which way it faces is told by the nose, the feet and the knees alone. It is right by the light, and Neomod accepts it, but a back view would read better with a seam or plate of its own.
- **A planted foot swivels in a stepped turn.** The planted foot turns about the root with the body: the right heel slides 15 px while planted in the first turn (4.03 to 4.37 s). It reads as a stepping turn at speed; stepped through, the planted foot skates.
- **The nose from the front** is a pale blob with a dark notch of cast shade beside it, which reads as a mark on the face more than a nose. In three quarters and profile it reads.
- **Hairline seams** show between two lit faces of a block where they meet, as on the top edge of the chest, and a few corners of a block's outline stay sharp where a lit face reaches them.
- **A hand is a bar** going on from the forearm.
- **The pelvis reads as shorts**, a box, which suits a mannequin.

### What it costs

Release build, Apple M4 Max (16 cores), each figure the middle of three runs (`check`) or the agreement of three (`render`).

| Measure | Round 2 | Round 1 | The set alone |
|---|---|---|---|
| `liven check turnaround.liven` (8 figures, 17 frames) | 0.20 s wall, 1.0 s CPU | 0.89 s wall, 6.8 s CPU | |
| `liven check walk.liven` (3 figures, 49 frames) | 0.17 s wall, 1.0 s CPU | 0.50 s wall, 4.3 s CPU (1 figure) | |
| `liven check scene.liven` | 0.31 s wall, 2.8 s CPU, 346 frames | 3.08 s wall, 33.0 s CPU, 301 frames | 0.04 s wall |
| `liven render scene.liven` to H.264, Core Graphics | 1.71 s wall, 3.9 s CPU, 346 frames | 7.47 s wall, 40.0 s CPU, 301 frames | 1.19 s wall, 0.7 s CPU |
| ms a frame, whole render | 4.9 | 24.8 | 3.4 |
| `liven timing`, one picture | about 2 ms | | |

So one mannequin now adds, in the scene:

- **To reading the movie: 0.9 ms of wall and 8 ms of CPU a frame**, where round 1 took 10 ms and 110 ms: twelve times less wall, fourteen times less CPU. The skeleton kept a frame is most of it: round 1 worked the chain out once a formula, some 15,000 to 20,000 calls a frame, and now once a frame.
- **To drawing: about 0.6 ms a frame** over the set (1.71 − 0.31 of reading − 1.19 of the set, over 346 frames), where round 1 added 10.8 ms. Most of a render is the H.264 encoding, which the set alone pays.
- Under the GPU painter the same render took 3.1 s against Core Graphics' 1.7 s (the set alone 1.6 to 2.1 s), so for a movie written out, reading back from the GPU costs more than it saves here.

### The answer so far

Yes, on both counts. A bare mannequin on a skeleton in depth, in flat Neomod enamel, reads as one solid body turned at every yaw, walking from the side, from three quarters and toward the camera, and stepping round, on a flat set that looks deliberate. And it costs about a millisecond a frame to read and under one to draw, so a scene can hold several.

### Questions for the user

1. **The blocks.** Are flat-faced blocks with a rounded outline, lit on the side most turned to the light, the right body for a Neomod mannequin, or should the chest and pelvis be rounder (more faces, or an egg as the head is)?
2. **Front against back.** Is a back that reads as lit as the front acceptable, or should the back carry a mark of its own (a seam down the spine, a darker back plate)?
3. **Turning.** Is a marching turn enough, or should a turn plant one foot and pivot on it, with the planted foot held still in the world?
4. **What next.** Is the question answered, so the spike graduates (the figure into a cast, the camera and the solid block into a brief), or is there another round to draw first, such as two figures passing each other, or a figure walking round a thing on the floor?

### The review of round 2 (2026-12-05)

The user's answers, in their words where it matters:

1. **Stop refining the mannequin.** "Why are we still using this very lo-fi mannequin? When do we start seeing what a real individual would look like? I don't want to refine the mannequin very much, given that we have much nicer designs on tap." The mannequin answered its question, that a skeleton in depth with flat Neomod flesh reads and is cheap. Round 3 puts a real individual, the target-frames individual (`spikes/target-frames/props/individual.toml`), on the depth skeleton. The blocks are not refined further.
2. **The back has a mark of its own, and so does every part that has a front and a back.** "Back should have a mark of its own. What else should?" Round 3 gives each part a front and a back that differ, so a figure turned away reads as turned away without a face: the head (face and nose against the back of the hair, the ears seen from behind, glasses' temples), the garment (a placket, buttons or a neckline against a plain back with a yoke seam or a collar's band), trousers (a fly against back pockets and a yoke), shoes (a toe against a heel and heel counter), hands (the palm against the knuckles and nails), the knees against the backs of the knees.
3. **The most natural turn.** "I want the more natural option... If there's something even more natural, that's what I want." Neither marching on the spot nor one planted pivot is how a person turns. A person turns from the top down and steps round under it: the eyes and head lead, the shoulders follow, then the hips, and the feet come last in two or three steps; the planted foot pivots on its ball and is held still in the world while the other steps out toward the new direction and the first closes to it. A turn out of a walk is not a stop and then a turn: the path curves into it. Round 3 draws that: the head, chest and hips each with their own yaw, lagging one another, and footsteps planned in the world, each foot set down at a place and a heading and held there until it lifts.
4. **One more round, then graduate into a cast.** "I do want this to graduate into a cast, but I think we need one more round before we do that." Round 3 is that round.

## Faked

Each thing done by hand because the engine cannot do it, and what the engine would have to do instead.

### Gone since round 1

Round 1 faked eight things. Five are gone from the member, each answered by an arc that landed between the rounds:

- **Draw order in time** (round 1's fifteen doubled shapes): `frame.z`, from `liven-draw-order-in-time`. Every shape of the member takes its depth as its `z`, and the order is right within the sprite, which is all this member needs. A rigged figure, whose arm is a part, is sorted across its parts by the same arc, which round 1 asked for.
- **No point in depth**: `[x, y, z]`, `roty`, `rotx`, from `liven-outlines-by-formula`.
- **Nothing kept for a frame**: a `let` that reads `t` or a moving param is worked out once a frame for the sprite, from `liven-frame-once`. It is why reading fell fourteenfold.
- **A limb by its ends, an outline by formula**: `frame.from`, `frame.to`, `frame.width` on a `limb` and `frame.through` on a path, from `liven-outlines-by-formula`. The taper is a limb's own two widths, not a second bar.
- **A param in time**: `[[go]]` with `params`, from `liven-params-in-time`. The fifteen keyed point params and the easing written in the member are gone; each move has its own curve.

And the contact shadow, an ellipse drawn by hand in round 1 and not counted among its fakes, is the engine's `floor`, from `liven-scene-light`.

The other three, the plate on a block, the floor's depth and the set's flats, are below in their round 2 shape.

### 1. A solid block is eleven shapes

A chest or a pelvis is five hidden paths `through` its faces' corners, a path built by `op = "union"` of them for its outline in shade, rounded by its `radius`, and five more paths, one a face, painted over it, clipped to it, each shown by `frame.opacity` where the face is the lit one. Which face is lit is worked out in the member (`fsc`, `fmax`, `faceshow`): the camera's view of each face's normal, then the light. Neomod's second rule for a block, that while both faces still face the light the shade is a narrow strip at the far side, is not drawn. Where two lit faces meet, a hairline seam shows.

*The engine would need:* a solid, eight corners given by formula, painted by its faces as the light and the camera see them: its outline rounded, a face toward the camera lit or in shade by the manner's rule for a block, with no seam between two faces of one tone. That is one shape and one formula where this is eleven shapes and twenty-two formulas, and the narrow strip would be the engine's to draw once.

### 2. The camera is the member's own, and the set is not in it

The perspective is written in the member (`cam1`, `cam2`): `project` draws a nearer point farther from a line, not smaller. And the set does not share the camera: the floor is a flat rect, the wall's foot, 6 heads behind the middle, was worked out by hand from the member's camera to stand at y 754, and a second figure, or a chair on the floor, would have to carry the same camera in its own formulas.

*The engine would need:* a scene's camera, stated once as its light is (an eye height, a pitch, a distance), which `project` reads to give a point its place and its scale, so a figure, a prop and the set's floor lines are drawn through one view.

### 3. A joint is four numbers in a list

A joint carries its place, its depth and its scale together, which is no point Bingo has, so it is a list of four read by `v[0]` to `v[3]`, through readers of the member's own (`pt`, `dz`, `kd`). It works; it is listed because the camera of item 2 would give the scale with the place.

### 4. A head's crescent is a hidden disc subtracted

The crescent of shade on the side of the head away from the light is the head less a hidden copy of it moved toward the light, by `op = "subtract"`. *The engine would need:* `lit` on a `disc`, as a limb has it: the side away from the light in shade, with a hard edge. Neomod's head rule ("A head has a crescent of shade at its side away from the light") would then be one key.

### 5. A planted foot swivels in a turn

Planted feet are placed in the body's space, so while the yaw goes round a planted foot goes round the root with it, sliding 15 px in the first turn. *The member would need* the yaw at the moment the foot was set down, to hold the foot there in the world while the body turns over it. That moment is when the foot's phase crossed 0, which follows `dist` and `steps`, both eased by gos, so it cannot be found from the phase now; it is a value of an earlier moment, which `at_time` reads only at a time already known.

### 6. The set's flats

As in round 1: the doorway is a dark rect on the wall, and the figure comes out from behind a wing flat drawn after it in the file. This is the set being flat on purpose.

### What fought the drawing in round 1, apart from the fakes

- `liven check` prints a line a shape and no summary alone, 66 lines for the scene.
- A template's `radius` reaches a `disc` that is `like` it, and is refused there; the two discs write their keys out.
- A `line` takes no `at`.
- A sheet draws a movie's one still at 360 px, so a turnaround of eight figures in one frame is unreadable on the index; the turnaround and the walk are a still a figure, at two frames a second, by moving a row of sprites a frame a second.
- A rounded rect's `radius` is held to half its shorter side, which is what makes a bar of a `rect` with `radius = 9999`; that is relied on and nowhere said.

### What fought the drawing in round 2

- `n` may not name a `fn`'s parameter, since it is the count under `each`; the refusal says so.
- `x()`, `y()` and `z()` take a point and not a list, so a joint of four numbers needs readers of its own.
- A depth taken after the camera's pitch orders the parts wrong (see "What was built").
- A path built by `op` takes no `frame.color`, so a block's outline is one tone and its lit faces are painted over it rather than the outline changing.
- `liven check` still prints a line a shape: 41 a figure, 330 for the turnaround.
- `liven trace` prints every 0.25 s unless `--every` says otherwise, so a plant is read with `--every 0.0333`.
- Gos on one sprite that start together and ease different params run side by side, as they should.

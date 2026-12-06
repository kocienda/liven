# depth-mannequin

## The question

Does a bare mannequin, built on a skeleton in depth with flat Neomod flesh, read well as it walks in from the side, turns toward the viewer and turns around on a flat 2D set, and what does a frame of it cost?

What would answer it: a turnaround in which every one of eight views is plainly the same solid body turned, with no view that reads as a flat figure squashed; a walk whose planted foot stays put and whose far limbs read as far; a scene in which the figure walks in in profile, stops, turns to face the viewer and turns away, with no frame of either turn reading wrong; and measured numbers for what the figure adds to reading a movie and to drawing a frame.

The figure is bare on purpose: no face, no clothes, no hair. An artist's jointed mannequin in enamel, on a set that is deliberately flat.

## References

None. No outside picture was used. The technique of a skeleton in depth seen through one view was taken from the hand prototype kept in `spikes/target-frames/hand-prototype/` (`props/hand3.toml`), which was posed when the movie was read; this figure moves in time.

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

## Round 3

Drawn 2026-12-05, to the review of round 2: the target-frames individual on the skeleton in depth, cast as Jobs, with a front and a back to every part and the natural turn.

### What was built

`props/individual.toml`, a new member: 89 shapes, each with one `frame` table, under a `bingo` block of about 170 lines. The mannequin's file stays beside it as the reference for the skeleton and camera, and no movie uses it now.

- **The measures and the look are the individual's.** Every length, width and girth is a param with Jobs's value from `[template.jobs]`: he stands 234 units, 5.1 of his own heads, with the long legs, narrow shoulders and large head of the flat drawing. His colors are the template's: the black top with its mock collar, the jeans, the pale sneakers, the gray hair, the round wire glasses.
- **The camera, the light and the flesh are round 2's**, in the individual's units (camera 750 away, eye 156 up, pitch 12): limbs with `lit`, the far tone for a limb behind the body, order by `frame.z`, `floor` for the contact shadow.
- **The trunk is two limbs, not blocks.** The chest and the hips are each a limb on the middle line whose width is worked out from the mass's width and depth by its heading, so it is wide from the front and narrow from the side. A slope from the neck to each shoulder and a short limb from front to back round the shoulders in both views.
- **The head is a skull in depth.** The skull is an ellipsoid drawn as a disc in the hair's color. The face is a patch of skin on its front whose edge is the hairline: a ring of twelve points on the skull, each drawn through the camera. A ring point the camera cannot see is moved out past the skull's edge on the side the face is turned to, and the patch is clipped to the skull, so what shows is the face as far as the hairline and the skull's edge. A jaw limb under it carries the chin forward. Each feature stands at a point of the skull's surface (the eyes' whites from corner to corner, the irises, lids, brows, the mouth on the jaw) and is shown while that point faces the camera; a line between two surface points foreshortens by itself. The nose, the ears and the glasses' arms stand proud of the skull and go under it when their side turns away.
- **Fronts and backs.** Head: the face against the hair, the ears and the glasses' arms from the side and behind. Top: the collar's foot dipping to the pit of the neck in front; a seam from shoulder to shoulder behind. Jeans: a fly, a button and two pocket edges in front; two stitched pockets and the maker's patch behind. Knees: a worn pale patch in front, two creases behind. Shoes: a toe cap and two laces in front, a tab at the heel. Hands: the knuckles' line and nails on the back, a crease on the palm, and the hand drawn narrow seen on edge. Each mark is a shape of its own, shown by which way its part faces.
- **The route, and the natural turn.** Where he goes is a route on the floor, written once on the sprite: up to eight stretches, each a length in half strides and a turn in degrees, traveling or standing. A movie moves ONE param in time, `u`, how far along the route he is. From `u` the member works out:
  - the root's place and the hips' heading, the route's at `u`;
  - the chest's heading, the route's about 0.65 of a half stride ahead, and the head's, about 1.45 ahead, each held within a limit of the hips, so in a curve or a turn the head goes first, then the shoulders, then the hips;
  - the feet. A foot is set down once a stride, the right at each even half stride of `u` and the left at each odd one, at the route's place and heading there, and it stays at that spot until it lifts; in the air it goes from its last plant to its next. So a planted foot is fixed on the floor, a turn on the spot is steps round (three for a half turn here, the right foot leading a turn to the right), and wherever the route stands for a half stride the feet come together with no rule for stopping.
  - how much he is walking (the bob, the arm swing, the lean), from how far the route travels a half stride either side of `u`.
  A turn out of a walk is a stretch that both travels and turns, so the path curves.

### The three movies

- `turnaround.liven`: as before, eight yaws, a still each, at 700 px.
- `walk.liven`: eight phases from the side, three quarters and the front, the member's `tread` holding the root still while the route passes under it, `u` a formula of the time.
- `scene.liven`: one route and two gos. He comes out from behind the wing in profile, six half strides; rounds a curve of three toward the viewer; comes two more toward the camera; stands; turns round on his feet to face the wall, the head first; and walks three half strides away. 13 s, twelve stills.

### What the sheets show

Reads well:

- **It is the individual, and it is him.** From the front the figure is recognizably the flat Jobs: the build, the top and jeans, the glasses and the gray hair over a high brow.
- **Every yaw reads, and the back reads as a back** without the face: pockets and patch, the seam, the hair, the ears, the heel tabs, the knee creases. Three quarters is the best view: the far lens stands off the cheek, the far arm goes to the third tone, the pocket wraps round the seat.
- **The turn is a person's turn.** In the scene's strip the head is turned at 8.6 s while the chest has begun and the feet have not moved; then the right foot steps out, the left follows, and he walks off. No foot slides: a heel traced through the turn holds to 0.3 px while planted (round 2: 15 px), and that 0.3 is the heel rising.
- **The curve reads** as a walk that bends, the head looking into it.
- **The walk reads** from all three views, the feet landing a stride apart and the body over the planted foot.

Weak:

- **The head in profile is the weakest view.** The nose is a limb hung from the brow, the jaw a round under it, and there is no line of forehead, nose, lips and chin as the flat individual's profile will need.
- **The hands are paddles.** The individual's hand rig did not come across: no fingers, a thumb that is one limb. The marks are there but the hand is not a hand yet.
- **Not carried from the flat individual:** the moods and expressions, the stubble and the lines of age, the menus (other hair, collars, cuts, shoes), the poses `present` and `sit`, the calf. The face is one fixed expression, and sterner than his: the lids and heavy brows read as a frown.
- **The trunk shows its seams.** The chest and the hips are limbs lit in two tones, and where they meet the thighs and the sleeves the bands do not line up. The flat individual had no shade side on the trunk at all.
- **Arms hang stiff** and nearly straight when he stands, and from the front a foot pointed at the viewer is a blob with laces.
- The contact shadow sits to one side of the feet.

### What it costs

Measured as round 2 was, with the release build. The scene is 391 frames now (13 s).

| | Round 2 | Round 3 |
|---|---|---|
| `check` of the scene | 0.31 s wall, 2.8 s CPU, 346 frames | 1.16 s wall, 11.4 s CPU, 391 frames |
| `check` of the set alone | 0.04 s | 0.04 s |
| Render, Core Graphics | 1.71 s (set alone 1.19) | 2.85 s (set alone 1.29) |
| Render, GPU painter | 3.1 s | 4.02 s (set alone 1.84) |
| A whole picture, `timing` | about 2 ms | about 2.4 ms |
| `check` of the turnaround, the walk | 0.20 s, 0.17 s | 0.16 s, 0.62 s |

So this figure adds, in the scene, **2.9 ms of wall and 29 ms of CPU a frame to reading** (round 2: 0.9 and 8) **and about 1.0 ms a frame to drawing** (round 2: 0.6). It is three times the mannequin to read, for 89 shapes against 41 and a route worked out some twenty times a frame, and still a seventh of round 1's bare mannequin. A scene can hold several.

One cliff, found on the way: the route was first a list param, read with `column` and `item`. A `let` that reads a list is never kept, and everything downstream of it lost its keeping with it, so each of some 330 formulas worked the whole skeleton out again: the walk sheet's `check` took 15.9 s and 175 s of CPU, and the scene's over two minutes. Written as eight point params the same route costs the figures above.

### The answer so far

Yes. The individual, built on the skeleton in depth, reads as himself at every angle, walking, curving, turning from the head down on feet that stay where they are put, at a cost a scene can pay several times over. What is left is drawing, not plumbing: the profile, the hands, and bringing the flat individual's face and menus across.

### Questions for the user

1. **Is this him, and is it good enough to graduate?** Which of the weak points must be fixed in the cast rather than here: the profile head, the hands, the fixed face?
2. **The turn.** Is this the natural turn you asked for: the head, then the shoulders, then the hips, on steps that hold the floor? Is its pace right?
3. **Decision 3.** A body in depth draws every angle from one rig, so the rule that bodies are front, side and back only has lost its reason. Confirm that a body may stand at any angle.
4. **The light on the clothes.** The flat individual had no shade side on the trunk. Keep the two-tone bands on the chest and hips, or light the limbs and leave the trunk in one tone?
5. **What graduates.** The whole individual (measures, menus, moods, the hand rig, the poses) rebuilt in depth as the cast's person, or this one man first and the rest after?

### The review of round 3 (2026-12-05)

The user, on the sheets: "The head and nose for these figures is *terrible*. Hands are awful too. What are we striving for here? I don't understand. It seems like we were way better with these earlier renderings... and by *a lot*." Asked: what is going on, and how do we get back to the character fidelity we had.

What went wrong: round 3 did not put the individual on the skeleton. It drew a new, crude figure in his measures and colors. The flat individual's fidelity is in its drawing (a head outline built from the skull's measures, shaped eyes, lids, nose, lips and ears, hair as a drawn shape, a hand of bones, flesh and one skin, flesh with swells), about 4,400 lines of it, and none of that was carried: the head became a disc and a limb, the nose a limb, the hand a limb. So the round proved the motion (the route, the footsteps, the turn from the head down, the cost) and lost the character. The notes above undersold this as "weak points".

The rule for what comes next: the drawing is the flat individual's own shapes, and depth only poses them. The spike does not graduate on round 3.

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

The other three, the plate on a block, the floor's depth and the set's flats, are below. The list is as it stands after round 3: item 1 is what took the block's place, items 4 and 5 are in their round 3 shape, and items 7 to 9 are new with the individual.

### 1. A mass that is wide and deep is a limb whose width is worked out

Round 2's solid block of eleven shapes is gone with the mannequin's blocks. In its place the chest and the hips are each one limb on the middle line, whose width at a heading is `sqrt(wx² cos² + wz² sin²)` of the mass's width and depth (`ew`). It ignores the camera's pitch, it has one shade band where a turned mass would show a narrowing one, and its top is flat, so the shoulder's round from the side is a second short limb from front to back. A point on the mass's surface, where a pocket or a seam stands, is worked out by hand from the same ellipse (`csf`, `psf`).

*The engine would need:* a limb with a depth as well as a width, seen through a camera: its outline from both, and a point on its surface by name.

### 2. The camera is the member's own, and the set is not in it

The perspective is written in the member (`cam1`, `cam2`): `project` draws a nearer point farther from a line, not smaller. And the set does not share the camera: the floor is a flat rect, the wall's foot, 6 heads behind the middle, was worked out by hand from the member's camera to stand at y 754, and a second figure, or a chair on the floor, would have to carry the same camera in its own formulas.

*The engine would need:* a scene's camera, stated once as its light is (an eye height, a pitch, a distance), which `project` reads to give a point its place and its scale, so a figure, a prop and the set's floor lines are drawn through one view.

### 3. A joint is four numbers in a list

A joint carries its place, its depth and its scale together, which is no point Bingo has, so it is a list of four read by `v[0]` to `v[3]`, through readers of the member's own (`pt`, `dz`, `kd`). It works; it is listed because the camera of item 2 would give the scale with the place.

### 4. A head's crescent is a veil

The crescent of shade away from the light is still the skull less a hidden copy of it moved toward the light, but the head is now two colors, hair and skin, and a path built by `op` takes one color and none by formula. So the crescent is black at 18% over both, which is not the manner's rule (a deeper tone of each color with its hue kept). *The engine would need:* `lit` on a `disc`, and a shade that falls across everything clipped to it, each in its own deeper tone.

### 5. A foot fixed on the floor, by a route in eight params

Round 2's planted foot swiveled in a turn, because the member could not know where a foot had been set down. Round 3 answers it in the member: the figure follows a route, a foot's plant is the route's place at a whole half stride, and both the plant behind and the plant ahead are worked out from `u` alone. Nothing is faked in the foot. What is faked is the route: it is eight point params, `r0` to `r7`, a negative length meaning a stretch that stands, because a `let` that reads a list is never kept for the frame (see the cost).

*The engine would need:* a `let` that reads a list param kept as any other is, since a list a sprite hands in is fixed for the movie; or a route as a thing of its own, a path on the floor that a sprite is `along`, read for a place and a heading at a distance, as `along` and `heading` read an outline today.

### 6. The set's flats

As in round 1: the doorway is a dark rect on the wall, and the figure comes out from behind a wing flat drawn after it in the file. This is the set being flat on purpose.

### 7. A face is a ring of points pushed past the skull's edge

The face is a path `through` twelve points of the hairline on the skull. A point on the far side of the skull is moved 60 units out toward the side the face is turned to, by an amount that grows as it passes the edge, and the path is clipped to the skull, so the clip stands in for the skull's edge. It is hidden within 23 degrees of straight behind, where the push has no side to go to. Whether a point faces the camera is worked out from the heading alone, not the pitch.

*The engine would need:* a patch on a solid: an outline given as points on a surface, drawn as far as the surface faces the camera.

### 8. A mark is shown by a test written on each mark

Each mark and feature (a pocket, a lace, a brow) carries its own `frame.opacity`, a comparison of its part's facing with a threshold, and a `frame.z` a hair above its part's. About a third of the member's 89 shapes exist only to be one of a front and back pair.

*The engine would need:* `faces` on a mark as a plane has it, front or back of the part it is on, and `on` to place it in the part's order.

### 9. The hand is a paddle

A hand is one limb, narrow on edge and wide flat, with a thumb and lines on it. The flat individual's hand, bones under flesh under one skin, was not rebuilt in depth; it is the hand pass's work (`notes/liven-method.md`, Next, item 1), and that prototype was already a hand in depth.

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

### What fought the drawing in round 3

- A `let` that reads a list is not kept, and nothing says so: the movie loads and draws, a hundred times slower. `liven check` could note a `let` that reads a moving param and is not kept.
- A path built by `op` takes one written color, so a shade over two colors is a veil.
- With the chest's flat hem two units over the hips' flat top, a pale line showed at the waist in the first sheets; it went when the overlap was made six units. The cause was not looked into.
- A part in one tone has a template of its own beside the lit one; whether `lit = 0` on a shape undoes a template's `lit` was not tried.
- A stretch of the route is two numbers and the sign of its length; a param of three numbers was not tried.
- A go eases one param along one curve, which is all a route needs: the walk in is one go, and the turn and the walk away another.

## Closed (2026-12-06)

The spike's question was answered by round 2: a bare mannequin on a skeleton in depth, with flat Neomod flesh, reads as one solid body as it walks in, turns toward the viewer and turns around on a flat set, at 0.9 ms a frame to read and about 0.6 ms to draw. Round 3 asked another question, the individual on the same skeleton, and that goes on in a spike of its own once the engine's camera and skeleton land (`notes/liven-method.md`, "The next spike, proposed").

Where the findings went: `notes/liven-method.md`, "The depth mannequin spike". The Faked list above is answered by `briefs/liven-engine-in-depth-brief.md` and the briefs it names, which put the camera, the skeleton and the set in the engine.

The two members here keep their own space, with y down. Bingo's points in depth now have y up, and of the functions these members call only `rotx` gives a y-down caller another answer, so each hands it its pitch negated, and each turns the light's y over where it reads it. Every sheet of this spike compares equal with how it drew before.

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

## Faked

Each thing done by hand because the engine cannot do it, and what the engine would have to do instead. The first is to be taken out before the spike is judged.

### 1. Draw order in time (marked `# z-fake` in the member)

`z` is read when the movie is read and is no `frame` key, so draw order cannot change in time. The member is written so the fake comes out in one edit: every shape has one depth formula, named in the comment over it as `# z = …` (`zarm(sd)`, `zleg(sd)`, `ZCHEST` and so on, in the block under "DEPTH"), and only the shapes whose place changes are doubled.

What is doubled, 15 shapes of the 45:

- **Each arm against everything else of the body** (5 shapes an arm: upper arm, its top, forearm, its top, hand; 10 back copies in all). An arm is drawn before the trunk, the head and both legs while its shoulder is level with the spine or nearer, and behind all of them once its shoulder is a quarter head behind the spine. Each arm changes twice in a full turn. In a straight walk it never changes.
- **The two legs against each other** (5 shapes: thigh, its top, shin, calf, foot; the right leg is the one doubled). The nearer leg is drawn before the farther. They change where the yaw passes 0 and 180.

To take it out when `z` is a `frame` key: delete the two blocks headed "THE ARMS BEHIND THE BODY" and "THE RIGHT LEG BEHIND THE LEFT" (15 shapes), and on each of the 15 shapes still marked `# z-fake` replace `opacity = "= …"` with `z = "= <the formula in its comment>"`. Give the other 15 shapes the `z` in their comments, and delete `armfront`, `armback` and `RLEGFRONT` from the block.

What the order has to be, so the engine work can be sized:

- **Within one group is enough for this member.** All 45 shapes are in the sprite's one group; the member has no parts. A `z` worked out in each frame among the shapes of one group draws it right.
- **It will not be enough for a rigged or dressed figure.** As soon as an arm is a part (so a `[[go]]` can pose it, or a hand has a slot that holds a thing), the arm's shapes are in one group and the trunk's in another, and they must interleave: the arm's behind the trunk's in one frame and before them in the next, and a thing held in the hand's slot with the hand. Order would have to be worked out across the groups of one sprite, not inside each.
- **The sprite among the movie's shapes.** Here the figure is always before the wall and behind the wing, so file order does. A figure that walks round a chair needs the sprite's own `z` in time among the movie's shapes.

Order that changes in time and is **not** drawn right in this round, with or without the fake:

- **A leg against the pelvis block.** The legs are always behind it. In the front view a thigh swinging forward should come over the block's lower edge; from behind it should not.
- **A hand against a thigh** in the front and back views, when the arm swings back past the leg.
- **The nose against the head** from behind. It is hidden by `opacity` once the head has turned past the side; with `z` in time it would simply be behind the head.

### 2. No point in depth

Bingo's point is two numbers. A body point is carried as an X beside a point `[Z, Y]`, the turn about the vertical and the projection are written out by hand (`prj`, `prj2`), and depth is a separate number. *The engine would need:* a point of three, a rotation, and one projection that gives a place and a depth together.

### 3. Nothing is kept for a frame

There is no value worked out once a frame and shared. Every one of the 195 formulas works out its channels, its joints and the view from the time alone, through a ladder of functions whose only purpose is to hand each value down as an argument so it is not worked out twice inside one formula. Reading another thing's place is no help: a read costs more than the sum and works the read thing's formula out again. *The engine would need:* a `let` kept for the frame (per sprite), or a reader whose answer is kept for the frame, so the skeleton is posed once and thirty shapes read it.

### 4. A limb cannot be moved by its ends, nor an outline by formula

A `frame` formula may set `at`, `size`, `tilt` and nine more keys, and not a `limb`'s `from`, `to` and `width` or a `path`'s `d`. So a bone's flesh is a `rect` with a large `radius`, placed by three formulas (its middle, its angle, its length) where two ends would do; the taper is a second, thicker bar over the top of each upper arm, forearm, thigh and shin, 8 of the 30 real shapes; and the chest, pelvis and head are a rounded rect and an ellipse where a real trunk has a waist and a head has a jaw. *The engine would need:* `frame.from`, `frame.to` and `frame.width` on a `limb`, which halves the limb shapes and cuts a bone to two formulas; and `frame.d`, or a `path` through named points, for a trunk that is one outline.

### 5. A sprite cannot give a param a value in time

`with = { phase = "= t / 2" }` is refused, and a pose or a `[[go]]` cannot set a param. So what the figure does in time is fifteen point params (`x0…x4`, `yaw0…yaw4`, `walk0…walk4`) and an easing written in the member, with one curve and five keys at most. Written as a list of points instead, as many keys as wanted, it cost four to ten times as much to read. *The engine would need:* a param that takes a formula of `t`, or a `[[go]]` that takes a sprite's params to values over a time with a curve, as it takes a pose.

### 6. A plate on a block is two shapes and a clip

The front plate of the chest, of the pelvis and of the head is a second shape clipped to the first, hidden by `opacity` once the block has turned its back. *The engine would need nothing new for this*; it is listed because it is three shapes and nine formulas that a solid with faces would give for nothing.

### 7. The floor's depth is not in the view

The figure does not grow as it comes toward the viewer or move down the floor; its root is a place along the frame and nothing else. The small push of nearer points away from eye height is written into the projection by hand, up and down only. *The engine would need:* nothing if the member carries a depth channel and scales itself; but a sprite's formula cannot set its own group's `scale` from inside the member, so today it would be a `frame.scale` the movie writes on the sprite.

### 8. The set's flats

The "doorway" is a dark rect on the wall and the figure does not pass through it: it comes out from behind a wing flat drawn after it in the file. This is the set being flat on purpose, and file order does it. It is listed so nobody reads the still as a figure walking through an opening.

### What fought the drawing, apart from the fakes

- `liven check` prints a line a shape and no summary alone, 66 lines for the scene.
- A template's `radius` reaches a `disc` that is `like` it, and is refused there; the two discs write their keys out.
- A `line` takes no `at`.
- A sheet draws a movie's one still at 360 px, so a turnaround of eight figures in one frame is unreadable on the index; the turnaround and the walk are a still a figure, at two frames a second, by moving a row of sprites a frame a second.
- A rounded rect's `radius` is held to half its shorter side, which is what makes a bar of a `rect` with `radius = 9999`; that is relied on and nowhere said.

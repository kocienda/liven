# Motion

How a thing should move in Liven. `docs/liven.md` says what a movie may write: the acts, the curves, the moves, the behaviors, physics and materials. This document says how to use them so a thing moves with intent and weight, and comes to rest as what it is. Every built-in move and behavior is held to it, and so is anything the assistant writes.

It is written in Liven's own terms throughout. The ideas it applies are older than Liven, and the Sources section at its end says whose they are.

## Jaunty

A thing moves well when it passes three tests.

- **Intent.** You can see what the thing is about to do before it does it.
- **Weight.** It takes the time and force its size and material ask for.
- **Settle.** It comes to rest as what it is made of.

A move that passes all three of the intent, weight and settle tests is jaunty. A move with a flourish and no weight is decoration.

A move or a behavior that fails any of the three at its manner's `jaunt` is not finished.

## Restraint

Jauntiness is a seasoning, never the dish. Everything below is held to five rules, and they are read first because the laws that follow are easy to overdo.

- **A little goes a long way.** The right amount is the least at which a motion reads as alive. Past that, more is worse: a wobble that is seen as a wobble has already gone too far.
- **Not every thing, not every move.** Most things in a scene move plainly. The jaunty touch goes to the one thing the eye should be on, at the moment that matters, and the rest is still.
- **Not jelly because it can be.** A soft material gives because it is soft, not because Liven can show it. A person, a phone and a cart do not ring after they land. Squash, stretch and ring are kept for what is truly soft or truly struck hard.
- **Lean on the laws that deform nothing.** Timing, a short wind, an arc and a clean stop carry most of the life. The laws that deform a thing are the last and smallest touch.
- **When in doubt, less.** Where a setting falls between two values, the lower one is taken.

So the dial is left where the style sets it. A thing is given its own `jaunt` only to make the one thing the eye should follow a little livelier, and then by a little. A movie's `jaunt` is never raised to make it feel more alive, no behavior is put on a thing for life's sake alone, and `stretch`, `trail` and the life behaviors are kept for a thing whose whole point is that motion.

## The letters

Each law below is a rule with numbers. The numbers are where the work starts, and each is settled by eye on a reel. Four letters stand for what a thing is:

| | What it is | Read in a formula |
|---|---|---|
| `g` | how far its material gives when struck | `material('give')` |
| `r` | how long its material rings after | `material('ring')` |
| `w` | how heavy its material is | `material('weight')` |
| `j` | how far past true it goes: its `jaunt` | `jaunt()` |

## The laws

### Laws that deform a thing

These scale by the thing's material, so hardware does not obey them and never has to be told. A thing whose material does not give, `g = 0`, keeps its shape whatever the dial says.

**1. Squash and stretch.** A thing flattens along the line it is struck on and lengthens along the line it travels, by a share `s` of its size, and keeps its area: its scale is `[1 + s, 1 / (1 + s)]` on those axes. Struck, `s` is `j` times `squash`. Traveling, `s` is `j × g` times its speed over 2000 px/s, held to 0.3. At `g = 0` nothing deforms.

**2. Follow through.** When a thing stops, each soft part carries on by `j × g` times the speed it stopped from over 2000 px/s, as a turn about its joint or an offset, then returns, crossing true about `4r` times within 0.8 s.

### Laws that deform nothing

These apply to everything, and are how hardware is jaunty.

**3. Anticipation.** Before a thing goes, it goes the other way: by `0.08 × j` of the trip, over the first quarter of its time. A part that turns winds back about its joint by the same share of its turn.

**4. Overlapping action.** The parts of a thing never start or stop together. The part that drives goes first; each part further along the rig starts `0.04 × j` s later for each joint between them, and arrives later by the same.

**5. Slow in and slow out.** Anything driven eases at both ends. Two things do not: a machine on a track may run at a steady speed between its eases, and a thing in free fall speeds up until it lands.

**6. Arcs.** A thing that moves itself, or is thrown, travels a curve that rises `0.15 × j` of its trip's length at its middle. A thing on a track travels its track. A part on a joint already arcs.

**7. Timing.** How long a trip takes says how far and how heavy: a trip's time is its move's `dur` times the square root of its distance over 600 px, times the fourth root of `w`, held between a half and twice `dur`. At `j = 0` it is `dur`.

**8. Secondary action.** A second motion says what the main one says, starts after it starts, ends by the time it lands and is never larger. In Neomod the first choice is a lamp coming on.

**9. Exaggeration.** One number says how far past true every law above goes: `jaunt`, the dial below.

### Laws for people, not the engine

**10. Staging.** One thing moves where the eye should be, and it lands on its word.

**11. Straight ahead and pose to pose.** Poses, states and gos are pose to pose: for anything that must land on a word. `physics` and `frame` formulas are straight ahead: for what follows from it. A thing's `until` is the hand-over.

**12. Solid drawing and appeal.** The manner's and the cast's. Their motion form: a squash keeps its area, and each member has one gesture that is its own.

## The dial

`jaunt` is one number, 0 or more, and 2 at the most. 1 is a manner's full measure, the law's own number; a manner moves well below it. A thing reads it from the nearest of these places:

1. its own `jaunt`, on a shape, a group or a use, the nearest above it winning as `material` does;
2. else the movie's top-level `jaunt`;
3. else its style's `[motion] jaunt`;
4. else 0.

**At 0 everything moves as it does without the laws.** Every law above multiplies by `j`, so a movie and a style that write no `jaunt` move exactly as they did before the dial existed. Neomod writes 0.25, chosen by eye as the least at which its hardware reads as lively and its living things as alive (`docs/neomod.md`, "Rigging and motion"); every other look Liven carries or presets writes none, and moves at 0.

**What a moved thing carries.** A thing moved by a named move takes carriage behaviors while that move runs, from three places, the nearest winning:

1. the thing's own `carriage`, on a shape, a group or a use: a list of carriage behaviors, each a name or a table with `use` and its params. A thing that writes one carries that list alone, over every move made on it, and `carriage = []` carries nothing, its moves' own taken off too. It is read on the thing the move is written on; a group's does not reach the things in it.
2. else its move's own `carriage` and its style's `[motion] carriage` together, the style's use of a behavior standing in for the move's where both name it. A style's is not added in a movie whose `jaunt` is 0 and that writes no `jaunt` on any thing.

Only the carriage family may be named there: `lean`, `stretch`, `settle`, `trail`, `roll` and `face`. A thing moved by hand-written acts takes none of it, and nothing carried stirs a thing at rest. Neomod's style carries nothing, so each thing takes only what its move brings.

**Material is what kind of response; `jaunt` is how much shows.** `squash`, `impact` and a mesh's own press are what happens when a thing is struck, and the dial does not touch them. The moves and behaviors that follow these laws multiply by `j`: they are how it is told.

**It is fixed for the movie,** as a material is. No `jaunt` changes in time.

**No law makes a resting thing stir.** A settle lengthens a thing's stir by under a second after it lands. A behavior that keeps a standing thing alive stirs it for the whole movie, and so is never a default.

## What carries each law

What in Liven makes each law happen. Where the engine does not carry part of a law by itself, the table says how that part is written by hand, with the acts and formulas that exist.

| Law | What carries it |
|---|---|
| 1. Squash and stretch | `squash`, read in a formula, flattens a thing after a strike by its material's `give`: a simulated body at a contact, and any other thing where its act's curve changes speed at once, an `in-` curve where it lands and `bounce` at each landing. `stretch`, read in a formula, is how far a thing lengthens at its speed, and `vel` its heading. A mesh in a simulated use presses by its give. The behavior `stretch` reads them, so a thing squashes where it lands and lengthens as it speeds, keeping its area, with no formula of its own. No built-in move brings `stretch`; a hop crouches first by the thing's `give`. A stretch is laid along the frame's axes, so a thing that is turned while it stretches is written as a group that stretches with the turned thing inside it, the turn on the thing and `behave = "stretch"` on the group. |
| 2. Follow through | A `[[go]]` with `use` and `settle = true`: each part passes its mark by `jaunt` times its material's `give` of its trip and swings back about `ring` times four times. A spring under `physics`, and `ago`, which lets a part read where its driver was a moment before. The behaviors `settle` and `trail`, by `carry`: a thing, or each part of a sprite, carries on past a stop by its material's `give` of the speed it stopped from and sways back `ring` times four times within 0.8 s. The cast's `nod`, `pulse` and `take` settle after by their material in their gesture's arithmetic. |
| 3. Anticipation | The curves `anticipate` and `anticipate-back`, which wind back by 0.08 of the trip over the first quarter of the time, or by the share a table gives; in a move, `ease = { anticipate = "= 0.08 * jaunt()" }` follows the dial. The behavior `lean`, which tips a thing toward its change of speed by `accel`, so it is tipped before it is under way. The built-in moves in place, on a track and under a thing's own power wind back by their `jaunt`; a thrown one has no wind. A part winds back about its joint by the same curve on its turn: the cast's `nod` and `wave` wind each turning part by `anticipate = "= 0.08 * jaunt()"` in their gesture's arithmetic, and a `[[go]]` winds every part it turns by an `ease` of `{ anticipate = <share> }`, the share written as a number, 0.08 times the movie's `jaunt` (0.02 in Neomod). |
| 4. Overlapping action | A `[[go]]` with `use` and `order = "rig"`: each part starts `stagger` later for each joint between it and the part that leads, its `lead` or the rig's root. A `[[go]]`'s `stagger`, between one thing it moves and the next; a face's `order` and `stagger`. The behavior `trail`: each part of a sprite drags behind while it travels, by its own material, a beat behind the part above it, with no stagger added. A gesture starts a part hung further along the rig `0.04 * jaunt()` s later in its arithmetic, as the cast's `wave` does a hand beyond the forearm and its `nod` the ears on a head. A go's `stagger` is a number: the law's is 0.04 times the movie's `jaunt` (0.01 s in Neomod), written with `order = "rig"`. |
| 5. Slow in and slow out | Every act's `ease`, `in-out-cubic` by default; `linear` for a machine's steady stretch; `physics` for a fall. The behaviors `tick`, each step eased, `float`, eased into its fall by the air, and `swing`. |
| 6. Arcs | A `move`'s `arc` and `along`; a rig's joints. The behaviors `face`, `roll`, `toss`, `swing`, `orbit` and `ride`. A `fly`'s and an `exit`'s `arc`, as a `move`'s: the hops and tosses rise `0.15 × j` of their trip at its middle, and a dart, which goes low, less. |
| 7. Timing | `trip_time(dur, distance)`, read in a move's arithmetic or a `frame` formula: the law above, by the thing's material and its `jaunt`. The behaviors `lean`, more for a heavier thing, `float`, slower for a lighter one, and `swing`, its period by its length. Every built-in move that crosses the frame or makes a trip is timed by it. |
| 8. Secondary action | A lamp, a `glow` and its `frame.glow`; a second act that starts after the first. The behaviors `trail`, `ripple` and `follow`. |
| 9. Exaggeration | `jaunt` on a shape, a group or a use, the movie and a style's `[motion]`, read by `jaunt()`; `liven check` prints a movie's `jaunt:` line. Every carriage behavior, `tick`, every built-in move and the cast's gestures multiply by it. Neomod's `[motion] jaunt` is 0.25. |
| 10. Staging | A marker that quotes the narration, and a thing landed on it. `liven check` notes three or more things that land within 0.1 s of one another as crowded staging. |
| 11. Straight ahead and pose to pose | Poses, states and gos; `physics` and `frame` formulas; a simulated thing's `until`. |
| 12. Solid drawing and appeal | The manner, `docs/neomod.md`, and the cast. |

## Which behavior serves which law

The built-in behaviors (`docs/liven.md`, "Behaviors: behave") each carry a law, and their numbers at `amount` 1 are the laws' own. The carriage six multiply by `jaunt`, so at 0 they do nothing.

| Law | Behaviors |
|---|---|
| 1. Squash and stretch | `stretch` |
| 2. Follow through | `settle`, `trail` |
| 3. Anticipation | `lean`, which tips before the thing is under way |
| 4. Overlapping action | `trail` |
| 5. Slow in and slow out | `tick`, each step eased; `float`, eased into its fall; `swing` |
| 6. Arcs | `face`, `roll`, `toss`, `swing`, `orbit`, `ride` |
| 7. Timing | `lean`, by `weight`; `float`, by `weight`; `swing`, its period by its length |
| 8. Secondary action | `trail`, `ripple`, `follow` |
| 9. Exaggeration | every carriage behavior, and `tick`, multiply by `jaunt` |
| None of its own | the life nine, `breathe`, `sway`, `bob`, `hover`, `drift`, `jitter`, `spin`, `tick` and `flicker`, which keep a standing thing from reading as a still |

Each carriage behavior's `amount` multiplies its law's number, and 1 is the law's full number. Its default is far below that, since a carriage behavior is felt rather than seen; each was settled on the spike `spikes/jaunt-neomod/` at Neomod's `jaunt`, taking the lower of two close values:

| Behavior | Its law's full number, at `amount` 1 and `jaunt` 1 | Default `amount` |
|---|---|---|
| `lean` | tips by `3 × accel / 1000` degrees times the fourth root of `weight`, held to 15° | 0.25 |
| `stretch` | law 1: `s` is `g` times its speed over 2000 px/s, held to 0.3, and its squash where it lands | 0.5 |
| `settle` | law 2: carries on by `g` of the speed it stopped from, crossing true about `4r` times | 0.5 |
| `trail` | law 2 for each part: 680° a share of its carry, held to 30° | 0.5 |
| `roll` | turns exactly as far as it rolls | 1 |
| `face` | points fully along its way, never past upright | 0.5 |

`roll` and `face` multiply by `jaunt` held to 1, so below a `jaunt` of 1 a wheel turns that share of what it rolls and a dart that share of its way; a wheel that must roll true writes its `amount` as 1 over its `jaunt`, 4 in Neomod.

The numbers the Jaunt behaviors reel settled: `lean` tips by `3 × accel / 1000` degrees times the fourth root of `weight`, held to 15°; `trail` turns a part by 680° a share of its carry, held to 30°, twice the 340° it started at, since less read too little on a person's ponytail and arms; `settle` and `trail` read `carry`, which is `squash`'s curve run over every change of speed in the last 0.8 s. On `in-out-cubic`, whose change of speed turns over at once halfway, `lean` turns over in one frame there; a curve whose change of speed is continuous leans smoothly through it.

## Which move serves which law

The built-in moves (`docs/liven.md`, "Moves") each say the laws they serve, and `liven moves` prints them. Every one multiplies by `jaunt`, so at 0 a move is the plain move: no wind, no give, its written time.

| Law | Moves |
|---|---|
| 1. Squash and stretch | `drop`, `hop-out`, `hop`, `jiggle`, `jump`, `take` |
| 2. Follow through | `pop`, `grow`, `hop-in`, `dart-in`, `rise`, `drop`, `toss-in`, `roll-in`, `build`, `hop`, `dart`, `step-aside`, `toss`, `roll`, `pulse`, `press`, `jiggle`, `wiggle`, `jump`, `nod`, `lean`, `take` |
| 3. Anticipation | `pop`, `grow`, `slide-in`, `swing-in`, `rise`, `shrink`, `burst`, `slide-out`, `swing-out`, `hop-out`, `dart-out`, `sink`, `glide`, `hop`, `dart`, `step-aside`, `pulse`, `press`, `nudge`, `jump`, `nod`, `lean`, `take` |
| 4. Overlapping action | `build`, `take-apart` |
| 5. Slow in and slow out | `fade-in`, `grow`, `slide-in`, `swing-in`, `rise`, `roll-in`, `build`, `draw-on`, `fade-out`, `shrink`, `burst`, `slide-out`, `swing-out`, `sink`, `take-apart`, `draw-off`, `glide`, `step-aside`, `roll`, `press`, `nudge`, `nod`, `lean`, `take` |
| 6. Arcs | `swing-in`, `hop-in`, `dart-in`, `toss-in`, `roll-in`, `swing-out`, `hop-out`, `dart-out`, `toss-out`, `roll-out`, `hop`, `dart`, `step-aside`, `toss`, `roll` |
| 7. Timing | `slide-in`, `hop-in`, `dart-in`, `rise`, `drop`, `toss-in`, `roll-in`, `slide-out`, `hop-out`, `dart-out`, `sink`, `fall`, `toss-out`, `roll-out`, `glide`, `hop`, `dart`, `step-aside`, `toss`, `roll` |
| 8. Secondary action | none: a move is the one thing its thing is doing |
| 9. Exaggeration | every move, by `jaunt`; none names it |
| None | `flash`, `shake`, `write-on`, `handwrite`, which are a signal or a pen and deform nothing |

**A built-in move's carriage is the least that makes the move read, never a showcase.** No move brings `stretch` or `trail`. A move that lands keeps `settle`, a rolled thing `roll`, and a dart `face`, each at its behavior's default amount:

| Move | Its carriage |
|---|---|
| `hop-in`, `hop`, `toss-in`, `toss`, `step-aside` | `settle` |
| `roll-in`, `roll` | `roll`, `settle` |
| `roll-out` | `roll` |
| `dart-in`, `dart` | `settle`, `face` |
| `dart-out` | `face` |

Every other move brings none. A movie that wants more writes it on the thing as its own `carriage`, every amount stated, since a name alone takes the low default.

## Which move to choose

Choose by what the thing is. A move's way is how that kind of thing moves, and the grid of role and way is how the moves are listed everywhere: `liven moves`, Add Act and the `!` list.

| The thing | Its way | Arrives | Goes somewhere | Leaves | Calls attention |
|---|---|---|---|---|---|
| a label, a number, a badge, a panel that stays put | in place | `fade-in`, `pop`, `grow` | | `fade-out`, `shrink`, `burst` | `pulse`, `flash`, `press`, `jiggle` |
| a card, a drawer, a door, a slider | on a track | `slide-in`, `swing-in` | `glide` | `slide-out`, `swing-out` | `shake`, `nudge` |
| a creature, a character, a pointer with a will | own power | `hop-in`, `dart-in`, `rise` | `hop`, `dart`, `step-aside` | `hop-out`, `dart-out`, `sink` | `wiggle`, `jump`, `nod`, `lean`, `take` |
| a ball, a coin, a document let go of | thrown or dropped | `drop`, `toss-in`, `roll-in` | `toss`, `roll` | `fall`, `toss-out`, `roll-out` | |
| a figure of parts, a line, a text | built or drawn | `build`, `draw-on`, `write-on`, `handwrite` | | `take-apart`, `draw-off` | |

The way decides the three tests. A thing in place shows intent by a small wind and settles by its size. A thing on a track eases, winds a little and stops true: it has weight and no settle, and a card that bounces reads as a toy. A thing under its own power winds, arcs and lands softly, giving as it lands. A thrown thing has no wind, since something else threw it; it arcs, strikes hard and bounces by what it is made of.

Then the material and the dial do the rest, and nothing more is written. The same `hop-in` on a thing of `metal` takes longer by its weight, gives nothing and stops true, and on one of `flesh` or `rubber` crouches and settles. Within a way, pick by the moment: `fade-in` and `rise` for what must be read at once, `pop` and `drop` for one thing worth noticing, `dart` for a thing in a hurry and `step-aside` for one making room. One thing is jaunty at a time; the rest arrive quietly.

## The reels

`reels/jaunt.liven`, the Jaunt reel, is the measure to judge by: one scene shot plain, at `jaunt` 0, and then lively, at Neomod's own setting, the two differing only in that, and then the hardware and the living things side by side, plain and at Neomod's. Nothing in it is set above Neomod's 0.25, and nothing should read as an effect.

The four reels the laws were settled on show Neomod's setting first and full measure after. `reels/jaunt-dial.liven`, `jaunt-strike.liven`, `jaunt-behaviors.liven` and `jaunt-moves.liven` each run every passage first at Neomod's `jaunt`, settings compared as 0 against 0.25, and then again under the caption "at full measure", at `jaunt` 1 and the 0, 1 and 2 they were first drawn at, with the carriage the moves brought then written on each thing. The full-measure half is a demonstration of what each law can do, not a guide to how much of it a movie should use. The Jaunt moves reel shows every move on a metal thing and a soft one at once, a way a scene, each way at Neomod's setting and then at full measure.

## Sources

Liven's laws of motion apply ideas about animation first set down by Frank Thomas and Ollie Johnston, and first applied to computer animation by John Lasseter. Every statement of them here is Liven's own: what was taken is the ideas, and no sentence, figure, drawing or worked example. Neither the authors nor any studio or publisher is affiliated with Liven or endorses it.

**The book.**

> Frank Thomas and Ollie Johnston. *Disney Animation: The Illusion of Life.* New York: Abbeville Press, 1981. First edition. 575 pages, illustrated, 29 cm. ISBN 0-89659-233-2.

It was reissued with its title turned round as *The Illusion of Life: Disney Animation*, New York: Hyperion (Disney Editions), 1995, ISBN 0-7868-6070-7, which is the edition in print and the title most people know it by. The principles are set out in its chapter on the principles of animation. No page is cited, because nothing is quoted.

**The paper.**

> John Lasseter. "Principles of Traditional Animation Applied to 3D Computer Animation." *Computer Graphics* 21, no. 4 (July 1987): 35–44. Proceedings of SIGGRAPH '87, Anaheim, California. DOI 10.1145/37401.37407.

It is cited because it is where the principles were first restated for computer animation, which is the kind of restating this document does. Nothing is taken from it either.

**What the credit holds to.** The principles are ideas about motion and are applied freely; their short names are common terms of the craft and are used. Every sentence, table and example about them in Liven is written here, and Liven stays MIT. No studio's character, drawing or name appears in a cast member, an example, a reel, a move, a behavior, a curve, a material or a key, and the studio's name is written only inside the book's title. The credit is in this document and the About panel, and not in `THIRD-PARTY-NOTICES.md`, which is for work Liven carries; Liven carries none of this.

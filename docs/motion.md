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

`jaunt` is one number, 0 or more, and 2 at the most. 1 is a manner's full measure. A thing reads it from the nearest of three places:

1. its own `jaunt`, on a shape, a group or a use, the nearest above it winning as `material` does;
2. else the movie's top-level `jaunt`;
3. else its style's `[motion] jaunt`;
4. else 0.

**At 0 everything moves as it does without the laws.** Every law above multiplies by `j`, so a movie and a style that write no `jaunt` move exactly as they did before the dial existed.

**Material is what kind of response; `jaunt` is how much shows.** `squash`, `impact` and a mesh's own press are what happens when a thing is struck, and the dial does not touch them. The moves and behaviors that follow these laws multiply by `j`: they are how it is told.

**It is fixed for the movie,** as a material is. No `jaunt` changes in time.

**No law makes a resting thing stir.** A settle lengthens a thing's stir by under a second after it lands. A behavior that keeps a standing thing alive stirs it for the whole movie, and so is never a default.

## What carries each law

What in Liven makes each law happen today, and what has not landed yet. A law marked **not yet** is still the law: write it by hand, with the acts and formulas that exist, until the engine carries it.

| Law | What carries it | Not yet |
|---|---|---|
| 1. Squash and stretch | `squash`, read in a formula, flattens a thing after a strike by its material's `give`: a simulated body at a contact, and any other thing where its act's curve changes speed at once, an `in-` curve where it lands and `bounce` at each landing. `stretch`, read in a formula, is how far a thing lengthens at its speed, and `vel` its heading. A mesh in a simulated use presses by its give. The behavior `stretch` reads them, so a thing squashes where it lands and lengthens as it speeds, keeping its area, with no formula of its own. | **Not yet:** a built-in move that reads them, and a stretch laid along a thing's own turned axes. |
| 2. Follow through | A `[[go]]` with `use` and `settle = true`: each part passes its mark by `jaunt` times its material's `give` of its trip and swings back about `ring` times four times. A spring under `physics`, and `ago`, which lets a part read where its driver was a moment before. The behaviors `settle` and `trail`, by `carry`: a thing, or each part of a sprite, carries on past a stop by its material's `give` of the speed it stopped from and sways back `ring` times four times within 0.8 s. | |
| 3. Anticipation | The curves `anticipate` and `anticipate-back`, which wind back by 0.08 of the trip over the first quarter of the time, or by the share a table gives; in a move, `ease = { anticipate = "= 0.08 * jaunt()" }` follows the dial. The behavior `lean`, which tips a thing toward its change of speed by `accel`, so it is tipped before it is under way. | **Not yet:** a built-in move that winds back, and a part that winds back about its joint. |
| 4. Overlapping action | A `[[go]]` with `use` and `order = "rig"`: each part starts `stagger` later for each joint between it and the part that leads, its `lead` or the rig's root. A `[[go]]`'s `stagger`, between one thing it moves and the next; a face's `order` and `stagger`. The behavior `trail`: each part of a sprite drags behind while it travels, by its own material, a beat behind the part above it, with no stagger added. | **Not yet:** the law's `0.04 × j` s as a go's own `stagger`. |
| 5. Slow in and slow out | Every act's `ease`, `in-out-cubic` by default; `linear` for a machine's steady stretch; `physics` for a fall. The behaviors `tick`, each step eased, `float`, eased into its fall by the air, and `swing`. | |
| 6. Arcs | A `move`'s `arc` and `along`; a rig's joints. The behaviors `face`, `roll`, `toss`, `swing`, `orbit` and `ride`. | **Not yet:** an arc on a thing that enters or leaves, and a move whose arc is set by the dial. |
| 7. Timing | `trip_time(dur, distance)`, read in a move's arithmetic or a `frame` formula: the law above, by the thing's material and its `jaunt`. The behaviors `lean`, more for a heavier thing, `float`, slower for a lighter one, and `swing`, its period by its length. | **Not yet:** a built-in move timed by it. |
| 8. Secondary action | A lamp, a `glow` and its `frame.glow`; a second act that starts after the first. The behaviors `trail`, `ripple` and `follow`. | |
| 9. Exaggeration | `jaunt` on a shape, a group or a use, the movie and a style's `[motion]`, read by `jaunt()`; `liven check` prints a movie's `jaunt:` line. Every carriage behavior and `tick` multiply by it. | **Not yet:** the built-in moves following it, and Neomod's own `jaunt`. |
| 10. Staging | A marker that quotes the narration, and a thing landed on it. | |
| 11. Straight ahead and pose to pose | Poses, states and gos; `physics` and `frame` formulas; a simulated thing's `until`. | |
| 12. Solid drawing and appeal | The manner, `docs/neomod.md`, and the cast. | |

## Which behavior serves which law

The built-in behaviors (`docs/liven.md`, "Behaviors: behave") each carry a law, and their numbers are the laws' own. The carriage six multiply by `jaunt`, so at 0 they do nothing.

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

The numbers the Jaunt behaviors reel settled: `lean` tips by `3 × accel / 1000` degrees times the fourth root of `weight`, held to 15°; `trail` turns a part by 680° a share of its carry, held to 30°, twice the 340° it started at, since less read too little on a person's ponytail and arms; `settle` and `trail` read `carry`, which is `squash`'s curve run over every change of speed in the last 0.8 s. On `in-out-cubic`, whose change of speed turns over at once halfway, `lean` turns over in one frame there; a curve whose change of speed is continuous leans smoothly through it.

## Sources

Liven's laws of motion apply ideas about animation first set down by Frank Thomas and Ollie Johnston, and first applied to computer animation by John Lasseter. Every statement of them here is Liven's own: what was taken is the ideas, and no sentence, figure, drawing or worked example. Neither the authors nor any studio or publisher is affiliated with Liven or endorses it.

**The book.**

> Frank Thomas and Ollie Johnston. *Disney Animation: The Illusion of Life.* New York: Abbeville Press, 1981. First edition. 575 pages, illustrated, 29 cm. ISBN 0-89659-233-2.

It was reissued with its title turned round as *The Illusion of Life: Disney Animation*, New York: Hyperion (Disney Editions), 1995, ISBN 0-7868-6070-7, which is the edition in print and the title most people know it by. The principles are set out in its chapter on the principles of animation. No page is cited, because nothing is quoted.

**The paper.**

> John Lasseter. "Principles of Traditional Animation Applied to 3D Computer Animation." *Computer Graphics* 21, no. 4 (July 1987): 35–44. Proceedings of SIGGRAPH '87, Anaheim, California. DOI 10.1145/37401.37407.

It is cited because it is where the principles were first restated for computer animation, which is the kind of restating this document does. Nothing is taken from it either.

**What the credit holds to.** The principles are ideas about motion and are applied freely; their short names are common terms of the craft and are used. Every sentence, table and example about them in Liven is written here, and Liven stays MIT. No studio's character, drawing or name appears in a cast member, an example, a reel, a move, a behavior, a curve, a material or a key, and the studio's name is written only inside the book's title. The credit is in this document and the About panel, and not in `THIRD-PARTY-NOTICES.md`, which is for work Liven carries; Liven carries none of this.

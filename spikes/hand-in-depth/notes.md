# Hand in depth: the spike's notes

Opened 2026-12-05. This folder was set up before any drawing, so that a fresh session can start round 1 from it. It holds this file and `spike.toml` and no movie yet. **If you were sent here by `/spike hand-in-depth`: the spike is already stated and named. Do not rename it or restate its question. Read "Read first", then draw round 1 to "The direction for round 1", from the skill's step 4 on.**

## The question

Does a hand built from joints in depth read as a hand up close, in every word and from every side, and close and turn in time, at a cost the individual can carry?

What would answer it: the user approves a fist seen up close, from its back, its thumb's side and its front; approves the hand at rest at a full figure's size beside today's; sees a hand close and a fist turn over in time; and the cost numbers below hold.

It is items 2 and 3 of the one ordered list in `notes/liven-method.md`, "Next". Item 4, putting the hand into the individual, is round 10 of `spikes/target-frames/` and not this spike's.

## Read first

In this order, before writing anything:

1. `briefs/liven-individual-up-close-brief.md`, whole. Its title is "The hand in depth". It is this spike's brief: every decision cited below as [B..] and finding as [F..] is there. Its Exit table says what each round shows.
2. `notes/liven-method.md`: "Next", items 1 to 4, and "What the engine was found to do".
3. `spikes/README.md`, the rules of a spike.
4. The prototype, `spikes/target-frames/hand-prototype/`: `body.bingo` whole (the model, with its comments), `presets.txt`, `params.toml`, `gen.sh` (how `props/hand3.toml` was written), `mk.sh` (how the sheets were written), and all seven pictures in `final/`, each looked at full size.
5. `docs/liven.md`: "A param that moves", "In each frame: frame" with its table of keys, "A path through points", "A path built from other shapes", "A limb's two tones", and the section on `limb`; and in "Bingo", lists, `v[k]`, `let`s kept for a frame, `shade` and `light_from`.

## The rules that bind this spike

- **Approved work is carried forward as its own files, shapes and code.** The prototype is approved ("looks great! We need to pick this up and run with it"; earlier, "I want all this"). Start by copying its files. Never write a fresh hand "in its measures". If carrying something turns out harder than expected, stop and tell the user before substituting anything.
- Commits are the user's. Leave changes in the working tree and say which files changed.
- No Python. A spike holds movies, cast members and styles and nothing else: no generator script, no engine code. Edit files with Edit or Write or `tugtool file edit`; copy with `tugtool file cp`.
- American spelling. Liven stays MIT; nothing is fetched.
- Draw with the release build: `swift build -c release --product liven`, then `.build/release/liven spike hand-in-depth`.
- Stop for review after the round. Do not start round 2 until the user has judged round 1.

## References

None of other people's. The prototype is our own work and is tracked at `spikes/target-frames/hand-prototype/`. Its pictures in `final/` are what round 1 is judged against: `A-fist-three-views`, `B-open-to-fist`, `C-relaxed-vs-today`, `C-seven-words`, `D-grip-point-thumb`, `E-five-views` and `F-wrist` (all `.png`). The user's photographs of hands are in `spikes/target-frames/reference/hands/` (ignored by git) and are for structure only.

## What is already known (2026-12-05)

From checks on scratch files under `/tmp`, which are gone; the brief's [F10] to [F13] record them.

- **The prototype loads unchanged on today's engine.** Its six sheets check, and `fa.liven` draws `final/A-fist-three-views.png`.
- **As written, its flesh cannot move in time.** Every outline is a `d` string joined by a formula, a `d` is read once, and `d` is not a `frame` key. A `[[go]]` whose `params` move `turn`, `blend` or `curl` is refused: "`$turn` is a param this use moves in time, and it is read here once... read it in a `frame` formula, or in a `let` only `frame` formulas read".
- **The same geometry moves when a bone's capsule is a `limb` and a nail a path `through` points.** A scratch member of four fingers, each three limbs, closed and turned from back to palm under two gos, at 2.3 ms a picture. What it was, in short, with the prototype's own formulas:

```toml
bingo = """
let T = $turn
let P = $tip
let EX = [cos(T), sin(T) * sin(P)] * 4
let EY = [0, cos(P)] * 4
let EZ = [sin(T), 0 - cos(T) * sin(P)] * 4
let DXY = [0 - sin(T) * cos(P), sin(P)]
let DZ = cos(T) * cos(P)
fn a1(f) = clamp(12 + f * 4 + $curl * 90, -15, 92)
fn a2(f) = clamp(22 + f * 4 + $curl * 105, 0, 110)
fn pj(U, W, j) = U * x(j) + W * y(j)
# one finger, worked out once a frame: its four joints, then its three bones' depths
fn fin(f) = fin2(f, EX * kx(f) + EY * ky(f), polar(0.44 * fl(f), a1(f)), polar(0.3 * fl(f), a1(f) + a2(f)), polar(0.26 * fl(f), a1(f) + 1.67 * a2(f)), [y(DXY), 0 - DZ])
fn fin2(f, K, v1, v2, v3, dv) = [K, K + pj(EY, EZ * -1, v1), K + pj(EY, EZ * -1, v1 + v2), K + pj(EY, EZ * -1, v1 + v2 + v3), [dot(v1 * 0.5, dv), dot(v1 + v2 * 0.5, dv)], [dot(v1 + v2 + v3 * 0.5, dv), a1(f)]]
let F0 = fin(0)
"""

[[shape]]                  # the first finger's first bone
kind = "limb"
id = "b00"
from = [0, 0]
to = [0, 10]
width = [14, 13]
color = "$skin"
frame = { from = "= F0[0]", to = "= F0[1]", width = "= [2 * fr(0) * rk(0), 2 * fr(0) * rk(1)]", color = "= tone(F0[4][0])", z = "= F0[4][0]" }

[[shape]]                  # a nail: four points, clipped to the union of the bones
kind = "path"
box = [240, 240]
at = [0, 0]
size = [240, 240]
through = [[0, 0], [4, 0], [4, 6], [0, 6]]
joins = [1, 1, 2, 2]
clip = "sil"
frame = { through = "= [...four points from F0[2] and F0[3]...]", z = "= F0[5][0] + 0.01", opacity = "= if DZ > 0.2 then 1 else 0" }

[[shape]]
kind = "path"
id = "sil"
op = "union"
of = ["b00", "b01", "b02"]
hide = true
color = "#000000"
```

  It was a check of the mechanism and no drawing: it left out the spread, the cupping palm, the drag between fingers, the thumb, the palm and the lines, all of which the prototype has and round 1 carries.
- **Costs today, release build.** `liven check spikes/target-frames/individual.liven`: 3.04 s of wall time. A hundred distinct prototype hands (`with = { hand = "open", to = "fist", blend = i / 100 }`): 0.32 s of wall and 2.55 s of processor time, 25 ms a hand; a hundred alike: 0.20 s.
- **Engine facts that shape the member.** A number or point param moves in time and a word never does. `hide` by formula is decided when the movie is read; in time a thing is turned off by `frame.opacity`. A path built by `op` takes one written color and no `frame.color`. A slot takes no `z` and its `at` no formula. A limb's `swell` above about 1 makes a corner. A `let` that reads a list function of the movie's data (`column`, `item`) is never kept; a `let` that holds a list a `fn` gives is kept for a frame, which is what the check used. `n` may not name a `fn`'s parameter. In zsh, write `${f}[4]` and not `$f[4]` if a shell ever writes a file for a scratch test.

## The direction for round 1

The prototype, moving. Brief: [B13] to [B18], and the first row of its Exit table. About a session; the risk is the lines.

1. **Copy the prototype in.** `spikes/target-frames/hand-prototype/props/hand3.toml` to `props/hand.toml` here, and `fa.liven` to `ff.liven` to this folder's top level under names that say what each shows (a still's name takes no hyphen), each naming the member `hand`. Draw the round once at this point and look: the six sheets must match the pictures in `final/` before anything is changed. That is the baseline.
2. **Make the member its own source ([B16]).** The table of words becomes a list of thirteen numbers a word in the block, taken apart by place; the chains `gen.sh` wrote three times become one `let` a finger and one for the thumb, each a list worked out once a frame. `gen.sh`, `presets.txt` and `body.bingo` stay behind in `hand-prototype/`; nothing here generates a file.
3. **Write the flesh so it moves ([B15]).** Each bone's capsule a `limb` with its ends, widths, tone and `z` under `frame`; nails, the web, the knuckles' arcs and the creases as paths `through` points; the palm's bones and pads as limbs. Carry the model as it stands: the measures (`kx`, `ky`, `kz`, `fl`, `fr`, `rk`, `bl`), each word's numbers, the fingers' drag on one another, the cupping (`clo3`), the last bone following at two thirds, the thumb's root, turn across and roll, the view, the staff, the wrist's two bends with the forearm and sleeve. The tricks go: no slot that picks a bone, no second copy of the thumb or palm, no `zz`.
4. **Read every setting under `frame` ([B17]).** `turn`, `tip`, `curl`, `spread`, `thumb` and `blend` through `let`s only `frame` formulas read. A turn and a tip are added to the word's own view, 0 by default ([B02]); the sheets' `with`s that give a turn outright are rewritten as the difference from the word's view, so each cell draws what it drew.
5. **Tone from the light ([B18]).** The prototype's `light` param and `deep` color give way to `light_from` and the engine's `shade` of `skin`. Each bone one flat tone, hard-edged, the first bones' faces of a fist a step deeper, as in `final/A-fist-three-views.png`.
6. **Two movies in time.** A hand that goes open to fist by a go on `blend`, and a fist that turns from its back to its palm by a go on `turn`, each with named stills across the move.
7. **Settle the two open questions the round can** (the brief's Open Questions): how a parting line is written when the flesh is limbs, and whether what stands in a held slot sorts between the palm and the fingers when `grip` is drawn. If either needs the engine, fake it by hand, list it under Faked, and say so at the review.
8. **Measure and report the three costs ([B11]):** a hundred distinct hands, wall and processor time, against 0.32 s and 2.55 s; `liven timing` on the two movies in time, a picture's time while the hand moves, under both painters; and the shape count against the prototype's 56.

**What the round shows the user:** the six sheets, each beside the prototype's picture of it, to be judged as good or better and not yet improved; the two strips in time; the costs; the answers to the two open questions. Not in this round: the flesh of [B03] (taper, webs, pads, the fist from the thumb's side), which is round 2 and on; shedding by size; the individual.

## Round 1

Drawn 2026-12-05, release build. The index is `out/r1/index.png`. Its cells are small, so beside it (untracked, written by hand with `liven still` after the round) are `out/r1/full/`, each sheet at its own size and the two strips, and `out/r1/compare/`, each of the six sheets under the prototype's picture of it.

**What was done, in the direction's order.**

1. *The baseline.* The prototype's member and six sheets were copied in and drawn unchanged: they drew the pictures in `final/`. The sheets are `fist-three-views`, `open-to-fist`, `seven-words`, `grip-point-thumb`, `five-views` and `wrist` (`fa` to `ff`).
2. *The member is its own source.* `props/hand.toml` is written by hand. The seven words are one list of seven rows, `WORDS`, taken apart by place; each finger is one `let` holding a list (`F0` to `F3`), the thumb another (`TH`), each worked out once a frame. The three copies of every chain are gone.
3. *The flesh moves.* Every bone is a `limb` with its ends, tone and `z` under `frame` (twelve for the fingers, three for the thumb, four for the palm, the wrist, the heel, two for the forearm, the sleeve and the staff). Nails, the web, the knuckles' bumps and the creases are paths `through` points. The model is the prototype's, formula for formula: the measures, the words' numbers, the drag between fingers, the cupping, the last bone at two thirds, the thumb's three turns, the view, the wrist's two bends. Gone: the twelve slots that pick a bone, the second copies of the thumb, palm and forearm, `zz`.
4. *Every setting is read under `frame`.* `turn` and `tip` are 0 by default and added to the word's view. The sheets' `with`s were rewritten as differences and each cell draws what it drew.
5. *Tone from the light.* `light` and `deep` are gone. A bone's tone is `shade` of the skin, half a tone deep at its deepest, by the prototype's own rule of facing, read against `light_from`.
6. *Two movies in time.* `closing.liven`: two hands go open to fist by one go each on `blend`, seen from the back and from the thumb's edge. `turning.liven`: a fist turns from its back to its front by one go on `turn` and `tip`.
7. *The two open questions*, below, with `held.liven`.
8. *The costs*, below.

**What the sheets show.** The six sheets match the prototype's pictures cell for cell: the same outlines, the same lines in the same places, the same order. The differences found by looking: the deeper tone is the skin's own shade and is a little less red than the prototype's `deep` mix; a knuckle's bump is an ellipse through eight points and a nail's end a curve through three, each within a pixel of the arc it replaces. Nothing is improved and nothing is worse: the lobe of the fist from the thumb's side, the dashes in the edge view and the muddle at 135 are all still there, for round 2. Both movies in time move without a break in the flesh; the order changes in steps where the prototype's rule changes it (the palm passes from over the fingers to under them as the hand's edge passes the viewer).

**The first open question: how a parting line is written.** Each bone has a second limb under it: the same ends, wider by the line (1.9), cut square at its joints by `flat` so only its two sides show (a tip keeps its round end), in the line's color, clipped to `sil`, with a `z` just under its bone's. `sil` is an `op` union of the twenty-eight pieces of flesh and follows them in each frame. A knuckle's arc is the same idea: the bump's ellipse again, larger by half the line, under the palm. It costs one more limb a bone, which is what the prototype's line shapes cost. The engine needed nothing.

**The second open question: whether a held thing sorts.** It does, with nothing new. The member's `z` for a hand that holds is written about 0: what lies behind the held thing is below 0 and what lies before it above. `held.liven` puts the movie's own limb in the slot `held` with `z = 0` and it is drawn between the palm and the fingers from all three sides. A slot's `at` takes no formula, so the movie's thing finds its place by reading the member's undrawn `staff` with `at`, `size` and `tilt`; that works, and it is a line of formula on the held thing that a slot placed by formula would save.

**The costs.**

| | The prototype | Round 1 |
|---|---|---|
| A hundred distinct hands, `liven check` | 0.33 s wall, 2.5 s processor | 0.79 s wall, 6.0 s processor |
| A hundred hands alike | 0.21 s wall, 1.3 s processor | 0.42 s wall, 2.0 s processor |
| A picture while one hand moves (`turning`, 632 by 700, the hand at 7 times) | cannot move | 6.5 ms under Core Graphics, about 7 ms on the GPU |
| A picture while two hands move (`closing`, 1248 by 700) | cannot move | 14 ms under either |
| Shapes | 56 | 59 |

The sheet of the individual still checks in 3.0 s; the hand is not in it yet.

**The load is 2.4 times the prototype's, and the cause is the engine's, not the geometry's.** A sample of a thousand hands loading shows the time in `Bingo.Kept.init`, which works out what a `frame` formula reads (`readsAny`) four times for every formula of every use, each time walking every `let` and `fn` the formula reaches with fresh sets of names. This hand has about 240 `frame` formulas and each reaches nearly the whole block. Taking the union and every clip out of the member changed the load by a tenth; the formulas themselves are worked out once a hand. What each name of a block reads could be worked out once for the block. Until it is, two of these hands on each of the sheet's 310 figures would add to its 3.0 s, by as much as the figures' hands differ. This is [B11]'s warning, said with the numbers before the rig's hand is replaced.

**The light.** The prototype's fist reads from the back because its light comes from above, well off the viewer's line (`[-0.25, -0.76, 0.6]`). The six sheets state that light in `[light]`. On a panel the manner's light is `[-0.35, -0.17, 0.92]`, nearly along the viewer's line, and by the same rule every bone the viewer sees is turned to it: `fist-panel-light.liven` is the fist sheet with no light stated, and the first bones' faces are the skin's own tone. The fist still reads by its lines and its crest, less well.

**The answer so far.** The prototype moves. Written as limbs and paths through points it draws its own six sheets, closes and turns in time at 6.5 ms a picture, orders a held thing, and keeps every word and param. Two things stand in the way of "at a cost the individual can carry" and "from every side": the load, which is the engine's to fix, and the light on a panel.

**Questions for the user.**

1. Do the six sheets read as well as the prototype's pictures (`out/r1/compare/`)?
2. The load: is working out a block's reads once an arc to open now, before round 10, or is it measured again on the sheet first?
3. The light: is a hand's form to follow the scene's light truly, so that on a panel a fist's first bones are not deeper, or should a hand's tones keep a light of their own from above, as the prototype had?
4. Round 2 is the flesh ([B03]). Is there anything in the two strips in time to fix first?

## Faked

1. **The hand is told how it is tilted.** A bone's tone is worked out in the hand's own space, and `light_from` is the frame's. A use tilted in the frame (`point` and `thumb` on the sheets, at -90) is given `lean`, the same angle, by its `with`, so the light stays where the scene has it. The engine would have to give a member's formula the light in the member's own space, as `lit` on a limb already works it out for itself.
2. **What is held is placed by reading a shape.** A slot's `at` takes no formula, so the slot `held` stands at the wrist and the movie's thing reads its ends from the member's undrawn `staff`. The engine would have to let a slot's place be a formula.
3. **A forearm that is not drawn is a hair wide.** `sil` names the forearm's limbs, a thing left out by `hide` cannot be named, and a limb's width may not be 0, so with `arm = 0` they are 0.001 times their width at opacity 0. The engine would have to let an `of` skip a thing that is left out.
4. **The light of the sheets is stated to match the prototype's.** See "The light" above; it is a choice for the user, written here so it is not taken for the manner's.

## The review of round 1 (2026-12-05)

The user's answers, in the order of the questions:

1. The six sheets read as well as the prototype's pictures: "yes!"
2. The load: the user asked for the options, which were given in the session: an engine arc that works out a block's reads once (recommended, briefed once round 2 is drawn, so it is sized against the hand as it will be), a measurement on the sheet at round 10, or thinning the member (not recommended). Not yet decided. A sample of the individual's sheet loading the same day showed none of its 3.0 s in that analysis, so the cost is new with this hand.
3. The light: "The light in these spike demos is great!" Read as: the sheets keep the light they state, and a hand follows the light its scene states. The fist on a panel with no light stated stays as found, and Faked 4 is no longer a fake but the sheets' own light.
4. The strips in time: "good enough now to move ahead."

## Round 2: the direction

The flesh ([B03]), on the moving hand. In this order, and what is not reached is said at the review:

1. **Lines that do not break, and lighter.** A bone's line is cut square at its joints, so a bent joint leaves a wedge with no line on the outside of the bend: the dashes of the edge view. Each line is carried past its joint by what the bend opens. The line goes from 1.9 to 1.3 and a little lighter.
2. **Pads.** Each bone swells on its palm side, most at the fingertip, by a limb's `swell`, on whichever side of the bone the view puts the palm.
3. **Webs** between the fingers: a patch from knuckle to knuckle, down between the first bones.
4. **The thumb**: its ball as a swell of its first bone, and a broader last joint.
5. **New sheets**: a large fist from five sides; the hand at rest at a figure's sizes.
6. The six sheets and the two strips again, and the costs again.

## Round 2: what was found (2026-12-05)

Pictures: `out/r2/index.png`, each sheet at full size in `out/r2/full/`.

**What changed in the member.** `props/hand.toml` went from 59 shapes to 72: a disc under each of the ten joints, and three webs. Every bone and its line take a `swell` for the pad.

**Lines.** Works. The first try carried each square-cut line past its joint, and the square corner stuck out on the inside of the bend as a zigzag (the grip). A disc at the joint under both its bones is right: it shows only where the bend opens, so a straight finger has no line across it and a bent one has its line all the way round. The dashes of round 1's edge view and grip are gone. At 1.3 and a lighter tone the lines no longer shout.

**Pads.** In, and nearly invisible. The swell is on the bone's palm side and is largest when the finger is seen from its edge, but at these amounts (0.4 to 0.9 of a quarter) it reads only as a slightly fuller fingertip in the edge views. It wants either more, or a different drawing of the pad (a second, shorter limb on the palm side). Not settled.

**Webs.** In, and they change little: between fingers that lie side by side the gap they fill is a sliver. They would matter in a spread hand seen large, which no sheet shows.

**The thumb.** The broader last joint reads. The ball as a swell of the first bone does not show from the back, and from the palm the heel already carries it.

**`fist-five-sides`** (new). Turn 0, 45 and 90 read as a fist with no help. Turn 135 and 180, the palm's side, do not: the curled fingers are one dark mass, a wedge of the palm's shade pokes out beside the thumb at 135, and the thumb lies across in a way that is hard to read at 180. This is the weakest thing in the round.

**`rest-at-sizes`** (new). The hand reads whole down to ×1 and as a hand down to ×0.6. At ×0.35 and ×0.2 the nails, the lines and the far fingers are specks; that is where the lines, nails, creases, joint discs and webs would be shed ([B10]). It is not yet drawn beside today's cast hand.

**The six sheets and two strips.** All still read as round 1's, with the lines mended. Closing and turning hold together through every frame.

**Costs**, release build, same movies as round 1:

| | round 1 | round 2 |
|---|---|---|
| a hundred distinct hands, load | 0.79 s wall, 6.0 s processor | 1.06 s wall, 8.9 s processor |
| a hundred alike, load | 0.42 s, 2.0 s | 0.48 s, 2.7 s |
| a moving picture, one hand | 6.5 ms | 7.5 to 8 ms |
| a moving picture, two hands | 14 ms | 17.5 ms |

Thirteen shapes cost about a fifth more of everything. The flesh so far has bought the mended lines and little else that shows, so the pads and webs are not yet worth their share.

**Not reached.** The hand beside today's cast hand; a staff held, redrawn (`held` is as round 1's, with the new lines); the point and past-edge cleanups.

**Questions for the review.**

1. Are the lighter, unbroken lines right, or too faint now?
2. The pads barely show. Push them (more swell, or a pad drawn as its own limb), or leave the finger as a plain taper?
3. The webs cost three shapes and show almost nowhere. Keep them for a spread hand, or drop them?
4. The fist from the palm's side (turn 135 and 180) is the weak view. Is it worth round 3, or is a fist never shown from there?
5. Shedding below about ×0.5: lines, nails, creases, joint discs and webs go. Does that match what `rest-at-sizes` shows you?
6. The load, still open from round 1: the engine arc, or measure on the sheet first?

## The review of round 2 (2026-12-05)

The user's answers, in the order of the questions:

1. The lines: "good as is".
2. The pads: "good as is".
3. The webs: "good as is".
4. The fist from the palm's side: "worth round 3".
5. Shedding below about ×0.5: "looks good enough to move on".
6. The load: "go for the arc. give me the brief." Written as `briefs/liven-bingo-reads-brief.md`.

The user also asked whether these times were the GPU painter's. They were Core Graphics', the default. Measured the same day on `turning.liven` (632 × 700, one hand): about 9 ms a picture under Core Graphics and 8.5 to 13 ms under the GPU painter, of which plan is about 3.5 ms and the GPU 3 to 7 ms, with 33 clips in 9 pages. Every line of the hand is clipped to `sil`, a path built by `op` from 31 shapes, and the GPU painter pays for each clip. So the GPU painter does not help this hand as it is drawn, and the picture's cost is a second piece of engine work beside the load's.

## Round 3: the direction

The fist from the palm's side, turn 135 and 180 of `fist-five-sides`: the curled fingers read as one dark mass, a wedge of the palm's shade pokes out beside the thumb, and the thumb across the fingers is hard to read.

## Round 3: what was found (2026-12-05)

Pictures: `out/r3/index.png`, each sheet at full size in `out/r3/full/`. The new sheet is `fist-palm-side`: the two tipped views large, and the palm straight on.

**What the two views are.** Coloring the parts in a scratch copy showed nothing was misplaced. Turn 135 and 180 with the fist's own tip look at the fist from its fingers' end: the knuckles are nearest, at the bottom, the four first bones run up and away from them, and the thumb lies across behind. It is the face of a punch seen from below. That face is turned down, away from the light, so all of it takes the deep tone, which is true.

**The cause was the line, not the tone.** A line was one tone for the whole hand, 0.65 deep, and the shaded flesh is 0.5 deep, so on a shaded bone the line all but vanished and four dark bones ran together. Each bone's line and each joint's disc now take their depth from their own bone: 0.65 on a lit bone, as approved in round 2, and deeper on a shaded one. The four fingers of the punch's face now part, and each knuckle's round shows. Nothing changes on lit flesh, so the six sheets and the two strips read as round 2's; the fist's shaded fingers from its back (turn 0) are a little more firmly parted.

**A third tone was tried and taken back.** A middle tone between lit and deep made the palm-side views read, but it lightened every shade the earlier sheets had, the fist's under-fingers most, and the light of those sheets was approved. The two tones stand.

**The wedge.** The dark point beside the thumb at turn 135 is the side of the palm seen edge on, between the thumb and the first knuckle, where the thumb's round cuts it. It is where it should be. With the fingers parted it reads as the palm's edge and no longer as a stray shape, but its point is still sharp.

**Turn 180.** Two of its four first bones fall on the lit side of the tone's step and two on the dark, which is true of the light and reads a little oddly side by side.

**Costs.** The member is still 72 shapes; 26 of them gained a `color` formula. A hundred distinct hands: 1.20 s wall, 10.3 s processor (round 2: 1.06 s, 8.9 s). A moving picture of one hand: about 10 ms under Core Graphics (round 2: about 9 ms). Both are the costs the two engine arcs are opened on, `briefs/liven-bingo-reads-brief.md` and `briefs/liven-union-clip-brief.md`.

**Questions for the review.**

1. Do turn 135 and 180 read as a fist now?
2. The palm's sharp point beside the thumb at turn 135: round it, or leave it?
3. What is next for the hand: the hand beside today's cast hand at a figure's sizes, a staff held and redrawn, and the point's and past-edge cleanups are the things not yet reached. Or is the hand ready to graduate once the two arcs land and its costs are read again?

## The review of round 3 (2026-12-05)

The user's answers, in the order of the questions:

1. Turn 135 and 180: "not sure where the thumbs have gone here." The fingers part, but the thumb does not read. In both views it lies across the top, behind the first bones, its nail toward us; it is drawn, and is not seen as a thumb.
2. The palm's point beside the thumb at turn 135: "this looks fine as is".
3. What is next: go on with item 3 of the Next section of `notes/liven-method.md`, "`hand-in-depth`, round 2 and on: the flesh". The user will wait for the two engine arcs, check them, and compact the session before the next round is drawn here.

## Round 4: the direction

What item 3 names that the rounds have not shown: the thumb where the fist is seen from the palm's side; the fist from the thumb's side; a hand at rest as clean as today's at a figure's size, beside today's; the heights at which finger lines, nails and creases are shed, written as `shed_below`; open to fist and a turn of the wrist, in time, again; and the costs read again once the two arcs have landed. Rounds go on until the user approves a fist up close and the hand at rest at a figure's size.

## The two arcs, landed (2026-12-05)

`liven-bingo-reads` (`9898abab`) and `liven-union-clip` (`bb3eda99`) are on main. Read again on main's release build, with round 3's hand:

| | round 3, before | after the arcs |
|---|---|---|
| a hundred distinct hands, load | 1.20 s wall, 10.3 s processor | 0.52 to 0.53 s wall, 3.1 s processor |
| a hundred alike, load | (round 2: 0.48 s, 2.7 s) | 0.40 to 0.43 s wall, 1.9 s processor |
| a moving picture, one hand, GPU painter | 8.5 to 13.4 ms | 4.0 to 4.6 ms |
| a moving picture, two hands, GPU painter | 15.8 to 17.2 ms | 7.2 to 7.8 ms |
| a moving picture, one hand, Core Graphics | about 10 ms | 9.7 to 9.9 ms |
| a moving picture, two hands, Core Graphics | 17.5 to 18.3 ms | 17.4 to 17.6 ms |

Under the GPU painter the turning hand paints 2 clips in 1 page where it painted 33 in 9, and its plan is 0.4 ms where it was 3.5. `grip-point-thumb` drawn under the GPU painter looks as it does under Core Graphics.

Core Graphics is unchanged, by the arc's own finding: it tried clipping to the operands and to a shared mask there, both were slower than the combined outline, and it left Core Graphics as it was. That departs from the brief's [B03], which asked for both painters. So the hand's moving picture is fast only where the GPU painter paints.

Still open, named by the clip arc for a brief of its own: the GPU's own 2 ms a hand, which is the painter's supersampled, multisampled target and not a wait.

**Added to round 4's direction by the user (2026-12-05):** the thumb-up word is weak, its thumb looks stubby.

## Round 4: what was found (2026-12-05)

Pictures: `out/r4/index.png`, each sheet at full size in `out/r4/full/`. New sheets: `fist-thumb-side` and `rest-at-figure-sizes`. New in `props/`: `individual.toml`, a copy of today's individual from `spikes/target-frames/props/`, unchanged, so the at-rest sheet can draw today's hand.

**What changed in the member.** Still 72 shapes.

- The thumb's three bones are named (`TL0`, `TL1`, `TL2`) and longer: 5.2, 4.0 and 2.9 where they were 4.6, 3.5 and 2.3. Against the hand's 25 that is close to a real thumb's share; the old one was about an eighth short. This reaches all seven words.
- The fist's word: the thumb swings farther across the palm and bends mostly at its tip joint (`ab` 38, `op` 80, `t1` 12, `t2` 68, from 40, 62, 50, 50). Read in the hand's own space, the old thumb lay under the fingertips, toward the wrist; the new one lies across the front of the first two fingers' middle bones.
- The thumb-up word: the thumb stands farther out from the fist and bends back a little (`ab` 68, `t1` -6, `t2` -18, from 52, 0, -6).
- The order: seen from the palm's side, a thumb that is not over everything is now over the palm and under the fingers (`TZ` -25). It was under everything, the palm and forearm included, which is where the thumb went at turn 180.
- The thumb's web is carried up the bent first finger in a closed hand with the thumb across (`WEBC`), which closed a hole of ground beside the first knuckle.
- `height = 100`, the hand's own length, and `shed_below = 50` on every line, joint disc, knuckle ridge, palm edge, crease and nail.

**1. The thumb from the palm's side.** `fist-palm-side`: at turn 135 the thumb now lies across the top of the fingers as one piece with its nail, in front of the forearm, and reads as a thumb laid over the fist. At turn 180 the view looks straight down the thumb's middle bone, so only its last bone shows, a short lobe with a large nail at the fist's corner; it is found now, and it is still the weaker of the two. The palm straight on reads well: the thumb crosses the first two fingers with its nail up. The palm's point at turn 135 is as it was.

**2. Thumb up.** `grip-point-thumb` and `seven-words`: the thumb is about a third longer above the fist, stands nearly upright and curves back at its tip. It no longer reads as a stub. Two things to see: its far bones take a middle tone under this sheet's light, darker than the fist's fingers, and from this side it shows no nail and no joint line, so it is a plain tapered shape. The other six words: `relaxed`, `cupped`, `open` and `point` have the longer thumb and read as before; `grip` wraps the staff a little farther and reads as before.

**3. The fist from the thumb's side.** `fist-thumb-side`: edge on, three-quarter, and the fist's own view turned a quarter. All three read as a fist with the thumb laid along the front of the fingers. Edge on, the thumb is a long straight diagonal whose tip stands out past the fingers by about its own thickness, which is where it lies, and reads a little like a thumb pressing down. In `fist-three-views` the thumb's side has two small sharp points where the thumb's web meets the palm.

**4 and 5. At rest, beside today's, and what is shed.** `rest-at-figure-sizes`: figures 1080, 720, 480 and 240 tall; today's hand, the new hand as shed, and the new hand with nothing shed. One height does the shedding: a hand under 50 tall, which is a figure under about 530, is flesh alone, 26 shapes of the 72. So at 1080 and 720 the new hand has its lines and nails, and at 480 and 240 it is a clean shape with a thumb and the far fingers in shade, no specks. Today's hand keeps faint finger lines down to 480; the new one at 480 has none and its fingers run together into a mitt. The webs are not shed: they are flesh, the outline `sil` is built of them, and the engine refuses a kept shape whose `of` names a shed one. The new hand at rest also draws about a seventh shorter than today's at the same figure, since it hangs curled and turned where today's lies flat; matching the two is for the round that puts it on the individual. The hands at 240 are 20 px, so the sheet wants enlarging to judge them.

**6. In time.** `closing` and `turning` hold together through every frame, and the thumb is in sight the whole way round the turn. One flaw: between about 0.9 and 1.5 s of `closing`, from the thumb's edge, a small triangle of ground shows between the thumb and the first finger, where the thumb is on its way across and not yet against the fingers. It shows in `open-to-fist` at 0.6 and 0.8 too. It was not closed this round.

**7. Costs**, release build from main, the member as this round leaves it:

| | after the arcs, round 3's hand | round 4 |
|---|---|---|
| a hundred distinct hands, load | 0.52 to 0.53 s wall, 3.1 s processor | 0.51 to 0.52 s wall, 3.1 s processor |
| a hundred alike, load | 0.40 to 0.43 s, 1.9 s | 0.36 to 0.43 s, 1.8 to 2.0 s |
| a hundred distinct at a figure 480 tall, shed | not read | 0.33 to 0.34 s, 2.3 s |
| a moving picture, one hand, GPU painter | 4.0 to 4.6 ms | 4.4 to 4.8 ms, with one frame in three at 6.8 to 7.6 |
| a moving picture, two hands, GPU painter | 7.2 to 7.8 ms | 7.1 to 9.1 ms |
| a moving picture, one hand, Core Graphics | 9.7 to 9.9 ms | 8.1 to 8.8 ms |
| a moving picture, two hands, Core Graphics | 17.4 to 17.6 ms | 17.6 to 18.3 ms |

Nothing moved but by the run. The frames at 7 ms under the GPU painter are the GPU's own time, 4 to 5 ms where its neighbors are 2, the cost the clip arc left for a brief of its own. Shedding takes a third off a small hand's load.

**Not opened at full size after the last draw.** `index.png` and `rest-at-sizes` were not opened at all this round. `seven-words` and `turning` were opened before the last change to the web and not again after it. Every other sheet was opened as the round leaves it.

**Not reached.** A staff held, redrawn; the point's and the past-edge views' cleanups.

**Questions for the review.**

1. Does the thumb read now where the fist is seen from the palm's side? Turn 180 shows only its last bone: is that enough, or should that view's thumb be laid flatter so more of it shows?
2. Thumb up: is the longer, upright thumb right? Should it take the fist's lit tone and a crease at its joint?
3. The fist from the thumb's side, large: does it read, and is the tip standing out past the fingers acceptable?
4. One shedding height, 50 (a figure under about 530): right, or should the finger lines stay to a smaller size, as today's do at 480?
5. The longer thumb in the other words: any that look wrong to you?
6. The triangle of ground mid-close: mend it next round, with the web's two sharp points?

## The review of round 4 (2026-12-05)

The user: "We're all good here. I approve this spike." Round 4 is committed as `dc434673fd`. That approves the fist up close and the hand at rest at a figure's size, which is what item 3 of `notes/liven-method.md` ran its rounds for, and the six questions above are answered by it: the member stands as round 4 leaves it, with one shedding height of 50.

The spike stays open until item 4 is done, as that item says: `target-frames`, round 10, puts this hand in `props/individual.toml`, and `hand-in-depth` closes then.

**Carried to item 4, known and not mended here:** the triangle of ground between the thumb and the first finger mid-close, seen from the thumb's edge; the two sharp points where the thumb's web meets the palm in the fist from the thumb's side; the new hand at rest drawing about a seventh shorter than today's at the same figure; a staff held, redrawn; the point's and the past-edge views' cleanups.

## Closed (2026-12-06)

The answer is yes: a hand built from joints in depth reads as a hand up close, in every word and from every side, and closes and turns in time, at a cost the individual carries. The user approved it at round 4 and approved closing the spike on 2026-12-06.

The hand is carried on as the hand inside `spikes/target-frames/props/individual.toml`, once for each side, and that copy is the one work goes on in. `props/hand.toml` here is the record of it.

Both copies state the hand's own space the way everything in depth is now stated, right-handed with y up: x across the palm, y along the fingers from the wrist, z out of the back of the hand, a positive turn counter-clockwise seen from its axis's tip. The measures are a right hand's, and a left hand's joints are their mirror. This hand is a left hand. No picture changed by it: every sheet of this spike compares equal with how it drew before.

The hand still draws through a projection of its own. That is taken out when it is put on the engine's joints and camera, by `briefs/liven-skeleton-and-forms-brief.md`.

Not done, and waiting until then: the views past the edge and `point`'s cleanups, with the rest of "Carried to item 4" above.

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

Not drawn yet.

## Faked

Nothing yet.

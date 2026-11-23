<!-- brief-skeleton v1 -->

# Bingo's motion functions: direction, noise, curves and a total

**Purpose:** A Bingo formula cannot point one thing at another, take a point apart, wander smoothly, follow one of Liven's own curves or total anything over the copies of an `each`. Add the functions that say those, before physics needs them.

---

## Purpose {#purpose}

Bingo landed in two arcs (`briefs/liven-bingo-load-brief.md`, `briefs/liven-bingo-frame-brief.md`). Setting it beside Director's Lingo, and beside what a motion formula usually wants, turned up a short list of plain gaps. The user chose to build physics next ("I do indeed want collisions, springs, flocking, real particles"), and a step rule cannot be written without these: steering needs a direction, a spring needs a length and a unit vector, and flocking needs a total over the other copies.

This is the first of seven arcs, in the order the user settled:

1. `liven-bingo-math` (this one)
2. `liven-bingo-physics`
3. `liven-bingo-seeing`
4. `liven-bingo-past`
5. `liven-bingo-behaviours`
6. `liven-film-loops`
7. `liven-bingo-data`

---

## Evidence {#evidence}

**[F01] Nothing gives a direction.** `Bingo.functionOrder` in `Sources/LivenKit/Bingo.swift` is `polar turn spread grid rand sin cos abs min max mix clamp round floor sqrt exp len`. `polar` turns an angle into a point and nothing turns a point into an angle, so a `frame` formula on `tilt` cannot face another thing. **(verified, from `Bingo.swift` line 975 and `liven bingo`)**

**[F02] A point cannot be taken apart.** There is no way to read a point's x or its y. A formula that wants "as far right as the ball, but at my own height" cannot be written. **(verified, from the same list and the grammar in `docs/liven.md`, "A value worked out")**

**[F03] `rand` is the only randomness, and it is not smooth.** `rand(seed, …)` is a hash (`splitmix64`), so `rand(t)` jumps from frame to frame. A drift or a wiggle needs a value that changes smoothly with its argument. **(verified, from `Bingo.swift` lines 889 to 903)**

**[F04] Liven's curves are out of a formula's reach.** `Curve` (`Sources/LivenKit/Curve.swift`) is what an act's `ease` names. A formula has `mix` and `clamp` and has to rebuild any easing by hand. **(verified from `CLAUDE.md` and the function list)**

**[F05] There is no loop and no total.** `docs/liven.md`, "The bingo block": "there is no recursion and no loop, so every formula ends." So a formula cannot add anything up over the copies of an `each`, which is what an average place or a flock's centre is. **(verified)**

**[F06] A new function's name is refused as a file's own.** The same section says a `let` or `fn` may not be named for "a function below", and `Bingo.reserved` is built from `functions.keys`. So every function this arc adds would stop any existing file that already defines one of that name, and `dist`, `angle` and `sign` are names a file is likely to have chosen. **(verified, from `Bingo.swift` line 856 and the reference)**

---

## Decisions {#decisions}

**[B01] These functions are added.**

| Function | Takes | Gives |
|---|---|---|
| `x(p)`, `y(p)` | a point | one of its numbers |
| `angle(p)` | a point | its direction in degrees, 0 to the right and 90 down, so `polar(len(p), angle(p))` is `p` |
| `unit(p)` | a point | the point of length 1 in its direction, and `[0, 0]` for `[0, 0]` |
| `dot(a, b)` | two points | a number |
| `dist(a, b)` | two points | `len(a - b)` |
| `noise(x)`, `noise(x, seed)` | numbers | a number from -1 to 1 that changes smoothly with `x`, the same for the same arguments every time |
| `ease('name', f)` | a curve's name in quotes and a number | the curve's value at `f`, held from 0 to 1 |
| `smooth(lo, hi, x)` | numbers | 0 below `lo`, 1 above `hi`, eased between |
| `mod(a, b)`, `pow(a, b)`, `sign(x)` | numbers | the remainder with the sign of `b`, the power, and -1, 0 or 1 |

Angles stay in degrees and y still grows downward.

**[B02] `noise` is the engine's own, built on the hash `rand` uses.** Value noise over whole numbers, eased between them. It reads no system randomness and gives the same number on every run, as `rand` does.

**[B03] `ease` takes the named curves only.** The names `liven curves` lists. A spring and a cubic bezier are written as tables in a scene and have no spelling inside a formula; a formula that wants one names a curve.

**[B04] `sum(k, count, formula)` is the one total.** It works `formula` out with `k` from 0 to `count - 1` and adds the results, numbers or points. `count` is a whole number worked out before the total starts, at most 1,000, so every formula still ends. It is a form of the grammar and not a function, since its third part is worked out many times.

**[B05] A file's own name wins over a built-in function's.** This reverses the rule in [F06] for functions: a `let` or `fn` named `dist` is the file's `dist` in that file. The keywords, `i`, `n`, `t`, `pose`, `pi`, `frame_w`, `frame_h` and the readers stay refused. Without this, every function Liven ever adds can break a scene that was working, and the user's own scenes on disk are the ones at risk.

**[B06] `liven bingo`, the reference and the assistant's instructions carry all of it.** The listing is printed from the function table, so it follows; `docs/liven.md`, "The functions", gains the rows and a line on `sum`.

**[B07] Nothing drawn today changes.** No existing function's answer moves, and `./check-frames` prints `1149 frames, 0 differ`.

---

## Open Questions {#open-questions}

- **Whether a reader's copy may be `sum`'s index.** `sum(k, n, at('boid', k))` is the flock's centre, and the reference refuses "a copy worked out from `t`, `pose` or a reader". `k` is none of those, so it should be allowed, with the read counted as a read of every copy in the range when loops are checked. Under `frame` a boid reading every boid is a loop and is rightly refused; the physics arc is where reading the others becomes legal. Settle the loop check's wording when writing it.

---

## Non-goals {#non-goals}

- **Loops and recursion.** `sum` is the only repetition inside a formula.
- **Lists as a value.** They come with data, in `liven-bingo-data`.
- **Colours and strings as values.** Not decided; outside the seven arcs.
- **Anything about time.** Reading another moment is `liven-bingo-past`.

---

## Exit {#exit}

**An arc.** Its work:

- The functions of [B01] in `Bingo.functions`, with `noise` and the quoted curve name.
- `sum` in the parser and the evaluator, with its limit and its errors.
- The shadowing rule of [B05], with a test that an older file defining `dist` still reads.
- The reference, `liven bingo` and the instructions.
- `./check-frames` at `1149 frames, 0 differ`.

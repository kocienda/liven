<!-- tug-brief: bf783297 -->
# Jaunt 4: the 45 moves

**Purpose:** A named move is how nearly every thing in a movie arrives, leaves and calls attention. Today's 21 are one act and one curve each, with a fixed time, and there is none at all for a trip from one place to another. This arc lands the complete set: 45 moves on a grid of what a thing is doing by how that kind of thing moves, each built to the laws.

---

## Purpose {#purpose}

This is the fourth of five arcs of `briefs/liven-jaunt-brief.md`, which decides the grid and the names (its [B06], [B08]) and the laws. It is the largest of the five. It builds on the dial, the curves and `trip_time` from arc 1, the strike from arc 2, and carriage from arc 3.

---

## Evidence {#evidence}

The direction brief's [F01], [F03], [F04] and [F11] are this arc's ground. Its own:

**[F01] A move file holds exactly one act for its role, and an accent a list of accents** (`Sources/LivenKit/Moves.swift`, line 96). It has a `dur`, an `ease`, params and choices. A move expands into the `fly`, `appear`, `draw`, `exit` or `accent` it writes, "each act remembering its use". **(verified)**

**[F02] A move's default curve is its role's:** `out-cubic` for enter, `in-cubic` for leave, `linear` for accent (`Moves.swift`, line 111). An accent's shape is its `wave`, `bump` or `swing`, with `count` and `decay`. **(verified; whether a `bump` eases at its two ends was not read)**

**[F03] The acts a move could need already exist:** `move` with `arc`, `along`, `to`, `tilt`, `scale` and `skew`; `fly` with `spin` and `scale`; `exit` with `by`, `scale` and `spin`; `accent`. `fly` and `exit` take no `arc`. **(verified from the acts table)**

**[F04] The app and both connections read the catalog.** Add Act offers the moves, the prompt completes them on `!` with a looping preview of each, and the instructions end with what `liven moves` prints. **(from `CLAUDE.md`)**

---

## Decisions {#decisions}

### What a move file may hold

**[B01] `travel` is a fourth role.** A thing uses one as it uses `enter`, with a `to`, and it expands into `move`. It is how a trip from one place to another gets a name.

**[B02] A move may hold more than its one act.** Beside its role's act a file may write `accent` entries and may name carriage it brings, which runs from the move's start to the end of its settle and no longer. That is how one move winds up, travels, lands and settles.

**[B03] `fly` and `exit` take `arc`,** as `move` does, by the law of arcs.

### How each is built

**[B04] Every move is built from the same five parts, each scaled by `jaunt`:** its wind, by an `anticipate` curve; its time, by `trip_time`; its arc, for the ways that arc; its strike, by a curve that ends at speed where the thing lands hard; its settle, by the carriage it brings. At `jaunt` 0 all five are gone.

**[B05] The way decides which parts a move has.**

| Way | Wind | Arc | Strike | Settle |
|---|---|---|---|---|
| In place | by size | no | no | by material |
| On a track | by place, small | no | no | none: it stops |
| Own power | by place and a crouch | yes | a soft one on landing | by material |
| Thrown or dropped | none: something else threw it | yes, with a turn | a hard one | by material, with bounces |
| Built or drawn | no | no | no | each part by its own |

A thing on a track is hardware doing what hardware does: it eases, stops true and has no flourish. That is right, and is why `slide-in` beside `hop-in` reads as a machine beside a creature.

### The moves

**[B06] The 45 are the direction brief's grid.** What each is, where it is not said by its name:

- **In place.** `grow` and `shrink` are today's `scale-up` and `scale-down`; `burst` is `pop-out`. `press` dips and springs back as a button does. `jiggle` is how a thing rings after a touch, by its material.
- **On a track.** `slide-in` and `slide-out` are today's `move-in` and `move-out`. `swing-in` and `swing-out` turn about a hinge at an edge of the thing. `glide` is a straight eased trip. `nudge` is a short shove and back.
- **Own power.** `hop-in`, `hop-out` and `hop` crouch, leave on an arc and land. `dart-in`, `dart-out` and `dart` wind back far, go fast, pass the mark and settle. `sink` is `rise` reversed. `step-aside` moves a thing a little out of another's way. `jump` is today's accent `bounce`. `nod` dips and returns. `lean` tips toward a place and holds. `take` recoils, then stretches up.
- **Thrown or dropped.** `toss-in`, `toss-out` and `toss` travel an arc with a turn and land by bounce. `roll-in`, `roll-out` and `roll` turn by the distance covered. `drop` and `fall` are kept, each now striking where it lands or leaving by gravity's curve.
- **Built or drawn.** `build` brings a rig's parts in from its root outward, each a beat behind; `take-apart` is its reverse. The three pen moves and `draw-off` are kept as they are.

**[B07] At `jaunt` 0 a surviving move is the move it was.** The 21 files as they stand today are kept as a fixture, and a test draws each beside its successor at `jaunt` 0 and holds the two equal. The renames and `spin-in` follow the direction brief's [B08].

**[B08] Every move's file documents itself.** Its summary says what it is for and the kind of thing it suits; a new `laws` line names the laws it serves. `liven moves` prints the catalog by the grid, a role at a time and a way within it.

**[B09] The app and the assistant see the grid.** Add Act offers `travel` and lists moves by way; the `!` completion's sections follow the grid and its previews show each move at Neomod's `jaunt` [F04].

### The reel

**[B10] The reel is `reels/jaunt-moves.liven`, five passages, one a way.** Each move of the way is shown twice at once: on a `metal` thing of the cast and on a soft one, so the same move reads as hardware and as a creature. A sixth passage shows `slide-in` and `hop-in` alone, at `jaunt` 0, 1 and 2.

It is drawn as a sheet too: one strip a move, 45 strips, which is what the moves are judged on before the reel is rendered. One frame of the sixth passage is the look `reel-jaunt-moves`.

---

## Open Questions {#open-questions}

- **How is a move's carriage bounded?** [B02]. Carriage is `frame` formulas, which stir while they read time. The move must end its own stir at its settle's end, or every thing that ever entered stirs for good.
- **What does a `travel` move know of its distance?** `trip_time` needs it. A `fly`'s is its `from` offset; a `travel`'s is from where the thing stands when it starts, which may be where an earlier move left it.
- **Does an accent's `bump` ease?** [F02]. If it does not, the accents gain an `ease` over their wave.
- **Is 45 strips one sheet?** If it does not read, it is five sheets, one a way.

---

## Non-goals {#non-goals}

- **Neomod's `jaunt`.** Its style still writes none, so every example and look draws as it did until arc 5.
- **A move for one kind of body.** A walk, a flap and a wave are the cast's gestures.
- **The pen moves.** `draw-on`, `write-on`, `handwrite` and `draw-off` are not rebuilt.

---

## Exit {#exit}

**An arc, `liven-jaunt-moves`,** opened after `liven-jaunt-behaviors` has landed. Its work in the order it would land:

1. The `travel` role, a move's added acts and carriage, and `arc` on `fly` and `exit` [B01] to [B03], with the first two open questions settled.
2. The renames, `spin-in` withheld, and the fixture of today's 21 with its test [B07].
3. The moves, a way at a time in the grid's order, each judged on its strip [B04] to [B06].
4. The files' own documentation and `liven moves` by the grid [B08].
5. Add Act, the `!` completion and its previews [B09].
6. The reel, its sheet and its look [B10].
7. `docs/liven.md`'s table of moves, `docs/motion.md` on which move serves which law and when to choose which, and `CLAUDE.md`'s layout.

It ends by rendering the reel with `just reel jaunt-moves` and reporting `reels/out/jaunt-moves.mp4` and `reels/out/jaunt-moves.png`, with one sentence a passage on what to look at, any move it could not make pass the three tests, and how each open question settled.

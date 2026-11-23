<!-- brief-skeleton v1 -->

# Bingo at load: values worked out, shapes repeated

**Purpose:** A scene cannot say "sixteen of these round a ring", so the assistant wrote a Python script to say it and baked the answer into 297 lines of TOML. Give the scene file built-in arithmetic, functions and repetition, so the model writes them in the file and never invents a script around it.

---

## Purpose {#purpose}

The user asked the app's assistant for fireworks. It wrote `~/Desktop/livens/fireworks.liven` and, to make the prop the scene uses, ran a Python heredoc: a `ring(n, r, size, color, delay, names, offset)` function that looped `n` times, worked out `r·cos` and `r·sin`, and appended a `[[shape]]` table for each spark to `props/firework.toml`.

The user's words on seeing it: "look at `fireworks.liven` and tell me again that we don't need our own scripting language... bingo! we need bingo!" And, once the sketch had settled: "The idea is to give *built-in* support for necessary operations, so the model isn't left to invent a script on the fly."

This is the first of two arcs. It is everything Bingo does when a file is read. The second, `briefs/liven-bingo-frame-brief.md`, is what Bingo does in each frame, and it is built on this one.

---

## Evidence {#evidence}

**[F01] The prop is a script's output with the script thrown away.** `~/Desktop/livens/props/firework.toml` is 297 lines and 26 `[[shape]]` tables. Two are the rocket and the flash; 24 are the same spark, `outer-spark-1` to `-16` and `inner-spark-1` to `-8`, differing only in two baked points each (`to = [241, 100]`, then `to = [277, 245]`). Changing the ring from 16 sparks to 20, or its radius from 300, means writing the script again, because the file holds its results and not its rule. **(verified, by reading the file)**

**[F02] The assistant reached for the one language this repo forbids.** `CLAUDE.md` says "No Python anywhere in this repo. Tooling is Swift." The script ran on the user's desktop, not in the repo, so no rule was broken, but the model's default tool for a loop with trigonometry is one the project has ruled out for itself. **(verified, from the pasted script and `CLAUDE.md`)**

**[F03] A scene or a prop has no arithmetic.** A named move's values may be `=` strings, worked out by `MoveExpression` in `Sources/LivenKit/Moves.swift`: numbers, `+ - * /`, unary minus and parentheses, with the move's `$params` substituted as text first (`"= $dx * $frame_w"` in `BuiltInMoves.swift`). Nothing in `Scene.swift` or `Prop.swift` reads an `=` string, and `MoveExpression` has no functions, no names and no points. **(verified, by reading `Moves.swift` lines 187 to 243 and 440 to 458)**

**[F04] A time already takes one sum.** `time(_:_:)` in `Sources/LivenKit/Scene.swift` reads seconds, a beat's name, or a beat's name and one signed offset (`"snap+0.1"`); after a prop's substitution, digits written out read as seconds, which is why the firework's `"$burst+0.55"` works. It is a second, smaller arithmetic beside the move's. **(verified, by reading `Scene.swift` lines 165 to 189)**

**[F05] A prop's `$name` is filled as text before anything else reads the value.** `Props.substitute` in `Sources/LivenKit/Prop.swift` gives the value itself, typed, when the whole string is one `$name`, and otherwise replaces each with its value written out. So a `$param` inside an `=` string is already a number by the time an evaluator sees it. **(verified, by reading `Prop.swift` lines 220 to 246)**

**[F06] The only repetition a scene has is `stagger`.** An act's `stagger` offsets its start by the shape's `index`. There is no key that makes several shapes of one. A `[template.<name>]` and `like` share keys between shapes that are each still written out. **(verified, from `Scene.shapeKeys` and `docs/liven.md` lines 246 to 256)**

**[F07] The app edits a file by address.** The canvas, the timeline and the inspector each write through `SceneFile` at the address of a written shape or value. A shape a script generated outside the file is an ordinary written shape with its own address, which is why the firework's 24 sparks are 24 timeline rows that must each be edited by hand. **(verified, from `CLAUDE.md`'s account of `SceneFile` and `Editing`; the 24 rows are inferred from the schedule being read per shape, not seen in the app)**

**[F08] The assistant holds the reference in its instructions.** `Sources/LivenAppCore/ClaudeCode.swift` ends its instructions with `Reference.writing` (`docs/liven.md` from "The three layers" to "The app") and the text `liven shapes`, `curves` and `moves` print, and allows those commands by rule. What the reference does not say, the model does not know it may write. **(verified, by reading `ClaudeCode.swift` lines 159 to 198)**

**[F09] Bingo was reserved for something else.** `docs/liven.md` line 1039 names Bingo as "the scripting language named after Director's Lingo, for behaviour of that kind: one shape answering another's arrival by their positions", and `briefs/liven-motion-brief.md` lists both Bingo and "giving the model code to write" as non-goals. Neither designs anything. **(verified)**

---

## Decisions {#decisions}

**[B01] Bingo is the set of operations a scene needs, built in.** The test for adding one is that a model would otherwise reach for a loop or a calculator to produce the file. It is not a general-purpose language, and it grows only by that test. This reverses the motion brief's non-goal "giving the model code to write" to this extent: the model writes formulas inside the scene file, and the scene file stays its medium.

**[B02] Bingo lives inside the scene's own values, never in a script that writes the scene.** A generator around the file is the Python again [F01]: its output has no rule left in it and every copy is its own address [F07]. Inside the values, the file holds one written spark and the rule for the ring, and an edit to it edits every copy.

**[B03] One evaluator, wherever a value goes.** A string that starts with `=` is a Bingo expression in a scene, a prop and a move. It replaces `MoveExpression`: every `=` string a move writes today gives the same number it gives now, and the built-in moves are the test of that. `$name` substitution keeps running first [F05], so params are written `$burst` and Bingo's own names are written bare.

**[B04] The grammar is expressions only.** Numbers; points written `[x, y]`, which add, subtract, and scale by a number; `+ - * /`, unary minus, parentheses; comparisons; `if … then … else …`; calls; names. There are no statements, no assignment, no loops and no strings. A value's type is a number or a point, and a key that wants one refuses the other.

**[B05] `each = n` makes `n` shapes of one.** On a `[[shape]]` or a group, with `n` a whole number or an expression that gives one. Each copy has `i`, from 0 to `n - 1`, and `n`, so `turn(i / n)` is a ring with no gap and no double. A written `id` names the copies `<id>-1` to `<id>-n`, which are what `in`, `on`, `clip`, `of` and `along` name; with no `id` the copies have none, as any shape may. The copies take consecutive places in the draw order and in `index`, so `stagger` still works across them.

**[B06] A `bingo` block names things.** A top-level `bingo` key in a scene or a prop holds a multi-line string of `let name = expr` and `fn name(a, b) = expr` lines, with `#` comments. A `let` is worked out where it is used, so it may read `i` and `n` and gives each copy its own value. A prop's block is the prop's own and a scene's does not reach into a prop. A move file gets no block in this arc: its `=` strings and params are enough for the nineteen built-ins.

**[B07] The function set is what a generator script computes.**

| For | Functions |
|---|---|
| round a ring | `polar(r, angle)` gives a point; `turn(f)` gives the angle of a fraction of a turn |
| across a row or a grid | `spread(a, b)` runs from `a` to `b` over the `n` copies; `grid(cols, gap)` gives the `i`th cell's point |
| varied but repeatable | `rand(seed)`, 0 up to 1 |
| the usual | `sin cos abs min max mix clamp round floor sqrt` |

Angles are in degrees, as `tilt` and `spin` are, and y grows downward, as in the frame. `pi` is a name. The set is fixed in the engine; `fn` is how a file adds its own.

**[B08] `rand` is arithmetic, not chance.** `rand(seed)` is an integer hash of its arguments, the same on every machine and every run, so a scene with jitter draws the same frames twice. `rand(i)` varies by copy; `rand(i, 2)` is a second independent stream.

**[B09] A time may be an expression, and a beat is a name in it.** `at = "= snap + i * 0.05"` reads the beat `snap`. The existing form, a beat and one offset [F04], is left exactly as it is, because the posted Shorts and every prop's time params are written in it.

**[B10] `liven check` says where an expression breaks.** The address of the value, the expression, the offset of the character it stopped at and what it expected there, as `PathData` does for a `d`. An unknown name lists the names in scope. A result of the wrong type, not finite, or an `each` that is not a whole number from 1 up, is refused with the value it got.

**[B11] The written shape is the only address.** In the app a copy is drawn, picked and shown, but an edit to one edits the shape the file wrote, and so all `n`. The timeline shows one row for the written shape that folds open to its copies. An inspector field whose value is an expression shows the expression and edits it as text. A canvas gesture that would overwrite an expression with a number, or that moves one copy of an `each`, is refused with the reason, as `PointEditing` refuses the paths it cannot edit.

**[B12] The assistant is told, the way it is told everything else.** `docs/liven.md` gains Bingo inside the range `Reference.writing` already sends [F08], and loses the paragraph that says nothing of the language is designed [F09]. A `liven bingo` command prints the grammar and the functions, as `liven shapes` prints the kinds, and its text joins the instructions and the allowlist. The instructions gain one rule: a scene or a prop is never produced by a script; what repeats is written with `each`.

**[B13] The fireworks are the worked example.** `Examples/` gains the firework prop and scene written in Bingo, which the tests read, and whose frames are compared with the 24-spark file's where the two say the same thing. The gravity stays the two `move`s the Python wrote; a fall as a formula is the second arc's.

**[B14] A file that uses none of this reads exactly as it does today.** No `each`, no `=` and no `bingo` means no new code path changes a value, and `./check-frames` prints `1149 frames, 0 differ`.

---

## Open Questions {#open-questions}

- **Whether `each` nests.** A group with `each` holding a shape with `each` is a grid in two lines, but then `i` and `n` are ambiguous inside. `grid(cols, gap)` [B07] covers the plain case without it. Settle it when writing the reader: if the inner names simply shadow the outer, it may come for free.
- **How the timeline's folded row draws its bar.** One bar spanning every copy's acts, or the first copy's. It wants looking at in the app, with the fireworks open.

---

## Non-goals {#non-goals}

- **Anything worked out per frame.** An expression that reads the time or another shape is the second arc, `briefs/liven-bingo-frame-brief.md`. In this arc an expression that names `t` is an unknown name.
- **Handlers.** Lingo's `on mouseUp` shape, a script that runs when something happens, was considered and set aside: the user settled on formulas as "enough Bingo for now".
- **Loops, assignment and statements.** `each` is the loop and `let` is the only binding. A language with a `repeat` that appends shapes is the generator [B02] rejects.
- **A script file.** No `.bingo` file and no script beside a scene. Bingo is values in TOML and one `bingo` block.
- **Strings.** An expression gives a number or a point. Choosing a colour or a kind per copy by formula is not in this arc.
- **A `bingo` block in a move file.** See [B06].
- **Changing `beat+offset` times, or `$name` substitution.** Both stay as they are [B09] [F05].

---

## Exit {#exit}

**An arc.** Its work, in the order it wants to land:

- The evaluator, with points, names, calls and the function set, in a new `Sources/LivenKit/Bingo.swift`, taking over from `MoveExpression` with the built-in moves' values unchanged.
- `=` values read in a scene and a prop, times among them, after `$name` substitution.
- The `bingo` block.
- `each`, with its ids, its draw order and `index`.
- `liven check`'s errors and the `liven bingo` listing.
- The schedule and the app: the folded row, picking a copy, the expression field, the refused gestures.
- `docs/liven.md`, the assistant's instructions and allowlist, and the fireworks in `Examples/`.
- `./check-frames` at `1149 frames, 0 differ` throughout.

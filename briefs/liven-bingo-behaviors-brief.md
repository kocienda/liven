<!-- brief-skeleton v1 -->

# Behaviors: Bingo by name, with params, from a library

**Purpose:** Every `frame` formula and every physics table is typed out on the thing that has it, so the same orbit or wiggle is written again in each scene and the app has nothing to offer by name. Make a behavior a file, as a move is, that a thing uses by name with params.

---

## Purpose {#purpose}

This is the part of Lingo that made Director usable by people who never wrote a script: a behavior was a script with declared parameters, kept in a library palette, dropped on a sprite, and set through a dialog. Liven already has that shape for motion in time: a named move is a file with params that a thing uses as `enter`, `leave` or `accent`. Bingo has no such thing.

The user's reason for Bingo at all applies here again: "give *built-in* support for necessary operations, so the model isn't left to invent a script on the fly."

This is the fifth of seven arcs, opened after `liven-bingo-past`, so that a behavior can hold a `frame` formula, a physics table, `ago` and `echo`.

---

## Evidence {#evidence}

**[F01] A named move is the pattern.** `Sources/LivenKit/Moves.swift`: a move is "a file of role, summary, defaults, params, choices and `[acts]`", its `$name` values filled from the use. `MotionCatalog` finds one "in `moves/` beside the scene, then the library's `moves/`, then the … built-ins, which are move files as text in `BuiltInMoves.swift`". `liven moves` lists them, the assistant is sent the list, the inspector's Acts pane edits a use's params, and the prompt completes them on `!` with a looping preview. **(verified from `CLAUDE.md` and `Moves.swift`)**

**[F02] A formula's names are local to its file.** A `bingo` block's `let`s and `fn`s belong to the scene or prop that wrote them; nothing shares one across files. **(verified, from `docs/liven.md`, "The bingo block")**

**[F03] A `frame` formula decides its key outright.** "Each formula gives the key's value in that frame, after every act, so it decides the thing's place, size, angle or opacity outright." A thing has one formula per key, so two effects on one key have to be merged into one formula by hand. **(verified, from the reference)**

**[F04] The app's pieces for a library member exist.** `MoveCopy` copies a library's move beside a scene that uses it; a preset's manifest names what it brings; `Renaming` carries a thing's new name through every formula that quotes it. **(verified from `CLAUDE.md`)**

---

## Decisions {#decisions}

**[B01] A behavior is a file.** `behaviors/<name>.toml` holds a summary, params with defaults and choices, and what it puts on a thing: `[frame]` formulas, a `[physics]` table, an `echo`, and a `bingo` block of its own. Its `$name` values are filled from the use, as a move's are [F01]. A param may be a number, a point, a time or a thing's name.

**[B02] A thing uses one with `behave`.** `behave = { use = "follow", of = "ball", lag = 0.1 }`, or a list of them. It goes on a shape, a prop's use or a group, wherever `frame` goes.

**[B03] Behaviors on one key run in order.** Each one's `pose` is what the one before it gave, starting from the acts, and the thing's own `frame` formula comes last. So `orbit` and then `wiggle` is an orbit that wiggles, with nothing merged by hand [F03].

**[B04] They are found as moves are.** `behaviors/` beside the scene, then the library's, then the built-ins, which are files as text in the engine. A library's behavior is copied beside a scene that uses it, and a preset may bring some [F04].

**[B05] The built-ins are the ones a model would otherwise write.**

| Behavior | Does | Written with |
|---|---|---|
| `orbit` | circles a point or a thing | `polar`, `turn`, `t` |
| `follow` | goes where a thing was a moment ago | `ago`, `at` |
| `look-at` | turns to face a thing | `angle`, `at` |
| `wiggle`, `drift` | wanders about where it stands | `noise` |
| `bob` | rises and falls on a loop | `sin` |
| `ripple` | bobs once as a wave from a thing passes it | `land`, `dist`, `exp` |
| `fall`, `bounce` | drops under gravity; and collides | physics |
| `spring-to` | is pulled to a point or a thing | physics |
| `flock` | moves with its fellow copies | physics |

Each is a file a user can read, copy and change.

**[B06] `liven behaviors` lists them**, with each one's summary and params, as `liven moves` does. Its text joins the assistant's instructions and its allowlist, with the rule that a named behavior is used where one fits before a formula is written out.

**[B07] The inspector edits a use.** The Arrange pane's In Each Frame lists a thing's behaviors in order, each with its params as fields, a thing-name param as a pop-up of the scene's things, and Add Behavior offering the catalog. Reordering them changes the order of [B03]. Because the app refuses an edit that leaves the scene unreadable, Add writes each param the behavior requires (one with no default) with a value of its kind: another thing's name for a `thing` or `place` param (a `place` with no other thing takes the frame's center), `0` for a number or a time, `[0, 0]` for a point, and a choice's first option; the fields then change it. An `orbit` added with no `around` would otherwise never be added at all.

**[B08] The prompt completes them under `!`.** In a section of their own beside the moves and the curves, each with a looping preview drawn from a little scene, as `MotionPreview` does for a move. A behavior is motion, and one trigger for motion is easier to remember than two.

**[B09] A rename is carried.** A thing renamed is renamed in every `behave` param that names it, in the same undo step [F04].

**[B10] The library's shared functions come with this.** A library's `bingo/` folder holds files of `let` and `fn` lines that any scene or prop of that library may call, the file's own names winning. It is the same catalog walk as [B04], and it is what a behavior file's own formulas are most likely to want [F02].

**[B11] American English everywhere.** The user's rule, 2026-11-23: "We must use *American English* spellings everywhere, so: behaviors, colors, etc." The folder is `behaviors/`, the command is `liven behaviors`, the key is `behave`, and every name, menu item, message, comment, test and line of the reference this arc writes is spelled the American way: behavior, color, center, neighbor, gray, catalog. Where this arc edits a passage of `docs/liven.md` or the assistant's instructions that is spelled the British way, it respells that passage as it goes. It does not respell the rest of the reference, which is its own piece of work.

---

## Open Questions {#open-questions}

- **Whether a behavior's times show on the timeline.** `follow` has none; `ripple` starts when something lands. The graph lane from `liven-bingo-seeing` shows the result either way. A bar would need a behavior to declare a start and an end.

---

## Non-goals {#non-goals}

- **Handlers.** A behavior here is formulas and physics by name, not a script that answers events. Lingo's `on mouseUp` stays out.
- **Parent scripts and objects.** Nothing here holds state of its own; physics holds a simulation's.
- **A behavior that adds shapes.** It changes the thing that uses it. A thing with parts is a prop.

---

## Exit {#exit}

**An arc**, opened after `liven-bingo-past`. Its work, in the order it wants to land:

- The behavior file, its reader and its catalog, with `behave` expanded onto a thing and the order of [B03].
- The built-ins of [B05], each with a test and an example.
- The library's `bingo/` files.
- `liven behaviors`, the allowlist and the instructions.
- The inspector's list, fields and Add Behavior; the rename.
- The `!` section and its previews.
- The copy beside a scene, and a preset's behaviors.
- The reference.

<!-- brief-skeleton v1 -->

# Liven motion: curves, named moves, and `!` in the prompt

**Purpose:** Liven's animations all move the same few ways, and neither the user nor the model can ask for anything else. The user wants better character and quality of motion: real curves and springs, built-in moves as Keynote has, and a way to choose an effect while writing a prompt.

---

## Purpose {#purpose}

The user, 2026-11-22:

> Let's think about how to improve the character and quality of animations.
> - the animations are produced by writing *code*, yes? So OK. If so, then what kinds of libraries, functions, helpers, and APIs should we make available to the model?
> - we should build in some better animation curves into the app: eases, springs, etc. we should also have some built-in *moves à la Keynote, e.g. scale down, pop in, move in/out, etc.
> - I want to be able to !<effect> and have a Tug-style prompt completion interface to help me choose and indicate animations in the prompts I write in Liven. The completion interface should help me choose the proper effect.

Three things are wanted: a richer vocabulary of motion, a way for the model to learn and use it well, and a way for the user to name a piece of it in a prompt with help choosing.

---

## Evidence {#evidence}

**[F01] Animations are not code.** The model writes a scene file in TOML and the engine draws it. Motion comes from seven fixed acts, `fly`, `appear`, `move`, `tuck`, `exit`, `blink` and `type`, described in `docs/liven.md`, "The acts, in order". So the "libraries and APIs" the model has are the scene language, the reference, and the `liven` command's read-only verbs (`check`, `still`, `shapes`, `style`), which `Sources/LivenAppCore/ClaudeCode.swift` allows without asking. **(verified)**

**[F02] Each act has one curve, hardcoded.** In `Sources/LivenKit/Scene.swift`, `pose(_:_:)`: `fly` and `appear` use `outCubic`, `move` and `tuck` use `inOutCubic`, `exit` uses `inCubic`. No key in a scene chooses a curve. **(verified)**

**[F03] The engine has six curves and no spring.** `Sources/LivenKit/Easing.swift` holds `outCubic`, `inCubic`, `inOutCubic`, `outBack`, `sine` and `lerp`. `outBack` and `sine` are used only by the `pile` choreography and the `mark` shape. **(verified)**

**[F04] Nothing can move in place and come back.** Every act is an arrival, a trip to another pose, or a departure; `blink` snaps on and off. There is no act for a pulse, a shake or a wiggle. `exit` takes `at`, `dur`, `by` and `fade` only, so a thing cannot shrink or turn as it leaves. **(verified, from the acts table)**

**[F05] The model sees single stills only.** The system prompt in `Sources/LivenAppCore/ClaudeCode.swift` tells it to draw a moment with `liven still … --at <seconds>` and read the PNG. It has no way to look at motion across time in one picture. **(verified)**

**[F06] The prompt entry has no completion.** `Sources/Underling/EntryView.swift`, `EntryGrammar.swift` and `EntryEditing.swift` style markdown as typed and carry lists and quotes; a search for completion, popover, atom or trigger finds nothing in them, in `Sources/LivenApp/SidebarView.swift` or in `Sources/LivenAppCore/PromptEntry.swift`. **(verified)**

**[F07] The posted Shorts' frames must not move.** `CLAUDE.md` requires `./check-frames` to print `1149 frames, 0 differ` after any engine change not meant to alter a posted Short. Any change to how an act moves by default breaks it.

**[F08] `liven shapes` is the pattern for a catalog the model reads.** It prints each kind and its keys from `ShapeKinds.all`, and the system prompt points the model at it rather than at the engine's source. **(verified)**

---

## Decisions {#decisions}

**[B01] Every act that travels takes an `ease` key, and with none it moves exactly as today.** `fly`, `appear`, `move`, `tuck` and `exit` each accept `ease`; the default per act is the curve of [F02]. This is the only way to add curves and keep [F07]. The inspector's Acts pane shows the key with the rest of an act's.

**[B02] Curves are named, with a custom form.** Names: `linear`; `in`, `out` and `in-out` in quad, cubic, quart and expo; `back`, `bounce` and `elastic`; and the springs of [B03]. Custom is four numbers, a cubic bezier. Names are what a model and a person can choose between; four numbers cover what the names miss.

**[B03] A spring is fitted to its act's duration.** `spring`, `spring-soft` and `spring-snappy`, or `{ spring = { bounce = 0.3 } }`: a curve from 0 to 1 over the act's own time, with its overshoot and settle inside it. Free-running physics is rejected because an act's end would then be unknown to the schedule, and the timeline's bars would stop meaning what they show.

**[B04] A move is a named effect that expands into acts with a curve.** A shape or a group says `enter`, `leave` or `accent`, as a name (`enter = "pop"`) or a table (`leave = { move = "scale-down", at = "snap", dur = 0.4 }`). The engine expands it before scheduling, so the timeline shows the bars it expands to and everything downstream sees ordinary acts. The key names are `enter`, `leave` and `accent` because Keynote's "in" and "out" are taken: `in` already names a shape's group.

**[B05] The starting set of moves.** Enter: `fade-in`, `move-in` (with a direction), `pop`, `scale-up`, `drop`, `rise`, `spin-in`. Leave: `fade-out`, `move-out`, `scale-down`, `pop-out`, `fall`. Emphasis: `pulse`, `shake`, `wiggle`, `bounce`, `flash`. Each carries a default duration and one line saying its character and what it suits.

**[B06] Two engine additions make the set possible.** `exit` gains `scale` and `spin`, for a thing that shrinks or turns as it leaves; and a new act, `accent`, moves a thing there and back in place, which nothing does today ([F04]). Both default to no change, so [F07] holds.

**[B07] Moves are data, in one catalog.** The built-in moves ship with the engine as data rather than Swift cases; a library's `moves/` folder and a preset can add more, as they add styles and props. The engine, the `liven` command and the prompt's popup all read the same catalog, so the move chosen in a prompt is exactly the one drawn.

**[B08] The model reads the catalog from the command.** `liven moves` and `liven curves` print each name, its keys and its one line of character, on the pattern of `liven shapes` ([F08]), and both join the allowlist. `docs/liven.md` gains a section, "Choosing motion": which curve for what, usual durations, when to stagger.

**[B09] `liven still --strip` draws several frames of a time range into one picture.** This answers [F05]: the model can look at the motion it wrote, not one pose of it. It writes one PNG into the session's pictures folder, as a still does.

**[B10] Typing `!` in the prompt opens a completion popup.** It narrows as the user types; rows are grouped Enter, Leave, Emphasis and Curves; each row has the name, its one line, and a small looping preview drawn by the engine. Arrows move, Return or Tab accepts, Escape dismisses. The accepted text stands in the prompt as a styled chip, `!pop`. `!` covers curves as well as moves (`!spring`).

**[B11] The popup is Underling's, and the list is Liven's.** Underling gets a generic piece: a trigger character, a provider of rows, the popup and the chip, knowing nothing of Liven. Liven supplies the provider behind `!` from the catalog of [B07]. This keeps Underling's rule that it knows nothing of Liven, and leaves the piece free to complete other things later.

**[B12] A sent prompt carries each chip's definition.** When a prompt holding `!pop` is sent, Liven appends what `pop` is and how a scene writes it, so the model writes that move and does not guess from the word.

**[B13] The order is curves, moves, the strip, the popup, the inspector's menu.** Curves first because moves are built on them; `accent` and `liven moves` land with moves; the popup needs the catalog; the Acts pane's menu of moves comes last. Each stands on its own, and `./check-frames` stays at `1149 frames, 0 differ` after each.

---

## Open Questions {#open-questions}

- **The file format of a move.** [B07] says moves are data, but not what a move's file says: how it names its params (a direction, an amount), and how those reach the acts it expands to. A prop's params are the nearest model in the engine. It is settled by writing `pop`, `move-in` and `shake` in it and seeing whether one format holds all three.
- **What `accent` can vary.** A pulse changes scale, a shake changes place, a wiggle changes tilt, a flash changes opacity. Whether `accent` is one act with a `kind`, or one act that names a property and a waveform, is not decided; the second is closer to a general track, which the non-goals rule out for now.
- **The popup's preview.** A looping preview per row ([B10]) means the engine drawing several small movies at once while the user types. Whether that is fast enough, or the preview should play only for the highlighted row, needs trying in the app.

---

## Non-goals {#non-goals}

- **A general keyframe track.** Arbitrary keyframes on any property would let a scene say any motion, but it is a much larger change to the language, the timeline and the inspector. Moves on acts cover the Keynote set; a track waits until something needs it.
- **Bingo.** The scripting language `docs/liven.md` names for one shape answering another is not designed here. Nothing in this work is behaviour after the fact.
- **Changing how any existing act moves by default.** Ruled out by [F07]; a better default curve for `fly`, however tempting, would move the posted Shorts' frames.
- **Free-running spring physics.** Rejected in [B03].
- **Completing shape names, files or anything else in the prompt.** The generic piece of [B11] could, but `!` is the only trigger this work adds.
- **Giving the model code to write.** The premise of the question; per [F01] the model's medium is the scene file, and it stays so.

---

## Exit {#exit}

**An arc.** Its first steps, in the order of [B13]:

1. The curves in `Sources/LivenKit/Easing.swift`, named, with the spring and the bezier, and their tests.
2. `ease` on the five travelling acts in `Sources/LivenKit/Scene.swift`, in `liven check`, in the reference and in the Acts pane; `./check-frames`.
3. `exit`'s `scale` and `spin`, and the `accent` act, with the schedule and the timeline showing it.
4. The moves catalog, its format, the built-in set, and the expansion of `enter`, `leave` and `accent`; a library's `moves/` and a preset's.
5. `liven moves`, `liven curves` and `liven still --strip`, the allowlist and the system prompt, and "Choosing motion" in `docs/liven.md`.
6. Underling's completion piece, then Liven's `!` provider, the chip, and the definitions a sent prompt carries.
7. The Acts pane's menu of moves.

The three open questions are best settled at steps 3, 4 and 6, where each first bites.

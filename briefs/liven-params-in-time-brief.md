<!-- tug-brief: a1a43945 -->
# Params in time

**Purpose:** A cast member's params are fixed when a movie is read, so a figure that walks and turns has its choreography written inside it, and a hand cannot close in a shot. A use gives a param a value that changes in time, and a `[[go]]` and a pose ease one, so a movie says what a figure does and the member only says how.

---

## Purpose {#purpose}

Round 1 of the depth mannequin spike (`spikes/depth-mannequin/`) drove one figure's walk and two turns with fifteen keyed params and an easing written in the member, because a use cannot say `yaw = "= …t…"`. The target frames spike has wanted the same tool since its round 7, as "a pose or a `[[go]]` that sets a param", for a hand that changes its grip. The user, on the four things the engine needs: "Let's improve the engine!"

This is the fourth of four engine briefs from the sketch of 2026-12-05, and the largest. It follows `briefs/liven-frame-once-brief.md`, `briefs/liven-draw-order-in-time-brief.md` and `briefs/liven-outlines-by-formula-brief.md`.

---

## Evidence {#evidence}

**[F01] A `with` formula that reads the time is refused.** A use's `with` is worked out in the movie's scope when the movie is read (`Sources/LivenKit/BingoValues.swift`, lines 493 and 736). One that reads `t` throws `Bingo.readInEachFrame` (`Sources/LivenKit/Bingo.swift`, lines 817 and 1184): "`t` is read in each frame, so a formula that reads it is written under `frame`". **(verified by an agent's reading; the spike's agent hit the refusal with `with = { phase = "= t / 2" }`)**

**[F02] A param is filled as a constant everywhere it is read.** Every `$name` is filled by `Filler` when a use is expanded: into a plain value as the typed value, into a `"= …"` formula and a `frame` formula as text, and into the member's `bingo` block as a number put in a hole of the parsed tree (`Sources/LivenKit/Filler.swift`, lines 87 to 100; `Sources/LivenKit/BingoTemplate.swift`, lines 73 to 84). A `frame` formula is filled before it is kept, so the constant is baked into it. **(verified by an agent's reading)**

**[F03] Some reads of a param could change in time and some could not.** A `frame` formula is run in each frame, and a `let` of the block read from one is worked out in each frame: a param there is a constant only because it was filled. Everything outside `frame` is worked out once with no moment: an `each`'s count, a `hide`, a written `z`, a `kind`, a path's `d`, the names in `in` and `clip`, a part's joint, a pose's values and the form a use is drawn in (`Sources/LivenKit/CastMemberFile.swift`, lines 676 to 695, 773 to 941, 1123 to 1163). **(verified by an agent's reading)**

**[F04] The nearest mechanism exists.** `Now.names` holds names a formula reads before its `let`s (`Bingo.swift`, line 1143), and is how a `step` formula reads its state. Nothing binds a hole to such a name today. **(read by an agent; that it is "the nearest mechanism" is its inference)**

**[F05] Uses share work by the values of their params.** `MadeKey` is an entry, its beats and each named param's value (`CastMemberFile.swift`, lines 1483 to 1525). A param whose value changes has no value to key on. **(verified by an agent's reading)**

**[F06] A pose and a `[[go]]` move pictures, not params.** A pose's entry names a part or a shape by `id` and takes what a move can carry: for a shape `at`, `size`, `scale`, `tilt`, `skew`, `opacity`, `color`, `stroke`, `stroke_width` and `d`; for a group `at`, `scale`, `tilt`, `skew` and `opacity` (`Sources/LivenKit/States.swift`, lines 109 to 110). A go makes one move for each thing whose picture differs, eased by the go's `ease` or in-out cubic. The face is the precedent for something richer: a go to an expression works out each face thing's new picture from the face's setting and moves only what differs (`Sources/LivenKit/Faces.swift`, lines 301 to 330; `States.swift`, lines 369 to 400). **(verified by an agent's reading)**

**[F07] Why the hand's tool was not built in round 8.** The spike's notes: "The small form of it (expand the use again with the changed params and carry what differs as the pose's state) would refuse the hand at its first limb: a state carries a place, a size, a tilt, a color and a path's `d`, never a `limb`'s `width`, and it names a thing by `id`, which 243 of the member's 287 shapes lack." And from round 6, the form this brief takes: "A param given a formula of `t` makes just the formulas that read it run in each frame." **(quoted by an agent from `spikes/target-frames/notes.md`, lines 641 and 777)**

**[F08] A use's time is its clock's.** Inside a use, `t` in a `frame` formula is the use's own time, after every clock above it (`Scene.swift`, lines 2063 and 2093). A go that changes a thing under a clock other than a forward `once` is refused (`Sources/LivenKit/Clock.swift`, lines 301 to 316). **(verified by an agent's reading)**

**[F09] The app treats a param as one constant.** `Params.value` writes typed text as a number or a string to `with.<name>` (`Sources/LivenAppCore/Sharing.swift`, lines 101 to 122). **(verified by an agent's reading; that a typed formula is "stored as a plain string" is its inference)**

**[F10] What it cost the spike.** Fifteen point params (`x0…x4`, `yaw0…yaw4`, `walk0…walk4`), each a time and a value, eased by functions in the member, five keys a channel at most and one easing curve. A list read by `sum` and `item` was tried in their place and cost half again as much. **(the spike agent's report)**

---

## Decisions {#decisions}

**[B01] A use may give a number param a formula that reads the time.** `with = { yaw = "= ease('in-out', t / 2) * 90" }`. The formula is the movie's, worked out in the movie's scope at the use's own time ([F08]), once per frame. It may read what a `frame` formula reads: `t`, the movie's `let`s and beats, and the readers.

**[B02] A param that moves is live only where it is read in each frame.** In the member's `frame` formulas and in the `let`s and `fn`s of its block, the param is a name whose value is the frame's, bound as [F04]'s names are, and not text filled in. This is round 6's sentence ([F07]): only the formulas that read it run in each frame. With `briefs/liven-frame-once-brief.md`, a `let` that reads it is worked out once for the frame.

**[B03] Read anywhere else, a param that moves is refused, with the place named.** An `each`'s count, a `hide`, a written `z`, a `kind`, a name, a part's joint, a plain value and a form cannot change after the movie is read ([F03]). The refusal says which param, which key of which shape, and that the member reads it once. A member written for stills keeps working with constant params, and its author is told exactly what to move under `frame` to make a param live.

**[B04] A word param does not move in this brief.** A word chooses things: a hat, a coat, a hand's named pose. Changing one in time is a change of which shapes exist. A hand goes from `open` to `fist` by its numbers, which is what a word stands for in the rig already ("a word as thirteen numbers").

**[B05] A `[[go]]` with `use` eases a param.** `to = { yaw = 180 }` beside or in place of a pose's name: the param runs from the value it has at the go's time to the new one, over the go's `dur` and `ease`, and holds. It is the same thing as [B01], written as an event: the engine works out the param's value in each frame from the use's gos. Several gos on one param follow one another, and a param given both a formula and a go is refused.

**[B06] A pose may set params.** `[pose.wave]` in a member may give `params = { right_curl = 0.2 }` beside its parts' values, and a go to the pose eases those params with everything else it moves. This is the tool round 7 asked for, by the route that needs neither of the two things round 8 found missing ([F07]): no shape is named and no state carries a limb's width, because the shapes simply read the param in their `frame` formulas.

**[B07] Uses share work by which params move.** A use's key marks a moving param as moving, not by a value ([F05]). Two uses that move the same params and give the others the same values share everything that was shared before; what their formulas give in a frame is each one's own.

**[B08] The app shows a moving param as a formula.** The Params section shows a param given a formula as its formula, with its value at the playhead beside it, as the Arrange pane does for a `frame` formula; a param a go eases shows its value at the playhead. Typing a number makes it a constant again. `ParamRename` carries a rename through a go's and a pose's params.

**[B09] The checks.** `just test` green and `./check-looks` passing; no written movie changes. New tests: a moving param against the same member with the param written as a constant, at several times, value for value; each refusal of [B03] by key; a go's ease against the same motion written as a formula; two gos in a row; a go under a clock, refused as [F08] refuses one; a pose that sets a param; two uses that move different params not sharing; one worker against many.

**[B10] The measure is the mannequin's choreography.** Before the arc is judged done, the member is copied to scratch with its fifteen keyed params and its easing ladder taken out and three params in their place (`x`, `yaw`, `walk`), and the scene's use drives them by formula and by gos. The scene must draw as round 1's does, and the count of the block's lines and the cost of `liven check` are reported.

---

## Open Questions {#open-questions}

- **How a member says a param may move.** By use alone, with [B03]'s refusals finding the mistakes, or by a mark in `[params]` that says a param is live, which lets a member be checked alone and lets the app offer the right control. The second is more to write and kinder.
- **Whether a point or a color param moves.** A point is two numbers and probably should. A color is a word that `frame.color` and `mix` already take in each frame, and a figure that blushes or a lamp that warms wants it; it conflicts with [B04] only in the letter.
- **What a go's `to` looks like with both a pose and params.** One table with a reserved key, or two keys. It should read well for the common case, a hand's grip changing while the arm's pose stays.
- **A param that moves a load-time thing after all.** A `z` is the obvious one: `briefs/liven-draw-order-in-time-brief.md` makes `frame.z` the answer. If another turns up, it is found by a refusal of [B03] being hit in real work.
- **Gestures.** A gesture is accents copied onto parts at a time and a count. A walk is a gesture in spirit and a phase param in the mannequin. Whether `play` can drive a param is not settled.

---

## Non-goals {#non-goals}

- **Re-expanding a use in time.** A member is expanded once. Nothing here makes shapes come and go: that is `hide`, an `each`, or two sprites.
- **A state that carries a limb's width, or shapes named by position.** The two things round 8 found missing are not needed by this route ([B06]).
- **Keyframes as a kind of value.** [B05] is enough to say "be here by then". A curve editor in the Score is not asked for.
- **Inverse kinematics, a walk the engine knows, foot planting.** A rig's own formulas, as the mannequin's are.
- **Any drawing.** The feet that step round in a turn are the spike's round 2.

---

## Exit {#exit}

**An arc,** opened once `briefs/liven-outlines-by-formula-brief.md` has landed. The order inside it: [B01] to [B03] and [B07], which are the tool; then [B05] and [B06], which are how a movie reaches it; then [B08]. It lands with its tests ([B09]), `docs/liven.md`'s sections on a cast member's params, `[[go]]` and poses, the assistant's instructions where they say what a go takes (`ClaudeCode` and `AnthropicAPI` in `Sources/LivenAppCore/`), and `CLAUDE.md`'s layout where what it says of `Filler`, `Bingo.Template`, `MadeKey` and poses becomes incomplete. When it has landed, the depth mannequin's round 2 is drawn with no fakes.

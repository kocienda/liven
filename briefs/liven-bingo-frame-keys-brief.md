# Liven Bingo frame keys: scale, skew, paint, radius, draw and text by formula

**Purpose:** A `frame` formula can change only where a thing is, how big, how tilted and how opaque. A line cannot grow by formula, a color cannot follow a value, and a number on screen cannot count up.

---

## Purpose {#purpose}

The outline this arc comes from put this first among Bingo's limits: "`frame` takes only `at`, `size`, `tilt` and `opacity`", and asked for "`scale`, `color` (a mix between two palette names), `stroke_width`, `radius`, and a `draw` share, so a line can grow by formula", and for "a counter ticking up". It is the third of six arcs sketched on 2026-11-24. It stands on the two before it: `radius` on the figure kinds (`liven-corners-brief.md`) and a word as a value with `format` and color `mix` (`liven-bingo-words-brief.md`).

---

## Evidence {#evidence}

**[F01] `frame` takes four keys.** `Scene.frameKeys` is `["at", "size", "tilt", "opacity"]`; a group's leaves out `size`. `Scene.readFrame` refuses any other key (`Sources/LivenKit/Scene.swift` lines 283 to 306). **(verified)**

**[F02] The pose already carries what a move can change.** `Scene.Pose` holds a tint ("the paint the moves and accents so far have reached"), a shape's true scale `sx`, `sy`, and `skewX`, `skewY` (`Scene.swift` lines 183 to 196). The transitions brief's [B11] lists a move's targets as `at`, `size`, `scale`, `tilt`, `skew`, `opacity`, `color`, `stroke`, `stroke_width` and a path's `d`. So for most of the new keys the place to put a formula's value exists. **(verified for the pose; the list is quoted from the brief)**

**[F03] Much of the product reads `Scene.frameKeys`.** The behavior files' `frame` (`Behaviors.swift` line 110), the chains of links per key (`BingoValues.swift` line 165), the loop check (`FrameReads.swift` line 287), the runs and `runKeys` (`Runs.swift` lines 117, 144), the schedule's `framed` (`Schedule.swift` line 237), `liven bingo --eval`'s `--key` and `liven trace` (`ValueText.swift` lines 14, 82), and `MomentMemo`, which names a key by its index in the list (`MomentMemo.swift` line 17). **(verified, by grep)**

**[F04] A sweep keeps each thing's pose per frame.** When a scene is read, the `frame` formulas are worked out at every frame and kept as `sweptPoses`, which `Drawing.run(of:key:)` answers from (`Scene.swift` lines 270 to 275). **(verified that it exists; what a `SweptPose` holds was not read)**

**[F05] A `draw` act reveals a share of an outline.** `PathMeasure.trimmed(to:)` cuts an outline to a share of its length (`PathMeasure.swift` line 164). A formula's share can use the same cut. **(verified that the function exists)**

**[F06] A kind's own keys are not a move's to change.** The transitions brief's [B11]: "`text`, `radius`, `glyph` are not a state's to change, because a move cannot change them." A `frame` formula for `radius` or `text` is therefore new ground, not a second way to say a move. **(quoted from the brief)**

---

## Decisions {#decisions}

**[B01] `frame` takes eight more keys.** `scale` (a number or a point), `skew` (a point), `color` and `stroke` (a color word), `stroke_width`, `radius`, `draw` (a share from 0 to 1) and `text` (a word or a number). A group's `frame` takes `at`, `scale`, `tilt`, `skew` and `opacity`.

**[B02] The four existing keys keep their place in the order.** The new keys are appended to `Scene.frameKeys`, so every index `MomentMemo` holds [F03] and every existing formula's order of work stay as they are.

**[B03] `pose` means the same thing for every key: what the thing's acts gave this frame.** For `color` it is a color word, the tint the moves reached or the written paint. For `draw` it is the share its `draw` act has revealed, 1 where it has none. For `radius` and `stroke_width` it is the written value, or the move's for `stroke_width`. For `text` it is the text as written. A chain of behaviors links through `pose` on the new keys exactly as on the old.

**[B04] `color` and `stroke` take a color word and land in the pose's tint** [F02]. A formula gives a palette role, a hex color, or `mix` of two. A shape painted with a gradient refuses a `frame.color`, as a move's color change does or should; the arc matches the move.

**[B05] `draw` is a share of the outline, held from 0 to 1.** It applies to any shape that gives an outline, the hand-written text among them, where it is the share of the writing. The formula's value replaces the act's share; a formula that wants the act's share reads `pose`.

**[B06] `radius` and `stroke_width` apply where the kind has them.** `radius` on `rect`, `polygon`, `star` and `path`; `stroke_width` on anything the paint keys paint. A negative value is held to 0.

**[B07] `text` sets the line again in each frame.** The formula gives a word, or a number written as Bingo writes it; `format` makes it `1,204`. The shape's extent is measured from the frame's text. A text with a `frame.text` refuses a `type` act and a `draw`, since both reveal the letters of one fixed line, and Convert to Paths refuses it for the same reason.

**[B08] A key the kind does not have is refused when the scene is read**, naming the kind and the `frame` keys it takes. `text` on a `rect` and `radius` on a `disc` are errors of `liven check`, not silent no-ops.

**[B09] The new keys are seen wherever the old ones are.** `Drawing.run(of:key:)`, `liven trace`, and `liven bingo --eval --key` answer for them. The inspector's In Each Frame lists and edits them with the value at the playhead. The timeline opens a graph lane for each numeric key, two lines for `scale` and `skew`; `color` and `text` have no lane, only the value at the playhead, since neither is a line on a scale.

**[B10] A behavior file's `frame` may use the new keys** [F03], and `echo` draws an earlier self with the values its formulas gave at that moment, as it does for place.

**[B11] A scene with none of the new keys pays nothing and moves no frame.** `./check-frames` must print `1149 frames, 0 differ`.

**[B12] The reference and one example.** `docs/liven.md` documents each key with a one-line formula, and an example scene shows a counter, a line that grows by formula and a color that follows a value.

---

## Calls you have not seen {#unseen-calls}

- `skew` is in the list [B01] though the sketch's table said only "the remaining targets of a move"; to drop it, strike it there.
- What `pose` means for `color`, `draw`, `radius`, `stroke_width` and `text` is in [B03]; each is my reading of "what the acts gave", and each can be changed there.
- A `frame.text` refuses `type`, `draw` and Convert to Paths [B07]; to let `type` reveal the letters of a changing line, say so and the arc defines it.
- `color` and `text` get no graph lane [B09]; to draw a color lane as a strip of swatches, add it there.
- No new reader comes with the new keys: another thing can read this thing's `at`, `size` and `tilt` and not its color or text. To add readers, name them.

---

## Open Questions {#open-questions}

- What a `SweptPose` holds [F04] decides how much the sweep grows. If it copies the whole pose, the tint and scale ride along and only `radius`, `draw`, `stroke_width` and `text` are new fields; if it holds four numbers, it becomes a record per key. Reading `Scene.swift` settles it, and it changes the size of the work, not the decisions.

---

## Non-goals {#non-goals}

- **A path's `d` by formula.** A morph stays a move's.
- **`fill` gradients by formula.** A color word only.
- **`pivot`, `index`, `shadow` or `hide` by formula.** Not asked for, and `index` would reorder drawing in each frame.
- **`step` formulas for the new keys.** A simulation owns place and its named `state` values; paint under physics is not this arc.

---

## Exit {#exit}

An arc. First the list and the reader [B01], [B02], with every use of `Scene.frameKeys` [F03] made to cope with a key that is not a pose number. Then the keys the pose already holds: `scale`, `skew`, `color`, `stroke`, `stroke_width`. Then `radius` and `draw`, then `text` with its refusals. Then the seeing [B09], the behaviors and `echo` [B10], the reference and the example, and `./check-frames`.

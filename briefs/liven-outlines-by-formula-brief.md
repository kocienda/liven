<!-- tug-brief: d1999126 -->
# Outlines set by formula

**Purpose:** A formula can place, size and turn a shape in each frame, and cannot change its outline. A body in depth needs outlines that change: a bone between two joints that tapers, and a trunk whose shape turns with it. A formula sets a limb's ends and width and a path's points in each frame, and Bingo gets a point in three dimensions to work them out with.

---

## Purpose {#purpose}

Round 1 of the depth mannequin spike (`spikes/depth-mannequin/`) built every bone as a rounded rectangle placed by three formulas, with a second thinner bar for taper, and built its chest and pelvis as blocks. It reads well at three quarters and in pure profile it "is a pole". The user, on the list of what the engine needs "to make this honest": "Four specific items. Let's improve the engine!"

This is the third of four engine briefs from the sketch of 2026-12-05, after `briefs/liven-frame-once-brief.md` and `briefs/liven-draw-order-in-time-brief.md` and before `briefs/liven-params-in-time-brief.md`.

---

## Evidence {#evidence}

**[F01] A formula sets twelve keys, none of them an outline.** `frameKeyTable` (`Sources/LivenKit/FrameKeys.swift`, lines 41 to 56): `at`, `size`, `tilt`, `opacity`, `scale`, `skew`, `color`, `stroke`, `stroke_width`, `radius`, `draw`, `text`. `readFrame` refuses any other (`Sources/LivenKit/Scene.swift`, lines 407 to 409). **(verified: I read the table; an agent read the refusal)**

**[F02] A `limb` is the right shape and cannot move its ends.** A `limb` is a tapered outline between `from` and `to`, `width[0]` across at one end and `width[1]` at the other, with `swell`, `belly` and `flat` (`Sources/LivenKit/Shapes/Figures.swift`, lines 97 to 180). `Scene.init` derives its place, length and tilt from its ends and refuses `at`, `size` and `tilt` on it (`Scene.swift`, lines 1059 to 1085). No move and no state takes `from`, `to` or `width` (`Scene.swift`, line 642; `Sources/LivenKit/States.swift`, line 109). A change of size scales its widths together and cannot change their ratio. **(verified by an agent's reading)**

**[F03] What that cost the spike.** A bone is a `rect` with a large radius placed by `frame.at`, `frame.tilt` and `frame.size`. Taper is a second bar: 8 of the mannequin's 30 real shapes. The trunk and head are a rounded rectangle and an ellipse whose width follows the yaw, symmetric front to back, so in profile there is no chest, seat or shoulder. Each lit front plate is a second shape clipped to the first: 3 shapes and 9 formulas. **(the spike agent's report; I looked at the sheets)**

**[F04] A shape is already rebuilt for a frame where a key asks.** `framedShape` (`FrameKeys.swift`, lines 117 to 122) rebuilds the shape value for a `frame.radius` or a `frame.text`, and `frameOutline` and `Figure.draw` call `outline(w:h:)` fresh in each frame for every thing that has not come to rest (`Scene.swift`, lines 2128 to 2130). So an outline that depends on a frame's values is no new kind of work for the painter. A limb's ends also decide its pose, so they pass through `applyFrame` as well. **(the code by an agent's reading; that it is "no new kind of work" is its inference and mine)**

**[F05] A path's `d` is parsed once, and morphs only between two written outlines.** `PathShape` parses its `d` at init (`Sources/LivenKit/Shapes/Path.swift`, lines 44 to 49). A move's `d` is parsed and paired with the shape's own at load, and each frame only blends the pair (`Scene.swift`, line 1835; `Sources/LivenKit/PathMorph.swift`, lines 78 to 86), into `Pose.outline`, which `frameOutline` and the painter read. A formula can build a `d` as a word with `join`, but only when the movie is read. There is no notion of a path through named points. **(verified by an agent's reading)**

**[F06] What reads an outline in a frame.** `frameOutline`; `clip` and `trace`; `op`, through `combine`; the light edge; `along`, `heading` and `length` in a formula; a shape's `extent`; `Corners` inside a path's outline; `Wobble`; and the rest poses' kept outline. All of them read through `frameOutline` or the pose's outline, so they follow an outline that a formula changes. Two things do not: the Stage's hit box is the pose's box (`Sources/LivenKit/Layout.swift`, line 202), and a move's `along` a named shape is measured once at rest (`Scene.swift`, lines 1220 to 1236). **(verified by an agent's reading)**

**[F07] Bingo has numbers, points and words.** `Bingo.Value` (`Sources/LivenKit/Bingo.swift`, lines 12 to 15). The spike carried a body point as a number for x beside a point for depth and height, and wrote rotation and projection by hand in a ladder of functions. A third kind of value touches `tomlValue`, `kind`, `text`, `arithmetic`, `mix`, the point functions, `FrameKey.Value.accepts`, `given` and `SweptPose`; point functions are entries in `Bingo.functions` (lines 1734 to 1860). **(verified by an agent's reading)**

**[F08] The hand prototype met the same wall at load.** It carried its view as three projected points and its hand as thirteen numbers, and named "points in three dimensions" and "a function that returns several values" as wishes; `briefs/liven-rig-engine-tools-brief.md` left both as non-goals. **(verified: that brief's Non-goals, written in this session)**

---

## Decisions {#decisions}

**[B01] A `frame` formula sets a `limb`'s and a `line`'s ends.** `frame.from` and `frame.to` are points, in the space the shape's written ends are in. The shape's place, length and tilt follow from them, as they do when it is read, so nothing else has to be written. A two-ended shape still refuses `frame.at`, `frame.size` and `frame.tilt`, for the reason it refuses them written.

**[B02] A `frame` formula sets a `limb`'s widths and its swell.** `frame.width` is a point, the width at each end, and `frame.swell` a number or a point as `swell` is written. A forearm seen end on is short and thick; seen from the side, long and tapered: that is two values of the same three keys. `belly` and `flat` stay as written.

**[B03] A path's outline is set by formula through its points.** A path may be written through points, each a point value, with how the outline passes each one (a corner, a smooth curve, a round of a radius); and a `frame` formula gives the points for the frame. The outline's structure is fixed when the movie is read and only its numbers change, so nothing is parsed in a frame ([F05]) and a morph, a clip and a wobble have the same segments in every frame. This is what a trunk, a pelvis and a head in depth are: one outline whose points are the projected corners of a solid. `frame.d` as a word built by `join` is not offered: it would parse text in every frame and could change the number of segments under a clip.

**[B04] Bingo gets a point in three dimensions.** A third kind of point, written `[x, y, z]`, with the arithmetic points have. With it: a rotation about each axis, a projection to a point of the frame that also gives its depth, and the length and the mix that points have. The projection is orthographic with an optional lift of nearer points, which is what the spike found reads well; a camera with a place is the method notes' sub-project 1 and is not this. A point in three dimensions is a value in a formula and in a `let`; no key of a shape takes one.

**[B05] A function may give more than one value.** A `fn` may return a list of values that its caller takes apart by place, so one call poses a leg and gives its hip, knee and ankle. Under `briefs/liven-frame-once-brief.md` a `let` holding that list is worked out once for the frame.

**[B06] Everything that reads an outline follows it, and a test holds each.** `clip`, `trace`, `op`, the light edge, `along`, `heading`, `length`, `extent`, `Corners` and `Wobble` read the frame's outline ([F06]). The Stage's hit box follows a limb's ends because its pose does. A move's `along` a shape whose outline a formula changes is refused when the movie is read, with the shape named, since it would ride an outline that is no longer there.

**[B07] States and moves are left alone.** A pose or a `[[go]]` still cannot carry a limb's width. Whether it should is decided in `briefs/liven-params-in-time-brief.md`, which removes most of the reason to want it.

**[B08] The checks.** `just test` green and `./check-looks` passing; no written movie changes, since every key here is new. New tests: a limb whose ends a formula moves, against the same limb written at those ends, frame by frame; a width that changes; a path through points against the same outline written as `d`; a clip, an `op` and an `along` over a changing outline; each new function of [B04] against values worked out by hand; the refusal of [B06]; one worker against many.

**[B09] The measure is the mannequin's shape count.** Before the arc is judged done, the member is copied to scratch and rebuilt on these keys: one `limb` a bone, the trunk and pelvis one path each. The count of shapes and formulas, and `liven check` on the scene, are reported against round 1's 30 real shapes and 120 formulas.

---

## Open Questions {#open-questions}

- **How a path through points is written ([B03]).** A list of points with a word for each join, a `kind` of its own, or keys on `path`. It is a word in the language people write and is worth settling with examples before code: a trunk, a hat's brim, a hand's palm.
- **Whether `polygon` takes points by formula too.** It is the cheapest outline through points there is, and may be most of [B03] for a first cut.
- **How a three-dimensional point reads in the app.** The inspector shows a `frame` formula's value at the playhead. A value no key takes never reaches it, by [B04], so perhaps nothing.
- **Whether [B05] is a list value or several names bound at once.** The first is general and adds a kind of value; the second is narrower. `Scope.lists` already exists for data.

---

## Non-goals {#non-goals}

- **A mesh, a renderer, a camera.** Solids are worked out by formulas and drawn as flat outlines. A camera with a place belongs to the method notes' sub-project 1.
- **`frame.d` as text.** [B03].
- **A capsule kind, or `each` over a member's own parts.** Wishes of the hand prototype; a `limb` by its ends is the capsule.
- **Hidden surfaces.** Which outline is in front is `briefs/liven-draw-order-in-time-brief.md`'s; an outline does not cut another unless a `clip` says so.
- **Any drawing.** The mannequin's profile is the spike's round 2.

---

## Exit {#exit}

**An arc,** opened once `briefs/liven-draw-order-in-time-brief.md` has landed, since both change the `frame` keys' table and `applyFrame`. The order inside it: [B01] and [B02], which are small and give the mannequin its bones; [B04] and [B05], which shorten every figure's block; then [B03], the largest, after its form is settled. It lands with its tests ([B08]), `docs/liven.md`'s sections on `frame`, `limb`, `path` and Bingo, the lines `liven shapes` and `liven bingo` print, and `CLAUDE.md`'s layout where what it says of `FrameKeys.swift`, `Shapes/Figures.swift` and `Bingo.Value` becomes incomplete.

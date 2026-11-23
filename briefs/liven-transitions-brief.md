# Liven transitions: paint and opacity on a move, affine transforms, and states

**Purpose:** A scene cannot change a colour, hold a partial opacity, skew or flip a thing, or turn it about anything but its centre; and to rearrange several things the writer, usually the model, writes one `move` per thing and tracks where each stands. This brief settles how a move comes to carry paint, opacity and the rest of an affine transform, and how a scene names whole pictures (`state`) and goes between them (`go`), as Keynote's Magic Move does between slides.

---

## Purpose {#purpose}

The user asked for three things together:

> - transition of colors and opacity
> - affine transitions of shapes and paths.
> - would some kind of Keynote-style magic move (or equivalent) simplify how the model can think about setting up more complex transitions between scenes?

The first two are gaps in what an act can change. The third is a question about how the model thinks: whether writing pictures and letting the engine find the motion is simpler than writing the motion. The answer reached was yes, and that the three are one change in two layers: the first two widen what a `move` can change, and the third writes moves from pictures, so it is only as capable as a move is.

---

## Evidence {#evidence}

**[F01] A pose is a place, a size, a tilt and an alpha, and nothing else.** `Scene.Pose` in `Sources/LivenKit/Scene.swift` is `x, y, w, h, tilt, alpha, morph`, with `outline` for a morphing path and `path` for one built by `op`. Every act writes into it in `Scene.pose(_:_:)`, and `Scene.paint` draws from it. **(verified)**

**[F02] Alpha only ever comes from a fade to or from nothing.** `fly.fade` and `appear` fade in, `move.fade` is the share of the trip at which a fade out to nothing starts, `exit` and `tuck` fade out, and an `accent`'s `fade` dims and comes back. `Scene.shapeKeys` and `Scene.groupKeys` hold no opacity key, so nothing rests at 40%, and nothing dims and stays dimmed. **(verified)**

**[F03] Paint is read once, when the shape is made.** `Paint.init` (`Sources/LivenKit/Paint.swift`) reads `color`, `stroke` and `stroke_width` into `Fill` values and a width when `ShapeKind.make` runs, and the other kinds read their `color` the same way. `ShapeFrame` (`Sources/LivenKit/Shapes/Shape.swift`) carries no paint, so no act can change one. `#rrggbbaa` is the only partial opacity a scene can write, and it is fixed. **(verified)**

**[F04] The transform is translate, rotate about the centre, and a re-layout at `w` by `h`.** `Scene.paint` calls `translateBy`, `rotate` and then `shape.draw` with the frame's `w` and `h`; `frameOutline` builds the same placement for a clip, a boolean path and a track. There is no skew, no flip and no pivot. A shape's `size` re-lays it out, so a `rect` keeps its corner radius as it grows. **(verified)**

**[F05] A group's scale is one number.** A group's `w` and `h` both hold its scale, and `Scene.mapped(_:through:)` reads `g.w` alone. It takes three branches (untilted and unscaled, untilted, turned) so that a rigid group draws exactly the arithmetic of the same shapes placed one by one. **(verified)**

**[F06] A move's targets hold, except `tilt`.** In `pose`, `to`, `size`, `scale` and a morphed `d` each change `rest` only when the move gives them. `tilt` is read with `or: 0` and assigned unconditionally (`after.tilt = m.tilt`), so a move that names no `tilt` takes the thing to tilt 0. The posted Shorts' frames depend on this. **(verified)**

**[F07] A thing's moves chain in the file's order.** `pose` walks `a.moves` as read, each starting from the `rest` the one before left. Nothing sorts them by time. **(verified)**

**[F08] A named move already becomes an ordinary act when the scene is read.** `expand` in `Scene.init` calls `MotionCatalog.expand`, and the act it returns remembers its use (`MoveUse`, `SceneSchedule.Named`), so `liven check` and the timeline show a `fly` or an `exit` labelled with the move's name. A feature that writes acts at read time needs nothing new in the frame loop. **(verified)**

**[F09] The posted Shorts' frames must not move.** `./check-frames` must print `1149 frames, 0 differ` after any change to the engine (`CLAUDE.md`, Rules). **(verified, as the project's rule; not run for this brief)**

**[F10] The canvas reads the pose.** `SceneLayout` (`Sources/LivenKit/Layout.swift`), `Guides`, and the app's `Placing`, `PointEditing` and `Selection` find and drag things by where the pose puts them (`CLAUDE.md`, Layout). A transform the pose gains is one they must each follow or refuse. **(read from the project's description, not from each file)**

**[F11] The model writes scenes from the reference.** Both connections' instructions end with `docs/liven.md` from "The three layers" to "The app" and the text of `liven shapes`, `curves` and `moves` (`CLAUDE.md`, `ClaudeCode` and `Reference.writing`). What the reference says is what the model knows. **(read from the project's description)**

---

## Decisions {#decisions}

### Paint and opacity

**[B01] A shape and a group take `opacity` at rest, from 0 to 1.** It multiplies the alpha the acts give, as a group's alpha already multiplies its children's. It is a new key in `shapeKeys` and `groupKeys` with a default of 1, which multiplies exactly, so a scene that does not name it draws as before [F09].

**[B02] A `move` takes `opacity`, `color`, `stroke` and `stroke_width` as targets that hold.** A key left out means no change, as `to` and `size` behave [F06], and a move with only `color` is a colour change where the thing stands. The colour change belongs on `move` and not on a new act because a move is a trip to another pose, and this is the pose growing; it is also what lets a state be a pose [B11].

**[B03] `color` on a move is for every kind that takes `color`; `stroke` and `stroke_width` are for `path`, `rect` and `disc`.** `liven check` refuses the others by kind. The paint a move has reached reaches the shape through `ShapeFrame`, since paint is otherwise fixed at reading [F03].

**[B04] Colours blend in sRGB with alpha premultiplied; a gradient blends with a gradient of the same kind and as many stops.** A flat colour counts as a gradient of that one colour, so a colour and a gradient blend. A linear gradient's `angle` blends as a number. Two gradients that differ in kind (linear, radial) or in stop count are refused by `liven check`, which names both.

**[B05] `fade` keeps its meaning, and `fade` beside `opacity` on one move is refused.** `fade` is a fade out to nothing from a share of the trip [F02]; `opacity` is a value to arrive at. One move says one of them.

**[B06] An `accent` takes `color` as a fifth peak.** A flash to a colour and back is then one line, on the accent's own wave, and like the other four it is nothing at the accent's start and end.

### Affine

**[B07] A shape and a group take `skew = [x, y]` in degrees, at rest and on a move; `scale` may be two numbers wherever it is one, a group's included, and a negative number flips.** These with `at` and `tilt` are a whole affine transform, written as the numbers a person thinks in.

**[B08] A shape takes `pivot`: the point its tilt, scale and skew act about.** It is a named point of its box (`"top-left"`, `"bottom"` and the rest of the nine) or an offset from its centre. A group takes none: its origin is its pivot already.

**[B09] Each component blends alone; no matrix is ever interpolated.** A quarter turn then stays a turn mid-trip, where a blend of two matrices shrinks through the middle. A matrix is built from the numbers only to draw.

**[B10] A skew or an uneven scale is a true transform, and `size` stays a re-layout.** A skewed `rect`'s stroke, corners and text stretch with it; a `rect` resized by `size` keeps its radius, as now [F04]. `frameOutline` takes the same transform, so a `clip`, an `op` and a track named by `along` agree with what is drawn. A `tuck` takes skew to 0 as it takes tilt to 0. The pose carries a matrix only where a skew or an uneven scale is in the chain of groups, and every other scene keeps today's three-branch arithmetic [F05], which is how the posted frames stay put [F09].

### States

**[B11] A scene names pictures under `[state.<name>]`, each a table keyed by a shape's `id` or a group's name, holding a move's targets.** Those are `at`, `size`, `scale`, `tilt`, `skew`, `opacity`, `color`, `stroke`, `stroke_width` and a path's `d`. A kind's own keys (`text`, `radius`, `glyph`) are not a state's to change, because a move cannot change them.

**[B12] A state is complete.** It is the scene as written with the state's overrides. Going to a state takes every thing that any state names to its value in that state, which is its written value unless the state says otherwise. The scene as written is the state `rest`, which a `go` may name and no `[state.rest]` may redefine. The user chose this over a state that changes only what it names: that is less to write, and makes the picture depend on which transitions ran before it. A thing no state names is never touched by a `go`.

**[B13] `[[go]]` takes the scene to a state: `to`, `at`, and optionally `dur`, `ease` and `stagger`.** The names `state` and `go` are the user's choice over `transition`. `dur` defaults to the style's move, as a move's does.

**[B14] A `go` becomes one `move` per thing whose picture differs, when the scene is read.** It is the mechanism a named move uses [F08]: the frame loop gains nothing, `liven check` and the timeline show moves, and each remembers the state it is from, so its bar is labelled with the state's name. Every made move writes all its targets, `tilt` among them, so the default of [F06] cannot surprise a state.

**[B15] A made move takes its place among the thing's written moves by its start time; written moves keep the file's order among themselves.** Moves chain in order [F07], so a made move must start from where the thing stands at that time. Written moves are not re-sorted, because that could move a posted frame [F09].

**[B16] A thing that is absent from a picture is `opacity = 0` there.** It fades across the transition, as an object on one Keynote slide and not the next does. It has not left the scene, so a scene that ends in a state says `end`, as any scene whose shapes never leave does.

**[B17] A state can be drawn with no timing.** `liven still --state <name>` draws the picture, and `draw_frame` takes `state`, so the model looks at each picture it wrote before it looks at the motion between them.

**[B18] States are within one scene file.** The user's call: no transition across scene files for now.

### Across all three

**[B19] The order is paint and opacity, then affine, then states.** States need only the first to be useful, and take up skew, scale and pivot with no further work once the second lands [B11].

**[B20] Each part lands with its section of `docs/liven.md`, and with `liven check`'s refusals.** The reference is what teaches the model [F11], so a key the reference does not describe is a key the assistant will not write.

**[B21] The app follows the engine in its first cut and adds no new gesture.** The canvas draws a skewed thing's box skewed and keeps move, resize and tilt working on the unskewed numbers [F10]; `skew`, `pivot` and `opacity` are fields in the inspector's Arrange and Format panes; a move's new keys are fields in Acts; the timeline labels a made move with its state and shows each `go` on the ruler.

---

## Open Questions {#open-questions}

- **How a state names a shape inside a prop's use.** A scene knows such a shape as `<use>/<id>` (`Props.scoped`), and a slash in a TOML key must be quoted. Whether a state may name one at all, or only the use's group, wants a look at how `Props.scoped` names resolve and at what a prop's own acts would mean beside a made move.
- **What a made move does to a thing in mid-move.** A written move and a `go` may overlap in time on one thing. The chain of [F07] gives an answer (the later one starts from the earlier one's end, so the thing jumps), and `liven check` could note it as it notes a traveller that jumps to its track. Whether a note is enough, or the overlap should be refused, is a judgment best made with a scene that does it in hand.

---

## Non-goals {#non-goals}

- **A magic move across two scene files.** A Liven scene is one file with one timeline; pairing two files by `id` is a sequence of scenes, a different feature. Set aside by the user for now [B18].
- **A state that changes only what it names.** Rejected for [B12]: the result would depend on the order of earlier transitions.
- **Tweening a kind's own keys.** A `text`'s words, a `rect`'s `radius`, a `pill`'s glyph do not blend in this work [B11]. Each would be its own decision about what the middle looks like.
- **Blending matrices.** Rejected for [B09].
- **A new act for colour.** Rejected for [B02]: it would leave a state unable to carry paint without a second expansion.
- **Changing what a move with no `tilt` does.** The default of [F06] stays, since posted frames rest on it; [B14] steps round it.
- **Editing a state on the canvas.** Choosing a state and dragging things into its picture is the natural next stage and is not in this one [B21]. Nor is a skew handle.
- **A thing's `enter` and `leave` moves playing when a state brings it in or takes it out.** The first cut fades [B16].

---

## Exit {#exit}

**An arc**, in three parts that land in the order of [B19], each leaving `./check-frames` at `1149 frames, 0 differ`:

1. **Paint and opacity.** `opacity` at rest; the four new targets on `move` and `color` on `accent`; the blend of colours and gradients; paint through `ShapeFrame` to every kind that takes `color`; the refusals; the reference; the inspector's fields.
2. **Affine.** `skew`, two-number `scale` and `pivot`; the matrix path in the pose and in `mapped(_:through:)`, taken only where one is in the chain; `frameOutline`, `SceneLayout` and `Guides` following it; `tuck`; the reference; the canvas's skewed box and the Arrange pane's fields.
3. **States.** `[state.<name>]` and `[[go]]` read and checked; the expansion into moves, placed by time; `rest`; `liven still --state` and `draw_frame`'s `state`; the schedule's label and the timeline's ruler; the reference, with a worked example the model can copy.

The two open questions belong to the third part and want settling before it is walked.

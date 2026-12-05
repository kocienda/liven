<!-- tug-brief: 37249fb4 -->
# Draw order in time

**Purpose:** A shape's place in the drawing is fixed when a movie is read, so a figure that turns cannot put its arm behind its body without being drawn twice. `z` becomes a value a formula sets in each frame, sorted across a whole sprite, and a sprite gets a `z` against the movie's other things.

---

## Purpose {#purpose}

Round 1 of the depth mannequin spike (`spikes/depth-mannequin/`) drew each arm and one leg twice, a copy in front of the body and a copy behind, and showed one of them by its opacity. The user: "We need to get rid of this draw order limitation, yes? No faking please."

This is the second of four engine briefs from the sketch of 2026-12-05. It follows `briefs/liven-frame-once-brief.md` and is followed by `briefs/liven-outlines-by-formula-brief.md` and `briefs/liven-params-in-time-brief.md`.

---

## Evidence {#evidence}

**[F01] `z` is a reorder of the shape list at load.** `CastMembers.sortByZ` (`Sources/LivenKit/Rig.swift`, line 232), called once from `Scene.init` (`Sources/LivenKit/Scene.swift`, line 919) before any shape is given its index, sorts the shapes of each group among the places that group's shapes held. It keys on a shape's `in` (line 244), so it orders within one part, or within a use's own group, and never across them. It landed in `fbd7ea78`, whose brief left open "Whether the draw order may also be a `frame` key". **(verified: I read `sortByZ`; an agent confirmed the call site and the key)**

**[F02] The painter walks one array in order.** `Scene.paint` goes through `actors.enumerated()` (`Scene.swift`, lines 2341 to 2378). Nothing asks about depth after the load. **(verified by reading)**

**[F03] What the spike had to double.** Each arm, five shapes, against everything else of the body: in front while its shoulder is level or near, behind once the shoulder is a quarter head behind the spine, changing twice in a full turn. The two legs against each other, five shapes, swapping as the yaw passes 0 and 180. Fifteen copies and 75 formulas in all. Three orders are wrong in round 1, fake or not: a forward thigh against the pelvis, a hand against a thigh on the back swing, and the nose, hidden by opacity from behind where it should simply be behind the head. **(the spike agent's report; I looked at the sheets)**

**[F04] Within one group is enough for the mannequin and not for a real figure.** The mannequin's 45 shapes sit in the use's one group, with no parts. A rigged figure's arm is a part, a group at its joint, so that a pose can turn it and a hand can hold a thing in a slot; its shapes and the trunk's are then in different groups. **(the spike agent's report, which matches how `individual.toml` is built)**

**[F05] A use is one contiguous run of the array.** `CastMembers.expand` appends a use's shapes in the member file's order, each `in` `<use>/<part>` or `<use>` (`Sources/LivenKit/CastMemberFile.swift`, lines 1194 to 1237). What a movie puts in a slot is moved into that run at the slot's place (`reorder`, `Rig.swift`, lines 184 to 226), and a label is appended last. No range is stored: code finds a use's shapes by scanning with `isUnder`. **(verified by an agent's reading)**

**[F06] What assumes that the array's order is the draw order.**
- `edgeStarts` and the echoes' starts, each "the first shape under the group that is not hidden", built once at load (`Scene.swift`, lines 1551 to 1558), and `paintEcho`, which takes a group's shapes in array order (lines 2348, 2425).
- Picking on the Stage: `Selection.topmost` takes the last drawn shape whose box holds the point (`Sources/LivenAppCore/Selection.swift`, lines 118 to 126).
- `SceneLayout`, which lists shapes in array order (`Sources/LivenKit/Layout.swift`, lines 272 to 288).
- The app's words: `TimelineReordering` and `Arranging` both say the file's order is the draw order, which a load-time `z` has already made untrue.

What does not: `clip`, `trace` and `op` name a shape by its index, which a per-frame order would leave alone; `ShadowGate` is a lock per shape; `index` and stagger are tied to file order by `sortByZ` itself; the timeline's rows are placed by the file. A shape with no name and no `id` takes its wobble seed from its rank in the array (`Scene.swift`, lines 1590 to 1594), which a per-frame order must not disturb. **(verified by an agent's reading)**

**[F07] A new `frame` key is cheap to register and already counts as a change.** A key goes in `frameKeyTable` (`Sources/LivenKit/FrameKeys.swift`, lines 41 to 56), in `given`, and in the switch of `applyFrame` (`Scene.swift`, lines 1988 to 2035). It must be appended, not inserted: `FrameKeysTests.testTheOldKeysKeepTheirPlaceInTheOrder` pins the list. Any formula that is not still stirs its thing for the whole movie without the key being named anywhere (`Sources/LivenKit/ChangeSpans.swift`, line 102), so the quiet spans and rest poses need no change to be right. **(verified by an agent's reading)**

**[F08] The GPU painter's plan paints in the array's order and merges neighbors.** `.tug/arcs/gpu-painter/plan.md`: the frame plan "mirrors this walk exactly … for each actor `n` in order"; adjacent items are merged into one draw when their vertices are contiguous; its test asserts the items are "exactly the actors `paint` would draw, in order". It says nothing of `z`. That arc is in paperwork, with no branch. **(read by an agent; the arc's state from `tugtool arc list`)**

**[F09] The doorway is faked too.** In the spike's scene the figure comes out from behind a flat drawn after it in the file. A figure that walks round a table, in front of it and then behind, needs its own place among the movie's things to change in time. **(the spike agent's report)**

---

## Decisions {#decisions}

**[B01] `z` is a `frame` key.** `frame.z = "= …"` on a shape gives its place for the frame, a number, larger in front, the meaning `z` has today. It is appended to the table ([F07]). A written `z` stays what it is, worked out when the movie is read, and is what `pose` gives a `frame.z` formula.

**[B02] In a use, `z` sorts across the whole sprite.** The shapes of one use of a cast member are ordered together by `z`, whichever part each is in, over the places the use's shapes hold in the drawing ([F05]). A thing a movie puts in a slot sorts with them, so a held thing goes behind the body with the hand. This changes what the load-time `z` of `fbd7ea78` does inside a member with parts, where it sorted each part alone; the brief says so plainly, and the arc checks the two members that use it (`spikes/target-frames/props/individual.toml` and the hand prototype under `reference/`) and reports any shape that moves.

**[B03] Outside a use, `z` sorts within a group, as it does today.** A movie's own shapes in one group, or in none, are ordered among themselves. Nothing here changes.

**[B04] A sprite and a group take `z` too.** A use's `z`, and a group's, written or by `frame`, places the whole sprite or the whole group among the things beside it, so a figure passes behind a table and then in front of it ([F09]). A group is still a transform and not a layer: its `z` says where its run of shapes is drawn among its siblings and nothing else.

**[B05] Equal `z` keeps the file's order, and a thing that gives none is 0.** As today. A movie with no `z` anywhere draws exactly as it does now and pays nothing: the sort is made only for a group or a use that holds a `frame.z`.

**[B06] Everything that reads the order reads the frame's order.** The painter; the first shape of a group for a light edge and an echo ([F06]), which become the first drawn in that frame; and picking on the Stage, which takes the topmost as drawn at the playhead. Stagger, `index`, a shape's wobble seed and every index by which `clip`, `trace` and `op` name a shape stay tied to the file, and a test holds each.

**[B07] The order is one of the things kept for a frame.** It is worked out once per frame for a use, not once per shape, and kept with the frame's other values under `briefs/liven-frame-once-brief.md`. Sorting a use's forty shapes is nothing; working forty depth formulas out twice is what [B01] and [B02] of that brief exist to stop.

**[B08] The GPU painter's plan is told.** Its frame plan must take the frame's order, not the array's, and merging neighbors must follow that order ([F08]). Whichever of the two arcs lands second carries the change; this brief's arc adds a line to that arc's brief or plan, where they live, so it is not found out by a failing test.

**[B09] The app says the truth about order.** Where `TimelineReordering` and `Arranging` tell the user that the file's order is the draw order, a thing whose order is set by `z` says so: dragging its row still changes the file, and the inspector shows that `z` decides. No new control is asked for here beyond not misleading.

**[B10] The checks.** `just test` green and `./check-looks` passing, with every existing test of `DrawOrderTests`, `EchoTests`, `EdgeCoreTests` and `SelectionTests` unchanged or changed only where [B02] changes a rule, each such change named. New tests: an order that swaps at a known time, drawn before and after; a use with parts sorted across them; a slot's content sorted with its hand; a sprite passing a movie's shape; picking at a frame where the order has swapped; one worker against many.

---

## Open Questions {#open-questions}

- **Whether [B02] should be asked for or be the rule.** Sorting across a whole sprite is right for a figure in depth. A member that used `z` within a part and relied on parts drawing in file order would move. The two members that use `z` today are both spike material; if either moves in a way that matters, the alternative is a key on the member that says its `z` is the sprite's.
- **What `z` means between two sprites that each sort inside.** [B04] orders sprites whole. Two figures whose arms pass through each other is not a case anybody has asked for.
- **Whether a `[[go]]` or a pose may set `z`.** A state carries what a move can. A pose that raises an arm in front of the body wants it; it may fall to `briefs/liven-params-in-time-brief.md`.
- **How the Score shows a thing whose order changes.** A row has one place. Nothing asks yet.

---

## Non-goals {#non-goals}

- **A depth buffer, or sorting by anything but a number the movie gives.** The engine does not know depth; a formula says it. One shape is wholly in front of another or wholly behind.
- **A shape partly in front and partly behind,** such as a thumb through fingers. That is two shapes, or a `clip`, as it is today.
- **Layers.** A group does not become a layer that is flattened and composited.
- **Faster formulas.** `briefs/liven-frame-once-brief.md`.
- **Any drawing.** Taking the fifteen doubled shapes out of the mannequin is the spike's round 2.

---

## Exit {#exit}

**An arc,** opened once `briefs/liven-frame-once-brief.md` has landed. It lands with its tests ([B10]), `docs/liven.md`'s paragraph on `z` rewritten for [B01] to [B05], and `CLAUDE.md`'s layout changed where it says `z` is "no `frame` key". Before it is judged done, the mannequin's member is copied to scratch, its `# z-fake` pairs collapsed to one shape each with a `frame.z`, and the scene drawn: the turn must look as round 1's does, with thirty shapes in place of forty-five.

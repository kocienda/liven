# A rig in a prop: parts, poses, gestures and slots

**Purpose:** A cast member is a flat drawing. Nothing in it can turn at a joint, open, or take a pose, so animating one means redrawing it in the scene. Members should be easy to animate.

This is the second of four briefs from one sketch. It stands on `briefs/liven-style-folders-brief.md` and comes before `briefs/liven-rigged-cast-brief.md`, which draws the cast with what this adds.

---

## Purpose {#purpose}

The user asked: "Can we create cast members and shapes such that they will be *easy to animate*? What would that be like? How would we go about that? What engine support would we need? How would we need to design and implement cast members differently?"

---

## Evidence {#evidence}

**[F01] A member is a flat list of shapes.** The `kid` in `Sources/LivenKit/BuiltInProps.swift` draws both arms as one path (`M 96 170 … Z M 204 170 … Z`), both legs as another, and the socks and shoes the same way. No arm, leg or head can be moved on its own. **(verified)**

**[F02] A prop file holds no groups, states or moves.** `docs/liven.md`, "Props", lists what a prop file may say: `about`, `params`, `template`, `shape`, `bingo`, and the `height`, `lines` and `form` of its sizes. A prop's shape may carry an `id`, which a scene knows as `<use>/<id>`. **(verified)**

**[F03] A scene has what a rig needs, outside a prop.** A group is a transform with its own origin, tilt and scale, may be `in` another, and takes acts; `[state.<name>]` names a picture of the scene and `[[go]]` moves to it, changing `at`, `size`, `scale`, `tilt`, `skew`, `opacity`, paint and a path's `d`; a named move is a file of acts used as `enter`, `leave` or `accent`; a `clock` loops what is inside a group (`Examples/walk.liven`, `Examples/spinner.liven`). **(verified)**

**[F04] A path's `d` already morphs.** `PathData.paired` and `blend` in `PathMorph.swift` pair two outlines for a move or a state. A mouth or a brow drawn as one path can change shape with no new support. **(verified)**

**[F05] An anchor does not follow.** `on` is resolved once with the target at rest; "nothing follows a target as it moves". A `frame` formula can read `at('<name>')` in each frame, so a thing can be made to follow another by formula. **(verified)**

**[F06] The light edge is drawn once per use.** `edge = true` draws the outline again before the first shape of its group or prop use (`Scene.edgeStarts`, `Scene.paintEdge`). With parts that move apart, where each part's edge is drawn is not settled by today's rule. Inferred from the description of `edgeStarts`; the spike will show it.

**[F07] A prop's small forms are separate drawings.** `[form.small]` and `[form.mark]` each have their own shapes (`PropFile.forms`), so a rig written for the full form says nothing about them. **(verified)**

---

## Decisions {#decisions}

**[B01] A member carries its own rig.** What makes it animatable is written in the prop file, once, and every scene that uses the member gets it. The alternative, rigging in each scene, is what [F01] forces today.

**[B02] A rig is five things.** These are what "easy to animate" means here:

| Thing | What it is | What the engine needs |
|---|---|---|
| Parts | Each thing that moves is a named group with its origin at the joint, nested where a hand is on an arm | Groups inside a prop, addressed from a scene as `<use>/<part>` |
| Poses | The member's own named pictures: a folder `open`, a lock `unlocked`, a person `wave` | States inside a prop, and a scene's `go` that names a use and a pose |
| Gestures | Short moves the member knows: `blink`, `nod`, `type`, `ring` | A prop's own named moves over its parts, played by a use; loops ride the clocks there are |
| Slots | A screen, a page or a bubble that takes the scene's content | A named part a scene's shapes can be `in`, clipped to its outline |
| Sockets | A hand, a mouth or a port where something attaches and follows | Named points; perhaps a convention only, given [F05] |

**[B03] A spike comes before the engine work.** Three members, the `kid`, the `laptop` and the `folder`, are rigged by hand in a scene with today's groups, states and moves ([F03]), and animated. What could not be said, or was said badly, is the list of engine work; the table in [B02] is the hypothesis the spike tests, and a row the spike shows unneeded is dropped.

**[B04] The drawing rules change with the rig.** A limb is a tube with round caps or a part that overlaps its neighbor at a round joint, so a turn opens no gap. Each part that moves is its own shape or group, never one path with another ([F01]). A face's brows, lids and mouth are single paths so a pose can morph them ([F04]). These rules are written into each style's manner text.

**[B05] Part and pose names are standard by class.** A person, a device, a container and a sign each have one list of part names and one list of pose names, so a scene written for one person works for another, and for the same member in another style (the name contract of `briefs/liven-style-folders-brief.md`, [B05]).

**[B06] The full form is rigged; the small and mark forms rest.** A 48 px or 24 px drawing has too little in it to pose ([F07]). A pose or a gesture asked of a use drawn in a small form is that form at rest, and `liven check` notes it.

**[B07] The rig comes before the inventory.** Every member drawn before the rig exists is drawn twice. The user settled this: "rig before inventory".

---

## Calls you have not seen {#unseen-calls}

- The spike's three members are the `kid`, the `laptop` and the `folder`, one each of a person, a device and a container; name others if a different three would teach more.
- The five words, parts, poses, gestures, slots and sockets, are mine; the keys a prop file writes for them are the arc's to choose after the spike.
- A pose asked of a small form is noted by `liven check` and not refused ([B06]); it could be a refusal.

---

## Open Questions {#open-questions}

- **Whether a param can be a dial.** A member's `open` running from 0 to 1 under a formula would animate with no pose at all, but params are filled into the file when it is read. Whether poses and `go` are enough, or a param that changes in time is wanted, is what the spike is for.
- **Where a moving part's light edge is drawn** ([F06]). Per part, or once for the member under all its parts. The spike's pictures settle it.
- **Whether sockets need the engine.** A thing following a hand by `at('<use>/<part>')` may be enough ([F05]); an `on` that follows may be wanted. The spike settles it.

---

## Non-goals {#non-goals}

- **Bones, skinning or inverse kinematics.** A rig here is rigid parts on joints and morphing paths, which is what the engine's groups and moves already are.
- **Redrawing the cast.** That is `briefs/liven-rigged-cast-brief.md`; the spike's three members are thrown away.
- **Rigging the small and mark forms** ([B06]).

---

## Exit {#exit}

**A design spike, then an arc.** The spike is a folder under `spikes/` with the three members rigged by hand, a scene that animates each, and a short written list of what the engine could not say. The arc is opened on this brief revised with that list, and adds the rows of [B02] the spike kept: groups and states inside a prop first, since the rest stand on them, then a use's `go` to a pose, gestures, slots, and the edge of [F06]. No posted Short's frame moves: `./check-frames` prints `1149 frames, 0 differ`.

<!-- tug-brief: d1cabfb3 -->
# Depth with y up

**Purpose:** Everything Liven states in depth today has y running down, which makes its space left-handed, and the approved hand is written that way by hand. The engine's world has y up. This piece turns over what is stated in depth before any engine work lands on it, so nothing is carried into the engine in the old sense.

It is the first piece of `briefs/liven-engine-in-depth-brief.md`, cited here as the direction, and runs after `liven-resting-sprite-load` lands and before `briefs/liven-engine-module-brief.md`.

---

## Purpose {#purpose}

The user, 2026-12-06, on the axes: "make y go up now." And asked whether Bingo's points in depth and the approved hand could stay as they are: "We need to queue this in before the engine work starts. We need to turn over the hands. We can't carry forward this already decided hand geometry as debt/baggage. So we need to rewrite the approved hand to do this y-coordinate change."

---

## Evidence {#evidence}

**[F01] Depth in Bingo has y down.** — `Sources/LivenKit/Bingo.swift`: `rotx(p, a)` tips "its top toward the viewer", `roty` sends "a point in front going to the frame's right", `rotz` turns "clockwise in the frame as `tilt` turns", `z(p)` is "larger nearer the viewer", and `project(p, lift)` lays a point on the frame as `[x, y·(1 + lift·z)]` with y unchanged. With x right, y down and z toward the viewer the space is left-handed. **(verified by reading)**

**[F02] Who calls those functions.** — A count of calls to `rotx`, `roty`, `rotz` and `project` across the tree: `Tests/LivenKitTests/BingoDepthTests.swift` 14, `spikes/depth-mannequin/props/mannequin.toml` 7, `spikes/depth-mannequin/props/individual.toml` 7, `docs/liven.md` 7, `Tests/LivenAppTests/MannerInstructionsTests.swift` 4. No example, no member of Neomod's cast and no posted Short calls one. **(verified by a count)**

**[F03] The hand does not call them. It carries a space and a projection of its own.** — `spikes/hand-in-depth/props/hand.toml`, lines 9 to 14 and 48 to 55: "x across the palm (the thumb's side negative), y along the fingers from the wrist at 0, z out of the back of the hand"; its three axes are written as what the view makes of them in the picture, `EX = [cos(T), sin(T) * sin(P)] * 4`, `EY = [0, cos(P)] * 4`, `EZ = [sin(T), 0 - cos(T) * sin(P)] * 4`, with depths `DXY` and `DZ`, and `pv` and `pd` carry every joint through them. The hand's y is laid on the picture's y, which runs down. This corrects the direction brief's first writing, which said the hand works through `rotx` and `project`. **(verified by reading)**

**[F04] The hand is written twice.** — Once as `spikes/hand-in-depth/props/hand.toml`, 707 lines with 107 definitions and 71 `frame` formulas, and once inside `spikes/target-frames/props/individual.toml`, 5,295 lines, for each side (`EX_r`, `EX_l` and the rest, lines 510 to 579), carried there in round 10. **(verified by reading)**

**[F05] A light's direction has y down.** — `SceneLight.from` in `Sources/LivenKit/SceneLight.swift`: "in the frame's space: x right, y down, z toward the viewer", with the default `[-0.3, -0.15, 0.8]`, a light above and to the left. `light_from` and `facing` read it. Fifteen movie files write a `from` of three numbers, all under `spikes/`: fourteen in `hand-in-depth` and one in `target-frames`. The scene light landed on 2026-12-05 (`ac2c7ff7`), so no posted Short and no example states one. **(verified by reading and a count)**

**[F06] The hand reads the light in its own space.** — `hand.toml` line 85 turns `light_from`'s x and y by the hand's `lean`, and line 86 takes its z, to tone each bone. **(verified by reading)**

**[F07] Three spikes are open.** — `hand-in-depth`, `depth-mannequin` and `target-frames`; the user approved closing `hand-in-depth` on 2026-12-06. Nothing in the tree reads a spike. **(verified from each `spike.toml` and the other session's record)**

---

## Decisions {#decisions}

**[B01] Whatever is stated in depth is right-handed with y up.** x to the right, y up, z toward the viewer, and a positive turn about an axis is counter-clockwise seen from that axis's tip. This holds for the world, for Bingo's points in depth and for a member's own space in depth. Flat art keeps y down in its own plane, as every file is written, and `tilt` keeps turning clockwise there.

**[B02] Bingo's depth functions turn over.** `rotx`, `roty`, `rotz` and `z` follow [B01], and `project` lays a point on the frame with its y turned over, so a point above the origin in depth is drawn above it. Their descriptions, `docs/liven.md` and the assistant's instructions say the new sense. There is no old spelling kept and no switch: [F02] shows nothing outside tests, the reference and one open spike calls them.

**[B03] A light's direction turns over.** `[light]`'s `from` and a lamp's place, `light_from` and `facing` are read with y up; the default becomes `[-0.3, 0.15, 0.8]`, the same light. The fifteen files of [F05] are rewritten with their y turned over. Nothing is upgraded on load: no file outside `spikes/` writes one. *Settled in the work:* a lamp's `at` is a place in the frame and stays as written. A plane's `faces` is a direction in depth, so `up` is `[0, 1, 0]` and a written `[x, y, z]` has y up. `facing(n)` given a point of two numbers reads it as a point of the frame, y down, as `[x, −y, 0]`, by [B01]'s rule that flat art keeps its y; given three it is in depth. The spike members that read `light_from` across the picture turn its y over where they read it.

**[B04] The hand is rewritten in the new sense, in the individual.** The user's decision. The hand inside `spikes/target-frames/props/individual.toml` is the one that is carried on, and it is rewritten so that its own space is right-handed with y up: its joints, the sense of its turn, its tip and each word's angles, its basis, its normals and what it reads of the light. Its words, params, slots, shapes and the look of every pose are unchanged.

**[B05] The hand keeps its own projection until the skeleton lands.** The rewrite changes the sense of the hand's space and not the means it is drawn by. Its hand-written basis is taken out when `briefs/liven-skeleton-and-forms-brief.md` puts the hand on the engine's joints and camera, which is where that work belongs.

**[B06] The spikes' other copies.** `spikes/hand-in-depth/props/hand.toml` is rewritten the same way and that spike then closes, so the record matches what was carried on. The depth mannequin's two members have their fourteen calls turned over so they still draw; that spike closes as the method's item 6 has it. *Settled in the work:* only `rotx` changes what a y-down caller gets (`roty` and `z` give the same numbers, and the mannequin calls neither `rotz` nor `project`), so the mannequin's two members keep their own y-down space and hand `rotx` the pitch negated, with a comment saying so; their pictures compare equal. Rewriting a closing spike's whole space was not what "still draw" asked.

**[B07] No picture changes.** The individual's twelve stills, the four hand movies of round 10 and `hand-in-depth`'s sheets are drawn before and after and compare equal by `liven looks`; `./check-looks` ends with 0 differing; `BingoDepthTests` is rewritten to the new sense and says in its commit that the sense is reversed, with each case asserting the same geometry.

**[B08] The hand's views past the edge and `point`'s cleanups wait.** The user asked for "a round of their own", then for the work before the engine to be kept to a minimum, and on 2026-12-06 confirmed that the round waits until the hand rides the engine's skeleton.

---

## Open Questions {#open-questions}

- **Whether the hand's rest stance changes.** With y up and y still "along the fingers from the wrist", a hand at rest by a figure's side has its fingers along its own negative y, or its space is turned so they are not. A bone's own axis running along the bone is the usual course and keeps the numbers closest to what is approved. The rewrite's first reading of one finger settles it. *Settled in the work:* the hand's y stays along the fingers, a bone's own axis along the bone, and a hand at rest is its space hung, a half turn about z, so no word's number changes. Read as a turn of the frame's y-up space, the hand on our left, the figure's right, was right-handed already: its view is a positive turn T about its own y, a positive tip P about x and the half turn that hangs it. The hand on our right was that hand's picture mirrored by the view, which is what made its space left-handed. It is now a left hand in its joints: the measures are a right hand's, a joint's x is its measure's times −SG, and the view turns a left hand the mirrored way. The first finger of our right hand was read through the new basis alone and compared equal before the rest followed.

---

## Non-goals {#non-goals}

- **Any new drawing of the hand.** [B07].
- **Taking out the hand's own projection.** [B05].
- **The individual's flat body.** It is flat art, drawn with y down, and is put in depth by the spike that follows the skeleton.
- **The light's read coming back.** `briefs/liven-resting-sprite-load-brief.md` [B06] leaves that to the spike, afterward.

---

## Exit {#exit}

**An arc.** Its first steps, in order: draw the stills and sheets of [B07] as the references; turn over Bingo's four functions with their tests, the reference and the instructions; turn over the light and the fifteen files; rewrite the hand in the individual, one finger first, comparing as it goes; rewrite the spike's own copy and the mannequin's calls; draw everything again and compare.

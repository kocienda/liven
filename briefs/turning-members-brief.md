# Turning flat members: the direction

**Purpose:** The spike `spikes/turning-views/` showed that a flat cast member can be seen from any vantage point with no 3D model, and all of it is written by hand in one member's `bingo` block. The engine should do that work, so a member only says what it is, and the faults the pictures show should be fixed.

---

## Purpose {#purpose}

The spike's laptop, `spikes/turning-views/props/laptop-turning.toml`, spins, tumbles end over end and rolls. Every point is written with three numbers, the turn carries them, and each outline is built again in each frame. The user has seen the reels: "they are what I want. The job now is to move that work into the engine so a member only says what it is, and to fix the faults below. Keep the scheme. Do not move to meshes, lofted surfaces or 3D models, and do not reinvent anything."

This brief holds what the two briefs written from it share: the scheme as found, the rule the engine embodies, and the limits on the work. It has no arc of its own.

---

## Evidence {#evidence}

**[F01] The scheme works for a hard thing from every vantage.** Each point is written once with three numbers; spin, tumble and roll carry it; each outline is rebuilt through its turned points by `frame.through`. Tumbling asked nothing new of the scheme beyond one more angle. Established by the spike's two rounds (`spikes/turning-views/notes.md`, "Round 1" and "Round 2") and accepted by the user from the reels. **(verified, by the user's eye)**

**[F02] Tweening between keyed views is wrong, and more keys do not fix it.** A point that should travel an arc travels its chord: halfway between two keys 45° apart the laptop is about 8% narrower and speeds up and slows at each key. Weights of cosine and sine remove it with two views (`notes.md`, round 1, "The starting idea, tested"). **(verified in the spike's `compare.liven` of round 1)**

**[F03] A slab reads as a solid by three things.** Its far face in the shade tone, an edge strip on each side of its outline in the shade tone, and its near face over them in the lit tone. Hiding back faces and drawing each edge as its own toned face read as a low-poly render (`notes.md`, round 1). **(verified in the spike)**

**[F04] The near face and the order of parts need no depth comparison.** A face whose corners are given clockwise seen from outside is toward us while they are drawn clockwise (`seen` in the member's `bingo`). The lid stands wholly on the top side of the base's top plane at every `open`, so the base's facing orders the two; it holds shut and upside down (`notes.md`, round 2, step 1). **(verified in the spike)**

**[F05] The hand-written cost is about 95 lines of `bingo` and 24 shape entries in the full form, 9 in the small.** 52 items and 2.6 ms a warm frame at 1080p. The file is 383 lines; the functions `turnAt`, `flat`, `lay`, `seen`, `res`, `bil`, `baseLay`, `lidLay`, `lidP`, the `z` lets `zb` and `zl`, the shade and the shine are each one of the "Faked" entries. **(verified, read from the file and `notes.md`)**

**[F06] The rounds are polylines, and they show.** A slab's corner round is five points of the outline joined by straight lines (`basePt`, `lidPt`); the glass's is three (`glassPt`). The user sees stair-steps on the lid and chamfers on the glass. They were written so because a `joins` round is cut in the picture's plane and stays a circle while the plate narrows (`notes.md`, round 1). **(verified, the code read; the fault as the user reports it from the pictures)**

**[F07] A `joins` round on a four-point closed path moved by `frame.through` drew a hook at the first corner at 1400 px, and nobody looked into why.** (`notes.md`, round 2, "What did not work".) Reading `PathShape.Through.data` (`Sources/LivenKit/Shapes/PathThrough.swift`, lines 77 to 118) shows the first point handled as every other: the subpath starts at the first round's `out` and the last edge ends at its `into` before the round's cubic. The cause is not visible there. **(the hook verified in the spike; its cause not reproduced and not known)**

**[F08] Slot content on the turned glass breaks edge-on.** The `pane` group takes the glass's affine apart into `at`, `tilt`, `scale` and `skew`; the skew is an arctangent of a quotient whose divisor goes to 0 as the glass turns edge-on, and the face's opacity hides the break. It also carries the affine at the glass's middle only, so content takes neither the growth of nearer points nor the front-view key's bend (`notes.md`, "Faked"; `[group.pane]` in the member). **(verified, read from the file)**

**[F09] The engine already hands the painter a whole transform for a thing with a standing.** `Scene.standing(of:at:camera:)` gives a `Transform3` laid over a thing's flat place, and a `FramePlan` item carries its place as a `Transform3` (`Sources/LivenKit/World.swift`, `Sources/LivenEngine/FramePlan.swift`). A card, a billboard and a held thing are placed this way today. **(verified, read from the code)**

**[F10] A `turn` exists today only for a member in depth.** A part's and a use's `turn` is degrees about x, then y, then z, read by `Scene.readTurn`, carried by moves, poses and gos and eased by slerp (`docs/liven.md`, "A member in depth"). The spike's turn is spin about the vertical, then the view's pitch plus tumble about the side-to-side axis, then roll in the frame: `rotz(rotx(roty(p, spin), 22 + tumble), roll)`. A flat sprite takes neither today. **(verified, read from the reference and the member)**

**[F11] The light on the turned laptop is partly right and partly not.** The shine holds the upper left of the glass however it is turned, and does not dim as the glass turns from the light. The lid's shade on the base lies under the keyboard and trackpad and does not tone them, and at steep tumbles reads as a second tone of steel. The panel's shadow is cast once by four hidden faces while every drawn shape says `shadow = false` (`notes.md`, round 2). **(verified in the spike)**

**[F12] The front view as a key works.** Each plate's four corners are carried from where the turn puts them to where the built-in `laptop` draws them, weighed by cos² of the spin times cos² of the tumble; at rest the base is the built-in's trapezoid, by 45° the key is a quarter in and by 90° gone (`res`, `bil`, `W` in the member). What still differs at rest and is meant: the slab's thickness shows. What differs and is not meant: the lid's lower corners are square and the base's front corners a little tight. **(verified in the spike)**

**[F13] Not seen in the spike.** The videos were rendered and not watched. `roll` was seen on one row and one part of the reel. That the keys move into the base when turned was not seen. A go's `settle` and `order = "rig"` were not tried on the turn. No test or look was run. **(stated by the spike's notes)**

---

## Decisions {#decisions}

**[B01] Keep the scheme; move it into the engine.** A flat member turned by its points, each outline built again in each frame. No meshes, no lofted surfaces, no 3D models, and nothing reinvented. The user's instruction, resting on [F01]; Liven's direction is flat things in a world that knows depth.

**[B02] The turn is the baseline, and a drawn view is offsets laid over it.** The turn gives every vantage for free. A drawn view is never a thing to tween between: it is a set of offsets from where the turn puts the points, weighted by how near the current view is to it. Rests on [F02] and [F12].

**[B03] Curves turn as curves.** A round is a radius in the plate's own plane, drawn as a true curve whose control points turn with the plate, so it narrows as the plate does. Never a polyline, and never a round cut in the picture's plane. Rests on [F06].

**[B04] Order comes from the planes between parts, never from comparing depths.** The same reading tells which face of a slab is toward us. Where two parts cross, no plane orders them, and `liven check` says so. Rests on [F04].

**[B05] A member says what it is.** The rules of `notes.md`, "Authoring a member so the turn is easy", are the authoring model: a part is a rigid thing with its own space; a plate is an outline in a named plane of its part (`top`, `front`, `side`) and how far along the normal it stands; a slab is a plate and a thickness; a detail or a slot names the slab and the face it rides; a hinge is a part's joint with an axis and a param; the author still decides the view's pitch, how much nearer points grow, the tones and what a shine is.

**[B06] Art on a face is placed by the face's whole transform.** Handed to the painter whole, never taken apart into tilt, scale and skew. Rests on [F08] and [F09].

**[B07] Light on a turned member is in Neomod's hard-edged terms.** No gradient and no soft falloff: a veil, a shine in three hard steps, one panel shadow. The numbers are in the second brief.

**[B08] The spike's laptop is the proof, and nothing in the tree reads the spike.** Each step is proved on the laptop. What a test needs is copied into a fixture under `Tests/LivenKitTests/Fixtures/`; nothing in `Sources/` or `Tests/` reads `spikes/`. The built-in `laptop` and the spike's `laptop-turning.toml` stay as they are.

**[B09] The work is two arcs, divided by one gate the user holds.** The user stops the work after the fifth step to look at the laptop on the new keys, and the rest carries on only on their word. Everything else is steps: each step lands with its tests and its section in `docs/liven.md`.

**[B10] The repo's rules hold, and engine changes are wanted.** AppKit only, no Python, nothing fetched to build, no function in `Sources/` over 400 lines, American spelling. No existing look may change. `./check-tests` and `./check-looks` run once before each stop, iterating on `swift test --filter <Class>` meanwhile; `just bench-bingo` runs if any `Bingo*.swift` file changed. Scratch work goes in the ignored `scratch/`. Commits are the user's.

---

## Non-goals {#non-goals}

- **Meshes, lofted surfaces or 3D models for this.** Refused by the user; the flatness is the look.
- **Views keyed around the turn and tweened.** Tested and wrong ([F02]).
- **Back faces hidden and edges drawn as their own toned faces.** Read as a low-poly render ([F03]).
- **Ordering parts by comparing depths.** The plane between parts decides ([F04]).
- **Lincoln's head.** Part 2 of the spike still waits and is not started. Whether the scheme serves a round or soft thing is its question, not this work's.
- **Changing the built-in `laptop` or the spike's own member.**

---

## Exit {#exit}

The briefs written from it, in the order their arcs run:

1. `briefs/turning-slabs-brief.md`: plates, the turn on a flat sprite, slabs, facing and order, and art on a face; ends at the user's stop.
2. `briefs/turning-light-brief.md`: light on a turned member, drawn views as corrections, `liven sheet` at spins and tumbles, and the laptop written again on the new keys. It waits on the first having landed and on the user's word after the stop.

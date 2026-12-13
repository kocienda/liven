<!-- tug-brief: d3e818bc -->
# A mesh written as rings in space

**Purpose:** The eye's skin has failed four trials the same way, and the engine cannot draw the surface that would mend it: one that starts on the eyeball at the lid's edge, folds under itself, and ends on the bone. This brief adds that surface to the engine.

---

## Purpose {#purpose}

The user, after the hood trial's fourth round failed on 2026-12-12: "We're going round and around and around, and we're basically winding up with the same class of failure. Again and again. So we need some kind of more powerful idea." And: "this has to work generally across all the people's faces. Never mind all of the creatures whose skulls we can model."

Every round built the eye as a sheet of skin stood off the skull with a hole cut in it, and the eyeball and lid plates behind the hole. Any view from the side sees past the hole's edge. The idea settled in conversation is to build the eye's skin outward from the lid's edge on the ball to a border on the orbital rim, as one surface. That surface is not flat round an axis, and it doubles back at a fold. The engine has no mesh that can do either.

The user's word on scope: "It doesn't need to be the smallest addition, we can go and make complete and comprehensive changes to the engine if needed."

---

## Evidence {#evidence}

**[F01] A loft's ring is flat and measured from its axis.** `LoftSpec.Ring` in `Sources/LivenEngine/Loft.swift` has two cases, `.ellipse(w:d:)` and `.radii([Double])`, distances from the axis at even angles. `Loft.offset` turns either into a place across and forward of the axis, in the plane square to it, and `LoftSpec.stations` must increase from 0 to 1 along the axis (`Loft.init`'s guards). A movie writes a ring as `{ at, size }` or `{ at, radii }` (`Sources/LivenKit/Meshes.swift`). **(verified, read)**

**[F02] A wrap gives the same kind of ring.** `Wrap.rings` in `Sources/LivenEngine/Wrap.swift` casts each ring's rays square to the axis in `Loft.ringFrame(along:)` and keeps one distance a ray, so a wrapped mesh is a loft of `.radii` rings. One distance an angle cannot fold under itself. **(verified, read)**

**[F03] A loft's open end is closed by a cap.** In `Loft.mesh()`, each end whose ring is not a point gets its ring again and a fan to a middle vertex (`for (end, closed) in [(0, closedStart), (rows - 1, closedEnd)] where !closed`). Only a `cut` leaves an end open, and it takes the cap with whatever stands past its plane. **(verified, read)**

**[F04] Everything else of a loft reads one function of an address.** `Loft.ringedPosition(at:)` turns an address, a share along and degrees around, into the point the rings give. `ringedNormal` and `ringedWays` are differences of it; `position(at:)` adds the reliefs along that normal; holes, `rim` walls, `hollow`, carried shares, lifted art and locks all read addresses and those functions. Outside `ringedPosition`, `axisFrame` is read for: the normal at a closed end, the end caps, `joined`'s frames, `tangents(at:)`, `share(atAxisPoint:)` for bones, and by `Wrap` and `Shell` for poles. **(verified, read; that reliefs, regions and art then work unchanged on a surface supplied another way is inference, not run)**

**[F05] Sizing a loft reads its stations.** `Loft.sampling(within:)` and `laid(within:)` work each stretch between two stations and keep every station's row. A surface with no stations of this kind needs its own measure of how close its grid must lie. **(verified, read)**

**[F06] Bingo cannot read where a mesh's surface is.** A formula reads joints, places and params. The bone's surface under the orbital rim is a loft's and has no formula a movie can call, so a point "on the bone, 7 mm out" cannot be written; the lid's edge can, since the skull's lid edges are formulas of points on the lid's ball (`lidU`, `lidL`, `luA`, `llA` in `reels/props/skull.toml`). **(verified for the skull's formulas; that no reader of a mesh's surface exists is from the function list in `CLAUDE.md` and was not searched for in code)**

**[F07] The caster that would land a point on a mesh exists.** `MeshRays` casts a ray over triangles grown by a depth and gives a point's nearest distance; `Wrap.smoothed` then moves a ray's place onto a lofted source's own smooth surface (`1c633283`). `Scene.wrapSources` and `Scene.wrapped` in `Sources/LivenKit/Wraps.swift` already resolve a mesh's `id` anywhere in its use and place it in another mesh's part space at rest. **(verified, read)**

**[F08] The fourth round's readings.** With the skin wrapped at 2.5 mm, bone shows through the opening from the outer three-quarter view (about 9,100 px at 17.6 px a mm) and from below (about 1,100 px). Bridge, sampling and wall depth did not move it. At the looked-up depths the skin reads right over the rims (6.7 to 7.2 mm above, 6.6 to 7.0 below) and stands 4 to 6 mm off the lids. The account is in `notes/skin/eye.md`, section 10. **(verified, measured by pixels in `/tmp/hood4`)**

---

## Decisions {#decisions}

**[B01] A mesh may be written as rings in space.** Each ring is a closed loop of points in its part's space: any shape, not flat, with no axis. The engine joins the rings smoothly round each loop and from each ring to the next, and that surface stands where `ringedPosition` stands today ([F04]). Rings in order may move back toward where an earlier one stood, so the surface can tuck in and come out again: this is the overhang a relief and a wrap cannot make ([F01], [F02]). It is a third way to make a lofted mesh, beside `rings` and `wrap`, and a mesh writes one of the three.

**[B02] It is written by a formula, not point by point.** The mesh names a Bingo function of two shares, round the loop and from the first ring to the last, that gives a point in depth. The engine works it out once on a grid, `around` by `stations`, when the movie is read, as a wrap's rings are worked once. One function carries a whole profile and its measures; a list of several hundred written points would not be kept true by hand.

**[B03] Both ends are left open, and `rim` is the edge's thickness.** No cap is laid at either end ([F03]). `rim` gives each open edge a wall turned in from it, as it gives a hole and a cut one, and `hollow` tones it. At the eye's first ring that wall is the lid's own edge.

**[B04] A ring may be landed on meshes at a depth.** A ring's points, as the formula gives them, are each moved onto the nearest place that stands a written depth off named meshes of the same use, by the caster the wrap uses ([F07]), read smooth where a source is a loft. This is how the last ring stands on the bone at the looked-up depth on any skull ([F06]), and how a first ring can be held on the ball. It is part of this arc, on the user's word.

**[B05] Everything a lofted mesh carries is kept where it has meaning.** Reliefs with `open`, `rim` and `frame.rise`, `hollow`, carried regions with their carriers, art, locks, shells, `into` and `meld`, the paint keys, `press`, and sizing for the picture all work on it, addressed by the same two numbers. Sizing gets its own measure ([F05]). What needs an axis is refused by name with the reason: an `axis`, a bend through joints, `cut`, `bridge`, and being a `wrap`'s source are the ones seen; the arc lists the rest as it meets them.

**[B06] No look changes.** A movie that writes no such mesh makes what it made, byte for byte where it did. `./check-looks` holds it.

**[B07] It is proven on a fixture of its own, by numbers.** A small member, no skull: a band from a loop on a ball out to a loop on a second mesh, with a fold that doubles back. Tests hold that its first ring stands on the ball within a tolerance, its landed ring the written depth off its mesh, the fold overhangs, nothing shows between the band and the ball from the side, and a relief, a hole, a carried region and a mark each work on it.

---

## Open Questions {#open-questions}

- **The keys' names.** What a movie writes for the function, the grid and a landed ring. The arc proposes them in `docs/liven.md`'s manner; the user reads them in the reference before the join.
- **How a landed point is moved.** To the nearest place on the grown surface, or along a written way. Nearest is the default; a way may be needed where two meshes meet in a crease. The fixture settles it.
- **Where the surface crosses itself.** A formula can give rings that pass through one another. Whether the engine refuses that, or leaves it to the author, is not settled; the fixture's fold should not cross.

---

## Non-goals {#non-goals}

- **The eye.** Nothing of the skull or the eye's skin is drawn here. That is `briefs/skin-eye-band-trial-brief.md`, which waits on this.
- **A surface that moves with its formula in time.** The rings are worked once when the movie is read. A blink moves the surface by carried regions, which exist. Working the surface again in each frame is not built unless the trial shows the fold cannot unfold without it.
- **A third ring case inside the old loft.** A free ring on an axis that it does not need would keep the axis's limits ([F01]). The surface is supplied whole.
- **More tuning of the mask and the hole.** Four rounds did that ([F08]).

---

## Exit {#exit}

**An arc**, `skin-rings-in-space`. Its raw shape: the engine's surface from a grid of points in space and its place under `Loft`'s readers; open ends with their walls; sizing; the movie's keys, the formula's sampling and the refusals; the landed ring through the wrap's caster and the load's two passes; the fixture and its tests; `docs/liven.md` and `CLAUDE.md`; `./check-looks`. The trial of the eye opens when it lands.

<!-- tug-brief: 918dab1b -->
# Liven in depth: what is worn on a head

**Purpose:** Round 2 of the head in depth faked a braid, a wave, set curls and a fall of hair with lumps placed by numbers, stopped hair at the nape and a collar at the neck's foot, and drew a veil whose order nothing proves. This arc gives hair a direction along the surface and proves the two things the round could only claim.

---

## Purpose {#purpose}

`notes/liven-method.md`, `#face-forms`, is the statement of the work, and its part "The sketch, as settled (2026-12-09)" governs. This brief is the second of its two arcs, `#face-worn`. The first, `briefs/liven-face-relief-brief.md`, goes before it: round 3 is blocked on the face's surface and not on this, and this arc reads the height type that one lands.

The user, on round 2 of `spikes/head-in-depth/` (`da4d5fca`): "Hair is still very weak." The round's own record, `spikes/head-in-depth/notes.md`, "Faked in round 2": the braid is "a banded loft on an axis of numbers"; curls, flowers and falls of hair are "lofted lumps placed by numbers, not grown from the hairline"; "each shell stops where its host ends, since a shell cannot cross from one loft to the next"; the veil's "order against the hair under a camera is not proven"; and of the neck's turn, "none. The bust turns as one piece."

This arc draws no likeness and changes no file under `spikes/`.

---

## Evidence {#evidence}

**[F01] A lock grows straight out of one address.** `LoftSpec.rooted(on:at:)` carries a lock's axis, written from `[0, 0, 0]` in the frame at its one address, into the host's space. Nothing writes an axis in the host's own addresses, so a form that runs along the surface is placed by numbers in the part's space, as the braid, the wave and the falls in `spikes/head-in-depth/props/head.toml` are, and does not follow the skull when a param moves it. **(verified in the code and the member)**

**[F02] Many locks from one entry is in the language today.** `each = "<name>"` makes one copy of a shape per item or row of a list, with `$field` filled into each copy before anything else reads it, and a cast member takes a list through a list param. So set curls are one lock copied over a list of addresses. **(read in `CLAUDE.md`'s account of `SceneData` and `BingoValues.repeats`; not tried on a lock)**

**[F03] A parting and strands are in the language today; waves are not.** A shell's `swell` may have a negative `rise` (`MeshShape.readShell`: "or lower where it is less than 0"), and toned, stroked art lies over a shell at its host's addresses. But a shell's height is its `rise` and at most eight round swells (`ShellKeys.mostSwells`), so a wave, a ridge along a line, has no form. A shell refuses a `pattern`. **(verified in the code)**

**[F04] A shell has one host, and is kept to it.** `Shell.init` intersects the region with what the host holds, half a turn either way and between its two ends, and sews only an end that closes at a point. So hair cannot run from the skull's loft onto the neck's, nor a collar from the neck's onto the yoke's. **(verified in the code)**

**[F05] One loft may run through joints, and a shell on it bends with it.** A mesh whose axis names parts is lofted once through their joints at rest and bent by their turns in each frame, up to 16 joints (`Scene.bentMeshes`, `SurfaceBones.most`); the named parts run down one chain from the mesh's own part. A shell is drawn with its host's bones (`shellDrawn`). So a yoke, a neck and a skull can be one loft through the joints `neck` and `head`, and F04 does not arise for a head. **(verified in the code; not drawn)**

**[F06] What F05 leaves unproven.** A joint's turn is spread over a share, `blend`, of the stretch to either side, one number a mesh, and the stretch above the head's joint is the whole skull, so a turn of the head may move the jaw. And rings that go from a yoke's width to a neck's are sampled at one `around`. **(inferred from the code; a fixture settles both)**

**[F07] A faded surface is right in a group of surfaces alone.** A faded surface is drawn into depth and then in color where it is nearest (`PaintPicture.surface`); a plane's items are one group (`FramePlan.keyedGroups`); and a group whose draws are all surfaces paints its solid ones first (`joinSurfaces`). So a veil over hair over a skull is right there. **(verified in the code)**

**[F08] The hazard to F07.** Where a flat mark is in the group, `joinSurfaces` leaves the listed order as it is. That order comes from each form's nearness, and a shell's is its host's less its greatest height (`shellDrawn`: `form.near - shell.highest * scale`), so a hair shell with a tall swell can be listed nearer than the veil over it. The veil's depth, written first, would then hide the hair. **(inferred from the code; not reproduced)**

**[F09] A lock rides a bending host whole.** `Scene.meshRide` gives a lock the one place its host's surface is carried to at its address. A lock that runs a long way along a host that bends does not bend with it. **(verified in the code)**

---

## Decisions {#decisions}

**[B01] A lock may write `run`, its axis in its host's addresses.** Each point is `[along, around, rise]`: the host's point at that address plus its normal there times the rise, and the ring's front the host's normal, so the lock lies on the surface and follows it, its relief included. Points of three numbers in the last address's frame may follow the last address and leave the surface, which is a fall. A braid, a wave over a brow and a side fall are each one entry. By F01 this is the engine's.

```toml
[[shape]]
id = "braid"
kind = "mesh"
over = "skull"
run = [[0.62, -95, 1.5], [0.9, -50, 2], [0.97, 0, 2.2], [0.9, 50, 2], [0.62, 95, 1.5]]
rings = [...]
pattern = { kind = "bands", count = 11, color = "#3a2c22" }
```

**[B02] "Many from one entry" is `each`, and nothing is built for it.** By F02. The arc's fixture uses it once, on a row of curls, which is where F02 is tried.

**[B03] A shell takes the relief's ridge.** A `swell` along a line `through` points with a `width`, from the height type `briefs/liven-face-relief-brief.md` lands, so a hairdo's mass has waves. A parting stays a negative swell and strands stay stroked art over the shell, by F03. A pattern on a shell is `#head-light`'s.

**[B04] A shell across two lofts is the member's for a head, proven by a fixture and not built.** By F05, the bust is one loft through its joints. The user: "ok". The fixture is a tube through two joints with a shell across a joint, at rest and turned, and it settles F06. If `blend` proves too blunt, the mend is a `blend` for each joint, and that comes into the arc; nothing else does.

**[B05] A faded shell's order is tested, and mended only if the test fails.** A fixture of a faded shell over a solid one whose swell stands higher, with a flat mark in the group, and a pixel test that the solid shell shows through the faded one. If it fails, a use's faded surfaces are listed after its solid ones. By F07 and F08.

**[B06] A `run` lock rides a bending host whole.** By F09, a braid down a neck that turns does not bend. This is named as a limit in the reference and not mended here.

**[B07] The arc is proven on parts of a head, never a person.** Fixtures under `Tests/LivenKitTests/Fixtures/worn/`, none reading the spike: the tube and its shell of B04; a braid and a wave as `run` locks, a row of curls by `each`, and a mass with a ridge, on the capped egg of `Fixtures/shell/` at eight headings (the look `worn-egg`); and the faded shell of B05. The reel is `reels/worn.liven`, Before beside After: lumps placed by numbers beside locks run along the surface, a shell stopped at a loft's end beside one across a joint, and a round mass beside one with waves. No likeness, photograph or reference picture enters the tree.

**[B08] Every look and posted Short draws as it did.** `run` and a ridge on a shell are new keys, and a lock or a shell that writes neither is made as it is today. `./check-looks` is the check. Costs are read with `liven timing`, cold and warm, on the fixtures and `reels/shape.liven`. `docs/liven.md` and `CLAUDE.md` are written with the code.

---

## Open Questions {#open-questions}

- **Whether `blend` at the head's joint moves the jaw** when the skull is the stretch above it, and how small it must be. Settled on B04's fixture; it decides whether a `blend` for each joint is built.
- **Whether a faded shell is ever listed before the solid one under it.** Settled by B05's test; it decides whether the painter's order changes.
- **How a `run` lock's rings are turned where the surface under it curves two ways,** as over a crown: by the host's normal at each point, or carried without twist from the first as a loft's are. Settled by eye on the braid, on the reel.

---

## Non-goals {#non-goals}

- **A shell across a branch,** torso to arm. `#body`'s, where a garment meets it; nothing in round 3 needs it.
- **A lock bent with its host** along its length. Named as a limit by B06.
- **A pattern or scattered strands on a shell,** and stubble. `#head-light`'s.
- **Hair that hangs and swings.** A fall is written, not simulated.
- **The face's surface:** relief, `meld`, the opening and a region `through` points are `briefs/liven-face-relief-brief.md`.
- **Any change under `spikes/`,** and any rule of how hair looks.

---

## Exit {#exit}

**An arc, `liven-face-worn`,** after `liven-face-relief` has landed. Its first steps, in the order they must land:

1. The two fixtures that only prove, since each may add work: the tube with a shell across a joint (B04) and the faded shell over a solid one (B05), each with its mend if it fails.
2. `run` on a lock, read with its refusals, and the braid and the wave (B01).
3. The ridge on a shell (B03), and the row of curls by `each` (B02).
4. The reel, the look, the timings and the reference (B07, B08).

When it lands, round 3 of `spikes/head-in-depth/` may take out of `props/head.toml`: the `puff` template and the twelve lumps under `extras`; the separate neck and yoke lofts with the two shells that stop at their ends; and "the neck's turn: none".

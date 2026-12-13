<!-- tug-brief: dd0c108f -->
# A relief's edges drawn clean

**Purpose:** The edge of a tone across a relief's fall is drawn in stair steps several px deep, and a hole cut by an open relief changes its outline where a second relief lies over its edge. Both show on the smallest member that has a relief, and both spoil an eyelid.

---

## Purpose {#purpose}

The eye's skin, step B1 of `notes/skin-run.md`, is blocked on a trial of the hooded lid (`notes/skin/eye.md`, sections 9 and 10). The trial's last round drew the fold as the skin's own edge with a raised crescent over it, and its edges were ragged. The user's words: "these are not good", and then "we need to fix up the ragged edges." The raggedness was first taken for the scratch skin's fault. Isolated on a plain egg with one relief, it is the engine's.

---

## Evidence {#evidence}

Every reading is from one scratch member in `/tmp`, drawn nowhere in the tree, and given whole at the end of this section: an egg lofted from eight rings in four tones, an eyeball behind it, an open relief for an eye's opening and a crescent of raised relief over the opening's upper edge. The movie is 1200 by 800, orthographic, the light from `[-0.3, 0.85, 0.55]`, the build `.build/incremental`. Sizes are the member's drawn height; no picture was magnified by `--scale` unless said.

**[F01] One raised relief with a `taper` edge, alone on the egg, has stair-stepped tone edges.** The crescent alone (`rise` 3, `lip` 4, the opening hidden), turned 40 degrees: the darker tone along its upper fall is bounded by steps, each several px deep and a dozen or so px long, where the edge should be one smooth curve. At 3,000 px the host is 370 by 211 at step 16 (78,281 vertices); at 900 px it is 184 by 106 at step 4 (19,610 vertices), and the steps are there at both, smaller in step with the picture. So the vertex cap is no part of it. **(verified by drawing)**

**[F02] The same is true of a sunk relief and of an opening's lip.** The opening alone with a `taper` lip (`rise` -3, `lip` 4) shows the same steps on the tone along its fall at three-quarters. From the front, where no tone edge crosses the fall, it is clean. **(verified by drawing)**

**[F03] A hole changes its outline where a second relief lies over its edge.** With the opening and the crescent both drawn (both `taper`, rises -3 and 3), the opening's upper edge from the front has a flat-topped bump about 110 px wide and 15 px high at 3,000 px, at the middle, where the crescent is thickest. With the crescent hidden the edge is the written curve. A hole is cut by address and never by rise (`Loft.opened`, cut along `SurfaceHeight.past` at 0), so a second relief should not move it. **(verified by drawing; the cause not read out)**

**[F04] A `round` edge takes its host to the vertex cap at every size, and its crease is ragged there.** The opening alone with `edge = "round"` (`rise` -2, `lip` 3) gives a host of 255,000 to 261,000 vertices against the cap of 262,144 at 600, 1,200 and 3,000 px, where the same opening with `taper` gives 19,332 at 600 px. The line where the round edge leaves the surface draws as a thin ragged line with spikes. `SurfaceHeight.flatStep(within:)` says why the cost: a round edge's fall leaves its free edge upright, a crease no even grid holds, so it asks the tolerance itself as a wall does (`Sources/LivenEngine/SurfaceHeight.swift:301`). **(verified; the cost is as the code documents it)**

**[F05] Why the steps of [F01] are there was not found.** They follow the grid's rows and columns on the surface, which is what a tone worked a grid cell at a time, or a normal worked across cells of two finenesses, would draw. The grid over a relief is laid close only in the coarse cells a relief touches, and every other cell is one fan (`Loft.fine`, `coarse` and `coarseRows`). **(inference; reading where the fragment's normal comes from across a close cell and its coarse neighbor settles it)**

The scratch member, `rag-egg.toml`:

```toml
about = "scratch: an egg with an opening and a raised crescent over its upper edge"
category = "things"
height = 240

[params]
srise = 2
slip = 3
sround = 1
roll = 1
slit = 1
roff = 0
rrise = 2
rlip = 4
rround = 1

[group.head]
joint = [0, 0, 0]

[[shape]]
in = "head"
id = "ball"
kind = "mesh"
axis = [[0, -13, 56], [0, 35, 56]]
rings = [
  { at = 0, size = [0, 0] },
  { at = 0.07, size = [24.5, 24.5] },
  { at = 0.25, size = [41.6, 41.6] },
  { at = 0.5, size = [48, 48] },
  { at = 0.75, size = [41.6, 41.6] },
  { at = 0.93, size = [24.5, 24.5] },
  { at = 1, size = [0, 0] },
]
color = "#fbfaf4"
lit = 0.55

[[shape]]
in = "head"
id = "egg"
kind = "mesh"
axis = [[0, -110, 0], [0, 110, 0]]
rings = [
  { at = 0, size = [0, 0] },
  { at = 0.04, size = [90, 86] },
  { at = 0.15, size = [150, 140] },
  { at = 0.45, size = [180, 170] },
  { at = 0.75, size = [150, 140] },
  { at = 0.92, size = [90, 86] },
  { at = 0.98, size = [40, 38] },
  { at = 1, size = [0, 0] },
]
color = "#d9a07e"
lit = 0.55
tones = 4
inside = "#7a3a30"

[[shape]]
in = "head"
id = "slit"
hide = "= if ($slit) > 0 then 0 else 1"
kind = "relief"
over = "egg"
address = [0.55, 0]
d = "M -22 1 C -12 -13 8 -14 22 -2 C 10 6 -10 7 -22 1 Z"
rise = "= 0 - ($srise)"
lip = "$slip"
edge = "= if ($sround) > 0 then 'round' else 'taper'"
open = true
rim = 1.5

[[shape]]
in = "head"
id = "roll"
kind = "relief"
hide = "= if ($roll) > 0 then 0 else 1"
over = "egg"
address = [0.55, 0]
d = "= join('M -26 ', 2 - ($roff), ' C -12 ', -13.5 - ($roff), ' 8 ', -14.5 - ($roff), ' 26 ', -1 - ($roff), ' C 10 ', -22 - ($roff), ' -12 ', -21 - ($roff), ' -26 ', 2 - ($roff), ' Z')"
rise = "$rrise"
edge = "= if ($rround) > 0 then 'round' else 'taper'"
lip = "$rlip"
```

The uses that show each finding, each one sprite of it at `size` 3,000 on the frame above:

- [F01]: `turn = [0, 40, 0]`, `with = { roll = 1, slit = 0, rround = 0, rrise = 3, rlip = 4 }`.
- [F02]: `turn = [0, 40, 0]`, `with = { roll = 0, sround = 0, srise = 3, slip = 4 }`.
- [F03]: no turn, `with = { roll = 1, sround = 0, rround = 0, srise = 3, slip = 4, rrise = 3, rlip = 4 }`.
- [F04]: no turn, `with = { roll = 0 }`.

---

## Decisions {#decisions}

**[B01] A tone's edge across a relief's fall is a smooth curve.** At any size and heading it strays from the curve the smooth surface would give by no more than the engine's own tolerance for a surface, a quarter px of the picture. The measure is the member above: the uses of [F01] and [F02] drawn with no step a person can see, and held by a test that reads the tone edge's pixels against a curve.

**[B02] A hole is the outline it was written with, whatever else lies over its edge.** A second relief over an open relief's edge raises or sinks the rim and moves no part of the cut. The use of [F03] draws the written curve.

**[B03] A `taper` edge is the one B1 writes; `round` is left as it is.** B1 needs a fall that draws clean at a cost a face can pay, and `taper` at 19,000 vertices is that once [B01] holds. A `round` edge's cost is documented and its crease is a wall's; mending its ragged line is not asked for here, and the rule sheet will say to keep `round` off the skin.

**[B04] Nothing else drawn changes.** `./check-looks` passes. A look that draws a relief's fall (`relief-egg`, `relief-face`, `relief-mouth`, `carried-egg`, `shell-egg`, the skull's reels) may be seen to change only where it had these steps, and is accepted again only on the user's word, look by look.

---

## Open Questions {#open-questions}

- The cause of [F01], per [F05]. It decides whether the mend is in the grid (`Loft.mesh()` and its close cells), in the normals a vertex is given across cells of two finenesses, or in the fragment's tone step.
- Whether [F03] is the same cause as [F01] or a second one in `Loft.opened`. Reading which triangles are left out with and without the crescent settles it.

---

## Non-goals {#non-goals}

- **A new edge kind that leaves level and arrives upright**, the profile of skin turning in to a lid's margin. It was thought of in the trial and not drawn; B1 tries the fold with `taper` first, and a kind is briefed only if that is seen to fail.
- **Raising the vertex cap.** [F01] is there at 19,610 vertices.
- **The trial's other two faults**, the lid cap showing as a strip that ends halfway across the iris and the view under the fold to bare bone. Both are the scratch skin's, and `notes/skin/eye.md` gives them to B1.

---

## Exit {#exit}

An arc. It starts by making the scratch member a fixture under `Tests/LivenKitTests/Fixtures/` with a movie of the four uses, and reading where the fragment's normal comes from across a relief's fall to answer the two open questions. Then it mends the tone edge per [B01] and the hole per [B02], adds the tests, and runs `./check-looks`, bringing any look that changed to the user.

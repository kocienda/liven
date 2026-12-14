<!-- tug-brief: 2f484103 -->
# `liven measure`: a member's surface faults as numbers, without drawing

**Purpose:** A quest finds each fault of a surface by drawing a sheet and reading its pixels, one guess a round. Most of those faults are plain geometry and can be printed as numbers from one load, over every setting at once, before any picture is drawn.

---

## Purpose {#purpose}

The user, on 2026-12-14, in the middle of the quest for step B2 of `notes/skin-run.md`:

> "Do we need some kind of *function solver* that we could run on the numbers we're generating here *without* have to draw them and then look at the resulting pixels? … I want to figure out a way that we might *substantially speed up* this process we're using for quests, like 10x or 100x the effciency of this work. … Obviously, the rendering in pixels is the ultimate judge of success and failure. I just want to experiment and hone far more quickly."

A round of a quest today is: change one number, load the member six times for six views, tile a sheet, read the sheet, crop it and read the crops. A fault a millimeter wide is missed at sheet size and found rounds later. A setting other than the one being worked on (the Neanderthal, the gaunt person) is drawn rarely, so a change that breaks it is found late. No number can be swept, because each value costs a picture and a reading.

---

## Evidence {#evidence}

**[F01] The faults the B2 quest's rounds failed on are of four kinds, and each is geometry.** Read from `notes/skin/brow-readings.md`, rounds q62 to q106: (a) bone or muscle standing through a skin, seen as cream lumps and red specks (q97, q100, q102, the Neanderthal sheet `scratch/brow/out/q104n/judge.png`, the specks on `scratch/brow/out/proof11.png`); (b) a skin folded over itself or showing its back face (q81, the flap at column 41, what `scratch/brow/fold.sh` counts by drawing the inside green); (c) loose shade: a streak, a blotch, a lit wedge or a lumpy tone edge (q97 to q106, nearly every round); (d) a seam between the brow's skin and the eye's skin that reads as a corner or lets what is behind show (q99, q102, q103). **(verified, by reading the readings)**

**[F02] What the eye alone judges is the smaller share.** "Reads as a forehead beside photographs" and whether a structural idea is right (the socket set back in q97, the tuck in q99) were judged by looking and cannot be otherwise. They were about one round in five. **(estimated from the readings, not counted)**

**[F03] The engine already measures distance to a mesh.** `MeshRays` (`Sources/LivenEngine/MeshRays.swift`) has `nearestDistance(to:within:)`, `nearest(to:)` giving the point, the triangle and the distance, and `farthestHit`, over triangles in a uniform grid; `Wrap`, `Landing` and `SheetCast` are built on it. **(verified, by reading the file)**

**[F04] The engine already lists a member's surfaces as made.** `Scene.surfaceListing(at:)` (`Sources/LivenKit/SurfaceListing.swift`) gives each surface's name, kind, step, vertices, triangles and grid, which `liven timing --surfaces` prints. It reaches the same meshes a measure needs: `Scene.sized(_:step:)` and the placed surfaces of a use. **(verified)**

**[F05] A mesh's tone is worked only on the GPU.** The step from a normal and the light to a tone is in the fragment shader (`Sources/LivenEngine/Shaders.swift`, about line 516, `dot(n, row.light.xyz)` stepped by the row's `tones` and `smooth`). No CPU function gives a mesh vertex's tone. `FormTones` does it for flat forms only. **(verified, by reading; no CPU twin was found by search, which is not proof there is none)**

**[F06] A tone edge sits on a knife's edge in places.** Under the B2 judge's light `[-0.3, 0.85, 0.55]`, skin leaning about 37 degrees lies on the boundary between the lit and the middle tone, so a slope change of a degree draws a streak; normal softening (`soften`) hides real lumps of the surface from the tones. Both were found by drawing with `bssoft = 0`. **(verified, in the quest)**

**[F07] The quest's own scratch tools already print some numbers, each by a load of its own.** `scratch/brow/probe.sh` (points in mm), `col.sh` (one column of the brow's grid), `vals.sh` (any formula's value), each by writing a small movie whose `text` shape `join`s the numbers and reading it with `liven trace --key text`. They prove the numbers are wanted and show the cost of having no command for them. `scratch/` is ignored by git; nothing there is part of this work. **(verified)**

**[F08] Rounds known good and known bad are on disk.** Each round's `skull.toml` is kept as `scratch/brow/out/<round>/skull.toml` beside its judge sheet, q62 through q106, with the verdict in the readings. They are a ready calibration set on the developer's Mac, and are in no checkout. **(verified)**

**[F09] How long one load of the skull takes was not measured for this brief.** `liven timing --load` prints it. It sets how many settings a sweep can afford and whether `LoadMemory` is needed between a sweep's values.

---

## Decisions {#decisions}

**[B01] It is a measuring command, not a solver.** The skin is formulas lofted, softened, cast onto other meshes and carried by parts; there is no closed form to solve, and a symbolic treatment would be harder than the quests it serves. The command loads a member as `liven check` does, makes its surfaces as they would be drawn, paints nothing and prints numbers.

**[B02] The picture stays the judge; the numbers are a gate before it.** A table that passes earns a drawing; it never stands in for one. `docs/quests.md` keeps its rule that a round is judged by looking. What changes is that a round whose table fails is not drawn at all, and a sweep narrows a number before anyone looks.

**[B03] Four measures, each named for the fault it finds [F01].**
- *Clearance*: for each vertex of a named surface, the signed distance to the nearest of the named surfaces under it, negative where the under-surface stands outside. Reported: the least value, how many vertices stand under a floor (a thickness in px or mm), and where the worst are, by the surface's own address and in the member's space.
- *Folds*: cells of a surface's grid whose normal turns against its neighbors' past an angle, and places where the surface crosses itself. Reported: the count and where.
- *Tones*: each vertex's tone under a stated light by the painter's own rule, then the islands of a tone smaller than an area, and for each tone edge how far it strays from a smooth curve. Reported: islands by size and place, and each edge's roughness.
- *Seams*: along the border two surfaces share, the gap between them and the angle between their normals. Reported: the largest of each and where.

**[B04] The tone rule gets a CPU form held equal to the shader's.** Since the tone is worked only in the fragment [F05], the measure needs the same step on the CPU, written once in `LivenEngine` beside the shader's and held equal to it by a test that paints a known surface and reads its pixels. A measure that tones by a rule of its own would drift from the picture.

**[B05] Every measure says where, in words a formula's author can act on.** A count alone sends the author back to drawing. Each fault is given by its surface's `id`, its address on that surface (and for a mesh of rings in space its ring and its place round, the `j` and `v` the member's own `fn` is written in), and its point in the member's space in px and, where the member states a unit, in mm.

**[B06] Several settings side by side, and one param swept.** `--with` may be given more than once, each a named setting, and the table has a row a setting: this is the range check every round (plain, heavy over gaunt, the Neanderthal, the gaunt person). `--sweep <param>=<from>..<to>/<n>` loads the member at each value and prints a row a value. A sweep prints the measures and leaves the choosing to the reader; no optimizer is built.

**[B07] What to measure is written down once, in a file beside the quest.** Which surface over which, the floor, the light, the settings and their names are the same every round, as the judge sheet is. A small TOML file (`<name>.measure.toml`) states them, and `liven measure <file>` runs it, so a round's gate is one command and the same every round. The command also takes the same things as flags for a one-off.

**[B08] Thresholds are calibrated on kept rounds before they are trusted.** Each measure is run over rounds the readings call good and bad [F08], and its floor, angle and area are set where the two part. Where a measure cannot tell a round the eye failed from one it passed, that is said in the command's reference, so nobody leans on it. The calibration is done by hand on the developer's Mac and its findings written in the reference; the kept rounds are not copied into the tree.

**[B09] It is tested by numbers on fixtures of its own.** Small members under `Tests/LivenKitTests/Fixtures/` with a known fault each: a ball under a skin that dips 2 px inside it, a sheet folded over itself, a tube with a ridge that draws a band of another tone, two sheets meeting at a known gap and angle. Each measure is held to the known number. No test reads `reels/props/skull.toml` or anything under `scratch/`.

**[B10] Order: clearance and folds first, then tones, then seams and the sweep.** Clearance and folds need only [F03] and [F04] and found the faults that cost the most rounds. Tones need [B04]. The command is useful, and the B2 quest can take it up, after the first two.

**[B11] The B2 quest waits for it.** It stands paused in the middle of diagnosing the Neanderthal setting (`brow = 0.1, fore_round = 2.2`), with nothing changed in the tree since q106. Its first act on resuming is to write its measure file and run it over its four settings.

---

## Open Questions {#open-questions}

- **How fast is one load of the skull, cold and after one param changes?** [F09]. If a warm load is a second or two, a ten-value sweep over four settings is a coffee's wait and nothing more is needed; if it is twenty, the sweep should hand each load the last one's `LoadMemory` and run its settings across the cores. Settled by `liven timing --load` on `reels/props/skull.toml` before the sweep is built.
- **What is "a smooth curve" for a tone edge's roughness?** `ReliefEdgeTests` and `WrapEdgeTests` already hold a tone edge within 1 px of a smooth curve read from a picture; the measure wants the same idea on the mesh. Whether their fit can be shared or the measure needs its own is settled by reading those tests.
- **Does a visible fault need the view?** A point of bone through the skin at the back of a fold nobody sees is still a fault of the member, so the measures are of the surface and not of a picture. If calibration [B08] shows that this floods the table with faults no view shows, a `--from` direction that keeps only what faces it is the answer. Left until calibration says.

---

## Non-goals {#non-goals}

- **A solver or an optimizer.** No fitting of params to a target and no search. A sweep prints; a person chooses [B06]. Revisit only if sweeps prove the scores are trusted enough to search on.
- **A replacement for the judge sheet.** Nothing in `docs/quests.md` about looking is loosened [B02].
- **A measure of likeness.** Whether a forehead reads as a forehead, or stands where a photograph's does, is not a number here. Landmarks in mm are already read by formula.
- **Anything in the app.** This is the command's alone; no pane, no tool of the assistant's.
- **Changing the skull.** No edit to `reels/props/skull.toml` and no round of the B2 quest belongs to this work.

---

## Exit {#exit}

**An arc**, `liven-measure`. In the order of [B10]:

1. The reading: from a loaded member, the named surfaces as placed and sized, with each vertex's address, as a value the measures share, built on what `Scene.surfaceListing(at:)` reaches.
2. Clearance and folds over that value, with their fixtures and tests, and `liven measure` printing them for one setting given by flags.
3. Several `--with` settings side by side, and the measure file [B07].
4. The tone rule's CPU form held equal to the shader's [B04], then the tones measure.
5. Seams, then the sweep, after the load is timed (the first open question).
6. Calibration on the kept B2 rounds [B08], and the reference: a section of `docs/liven.md`, a line of `CLAUDE.md`, and a paragraph of `docs/quests.md` and the `/quest` skill saying a round's table is run before its sheet is drawn.

`./check-tests` at the end; `./check-looks` should show no look moved, since nothing that paints is changed.

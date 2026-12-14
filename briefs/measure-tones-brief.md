<!-- tug-brief: 7de88eed -->
# `liven measure`: read a band of shade, and finish what its first use showed missing

**Purpose:** The first quest gated by `liven measure` went many times faster on geometry and no faster on its last fault, a ragged band of shade, because no number the command prints tells a better band from a worse one. This adds the reading of a band, and finishes five smaller things that first use showed were missing.

---

## Purpose {#purpose}

The B2 quest (the brow's skin, `notes/skin/brow-readings.md`, rounds q107 to q111, 2026-12-14) was the command's first real use. The user's ask after it:

> "Let's add the measure capability. Let's work the band and build a version (or a set of candidate versions) that I can review by eye."

What is wanted is the same speed on tones that the quest got on folds and on bone through skin: a band of shade read without a picture, well enough to sweep a number against it, so that only the candidates worth the user's eye are drawn.

---

## Evidence {#evidence}

**[F01] On geometry the gate worked.** About seventy settings were measured for q107 to q110 and four sheets drawn. Five settings measure in 16 s. The table found a fold in the temple's grid that had stood on every setting since the grid was made and that no picture had shown (`notes/skin/brow-readings.md`, "q108 to q110"). **(verified)**

**[F02] On tones it did not.** The plain person's band of shade under the brow is ragged close up: thin tongues at its upper edge, a flick at its outer end, streaks inside (`scratch/brow/out/q110-z.png`). Through every change the roughest edge's stray stayed near 3 px; islands and edge runs moved a little (7 and 14 at `bssoft = 22`, 5 and 9 at 30) and the picture was barely different (`scratch/brow/out/q111-z.png`). The measures name where the ragged edge is, rings 1 to 2 over the inner brows, and do not rank two bands. **(verified)**

**[F03] The tone measures print a worst place, not a whole edge.** `SurfaceMeasures.tones` reports the islands under an area and each edge's largest stray from a quadratic over a window. A band with ten tongues and a band with one read the same if their worst tongue is the same size. **(verified, by reading `Sources/LivenKit/SurfaceTones.swift`'s output)**

**[F04] The band lies on two surfaces.** A diagnosis in the quest (`scratch/brow/out/d104/zq.png`) found most of the shade over the near eye, from the three-quarter view, on the eye's own skin (`still-skin-r`), with the brow's skin (`brow-skin`) carrying its upper edge. The command measures one surface a run. **(verified)**

**[F05] Signed clearance misleads on a bone with open edges, and its replacement is untested.** The clearance read 17 mm "under" at the forehead's midline where the picture shows skin, since the sign is read off the normal of the nearest triangle and the bone's cut edges and the hole between its ridges turn it. A measure was added in the quest, *shows through* (`Sources/LivenKit/SurfaceShows.swift`, wired into `MeasureFile.swift`, landed in `b46a878363`): the vertices of the under-surfaces that a view sees with the measured surface behind them, within 30 member px. It tracked the picture on every round it was used. It has no test and no line in `docs/liven.md`. **(verified)**

**[F06] Five places hid the fault.** Each measure prints at most five places, and every setting of the skull has a baseline of places that are no fault (bone at the nose's root, outside the skin's border; an edge tucked into the bone). On the Neanderthal the five worst clearances were all one artifact at the midline and the real fault was not listed. The quest worked round it by measuring one under-surface a run. **(verified)**

**[F07] Settings load one after another.** Four settings in one run took 30 s; five settings as five processes took 16 s (`scratch/brow/m.sh`). The quest's wrappers write a measure file a setting and start a process each. **(verified)**

**[F08] A release build is no faster than the incremental one.** Both took 30 s for the same four settings; the time is the load. **(verified)**

**[F09] The quest needed the skin's grid as numbers.** `scratch/brow/cols.sh` dumps a block of a mesh of rings in space by appending a hidden `text` shape to a copy of the member and reading it with `liven trace`, a load a dump. It is what showed the temple's columns running backward. The command already holds every vertex with its ring and its place round. **(verified)**

**[F10] `liven measure --help` is refused** as an unknown option and prints every command's usage. **(verified)**

**[F11] No kept round has a band the eye passed.** Every B2 round's band was called ragged, so there is no good one to calibrate a new number against, only an order: q97's blotch was worse than q110's band.

---

## Decisions {#decisions}

**[B01] A picture of the tones as text, from a view.** `liven measure` gains a *tone map*: from one of the `from` ways, over a box given in the member's space, a grid of characters, each the tone of whatever named surface is seen there (a digit, the measured surface's and the `also` surfaces' alike), a mark for any other surface and a blank for none. It is the judge sheet's crop as text: read in a glance, diffed between two rounds, and it reads both skins at once [F04] because it is taken from the view and not from one mesh. It is made by rays through `SurfaceSight`'s caster and `SurfaceTone`, with no painting.

**[B02] Numbers of a band taken from that map.** From the same rays at a finer step: for each tone edge inside the box, its length, its mean and its largest stray from a smooth curve, and the count of tongues (places the edge turns back on itself past a size); and the islands inside the box. Mean stray and tongue count are the numbers [F03] lacked. They are printed in the table, so a sweep ranks bands.

**[B03] The tones measure on the mesh prints each edge's mean stray and length beside its worst.** A small change to what is already worked out, so a surface measured with no box still says more than its worst place.

**[B04] `also` names more surfaces read with the measured one.** For the tone map and its numbers, and for the tones measure, which then reports each. Folds, clearance and shows-through stay about the one `surface`.

**[B05] Shows-through is finished as a measure of the command.** Tests on a fixture with a known count (a ball standing a known cap through a skin, seen and unseen), its paragraph in `docs/liven.md` with what [F05] found of the signed clearance, and its depth as a key, `depth`, in place of the constant.

**[B06] Places can be asked for and left out.** `places` (how many, 5 by default) and `except`, a list of spheres in the member's space, a point and a radius, inside which no place is listed or counted. A quest writes its baseline places there once [F06], and the table's counts are then of faults alone.

**[B07] Settings load at once.** The settings of one run are loaded on threads of their own, as many at a time as the Mac's performance cores allow with each load's own splits held to a share of them (`Cores.splitting`), so a table of five costs about what the wrappers' five processes do [F07]. The measure file stays the one thing a quest writes.

**[B08] A grid dump.** `--grid <rings a..b> <round c..d>` prints the measured surface's vertices in that block of a mesh of rings in space, a row a ring place round, each its member point in px and, with `mm`, in mm [F09].

**[B09] `--help` prints the command's own usage** and exits 0 [F10].

**[B10] The new numbers are trusted only as far as they are calibrated, and the reference says how far.** With no passed band [F11], they are checked for order on the kept rounds (q97's blotch, q103, q110, q111 by their `scratch/brow/out/<round>/skull.toml`) and on a fixture band drawn clean and drawn ragged by a param. `docs/liven.md` says that they rank bands and do not pass one, until a quest's eye-passed band gives a threshold.

---

## Open Questions {#open-questions}

- **What step makes the map's numbers stable?** The mesh is cut for the drawn size; rays at a step finer than its triangles add nothing and coarser ones miss a tongue. Settled by running the fixture band at three steps and taking the coarsest that holds the tongue count.
- **Is a tongue well defined?** "Turns back on itself past a size" needs a size. Settled on the fixture, and on whether the count orders the kept rounds as the eye did.

**Settled (the tone map's arc, on the fixture band, `measure-tube.toml` with `rag = 8` seen from the front).** A tongue as "turns back on itself", a stretch of edge whose ends stand much nearer than its length, could not hold a count: the fixture's tongues are about as wide as they are long, so the count moved from 2 to 4 with the step. A tongue is instead a stretch of edge straying more than `tongue` from the smooth curve over the window, two stretches less than half a window apart counting as one; this revises [B02]'s wording to what it was for, counting how many places an edge is ragged. At a `tongue` of 1.5 px the ragged band's count held at 6 for steps of 0.5, 1 and 2 px and fell to 5 at 4, where 0.5 and 1 px moved with the step; the clean band read 0 tongues and 0.00 px of mean stray at every step. The defaults are `tongue` 1.5 px and `step` 1 px, one step finer than the coarsest that held, for margin. Islands in the map are not stable across steps (6, 2, 1, 3 from 0.5 to 4 px), so they are read beside the edges and not ranked by alone. Whether the count orders the kept rounds is the calibration's.

---

## Non-goals {#non-goals}

- **An optimizer.** A sweep prints and a person chooses, as before.
- **Fixing the signed clearance.** It stays as it is, documented as misleading over a bone with open edges; shows-through is the measure to read there [F05].
- **A release build for quests.** Measured, no faster [F08].
- **Any change to the skull or a round of the B2 quest.** That work is a quest's and waits for this.
- **A threshold that passes a band.** The picture stays the judge [B10].

---

## Exit {#exit}

**An arc**, `measure-tones`. Shows-through's tests and reference first [B05], since it is already in the tree untested; then `places`, `except`, `--help` and the grid dump [B06] [B08] [B09], which are small; then settings loaded at once [B07]; then `also` [B04], the tone map [B01], its numbers [B02] and the mesh edges' mean [B03], with the fixture band; then the calibration and the reference [B10]. `./check-tests` at the end, and `./check-looks`, which should move no look.

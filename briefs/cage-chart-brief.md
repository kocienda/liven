<!-- tug-brief: 4b444b74 -->
# A chart on a cage: surface coordinates for art and for patterns

**Purpose:** A cage's surface has no coordinates, so nothing can be laid on it: no art, no lock, and no pattern placed on the surface. A cage skin must be able to wear denim's weave and carry marks, and one coordinate should serve both.

---

## Purpose {#purpose}

`briefs/naturalistic-surfaces-brief.md` promised this work as [B10] there, "Art on a cage", and held it on one question: how a text file names a place on a mesh that has no `(along, around)`. The user took the entry up on 2026-12-17 with one addition: "Be sure that we can include surface coordinates on a cage, and give it the lay that patterns laid on the surface need also. This is so denim's weave can be worn by a cage skin. Settle this all at one time."

So this brief settles the cage's surface coordinates once, for both of their readers: art and locks placed on the cage, and the `lay` a lit pattern on the surface is drawn by.

---

## Evidence {#evidence}

**[F01] A cage's vertices carry no address and no lay.** — `Sources/LivenEngine/CageSurface.swift:5`: each vertex's address is zero, "since a cage has no `(along, around)`", and `CageSurface.mesh(for:shares:)` gives its `SurfaceMesh` no `lay`. **(verified, read)**

**[F02] Four things are refused on a cage for want of coordinates.** — Art over it (`Sources/LivenKit/Forms3.swift:460`, "a cage takes no art yet"); a shell, relief, region or lock over it (`Sources/LivenKit/Meshes.swift:879`); the toned `pattern` (`Sources/LivenKit/CageMeshes.swift:57`, "a pattern is laid by a loft's address, and a cage has none"); and a lit material pattern placed on the `surface` (`Sources/LivenKit/LitFinish.swift:451`, "a cage, which has no `lay`"). A lit pattern placed in `space` works on a cage today. **(verified, read)**

**[F03] A weave is laid on the surface and reads `lay`.** — `Sources/LivenKit/MaterialPatterns.swift:388`: the `weave` kind is `space: false`, laid on the surface unless a pattern says otherwise. The lit fragment reads `in.lay`, two lengths in px, and its screen derivatives for the threads' way and their fade (`Sources/LivenEngine/Shaders.swift:724–729`). So denim on a cage is refused today by [F02]. **(verified, read)**

**[F04] `lay` is a per-vertex field any mesh may fill.** — `SurfaceMesh.lay` is an optional `[SIMD2<Float>]` (`Sources/LivenEngine/SurfaceMesh.swift:46`). A loft fills it from `Loft.lays`, lengths measured round its rings and down its columns (`Sources/LivenEngine/SurfaceLay.swift`); a slab fills it in `Extrusion` (`Sources/LivenEngine/Extrusion.swift:92`). The shader does not know which made it. **(verified, read)**

**[F05] A lay fixed at rest already rides a moving cage.** — The carried and morph vertex functions pass `v.lay` through unchanged to `surface_raster` (`Sources/LivenEngine/Shaders.swift:571`, `614`). **(verified for those two functions by reading; that every cage path, blended and rebuilt, binds the base mesh's lay was not traced end to end)**

**[F06] A per-point value already rides from the control points to the limit.** — `CageSurface.carried(_:)` carries each control point's carrier shares to the limit's vertices through the `CageMap` rows, at any level (`Sources/LivenEngine/CageSurface.swift:110`). A two-number coordinate a point is the same kind of sum. **(verified, read: the signature and doc comment; the body was not read)**

**[F07] A crease already splits a point into a vertex a side.** — `CageSurface.sectors` cuts the faces round a point at each crease edge, and each sector has a vertex of its own, with indices that depend on the arrangement alone (`Sources/LivenEngine/CageSurface.swift:84`). A cut in a chart needs the same split. **(verified, read: the doc comment and signature)**

**[F08] The engine has no flattening and no sparse solver in use.** — A search of `Sources/` for `Sparse`, `LSCM` and `unfold` finds only `CageMap`'s own sparse rows and unrelated names. Accelerate, an Apple framework, carries sparse solvers, so a solve fetches nothing. **(verified by search; that Accelerate's sparse least-squares solver suits this system is a judgment, to be confirmed when it is written)**

**[F09] Art on a loft is flat px about an address, lifted by the loft's own surface.** — From `CLAUDE.md`'s account of `SurfaceArt.lift`: flat art, x px around and y px down, cut where the surface needs it and lifted along the loft's normal within a quarter px, painted with the host's painted normal. **(read from `CLAUDE.md`, not from the code this session)**

---

## Decisions {#decisions}

**[B01] A cage has one surface coordinate, a chart, and both readers use it.** The chart is a flat layout of the cage's surface in px of its own lengths, two numbers a vertex. The `lay` a pattern reads [F03] is the chart, and art and locks are placed by it. One coordinate means a mark and a thread laid at the same chart place stay together, and there is one thing to author, check and carry.

**[B02] The author marks `seams`, and the engine unfolds the chart.** A cage writes `seams`, edges named as its `creases` are, where the chart is cut. The engine flattens the control cage once at load into a chart that keeps the surface's lengths as nearly as it can: a least-squares conformal flattening, scaled to px, solved with Accelerate's sparse solver so nothing is fetched [F08]. A point may pin its own place with `chart = [x, y]`, a number or a formula of params as its `at` is; pins hold the unfolding where the author wants it. Writing every point by hand is possible through pins and is the fallback, never the method. This is the loft's rule in another shape: a loft's lay is measured on its surface [F04], not typed.

**[B03] The chart is made on the control cage and carried to the limit by the cage's own map.** The control points' chart places ride the `CageMap` rows to every level as shares do [F06], so a place on the chart is the same place on the surface at every drawn size, and a cage whose points move keeps its chart as worked at rest [F05]. The chart is worked from the cage at rest, its landed points as landed.

**[B04] A seam cuts the chart and splits its vertices; its sides are smoothed as borders.** A point on a seam has a chart place a side, drawn as a vertex a side by the split a crease already makes [F07], the surface's shape untouched: a seam is not a crease. A weave breaks at a seam, as cloth does. A cage whose chart cannot be made without a cut, a closed one with no seam among them, is refused when the movie is read, and the refusal says where a seam is needed. A chart with no reader is never demanded: a cage that hosts nothing and wears no pattern on its surface needs no seams.

**[B05] Art and locks name a place on a cage by its chart.** `over` names the cage and `address = [x, y]` is a place on its chart in px, or `address = "<point>"`, a cage point's name, its place on the chart. Art lies flat about the address in chart px, as it lies about a loft's address in px around and down [F09], and is lifted by finding the chart triangle under each corner and cutting to the drawn tolerance as `SurfaceArt` does. A lock's frame at its foot is read from the chart's two directions on the surface and the limit normal. An address that falls off the chart, or names a point on a seam, which has two places, is refused by name.
 *(Settled in implementing: the art's y runs down as written and the chart's y up, so art reads as written seen from the surface's outside. The chart triangle under a corner is found on the cage's surface as drawn at its step, so the art lies on the facets the picture draws, and on a cage whose points move it is lifted on the surface as it stands in the frame. Art that runs off its island's edge, past the chart or across a seam's gap, is cut close to the edge and the rest left out rather than refused, since only its address is checked. "Off the chart" is read against the control cage's faces on the chart. A lock is not cut: one whose address the control chart holds but the smoothed surface's lay does not, near a border or a seam where the smoothed surface stands inside its cage, is refused with its address rather than left out of the movie.)*

**[B06] In scope: art, locks, and lit patterns on the surface.** Art over a cage with its `clip`, `op` and `toned`; a lock grown from a cage; and a lit material pattern placed on the `surface`, the weave first, with the refusal of [F02] at `LitFinish.swift:451` removed for a cage that has a chart. A pattern in `space` is unchanged.
 *(Settled in implementing: a cage has a chart when its `cage` writes `seams`, even `seams = []` for a cage that lies flat uncut, or pins a point with `chart`. The chart is unfolded when the cage is made, and a chart that cannot be laid is refused there naming where a seam is needed. A lit pattern on the surface of a cage with no chart keeps its refusal, its words now saying to give the cage `seams` or to place the pattern in space.)*

**[B07] Shells, reliefs, regions and the toned `pattern` stay refused on a cage.** Each rebuilds or reads a loft's grid (a relief re-lays the host's rows and columns, a shell cuts a region on the host's grid, the toned pattern counts stripes along an axis a cage does not have). Each is a design of its own, and none is needed for a skin that wears cloth and carries marks. Their refusals change their words from "yet" only where the wording no longer says the true reason.

**[B08] The proof is a fixture: a cage skin wearing denim with a mark across it.** A cage with one seam, made of a material whose pattern is denim's weave on the surface, with a piece of art and a lock on it, drawn still and with its points moving. Held by numbers, not by eye alone: the chart's stretch against the surface's own lengths within a set share, the threads unbroken everywhere but the seam, the art standing on its host from every view, and a warm load equal to a cold one.

---

## Open Questions {#open-questions}

- **The stretch bound.** *(Settled in implementing: never a refusal; `liven check` prints a `chart:` note for a chart whose lengths stray more than 30% from its cage's (`CageChart.strayNoted`), set from the denim sleeve's first unfolding, which strays 21%.)*

---

## Non-goals {#non-goals}

- **Two coordinates, one for art and one for patterns.** Rejected by [B01]: they would drift apart and double the authoring.
- **Coordinates typed for every point as the method.** Rejected by [B02]: a hand-typed layout is tedious past a few dozen points and stretches where the author guessed wrong. Pins keep it available.
- **Per-face coordinates (`[face, s, t]`).** Rejected: they name a place for art well enough, but a weave laid by them breaks at every face's edge, so they could not be the lay.
- **Unfolding the limit surface at each drawn level.** Rejected by [B03]: the chart would shift between sizes and art would slide.
- **Shells, reliefs, regions and the toned `pattern` on a cage.** Out of scope by [B07].
- **Any change to the pattern shader or to a loft's or a slab's lay.** A cage fills the field they fill [F04]; what reads it stays as it is.

---

## Exit {#exit}

**An arc**, `cage-chart`. Its steps, in the order they lean on one another:

1. The engine's flattening: a control cage and its seams unfolded into a chart in px, with pins, by numbers in `Tests/LivenEngineTests/` (a flat sheet unfolds to itself, a cylinder cut once to a rectangle, an uncut closed cage refused).
2. The chart carried to the limit: seam splits in `CageSurface` beside the crease's, chart places through the map's rows, and `lay` filled on the cage's `SurfaceMesh`, on the blended and rebuilt paths alike [F05].
3. The keys: a cage's `seams` and a point's `chart`, read with their refusals; the lit pattern's surface placement allowed on a charted cage [B06].
4. Art over a cage: the address by px or by point name, the lift through the chart, `clip`, `op` and `toned` [B05].
5. Locks grown from a cage, their frame from the chart.
6. The fixture of [B08], its tests, the stretch bound settled from it, a look if it earns one, and `docs/liven.md`, `liven shapes` and `CLAUDE.md` brought up to date.

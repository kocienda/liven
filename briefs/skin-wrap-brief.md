<!-- tug-brief: 327013b6 -->
# A loft wrapped over real meshes

**Purpose:** A member's surface cannot follow its own other surfaces, so the skin of the new head was twice built over stand-ins and twice rejected as "a bag thrown over the head". A lofted mesh must be able to take its shape from the real meshes it lies over.

---

## Purpose {#purpose}

The stage in hand is `#skin` of `notes/liven-method.md`: "One surface over bone and muscle, with a fullness from lean to heavy." The bone and the muscle exist as real meshes in `reels/props/skull.toml`, measured against photographs of six people. Two rounds of skin were drawn on 2026-12-12 and the user rejected both: "this skin work is like we're throwing a bag over the top of these people's heads", then "We just threw a 2nd bag over the top of this person's head. … You have all this data and all of this research and you're throwing a single bag over the person's head."

The user's direction for what follows: "figure out how to lay skin on top in an accurate fashion", and, on the engine, "We absolutely can run arcs to improve the engine. … let's have the engine improvements first."

This brief is the engine change. It is step E2 of `notes/skin-run.md`; the model work that uses it is that file's step W1 and is not part of this arc.

---

## Evidence {#evidence}

**[F01] Nothing a member writes can read a mesh's surface.** Bingo's function table (`Bingo.functions` in `Sources/LivenKit/Bingo.swift`, and the readers of `Sources/LivenKit/FrameReads.swift`) has `joint`, `joint_frame`, `world`, `along`, `at`, `size` and the rest, and no function that returns a point on a mesh. `Loft.pointAndNormal(at:)` (`Sources/LivenEngine/Loft.swift`) is called only by shells (`SurfaceShell.swift`), lifted art (`SurfaceArt.swift`) and locks (`Meshes.swift`). **(verified, by reading the code)**

**[F02] The gap was named before either round was drawn.** `notes/liven-method.md`, under `#muscle-mouth`: three engine gaps "named and left for a `#skin` trial to decide: a loft's ring cannot change size in time, nothing reads another surface (a hold before the bone is written by hand), and lifted art is not ordered against a neighboring surface just under it." **(verified)**

**[F03] Both rejected rounds worked round [F01] in the model.** S1 built the skin over rounded stand-in solids in the skull's `bingo` block and marched to their union; the notes record that the stand-ins overstated the bone ("the jaw's bar is 14 mm in radius where the bone is 6 deep") and that it cost 1.6 s a load. A1 made each ring an oval through a few named bone points and left the muscles out. Both are recorded under `#skin` in `notes/liven-method.md` and both are backed out of the tree. **(verified)**

**[F04] What the skin lies over is 122 real meshes.** `reels/props/skull.toml` at `7b5e5c49` holds 122 `kind = "mesh"` shapes, 45 reliefs and 21 regions in 222 parts: the bone (`braincase`, `face`, `jaw-body`, `ramus`, `arch`, `malar`, the teeth), muscles (`masseter`, `temporalis`, `buccinator`, `zygomatic`, the `frontalis` strips and more), and the features on bare bone (`nose`, `nose-lobe`, `nostril`, the lips as two lofts each, the lids on the `eyeball`, `ear-plate`). The bone's shape includes reliefs (`orbit`, `brow`, `nasal-bones`, `masseter-belly`) and cuts, so a mesh's written rings are not its surface. Many stand in parts of their own (the jaw is a hinged part), and some are lofted through joints. **(verified)**

**[F05] The skin is already an ordinary loft with everything a loft takes.** The committed trial (`195e8033`) draws `skin` as one loft on an upright axis behind the skull's `skin` param, with an open relief for the mouth's slit, two eye openings and regions carried by the jaw and the muscles' soft points, at about 3 ms a frame; `7b5e5c49` raised the carriers to 64. Reliefs, carried regions, art, locks and shells are all written by a host address `(along, around)`. **(verified)**

**[F06] The engine lofts hosts before what depends on them, in one place.** `Scene.rootedMeshes` (`Sources/LivenKit/Meshes.swift`) lofts a host, relieves it, and then grows locks by root depth; a lock's spec is made from its host's loft at load (`Loft.rooted(on:at:)`), and lofts and shells are made once and shared through `SurfaceCache`. A wrapped loft is a second case of "made from other meshes at load". **(verified)**

**[F07] The engine has no ray against a triangle mesh.** `Ray` (`Sources/LivenEngine/Math/Solids.swift`) meets a `Plane` and a `Box3` only. `SurfaceMesh` holds indexed triangles with a normal a vertex. `SegmentGrid` is a uniform grid over 2D segments. **(verified)**

**[F08] The limits a wrapped loft must live inside.** `Loft.sampling(within:)` holds a loft to 256 round and 64 steps between two rings, and `Loft.reliefVertexCap` to 262,144 vertices. A head about 560 mm round at 256 columns is about 2.2 mm a column on a skull 180 mm long. Whether that is fine enough for a nose's wing was not measured. **(not verified)**

**[F09] Tissue depths are in hand.** Adult mean depths at about 20 landmarks are recorded in round mm under S1 in `notes/liven-method.md`, with their source and its CC BY 4.0 license. They are the numbers a wrap's depths are written from and checked against in W1. **(verified)**

---

## Decisions {#decisions}

**[B01] A mesh lofted from rings may take its rings from a wrap of named meshes of its own member.** The mesh keeps its `axis` and writes, in place of `rings`, the meshes it lies over, each with a depth in px, and a bridging radius. The engine works the rings out once, at load, from those meshes as they stand at rest. This closes [F01] for the one case that has failed twice, in the engine, where the rule on engine gaps puts it. Key names are the plan's to choose; `wrap`, `depth` and `bridge` are proposals.

**[B02] The wrap reads the real surface.** What is read is each named mesh's `SurfaceMesh` as lofted at the wrap's own sampling floor, with its reliefs, cuts, shells' hosts and bends at rest, placed in the wrapped mesh's part space through the rest skeleton. Reading the written rings would repeat the stand-in fault of [F03], since reliefs and cuts are where a bone's landmarks are ([F04]).

**[B03] The cover is the outermost grown surface along each ring's rays.** Each named mesh is grown by its depth square to its surface, a ball of that depth rolled over it (a true offset), and at each station of the axis and each direction round it the engine casts out from the axis in the ring's plane and takes, over the grown meshes, the farthest hit. (Settled by the user on 2026-12-12, in the arc's devise stage, over adding the depth along the ray: along the ray a depth reads thin by the cosine of the slant, and a ring within one depth of an end of the axis meets nothing, which drew a cone at the crown and the chin.) A direction that meets nothing takes a value blended from its neighbors and is counted, and the count is refused above a stated share, so an axis that leaves its meshes is an error at load and never a silent hole.

**[B04] Hollows are bridged by a rolled ball, and landmarks are kept.** After the cover is found, the surface is closed by a ball of the bridging radius: the skin is where a ball of that radius, rolled over the outside of the cover, touches or spans. A hollow narrower than the ball (the temple, under the cheekbone, between jaw and neck) is spanned; every point of the cover that the ball can touch stays exactly where it was. At radius 0 the skin is the cover. This is what S1's soft union and evening passes could not do: they blurred the cheekbone and still hugged the hollow.

**[B05] The result is an ordinary loft.** The wrap ends as a `LoftSpec` with stations and rings, so reliefs, open reliefs, carried regions, art, locks with `meld`, shells, `hollow`, `cut` and bones lie on it and are painted as on any loft, with nothing new in the painter or the shaders. Addresses are stable because the axis is written and not derived.

**[B06] The wrap is worked once, at rest, and is not a function of time.** Skin moves by carried regions (decision (b) of `#skin`'s plan). A wrap whose sources move by formula, pose or go is still made from where they stand at rest; a source whose rings are a `frame` formula is refused. The wrap is kept by `SurfaceCache` under a key that holds every source's spec, depth and place, so two uses with the same measures share it and a changed measure makes it again.

**[B07] The wrap is made in `Scene.rootedMeshes`, after its sources.** It joins the ordering locks already have ([F06]): a wrapped mesh is lofted after every mesh it names, and before its own reliefs, regions and locks. A wrap that names itself, another wrap that names it, a lock grown from it, or a mesh of another member is refused when the movie is read, with the mesh and the name.

**[B08] A ray caster over triangles is added to the engine as its own piece.** `LivenEngine` gains a ray against a `SurfaceMesh`, behind a uniform grid or a box tree, tested by numbers like the rest of `Math/`. It is `package`, is called only by the wrap in this arc, and is the first step toward closing the "nothing reads another surface" gap for other uses later.

**[B09] The cost is bounded and read.** A load with a wrap is held to a budget stated in the plan against the skull's present 0.2 s load, across the cores as `Loft.across` is; `liven timing --load` shows it. A warm frame costs nothing new, since the wrap is a kept loft.

**[B10] Held by a fixture, by numbers and by a look.** A new fixture under `Tests/LivenKitTests/Fixtures/` with a small member: two or three lofts with a hollow between them, one with a relief, one in a hinged part. Tests hold: at depth 0 and radius 0 every ring vertex lies on a source surface within the sampling tolerance; at a depth every ring vertex stands that depth from the nearest source surface, measured square to it; the bridged surface never lies inside the cover, touches it at the convex landmarks, and spans the hollow by the amount geometry gives; a relief on a source shows in the wrap; a hinged part's mesh is read where it rests; each refusal names its mesh. One look is added to `Looks/looks.toml`. No look that exists changes: a mesh without the new keys is lofted byte for byte as before, as [F05]'s trial is.

---

## Open Questions {#open-questions}

- **Is 256 round enough for a face ([F08])?** It cannot be settled without a wrapped head. The plan should let a wrap ask for more columns where its sources bend most, inside the vertex cap, or say plainly that the cap on `around` is raised for a wrapped loft; the fixture measures which.
- **Does the bridging want one radius or a radius by place?** One number spans the temple and the hollow under the cheekbone alike. If W1's first sheet shows one wants more than the other, a radius by station is the smallest extension. Left at one radius until a sheet says otherwise.

---

## Non-goals {#non-goals}

- **Any change to `reels/props/skull.toml` or `reels/props/head.toml`.** The skin's own wrap, its depths, fat pads, features and sheets are step W1 of `notes/skin-run.md`, done as rounds after this lands.
- **A Bingo function that reads a mesh.** Considered: it would let a member march to its meshes in formulas, as S1 did to stand-ins. Rejected for this arc: formulas are worked out before meshes are lofted, so it needs an ordering the load does not have, and a march of forty thousand rays belongs in Swift across the cores, not in a `let`.
- **A wrap that follows its sources in time.** Motion is carried regions' ([B06]).
- **A general boolean or union of meshes, an implicit surface, or a marching-cubes mesh.** The skin must stay a loft, since everything laid on it is written by loft address ([B05]).
- **Stand-in solids, ovals through named points, or any other surface that does not read the real meshes.** Both were drawn and rejected ([F03]).
- **The old head's surface.** `reels/props/head.toml`'s flat-rig surface is what `#skin` replaces and retires; it is not a source and not the skin.

---

## Exit {#exit}

**An arc**, `skin-wrap`. First steps, in the order they depend on each other: the ray against a `SurfaceMesh` with its tests ([B08]); the cover and the bridging as engine functions over meshes and an axis, tested on plain solids by numbers ([B03], [B04]); the mesh keys, their refusals and the ordering in `Scene.rootedMeshes`, with sources placed through the rest skeleton ([B01], [B02], [B07]); the cache key and the cost reading ([B06], [B09]); the fixture, its tests and its look ([B10]); `docs/liven.md` and `CLAUDE.md`. It closes on `./check-tests` and `./check-looks` with no existing look changed.

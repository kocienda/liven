<!-- tug-brief: d1cd4d9a -->
# A mesh written as a cage

**Purpose:** A cast member can write a surface only as rings, a slab, or something worked from rings. With the engine able to smooth a control mesh of any shape, a cast member should be able to write one: points and faces, set down on the member's inner parts and moved by them.

---

## Purpose {#purpose}

The user wants the inside-out method kept and the pace raised: "applying these new methodologies to making a workable nose is the test bar that we need to clear." This brief is what lets a nose's skin be written as model text with no new engine feature. Shared findings and decisions are in `briefs/naturalistic-surfaces-brief.md` ([B02], [B04], [B07]). It waits on `briefs/cage-surface-brief.md`.

---

## Evidence {#evidence}

**[F01] The mesh kind already has more than one making, and the slab is the nearest template.** — `Sources/LivenKit/Meshes.swift` (1,397 lines): `MeshShape` is made from `rings` on an axis, from a path `d` extruded by `thick`, from a `wrap`, or from a `surface` function (`FreeMeshes.swift`). The slab is the one with no loft: it takes no pattern and hosts marks only on its two faces. **(verified: the file's size and its branches by grep; its bodies were not read)**

**[F02] A list of points may already be formulas of params.** — A path written `through` points is read so that "each point may be a formula of params", and a `frame.through` moves them in each frame. **(read from `CLAUDE.md`)**

**[F03] Points can be set down on other meshes of the member.** — `Landing.landed(_:on:)` takes plain points; a mesh of rings in space uses it for an end ring through `land`, with its sources named by a wrap's rules (`Scene.landSources`). **(the signature is verified; the rest is read from `CLAUDE.md`)**

**[F04] A part that moves can carry a share of a surface.** — `SurfaceBones.carriers`, at most 64, each a part's place from rest, worked in each frame by `Scene.surfaceBones`. **(verified: the type; the scene's side is read from `CLAUDE.md`)**

**[F05] Every reader of a surface goes through a few doors.** — The drawn size through `Scene.sized`; the shadow on a floor through `FormShadows`; `liven measure` through `Scene.surfaceReading`; a wrap's, a landing's and a cast's sources through `Scene.sourceMesh`. **(read from `CLAUDE.md`)**

**[F06] The parts chain describes the model in loft terms.** — `parts/tools.md` says what "a muscle pulls" means in the engine: "one param turning or sliding a part, the skin a region that part carries, a crease a relief rising by the same param". `parts/steps/design.md` is where a part's construction is chosen. **(read from `CLAUDE.md`; the two files were not read this session)**

---

## Decisions {#decisions}

**[B01] A mesh is a cage when it writes its points and faces.** In the place of `rings`, `wrap` and `surface`: a list of points in depth in its part's space, each a formula of the member's params if it likes [F02], and a list of faces, each a list of point numbers. Creased edges are written as pairs of point numbers. Named points are allowed, so a face and a share can name a point rather than count to it.

**[B02] A point may be set down on the member's inner parts.** Written as a land is today [F03]: the meshes it lands on and a depth each. This is the inside-out rule in the language: the skin's control points stand a skin's depth off the bone and cartilage, wherever those are for this setting.

**[B03] A point's shares are derived where they can be and written where they cannot.** A landed point is carried by the part of the mesh it landed on. Any point may write its own shares, parts and amounts, which win. A point with neither stays with the mesh's own part.

**[B04] A cage that moves is subdivided again in the frame, on the CPU.** A point whose formula reads a moving param is worked in each frame and the kept map applied (`briefs/cage-surface-brief.md` [B04]). A cage none of whose points moves is made once and kept as any resting surface. This is the proof's way; the GPU's is `briefs/gpu-morph-brief.md`.

**[B05] What a cage cannot take is refused by name.** `pattern`, art `over` it, a shell, a relief, a region, a lock, `hollow`, `soften`, `cut` and an axis each get a sentence saying a cage takes none. Art on a cage is promised work, and a quiet acceptance now would become a behavior to keep.

**[B06] It passes every door a surface goes through [F05].** Its level from the drawn size; its shadow on a floor; `liven measure`'s folds, crossings, clearance and sight; and it may be a source for a wrap, a landing or a cast. The lit finish, occlusion and cast shade take it as any mesh.

**[B07] The parts chain admits a cage.** `parts/tools.md` gains what the model's skin may now be and what "a muscle pulls" means for a cage (a param moves a part; the points landed on that part go with it; a bulge or a crease is points whose formulas read the same param). `parts/steps/design.md` names the cage as a construction a Design may choose. The user agreed this belongs in this arc.

---

## Open Questions {#open-questions}

- **A mirror.** A face is nearly symmetric and writing half a cage would halve the text. Whether a cage takes a `mirror` across a plane, with the points on the plane shared, was not discussed. The arc may add it if the fixture shows the text is unwieldy without it; it is not required.
- **How points and faces read best in TOML.** A long list of numbers is hard to review. Named points [B01] are the first answer; the fixture is where it is tried.

---

## Non-goals {#non-goals}

- **The nose.** It is made by `/part nose` after this lands.
- **Shading across a cage's border onto another surface.** `briefs/cage-join-brief.md`.
- **A measured correction layer.** Named in the direction brief [B05] and not built here.
- **Converting any existing loft to a cage.**

---

## Exit {#exit}

An arc, `cage-mesh`. Its shape: the keys read with their refusals [B01] [B05]; landing [B02]; shares [B03]; the load's place for it in `Scene.rootedMeshes`' second pass, after what it lands on; the frame's rebuild [B04]; the doors [B06]; a fixture under `Tests/LivenKitTests/Fixtures/cage/` (a small cage with a hole, landed on a ball and a bar in two parts, one of which turns) held by numbers: each landed point its depth off its source, the hole open from sixteen views, the turned part's points gone with it, a warm load equal to a cold one, the load's cost; a look; `docs/liven.md`, `CLAUDE.md` and the two parts files [B07].

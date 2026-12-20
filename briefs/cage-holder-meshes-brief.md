<!-- tug-brief: 8ca231ff -->
# A held member's cage on its holder's meshes

**Purpose:** A cage in a member that another member holds cannot set its points down on its holder's meshes or shade into them, so a nose held by a head has its border placed by guesswork inside the face and its tone steps at the border. A cage should be able to name a mesh of its holder in `land` and in `into`.

---

## Purpose {#purpose}

The spike `spikes/drawn-features/` draws a person's nose as a member of its own, one cage (`props/nose.toml`), which the head (`props/head.toml`) holds in its part `nose-part` by the `[[shape]]` with `id = "drawn-nose"`, as a hairpiece is held. The nose's border has to sit on the face's skin and its light has to run into the cheek.

A cage can already do both inside one member: `land` on a point sets it down on a named mesh, and `into` with `meld` blends its painted normals into a named mesh. A held member is a use of its own, so both refuse the holder's meshes. Without `land` the nose's skirt is written to stand "inside the face" by numbers, and on one head the face skin stands in front of the wings and hides them. Without `into` the tone steps where the nose meets the cheek.

Nothing under `spikes/` may be read by a test, so the change needs a fixture of its own.

---

## Evidence {#evidence}

**[F01] Both resolvers hold a name to the cage's own use.** `Scene.cageJoins` (`Sources/LivenKit/CagePoints.swift`) finds an `into` name among `places` whose `use` is the cage's and whose `id` is the name or ends in `/<name>`; a match in any other use throws "a mesh of another use: a cage is shaded only into the meshes of its own member". `Scene.sourceMesh` (`Sources/LivenKit/Wraps.swift`) does the same for a wrap, a landed ring, a cast sheet and a cage's point (`SourceUse`: `.wrapped`, `.landed`, `.cast`, `.point`), and a name in another use falls through to "which is no mesh's `id` in this member". **(verified)**

**[F02] `Scene.restPlaced` knows one use.** It places mesh `m` into mesh `n`'s part space as `rest[n.part].inverse * rest[m.part] * slab`, both parts indexed into the rest skeleton of `n`'s use alone (`useRigs[place.use]`), every turn none. Given a mesh of another use it would index that mesh's part into the wrong rig and give a wrong place without failing. It is called by `wrapPlaced` (wraps, landings, casts, a cage's points) and by `joinCages`. **(verified)**

**[F03] Every use's meshes are made by one call, in passes by kind and not by use.** `Scene.rootedMeshes` (`Sources/LivenKit/Meshes.swift`) is one static call over all the scene's `actors` and `places` (`Scene.init`, and again from `sweepLoad` when a shell's region is built by `op`). Its first `rootedPass` makes every mesh outside the wrap family, whatever its use; then `makeCages`; then wraps, landed and cast meshes; then the family's pass; then `joinCages`. A plain loft or slab is read from its shape with no entry in `out` at all. So a holder's loft, bent mesh, slab, lock and shell with a written region are always made before a held use's cage is, and every mesh of every use is made before any cage is joined. A holder's wrap, landed ring mesh and cast sheet are made after the cages, exactly as a member's own are, and a holder's shell built by `op` waits for the second call, where a cage whose point lands on it waits with it (`cagePoints` returns nil). **(verified)**

**[F04] A held use's skeleton stands at its holder's part.** `Scene.useRigs` (`Sources/LivenKit/SkeletonRig.swift`) sets `UseRig.holder = (use, part)` where a use's group's parent is a part of another use in depth. `workedSkeleton` roots such a use at `part * move(x, -y, 0) * scale(w, h, w) * turn(own.turn)`, where `x`, `y`, `w`, `h` and the turn are the held use's own group pose (`Actor`'s `w` and `h` are both a group's scale). `outermostUse` already walks `holder` up a chain. A use held by a flat member, or drawn alone, or used by a movie, has no `holder`. **(verified)**

**[F05] The join's reading handles a scaled place; the landing's smooth reading is not known to.** `PaintedNearness.init(_:place:)` (`Sources/LivenEngine/PaintedNearness.swift`) moves the points by the place and the normals by the inverse transpose of its linear part, and measures in the placed space, so a `meld` is px of the cage's space under any scale. `WrapSource` holds placed positions, so its triangles are right under any place; its `Smooth` reading carries a loft's normal through `place` itself (`Landing.swift`, `smooth.place * SIMD4(n, 0)`), which is right for a rigid place and for a uniform scale after normalizing, and not for a scale that differs by axis. Whether the result is normalized was not read. **(inference for the smooth path; the arc reads `Landing.swift` and `Wrap.smoothed` to confirm)**

**[F06] A landed point's carrier is a part of the cage's own rig.** `cagePoints` gives a landed point with no written `shares` the part of the mesh it landed on, `places[mesh].part`, as an index into `useRigs[place.use]`, the cage's use, and `Carried.parts` and `Scene.surfaceBones` carry by that one rig's pose. A part index of a holder's mesh means nothing there. **(verified)**

**[F07] The spike's nose is two levels down in most castings.** `head.toml` holds `$nosepiece` (for one, `nose-lincoln.toml`), which holds `nose` in its part `piece` and hands every param through. The skull, `id = "skull"`, is in the head's part `skin`, and `nose-part` is a part in `skin`, so the mesh the nose needs is in a part above the one that holds it, in the holder of its holder. **(verified)**

**[F08] The reference says a held member reads nothing of its holder's.** `docs/liven.md`, "A member that holds a member": what the holder hands down is worked out in the holder's scope and given by `with`; "a held member reads nothing of its holder's". A held use's `id` may hold no `/` and no `.` (`CastMemberFile.swift`, the held-use reader). Whether a plain shape's `id` in a member's file refuses `/` was not read. **(first part verified; the arc checks the second)**

**[F09] What a load keeps of a member is its expansion, and the landing is not in it.** `LoadMemory` keeps cast members' entry work by `MadeKey` (the entry, the beats and each param the entry names, `MadeKey.runs` walking every string of the entry's table, nested tables included). A cage's landing and join are worked later, in `Scene.rootedMeshes`, and kept by `SurfaceCache` under keys made of content: `LandingKey` holds the points and each source's placed triangles, and a join's `PaintedNearness.digest` its placed points and normals. A holder's mesh that changes, or a holder that places the held use elsewhere, changes those keys. **(verified by reading the keys; the arc's warm-against-cold test holds it)**

---

## Decisions {#decisions}

**[B01] A held member names a holder's mesh as `holder/<id>`.** In a cage point's `land[].mesh` and in a cage's `into`, a name written `holder/<id>` is the mesh whose `id` is `<id>` in a member that holds this use. A bare name keeps today's meaning, a mesh of the cage's own member, so no file drawn today changes. The word is needed because the held file must say that the name is not its own; a `with` alone cannot, since `skull` handed in as a param would still be looked for in the nose's own meshes. The two compose: the filler fills `$name` in these strings as in any other, so a held file may write `mesh = "holder/$face"` and its holder hand in `face = "skull"`, and the param is counted in the entry's `MadeKey` with no new work [F09]. If a shape's own `id` turns out to allow `/` [F08], a member's own mesh named `holder/<id>` is refused as an `id` from now on, with the reason.

**[B02] The nearest holder that has the mesh wins.** The name is looked for in the use's holder, then that use's holder, and so on up `UseRig.holder`, and the first use with a mesh of that `id` answers. This is what makes the spike's castings work with no change to the member in the middle [F07], and it is the rule a `material` and a loft's `into` host already follow, nearest first. A member in the middle that has a mesh of the same `id` shadows the outer one; that is said in the reference and is not refused.

**[B03] With no holder in depth, a `holder/` name does nothing and `liven check` says so.** A member whose cage names `holder/<id>` and which is drawn alone, used by a movie directly, or held by a flat member has no `UseRig.holder`. Its point then stands where `at` writes it and its `into` entry joins nothing, and `liven check` prints one note a cage: `note: <path>.cage names its holder's meshes (holder/skull), and this use is held by no member in depth; its points stand as written`. Refusing instead would make the member's own file fail in `liven check`, the Cast's thumbnails and the Audition, each of which draws it alone. A cage whose `into` names only `holder/` meshes still requires `meld`.

**[B04] A holder that exists and lacks the mesh is refused.** `<at> names \`holder/skull\`, which is no mesh's \`id\` in a member that holds this one (\`fig/drawn-nose\`, \`fig\`)`, the holders listed nearest first. A holder's mesh left out by `hide` is refused with today's left-out words.

**[B05] What a holder's mesh may be is what a member's own may be, by the same refusals.** For `land`: a loft, a mesh bent through joints, a lock, a shell and a slab; a wrap or what grows from one, a landed or cast mesh of rings in space, another cage, a relief and a region are refused with the words `sourceMesh` has today. For `into`: any mesh with triangles, a wrap, a landed or cast mesh and another cage among them; a relief and a region are refused naming the host. Nothing in the order of `rootedMeshes` changes, since it already makes every use's meshes together [F03].

**[B06] The place between two uses is the rest skeleton of each, joined by the held use's group as written.** A holder's mesh `m` is set down in the cage's part space by, from the cage outward: the inverse of the held rig's rest world of the cage's part; the inverse of the held use's root, `move(x, -y, 0) * scale(w, h, w) * turn`, from its group's written `at`, `scale` and `turn` [F04]; the inverse of the holder rig's rest world of the holding part; then the holder rig's rest world of `m`'s part, every part's turn none; and the same again for each further level [B02]. A `depth` and a `meld` are px of the cage's own member's space, so a held use drawn at twice its size lands a `depth = 1` point half a px of the holder's space off the skin. Where the place between the two is not rigid, a held use scaled other than 1, a lofted source is read by its triangles alone and not by its loft's smooth surface, unless the arc confirms the smooth reading right under that scale [F05].

**[B07] The landing and the join are worked at rest and ride the cage's own part.** A point landed on a holder's mesh goes with the cage's mesh's own part unless it writes `shares`, which still name parts of its own member; it gets no share of the holder's parts [F06]. So the border stays on the skin under any motion that moves the holder's mesh and the held use together, the holder turning whole or a part above both turning. It does not follow a holder's part that carries the mesh and not the held use, a held use moved from its written place by a pose, a go or a formula, or the held member's own parts turning the cage's part. None of these is refused, as a member's own `into` is not refused when its parts turn; the reference says it in one sentence. Carrying a cage's points by a holder's parts is a second rig in `Carried` and `surfaceBones` and is not this arc's.

**[B08] Only a cage's point and a cage's `into` take `holder/`.** Everything else that names a mesh refuses it, each in its own words:
- a wrap: `<at> names \`holder/ball\`, a mesh of the member that holds this one: a wrap wraps only the meshes of its own member`
- a landed ring: `… : a ring is landed only on the meshes of its own member`
- a cast sheet: `… : a mesh is cast only onto the meshes of its own member`
- a lofted mesh's own `into`: `… : a mesh is shaded only into a mesh of its own member; a cage is shaded into its holder's by its own \`into\``

A bare name that matches a mesh of a use that holds this one keeps today's refusal with a hint added, `… a mesh of another use: a cage is shaded only into the meshes of its own member; name its holder's as \`holder/ball\``, and `sourceMesh`'s `.point` case gains the same hint where today it says "no mesh's `id` in this member".

**[B09] One resolver, and `restPlaced` takes the place between uses.** A new `Scene.holderMesh` finds a `holder/<id>` name by [B02] and is called from `sourceMesh` (for `.point`) and `cageJoins`; a new `Scene.restBetween` gives the transform of [B06] from one mesh's part to another's across the chain, identity-equal to today's product when the two share a use, and `restPlaced` calls it in place of its own two lines. Both go in a new file, `Sources/LivenKit/HeldSources.swift`, so no function grows toward the 400-line rule and `rootedMeshes`, already long, is not touched. `CageSources` gains nothing: its `lands` and `joins` are shape indices and hold a holder's as they hold the member's own. `joinCages` and `cagePoints` change only where they read a part index of the source mesh ([B07], `landedOn`).

**[B10] A load's memory needs nothing new.** By [F09] the name is a string of the entry and the landing and join are keyed by placed content. The arc proves it with a test and adds nothing to `LoadContext` or `MadeKey` unless that test fails.

**[B11] The fixture is `Tests/LivenKitTests/Fixtures/cage-held/`.** `props/held-ball.toml`, the holder: a part `body` and a part `arm` in it, a lofted ball `id = "ball"` in `arm`, a param `swing` that turns `arm`, a param `size` for the held use's `scale`, and a held use of `props/held-patch.toml` in `arm` at an `at` off the joint. `held-patch.toml`: one cage, a raised patch whose border points write `land = [{ mesh = "holder/ball", depth = 1 }]`, shaded by `into = "holder/ball"` with a `meld`, joined or plain as `cage-join`'s `cage-patch.toml` chooses. `props/held-casting.toml` holds `held-patch` and hands its params through, for the two-level case. Movies: `held.liven`, joined above plain; `swung.liven`, the same with `swing` at 40°; `scaled.liven`, the held use at `size` 1.5; `deep.liven`, the ball holding `held-casting`. It is no look, as `cage-join` is none.

**[B12] The tests hold it by numbers.** `HeldCageKeysTests`: each refusal of [B04], [B05] and [B08] by its words, and the note of [B03] for `held-patch.toml` loaded alone, its points standing as written. `HeldCageFixtureTests`, in the manner of `CageJoinFixtureTests` and `CageLandingTests`: each landed border point its depth off the ball within a twentieth of a px, measured in the cage's space, at rest, swung, scaled and two levels down; the two-level patch's points equal to the one-level patch's; across the lit border the light stepping little joined and plainly plain, at rest and swung; no point of the joined patch standing where the plain one's does not; and a warm load after the holder's ball's radius is edited equal to a cold one [B10]. Costs are bounded by `cpuSeconds`, never the wall clock.

**[B13] The reference and the layout change with it.** In `docs/liven.md`: under "A mesh written as a cage", the paragraph on a point's `land` and the paragraph on `into` ("A named mesh is any mesh of the cage's own member…", "a mesh of another use") gain `holder/<id>`, the nearest-holder rule, the units of [B06], the rest rule of [B07] and the fixture's name; under "A member that holds a member", "a held member reads nothing of its holder's" gains its one exception. In `CLAUDE.md`'s layout: the passages on `Scene.cageSources` and `cagePoints`, on `Scene.sourceMesh` taking a `SourceUse`, on `Scene.restPlaced` ("the one reading of a mesh at rest placed through the rest skeleton") and on a cage's `into` refusals, the new file and its two functions, and in `Tests/LivenKitTests/` the fixture and its two test classes. American spelling throughout.

**[B14] The checks are `./check-tests` and `./check-looks`.** No `Bingo*.swift` is touched by this design, so `just bench-bingo` does not apply; if the arc finds it must touch one, it applies.

---

## Open Questions {#open-questions}

- None that changes the design. Two things are to be confirmed by reading as the work starts, each with its fallback decided: whether a shape's own `id` may hold `/` ([B01]), and whether the landing's smooth reading is right under a uniform scale ([B06], else triangles alone).

---

## Non-goals {#non-goals}

- **Wraps, landed rings, cast sheets and a loft's `into` on a holder's mesh.** They stay refused, with the words of [B08]. Each is made in a pass that would need its own argument about order, and the nose needs none of them.
- **A cage's points carried by a holder's parts.** [B07]. It needs carriers from two rigs.
- **Occlusion across uses.** A lit mesh's `occlusion` is still cast against the meshes of its own use; a held nose darkens no cheek and is darkened by none.
- **A holder naming a held member's mesh.** The reach is upward only.
- **A refusal for motion that parts the border from the skin.** [B07] documents it instead.
- **Changing the spike.** `spikes/drawn-features/props/nose.toml` and `head.toml` take up `holder/skull` in the spike's own next round, not in this arc; no test reads them.
- **A `with` that hands a mesh down as a value.** Rejected for [B01]: a handed-in name alone cannot say whose mesh it is.

---

## Exit {#exit}

**An arc**, `cage-holder-meshes`. A sketch of its steps, in an order that keeps the tests green at each:

1. Confirm the two readings in Open Questions; write `Scene.restBetween` and move `restPlaced` onto it, with a test that it equals today's place inside one use.
2. Write `Scene.holderMesh` and call it from `sourceMesh` (`.point`) and `cageJoins`; the refusals of [B04], [B05] and [B08] and the hinted words; `cagePoints`' `landedOn` for a mesh of another use [B07].
3. The no-holder case and its `liven check` note [B03].
4. The fixture [B11] and `HeldCageKeysTests` and `HeldCageFixtureTests` [B12], the warm-against-cold test among them [B10].
5. `docs/liven.md` and `CLAUDE.md` [B13].
6. `./check-tests` and `./check-looks` [B14].

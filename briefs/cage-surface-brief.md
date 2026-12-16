<!-- tug-brief: 09faabde -->
# A cage: a surface of any topology, subdivided to the size it is drawn

**Purpose:** Every surface the engine makes smooth is a tube: rings along an axis. A nostril, an ear or the skin round a mouth is not a tube, and each has cost a new engine feature. The engine should make a smooth surface from a control mesh of any shape.

---

## Purpose {#purpose}

The user, asked whether the geometry was a wrong path: "Can we switch to a polygon mesh with sculpted detail, skin weights and blendshapes, but *keep* the internal structure built-up from the inside out?" The answer agreed was yes: one general runtime form, with the cage as its new generator. Shared findings and decisions are in `briefs/naturalistic-surfaces-brief.md` ([B02], [B03]). This brief is the engine's half; `briefs/cage-mesh-brief.md` is the movie language's.

---

## Evidence {#evidence}

**[F01] The painter's mesh needs nothing new to hold a cage's surface.** — `SurfaceMesh.init(positions:normals:indices:addresses:sunk:carried:)` in `Sources/LivenEngine/SurfaceMesh.swift`: indexed triangles, a normal a vertex, addresses optional and zero where absent, `carried` shares optional. **(verified, read)**

**[F02] A surface with no loft behind it is already made and painted.** — `Sources/LivenEngine/Extrusion.swift` builds a slab's `SurfaceMesh` directly (about line 130). **(verified, read)**

**[F03] Per-vertex shares of carriers are painted today.** — `surface_carried_vertex` blends a vertex across up to four carriers; `CarriedShare` holds four shares and four indices. The same function first applies the axis bones by the vertex's `along`; a mesh with no bones and zero addresses passes through that unmoved. **(verified, read: `Shaders.swift`; that zero bones leave a vertex unmoved is read from `bone_place`'s call, not tested)**

**[F04] A loft is sampled for the size it is drawn at.** — `Scene.drawnStep` gives a power of two from 1 to 256, and `Loft.sampling(within:)` the grid that holds the surface within a quarter px over that step, capped at 262,144 vertices. **(read from `CLAUDE.md`)**

**[F05] Surfaces are made once and shared.** — `SurfaceCache` keeps lofts, shells and resting art behind a lock, by digest. **(read from `CLAUDE.md`)**

---

## Decisions {#decisions}

**[B01] A cage is points and faces.** Faces of three, four or more corners, any arrangement, with open borders and holes allowed. It lives in `Sources/LivenEngine/` as a public value type tested by numbers, knowing nothing of the movie language, as `Loft` and `Skeleton` do.

**[B02] It is smoothed by Catmull-Clark subdivision.** It is the standard rule for a control mesh of mostly four-cornered faces, it handles any arrangement and open borders, and its limit surface and normals are known in closed form. An edge may be marked as a crease, which stays sharp; a nostril's rim and a lid's edge need one.

**[B03] The level is chosen by the drawn size.** As a loft's sampling is [F04]: enough levels that the triangles stand within a quarter px of the limit surface at the drawn step, held to a cap of levels and the loft's vertex cap. Vertices are placed on the limit surface, not left at a level's own positions, so a small and a large drawing are the same shape.

**[B04] Subdivision is kept as a linear map.** Each output vertex is a fixed weighted sum of control points, for a given cage arrangement and level. The map is worked once and kept; a cage whose points move is subdivided again by applying it, with no arrangement work. This is what makes a moving cage affordable on the CPU and is the ground `briefs/gpu-morph-brief.md` stands on.

**[B05] What rides a control point rides the map.** A control point's shares of carriers are carried to each output vertex by the same sums, then cut to the four largest and scaled to sum to at most 1, as `CarriedShare` requires [F03].

**[B06] Its output is a `SurfaceMesh`.** Positions, limit normals, indices and shares. Addresses are zeros: a cage has no `(along, around)`, and nothing of this brief invents one.

**[B07] It is kept by `SurfaceCache`.** The map by the arrangement, creases and level; the mesh by those and a digest of the points.

---

## Open Questions {#open-questions}

- **How many levels the cap should allow.** Each level quadruples the faces. The cap is set from the vertex cap and what a nose-sized cage needs at 2,000 px, measured in the arc.
- **Faces that are not four-cornered at the limit.** The closed-form limit is simplest at regular points; the arc decides whether irregular points use the general limit masks or one more level. Either is correct; it is a cost question.

---

## Non-goals {#non-goals}

- **Reading a cage from a movie.** `briefs/cage-mesh-brief.md`.
- **Art, shells, reliefs or locks on a cage.** Promised or left to later briefs.
- **Other subdivision rules, or adaptive subdivision.** One rule, uniform, until a part shows it is not enough.
- **Changing `Loft`.** The loft family is frozen.

---

## Exit {#exit}

An arc, `cage-surface`. Its shape: the `Cage` type and its checks (a face naming no point, an edge shared by three faces); subdivision with borders and creases [B02]; the kept map [B04]; limit positions and normals [B03]; shares [B05]; the mesh [B06]; the cache [B07]; tests by numbers in `Tests/LivenEngineTests/` (a flat cage stays flat; a cube's limit is the known surface; a border stays a smooth curve through its rule; a crease stays sharp; a hole stays open; shares sum to at most 1; the map applied to moved points equals subdividing them afresh; a cost bound in processor time). No function over 400 lines.

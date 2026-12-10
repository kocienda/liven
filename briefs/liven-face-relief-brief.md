<!-- tug-brief: 5112beb4 -->
# Liven in depth: the face's surface

**Purpose:** Round 2 of the head in depth could not make six heads look like six people, because a face's architecture is small bumps in the rings of one egg, a nose is a second loft pushed into it at a crease, two lips merge into one, and no mouth opens on teeth. This arc gives a mesh relief of its own, above and below its surface, so round 3 can build a face.

---

## Purpose {#purpose}

`notes/liven-method.md`, `#face-forms`, is the statement of the work, and its part "The sketch, as settled (2026-12-09)" governs. This brief is the first of its two arcs, `#face-relief`; the second is `briefs/liven-face-worn-brief.md`.

The user, on round 2 of `spikes/head-in-depth/` (`da4d5fca`): King and the Mona Lisa "are still particularly weak. They don't capture the people at all." Lincoln's nose "was large, but *round*". "We need more control over face architecture, like we had sketched out for flat faces. All these faces seem to have the same basic structure, and I think that's a weak point." "Noses and mouths need work too. Hair is still very weak. Teeth!" And on whether the next round is refinement: "we need more refinement in the engine to do better."

The run's rule holds: engine work opens only when a round finds the engine short. This arc draws no likeness and settles nothing of how a head looks. It changes no file under `spikes/`; round 3 takes the fakes out.

---

## Evidence {#evidence}

**[F01] A face's relief is bounded by the ring count.** A ring's radii are joined by Catmull-Rom round the ring and between rings (`Sources/LivenEngine/Loft.swift`, `ringOffset` and `offset`). `spikes/head-in-depth/props/head.toml` writes the skull as 35 rings over about 47 px, a ring every 1.3 px, each of 48 radii, and every relief of the face is a term of one function, `rel`, of eleven terms added to those radii. A lip there is 1.5 px tall, so two lips cannot be told apart, which is what `out/r2/full/profiles.png` shows. **(verified in the code and the member; the picture is round 2's)**

**[F02] Everything laid on a mesh reaches it through the loft's smooth functions, not its grid.** Art is lifted by `loft.pointAndNormal(at:)` and `loft.tangents(at:)` (`SurfaceArt.lift`); a shell stands each corner off `loft.pointAndNormal(at:)` (`Shell.init`); a lock is rooted by `host.frame(at:)` (`LoftSpec.rooted(on:at:)`). All three are worked from `Loft.position(at:)` by differences. So a height added inside `position(at:)` is followed by art, shells and locks with no change of their own. **(verified in the code)**

**[F03] A shell cannot be the relief.** `Shell.height` returns `SurfaceArt.lift + factor * max(0, rise)`, so a shell never stands below a quarter px over its host; it is a second mesh with normals summed from its own faces and a skirt to `Shell.sink` inside the host, so its tone steps where its own normals say and not where its host's do. The host under it is still drawn. **(verified in the code)**

**[F04] The nose is a separate loft that meets the skull at a crease.** `head.toml`, the shape `nose`: a loft of nine rings on an axis of numbers in the head's part, not grown `over` the skull. Its tones step by its own normals, so the join shades as a hard line, and it has no wings, tip ball or columella. **(verified in the member; the pictures are round 2's)**

**[F05] A mesh's surface is fixed when the movie is read.** `Scene.meshFrameKeys` is `color`, `opacity`, `z` and `press`; any other `frame` key on a mesh is refused. Art that moves is already lifted for its frame and stored nowhere (`SurfaceCache.art(…keep: false)`). **(verified in the code)**

**[F06] A loft's sampling does not see relief, and its caps are low for a face.** `Loft.sampling(within:)` measures the widest ring and the stray of a chord between two rows at eight angles; it holds `around` to 256, `steps` to 64 and the mesh to 65,536 vertices (`aroundMost`, `stepsMost`, `vertexCap`). A head drawn 480 px tall is about 1,200 to 1,500 px round, so 256 columns are quads of about 5 px, where a lip or a nostril wing wants about 1. Columns are even: `paintedNormal`, `gridStep`, `gridAddresses` and `mesh()` all read `360 * c / around`. **(the limits are read in the code; the sizes are arithmetic, not measured)**

**[F07] A shell's region is `d`, or art named by `of`.** `MeshShape.readShell` reads `d`, or `of` with two or more ids and an `op`. A path already reads `through`, `joins` and `closed` (`PathShape.Through`, 2 to 256 points). In `head.toml` the hairline, the veil, the mustache and the beard's band are each a `d` string assembled by `join` from points worked out by formula with a Catmull-Rom helper. **(verified in the code and the member)**

**[F08] Depth hides a form that stands inside a mesh.** A mesh writes its depth as it paints (`PaintPicture.surface`, mode `.solid`), in a deep plan and, within a band, in a flat one. A form behind the face's surface is not seen, and is seen where that surface stands behind it. No surface draw sets a cull mode. **(verified in the code; not yet drawn)**

**[F09] Round 1's cost, for scale.** A debug build: a cold load 1.6 to 2.0 s, a first picture about 12 s, nearly all of it lifting the hair's and the beard's art, a warm resting head about 3 ms, the head turning about 14 ms a frame, 11 of it the plan. **(measured in round 1, `spikes/head-in-depth/notes.md`)**

---

## Decisions {#decisions}

**[B01] Relief is part of its host's own surface.** The loft's smooth surface is its rings and then the summed height of its reliefs, stood off along the ringed surface's normal. By F02 this is the one reading in which art, shells and locks follow the face for nothing, and by F03 a skin-colored shell gives two surfaces, a seam and no hollow. The user: "agree."

**[B02] It is written as a kind of its own, `relief`.** A relief is a shape, written as a shell is: `over`, the `id` of the mesh it shapes; `address`; a region; `rise`; `lip`; `edge`; and `swell`s. Three differences from a shell: `rise` may be negative; it takes no color, tone or paint key, being its host's surface; and its region may be an open line `through` points with a `width`, a ridge or a furrow. The heights of a host's reliefs add. Because each is a shape, `hide`, `like`, `each` and params work on it, so a face's architecture is a list of named reliefs each with its own numbers. The user: "good name."

```toml
[[shape]]                      # a cheekbone: a ridge along a line
kind = "relief"
over = "skull"
address = "= [alo(dhZ), 0]"
through = [[9, 0], [14, -1], [18, -3]]
width = 5
rise = 1.2

[[shape]]                      # a socket: a region, sunk
kind = "relief"
over = "skull"
address = "= [alo(dhe), 0]"
d = "M 3 -2 C 6 -4 11 -4 13 -1 C 11 2 6 2 3 -2 Z"
rise = -1.4
lip = 2
edge = "taper"
```

**[B03] The engine carries it in the loft's spec.** `LoftSpec` gains a list of relief specs, so two hosts with equal rings and equal reliefs still share one surface through `SurfaceCache`, and `Loft.position(at:)` adds the height. The height function is `Shell.height` lifted into a type a shell and a relief both read, with a ridge added and the clamp at 0 kept for a shell alone. `Scene.rootedMeshes` gathers a host's reliefs before it lofts the host, as it gathers shells. A relief lies on a mesh lofted from rings, never on a slab, a shell or another relief.

**[B04] A spec with no relief is the loft it was.** Every existing loft takes the path it takes today, byte for byte, and `./check-looks` holds it. This is what protects every look and posted Short, and it is not negotiable for a faster or tidier loft.

**[B05] `Loft.sampling(within:)` is made to see relief, and a host with relief may be sampled finer than the caps allow today.** By F06 the grid cannot hold a lip at a head's drawn size. Which of two ways is taken is left open below; either holds only for a host with relief, by B04.

**[B06] A mesh grown `over` a host takes `meld`.** Lips, the philtrum, the nostril wings, the fold beside the nose and a low or broad bridge are height fields, so as relief they are the skull's own surface and have no join. What overhangs, a nose's tip and underside, or an ear, is still a second mesh. `meld` is px from its foot over which its painted normals are blended toward its host's at the nearest address, so the tone step crosses the join unbroken. It is worked once, when the lock is lofted. A geometric crease remains and nothing shades it.

```toml
[[shape]]
id = "nose-tip"
kind = "mesh"
over = "skull"
address = "= [alo(dnhT), 0]"
meld = 1.5
axis = [[0, 0, 0], [0, -0.6, 3.2]]
rings = [...]
```

**[B07] Teeth are part of the skull.** The user: "I would really like teeth to be part of the skull. That's the right place for them!" Read as: teeth are forms of the bone, not art on the skin and not a thing of the mouth's. An upper row stands in the head's part and a lower row in the jaw's, the bone that hinges (`#head`, settled (a)), each fixed where it stands whatever the face does. By F08 the face's surface hides them and shows them where it sinks behind them, so teeth need no key and no engine work of their own; they are ordinary meshes in a member. Art cannot be the teeth: it lies on the surface, so it is right from the front and wrong the moment the head turns.

**[B08] An opening is a relief below the surface, and the host is not cut.** A mouth opens by the skin between the lips sinking back as a pocket behind the teeth. The pocket's dark and the tongue are toned art over the host at the pocket, which sinks with it by F02. An eye in a socket is the same with no forms behind. A real cut, the host re-cut as its domain less a region, is built only if the fixture shows the grid cannot hold a pocket's walls.

**[B09] A relief takes `frame.rise`, in this arc.** The user: "in". By F05 a mesh's surface is fixed at load, and a mouth opens in time. A host with a moving relief has the vertices the relief reaches re-stood for the frame from kept base points and normals, and its normals worked again from the grid; art over it is lifted for the frame and stored nowhere, as art that moves is today. A relief with no `frame.rise` costs nothing a frame.

**[B10] A shell and a relief take a region `through` points.** `through`, `joins` and `closed`, read by the reader a path's are read by, each point a formula of params, and `of` may name one id. By F07 a hairline, a beard line and a neckline then become ordinary params. A shell takes no `frame.through`: it is made once, and a hairline does not move in time.

**[B11] The arc is proven on parts of a head, never a person.** Fixtures under `Tests/LivenKitTests/Fixtures/relief/`, none reading the spike: an egg with a ridge, a plateau and a sunk region at eight headings, with a test that the surface stands below the bare egg inside the sunk region (the look `relief-egg`); an egg with a nose and two lips, by relief alone and with a melded tip, with a pixel test that the tone step crosses the nose's foot unbroken (`relief-face`); an egg whose mouth opens on two rows of teeth, shut, half and open, at front and profile, with tests that the teeth are hidden when shut and that the profile's outline parts (`relief-mouth`); and a hairline `through` points moved by a param, two loads and two regions. The reel is `reels/face.liven`, Before beside After: bumps in the rings beside reliefs, a nose pushed in beside one joined, lips as one bump beside two, and a mouth painted beside a mouth that opens. No likeness, photograph or reference picture enters the tree.

**[B12] Costs are read before and after.** `liven timing`, cold and warm, on the fixtures and on `reels/shape.liven`, and round 2's sheet drawn from a copy outside the tree as a reading and never as a test. Performance wins over a pixel-perfect frame where the two conflict.

**[B13] `docs/liven.md` and `CLAUDE.md` are written with the code.** The reference gains "A relief", `meld`, `frame.rise` and `through` on a region, beside "A shell"; `CLAUDE.md`'s entries for `Loft`, `Shell`, `Meshes.swift` and the fixtures follow.

---

## Open Questions {#open-questions}

- **How a host with relief is sampled.** Columns placed unevenly, dense across the face, which changes `paintedNormal`, `gridStep`, `gridAddresses` and `mesh()`; or the caps raised for such a host, which is simple and costs about 8 MB a head a size step at 262,144 vertices. Settled by measuring both on the `relief-face` fixture drawn at ten times: the facets left, the cold picture and the bytes held.
- **Whether a height field holds a pocket's walls.** A steep wall stretches quads down it. If rows and columns stood at the wall do not hold it within a quarter px, B08's fallback, a real cut, comes into the arc. Settled on the `relief-mouth` fixture.
- **What a moving relief costs a frame.** The mesh update is a few thousand vertices; the art lifted over it is the unknown, since by F09 lifting was round 1's whole first picture. Settled by `liven timing` on the mouth opening. **Settled after the join (2026-12-09):** the arc landed cutting art over a relief at a quarter of a quarter of the finest grid step the relief laid, measured once at the art's address and applied across the whole art: the pocket's dark on `relief-mouth` was 46,224 corners shut, 51,452 half and 54,990 open (about 100,000 triangles), the tongue 33,408 and 36,600, and the relief egg's eye 30,030, while the dark still strayed 0.44 px half open. Art is now cut where each part of it lies by how far its straight pieces stray from the smooth surface, held within a quarter px of the picture (`SurfaceArt.lift`): the dark is 1,479, 1,865 and 3,112 corners, the tongue 405 and 526, the eye 209, straying 0.19 px at most off the pocket's crease (`ArtCutTests`). On an optimized build `opening.liven` paints its first frame cold in 180 ms (was 271), a frame while the mouths open warm in 2.6 ms (was 8.3 to 9.4), and once they stop, 1.4 to 3.2 ms as before, every surface kept. The rest of a cold frame is lofting the egg with its relief. **Remeasured the same day** with art's longest piece raised from 2 px of the picture to 8 (`SurfaceArt.longestPiece`, 32 tolerances), about a mesh's own grid: the dark is 159, 570 and 1,945 corners, the tongue 81 and 298, the bare egg's eye 45 (was 425), every stray still within a quarter px; `opening.liven` paints its first frame cold in 129 ms, a frame while the mouths open in 2.9 to 3.4 ms, and 0.9 to 1.4 ms once they stop.
- **How far `meld` must reach to read as one surface,** and whether it is px or a share of the lock's foot. Settled by eye on the reel, as the Grounding reel settled its constants.

---

## Non-goals {#non-goals}

- **A skin-colored shell as relief.** Rejected by F03: two surfaces, a seam, and no hollow.
- **Teeth as art on the surface.** Rejected by B07.
- **A true fillet between two meshes, or one mesh cut from another.** Still a known gap; `meld` joins the tone and not the geometry.
- **`frame.through` on a shell,** and a hairline that moves in time.
- **The muscle layer.** Pulls that move features, bulge flesh and crease skin are the round after; `frame.rise` is the means they will use and no more is built here.
- **Soft tone, stubble, cast shade, occlusion and placed shines.** `#head-light`'s.
- **What is worn:** a lock run along the surface, a ridge on a shell, a shell across two lofts and a faded shell's order are `briefs/liven-face-worn-brief.md`.
- **Any change under `spikes/`,** and any rule of how a head looks.

---

## Exit {#exit}

**An arc, `liven-face-relief`.** Its first steps, in the order they must land:

1. The height type lifted out of `Shell`, with a shell drawing exactly as it does; then the relief spec in `LoftSpec` and the height in `Loft.position(at:)`, with a bare spec unchanged (B03, B04).
2. `kind = "relief"` read with its refusals and gathered onto its host, and the first fixture, `relief-egg` (B02).
3. The sampling, measured both ways and one chosen (B05, the first open question).
4. `through` on a region, for a shell and a relief (B10).
5. `meld`, and the `relief-face` fixture (B06).
6. Teeth as forms and the pocket, shut and open by a param, on `relief-mouth`; then `frame.rise` (B07 to B09).
7. The reel, the looks, the timings and the reference (B11 to B13).

When it lands, round 3 of `spikes/head-in-depth/` may take out of `props/head.toml`: `rel` and its place in `Rs`, each term a named relief; the nose's loft of nine rings; the painted lips as a stand-in for volume; the mouth as one arc with nothing behind it; `dhairS`, `dveilS`, `dstache`, `dbandN` and the Catmull-Rom helper; and likely the occlusion marks at the sockets and nostrils.

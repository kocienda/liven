<!-- tug-brief: 341a45ee -->
# Shape: a path with thickness, and a loft that bends

**Purpose:** A surface in depth can be only one thing today, rings lofted along a fixed axis in one rigid part. So nothing with a flat silhouette and real sides can be built, a car body least of all, and nothing long can bend: an arm, a neck or a tail is a row of stiff pieces that gap at every joint. This brief adds the two shapes that make a car and a dragon: a flat path given thickness, and a loft whose axis runs through a skeleton's joints and bends with them.

---

## Purpose {#purpose}

This is the fourth of five arcs of quick wins for the engine in depth (`notes/liven-method.md`, "Quick wins for the engine in depth (2026-12-07)"), under the user's terms for all of them: "I don't want to re-architect anything", simple additions that "improve the quality of the animations that we're able to make, and really push on this interesting 2D+3D mix that we've established." The user's own list named both halves of it: "skinned meshes; an extension to allow for fully 3D figures, so we *can* sculpt a car or a dragon."

The sketch answered with two items, and ruled the general forms of both out:

- **Item 2, `extrude`.** "A flat path given thickness is a slab with sides, a `SurfaceMesh` as a loft's is. A car is extruded silhouettes and lofted wheels, still written as text."
- **Item 3, a bendy loft.** "A loft whose axis points are a skeleton's joints bends with them, each vertex's weight following from its `along`: arms, necks, tails, a snake, a dragon's body. Art and locks on it bend with it."

Out of the sketch, and still out: general skinning by per-vertex weights, glTF with rigs, and any sculpting tool.

Like every arc of the five, this one ends on a demo reel the user is shown.

---

## Evidence {#evidence}

### What a surface is today

**[F01] A surface is fixed triangles, uploaded once and never changed.** `SurfaceMesh` (`Sources/LivenEngine/SurfaceMesh.swift`) holds positions, normals, an address a vertex and indices, 32 bytes a vertex, and says of itself: "It never changes once made, so its vertices go to the GPU once a device and every picture after reads the same buffers: a surface that turns is the same mesh under another place." `SurfaceCache` shares one mesh among every use whose numbers are equal, and `PaintStore` keeps a resting surface whole. **(verified)**

**[F02] Nothing in the painter cares how a surface's triangles were made.** The shader paints by each vertex's normal and address (`surface_vertex` and `surface_color` in `Shaders.swift`); the plan sets a surface down by one transform. A loft is the only maker today, but art laid on a mesh is already a second one: `SurfaceArt` builds a `SurfaceMesh` from flat triangles. **(verified)**

**[F03] Every vertex of a loft carries its `along`, and the vertex shader already has it in hand.** A loft's mesh writes each vertex's address, `along` a share of the axis from 0 to 1 and `around` in degrees (`Loft.mesh()`), for the patterns the Light arc added. The vertex shader reads the whole vertex and passes the address on. So a bend whose amount is a function of `along` needs no new vertex data on a lofted surface. **(verified)**

**[F04] Art laid on a mesh carries no address.** `SurfaceArt` makes its mesh with positions and normals alone, so its addresses are zeros, though it knows each corner's address when it lifts it (`addressAt`). **(verified)**

**[F05] A mesh's axis is numbers only, and it is lofted the moment its table is read.** `MeshShape.init` (`Sources/LivenKit/Meshes.swift`) reads `axis` as points of three numbers in its part's space and asks `SurfaceCache` for the loft at once, before any skeleton is known. **(verified)**

**[F06] There is already a second, later lofting pass, for locks.** A lock, a mesh with `over` and `address`, is lofted again by `Scene.rootedMeshes` once its host is lofted, hosts first. A mesh that must wait for its member's skeleton can be lofted in the same pass. **(verified)**

**[F07] A form may already name a part's joint as a place.** `FormPoint` (`Forms3.swift`) is "a part's joint by the part's name, or three numbers in its own part's space", and a limb's two ends are read that way. A mesh's axis is the one place in depth that cannot. **(verified)**

**[F08] A mesh refuses the keys an extruded one needs.** `Scene.meshRefused` holds `at`, `size` and `side`, and `checkMeshMasks` refuses a mesh under a `clip`. Its `frame` takes `color`, `opacity` and `z` alone. **(verified)**

**[F09] The tessellator turns any path into triangles and into polylines.** `Tessellator.fill(_:rule:tolerance:)` gives a path's fill as triangles, holes and all by its fill rule, and `Tessellator.flatten` gives each subpath as a line of points. Those are an extrusion's two faces and its walls. **(verified that both exist; neither was read through)**

**[F10] A mark on a form names a side, and a mark on a mesh names an address.** `Scene.markSides` maps `front`, `back` and the rest to directions for a mark `over` a limb, a ball or a block, drawn as a flat outline on its form's sheet. A mark `over` a mesh is lifted onto the loft at an `address` (`meshArtDrawn`). An extruded mesh has faces, not addresses. **(verified)**

### What bends, and what rides along

**[F11] Each part of a member in depth has a world transform at every moment.** `Scene.skeleton(of:at:)` gives a `SkeletonPose`, the root and each part's world, worked out once a pass, and a part's rest offset from its parent is fixed in its rig (`SkeletonRig.swift`). A mesh is set down whole by its own part's world (`meshDrawn`, `drawn.solid = part`). So a tail today is one stiff mesh a part, each turning about its own joint, with a gap on the outside of every bend and an overlap inside it. **(verified for the pose and the placing; the gap is what rigid pieces do and was not drawn)**

**[F12] Several things read a mesh's shape on the CPU, at rest.** Its box on the picture and its nearness come from the loft's `bounds` (`meshDrawn`). A lock's own loft is grown from its host's frame at an address, at rest [F06]. Art is lifted from the loft's surface at rest and kept by the cache. The shadow the Ground arc added draws the same mesh under a sliding transform, and takes its box on the floor from the same bounds (`Sources/LivenKit/FormShadows.swift`). A mesh that bends on the GPU leaves each of these at its rest shape unless told otherwise. **(verified)**

**[F13] The surface's row has no room for bones.** `SurfaceRow` in `Shaders.swift` is one place, one transform for normals, the tones, the pattern and the clip. Surfaces painted under like rows are joined into one draw (`PaintPicture.joinSurfaces`). **(verified)**

**[F14] Whether a part in depth can change its length was not read.** A part turns (`turn`), and a reach keeps its bones' lengths. Whether a move or a formula can change a part's offset from its parent in time was not established. **(not verified)**

### The reel

**[F15] The reel's cast has neither a thing with a silhouette nor a thing with a spine.** `reels/props/` holds the egg, two vases, the room, the bulb and the mannequin `figure.toml`, whose limbs are flat-outline forms, not meshes. Ground has landed (`b8177546`), so a member in depth with a `floor` casts a shadow and a camera can follow one. **(verified)**

---

## Decisions {#decisions}

### A path with thickness

**[B01] A mesh is made one of two ways: lofted from `rings` along an `axis`, as now, or extruded from a path `d` by `thick`.** It is the same kind, `kind = "mesh"`, in a part of a member in depth, painted by the same tones, `lit`, `smooth` and `shine`, sharing the cache and casting the same shadow. Writing both `d` and `rings` is refused. One kind keeps everything said of a mesh true of both [F02].

**[B02] The path is written as every path is, flat with y down, and stands in its part by `at` and `side`.** `d` is path data about its own origin. `at = [x, y, z]` puts that origin in the part's space, and `side` says which way its front face looks, one of the sides a mark already names, `front` by default [F10]. `thick` is its whole thickness in px, half each way from the path's plane. A car's body is its side view with `side = "right"` and `thick` the car's width. The refusals of [F08] are lifted for an extruded mesh alone.

**[B03] Every subpath gets a wall, and the fill rule decides what is solid.** A window cut in a body, or the hole in a letter, is a subpath as in any path, so it is a hole through the slab with walls of its own [F09].

**[B04] Edges are square, and a wall is smooth round a curve and creased at a corner.** The two faces are flat. Along the wall, neighboring segments that meet at less than 30° share a normal, so a wheel arch shades as a curve, and a sharper join keeps two normals, so a bumper's corner stays a corner. The path is flattened once when the movie is read, at a tolerance fixed for the mesh's size, not the picture's.

**[B05] A mark on an extruded mesh names a face, `side = "front"` or `"back"`, and is laid flat on it in true depth.** It is cut flat and set a quarter px over the face as surface art is over a loft, painted untoned or with `toned = true` in the mesh's steps, so it turns and hides with the slab. This is a car's windows, door lines and lamps. A mark on its wall is not offered.

**[B06] An extruded mesh takes no `pattern`.** A pattern is laid by `(along, around)`, which a slab does not have in any way a writer could predict. Its faces take marks instead [B05].

### A loft that bends

**[B07] A mesh's `axis` may name parts, and a mesh whose axis names any bends.** An axis point is three numbers, as now, or a part's name, its joint, as a limb's end is [F07]. The named parts run down one chain of the skeleton in the order written, starting at the mesh's own part or below it, and numbers may stand before the first name and after the last, for a tip. Anything else is refused with the chain named. A mesh whose axis is all numbers is exactly today's mesh.

**[B08] It is lofted once, at rest, and never lofted again.** Its axis is laid through the named joints as the skeleton rests, in the later pass locks use [F06], and that is its one `SurfaceMesh`, shared by every use of the member [F01]. Bending moves nothing on the CPU and uploads nothing.

**[B09] It bends in the vertex shader, by `along`.** Each named joint stands at a known share of the axis. The stretch of surface from one joint to the next follows its part. Across each joint the surface turns by a share of that joint's turn, the share running smoothly from none at the middle of the stretch before to all of it at the middle of the stretch after. A vertex's share follows from the `along` it already carries [F03], so no weights are written, stored or painted.

**[B10] A ring keeps its size through a bend.** The blend is of turns about the joint, not of two matrices added together, so a ring at the middle of a right-angle elbow is turned 45° and is as wide as it was. Adding matrices would pinch it by about three tenths there, which is the collapsed elbow of cheap skinning. Normals take the same turn, so a tone's edge rides the bend.

**[B11] A bent mesh carries its bones beside its row, and is a draw of its own.** Up to 16 joints a mesh; a longer chain is refused, and a longer creature is two meshes that meet at a shared joint. The bones are handed to the shader apart from `SurfaceRow`, so every other surface's row is what it was [F13], and a bent mesh is not joined with others. A mesh that is not bending at a moment, its joints all at rest, paints by the plain path.

**[B12] Art on a bent mesh bends with it.** Art is lifted onto the surface at rest, as now, and each of its corners now carries its `along` [F04], so the shader bends it by the same rule as the surface under it and it stays a quarter px over it.

**[B13] A lock on a bent mesh rides it rigidly.** A lock takes the one turn the surface has at the address it grows from, so a horn or a spine stays whole and follows its place on the neck. A lock grown from a lock rides with it. A lock does not itself bend unless its own axis names parts, which a lock's may not in this arc.

**[B14] What reads a bent mesh's shape on the CPU reads a box that holds it however it bends.** Its box on the picture, its nearness and its shadow's box [F12] come from its joints as they stand, each padded by the widest ring, not from its rest bounds. Its shadow on a floor is the same bent draw under Ground's sliding transform, so the shadow of a tail bends as the tail does.

**[B15] A bent mesh keeps its patterns, tones and shine.** Each is worked from the address and the normal, both of which ride the bend. Stripes down a snake follow the snake.

### Both

**[B16] No picture that exists changes.** A mesh that writes neither `d` nor a part's name in its `axis` takes today's path through every stage. `./check-looks` stays green with nothing accepted but the reel's own new look.

**[B17] Both are fixed when the movie is read.** As a loft's rings are: `frame` on either takes `color`, `opacity` and `z` alone. What moves a bent mesh is its parts' turns, which every pose, go, reach, look and formula already drives.

### The reel

**[B18] The reel's cast gains a car and a serpent, written for the reel.** `reels/props/car.toml`: a body extruded from its side view, with windows as holes or marks, on four lofted wheels that are parts of their own and turn. `reels/props/serpent.toml`: one body lofted through a spine of parts, striped, with eyes as art and a row of spines as locks, and a head. Both are in Neomod, drawn alone and looked at before the reel is cut. They are the reel's, not the built-in cast's.

**[B19] The Shape reel is `reels/shape.liven`, four passages, in the format Light settled as Ground amended it.**

1. **A silhouette with sides.** The car's body turning through a full turn. Before: the same path as a flat card, which thins to a line edge-on. After: extruded, with walls, a window through it and lamps on its face.
2. **A car.** It drives a route across the room's floor on turning wheels, its shadow under it, the camera following.
3. **A limb that bends.** One arm swinging and curling. Before: three stiff lofts, one a part, gapping at the elbow and the wrist. After: one loft through the same three joints, striped so the bend can be read.
4. **A dragon.** The serpent weaves along a route through the room, its stripes, eyes and spines riding its body and its shadow bending under it.

Passages 1 and 3 hold both halves side by side in one picture; 2 and 4 are single shots of the finished thing, since their Before is passages 1 and 3. One frame of passage 4 is the look `reel-shape`.

---

## Open Questions {#open-questions}

- **Does a square-edged slab read well in Neomod's tones, or does it need a rounded edge?** A flat face takes one tone, and a `shine` on a face that squarely meets the light lights the whole face at once. The manner's things are "solid enamel parts", which suggests a softened rim. Rounding one means insetting the path, which is hard to do soundly for any path and is kept out [see Non-goals]. The reel's first passage answers whether that holds; if the user wants the round, it is a brief of its own.
- **How wide should the bend at a joint be?** [B09] spreads each joint's turn from mid-stretch to mid-stretch, the smoothest it can be, which suits a tail and a neck. An elbow may want the turn gathered nearer the joint. If the reel's arm reads as rubber, the fix is one number a mesh, a share of the stretch, and stays in this arc.
- **Can a part in depth change its length in time?** [F14]. If it can, a bent mesh should stretch with it and [B09] needs the joint's move as well as its turn. The arc reads this before it writes the shader, and refuses a bent mesh over such a part if stretching proves more than a line.

---

## Non-goals {#non-goals}

- **General skinning by per-vertex weights.** Ruled out by the sketch. A weight here follows from `along` and nothing is painted or imported.
- **Importing a model: OBJ, glTF, a rig.** Out of the sketch, and each file's license would have to be checked against the MIT rule. The note holds an OBJ reader until these two shapes have shown what they cannot make.
- **A rounded or beveled edge on a slab.** It needs the outline inset, which fails on narrow necks and tight curves unless done with care. See the first open question.
- **A slab whose path moves.** No `frame.d`, no morph, no `draw` on an extruded mesh: it is cut once [B17].
- **Extruding a `text` directly.** Convert to Paths gives its letters as paths, behind the font's license gate, and those extrude.
- **A lathe, a sweep of a path along a curve, or booleans between surfaces.** A loft's rings already turn a profile, and the rest is a modeling tool.
- **A lock that bends, and a bent mesh over a branching skeleton.** One chain a mesh [B07], and a lock rides rigidly [B13]. A dragon's wing is its own mesh on its own chain.
- **A bend that keeps volume or bulges a muscle.** Rings keep their size [B10] and that is all.
- **Adding the car or the serpent to the built-in cast.** They are demonstrations [B18]. A cast member drawn for the cast goes through the manner's own review.
- **Patterns on a slab** [B06], **marks on a slab's wall** [B05].

---

## Exit {#exit}

**An arc, `liven-depth-shape`.** Its work in the order it would land:

1. The extrusion in the engine: a path and a thickness made a `SurfaceMesh`, two faces from the tessellator's fill and a wall a subpath with its creases [B03], [B04], kept by `SurfaceCache` under a key of its own, tested by numbers: a square's 12 triangles and their normals, a hole's wall facing inward, a circle's wall smooth.
2. `d`, `thick`, `at` and `side` on a mesh [B01], [B02], its refusals, and its place through `meshDrawn`; a mark on a face [B05]; its shadow through Ground's path unchanged.
3. The bend in the engine: the bones beside the row and the vertex shader's turn by `along` [B09] to [B11], tested on a straight tube bent at one joint by a right angle: each ring's width kept, the stretch past the joint where its part puts it.
4. A mesh's axis naming parts [B07], lofted at rest in the locks' pass [B08], its bones worked from the pass's skeleton, with the open question on length settled first.
5. What rides a bend: art's addresses [B12], a lock's one turn [B13], and the boxes [B14], the shadow's among them.
6. The cast, `reels/props/car.toml` and `reels/props/serpent.toml`, each drawn alone and looked at [B18]; then the reel `reels/shape.liven` and its look [B19].
7. The documents: `docs/liven.md` on a mesh's two makings and on an axis through parts, `liven shapes`' listing, `docs/neomod.md`'s known gaps with its style folder's `manner.md` kept equal, and `CLAUDE.md`'s layout, `reels/` among it.

It ends by rendering the reel with `just reel shape` and reporting the reel's two paths, `reels/out/shape.mp4` and `reels/out/shape.png`, with one sentence for each passage saying what to look at, and how each open question settled.

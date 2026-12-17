<!-- tug-brief: 40063145 -->
# Material patterns, computed by the engine

**Purpose:** The spike `spikes/material-patterns/` showed that wood, stone and cloth need a pattern worked out at every point the lit finish paints, and that faking it with art over meshes cannot make the real end real. Give the engine those patterns, the light terms a real surface needs, and the dial from Neomod's caricature to the real material, completely, before any material is drawn again.

---

## Purpose {#purpose}

The spike drew oak, marble and denim at a dial from Neomod caricature (0) to the real material (1), with every pattern faked as Bingo-made art over meshes. The user, after round 2 (`spikes/material-patterns/notes.md`, "The user's answers to round 2"):

- **The spectrum stays.** "In concept, I really do like the neomod reality caricature to real spectrum."
- **The real end is not real enough.** "But the real side needs to be more real in order for this to work really well." The oak knot at 1 was called out as unconvincing.
- **Engine first, and completely.** "I want to take a big step back and figure out completely what the proper engine work is that we should add to improve these materials. So we should do that first. And then we use that engine work to come back and redo the material."

This brief is that engine work. The materials are redrawn on it afterwards, by `briefs/material-patterns-brief.md`, as rounds of the same spike.

---

## Evidence {#evidence}

**[F01] The faults left at the real end are limits of art over a mesh, not of the look.** Round 2 lists five:
- a line's darkness cannot ramp across it or swell along it (latewood, veins that break into dashes, clouds with edges);
- a painted ridge is not lit (denim's ribs stay light in a fold's shade);
- the base noise is not the pattern's (wood's blotches ignore its rings);
- at small sizes the strokes average to the wrong color and shimmer;
- the fakes are heavy: about 1,500 strokes for oak and 3,400 for denim.

The sheets are `spikes/material-patterns/out/r2/` and the full-size stills `scratch/mp2-*.png`. **(verified, drawn and looked at)**

**[F02] The look is settled as fields and a dial table.** Wood and stone are fields in the member's 3D space, read where the surface stood at rest; cloth is laid in the surface's own coordinates. The dial moves each of a pattern's numbers along its own curve and never moves the field or the seed (`notes.md`, "The dial: how caricature and real cross-blend"). One log's field gives a plank, a column and a ball that read as one wood. **(verified, drawn)**

**[F03] The lit finish today.** It is `surface_lit` in `Sources/LivenEngine/Shaders.swift`, fed by `MeshShape.Finish` and `Scene.litFinish` in `Sources/LivenKit/LitFinish.swift` and `SurfacePaint.Lit`. It has:
- a diffuse term that wraps past the terminator (`litWrap`);
- a flat sky fill;
- a tinted `scatter`;
- one Blinn highlight whose size and strength are fixed for the whole mesh;
- a tight `wet` lobe;
- `sheen`;
- fill lights;
- the light's shade with soft edges and see-through casters;
- occlusion (`open`).

It has no Fresnel term, no anisotropy, and nothing a polished surface reflects: the sky is a fill color, not an environment. **(verified, read from the code)**

**[F04] `mottle` and `grain` are gradient noise at the rest position, and are not filtered.** `lit_varied` moves only OKLab lightness:
- `mottle` is 3 octaves at `mottle_size`;
- `grain` is 2 octaves stretched 8 to 1 along one way for the whole surface: `grain_way`, or a loft's axis.

The shader takes a derivative only for the light's bands (`lit_banded`), so a 4 px mottle aliases as it shrinks. **(verified, read from the code)**

**[F05] The plank's grain did not run across the board.** Round 2 thought the library's grain ran across the plank despite `grain_way = [1, 0, 0]`. A bare slab with oak's own numbers, drawn on 17 December 2026 (`scratch/grain-probe/`), streaks along x as written. What ran across were the fake's latewood bands, soft strokes that turn upright at each arch's nose. `notes.md` is corrected. **(verified, drawn)**

**[F06] What reaches the fragment.** `SurfaceRaster` carries:
- the position;
- the normal in the world;
- the point in the world;
- `rest`, the point in the surface's own space before bones, shapes and press;
- `address`;
- `sunk`, `open`, `past` and `turned`.

`SurfaceVertex` is 40 bytes. It has no tangent, no curvature, and no coordinate measured in px on the surface. **(verified, read from the code)**

**[F07] The address is not a length, and two kinds have none.**
- **What it measures.** `address` is a share along and degrees round. Its px per unit changes over the surface and pinches at a pole.
- **Where it is zero.** On a slab (`Extrusion`) and a cage (`CageSurface`): "a slab has no `(along, around)`".
- **What does have one.** A loft, a bent loft, a wrap, a mesh of rings in space and a landed or cast sheet. Shells, reliefs and regions are their host's.

**(verified, read from the code)**

**[F08] A slab's rest position is in its path's own space, and no row knows its move into the member's space.** `MeshShape.place` stands a slab in its part. `Finish.lit` undoes only that place for `grain_way`, not the part's own rest place. The plank sat in a part at the origin, so round 2 never met this. **(verified, read from the code)**

**[F09] The mesh `pattern` key is stripes, bands or checks.**
- It is laid by address in the toned finish, a hard `floor` with no filtering.
- On a lit mesh it only swaps the color.
- `Scene.drawnStep` sizes geometry for its drawn size, and nothing sizes shading.

**(verified, read from the code)**

**[F10] The library has 85 materials (`Sources/LivenKit/Styles/neomod/materials.toml`), and its families need four kinds of pattern and two of highlight:**
- rings for six woods;
- veins and cells for six stones;
- weave for ten cloths;
- cells for leather and suede;
- an anisotropic highlight for brushed metals and for silk and satin;
- a coat for lacquer, glaze and varnished wood.

**(verified, by listing)**

**[F11] What is known about each part.** These are published methods. None was fetched or copied, and each is implemented from its description:
- Perlin's turbulence for marble (1985), warped as Quilez's domain warping;
- Worley's cellular noise (1996);
- growth-ring fields with knots as branch cones whose own time field the rings flow round (Larsson, Ijiri, Yoshida, Huber, Fredriksson, Broman and Igarashi, *Procedural Texturing of Solid Wood with Knots*, 2022);
- fiber highlights in finished wood (Marschner, Westin, Arbree and Moon, 2005);
- bump mapping through the surface gradient with no stored tangent (Mikkelsen, 2010 and 2020);
- a bump's variance folded into gloss as it shrinks (Toksvig, 2005);
- frequency clamping of procedural patterns (Ebert et al., *Texturing & Modeling*);
- Schlick's Fresnel;
- the anisotropic highlight of Ashikhmin and Shirley (2000).

**(from what is known of the subject; not measured here)**

---

## Decisions {#decisions}

**[B01] A pattern is worked out in the lit fragment at every point painted, never as geometry or art.** One kind per mesh, chosen by its material or itself. It is a small function of a few numbers and a seed, written in Metal in `Sources/LivenEngine/` (a `Patterns` part of the shader text) and called from `surface_lit`. Only the lit finish takes one: the toned finish keeps its stripes, bands and checks ([F09]), and the lit finish's `bands` give Neomod its steps.

**[B02] Four kinds land: `rings`, `veins`, `weave` and `cells`.** Their numbers, which the material may write at either end of the dial:

- **`rings`, a log's growth:**
  - the pith: its place and way in the member's space, its lean and bend;
  - ring width, and the spread of widths across the years;
  - a waver for each octave;
  - latewood: its share and its edge, steep on one side and fading on the other;
  - earlywood and latewood colors, and sapwood past a radius;
  - pores in the earlywood, stretched along the fibers (count, length, darkness);
  - rays (count, length, darkness);
  - up to 8 knots. Each is a branch from the pith with its own place, way, size, start and live or dead. It has a field of its own that the trunk's rings flow round, after Larsson et al. ([F11]), its own tight rings, a dark heart, and a dark ring round it when dead. The fiber's way swirls round it.
- **`veins`, sheets through a stone:**
  - the main veins' count, way and spacing;
  - sheets bent by a warp of several octaves;
  - darkness by the distance to the sheet, and a width that swells and thins along a vein by noise;
  - veinlets that branch within an angle and a reach of their main vein, round 2's rule;
  - a cloud that falls off wide and uneven on both sides;
  - `depth`, which softens a vein lying deeper in the stone;
  - the ground's color and its own soft variation.
- **`weave`, threads in a sheet:**
  - its kind: plain, twill (its count and angle) or satin;
  - pitch in px, turn and scale;
  - warp and weft colors;
  - a thread's profile as a bump;
  - slubs, and dye streaks down the warp;
  - fuzz, through `sheen`;
  - its exact mean color.
- **`cells`, Worley cells:**
  - cell size and jitter;
  - a palette of up to 4 colors with their shares;
  - a bump on each cell, and a crease where cells meet;

  for granite, sandstone, terrazzo, and leather's pebble.

The library brief's brick courses are left out ([Non-goals](#non-goals)).

**[B03] Two placements: in space and on the surface.**
- **In space.** A field in the member's own 3D space, read at `rest` moved into the member's space. It is the default for `rings`, `veins` and `cells`, and works on every mesh kind.
- **On the surface.** By `lay` ([B04]), with a `turn` and a `scale`. It is the default for `weave`, and a cloth can be squared to a form with them.

A pattern may name its placement. A pattern on the surface on a mesh with no `lay` (a cage) is refused when the movie is read, naming the mesh and saying to place it in space. A pole pinches, honestly. The seam round a ring is a seam, and the footprint across it is taken so it does not blur a column ([B07]).

**[B04] Each mesh carries what a pattern needs.**
- **`lay`**: two lengths in px, measured on the surface at rest, round each ring from its seam and down the columns. `SurfaceVertex` gains it.
- **`bend`**: the signed mean curvature at rest, in 1/px. `SurfaceVertex` gains it too.
- **`restToMember`**: each surface row's move from its own space into the member's space, which fixes [F08] for `grain_way` as well.

| Mesh | `rest` | `lay` | `bend` |
|---|---|---|---|
| loft, bent loft, wrap, rings in space, landed or cast sheet | as today | laid by the loft, walls by their edge | from its triangles |
| slab | its path's space, moved into the member's | faces by path x and y, walls by length round and depth | yes |
| shell, relief, region | as its host | its host's at its address | yes |
| cage, cage morph | its limit surface | none | yes, at rest |
| art over a mesh | takes no pattern; keeps its own color, as today | — | — |

The vertex grows from 40 to 52 bytes.

**[B05] What a pattern drives, each weighted by its material:**
- **color**: blended into the albedo before it is lit;
- **a bump**: the shading normal tilted by the pattern's slope. The slope is analytic, and is carried to the world through screen derivatives of `rest` (or `lay`) and of the world point, in Mikkelsen's surface-gradient form ([F11]). It works under bones, morphs and every mesh kind, needs no stored tangent, and moves no vertex;
- **gloss**: the highlight's size and strength at that point;
- **a way**: the fiber's, the warp's or the brushing's way along the surface, which the anisotropic highlight runs along ([B06]).

Where a pattern is given, `mottle` and `grain` are read in its own coordinates, so wood's streaks follow its rings ([F01]).

**[B06] The light terms that real needs:**
- **an anisotropic highlight**, `anisotropy` 0 to 1, along the pattern's way or a written one, after Ashikhmin and Shirley ([F11]);
- **`coat` and `coat_size`**: a smooth lobe weighted by Fresnel, lit by the unbumped normal, so varnish and polish stay glassy over open pores and figure;
- **Schlick's Fresnel** on the base highlight;
- **a reflection at the real end alone.** A polished or varnished surface reflects a sky above and a ground below, from `[light]`'s sky and a ground tone, weighted by Fresnel and gloss. Its strength is a look key that the dial moves from 0 to the material's own. Neomod's flat sky is left exactly as it is at 0. The user: "we can leave Neomod's flat sky alone, but for the real end, we absolutely should. High polished marble and varnish read mostly by what they reflect."

`wet` stays as it is.

**[B07] Every feature fades to its own mean below about 2 px.**
- **The footprint.** One pixel's size in the pattern's own units, from `fwidth` of `rest` or `lay`.
- **Noise.** Octaves past the pixel are dropped and replaced by their mean.
- **Profiles.** Each line or edge is integrated over the footprint.
- **Features.** A pore, a vein, a rib or a cell fades toward its mean color, slope and gloss as it shrinks.
- **Bump into gloss.** A bump that fades widens the highlight by its variance, after Toksvig ([F11]). So a twill at 30 px is the cloth's own matte blue, not a gray moiré, and nothing shimmers in motion.

**[B08] The dial is `real`, and a material holds both ends.**
- **The two ends.** A material's table is its caricature end. `[material.<name>.real]` holds the real end, key by key, for the look keys and the pattern alike. The pattern is written as `pattern = { kind = "rings", … }`, its real end under `.real`.
- **Through `like`.** Both chain key by key, so `wood` names `rings`, `oak` sets oak's numbers and `pine` overrides them again. A key the real end leaves out is the same at both ends.
- **Overrides.** A mesh or a use may override any number, the seed among them, so two boards of one oak are two boards.
- **Where `real` comes from.** It is resolved as `jaunt` is: the thing's own (a shape, a group, a use), then the nearest group's, then the movie's top-level `real`, then the style's `[material] real`.
- **Neomod's default is 0.3**, the user's call ("something more like 0.3").
- **How each number moves.** Each kind declares a curve for each of its numbers:
  - a straight blend from one end to the other;
  - a feature that fades in over its own stretch of the dial;
  - an octave's strength multiplied by the dial;
  - a count whose extra features each pass a threshold of their own, so the caricature's features are always a subset of the real ones.
- **What the dial never moves:** the field and the seed.

**[B09] Wear is read from `bend` and `open`.** Each of these, broken up by the pattern's own noise and weighted by `wear` and `wear_color` in the material:
- what stands proud, `bend` past a threshold, eases its color and gloss toward a worn tone: denim's pale crests, a step's worn edge;
- what is hollow, low `open`, takes grime.

The dial moves its strength like any look key.

**[B10] A CPU copy holds the shader to numbers.** `PatternField` in `Sources/LivenEngine/` works each kind out in Swift, held equal to the shader at sample points as `SurfaceTone` is held to the toned fragment. Tests run on it.

**[B11] How the work is judged:**
- **Unit tests on `PatternField`, by numbers:**
  - each kind's field and slope;
  - a knot deflecting the rings;
  - the caricature's features a subset of the real ones;
  - each feature's filtered mean within a set color difference of its true average;
  - the same seed giving the same field.
- **A fixture**, `Tests/LivenKitTests/Fixtures/patterns/`, one member per kind on each mesh kind it takes, with looks at 0 and 1.
- **A shimmer test:** a small patterned ball moving across frames, its mean color held steady.
- **A Patterns reel** in `reels/`, each kind's Before (today's mottle and grain) beside its After, across the dial.
- **A cost bound:** `liven timing` on a full-frame patterned slab at 1080, its extra time set once and held.
- **Nothing else moves:** `./check-looks` unchanged for every movie with no pattern and `real` at 0.
- **The reference:** `docs/liven.md`, "Materials", says the keys.

---

## Open Questions {#open-questions}

- **Each kind's numbers, past their names.** The ranges and defaults are set while each kind is written, against round 2's sheets. Brief B tunes them against real reference.
- **The reflection's ground tone.** Is it a new `[light]` key, or worked out from the style's ground? To be settled while [B06] is written.

---

## Non-goals {#non-goals}

- **True subsurface and translucency.** They need a back depth the light's picture does not keep, and they pay for wax and skin, which is creature work. Polished marble reads without them, through its wrap and the vein `depth`.
- **A filmic tone curve.** It changes the whole picture, and so every Neomod look.
- **Brick courses.** Mortar is depth and layout, which is geometry. It would be a later kind on the same frame.
- **Photographic or image textures.** Materials stay procedural and MIT-clean, and nothing is fetched to build.
- **Animating `real` with a `frame` key.** The field doesn't move with it, and nothing needs it yet. A use can set its own.
- **Patterns in the toned finish.** The lit finish's `bands` already give Neomod its steps ([B01]).
- **Redrawing the materials.** That is brief B, `briefs/material-patterns-brief.md`, run as the spike's rounds once this lands.

---

## Exit {#exit}

**One arc, `material-patterns-engine`.** Its steps, in about this order:

1. **The carriage.** `lay` and `bend` on `SurfaceVertex`, laid by every mesh kind ([B04]); each row's `restToMember`; `grain_way` read through it.
2. **The table and the dial.** `pattern`, `[material.<name>.real]` and `like` key by key; `real` resolved as `jaunt` is, with Neomod's default 0.3; the refusals ([B08]).
3. **The frame in the shader.** The footprint and the filtering primitives ([B07]); the CPU copy `PatternField` ([B10]).
4. **The bump** through the surface gradient ([B05]).
5. **The light terms:** gloss that changes from point to point, anisotropy, `coat`, Fresnel, and the reflection at the real end ([B06]).
6. **`rings`**, with knots.
7. **`veins`**.
8. **`weave`**.
9. **`cells`**.
10. **Wear and the base noise.** Wear by `bend`, with grime where `open` is low ([B09]). `mottle` and `grain` read along the pattern.
11. **Fixtures, looks, the Patterns reel, the cost bound** ([B11]), and `docs/liven.md`.

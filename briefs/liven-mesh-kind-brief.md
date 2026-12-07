<!-- tug-brief: f5535396 -->
# The mesh kind

**Purpose:** An individual's head is drawn from the front only, and nothing in Liven can be turned to any angle and still be the same thing. This piece adds the third kind of object, a mesh painted in tone steps, so a head can be built once and spun.

It is the seventh piece of `briefs/liven-engine-in-depth-brief.md`, cited here as the direction, and follows `briefs/liven-skeleton-and-forms-brief.md`.

---

## Purpose {#purpose}

The user, 2026-12-06: "I definitely want heads on individuals to be fully 3D objects I can spin to arbitrary angles and poses", and "We use the mesh for the skull, painted in tone steps". Earlier, 2026-12-05: "We must be able to turn heads smoothly at every angle."

---

## Evidence {#evidence}

**[F01] The flat head is one view.** — `notes/liven-method.md`, "Where the pieces do not join": the individual draws the front; its `turn` slides the features and past about 1 they hang off the skull, with nothing clipped and nothing foreshortened; squeezing the head by a scale "is a card turning, not a head". No side and no back of a head is drawn. **(read from the notes, which tested it)**

**[F02] A head built from discs and rings in formulas was refused.** — Round 3 of the depth mannequin: a disc for the skull, a face as a ring through twelve points, features shown by facing. The user: "The head and nose for these figures is *terrible*." **(read from the notes)**

**[F03] The approved head is measures on a skull.** — The flat individual's outline comes from a skull's landmarks (`head`, `head_w`, `forehead`, `temple`, `cheek`, `jaw_w`, `chin` and the rest), with a `head_shape` of five presets, a seed, a caricature and types; its eyes, brows, nose, mouth, ears, hair, glasses and beard are each approved from the front, and its expressions are fifteen moods with states for eyes, brows and mouth. The method's item 7 names the depths a front view never needed: the brow ridge, the nose's profile, the chin, the back of the skull. **(read from the notes)**

**[F04] A face's light is one shade.** — `notes/liven-method.md`, "Decisions the two days changed": no shade that is not the light's, and on a face the light's one shade is the swoop. `Shade` is the one rule of a color's deeper tones, a named `-shade` or a step in OKLab (`CLAUDE.md`). **(read from the notes and `CLAUDE.md`)**

**[F05] The painter has no surface.** — The direction's [F01]: no depth and no normal reaches a fragment, and a paint is a color, a gradient or an image. **(verified by reading)**

---

## Decisions {#decisions}

**[B01] A mesh is the engine's third kind.** The direction's [B02] and [B10]. A surface of triangles with a normal at each point, placed by a transform or a joint, drawn through the camera with the depth buffer settling what hides what.

**[B02] A mesh is painted in tone steps.** A fragment's tone is a step of how its surface is turned to the light: the role's color, its shade, and the third tone for what is far, by `Shade`'s rule and `docs/neomod.md`, "Light". No gradient across a surface and no line at its edge; the edge is the surface's own silhouette. On a face the step between lit and shade stands where the swoop was drawn ([F04]); the swoop's look is judged again on the mesh head, by the user's word of 2026-12-06, and `briefs/liven-face-swoop-brief.md` waits for it.

*Read at the mesh kind's step, 2026-12-07:* a mesh's step falls on the true terminator, `dot(n, l) = 1 − 2·lit`, while a `ball`'s split is a line on the picture `(lit − 0.5)` of its diameter from its center, which ignores the light's component along the line of sight. The two agree exactly only for a light square to the line of sight; under the panel light `[-1, 0, 0.3]` a mesh sphere's split stands 0.29 of its radius off the ball's. So the comparison of a lofted sphere with a ball is made under a light from `[-1, 0, 0]`, and the mesh's terminator is the true one.

*Owed by the egg's step:* `PainterCoverageTests` holds every kind to a movie the painters are compared on, which it finds in `Examples/` and `Looks/painter/`. The mesh's only such movie is the egg's look, written under `Tests/LivenKitTests/Fixtures/mesh/`, so until the egg lands the test names `mesh` and holds it out. The egg's step makes the test read the movies `Looks/looks.toml` names, so the egg is read, and takes `mesh` off the held-out list. The test's second assertion refuses a kind seen and held out, so the list cannot be left behind.

**[B03] A mesh is made from what a member writes, as rings.** A member states a form as cross-sections along an axis, each a ring of measures, and the engine lofts the surface between them. The axis may curve, so the same maker gives a skull, a neck, a nose's ridge and a lock of hair. A skull's landmarks ([F03]) are such measures, so a seed, a caricature and a type shape the mesh as they shape the flat outline, and every point on the surface has an address, along and around. Nothing is imported.

**[B04] Flat art is laid on a surface.** An eye, a brow, a mouth, a mole and a hairline are flat drawings, as approved ([F03]), given a place on the surface by its address. They follow the surface as it turns, narrow toward its edge, pass behind it and are hidden when they face away. An expression moves them as it does today.

**[B05] The engine piece is this arc; the head is the spike that follows.** This arc lands the kind, its paint and art on a surface, proved on a plain form. The head itself, Jobs first, is drawing, and is the spike `individual-in-depth` of `notes/liven-method.md`, "Next", items 6 to 8, whose test stands: at heading 0 the mesh draws Jobs as the flat rig does.

**[B06] The checks.** A lofted egg with two flat eyes and a mouth on it, turned through eight headings and tipped, under a side light: as fixed-pixel painter tests and as one look in Neomod. A turning mesh cuts no new triangle, read from `PaintTiming`. The reading on the target movie goes into `spikes/engine-in-depth/README.md`. `./check-looks` with 0 differing among the existing looks.

**[B07] Hair is a cap, locks and marks.** The user, 2026-12-06: "if we were to model every single hair that would overwhelm the design that we're looking to produce. So we need some kind of detail in hair and maybe that needs some kind of special handling. There cannot be simple flat planes... We need something in between." Proposed and agreed the same day:

- *A cap:* the hair's mass as a mesh that stands off the skull, lofted from the skull's own rings, so no scalp shows from any angle and the hairline is a line on the skull's surface.
- *Locks:* a few dozen solid clumps, each a tapered form lofted along a curve that starts at an address on the scalp, painted in the hair's tones. The locks are the detail: they break the silhouette, part, curl and lie over the brow, and their count, length, curve and spread are what a hairdo is. A seed varies them.
- *Marks:* strand lines and the shine as flat art on the cap and the locks, left out by size as `shed_below` leaves things out.

A hairdo is a recipe of the three, and the thirteen approved hairdos become thirteen recipes; a beard is the same on the jaw, and stubble is a tone on a region of the skull. This arc lands what the recipes need of the engine, a form lofted along a curve from an address on a surface ([B03]), proved by a few locks on the egg of [B06]. The recipes are drawn in the spike.

---

## Open Questions {#open-questions}

- **Whether rings can make a nose, an ear and a jaw.** A loft suits a skull, a neck and a nose's ridge. An ear and the undercut of a jaw may want a second form joined on, or a ring that is not convex. The spike's first head settles what [B03] must grow.
- **How fine flat art must be cut to follow a surface.** Art laid on a curve is bent at its triangles' corners, so it must be cut finer than on a plane. The first eye on the egg gives the figure. *Settled in the work:* art is cut on a uniform grid of each of its triangles, every edge no longer than a quarter of the surface's own grid step where it lies (`SurfaceArt.edgeShare` = 0.25). At the surface's own step an eye at heading 70 lost 3 of its 96 pixels; at a quarter it loses only what rasterizing its rim loses, the same as at a sixteenth (`spikes/engine-in-depth/README.md`, "The mesh kind").
- **Whether the step's edge needs its own smoothing.** Multisampling smooths a silhouette and not a step worked in the fragment. A step taken across one pixel's width should serve; it wants a look. *Settled in the work:* no smoothing of its own. The step is worked once a sample of the supersampled picture and the reduce smooths it as it smooths a silhouette; the egg's terminator in the look `mesh-egg`, read at 2×, is one clean line, so the hard step is kept and no `fwidth` softening is added.
- **Whether a lock sways.** A lock's curve could follow the head's motion a moment late. Left until the recipes are drawn.

---

## Non-goals {#non-goals}

- **Importing a modelled mesh.** The direction's non-goals.
- **A textured or smoothly shaded surface.** [B02].
- **Sculpting in the app.** A mesh is written, as everything in a member is.
- **The head itself.** [B05].

---

## Exit {#exit}

**An arc.** Its first steps, in order: a mesh in the engine and its place in a plan; the tone step in the fragment shader, from the light and `Shade`; the loft from rings, read from a member's file; flat art on a surface by its address; the egg, its tests, its look and the reading. Then the spike.

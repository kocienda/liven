<!-- tug-brief: 658f948a -->
# Light on a surface in depth: tone steps, a shine, patterns and a raking shadow

**Purpose:** A mesh is painted in exactly two tones with nothing on its surface but art laid by hand, and a style's shadow can only fall straight down. This brief gives a surface more to say for itself, cheaply and with nothing re-architected, and it settles the demo reel every arc of this run ends on.

---

## Purpose {#purpose}

After the cycle "Engine in depth" landed, the user asked what the engine cannot do that a typical 3D engine can, and which gaps close cheaply:

> I don't want to re-architect anything. Just wondering if there are some relatively simple additions that we can make, to improve the quality of the animations that we're able to make, and really push on this interesting 2D+3D mix that we've established.

Two of the gaps the user named are this brief's: "textures and materials", and "extending the lighting model to more than two tone levels. What would be a decent level? 16, 64, something like that?" The sketch that followed cut the work into five arcs, of which this is the first and the smallest: Light.

The user also set a condition on all five:

> So far over the last day or so, we've been making these large changes to the engine, and I've been sort of left in the dark about the changes and the progress that we've been making. So I don't want to do that again. In these upcoming changes I want to see, much more clearly what we're doing, what we're changing and seeing the benefits that hopefully we're bringing.

So each arc ends on a demo reel that shows its features before and after. This brief is the first to need one, and it settles what a reel is for the four that follow.

---

## Evidence {#evidence}

**[F01] A surface's whole lighting is one comparison.** `surface_fragment` in `Sources/LivenEngine/Shaders.swift` returns `row.color` where the normal's dot with the light is past `row.threshold`, and `row.shade` otherwise; an untoned surface returns `row.color`. There is no third color, no blend and no highlight. **(verified)**

**[F02] The row a surface is painted by has room for two colors only.** `SurfaceRow` (shader) and `PaintSurfaceRow` (Swift, same file) are 192 bytes: two matrices, the light, `color`, `shade`, `threshold`, two depth numbers and `flags` (toned, flat, art). `SurfacePaint` in `Sources/LivenEngine/SurfaceMesh.swift` is its public-side twin, filled in `Scene.meshOps` (`Sources/LivenKit/Meshes.swift`) and turned into a row in `Sources/LivenEngine/PaintPicture.swift` near line 491. More tones, a shine or a pattern each need fields in all three. **(verified)**

**[F03] A surface's vertex carries no address.** `SurfaceMesh.vertexStride` is 24 bytes: a position and a normal. A loft knows each vertex's address, `(along, around)`, when it builds its grid (`Sources/LivenEngine/Loft.swift`, `SurfaceAddress`), but does not keep it on the vertex, so the shader cannot draw anything by where on the surface a fragment is. **(verified for the stride and the address type; that the loft's grid gives each vertex its address directly was read from the loft's shape, not traced line by line)**

**[F04] The rule for deeper tones already exists and stops at four.** `Shade.of(_:depth:style:)` in `Sources/LivenKit/Shade.swift` gives a color `depth` tones deep: the role's named `-shade` at 1, and each tone past it L, a and b times `Shade.step` (0.83) in OKLab. `Shade.deepest` is 4. A color and its four deeper tones are five tones, from a rule the palette is already fitted to. **(verified)**

**[F05] A mesh's shade is fixed when the movie is read, and reaches the painter as one fill.** `MeshShape` holds `tones: FormTones` (a shade, and a `far` tone a step deeper past a distance, `FormTones.farDepth` 1.25) and `lit`, which sets the threshold as `1 - 2 * lit`. `Scene.meshOps` takes the shade from the drawn form's fill, or from the frame's tint where it has one, and the color from the paint at the frame. A mesh's `frame` takes `color`, `opacity` and `z` (`Scene.meshFrameKeys`), so its color can move by formula while its shade today does not follow it. **(verified by reading; how a `distance` pull and a frame's tint reach each of the two colors was not traced, and the arc must trace it before adding more)**

**[F06] Neomod, the house manner, rules against what the user asked for, by name.** `docs/neomod.md`: "A body has two tones, a lit enamel and a shade one step darker with a hard edge between"; "A figure in depth has three tones", the third being a far limb's, by distance and not by facing; and "Three is the most: nothing is shaded four deep." An earlier answer in this conversation, and the note written from it, said Neomod's three tones were shade, color and shine. That was wrong, and it is corrected in `notes/liven-method.md`. **(verified)**

**[F07] Neomod's shine is a drawn mark, not a highlight.** Rule 5: "One shine: a pair of diagonal bands at the upper left, in a tint of the surface", the role's `<role>-shine`, never white, on one blank glossy surface. In a scene, "The shine answers the light", and its strength is one amount, the light's `shine` (`SceneLight.shine`, default 0.5, which Bingo reads as `light_shine`). On a mesh a shine can be laid today as art at an address, but it stays where it was laid when the mesh turns, so it does not answer the light. **(verified)**

**[F08] A raking shadow is one missing key.** `Style.Shadow` (`Sources/LivenKit/Style.swift`) reads `dy`, `blur` and `alpha` and refuses any other key. `PaintShadow` already has `dx`, and the painter's hard-shadow path already adds it (`cast.offset = shift + SIMD2(Float(shadow.dx), Float(shadow.dy))`, `PaintPicture.swift` near line 478). The one place a style's shadow is made, `Sources/LivenKit/GPU/ScenePlan.swift` near line 596, passes `dx: 0`. `StyleText.swift` prints the three keys, and `Styling.swift` in LivenAppCore offers `dy` as the Style section's "Offset". `docs/neomod.md` lists "A shadow falls straight down" among the engine's known gaps. **(verified for the hard shadow; that a blurred, layered shadow also honors `dx` was not checked)**

**[F09] `ball`, `block` and `limb` are not surfaces.** Each is drawn as the flat outline the camera sees, with its shade a second flat shape split away from the light (`Sources/LivenKit/Forms3.swift`). Nothing in this brief's shader work reaches them. **(verified)**

**[F10] There is ground to build a reel on.** `Tests/LivenKitTests/Fixtures/mesh/props/egg.toml` is a lofted egg with eyes, a mouth and three locks, already a look (`mesh-egg`); `Examples/props/room.toml` is the box set. `.gitignore` ignores `*.png` and `*.mov` everywhere and nothing for `*.mp4`. A movie can place a picture file as a shape. A style is one a movie, so two shadows cannot stand in one movie. **(verified)**

---

## Decisions {#decisions}

**[B01] A mesh takes `tones`, a whole number from 2 to 5, and 2 is the default.** Tone 0 is its color and tone k is its color k tones deep by `Shade`, scaled by the light's `amount` as its shade is today, so tone 1 is exactly today's shade and a mesh that writes no `tones` draws as it does now. Five is the cap because `Shade.deepest` is 4 [F04], and because past about five steps the eye reads smooth shading with banding flaws. This answers the user's "16, 64": no. The edge between color and tone 1 stays where `lit` puts it, and the further edges are spread evenly across the facing from there to the side turned fully from the light, so adding tones deepens the far side and never moves the lit one.

**[B02] `smooth = true` is a separate switch, and it blends between the tones the mesh has.** It is the continuous ramp, for a movie that wants one, and is off by default. It is a switch and not a large `tones` because a 64-step ramp is a smooth one with flaws.

**[B03] The engine offers more tones; Neomod's rule of two stays as written.** [F06] is a rule of the manner, settled on a spike, and this arc does not rewrite it. The reel shows a Neomod figure at two, three and five tones and smooth, side by side, and whether Neomod's rule changes is the user's call on seeing it. Until then `docs/neomod.md` says the engine can and the manner does not.

**[B04] A mesh takes `shine`, off by default: one stepped cap where the surface most faces the light.** It is painted in the color's `-shine` role where the style names one, and otherwise in the color tinted toward `cream`, at the strength the light's `shine` gives, with `shine` on the mesh a number from 0 to 1 for the cap's width. It is a cap about the light's direction and not a specular highlight about the eye, so it is stable under a moving camera and answers a moving light [F07]. It is one cap and not Neomod's pair of bands; see Open Questions.

**[B05] A mesh takes `pattern`, a second color laid by the surface's address.** Three kinds: `stripes` running along the axis, `bands` ringing it, and `checks`, each with a `count` and a `color`, and a `turn` that slides it round. The pattern's color takes the same tone steps as the mesh's own, by the same rule, so a striped mesh is shaded as one body. This needs each vertex to carry its address [F03], so the vertex grows from 24 to 32 bytes; art lifted onto a surface takes no pattern and writes zeros there. This is the cheap core of "textures": drawn by rule, crisp at every size, and in the manner.

**[B06] A material is these keys together, and nothing more is built for it.** Matte is no `shine`; gloss is a `shine`; the finish of a metal or an enamel is a `tones` count, a cap's width and a color. A cast member that wants named materials writes them as params. No material type, table or file is added.

**[B07] Every tone goes through what the color and the shade go through today.** A `frame.color` formula, a `distance` pull toward the sky, a lamp's tint, the far tone and opacity each reach every tone of the ramp, the shine and the pattern's ramp alike. Where the color moves by formula the deeper tones are worked out from it in that frame, which also mends [F05]'s shade that does not follow. Toned art on a mesh steps where its mesh steps, in its own color's tones.

**[B08] A style's `[shadow]` takes `dx`, 0 by default, scaled as `dy` is.** Positive is to the right. `liven style` prints it, and the app's Style section offers it beside Offset. No carried style is changed: Neomod's look keeps its shadow straight down, which its doc states as the look's own, and the doc's known gap is rewritten to say the engine now has the key.

**[B09] No picture that exists changes.** Every key here is absent from every movie, cast member and style in the tree, and absent means today's picture. `./check-looks` passes with no reference redrawn, except for looks this arc adds.

**[B10] A reel is one Liven movie an arc, in `reels/`, and this is the format for all five arcs.**
- `reels/<arc>.liven`, here `reels/light.liven`, at 1920 by 1080, with its cast in `reels/props/`, shared by the reels so the five read as one film that gets better.
- One passage a feature. Each passage shows the same scene twice, side by side, **Before** on the left and **After** on the right, with a label under each half and the feature's name and its keys as a title over both. Before is the scene with the new keys left out and After the same scene with them written, both drawn by the same build, which is an honest before because of [B09].
- A feature that moves is shown moving: a mesh turns, a light swings.
- Where one movie cannot hold both halves, as with a style's key [F10], each half is a small movie of its own, drawn as a still and placed in the reel as a picture.
- `Scripts/make-reel.sh <arc>` draws any such stills, renders the reel to `reels/out/<arc>.mp4` in H.264 and writes `reels/out/<arc>.png`, one sheet with a frame from each passage, always in the main checkout's `reels/out/`, even when run from an arc's worktree, so the reel is still there after the join removes the worktree. `reels/out/` is ignored. `just reel <arc>` runs it.
- One frame of each reel is a look in `Looks/looks.toml`, so a reel keeps drawing as the engine changes.
- The arc's last act is to run the script, and its report ends on the two paths and one sentence a passage saying what to look at.

**[B11] The Light reel has four passages, on a copy of the egg and the box set.** Tones: the egg turning under a fixed light at two tones, then three, five and smooth. Shine: the egg with no shine, with the cap, and with the manner's pair of bands laid by hand, as the light swings, which is the picture [B04]'s open question is answered on. Patterns: a plain lofted body beside the same in stripes, bands and checks, turning. Raking shadow: a row of the built-in cast on a panel with the shadow straight down beside the same with a `dx`, as stills. The egg is copied from the fixture and the room from the example [F10]; no test fixture is read by a reel.

---

## Open Questions {#open-questions}

- **Does a single cap read as Neomod's shine on a turning surface, or must it be the pair of bands?** Prose cannot settle it and the reel's second passage is drawn to. If the cap is wrong, the pair of bands is a second form of the same key, drawn across the cap in the shader, and is a small addition; if it is right, rule 5 gains a sentence on a surface in depth. Either way the user decides on the reel, and nothing in `docs/neomod.md`'s rules changes before that.
- **Does a blurred, layered shadow honor `dx`?** [F08] verified only the hard path. Reading the layer path settles it; if it does not, the arc carries `dx` through it, since Tooled's and the Shorts' shadows are blurred.

---

## Non-goals {#non-goals}

- **Tones on `ball`, `block` and `limb`.** They are flat outlines with a drawn shade [F09], not surfaces, and giving them a ramp is a different piece of work: either their shade drawn as several shapes, or each made a surface. A ball that wants tone steps today is a lofted mesh.
- **A scene-wide or style-wide default for `tones`.** One key on a mesh is the whole of it. A member that wants every mesh alike writes a param.
- **Image textures.** A picture mapped onto a mesh needs a sampler in the surface pipeline and a rule for how a picture meets the manner. It waits until patterns have shown what they do not cover.
- **PBR, normal maps, reflections and a highlight about the eye.** Each fights the flat-enamel look, and none is a small addition.
- **Glow.** It is the next arc's, Lens.
- **Changing Neomod's look or its rules.** Its shadow stays straight down and its bodies stay in two tones until the user says otherwise on the reel [B03], [B08].
- **A shadow that follows a thing's size.** `docs/neomod.md` lists it as a separate gap, and it is a row in a style's `[drawing]` table, not an offset.

---

## Exit {#exit}

**An arc, `liven-depth-light`.** Its work in the order it would land:

1. The engine: the surface's row and `SurfacePaint` carry a ramp of up to five tones, a smooth switch, a shine and a pattern with its own ramp; the vertex carries its address; `surface_fragment` draws them. Held by `LivenEngineTests` and by `./check-looks` unchanged [B09].
2. The movie language: `tones`, `smooth`, `shine` and `pattern` on a `mesh`, read with their refusals, each tone worked out by `Shade` and carried through the frame's color, pull, tint and far tone [B07]; the keys in `liven shapes` and the inspector's fields for a mesh.
3. `dx` on a style's `[shadow]`, through the plan, `liven style` and the app's Style section, with the layered path checked [B08].
4. The reel: `reels/light.liven`, its cast, `Scripts/make-reel.sh`, the `just reel` recipe, the ignore entry and its look [B10], [B11].
5. The documents: `docs/liven.md` on a mesh's new keys and a style's `dx`; `docs/neomod.md`'s known gap rewritten and a note that the engine offers more tones than the manner uses, with its style folder's `manner.md` kept equal; `CLAUDE.md`'s layout.

It ends by rendering the reel and reporting where it is and what to look at in each passage. The user's answer to the open question on the shine, and to whether Neomod keeps two tones, comes after watching it.

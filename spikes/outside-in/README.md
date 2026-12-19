# Outside in

This folder is not a spike of the kind `spikes/README.md` describes, and has no `spike.toml`: it asks whether a method works, not how something should look. This file tracks it: what it aims at, what has been decided, where each step stands, what each step found, and what is next. Opened 2026-12-17.

## The aim

Go from photographs to a workable, controllable Liven model of a creature or a thing: its surface right first, its params with meanings, and its inside (joints, carriers, creases) added afterward to drive it.

The method under test has three parts:

1. **A prior.** A template for each kind of thing, a surface that is already nearly right, taken from open data.
2. **A fit.** A solver moves the template's params until its drawing matches the photographs, driven by a measured error and not by a session looking.
3. **A rig.** The inside is added once the surface is right, as the least machinery that drives the motions seen.

## Decisions

| Date | Decision | Whose |
|---|---|---|
| 2026-12-17 | No dependency on Google's GNM, and no Apache-licensed dependency. A public technique may be learned from and built again. | the user |
| 2026-12-17 | Build from the outside in: the surface first, the inside afterward. Inner facts that are real constraints (an eyeball is a sphere, a jaw has a pivot, a limb's bones keep their lengths) are kept as constraints on the fit. | the user |
| 2026-12-17 | One-photo networks (image to mesh, depth from one photo) are set aside: what they give is soft, and a soft form can be made without them. | the user |
| 2026-12-17 | An image Kagi serves may be used in measure mode, whatever site it came from. | the user |
| 2026-12-17 | Python would be allowed in a tool outside Liven if a library were good enough to earn it. None has yet. | the user |
| 2026-12-17 | The prior comes from open 3D data whose license allows it: public domain or CC0 first. | proposed; MakeHuman's assets are the first that passed |
| 2026-12-17 | Steps 3a to 3c are a path set aside. Fitting a borrowed realistic face mesh to particular photographs is face-specific, matches a photo, and gives MakeHuman's sliders in place of Liven's own params. | the user's |
| 2026-12-17 | The target is a lively, specific caricature in the Neomod manner, based on real life: measure the real proportions first, then exaggerate what differs from the norm. It must work for a dog, a cat, any animal and an object as it does for a person. | the user's |
| 2026-12-17 | No picture is shown to the user until a blind critic, shown the pictures alone, has given its answer. A fit's pixel error is the solver's tool and never a result. | settled after 3c |
| 2026-12-18 | The decision against one-photo networks is reopened as a trial. An image-to-3D model is tried as an outside tool for looking and measuring, never as a dependency of Liven: it gives depth, which outlines do not, and step 3c failed for want of it. It is reached through `collage shape`, which runs a command of the user's own choosing; the first to try is TRELLIS.2 through `mlx-spatial`, both MIT. Apple's FLiTo was ruled out: its model license is for research alone. | the user |
| 2026-12-18 | The caricature is reached from real life: push toward a naturalistic result first, then re-parameterize and push the rig toward the caricature. | the user |
| 2026-12-17 | The mesh stays the model. A kind is the mesh's own surface with params that deform it, never a separate model of blocks set from it: the tube dog of step 7d "ain't it", since none of the mesh's richness reaches it. Next is to simplify that surface in the Neomod manner, then rig it from the outside in for blinks, sneers and mouth movements, as was begun with the skull. | the user |

## Where it stands

| Step | State | Result |
|---|---|---|
| 1. Recover a known setting from the model's own pictures | done | Works with cameras known; with cameras unknown it needs a feature inside the outline |
| 2. Fit a rigid thing to a real photograph | done, one photo | A chess pawn to 0.66 px rms; a solid in views the photo did not show |
| 2b. Perspective camera; a second photo of the same thing | camera done in 3c; a second photo of the pawn not started | Each view has a perspective camera of its own with its lens fitted |
| 3a. Survey the open 3D sources | MakeHuman done; the rest not started | MakeHuman's license read and its data in hand |
| 3b. Bring one template into Liven and draw it | done for MakeHuman's head | Reads as a head from every view; its sliders and expressions work |
| 3c. Fit a template's params to photographs of a head | set aside | Large form to 1.6 px rms and the result rejected: cheeks puffed and jaw wide, since nothing held the surface inside the outline and no prior held the sliders |
| 3d. Hold the surface inside the outline | dropped with 3c | |
| 4. Rig a fitted surface | not started | |
| 5. A second kind of thing (an animal) | not started | |
| 6. A kind, a norm, a measurement and an exaggeration, on something that is not a human face | folded into what follows step 7: the kind and the norm are to be made from meshes | |
| 7. An image-to-3D model tried as a source of depth | done; the user judged TRELLIS.2 promising | TRELLIS.2's dog and head are clean and specific from every side; its jar is torn where the jar is painted |
| 7a. Tune the model: route and seeds | done | The `1024` route sharpens small features and moves no large form; three seeds agree to 0.5% of the body's length in the photograph's plane and differ by up to 20% in width |
| 7b. Several photographs of dachshunds | done, four meshes of four dogs | Side and three-quarter views agree on trunk, chest and legs to about 1%; a foreshortened view gives a body a third too short |
| 7c. A mesh drawn in Liven | done; passed the blind critic | Remade as 18,000 quads and read as a cage, it draws lit in 5 s and reads as a dachshund from three views |
| 7d. A kind of eight params set from the mesh in 3D | fit works; the result failed the blind critic | The fit runs in 30 s through `liven measure --section`, but a kind whose blocks were guessed reads as a generic leggy dog |

## The survey of sources (step 3a)

What is claimed, from web searches on 2026-12-17. Nothing here has been downloaded or had its license file read. Each row is to be settled by reading the license text itself, fetching one sample into `scratch/outside-in/sources/<name>/`, and writing down what the data is: its format, its size, its topology, and what params or parts it carries.

| Source | Claimed license | What it would give | To settle |
|---|---|---|---|
| MakeHuman assets | **Settled: CC0**, read from `LICENSE.md` and each target's own header | One human mesh, head and body, and 1,280 sliders with meanings | Settled; see "MakeHuman" under Findings. The community's separate asset packs are licensed pack by pack and were not looked at |
| Smithsonian Open Access 3D | CC0, about 2,200 models at launch, OBJ and glTF | Dense real scans: sculpture, specimens, objects | Whether it has busts and animal specimens worth fitting to; the download path; mesh sizes |
| Objaverse | Per object: about 3,500 CC0, 721,000 CC-BY, the rest non-commercial or share-alike | A large pool of objects and creatures | How the CC0 subset is listed and fetched; its quality; the report that some objects were gathered against a NoAI tag |
| Grab3D | Says CC0; 19 rigged four-legged animals | Animal templates with skeletons | Who made the models and whether the CC0 claim holds; formats |
| BlendSwap | Per upload, some CC0 | Single animal and bird meshes | Per-model license and quality; `.blend` files need converting |
| MorphoSource | Per record; many non-commercial | Skull and specimen scans | Whether a CC0 filter exists and what it leaves |
| FLAME 2023 Open | CC-BY-4.0 with a use restriction | A scan-learned head model | Set aside unless attribution terms become acceptable |
| ICT-FaceKit | Not confirmed | A morphable face model | Its license file |

### Where each source is

Addresses and what was learned of each on 2026-12-17, so none has to be found again. Only MakeHuman has been opened; the rest is from search results and each site's own claims.

| Source | Address | Notes |
|---|---|---|
| MakeHuman | `https://github.com/makehumancommunity/makehuman`; license page `https://static.makehumancommunity.org/about/license.html`; asset packs `https://static.makehumancommunity.org/assets/assetpacks.html` | Settled. The assets are in the repository's `makehuman/data/`. The asset packs are a separate download, licensed pack by pack: some CC0, some animal target packs CC-BY. MPFB2, its Blender successor, is `https://github.com/makehumancommunity/mpfb2`. |
| Smithsonian Open Access 3D | `https://www.si.edu/openaccess`; the 3D viewer and downloads at `https://3d.si.edu` | CC0 where a model is marked so. About 2,200 models at the 2020 launch: sculpture, natural history specimens, objects. OBJ and glTF. Also mirrored on Sketchfab. Its image host `ids.si.edu` bars agents it does not name in `robots.txt`, which `collage` reported; whether the 3D downloads are barred the same way is not known. |
| Objaverse | `https://huggingface.co/datasets/allenai/objaverse`; `https://objaverse.allenai.org` | About 800,000 objects gathered from Sketchfab, each with its own license in the metadata: about 3,500 CC0, 721,000 CC-BY, 25,000 CC-BY-NC, 52,000 CC-BY-NC-SA, 16,000 CC-BY-SA. The whole is ODC-By. A 2023 report said some objects carried Sketchfab's NoAI tag. Objaverse-XL (`https://huggingface.co/datasets/allenai/objaverse-xl`) is larger, behind a form, with no license counts found. |
| Grab3D | `https://grab3d.com` | Says its models are CC0, among them 19 rigged four-legged animals (horses, dogs, cats, wildlife) with walk, run and idle clips. Who made them and whether the claim holds is not checked. |
| BlendSwap | `https://blendswap.com/3d/animals`, `https://blendswap.com/3d/birds` | About 1,000 animal models and 136 birds, licensed per upload, some CC0, some rigged. Blender files, which need converting. |
| MorphoSource | `https://www.morphosource.org` | CT and surface scans of specimens, skulls above all. Licensed per record; a Harvard primate set is CC BY-NC. Whether it can be filtered to CC0 is not known. |
| FLAME 2023 Open | `https://flame.is.tue.mpg.de`; license at `https://flame.is.tue.mpg.de/modellicense.html` | A head model learned from scans, CC-BY-4.0 with a term barring one use. Earlier versions are non-commercial. Set aside. |
| ICT-FaceKit | `https://github.com/ICT-VGL/ICT-FaceKit`; `https://vgl.ict.usc.edu/Data/ICTFaceModel` | A face model of 100 identity shapes and 53 expressions from about 200 subjects. Its license was not confirmed; USC sells a higher-resolution one. |
| Google GNM | `https://github.com/google/GNM` | Apache 2.0 by secondary reports. Ruled out by the user. |

Set aside with the one-photo networks: TripoSR (`https://huggingface.co/stabilityai/TripoSR`, MIT), MiDaS (MIT by a secondary source), Depth Anything V2 (Small is Apache 2.0, the larger sizes non-commercial).

## The tools

All Swift, each one file, built with `swiftc -O <file> -o .build/fit/<name>`. Trials, photographs and pictures are in the ignored `scratch/outside-in/`.

| Tool | What it does |
|---|---|
| `tools/fit.swift` | Recovers a movie's params from pictures. The movie is a template with `{{name}}` holes; each trial is drawn by `liven still --no-ground`, read as numbers (the outline's reach along rays, its left and right edge on rows, the box of a named inside color, the middle of a `--mark` color) and moved by Levenberg-Marquardt. A `--cell-param` is a value per view, all views stepped in one draw. `--make` runs a command before each trial, which writes the member the trial draws; `--per-cell` draws each view as a still of its own, so each has its own camera; `--clip` and `--skip-rays` leave out what the model does not hold. |
| `tools/mask.swift` | Lifts a photograph's subject off its background with Vision's `VNGenerateForegroundInstanceMaskRequest`, and prints the 24 rows where its outline turns most, a first guess at a turned thing's rings. |
| `tools/face.swift` | Prints what Vision's `VNDetectFaceLandmarksRequest` says of a photograph's faces and draws its points on the photo. |
| `tools/obj2cage.swift` | Writes part of an OBJ mesh as a cast member whose meshes are cages: the groups named, above a height, with MakeHuman targets added at the weights given, in a fixed frame (`--frame`) or scaled to 240 tall. A `--pair` is a slider with two ends, `--flat` paints with no light, and a `--mark` is a patch of faces in a color of its own. |
| `tools/target.swift` | Makes the picture a head is fitted to from a front view and a profile: each view's subject by Vision's mask, set by its face's box, and on the front view the eyes and lips painted as marks. Also writes the photographs laid out the same way. |
| `tools/overlay.swift` | Draws the outline of one picture's coverage over another, a fitted model's on its photographs. |
| `tools/mesh.swift` | Reads a dense triangle mesh as an image-to-3D model writes one. `stats` counts it and its edges not on two faces; `profile` cuts it into slabs along its length; `compare` brings one mesh onto another by a turn, a scale and a move and prints how far they stand apart, part by part; `remesh` remakes it as quads on a grid, closed, every edge on two faces, a sheet with no inside thickened into a slab, so `obj2cage` can write it as a cage. |
| `tools/facefit.swift` | A real person as a setting of MakeHuman's head, from many photographs. `table` joins several people's landmark maps into one; `read` runs Vision on folders of pictures; `fit` finds a camera a photograph and the sliders; `profile` betters the nose from side views' outlines; `show` draws the check sheet. `mesh` fits the sliders to a dense mesh in 3D (step 9d). `check` runs the fit's three checks of itself, a held-out view, several seeded starts and a sweep of each slider, and exits 1 where one fails (step 9f). It does not yet pass its test on drawn people, and by its own checks no measure of any person is yet trusted. `cloud` writes a member's true skin as a dense cloud of points, turned and sized by chance, a perfect mesh to test the fit on; `check` takes `--yardstick` for each measure's mark, reads all 20 measures by three routes (the sliders, the skin wrapped from them, the skin wrapped from the plain man) and has a `truth` stage that lays the true head on each mesh (step 9g). |
| `tools/atlas.swift` | A part's atlas on MakeHuman's mesh, today the nose's. `make` chooses the region, the named places and the lines from the plain man's skin and the part's sliders, by rule; `draw` marks them on a head Liven draws at a turn, with `--wire` and `--numbers` for reading the mesh; `measure` prints the measures for each person named; `yardstick` writes each measure's plain value, spread, range and mark, the measures that carry a likeness and the main axes, from the sampled population (step 9g). `targets` writes the part's targets, about a dozen noses as surfaces, with the mark the exam holds a model to, and with `--members` each target as a cast member and a sheet of them all (step 9h). `motions` writes the part's motion fields, one for each of MakeHuman's expression units that moves the region, with each field's reading and mark, and with `--sheet` a sheet of them (step 9i). The atlas it wrote is `nose/nose.atlas`, the yardstick `nose/nose.yardstick`, the targets `nose/targets/` and the fields `nose/motions/`. |
| `tools/exam.swift` | The exam: scores a part of a cast member against a target. `score <member.toml> <target.points>` reads the member's surface as Liven draws it, through `liven measure --points`, lays it on the target by the places both name (a turn, one scale and a move), and prints the mean and largest distance between the two surfaces over the target's region in mm and each of the 20 measures on both; it exits 1 over the mark and 2 where it cannot lay the member. It knows nothing of MakeHuman or of how the member's surface is laid out. `--places` gives the places a member does not name yet; `nose/maquette.places` is the maquette's (step 9h). `motion <member.toml> <field.points> --param <name>` scores one muscle: the member read at rest and with the param at its end, its move set against the field's at every point of the region, exit 1 over the field's mark or outside a ruling of `nose/nose.rulings`, the photographs' numbers for the motion's size (step 9i). |
| `tools/kindfit.swift` | Sets a kind's params from a mesh in 3D. Both are cast members in one space, cut by the same planes with `liven measure --section`, so the kind's surface is the engine's own; a pattern search lessens how far the cuts stand apart. |
| `dog/props/dog-kind.toml` | A dog as a kind: a trunk, neck, head, muzzle, ears, legs and tail, each one loft, with eight named params. The first try, which failed its gate. |
| `head/make-head.sh`, `head/sliders.txt`, `head/fit-head.sh` | MakeHuman's head written at slider weights, flat with marks for the fitter or lit; the 26 sliders a head is fitted by; and the fit itself over `head/head-cell.liven.template`. |

Where each kind of tool belongs:

- **Finding and fetching** photographs and 3D data, with each one's source and license recorded, is `collage`'s work, in its own repository.
- **Fitting** and reading photographs is here until it is proved, and then an arc.
- **Reading a mesh into a Liven member** is the engine's, beside `SVGImport`, and is an arc.

## Findings

### Step 1: recovery

The subject is the morph head of `Tests/LivenKitTests/Fixtures/cage-morph/`, set to `bulge` 0.7, `pinch` 0.4, `swing` 0.6 and drawn from five ways (`recovery/views.liven.template`).

| Trial | Unknowns | Read from | Result |
|---|---|---|---|
| Cameras known | 3 shape | outlines | All three to three decimals. 0.008 px rms, 37 draws, 39 s. |
| Cameras unknown | 3 shape, 30 pose | outlines | Wrong. Shape near (0.78, 0.60, 0.60), several poses at wrong angles. |
| Cameras unknown | 3 shape, 30 pose | outlines and the hole's box | Yaw within 2 degrees, place and size within a px, 0.25 px rms. The two views that do not show the hole kept wrong pitch and roll, and `bulge` came out 0.79. |

- With the cameras known, outlines alone fix the shape.
- Outlines alone do not fix a camera on a subject that is nearly round. A feature seen inside the outline does, in the views that show it.
- A view with no such feature leaves its camera loose, and the looseness leaks into the shape.
- The poses were started within about 15 degrees of true. A start much farther off was not tried.

### Step 2: a rigid thing from one photograph

The subject is a chess pawn, one photograph fetched by `collage`. The model is `turned/props/turned.toml`, a loft of 24 rings whose places and widths are params, under an orthographic camera (`turned/pawn.liven.template`).

| Trial | Rings | Start | Result |
|---|---|---|---|
| 1 | evenly spaced | a plain cylinder | Stalled at 10 px rms. |
| 2 | evenly spaced | the photo's row widths | 1.7 px rms, worst 12 px. The pawn, with a wobbling outline. |
| 3 | at the rows where the outline turns most | the photo's widths there | 0.66 px rms, worst 3 px, on a pawn 440 px tall. 407 draws. Camera found 5.5 degrees above level. |

- Vision's mask is clean enough to fit to with no hand tracing.
- The start matters. A solver started from a shape with no likeness stalls; started from the photo's own measurements it converges.
- The parameterization matters more than the solver. Evenly spaced rings ring between sharp features; rings placed where the outline turns do not.
- The fitted model is a solid: drawn lit, tilted 35 degrees and tipped over, it holds its form in views the photo did not show.

### Vision on a head

Two photographs, a front view and a profile.

- Front: 87 points on the jaw's contour, eyes, brows, nose and lips, placed well.
- Profile: Vision finds the face and says yaw -90, but its points are a front face's pattern laid on the profile and are not to be trusted. The yaw it reports is coarse (0 and -90 on these two) and it gave no pitch.
- The mask of the profile is clean and holds the brow, nose, lips and chin in its outline. It also holds the neck and the collar, which a fit must cut off.

### MakeHuman

Cloned from `github.com/makehumancommunity/makehuman` into `scratch/outside-in/sources/makehuman/`, 2026-12-17.

- **License.** `LICENSE.md` says the source code is AGPL and the assets are CC0: the base mesh and proxies, targets and modifiers, textures, clothes, and poses and expressions. Each target file's header says it was released as CC0 in September 2020. Only the assets are used here; none of its code is read or run.
- **The mesh.** `data/3dobjs/base.obj`: 19,158 points and 18,486 faces, every face a quad. The group `body` is 13,378 faces; the rest are helpers (eyes, teeth, tongue, lashes, guides for clothes) and small cubes marking joints. It is about 17 units tall, a unit a decimeter. The head and neck above y 6.25 are 4,591 points.
- **The sliders.** 1,280 targets under `data/targets/`, each a text file of `index x y z` lines, an offset for each point it moves. By folder: nose 42, eyes 68, mouth 44, ears 44, head 27, cheek 16, chin 15, forehead 8, eyebrows 6, neck 16, expression 102 (34 units in three variants), and 348 of age, sex, weight and proportion under `macrodetails`. The bare base is not a person: a person is the base with macro targets added.
- **Drawn in Liven.** `tools/obj2cage.swift` writes the head as a cage member. It loaded with no refusal and draws lit, four views at 480 px, in 0.7 s. Drawn cold it reads as a human head from the front, three-quarters, profile and below. A longer nose with a stronger chin, an old woman, and a smile with one eye shut and a brow raised each drew as meant.
- **What it lacks, seen so far.** The eyes are blank balls with no iris, and there is no hair. The joints' cubes say where MakeHuman puts each joint, which is a start on the rig.

For a fit, no engine work is needed yet: the converter writes a member at any weights in a fraction of a second, so the fitter can call it for each trial. Moving the sliders in time, in the engine, needs a mesh this size as a cage with more than 16 moving shapes, which `SurfaceMorph.most` does not allow today.

### Step 3c: MakeHuman's head fitted to two views of one head

Each trial writes the head at its slider weights (`head/make-head.sh`, through `obj2cage`), draws it flat, gray with the right eye red, the left green and the lips blue, and reads the outline of both views and the three marks' middles on the front view. Run by `head/fit-head.sh`; trials and pictures are in `scratch/outside-in/fit3c/`.

**Recovery first.** The head at ten known slider weights and two known poses, fitted from a neutral start under an orthographic camera:

| Read from | Result |
|---|---|
| both outlines and the front view's three marks | 0.04 px rms, 214 draws, 51 s. Nine sliders within 0.04 of true and both cameras within a degree. The tenth, the jaw's drop, never moved: it shows only under the jaw, where the rays were skipped. |

At yaw 90 a profile's pitch and roll are one turn, and the fit gave a wrong pair with the right difference.

**The subject.** Two searches with `collage` found no front view and profile of one living person. The pair used is one photoreal sculpted head rendered from the front and in profile in a single image (`scratch/outside-in/photos/head-pair/09.jpg`), not made from MakeHuman. A photographed person is still to be tried.

| Run | Sliders | Cameras | Result |
|---|---|---|---|
| 1 | 10 | orthographic | Stalled at 3.9 px rms. The front outline 4.6 px: the subject's jaw is far wider than those ten sliders reach. |
| 2 | 21 | orthographic | 3.2 px. No better on the front outline. |
| 3 | 26, with the jaw's angle, the cheeks and the neck's width; the front view clipped above the shoulders | orthographic | 2.2 px, the front outline 1.7 px. The marks still 6 px off. |
| 4 | 26 | a lens fitted for each view | 2.3 px. No better, and the cause was a fault in the target: its lips were painted in a blue the fitter did not read as the mark, so the mark read as absent and was pulled to the cell's middle. |
| 5 | 26, the target mended | a lens fitted for each view | 1.3 px, every mark within 1.4 px. The profile's camera drifted to yaw -70 with a 45 mm lens. |
| 6 | 26 | yaw held within 8 degrees of its start | 1.2 px, worst 4.1 px. The profile's lens went to 33 mm and the head's depth to its limit: a near camera traded for a shallow head. |
| 7 | 26 | yaw held within 5 degrees, lens within 20 of 120 mm | **1.6 px rms: front outline 1.7 px over 120 rays, profile 1.8 px over 91 rays (worst 6.8 px), eyes 1.8 and 1.9 px off, lips 1.0 px.** 287 draws, 100 s. Two sliders at their limits (the chin narrow, the jaw's angle wide). |

Run 7 is the result kept: `scratch/outside-in/fit3c/real/show/sheet.png` is the two views with its outline on them, the head lit from the two fitted cameras and from a view neither shows, and the template before the fit.

- **The method holds for large form.** From a generic head and two views, with no hand tracing and nothing looked at by a session, the fit gave a head whose outline lies within 2 px of both views on a head 200 to 280 px tall, in under two minutes.
- **The sliders must reach the subject.** Ten were not enough for this jaw; the fit stalls where no slider moves what is wrong. The overlay shows where, and a slider was found for each place.
- **What the model does not hold must be cut off the same way in both.** Shoulders and neck are cut differently in a photograph and in the template; a clip box or skipped rays removed them.
- **A profile's outline does not fix its camera.** With nothing read inside it, its yaw and its lens trade against the head's depth and the fit takes whichever is cheapest. A mark seen in profile (the eye, the ear, the lips' corner) would hold it; Vision's points are not trustworthy there, so it needs another reader. Until then the camera is held by bounds.
- **The surface inside the outline is not held by anything.** Lit, the fitted head has the subject's proportions and none of its likeness: heavy cheeks and a wide jaw that were pushed out to meet the outline, with nothing saying how the surface runs between the outline and the three marks. This is the gap to close next.
- **A fault in a target is silent.** A mark that reads as absent is a zero the solver pulls toward. The fitter should refuse a mark it cannot find in the target.
- A `lens` per view is the whole of a perspective camera for a centered subject, since a bare `[camera]` stands where the frame fills the picture at any lens. The front view fitted at about 125 mm.

### Why one photograph is not enough, and what fills the gap

One photograph does not fix a shape in depth. Every system that makes a face from one photo fills the gap with a prior learned from many 3D examples. Steps 1 and 2 had no prior but the model's own params, which is why the pawn worked (a turned thing is fixed by its outline) and a head would not. The prior this work will use is a template from open data, fitted by the solver above.

### Step 7: an image-to-3D model as a source of depth (first trial, 2026-12-17)

`collage shape <picture> --out <dir>` cuts the subject out with Vision, runs a model named in a `[shape]` config, and draws the mesh from five ways as `views.png`. The trial's config is `scratch/outside-in/shape/.collage.toml`.

- **TRELLIS.2 through `mlx-spatial`** (both MIT) is installed in `/u/src/mlx-spatial` with its weights, Meta's gated DINOv3 encoder and one decoder from `microsoft/TRELLIS-image-large` (`ckpts/ss_dec_conv3d_16l8_fp16`), which the shape script needs and the download command does not fetch. Its results are in the second table below.
- **Apple's FLiTo** was tried by the user through its web demo and rejected: not suited to what is wanted, and its model license is for research alone. It has been deleted with everything its setup brought.
- **TripoSR** (MIT, ungated, 2024) was run in its place. The user judged its results not usable, and it has been deleted with its weights and its meshes. What follows is kept as the record of why.

One photograph each, about 12 s a mesh on this Mac:

| Subject | What came out true | What did not |
|---|---|---|
| A dachshund from the side | The body's width, four separate legs, the head and tail, from the front, the back and above, none of which the photograph shows | The surface is lumpy; the ears are merged into the head |
| A cylindrical jar | The cylinder and its three feet | Its painted scene is raised as relief; its open mouth is closed over; it stands a little tilted |
| A man's head, three-quarters | The skull's large form, the back of the head, the ears' places | The face is soft, too soft to measure a feature from; the shoulders are a slab |

The verdict is the user's: not usable. TRELLIS.2 is to be judged on the same three photographs when its encoder is granted, and the question of step 7 stays open until then.

TRELLIS.2 on the same three photographs, shape only, 2026-12-17. The sheets are `scratch/outside-in/shape/<subject>-trellis2/views.png`.

| Subject | Time | Mesh | What came out |
|---|---|---|---|
| The dachshund | 71 s | 304,000 vertices | Clean and specific from every side: separate hanging ears, the chest and its keel, toes, the tuck of the belly. The front and back views, which the photograph does not show, read as a dachshund. |
| The man's head | 97 s | 964,000 vertices | A recognizable head of this man: the brow, nose, open mouth with teeth, ears and collar are all formed, and the back of the skull is believable. The eyes are the softest part and the neck is thrust forward. |
| The jar | 189 s | 1.4 million vertices | The cylinder, the open mouth with its inside and the feet are right, where TripoSR closed the mouth over. The wall is torn into holes where the painted scene is. |

This read is the session's own; no blind critic has looked, and the user has not judged it. The meshes are far too dense to use as they are: they are a reference to measure, as a photograph is.

### Step 7a: the route and the seed (2026-12-17)

The dachshund's photograph (a side view) run at the `1024` route beside the default `512`, and at seeds 42, 7 and 1234 at `1024`. Distances are between the two surfaces, both ways, after one is brought onto the other, as percent of the body's length (`mesh compare`, parts in `scratch/outside-in/shape/dog.parts`).

| Pair | Mean | 95th | Worst | Where the worst is |
|---|---|---|---|---|
| `512` against `1024`, seed 42 | 0.34 | 0.90 | 2.5 | trunk |
| `1024`, seed 42 against 7 | 0.49 | 1.44 | 3.8 | head and ears |
| `1024`, seed 42 against 1234 | 0.44 | 1.27 | 3.2 | head and ears |
| `1024`, seed 7 against 1234 | 0.45 | 1.35 | 2.9 | chest and neck |

- **What `1024` buys.** Sharper small features: the eyes, the toes, the lips, the folds of the neck. It moves no large form (0.34% from `512`), costs 118 s against 71 s and 1.3 million vertices against 300,000, and adds a pebbled grain to the chest. For measuring large forms `512` is enough.
- **What the photograph supports.** Everything in the photograph's own plane: the side outline, the legs' places, the tail. Seed to seed these hold to about half a percent of the body's length.
- **What the model invents.** Width. The seen and unseen sides differ by the same amount, since each mesh is close to symmetric, and what moves between seeds is how wide the dog is: across the hips 0.168, 0.197 and 0.168 of the body's length, and across the ears 0.26, 0.28 and 0.23, up to a fifth. The chest's width holds to a few percent.
- The model stands every dog in one pose of its own, nose toward the same end, whichever way the photograph faces.

### Step 7b: four photographs, four dachshunds (2026-12-17)

`collage` found no second view of the first dog, so these are four different smooth red dachshunds: the first from the side, one from the side facing left, one three-quarters from the front, one foreshortened from the front and above. Each mesh at `512`, brought onto the first.

| Against the first | Trunk | Chest and neck | Front legs | Hind legs | Head and ears | Muzzle | Tail |
|---|---|---|---|---|---|---|---|
| Side view, facing left | 1.2 | 0.8 | 1.0 | 3.6 | 1.1 | 1.7 | 10.4 |
| Three-quarters | 1.4 | 0.9 | 1.1 | 0.9 | 1.6 | 5.2 | 9.6 |
| Foreshortened | 4.9 | 0.8 | 1.5 | 15.1 | 1.1 | 3.8 | 29.6 |

Mean distances, percent of the first dog's length.

- Trunk, chest and front legs agree to about 1% across different dogs seen from the side and from three-quarters. That is the breed, measured.
- What differs is what really differs: the tail's carriage, the head's turn, a hind leg set back.
- **A foreshortened photograph gives a wrong body.** The model took the shortening for a short dog: its mesh is a third shorter in the trunk. A photograph for measuring must show the subject's length square on, or nearly.
- With no multi-image mode, several photographs of one subject are combined after the fact: one mesh each, brought together by `mesh compare`, and trusted where they agree.

### Step 7c: a mesh drawn in Liven (2026-12-17)

The first dachshund's mesh has 9,300 edges on three faces or more and 4,900 on one, and its ears are open sheets with no inside, so it cannot be a cage as it is. `mesh remesh` remakes it on a grid: a signed distance from the surface, taken out by half a cell so a sheet becomes a slab, the largest piece kept, and one quad for each grid edge the surface crosses. At 120 cells along the body that is 17,964 quads, every edge on two faces. `obj2cage` writes it as a cage member, which loads with no refusal and draws lit from three views in 5 s (`scratch/outside-in/mesh3/dog-mesh.png`).

The blind critic, shown the picture alone: "A dachshund, smooth-haired, shown three times on a flat dark teal ground: side view facing right, three-quarter view, and front view. It is a 3D model in a single tan, clay-like material with soft highlights. I am very sure it is a dachshund: long low body, short legs, long drop ears, long tapering muzzle, deep chest with a keel, thin upcurved tail." Its faults, largest first: no eyes, nose pad or mouth line; the front view is hard to read; no ground or shadow; the chest and armpit go to near-black in the three-quarter view; the belly "sags into a soft bulge"; one uniform material. "As a sculpt it is convincing; the faults are the missing face and the shading."

This passes. A mesh from one photograph can be seen in Liven, as itself, today.

### Step 7d: a kind's params set from the mesh in 3D (2026-12-17)

`dog/props/dog-kind.toml` is a dog of twelve lofts with eight params: `trunk_length`, `trunk_depth`, `trunk_width`, `leg_length`, `neck_length`, `head_size`, `muzzle_length` and `ear_length`. `kindfit` cuts the kind and the mesh by the same 34 planes (28 across the body, three along it, three level) and moves the params, with a slide along the body, until the cuts lie closest.

| Param | Start | Fitted |
|---|---|---|
| `trunk_length` | 280 | 277.6 |
| `trunk_depth` | 100 | 96.0 |
| `trunk_width` | 90 | 96.0 |
| `leg_length` | 55 | 55.4 |
| `neck_length` | 60 | 78.8 |
| `head_size` | 75 | 91.0 |
| `muzzle_length` | 60 | 41.0 |
| `ear_length` | 85 | 84.0 |

Px, the dog 437 long. About 400 cuts in 30 s, each a `liven measure` of 0.1 s.

**The result failed the gate.** The blind critic, shown the fitted kind alone: "It reads as a generic dog, possibly a hound or a dachshund-like type because of the long body and drop ears. I am sure it is a dog. I am not confident it is a dachshund: the legs are too long and the body too short and thick." Shown it under the mesh: "The bottom loses nearly everything that makes the top recognizably a dachshund except the long back and the ears." It named the legs ("much longer, perhaps twice as long relative to the body, and straight"), the body ("an even-thickness sausage held high off the ground, with no deep chest"), the muzzle ("a small cone stuck on a round ball head") and the front view ("a plain circle with one black dot in the middle, which reads as a single eye").

- **The mechanism works.** A kind's surface is read from the engine by plane cuts, in 3D, with no outline and no camera, and the fit is quick and steady. Width is fitted as readily as length, which outlines never gave.
- **The kind was the fault, and no setting of it mends it.** Its blocks and their shares were guessed: a trunk of even depth, legs as straight posts hung from the trunk's middle. A dachshund's keel hangs between its legs to 42 px off the ground while its loin tucks up to 75; one `leg_length` and one `trunk_depth` can say only the average, and the average is a different dog. The fit gave the truest setting of a wrong kind.
- **So the kind must come from the meshes too.** What the breed's character lives in (the keel, the bent short legs, the skull running into the muzzle) is in the mesh and was thrown away by blocks drawn from memory. This is step 3c's lesson again from the other side: there the template was too free, here it is too poor.

### Step 7e: the mesh as the kind (2026-12-17, not yet gated)

After 7d failed, the kind was made the other way round. `mesh remesh` at 220 cells on the `1024` mesh keeps the eyes, lips, ear folds and toes (57,692 quads, hollows and pinholes filled, drawn in 7 s). `tools/meshkind.swift` writes that surface as a cage whose points are formulas of eight params, each a line of `dog/dachshund.kind` saying which points move and how: `trunk_length`, `leg_length`, `chest_depth`, `body_width`, `head_size`, `muzzle_length`, `ear_length`, `tail_length`. At every param 0 the member is the mesh. Six settings are drawn in `scratch/outside-in/fine/settings.png`; the session saw no tear in them, and no blind critic has looked. The regions in `dachshund.kind` were placed by hand from `mesh profile`.

### Step 8: back to MakeHuman's head, as a member that moves (2026-12-17, gate not passed)

Marble heads tried as cleaner subjects for the photograph route showed its limit for a face. A frontal photograph does not pin depth: a youth's face came out pressed flat from the side, and a Roman's nose grew a lump on one side that no photograph shows. A three-quarter view is a requirement for a head, and the 1024 route needs the plinth and shoulders cropped off and its decoder's token limit raised to 1,500,000. Vision's face landmarks read a marble bust at confidence 1.0, 87 points, which could be cast onto a mesh as marks in 3D; that was not built. All of this is parked, not discarded: the goal is people animated in Liven, and the shortest way there is a mesh that is already whole from every side and already rigged.

That mesh is MakeHuman's (CC0). `tools/mhhead.swift` writes its head as one Liven member:

- **The skin** is the `body` group above the shoulders, one cage of 4,476 points with a level hem, the same points and faces for every person, since the cut is decided on one reference man.
- **The skeleton** is MakeHuman's own, read from `rigs/default.mhskel` and `default_weights.mhw`: the parts `neck`, `head`, `jaw`, `eye-l` and `eye-r`, each joint the mean of the vertices the rig names, each skin point's shares its bone weights folded up to the nearest of those parts. The params `turn`, `nod`, `tilt`, `jaw`, `gaze_x` and `gaze_y` turn them.
- **The muscles** are sixteen of MakeHuman's 34 expression units, each a param that moves the skin's points in a straight line: `blink_l/r`, `brow_up_l/r`, `brow_down_l/r`, `brow_in_l/r`, `smile`, `frown`, `purse`, `wide`, `lips_part`, `lip_up`, `sneer_l/r`. Liven blends them on the GPU (`liven check`: `morph: … blended on the GPU`), so a head loads in about a second and 181 frames of three heads render in 7 s.
- **The teeth, tongue and eyes** are MakeHuman's helper meshes, rigid in their parts, with an iris and a pupil lofted on each eye. The teeth and tongue are moved whole by a few px, since MakeHuman seats the teeth above the lip line and the tongue over the lower row, where an open mouth shows neither.
- **A person** is a file of slider settings, `people/<name>.person`, a line a target and a weight. Three men, `aldo`, `ben` and `carl`, are made from one topology.

Bingo's `list` holds at most 1,000 items, so the skin's `frame.points` is written out as a literal list, each point with only the muscles that move it. No engine change was needed.

The blind critic, shown a strip of the movie, one frame large and a sheet of eight poses, with no words: it counted the individuals right and told them apart ("an old, heavy man with a broad head, deep wrinkles, jowls", "a younger man with a broad square jaw … full lips and a thick neck", "a very long, narrow egg-shaped head … it barely reads as human"), and read the expressions (scowl, sideways glance, smirk, an "O" of surprise, a smile and closed eyes that "read fairly real"). Its faults, which stand: the skin is "wet plastic with no colour variation, brows, lashes or hair"; open mouths at a distance are "pure black holes"; the old man's shadow-side cheek and mouth corner are "smeared and crumpled like melted wax" where several muscles add past what the old skin takes; the long head's skull is "absurdly tall"; the angry face's irises are nearly lost under the lids; the eyes are "flat, dull and small". So the rig works and the look does not pass.

What is not built: no skull, bone or muscle surface stands under the skin. The skeleton is the rig's joints and the muscles are the expression units; the skull and the speech work in `reels/props/skull.toml` are not fused in.

## The retarget: data in the service of the inside-out model (the user's, 2026-12-18)

The user's guidance, kept here so the work does not drift from it:

- **The goal is the inside-out model, not the mesh and not a dataset.** One flexible, parameterized, morphable, rigged model for each part, built from the inside out, bone, then cartilage and muscle, then skin, where muscles pull on bones and flesh. A person, a famous person and a creature are each a setting of it. This is the work that was "starting to feel like Liven+Neomod": the skull and muscles for the human, horse, cow, mouse, dog and cat went well, the eyes bogged down, and the nose and skin hit a wall.
- **The wall was the lack of grounding.** There was nothing to aim at and nothing to judge by. MakeHuman's content and Apple's Vision framework are to supply that: priors to build toward and a judge to measure against. With the wall cleared, the inside-out work resumes.
- **Work backwards from the goal.** No dataset is built for its own sake. Each piece of data is made because the inside-out model of a part needs it, and is shaped as what that model is built and examined against.
- **The first target is the nose**: one model that works for humans of all sorts, generic and famous, and then for the creatures whose noses are like ours.
- **A process, not a sketch.** What follows is to be usable for any part.

### What each source gives

MakeHuman gives dense 3D with correspondence for free: every setting of its sliders has the same 19,158 points, so a named place is a vertex index, exact from any view; a sweep of the sliders gives a norm and a spread; its 34 expression units are where the skin goes when a muscle fires; its quads show how a nose, a lid and a lip are laid out. It is humans only, and its look is a mannequin's: a prior, not reality.

Vision gives named 2D points on real photographs: about 76 on a face, 21 a hand, 19 body joints (17 in 3D), about 25 joints for a cat or a dog and no face points for any animal. It reaches 3D two ways. Several photographs of one head, with the head's pose in each, triangulate each point. Photographs of many different heads, each seen once, are fitted in a shape space, a camera and a set of weights a photograph, as step 3 fitted 26 sliders to 1.6 px; without a shape space each head's depth is undetermined, and MakeHuman is that space. A turned head shows its nose's projection as a sideways shift, so depth is in the data once there is more than one view. Some of Vision's points are not fixed places: the face's outline slides round the head as it turns. The landmark map below measures that.

### The yardstick: what a part's data is

For a part, the data made first is its yardstick, five things, each because the model needs it:

1. **Landmark map.** MakeHuman heads drawn in Liven at known turns and read by Vision. The 3D truth is known, so each Vision point gets its place on the head at each angle, sliding points included, and Vision's error is measured. It makes Vision a calibrated instrument for photographs.
2. **Atlas.** The part's region on the mesh, its anatomical places by name as vertex indices, and about a dozen measures.
3. **Population.** A few hundred sampled heads give each measure's norm and spread and the main axes of the part's shape, corrected by a few hundred photographs read through the landmark map where real people differ from MakeHuman's range. The axes are what the model's params must span.
4. **Targets.** About twenty examples of the part as surfaces: the ends of each axis and three or four real people triangulated from several photographs each. They are the model's exam: set its params to reach each target and measure the gap.
5. **Motion fields.** The expression units that move the part, as pulls a point, which each muscle's param is checked against.

### The process, for any part

1. Its yardstick.
2. The model, built inside out against the targets: bone, cartilage and muscle, skin. The skin's rest shape is fitted to the aim and measured by distance; each muscle is checked against its motion field.
3. The gate: the numbers against the targets first, and then the cold look at the picture, which stays the judge. A model that reaches MakeHuman's surface and reads as wet plastic has not passed.
4. Named people, each a setting fitted from photographs.
5. A creature, a setting or an extension of the same model. Where a creature's part is unlike any human setting there is no MakeHuman and no Vision face point, and its targets come from the photograph-to-mesh route of step 7.

A part that has a baton in `parts/` is still made by the parts chain. The yardstick feeds that chain's Gather, Look and Measure; it does not replace the chain. MakeHuman's skin may stand in on a head while the innards catch up, and is never the goal.

### Step 9: Vision reads a head Liven draws (2026-12-18)

The landmark map rests on this, so it was tried first. The plain MakeHuman man from `mhhead`, drawn at turns of -60, -30, 0, 30 and 60 degrees, 800 px square, was read by `tools/face.swift` at confidence 1.0 at every turn, all 87 points placed. Looked at on the drawings, the eyes, brows, nose, lips and jaw points sit on their features at 0 and 30; at 60 the far side's points bunch at the profile's edge, and the near side's outline points fall back toward the ear, the sliding the map is to measure. `face.swift` asks Vision's default revision, which reports yaw only in steps of 45 degrees and no pitch; a photograph's pose will need the later revision or a fit. For drawn heads the pose is known and Vision's is not needed.

### Step 9a: the landmark map, first run (2026-12-18)

`tools/landmap.swift` draws a `mhhead` member turned whole at each of a list of turns, reads each drawing with Vision, and casts every point back onto the skin at rest, which `mhhead --points` writes with MakeHuman's own vertex indices. Its check on itself is that the head it casts and the head Liven drew cover the same pixels: 0.985 to 0.989 of their union at every turn, so the cast is in the drawing's camera. The map is `turn region index px py hit x y z vertex`, a line a point a turn.

On the plain man at nine turns from -60 to 60 degrees, Vision read the face at confidence 1.0 every time and 81 to 86 of its 87 points met the head. How far each region's points move over the head from where they sit face on, in px of a head 240 tall, mean over the region:

| Region | 15 degrees | 30 | 45 | 60 |
|---|---|---|---|---|
| Median line | 0.8 to 1.8 | 2.3 to 2.8 | 2.8 to 3.6 | 4.9 to 5.9 |
| Nose | 1.1 to 2.3 | 4.6 to 5.1 | 6.3 to 8.1 | 7.9 to 8.4 |
| Nose crest | 1.1 to 2.2 | 2.6 to 4.1 | 3.0 to 4.0 | 3.9 to 5.0 |
| Outer lips | 1.3 to 1.4 | 2.1 to 3.0 | 3.0 to 4.0 | 3.1 to 3.9 |
| Brows | 1.7 to 2.5 | 3.1 to 3.9 | 3.4 to 5.7 | 3.0 to 7.4 |
| Face contour | 7 to 12 | 11 to 16 | 15 | 26 to 31 |

So within 15 degrees of face on, Vision's nose, lip and brow points are fixed places on the head to about 1%, and they drift to 2% to 3% by 45 degrees; the contour slides from the start, as expected, and is a silhouette, not a set of places. The nose's worst single point is about 20 px from 30 degrees on: the far wing, which the turned nose hides and Vision guesses.

Not yet right in the tool: the eyes, pupils and inner lips are cast onto the skin alone, so a ray through the eye's opening or the parted lips lands inside the socket or the mouth and reads as a slide of 10 to 20 px that is not Vision's. Those rows are not to be used until the eyeballs are cast with the skin. One man was read; the map needs several people and pitches before it is a calibration.

### Step 9b: the nose's atlas (2026-12-18)

`tools/atlas.swift` makes the second piece of the yardstick. `atlas make` reads the plain man's skin and the 42 nose sliders and writes `nose/nose.atlas`: the region, 28 named places and three lines, every index MakeHuman's own and none typed in. `atlas draw` marks them on a head Liven draws, turned whole, and `atlas measure` prints twenty measures for each person named.

**The region** is what MakeHuman's own six `nose-trans` sliders carry. Each moves the nose whole by one amount and fades into the face. The points carried at nine tenths of the pull or more are the nose and nothing of the cheek, 343 points; at half, the set ran out onto the cheeks, which the drawing showed. The 318 points carried by less are kept as the fringe, the blend into the cheeks, the brow and the lip.

**The places**, each by a rule on the mesh or on a slider's pull:

| Place | Rule |
|---|---|
| `root` | the midline's deepest point above the tip (the nasion) |
| `glabella` | the midline's most forward point in the 25 px above the root |
| `rhinion` | the midline point `nose-hump` pushes forward hardest |
| `supratip` | the highest midline point `nose-point` carries by half its pull or more, where the tip's lobe begins |
| `tip` | the midline's most forward point |
| `columella` | the midline point nearest the line between the two nostrils' fronts |
| `base` | the midline point `nose-scale-vert` lifts hardest, which is also where the midline turns most sharply onto the lip (the subnasale) |
| `lip` | the midline's most forward point in the lip below the base |
| `wing-r`, `-l` | the region's widest point that stands on a swell and not in a crease (the alare) |
| `wing-foot` | the point `nose-scale-horiz` narrows hardest, in the crease where the wing meets the cheek |
| `bridge-top`, `bridge-mid`, `tip-side` | the points `nose-width1`, `nose-width2` and `nose-point-width` move sideways hardest |
| `nostril-pit` | the pocket's deepest point, seen from below square to the line from the base to the tip |
| `nostril-front`, `-back`, `-inner`, `-outer` | the ends of the rim's longest span, and the rim points farthest from that span on each side |

The lines are `dorsum`, the 14 midline points from the root to the tip, and each nostril's rim, 14 points in order.

Looked at on the plain man from the front, three-quarters, profile and from 55 degrees below, and on Aldo, Ben and Carl: every place sits on its feature, and stays on it as the sliders move the mesh. Two rules were wrong at first and the drawing caught both: the widest point of the region was in the crease past the wing, and the region at half pull took in the cheeks.

**The measures**, mm and degrees, the frame being the same for every person at 1.269 mm to the px:

| Measure | Man | Aldo | Ben | Carl |
|---|---|---|---|---|
| Length, root to base | 51.7 | 53.0 | 50.5 | 64.5 |
| Back, root to tip | 47.5 | 56.5 | 47.0 | 56.7 |
| Protrusion, base to tip | 16.1 | 20.7 | 8.4 | 17.8 |
| Depth, wing feet to the foremost point | 26.8 | 38.2 | 21.4 | 25.2 |
| Width, wing to wing | 33.9 | 36.2 | 41.5 | 25.1 |
| Width at the wing feet | 32.1 | 36.1 | 40.3 | 23.0 |
| Width of the bridge, top | 9.1 | 10.3 | 10.3 | 7.7 |
| Width of the bridge, middle | 16.6 | 18.9 | 16.8 | 11.3 |
| Width of the tip | 12.9 | 16.6 | 13.5 | 9.7 |
| Hump | -2.4 | 4.3 | -4.6 | -0.6 |
| Angle at the root, brow to tip | 141.7 | 142.5 | 141.5 | 149.3 |
| Angle at the tip, root to base | 96.2 | 69.8 | 110.5 | 108.2 |
| Angle at the base, columella to lip | 109.0 | 120.6 | 104.3 | 117.8 |
| Slope of the back from upright | 28.2 | 30.4 | 25.2 | 23.0 |
| Tip above level, from the base | 34.4 | 10.1 | 45.7 | 41.2 |
| Nostril length | 17.8 | 26.6 | 15.0 | 16.0 |
| Nostril width | 9.0 | 11.4 | 7.0 | 9.4 |
| Nostril axis from the midline, from below | 21.6 | 18.8 | 31.9 | 17.0 |
| Columella's share of base to tip | 0.63 | 0.72 | 0.54 | 0.62 |
| Width over length | 0.65 | 0.68 | 0.82 | 0.39 |

They tell the four apart as the pictures do: Aldo's hump is the only one that stands forward and his tip hangs; Ben's nose is the widest and stands out least; Carl's is the longest and narrowest. The plain man's length, width and angle at the base are near what is published for a man's nose (about 50 to 55, 35, and 100 to 110).

Limits, plainly:

- **MakeHuman's nostril has no edge.** It is a dish about 4 px deep, 5 mm, not a hole, so the rim is a ring of the mesh, the fourth about the pit, chosen by eye on the drawing from below as the one that runs along the hollow's shade. It doubles back a little at the wing side. The nostril's length, width and axis are that ring's, and will read larger than an anatomist's. A real nostril's edge has to come from photographs or from the model's own cartilage.
- **A place is a point of the mesh, not an extreme of each person.** On Aldo the `tip` is the same point as on the plain man, and his hooked nose's foremost point is above it. The depth is taken to the foremost point of the back for that reason; the angle at the tip is not, and his 69.8 is partly this.
- **The base is hidden in profile** by the wing on every person, since it is on the midline. That is true of a real nose too.
- **The marks are at the cage's points**, and the drawn surface is the cage smoothed, which stands a little inside them; at this size it is under a px.
- **Four people is a first sign, not a test.** Whether the twenty measures are the right twenty, and which of them move together, is the population's question.
- Where a slider pulls two points alike the rule takes one of them, the same every run: `bridge-top` is such a pair, 3 px apart on the bridge.

Found on the way: a use drawn very large and turned reaches behind Liven's default camera, which stands `max(W, H) * 50 / 36` px in front of the picture, and its skin is then not drawn while what is inside it is. `atlas draw` sets the camera 20 canvases back with a lens 20 times as long, which sees the same picture.

### Step 9c: a population from the sliders, and the first fit to photographs (2026-12-18)

**A sampled population.** `atlas population` draws 400 heads by chance from MakeHuman's own sliders (three races, sex, age and 20 nose sliders, spread 0.4) and measures each nose. The spread it prints is the spread of that sampling and not of real people; what it does say is which measures the sliders move together and how many ways the nose can vary. Depth goes with nostril length (+0.89) and slope (+0.82), the two widths are one measure (+0.99), and the tip's angle and its rise above level are one (+0.97). Seven axes of shape hold 90% of the region's movement, eleven 95%.

**The landmark map, run again.** `landmap` now also turns the head in pitch, draws the eyeballs, which fill the opening the skin leaves, and was run on six people (the four, an Asian woman and an older African man) at nine turns and three pitches. `facefit table` joins the six maps into one table, `vision.map` in scratch: for each of Vision's points at each view, the skin point most people's maps agree on. Two findings limit everything after:

- Vision says a head's turn only in steps of 45 degrees and gives no pitch, at its newest revision as well, so a photograph's camera has to be found by the fit.
- Vision's points do not sit on the same skin from one person to the next. About the chosen skin point the six people's readings scatter 1.5 to 3 px on the eyes, 3 to 4 px on the nose and brows (4 to 5 mm), 7 to 10 px on the face's contour. A nose differs from another by about that much.

**The fit, and its test.** `tools/facefit.swift` fits one head and a camera a photograph: `read` runs Vision on every picture, `fit` finds each camera and then 83 sliders and four macro amounts by least squares, `show` lays the nose's atlas on the photographs over the fitted head drawn at the same camera. It was tested first on drawn people, whose true settings are known, from the 27 views `landmap` had drawn of each:

| | Aldo, true | fitted | Carl, true | fitted | Ben, true | fitted |
|---|---|---|---|---|---|---|
| Width, mm | 36.2 | 35.2 | 25.1 | 27.8 | 41.5 | 38.6 |
| Length, mm | 53.0 | 51.2 | 64.5 | 50.8 | 50.5 | 50.4 |
| Depth, mm | 38.2 | 27.2 | 25.2 | 20.4 | 21.4 | 21.9 |
| Hump, mm | 4.3 | -2.6 | -0.6 | -1.8 | -4.6 | -2.7 |
| Angle at the tip | 69.8 | 86.8 | 108.2 | 101.6 | 110.5 | 102.7 |

The fit lays its points within 1.2 to 1.4 px of Vision's and still does not find the nose. Width comes back about two thirds of the way from the plain man; length, depth, the hump and the tip's angle hardly at all. A photograph also says nothing of absolute size, so Carl's long face came back as a narrow one at a larger scale; against the distance between the eyes his nose's length came 57% of the way and its width not at all. The cameras it found are off by 5 to 10 degrees. **Vision's face points are good for finding the camera and too coarse to say a nose's shape.**

**Side views.** `facefit profile` cuts each picture's subject out with Vision's foreground mask, reads its front edge row by row, lays the head's own front edge from the side along it, and moves the nose's sliders so the stretch from brow to lip lies on the picture's edge. On two drawn side views a person: Ben's edge closed from 1.4 to 0.4 px; Aldo's depth came back (36.6 for 38.2, protrusion 21.3 for 20.7, the back 56.9 for 56.5) but not his hump (-3.1 for 4.3), and the angles under the nose went wrong (base 90 for 121); Carl's did not close at all (7.4 px), one of his two views not laid. It is a start and not a measure.

**Obama and Jobs.** 88 pictures each were fetched with `just collage` (front, three-quarters, profile, from below); Vision found a face of 140 px or more in 63 and 55. Looked at: in the front photographs the atlas's places and lines land on the nose, nostril on nostril, at gaps of 1.1 to 1.6 px; toward profile the back of the model's nose falls inside the real one. The fitted heads are not likenesses. Smiles and raised brows were read as shape, every level portrait was given a pitch of -12 to -17, and Obama came back with no African amount. The side stage took 18 of Obama's "profile" pictures as side views, and the sheet shows the back of a head, an ear, a poster and a painting of someone else among them: its test of what a side view is does not work, and the fetched folders are not clean enough to use unlooked-at. No measure of either man's nose is reported.

**What this says for the round.** The atlas's rules hold where they could be checked, on front views. The way of getting a real nose into the atlas does not yet work, and the faults are in order: (1) the pictures must be chosen, by a rule that fails a picture and by looking; (2) shape must come from edges, the side view's first, with face points used only for the camera; (3) sizes must be stated against the distance between the eyes; (4) the fit must be passed on drawn people, Carl among them, before any photograph's number is believed.

### Step 9d: the fit moved to 3D (2026-12-18)

The user's question after step 9c: the state of the art goes from a photograph to an accurate face, so why does this struggle? Because step 9c is the method of twenty years ago with a weaker detector: 87 sparse points that slide on the skin, no prior learned from real faces, nothing that says "the same person", no separation of expression, no perspective. What the modern systems have is dense evidence and a learned prior. The route that brings both in without Liven holding either is the outside tool of step 7: a photograph to a dense mesh by `collage shape` (TRELLIS.2 through `mlx-spatial`, both MIT, outside Liven), and MakeHuman's head then fitted to that mesh in 3D, where there is no camera to guess and depth is known.

`facefit mesh <model.obj>` does the second half: it finds where the head lies in the mesh (every square turn, three sizes, three depths, each settled by nearest points), then moves the 83 sliders and four macro amounts so the face's 2,773 skin points lie on the mesh, a step kept only if it brings the face nearer. It takes about 25 s; the mesh takes 75 to 110 s.

Tested on Carl, drawn by Liven, whose true nose is known, one mesh from each of three drawn views:

| Measure | Plain man | Carl, true | 2D fit (9c) | Mesh, front | Mesh, 30° |
|---|---|---|---|---|---|
| Length, mm | 51.7 | 64.5 | 50.8 | 61.0 | 63.5 |
| Back, root to tip, mm | 47.5 | 56.7 | 46.7 | 55.1 | 52.5 |
| Slope of the back | 28.2 | 23.0 | 29.5 | 25.4 | 23.0 |
| Width, mm | 33.9 | 25.1 | 27.8 | 30.6 | 32.1 |
| Depth, mm | 26.8 | 25.2 | 20.4 | 29.8 | 19.8 |
| Angle at the tip | 96.2 | 108.2 | 101.6 | 97.7 | 125.7 |
| Distance between the eyes, mm | 58.6 | 51.7 | 46.6 | | 51.3 |

- **What 3D bought.** The nose's length, the line of its back and the face's proportions come back, which the 2D fit could not find at all.
- **What it did not.** The nose's width stays near the plain man's, and the depth and the angles at the tip differ between the two meshes by more than Carl differs from the plain man.
- **Where the fault lies.** Carl's true head laid on each mesh stands 1.5 to 2.3 px (2 to 3 mm) off it over the nose, and the fitted head stands nearer the mesh than the truth does. So the fit is following the mesh and the mesh is what is off: one drawn picture through this tool gives a nose good to 2 or 3 mm, which is the size of what is being measured.
- **The fit's own faults.** On the 60° mesh it found no step that helped and left the plain man as he was; it has no expression terms yet; and its first version, with the sliders held loosely, ran a dozen of them to their ends.

This is one drawn person, glossy and without skin texture, which is not what the tool was made for. Not yet tried: real photographs, several views of one person fitted together, and the tool's finer route.

### Step 9e: marks in 3D, the wrap, and Obama's first fit (2026-12-18)

`facefit mesh` as it now stands takes several meshes of one person and works in four stages. (1) The head is laid in each mesh by nearest points. (2) **Marks**: each mesh is drawn from the front as the head lies in it, Vision's face points are read on that drawing and carried back to the mesh's surface, and the landmark table of step 9c says which skin point each is, so the eyes, brows, nose and lips are pinned in 3D (62 marks a mesh). (3) **Sliders**: least squares on the face's gaps along its normals with the marks pinned in all three directions, MakeHuman's expression units fitted beside them with `--expressions` and not written out, a step kept only if the face comes nearer. (4) **The wrap** (`--wrapped`): each skin point moved along its own normal onto the meshes, the moves smoothed stiffly and then less, which gives the person's surface in MakeHuman's own points. `atlas measure --by-eyes <plain.points>` scales each head so its eyes stand as far apart as the plain man's, since a head from a picture has no true size.

**Tried and dropped on the way:** a direct search over the sliders on nearest distance (eight minutes and no better); the wrap before the sliders (the surface is matched but the places do not travel, so a long nose stays short); the three meshes without marks (on Obama the head was laid 4 to 5 px off and the sliders ran to their ends: a monster).

**Carl, from his front mesh, scaled by the eyes** (true scale 1.14):

| Measure | Plain man | Carl, true | No marks | Marks |
|---|---|---|---|---|
| Length, mm | 51.7 | 73.6 | 65.1 | 68.4 |
| Back, mm | 47.5 | 64.7 | 58.9 | 60.8 |
| Protrusion, mm | 16.1 | 20.3 | 21.0 | 20.9 |
| Depth, mm | 26.8 | 28.7 | 31.8 | 29.1 |
| Width, mm | 33.9 | 28.6 | 32.7 | 32.1 |
| Angle at the root | 141.7 | 149.3 | 142.4 | 151.5 |
| Slope of the back | 28.2 | 23.0 | 25.4 | 24.4 |
| Width over length | 0.65 | 0.39 | 0.50 | 0.47 |

Length comes 77% of the way, depth and protrusion land, the angles move the right way; **width comes a third of the way and is the open fault**, though the front mesh itself holds it (Carl's true head laid on that mesh finds its nose within 1 mm of his width). The fitted eyes also come out too close (scale 1.22 for 1.14), which inflates every length by 7%.

**Obama.** Three photographs chosen by eye from the fetched folders, a front portrait, a three-quarter view and a true profile, each made a mesh (100 to 150 s). The meshes are recognizably him from every side, the profile mesh drawn from the front included, which the drawn test head's were not: the tool does better on a real photograph. One head fitted to all three, with marks and expression units:

| Measure | Plain man | Sliders | Wrapped skin |
|---|---|---|---|
| Width over length | 0.65 | 0.81 | 0.81 |
| Width, wing to wing, mm | 33.9 | 41.5 | 37.0 |
| Length, mm | 51.7 | 51.4 | 45.4 |
| Hump, mm | -2.4 | 2.4 | 0.9 |
| Angle at the tip | 96.2 | 108.4 | 105.5 |
| Nostril axis from the midline | 21.6 | 38.8 | 46.7 |

The two readings agree on the shape: a nose wide for its length, wings well out, the nostrils' axes flared, the back a little convex. They differ in size because the wrap moves the eyes' corners that the scale is taken from. Looked at, the fitted head is now a believable man's head and no longer a monster, **and it is still not a likeness of Obama**: the sliders leave 6.4 px of the wrapped face unreached (1.6 px on the nose), and the fit gave him no African amount at all. Nothing here has been checked against his photographs by overlay yet, and Jobs has not been run.

**What this says.** The mesh is the grounding: on a real photograph it is the person. MakeHuman's sliders are the weak link, both in the fit (width) and in reach (the face). For the atlas the wrapped skin matters more than the sliders, since it carries the atlas's places onto the person's real surface; what it needs is a scale that does not ride on the eyes' corners and a check of where its places land.

### Step 9f: the fit's three checks of itself, proved on drawn Carl (2026-12-18)

Before another photograph is fitted, the fit checks itself. `facefit check <model.obj>… --table --plain --data --atlas --truth <points> | --gap <points> [--starts 7] [--seed 1] [--stages held,starts,sliders] [--expressions]` runs three checks, prints their numbers and exits 1 where one fails. The three are techniques taken from the MIT project crucible (its hold-out check, its seeds and their median, and its test of what the data pins), written here anew. All lengths are sized by the eyes; a mark is a quarter of the distance between the plain man and Carl on that measure.

1. **A held-out view.** Each mesh in turn is left out, the head fitted on the rest, and the fitted head, sliders and wrap frozen, laid on the left-out mesh by turn, one scale and move (a mesh has no true size, so the scale stays free). It passes where the nose's mean distance is within 1 mm, or no worse than the true head's on that mesh.
2. **Several starts.** The whole fit from seven starts, each from a recorded seed: the plain man as found, three with each laying turned by up to 4° and moved by up to 3 px, three more from random sliders. The answer is the median; a measure whose spread reaches the distance being measured is printed as not found, with no value. A start that no round betters, or that loses less than a tenth of its distance, is named as one that did not move and left out.
3. **Which sliders the meshes settle.** At the best start's answer each of the 87 sliders is moved alone across its range, the head laid again at each step. A slider is settled where the distance rises on both sides by more than the noise between starts; otherwise it is flat or at its limit. A slider drives a measure where its range moves the measure by more than the mark, and a measure is trusted only where the starts agree and every slider that drives it is settled.

Making the checks showed one fault at once: the fit had been stopping at its limit of 12 rounds while still improving. It now runs until a round gains less than a thousandth of the distance, up to 60 rounds.

**Carl, three meshes (front, 30°, 60°). Exit 1.**

| Left out | Fitted on the rest, their nose | Sliders, mean / largest | Wrapped, mean / largest | Carl's true head, mean / largest |
|---|---|---|---|---|
| front | 1.64 mm | 2.56 / 13.2 | 2.32 / 11.9 | 2.62 / 17.9 |
| 30° | 2.22 | 2.07 / 15.0 | 1.70 / 7.6 | 2.55 / 19.1 |
| 60° | 2.36 | 2.06 / 14.8 | 2.10 / 6.9 | 2.90 / 18.7 |

The held-out view passes by its second mark and by nothing else: nothing is within 1 mm, and Carl's own head stands 2.6 to 2.9 mm off each mesh of Carl. **The meshes of a drawn head are not that head to better than about 2.7 mm over the nose**, and a fit cannot be asked to do better than what it is fitted to. The fitted head is nearer the left-out mesh than the truth is, so the three meshes share an error; this check sees a fit that chases one mesh's error and is blind to an error all the meshes share.

| Measure | Plain man | Carl, true | Median of 7 starts | Spread | Mark | Starts | Trusted |
|---|---|---|---|---|---|---|---|
| Length, mm | 51.7 | 73.6 | 62.1 | 1.4 | 5.5 | agree | no |
| Back, mm | 47.5 | 64.7 | 54.8 | 0.8 | 4.3 | agree | no |
| Slope, degrees | 28.2 | 23.0 | not found | 9.6 | 1.3 | not found | no |
| Width, mm | 33.9 | 28.6 | 34.8 | 0.8 | 1.3 | agree | no |
| Depth, mm | 26.8 | 28.7 | 24.8 | 0.8 | 0.5 | loose | no |
| Tip angle, degrees | 96.2 | 108.2 | 106.5 | 2.7 | 3.0 | agree | no |

All seven starts moved; their distances ended between 8.14 and 9.66, a noise of 1.52, so the fit has several resting places. Against that noise 2 sliders are settled (the old macro and the head's height), 1 is at its limit (the head's width) and 84 are flat. **No measure is trusted.**

**Width, plainly: flat.** Ten sliders drive it and none is settled. The three that carry it, `nose-scale-horiz`, `nose-nostrils-width` and `nose-width3`, each leave it open by about 19 mm; the meshes' distance barely changes as the nose is made wide or narrow. The fit's width is the plain man's because nothing moved it, not because the meshes said so.

What the checks cannot see, and the truth column does: the starts agree closely on length (62.1, spread 1.4) and on width (34.8, spread 0.8), and both are wrong, length halfway to Carl's 73.6 and width not moved at all. **Agreement between starts is not truth.** The checks catch a fit that does not repeat and a slider the data does not hold; a bias shared by every mesh and every start passes them. On Carl the bias is the meshes' (the table above), and the front mesh alone does better on it (length 68.2, back 62.1, width 32.0) but repeats worse (slope and depth not found). The 60° mesh alone names one start, seed 6, that did not move (distance 80.8 to 76.6), and finds no slope.

The pass marks as proposed, and what the readings say of them. The held-out mark of 1 mm is beyond these meshes; "no worse than the true head" is the mark that can be met, and it needs a truth, which a real person has not. The quarter-gap mark for the starts stands. The rule of trust is strict to the point that nothing passes it: with 87 sliders, a dozen or more drive each measure and they trade against each other, so each alone is flat even where the measure repeats. The next form of check 3 is to move a measure itself, hold it, and let every slider settle again, which asks whether the meshes hold the measure and not whether they hold each slider.

**Obama, three meshes, with the expression units, marks from Carl (`--gap`). Exit 1.**

| Left out | Fitted on the rest, their nose | Sliders, mean / largest | Wrapped, mean / largest |
|---|---|---|---|
| front | 1.59 mm | 1.81 / 13.8 | 1.30 / 12.8 |
| three-quarter | 1.51 | 1.46 / 12.8 | 1.31 / 13.3 |
| profile | 1.68 | 2.14 / 11.1 | 1.59 / 9.9 |

Every left-out view fails the 1 mm mark, and each is nearer than any of Carl's: meshes of real photographs agree with each other better than meshes of a drawn head do. The fit stands about as far from the mesh it was not shown as from those it was, so it has not chased one mesh's error.

| Measure | Plain man | Median of 7 starts | Spread | Mark | Starts | Wrapped skin, median | Trusted |
|---|---|---|---|---|---|---|---|
| Length, mm | 51.7 | 51.4 | 0.4 | 5.5 | agree | 52.5 | no |
| Back, mm | 47.5 | 45.3 | 0.3 | 4.3 | agree | 45.7 | no |
| Slope, degrees | 28.2 | 25.6 | 2.8 | 1.3 | loose | 24.9 | no |
| Width, mm | 33.9 | 41.5 | 1.5 | 1.3 | loose | 42.8 | no |
| Depth, mm | 26.8 | 20.8 | 0.9 | 0.5 | loose | 22.9 | no |
| Tip angle, degrees | 96.2 | 107.9 | 2.2 | 3.0 | agree | 105.5 | no |

All seven starts moved and ended between 12.04 and 12.47, a noise of 0.43, a third of Carl's. 13 sliders are settled, 8 at their limit, 66 flat. **No measure is trusted, so none is reported as Obama's.** Length is nearest: five of its six drivers are settled and the sixth, the brows' angle, is at its limit and leaves it open by 1.7 mm, inside its mark. Width has two of eleven settled. The African and the Asian amounts are at their limit of 0 and the distance climbs steeply as either is raised (by 54 and 72): the meshes do not leave the African amount unmoved, they push it out. MakeHuman's African target moves the whole head in a way these meshes do not, which is a fault of the slider and not a reading of the man.

**Jobs, three meshes (front, three-quarter, profile), all with glasses, with the expression units. Exit 1.** Three photographs of the same years were chosen by eye from the collage folders and a mesh made of each; each mesh is recognizably him.

| Left out | Fitted on the rest, their nose | Sliders, mean / largest | Wrapped, mean / largest |
|---|---|---|---|
| front | 2.19 mm | 8.82 / 20.2 | 10.01 / 20.2 |
| three-quarter | 2.72 | 2.91 / 14.5 | 3.28 / 17.0 |
| profile | 4.28 | 2.36 / 11.1 | 3.19 / 11.7 |

The front mesh was never laid: Vision found no face on its drawing, so it has no marks, and the head lies 10.3 px off it. The held-out view says so in one number, 8.8 mm, where the fit's own printout said nothing. The starts end between 17.1 and 21.7, a noise of 4.5, ten times Obama's; slope is not found; 1 slider is settled, 6 are at their limit and 80 flat. **No measure is trusted, and none is reported as Jobs's.** His fit is not a fit yet: the front mesh has to be laid first (the glasses, or the first laying), and the checks run again.

**Where the three people leave the technique.** The checks do what they were made for: they stopped three sets of numbers from being reported as noses, one of which (Jobs) was plainly broken and two of which repeated well enough to be believed without them. They also show where the weakness lies, in this order: the meshes of a drawn head are 2.7 mm from the head; the fit rests in several places; single sliders are too many and too alike for the meshes to hold one at a time; and the eyes, which size every length, are themselves moved by flat sliders. None of this is a reason to trust the wrapped skin more than the sliders without a check of its own: its medians repeat as well or better (Obama's width 42.8, spread 0.2), and no check here says whether they are true.

### Step 9g: can a real nose's measures be read from photographs? Parked (2026-12-18)

One question, five investigations, and the fitter is left alone after it. Every number here is printed by a command that exits 1 where it fails; the logs are `scratch/outside-in/checks/cloud-settled.log`, `tool-settled.log` and `soft-settled.log`.

**1. The accuracy grounding needs.** `atlas yardstick nose/nose.atlas <plain.points> <makehuman/data> --out nose/nose.yardstick` samples the same 400 heads as `atlas population`, sizes each by its eyes, and writes for each of the 20 measures the plain man's value, the mean, the spread, the 5% and 95% points, the least and most, and the mark, a third of the spread. The marks: length 1.17 mm, back 1.90, protrusion 1.27, depth 2.07, width 2.10, width at the wing feet 2.07, bridge top 0.59, bridge middle 0.96, tip width 0.93, hump 0.94, root angle 2.65°, tip angle 6.92°, base angle 8.23°, slope 1.80°, tip above level 6.60°, nostril length 1.52 mm, nostril width 0.63, nostril axis 4.61°, columella's share 0.027, width over length 0.044. Eight measures, taken greedily by how much of the region's point spread each adds, carry 80% of what tells one nose from another: nostril length, width, length, back, protrusion, slope, hump and tip width. All 20 carry 89%. The limit: the spread is the sliders' own, sampled at 0.4, and not a measured population of people.

**2. Fit or mesh, and a third fault nobody had named: the laying.** `facefit cloud` writes Carl's true skin as 1.2 million points, turned and sized by chance (three clouds, three seeds; 300,000 points gave Vision no face). The first runs on them failed for a reason that was neither the sliders nor the mesh. Carl's own head laid on a cloud of his own skin stood 2.9 to 6.2 mm off over the nose, where it should stand at nothing. Two causes, both in the laying: it was given 12 rounds and needs about 300 to settle (no marks: 2.8 mm after 12 rounds, 0.29 to 0.50 after 60, 0.25 after 300, which is the cloud's own grain); and Vision's marks at their weight of 0.35 pull it 3 to 6 mm off even when it has settled (under the right laying the marks stand 6 to 17 px from the skin points the table gives them). A second form of the same fault stopped the sliders dead: after each trial step the head was laid again for 4 rounds, and since a step sizes and moves the head whole as well as shaping it, a good step read as a worse fit and the fit did not move from the plain man at all.

The brief for this step said not to improve the fitter unless an investigation could not give its number without it. That is the case here and only here: through a laying that is 3 mm wrong on a perfect mesh no number below means anything. Three changes, none a new stage and none a tuning of the line search or the ridge: a laying runs until it settles (at most 300 rounds, stopping when three rounds change nothing); the marks' weight is a flag, `--mark-share`, run here at 0; and the laying after a trial step is given 60 rounds, `--step-rounds`. Everything that follows is under those.

With them, on the perfect clouds: the true head lies 0.25 mm off each; from the plain man the sliders go from 6.6 to 0.18 (squared px) in 12 rounds, and five of seven starts end there. **The slider fit does recover Carl from a perfect mesh**, with a limit: two of the three starts from random sliders stop at 7.2 and 7.7, so the starts check still fails and a fit has to start from the plain man. Carl is also a head the sliders made, so this says nothing of a nose the sliders cannot make.

**3. The measures without the sliders.** The wrap from the plain man with no slider fit is not the main road: on the perfect cloud it reads Carl's length 10.3 mm short and his back 9.9 mm short, and repeats that. It follows the mesh's surface but its named places do not slide along the surface to where Carl's are, so a nose much longer than the plain man's is read near the plain man's length. The sliders, which move the places as a face moves them, read the same cloud's length 1.1 mm short. The eyes Vision reads on a mesh are no ruler either: against the true distance between the eyes they read 0.90, 0.94 and 1.05 on the three perfect clouds and 0.98 to 1.17 on the tool's meshes. The mark on length is 1.6% of it, so every length in mm sized that way is outside its mark before anything else goes wrong.

**4. A truth the outside tool sees as a face.** Carl drawn matte, with no highlight, under a soft frontal light on a clear ground at the front, 30° and 60° (`scratch/outside-in/atlas/soft-carl/`), and a mesh made of each. The tool makes a face of each (looked at: a clean head, its crown cut open because the head touched the picture's top). Carl's true head, laid without marks, stands 2.46, 2.27 and 1.97 mm from them over the nose, against 2.37, 1.95 and 2.38 mm for the glossy pictures of step 9f, and each mesh is the head stretched by 2% to 10% across against up and down. Neither set is under 1.5 mm. **Drawn heads cannot serve as this tool's truth meshes at that mark**, and the lighting is not why. Step 9f's 2.7 mm was partly the laying; the meshes' own error is 2.0 to 2.5 mm. What a drawn head cannot say is whether the tool is this far off on a photograph of a person; Aldo and Ben are drawn heads too and would say the same thing. Only a head with both a true surface and real photographs can: a freely licensed scan with its photographs, its license checked against MIT before it is fetched.

**5. The decision.** Each measure's mark, and the median's error against Carl's truth over seven starts, by the slider fit and by the wrap from the plain man, on the perfect clouds and on the tool's two sets of meshes. `*` marks the eight a likeness needs; bold stands inside its mark.

| Measure | Mark | Sliders, cloud | Sliders, tool glossy | Sliders, tool soft | Bare wrap, cloud | Bare wrap, tool glossy | Bare wrap, tool soft |
|---|---|---|---|---|---|---|---|
| *length, mm | 1.17 | **-1.10** | -2.55 | -6.89 | -10.26 | -13.90 | -5.96 |
| *back, mm | 1.90 | **-0.46** | -5.67 | -7.62 | -9.87 | -14.43 | -9.02 |
| *protrusion, mm | 1.27 | **-0.50** | +2.81 | **+0.84** | -2.01 | -4.01 | **-0.21** |
| depth, mm | 2.07 | **-0.70** | **+1.35** | **+0.38** | **+1.79** | **-1.92** | +3.60 |
| *width, mm | 2.10 | **+0.72** | +7.13 | +5.35 | +2.50 | +5.14 | +3.89 |
| width at the wing feet, mm | 2.07 | **+1.24** | +10.13 | +9.16 | +6.85 | +9.04 | +6.83 |
| bridge top, mm | 0.59 | **+0.46** | +1.48 | +1.44 | +3.28 | +2.79 | +2.25 |
| bridge middle, mm | 0.96 | +1.28 | +4.78 | +5.56 | +3.49 | +2.66 | +4.87 |
| *tip width, mm | 0.93 | +1.07 | +2.77 | +2.60 | +2.06 | **+0.56** | +0.94 |
| *hump, mm | 0.94 | +1.70 | -2.38 | -1.21 | +2.30 | +1.39 | **+0.24** |
| root angle, deg | 2.65 | **+1.36** | -3.38 | **-1.43** | +24.45 | **-2.20** | **-2.00** |
| tip angle, deg | 6.92 | **-1.17** | **+3.90** | **-0.23** | **+1.25** | +9.63 | +11.47 |
| base angle, deg | 8.23 | **+0.57** | +8.47 | +19.07 | +20.57 | +49.92 | +53.92 |
| *slope, deg | 1.80 | +4.11 | **-0.53** | **+0.74** | **+0.13** | +2.03 | +4.93 |
| tip above level, deg | 6.60 | **+3.24** | **+3.33** | **+0.26** | **+1.31** | +12.00 | +16.54 |
| *nostril length, mm | 1.52 | **-0.48** | +3.59 | +2.56 | **+0.98** | **-1.31** | **-0.02** |
| nostril width, mm | 0.63 | -0.85 | +1.55 | **-0.34** | -0.75 | -1.55 | -1.41 |
| nostril axis, deg | 4.61 | **+0.80** | +7.55 | +6.42 | **+3.27** | +9.70 | **+0.70** |
| columella's share | 0.027 | **-0.003** | +0.049 | +0.047 | **-0.013** | **-0.006** | **-0.027** |
| width over length | 0.044 | **+0.016** | +0.114 | +0.120 | +0.105 | +0.180 | +0.093 |

A median inside its mark is not a measure that reads: the check also asks that the starts and the held-out views agree within the mark, and by that rule no route reads more than two of the 20 on any set, and none reads the eight. On the perfect cloud the sliders' medians stand inside the mark for 15 of the 20 and for five of the eight (length, back, protrusion, width, nostril length); on the tool's meshes for four and seven of the 20 and for one and two of the eight. The tool's meshes read Carl's width as 34 to 36 mm where it is 28.6 and the plain man's is 33.9: the tool draws an unusual nose back toward a usual one.

**Verdict: Park.** The links, in the order they fail:

1. **The outside tool's meshes** are the main fault. They stand 2.0 to 2.5 mm from the head over the nose, whole-head stretched by up to 10%, and pull a narrow nose 5 to 7 mm toward the average, against marks of 1 to 2 mm. Nothing after them can mend that.
2. **The ruler.** Vision's eyes on a mesh are up to 17% off, and 10% off on a perfect cloud, and a mesh from this tool has no true size. Lengths in mm cannot stand inside marks of about 2%. Ratios and angles do not need a ruler, and are the only measures that could survive this link.
3. **The laying** was a fault and is mended as far as this step needed. One part is not: the held-out stage lays a fitted head on the mesh it was not shown from where the plain man lay, and on the perfect clouds that puts a head fitted to 0.3 mm at 3 to 4 mm off. The held-out column is therefore not to be trusted for a fitted head until that laying starts from the fit's own.
4. **The wrap** from the plain man does not read lengths, on any mesh.
5. **The sliders** are the one link that holds on a perfect mesh, from the plain man's start, for a head the sliders can make.

What would have to change for a Go: a source of meshes true to about 1 mm over the nose and of known size (several photographs solved together, a depth camera, or a scan), judged first against a scanned head that has photographs; a ruler that is not Vision's eyes; and the held-out laying started from the fit. Obama and Jobs were not run again and Jobs's front mesh was not laid, since nothing read from them could stand inside a mark.

**What the inside-out work takes from this.** The nose's yardstick is written, `nose/nose.yardstick`: for each of the 20 measures the plain man's value, the population's mean, spread and range, the mark, whether a likeness needs it, and the main axes of variation (the first is depth, nostril length, slope and the columella's share, 26%; the second the widths, 20%; the third the base and tip angles and the back, 16%; the fourth length, 8%; eight axes hold 89%). The nose's Measure step in `parts/` can read it as it stands. A particular person's nose is not grounded by photographs yet; the generic nose and its range are.

### Step 9h: the nose's targets, and the exam that scores a Liven nose against them (2026-12-18)

The fourth piece of the yardstick, and the command the nose's Design asked for (`parts/nose.md`, section 4, "The exam"). The log of every number here is `scratch/outside-in/checks/exam-proofs.log`.

**The targets.** `atlas targets nose/nose.atlas <plain.points> <makehuman/data> --out nose/targets --people carl=…,aldo=…,ben=… [--members <dir>]` writes twelve noses into `nose/targets/`:

- `plain`, the plain man.
- Both ends of each of the yardstick's four main axes, two spreads from the plain man, made from the 20 nose sliders alone. The same 400 heads are sampled as the yardstick's, for the same axes; for each end the sliders are found, each held to -1…1, that put the nose two spreads along its axis and nowhere along the other seven of the first eight. Held to all 20 measures at once the sliders ran out early, which the first run showed. An end is named for its axis's heaviest measure: `axis1-less-depth` and `-more-`, `axis2-…-width-at-the-wing-feet`, `axis3-…-angle-at-the-base`, `axis4-…-length`. Seven ends stand 1.92 to 1.99 spreads out and within 0.03 of nothing on the other three axes; `axis3-more-angle-at-the-base` stands at 1.55, where a slider reaches its limit, since the plain man is already past the mean on that axis. The command exits 1 where an end is more than a quarter short.
- `carl`, `aldo` and `ben`, the three drawn people, each sized by the eyes. They are far from every axis's two spreads in their own ways: Carl stands 4.9 spreads along the length axis.

A target is the atlas's region and a margin: the fringe, the places, and one ring of faces more, 819 points and 746 faces of which the region is 343 points, one sheet with no point on two fans. Each is three files: `<name>.points`, the surface in the points format with an `mm` line and `region` lines; `<name>.places`, the 28 places with their coordinates; `<name>.measures`, the 20 measures. `targets.tsv` lists them, each with its distance from the plain man, its place along the four axes and its sliders, and carries the mark. With `--members` each target is also written as a cast member, a cage whose points carry the places' names, and `sheet.liven` draws them all.

**The sheet**, `scratch/outside-in/targets/sheet.png`, drawn by `liven still`: each target from the front, in profile and from 60 degrees below. Looked at whole and in crops at full size. Every one of the twelve reads as a nose on its patch of face. The two ends of each axis differ in the picture: flat and short against long and hooked (axis 1), narrow against broad (axis 2), a drooping tip against an upturned one showing its nostrils (axis 3), short against long (axis 4, the least of the four, plain in profile and slight from the front). Carl's is long and narrow, Aldo's hooked and deep, Ben's broad and flat. What is wrong in the picture and is the drawing's, not the targets': the margin's edge is ragged, being whole faces; in profile a dark sliver stands at the brow, the inside of the patch's far half; and the deep noses throw a hard shadow over one nostril, the light being from the upper left.

**The exam.** `tools/exam.swift`, `exam score <member.toml> <target.points>`. It reads the member as Liven draws it: `liven measure <member> --points`, added for this, prints every surface's vertices and triangles in the member's own space from `Scene.surfaceReading`, and for a cage each named point at the vertex that stands at its place on the smoothed surface (`SurfaceReading.Surface.named`). The member's file is never parsed. A member names a place by naming a cage point as the target does; `--places` gives a member's places where it does not, as cage points' names or as points set down on the drawn surface. The member is laid on the target by the places both name, a turn, one scale and a move by least squares. Then two distances over the region, each from samples no more than 1 mm apart weighted by area: from the target's region to the member's surface, and from every part of the member whose nearest point of the target is in the region back to the target. The mean is the two means' mean and the largest the larger. The 20 measures are read on both from the places in the target's frame, the hump and the depth from where the middle plane cuts each surface, and with `--yardstick` each is set against its mark. It exits 1 where the mean or the largest is over the mark, and 2 where fewer than four places are shared. Nothing on the member's side is MakeHuman's, and nothing on the target's side but the file format: a target is a surface, a region and named places, so a dog's from a photograph's mesh serves the same way.

**The mark: mean 0.287 mm, largest 1.201 mm**, written by `atlas targets` into `targets.tsv`. Each is half the least distance between any two of the twelve targets: the nearest two by the mean are `plain` and `axis4-more-length`, 0.573 mm apart, and by the largest `plain` and `axis3-more-angle-at-the-base`, 2.401. The reason: a nose nearer a target than half its distance from the nearest other target cannot pass as two targets at once, and under any looser mark one setting could pass as both. A third of a spread, the yardstick's rule for a measure, was tried first and gives 0.10 mm, which is the 0.09 mm the plain man's own target reads when Liven smooths it (below), so it would have been a mark on the smoothing and not on the nose.

**The three proofs.**

1. *A target against itself reads zero.* `plain` against `plain`: mean 0.000, largest 0.000, all 20 measures equal, exit 0. Each of the twelve against itself after a turn, a scale and a move by chance (`--jolt`): 0.000 and 0.000. And through Liven: the plain target written as a cast member, smoothed and drawn by the engine, read back through `liven measure --points` and laid by its 28 named cage points, stands 0.091 mm from its target at the mean and 0.650 at most, and passes. That is the floor: the smoothed surface stands a little inside the cage's points, and it moves one measure, the columella's share, 0.029 against a mark of 0.027.
2. *The plain man against an axis end reads the known distance.* `atlas targets` works each target's distance from the plain man out by the same rule in its own code, with its own laying (the turn by iteration where the exam's is by Jacobi's turns). The eleven agree to 0.001 mm: `axis1-less-depth` 1.861 and 6.546 by both, `axis1-more-depth` 1.143 and 7.370, `axis2-less` 1.695 and 5.420, `axis2-more` 1.429 and 4.909, `axis3-less` 1.075 and 4.763, `axis3-more` 0.763 and 2.401, `axis4-less` 0.840 and 3.248, `axis4-more` 0.573 and 2.415, Carl 1.858 and 5.420, Aldo 1.276 and 5.037, Ben 2.139 and 5.840.
3. *The maquette gets a score, and fails.* `exam score notebooks/nose/maquette/nose.toml nose/targets/plain.points --places nose/maquette.places --yardstick nose/nose.yardstick`: laid by 26 places at a scale of 0.1999, the places then 4.47 mm from the target's at the mean and 9.01 at most (the lip); **mean 0.958 mm, largest 4.382 mm near the right nostril's pit, against 0.287 and 1.201; exit 1.** Twelve of the 20 measures are over their marks: the back 4.2 mm short, the protrusion 3.1 mm long, the bridge 3.9 mm too wide at the top and 2.4 too narrow in the middle, the angle at the base 28 degrees open, the nostril 9 mm short and its axis 18 degrees off. Against the other eleven targets it reads 1.09 to 2.37 mm, so the plain man is the one it is nearest. With no places given the exam refuses it, exit 2.

Limits, plainly:

- **The maquette's places are a reading, not the maquette's own.** Its cage names points by row and column, so `nose/maquette.places` says which point stands for which place, chosen by reading `cage.spec` and the points as drawn. The laying, and so the score, rides on that choice, most of all for the wings' feet and the nostril's four rim points. The 0.96 mm is fair as an order of size and not to the tenth. A member that names its own places, as Design asks, has no such doubt.
- **One scale is free**, so the exam says nothing of size: a nose a fifth too large reads as the same nose. Its size is the head's to hold.
- **The laying is by places alone.** A member whose places are set badly scores badly though its surface be good. No fitting of surface to surface follows the laying, by design: it would hide a misplaced place.
- **A target's surface is MakeHuman's cage, flat between its points**, and a smooth surface through the same points stands 0.09 mm from it at the mean. No score below about 0.1 mm means anything.
- **Only a cage's points carry names** through `liven measure --points`. A skin made as a loft, a wrap or rings in space names no place yet, and needs `--places` with coordinates.
- **The 20 measures are the nose's**, written into the exam as they are into the atlas, and read wherever the places are named; the distance asks for no measure. A dog's or a horse's nose is scored by the same command given the same named places on its target; whether all 28 places exist on a horse is not tried.
- **The targets' range is the sliders'**, as the yardstick's is, and the three people are heads the sliders made. One axis end stops at 1.55 spreads. MakeHuman's nostril is a dish, so every target's is; the maquette's hole reads against it as up to 4 mm.
- **The mark is the loosest that still tells the targets apart**, and is three times the floor. It says nothing of whether a nose that passes reads as a nose: the cold look stays the judge.
- The exam tries every triangle near the target against every sample, which took a few seconds on the maquette's 82,000 triangles; a much denser member will want a grid.

**Changed the same day (the user's decision): the exam does not read inside a nostril's rim.** The maquette's nostril is a hole and a real one is a tube, and against either MakeHuman's dish cannot be met: the plain target with each dish cut out along its rim, and nothing else changed, read 0.113 mm at the mean and 4.988 at most against itself, the pit standing 4.44 mm from the nearest rim point, so no nose with an open nostril could have passed the largest mark. `openings` in `atlas.swift` finds the points inside each rim, those reached from the atlas's `nostril-pit` along the faces' edges without crossing its `nostril-r` or `nostril-l` line, 38 a side; `atlas targets` writes them as `open` lines in every target, and a face that touches one is out of the region, for `exam score` and for the distances the mark is made from. The rim is still read. The region is then 440 triangles of 1,492 where it was 620. **The mark is now mean 0.285 mm, largest 1.201**, between the same pairs. The proofs again: `plain` against itself 0.000 and 0.000, and after a jolt; `plain` with its open faces cut out against `plain` 0.000 and 0.000, exit 0; `axis4-more-length` against `plain` 0.570 and 2.415, and `axis1-less-depth` 1.958 and 6.546, as `targets.tsv` has them. **The maquette now reads mean 0.900 mm and largest 3.386, near the base.** The motion fields carry no `open` line and `exam motion` reads them as before. Everything above this paragraph is as first written, with the first mark and region.

### Step 9i: the nose's motion fields, and the exam that scores a muscle against them (2026-12-18)

The last piece of the nose's yardstick. `atlas motions nose/nose.atlas <plain.points> <makehuman/data> --out nose/motions` reads MakeHuman's 34 expression units (CC0, `targets/expression/units/caucasian`) on the plain man and keeps each that moves a point of the nose's region by more than **0.5 mm**. The threshold is under the smallest mark of the yardstick (0.59 mm) and the 0.65 mm that Liven's smoothing already costs a target, and four steps of the unit files' own precision (0.127 mm), so nothing kept is noise and nothing dropped could be scored.

**The units found: 24 of 34.** The ten dropped move the region by 0.00 mm: the six eye units and the brows' outer four. Kept, with the largest move of a region point in mm: the six nose units (`nose-left-` and `-right-dilatation` 1.36, `nose-left-` and `-right-elevation` 5.04, `nose-compression` 1.70, `nose-depression` 4.10), four brow units (`eyebrows-*-down` 2.28, `-inner-up` 0.90, at the root alone), thirteen mouth units (`mouth-part-later` 9.67, `mouth-elevation` and `mouth-depression-retraction` 7.72, `mouth-open` 4.53, `mouth-upward-retraction` 4.51, `mouth-pursing` 3.81, `mouth-compression` 3.76, `mouth-protusion` 2.76, `mouth-corner-puller` 2.42, `mouth-eversion` 1.40, and `mouth-depression`, `-parling` and `-retraction` 0.90) and `neck-platysma` 1.22. Four pairs pulled together are fields of their own (`nose-both-dilatation`, `nose-both-elevation`, `eyebrows-both-down`, `eyebrows-both-inner-up`), and the pinch, which has no unit, is a field made from the flare (below), so `nose/motions/` holds **29 fields**. Each is the targets' sheet (819 points, the region's 343 and its margin) at full strength with a `d` line for each point moved, the 28 places' moves and the 20 measures' changes beside it; `motions.tsv` lists all 34 units, each field's reading and its mark. The nose units' place readings are the same in MakeHuman's three sets; over the whole region the sets differ by up to 1.1 mm on the nose units and 5 mm on a mouth unit.

**Coverage.** Section 3 of `parts/nose.md` rules five motions from photographs.

| Motion | Unit that carries it | The unit's numbers | Section 3's ruling | Which to trust |
|---|---|---|---|---|
| Flare | `nose-both-dilatation` | 1.065 times wider across the wings, each wing out 1.1 mm, nostril 1.06 mm wider, back and tip still | 1.07 to 1.24, plain 1.15, about 2.4 mm a side | The photographs for size: the unit is about half strength, just under the range's low end. The unit for the pattern, which agrees. Score with `--strength fit` and hold the size by the width's ratio. |
| Sneer | `nose-both-elevation` | wing's foot up 0.094 of its way to the eyes' line, 1.07 times wider, the wing's foot moved 5.0 mm | 0.04 to 0.25, plain about a sixth | Both agree on the lift, the unit toward the weak end; `mouth-elevation` adds 0.141, and the two together reach 0.235. The unit has no line on the side wall and no bunching at the root, and section 3 holds that the lines matter more than the lift: the photographs for those. |
| Pinch | **none** | `nose-compression`, despite its name, moves no wing (0.00 mm): it pulls the root's skin down | seen, not ruled | No unit. `nose-both-pinch` is the flare reversed and pulled 2.05 times, so each wing goes in 2.25 mm, a quarter of the nostril's width, as the movers table asks: 0.87 times as wide, the nostril 0.78. Inferred, and its file says so; one render pair stands behind it. |
| The root's line | `nose-compression` (root down 1.4 mm), `eyebrows-both-down` (the root's top 2.3 mm) | skin slides, no line: the mesh has no crease | a line appears, nothing moves far enough to rule | The unit for the direction of the slide; the photographs for the line, which no field holds. |
| Smile | `mouth-corner-puller` | 1.035 times wider, wing feet 2.0 mm further apart, tip still (0.00) | 1.10 times wider, joinings about 4 mm apart, tip dips about 2 mm | The photographs, measured on fifty people: the unit is a third to a half of the widening and has no tip dip at all. The unit for where the wing goes, up and out. |

One more that section 3 left out: `nose-depression` draws the lower nose down (wing feet 3.0 mm, base 1.8, tip 0.6), a tip depressor the Design may want.

**The sheet.** `--sheet` draws each of the 29 at rest and at full, from the front and at three-quarters on the plain man's head, with the moves as arrows (`scratch/outside-in/motions/sheet.png`). Looked at whole: every unit reads as its motion; the flare is slight but there; the sneer lifts the wing and shades the side wall with no line; the smile barely widens the wings and the tip stands still; `nose-compression` is near invisible. Its faults: a pair's three-quarter side is one side only, the arrows are drawn from the front alone, and the skin is glossy.

**The exam.** `exam motion <member.toml> <field.points> --param <name>[=<end>]` reads the member twice as Liven draws it, at rest and with the param at its end (two `--param`s pull a pair together), lays it at rest on the field's rest by the shared places as `score` does, and at every point of the field's region sets the member's move at its nearest point against the field's. The miss is the length of the difference in mm, the mean by area and the largest. It prints the strength of the field the member's move fits best, the places' moves and the measures' changes on both. `--strength <k>` or `fit` scores against the field at that strength, the marks times it; a fitted strength under a quarter fails. Exit 1 over the mark, 2 where it cannot read or lay the member. Nothing on the member's side is MakeHuman's: a field is a surface, a move for each point and named places.

Four things keep the score to the muscle:

- *A move of the whole member comes out.* The places the field holds still are read at rest and at the end; where a turn and a move explain more than half of how far they went, that is taken out before anything is scored. A flare with the head turned 3 degrees reads 0.030 and 0.249 mm, as with the head still (0.029 and 0.249); the turn alone still fails as no motion.
- *The nearest point is on the facing side*, so the inside of a fold is not read for its outside.
- *A field goes on any target.* `--on <target.points>` adds the field's moves to that target's rest, since MakeHuman adds the same offsets to any head. Carl's own head against the flare put on Carl reads 0.033 and 0.220 mm and against the sneer 0.180 and 0.642, both passing; with places set down wrongly the same head fails at 0.150 and 1.133.
- *Size is ruled by photographs.* `nose/nose.rulings`, written by hand from section 3, holds each motion's numbers as ranges, and `strength <field> fit` where the field's own size is not to be trusted; `exam motion` reads it by default and fails a muscle outside a range. So the field judges where the skin goes and the photographs how far: MakeHuman's own flare passes its field and fails the ruling (1.060 times wider against 1.07 to 1.24); pulled 2.3 times it passes both (1.137). Its sneer passes both (the wing's foot up 0.096). Its smile passes its field and fails all three rulings (1.036 times wider, feet 1.8 mm apart, tip still). The flare pulled back 2.05 times passes the pinch's field and ruling; the flare itself against the pinch's field fails.

Beside the mean over the region it prints the mean over only the points the field moves, with the miss as a share of the move: 11% for the flare's floor, 7% for the sneer's.

**The mark** is each field's own, in `motions.tsv`: **half its distance to the nearest other field, rest counted as a field**, by the mean and by the largest. A muscle inside it is nearer its own field than any other motion or no motion at all, which is the loosest mark that still tells the motions apart, the rule the targets' mark follows. For the flare it is 0.054 mm mean and 0.680 largest (nearest is rest); for the sneer 0.322 and 1.433; `nose-compression` 0.066 and 0.851; `nose-depression` 0.573 and 2.050; `mouth-corner-puller` 0.113 and 1.142.

Proofs, in `scratch/outside-in/checks/motion-proofs.log` and, for the four things above, `motion-proofs-2.log`:

1. *A field against itself* as points reads 0.000 mm, exit 0; rest against the flare's field reads the field's own size, 0.215 and 1.360 mm, exit 1.
2. *The floor.* MakeHuman's head as a member (`mhhead --muscles`), each unit's param scored through Liven against its own field: 25 of 26 pass, with means from 0.003 to 0.141 mm. The flare reads 0.029 and 0.249 against 0.054 and 0.680, the sneer 0.106 and 0.603 against 0.322 and 1.433. `mouth-compression` fails its own largest, 1.53 mm over 1.21 by the nostril's back. It is not the wrong sheet being read (no point changes with the facing rule); the unit moves 20 points of the region by up to 3.8 mm, a fold the smoothed surface rounds. It is the mouth's unit and the mouth's to settle.
3. *Wrong and idle muscles fail.* The right flare against the left's field 0.214 and 1.360 mm; the sneer against the flare's field 1.21 and 4.40, and still 1.21 at the strength it fits; an idle param 0.215 and 1.360; the flare at half against the field at full 0.115 and 0.766; at half against half it passes at 0.014. With no places, exit 2.

`atlas targets` run again after the change writes `nose/targets/` byte for byte.

Limits, plainly:

- **No field holds a line or a crease**, and none can: MakeHuman's mesh has no crease to move. The sneer's lines on the side wall and the root's line want a check of their own, the surface's bend along the atlas's named lines at rest and at the end, ruled by photographs. It is not built; it is built when the nose's Design reaches the sneer.
- **The pinch's field is inferred**, the flare run backwards, and one render pair stands behind its size. It says which way the skin goes and is replaced when a pinch is measured.
- **The smile's and the pinch's ranges are mine**: section 3 gives each one number, and the range is that change with half of it either side.
- **A member must be one surface point for point at rest and at its end.** A cage, a morph and a loft with carried regions and a moving relief are: the blink egg reads 65,781 points and 79,437 faces at every setting of its param. A member that is not is refused, exit 2.
- **A field on another target moves it by the plain man's offsets**, which is MakeHuman's own rule and not a measurement of that nose. The level a rise is measured toward is the plain man's too.
- **The places must sit on the member.** Places set down from another frame fail a good muscle, as Carl's proof shows; a member names its own, or `--places` gives them in its own space.
- **The measures and rulings are the nose's**, as the atlas's are. The field's format, the miss and the kinds of ruling ask for none: a dog's or a horse's field is a surface, its moves and its named places, from any source, and its rulings its own file.

## Open questions

- Answered 2026-12-17: MakeHuman's head, drawn lit in Liven, reads as a head. The user has not yet looked.
- Can the engine draw a mesh of that size, and move more than 16 of its shapes at once? `SurfaceMorph.most` is 16.
- How far from true can a camera start and still be found?
- What reads a mark in a profile, to hold its camera, now that Vision's points there are not to be trusted?
- How many of MakeHuman's 1,280 sliders can be fitted at once, and does the fit stay stable with all the face's sliders free? 26 were fitted here.
- What stands in for sliders on an animal, where no library of them exists? Step 7 suggests an answer: the differences between meshes of many animals of a kind, each made from a photograph.
- How is a mesh cut into its parts (trunk, head, each leg, each ear, the tail) with no hand's help?
- The model invents width. Does a second photograph from the front or above, fitted to the same kind, pin it?

## What is next

Step 9i made the nose's motion fields and `exam motion` (2026-12-18), so the nose's yardstick is whole: map, atlas, population, targets and fields. Its Design names its muscles against `nose/motions/` and `nose/nose.rulings`: flare, sneer, smile and pinch have a field and a ruling each, and the lines have photographs alone until a crease check is built. No more judge is to be built before a nose passes `exam score`. Step 9h made the nose's targets and its exam (2026-12-18). The nose's chain in `parts/` resumes at Visualize with an exam to run: `exam score` against `nose/targets/`, which the maquette fails at 0.96 mm against a mark of 0.29.

Step 9g parked the reading of a real person's nose from photographs (2026-12-18): the outside tool's meshes are 2.0 to 2.5 mm from the head and have no true size, and no measure reads inside its mark. The fitter is left as it is. The nose's yardstick is written at `nose/nose.yardstick`, and the inside-out nose resumes from it at the nose's Measure step in `parts/`. The photograph route is taken up again only with a better source of meshes, tried first against a scanned head that has photographs. The paragraph below is kept as it stood before that decision.

The retarget above governs from 2026-12-18: the route is the nose's yardstick, then the inside-out nose built against it. The landmark map's first run (step 9a) and the nose's atlas (step 9b) are made, and a population sampled from the sliders (step 9c). The round with real people is open and its fit does not yet pass its own test or its three checks (step 9f): next there, a check that moves a measure and lets the sliders settle again in place of the sweep of single sliders; a scale that does not ride on the eyes; fewer resting places for the fit; Jobs's front mesh laid; and a second drawn person whose meshes are nearer the head than Carl's, or the same checks against a scanned head, so the truth column is not limited by the meshes. Still open from step 9c's order: the pictures chosen by rule and by looking, shape from edges with face points for the camera alone, sizes against the distance between the eyes, and the fit passed on drawn people before any photograph is measured; then the other four people, a real population from portrait sets, and a look at primates. After that: (d) the targets and the motion fields; (e) the nose's baton in `parts/` taken up again with the yardstick as its Measure. The look of the MakeHuman head in step 8 waits behind these.

Step 8 changed it again, and what follows it comes first. The route to a person who moves: MakeHuman's head as the template, a person a file of sliders, `mhhead` the member, and the member animated in a movie. Next on that route, in order: (a) the look, in the Neomod manner and not a glossy lit skin: its tones, brows, lashes, hair and an eye with a highlight; (b) the muscles held inside what a face takes, each person's sum limited, and the person files kept away from the sliders' extremes; (c) the mouth's inside lit and the teeth seen at a distance; (d) speech, the mouth shapes MakeHuman's units give, driven from a narration's words; (e) the body below the neck by the same tool; (f) the skull seated under the skin, if a form on the surface or a motion needs it. The photograph route below is parked until a person must be a particular person.

Step 7 changed the route. The pipeline it points to, each stage with what is proved and what is not:

1. **Photograph to mesh.** `collage shape`, one photograph that shows the subject's length square on. Proved for a dog and a head.
2. **Mesh to a naturalistic Liven member.** `mesh remesh` and `obj2cage`. Proved for the dog as one rigid cage; it passed its gate.
3. **The mesh cut into parts.** Trunk, head, each leg, each ear, the tail, each a surface of its own with a joint where it meets the next. Not started, and the next thing to build: it is what lets the naturalistic member move, and what a kind is made from.
4. **The kind is the mesh.** Its params deform the mesh's own surface (step 7e), and it is simplified toward Neomod from that surface, gated at each simplification, never replaced by blocks. Its norm comes from what is seen to differ between meshes of several dogs of several breeds (step 6's norm and differences, measured in 3D).
5. **The caricature.** The norm plus a subject's differences times a strength, as step 6 says. Unchanged.

Next, in order: (a) gate step 7e's sheet; (b) find how to simplify the mesh in the Neomod manner, a dial from the full surface to its large forms with chosen details kept crisp, drawn in enamel and gated; (c) cut the mesh into parts and rig it from the outside in, the face first: a blink, a sneer of the nose, the mouth opening; (d) the same on the man's head; (e) meshes of four or five breeds for the norm and the exaggeration.

Step 6 as first written, kept for its test, which still stands:

A small proof of the caricature route on something that is not a human face:

1. **A kind.** One Liven member in the Neomod manner, built of a few large blocks, with six to eight named params of its large forms.
2. **A norm.** The kind's average setting, measured from photographs of ordinary examples and not guessed.
3. **A measurement.** Two or three subjects, each measured from photographs by Vision's mask and by fitting the kind's own params to the outline, as the pawn was in step 2.
4. **An exaggeration.** Each subject drawn as the norm plus its differences from the norm times a strength, at a few strengths.

The test is recognition: a blind critic shown the drawings and the subjects' names, or photographs, matches each drawing to its subject. It runs before the user sees anything.

Steps 3a to 3c stay on record above for what they found. Their tools (`fit`, `mask`, `target`, `overlay`) carry over, and `obj2cage` does after all, for meshes made from photographs; MakeHuman's mesh does not.


**2026-12-18, the nose's maquette is the target.** `tools/gridfit.swift` fits a mirrored grid cage to a target with the atlas's places pinned (`gridfit <seed.points> <faces.toml> <target.points> <cage.places> <out.points>`). On the nose, a grid of 14 rows by 9 columns passed `exam score` (mean 0.181 mm, largest 0.892, twenty of twenty measures) and drew a worse nose than the target: the number does not see a square rim or a fold. The parts chain's new `target` method takes the other road, the target's own mesh as the member's cage (`parts/tools.md`, "The maquette"), which `exam score` reads at mean 0.092 mm and largest 0.646. The fitter is kept for the day a coarser cage is wanted under a target; it is no part of the chain.

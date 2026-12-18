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

The retarget above governs from 2026-12-18: the route is the nose's yardstick, then the inside-out nose built against it. Next, in order: (a) the landmark map, a tool that draws heads at known turns, runs Vision and records each point's place on the mesh by angle with its error; (b) the nose's atlas, its region, named places and measures on MakeHuman's mesh; (c) the population, the norm, spread and axes from sampled heads; (d) the targets and the motion fields; (e) the nose's baton in `parts/` taken up again with the yardstick as its Measure. The look of the MakeHuman head in step 8 waits behind these.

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


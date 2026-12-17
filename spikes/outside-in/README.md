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

## Where it stands

| Step | State | Result |
|---|---|---|
| 1. Recover a known setting from the model's own pictures | done | Works with cameras known; with cameras unknown it needs a feature inside the outline |
| 2. Fit a rigid thing to a real photograph | done, one photo | A chess pawn to 0.66 px rms; a solid in views the photo did not show |
| 2b. Perspective camera; a second photo of the same thing | not started | |
| 3a. Survey the open 3D sources | MakeHuman done; the rest not started | MakeHuman's license read and its data in hand |
| 3b. Bring one template into Liven and draw it | done for MakeHuman's head | Reads as a head from every view; its sliders and expressions work |
| 3c. Fit a template's params to photographs of a head | next | |
| 4. Rig a fitted surface | not started | |
| 5. A second kind of thing (an animal) | not started | |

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

## The tools

All Swift, each one file, built with `swiftc -O <file> -o .build/fit/<name>`. Trials, photographs and pictures are in the ignored `scratch/outside-in/`.

| Tool | What it does |
|---|---|
| `tools/fit.swift` | Recovers a movie's params from pictures. The movie is a template with `{{name}}` holes; each trial is drawn by `liven still --no-ground`, read as numbers (the outline's reach along rays, its left and right edge on rows, the box of a named inside color) and moved by Levenberg-Marquardt. A `--cell-param` is a value per view, all views stepped in one draw. |
| `tools/mask.swift` | Lifts a photograph's subject off its background with Vision's `VNGenerateForegroundInstanceMaskRequest`, and prints the 24 rows where its outline turns most, a first guess at a turned thing's rings. |
| `tools/face.swift` | Prints what Vision's `VNDetectFaceLandmarksRequest` says of a photograph's faces and draws its points on the photo. |
| `tools/obj2cage.swift` | Writes part of an OBJ mesh as a cast member whose meshes are cages: the groups named, above a height, with MakeHuman targets added at the weights given, scaled to 240 tall. |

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

### Why one photograph is not enough, and what fills the gap

One photograph does not fix a shape in depth. Every system that makes a face from one photo fills the gap with a prior learned from many 3D examples. Steps 1 and 2 had no prior but the model's own params, which is why the pawn worked (a turned thing is fixed by its outline) and a head would not. The prior this work will use is a template from open data, fitted by the solver above.

## Open questions

- Answered 2026-12-17: MakeHuman's head, drawn lit in Liven, reads as a head. The user has not yet looked.
- Can the engine draw a mesh of that size, and move more than 16 of its shapes at once? `SurfaceMorph.most` is 16.
- How far from true can a camera start and still be found?
- What stands in for sliders on an animal, where no library of them exists?

## What is next

Step 3c: fit MakeHuman's head to photographs of one head. The fitter fills weights for a chosen few sliders of large form (the head's and the jaw's shape, the nose's depth and length, the chin), `obj2cage` writes the member for each trial, and the error is read from the profile's outline and the front view's points. The camera of each photograph is fitted with them.

The rest of the survey waits until a template is needed for something that is not a human: the Smithsonian first.

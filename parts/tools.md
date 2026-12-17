# Tools every step shares

Facts a step needs and its own page does not repeat. Read it with the step's page when the step draws, measures, fetches or asks for a cold look.

## Where things go

- **The baton and the steps** are tracked: `parts/`. Notes are tracked: `notes/` (the skin's in `notes/skin/`). Folios: `notebooks/<part>/`.
- **Everything else a step makes** goes in `scratch/<part>/`, which git ignores: photographs, crops, sheets, trial members, tools. Never `/tmp`.
- **Tracked files are written with Edit, Write or `tugtool file edit`** only. Tools are Swift; there is no Python in this repo.
- **Commits are the user's.** A step ends by saying which files changed.

## The model

- A creature's head is one cast member, `reels/props/skull.toml`: bone, muscle, eyes, skin, each part under its own switch param. Its measures are its params. The creatures and the named people are settings of it, in `reels/skull-castings.liven`. Styles are in `reels/styles/`.
- **Work on a part is done in that file, in the working tree,** behind the part's switch: a param whose default draws what was drawn before. `./check-looks` must stay unchanged with the switch at its default.
- **Before a pass changes the file,** copy it to `scratch/<part>/passes/<pass>.before.toml`. A pass that is taken out is that copy put back with `tugtool file cp`.
- **One building step at a time on a model file.** A pass is undone by putting the whole file back, so two sessions building in one file destroy each other's work. Before Block, Refine, Vary or Close changes `reels/props/skull.toml`, read `scratch/building.txt`. If it names another part, do not start: say who holds the file and stop. Otherwise write one line into it, `<part>, <step>, <date>`, and delete it at the step's "Stop". A line left by a session that died is the user's to clear. Gather, Look, Measure, Visualize and Design change no model file and run beside anything.
- **The layers.** The model is built inside out, and each layer of a part has a switch of its own, so that any layer can be drawn bare: the nose's bone and cartilage are `nose_frame` and `nose_ring`, the muscles are `muscles`, the brow's skin is `brow_skin`. A new piece gets a switch the same way. "The skin off" is the same view with the part's skin switch at 0 and every switch beneath it on; a step that draws the skin draws this beside it. What moves is a part of the member that turns or slides, driven by one param, never a surface reshaped in each frame; the one exception is a cage's own points, moved by `frame.points` as the next lines say.
- **What "a muscle pulls" means here.** Nothing is simulated: no forces, no solving, nothing worked out from the frame before. A mover is one param, 0 at rest and 1 at full, and three things read it. **The part it carries** turns about a pivot or slides along a track: a part of the member whose `turn` or place is a formula of the param. **The skin that goes with it** is a carried region of the skin's own surface: `kind = "region"` with `carrier` naming that part, and `seam` where its edge runs through an opening, so the skin follows the part with no new surface (`docs/liven.md`, search `carrier`; the fixtures `Tests/LivenKitTests/Fixtures/carried/` and `blink/` are worked examples). **What bunches, creases or flattens** is a relief on the skin whose `frame.rise` is a formula of the same param (`Fixtures/blink/`, `hood/`). The muscle's own shape, where it is drawn, swells or thins by the same param. If a motion cannot be made this way, that is an engine change to name in Design, never a simulation written in formulas.
- **What the skin may be.** A lofted mesh (rings along an axis), a wrap over the pieces beneath, a mesh of rings in space landed or cast on them, or a **cage**: `cage = { points, faces, creases }`, control points and the faces between them, smoothed to the size it is drawn at (`docs/liven.md`, "A mesh written as a cage"; the fixture `Tests/LivenKitTests/Fixtures/cage/` is a worked example). A cage takes any shape a skin has, holes, openings that run into the part and branches, which a grid of rings cannot. Each point may `land` on a piece beneath at a depth, which is the inside-out rule written into the skin: the points stand off the bone and cartilage wherever this setting puts them. The depth is for the points, not the surface, which stands inside them (about 0.8 of the way out on a ring of eight), so a skin meant to clear a piece by a few px lands its points twice or more that far. A point of many neighbors keeps the cage at its finest level and costs about a second when it is first made; keep a crown to five or six. What a cage cannot take yet: art over it, a shell, a relief, a carried region, a lock, `hollow` and `soften`. It can be shaded into the meshes it meets: `into` names one mesh's `id`, or a list, and `meld`, px, how far from each its painted normals are blended toward that mesh's, so no line shows where the skin meets it. The join is worked once at rest and moves no point, and it holds while the cage's points move, whether blended or smoothed again in each frame.
- **What "a muscle pulls" means for a cage.** The same three things, each said in points. **The part it carries** turns or slides as above. **The skin that goes with it** is the points landed on that part, which go with it by themselves (a point goes with the part of the mesh it landed on, half each in a crease of two), or any point given `shares` of the part by name, so the skin between stretches with no region. **What bunches, creases or flattens** is points whose positions read the same param, written in `frame.points`, one point for each the cage writes; the surface is smoothed again from them in each frame by sums alone, and a landed point keeps its landing. Nothing is simulated here either.
- **A lit skin.** `finish = "lit"` paints a mesh smooth in linear light from its one color in place of stepped tones; it is how a skin looks like skin. `occlusion`, 0 to 1, darkens its light and sky where the meshes of its own use close in about it, within `occlusion_reach` px, cast once at rest, and a cage whose points move keeps the darkening it has at rest. Under the scene's light every lit surface shades the ones it stands in front of, its shade's edge as wide as the light's `soft`, px. A tissue's `material`, `flesh`, `muscle`, `cartilage` or `bone`, sets its highlight and its scatter, the light carried past the terminator in the tissue's own color; the mesh's own `highlight`, `highlight_size`, `scatter` and `scatter_color` win, each alone, so `scatter` alone takes its material's color. A lit surface has no tones, so `liven measure`'s tone readings, the tone map among them, do not apply to it; its folds, crossings and clearance still do.

## Drawing it

Build first, every session: `swift build -c debug --scratch-path .build/incremental -Xswiftc -O --product liven`. The binary is `.build/incremental/debug/liven`.

One view is one small movie, written into scratch, drawn by `liven still <movie> --styles reels/styles --props reels/props --at 0 --out <png>`:

```toml
size = [1000, 1000]
fps = 2
end = 1
[style]
name = "neomod"
[light]
sky = "#d9cdb4"
from = [-0.3, 0.85, 0.55]
[camera]
kind = "orthographic"
at = [500, 500, 10000]
look = [500, 500, 0]
lens = 360
[[shape]]
cast-member = "skull"
at = [500, 500]
size = 900
turn = [0, -40, 0]
with = { muscles = 2, eye_bare = 1, brow_skin = 1 }
```

`turn` is degrees about x, then y: front `[0, 0, 0]`, three-quarter `[0, -40, 0]` and `[0, 40, 0]`, profile `[0, -90, 0]`, from below `[-35, 0, 0]` and `[-60, 0, 0]`. As written, the example shows the whole head at three-quarters. For a part, raise `size` (the nose's earlier sheets used 3200) and move `at` until the part and its neighbors fill the picture; check each view by looking, since a turn moves the part off the middle. Those numbers are then fixed in the part's judge script. `with` sets the switches and measures; a creature is drawn by its casting's values. The same view, size, light and switches are used for every picture of a part, so two sheets can be set side by side.

## The maquette

The aim of a part is a maquette: a rough model of it in depth, made in Visualize for the user's quick look, from section 3's contours and numbers and never from the part as the model has it.

- **Where it lives:** `notebooks/<part>/maquette/`, tracked, since the folio is drawn from it: the cast member `<part>.toml`, one small movie a view and a setting as "Drawing it" writes them, and `draw.sh`, which draws every still into `notebooks/<part>/out/aim/`. The folio places those stills as `picture` shapes, as an index places its folios. Run `draw.sh`, then `just notebook`.
- **What it is made of:** the engine's own surfaces, the fewest that give the large forms: a loft or two, or one cage. Its sections are written from the contours, the profile's line and the front's sides read at the same heights, so the two views are right by construction and the three-quarter and the view from below follow from them.
- **Its measures are params, under the names the model spells them by,** so an end of the range, a creature and a mover at full are each one `with`. A mover is a param that turns or slides a part of the maquette, as "What a muscle pulls means here" says, kept crude.
- **What it sits on** is drawn from the model where that part is built and approved (the skull under a nose), by placing that member beneath it. Where nothing is built, a plain form stands in.
- **It is rough and it is thrown away.** No fine form, no opening's thickness, no finish to tune; flat tones or `finish = "lit"`, whichever reads. Design reads it and chooses the real construction afresh. Close deletes it once the part is built; the folio's stills are then drawn from the model.
- **A scratch photograph may be drawn beside or under a still while working,** in a scratch movie, to trace and compare. No photograph goes into the tracked folio or the maquette's folder.

## Measuring it

- **A surface's faults as numbers:** `liven measure <file>.measure.toml` prints folds, crossings, clearance over what lies under, and what shows through, and paints nothing. It runs in seconds; run it before drawing. `--sweep <param>=lo..hi/n` tries a range; one `--with <param>=<value>` a param. The file's keys are in `docs/liven.md`, "A member's surfaces as numbers"; the tracked examples are `reels/measure/*.measure.toml`.
- **A proportion on a picture,** a photograph or a still of the model: lay a labeled grid over it, read the points' pixel places off the grid, and work the ratio out. Such a reading is good to about three parts in a hundred, so ratios are written to two figures. The grid is a small Swift tool kept in `scratch/<part>/tools/`.
- **A contour off a photograph:** the same grid, the points of a form's outline read in order and written in a share of one named length, then drawn back over the photograph to see that the line lies on the form.
- **Several pictures as one sheet:** a small Swift tool, kept the same way, that tiles them at one size with a label each.
- **The standing gate:** `just skin` holds every finished part of the skin to the numbers it passed on. `./check-looks` and `./check-tests` are the looks and the tests.

## A cold look

A cold look is the only use of another agent in the chain. Start one fresh agent with the Agent tool. Its prompt is the question from the step's page, with the picture's absolute path, and nothing else: none of the baton, none of the passes, no opinion. It must read the picture itself. Its first line is yes or no. A new picture gets a new agent, never the same one again. What it says is written into the baton as it said it.

The worker's own look comes first and is not a verdict: look at every picture whole before sending it, and mend what is plainly wrong. "Better than the last one" is not an answer to the question.

**A look with a list** is a cold look given something to compare with and something to answer: a sheet whose every row is our picture beside a photograph of the real thing, and a short list of statements written before the first look and not changed between looks. "Read the picture at `<path>`. Each row is one view: on the left a rough model of a `<part>`, on the right a photograph of a real one. For each statement, answer yes or no for the model, judging it against the photograph, and name the row that decided a no. Judge only the large shape; the model is rough on purpose. `<the statements, numbered>`" It passes when every answer is yes. An open "what is wrong?" with no photograph and no list is not asked of an aim: each stranger brings a different standard, and their answers cannot be set side by side.

**A paired look** decides whether a pass is kept. Two strangers name different first faults for one picture, so a pass is never judged by setting one agent's words beside another's. Copy the sheet from before the pass and the sheet after it to `scratch/<part>/out/<pass>/a.png` and `b.png`, which is which chosen by `$((RANDOM % 2))` and written down before asking. One fresh agent gets: "Read the two pictures at `<a>` and `<b>`. They are two versions of one sheet. Each row is one view: a 3D model of a `<part>`, a rough maquette of the aim, and a photograph of a real one. In which picture is the model closer to the photograph? Answer A, B or `no difference` on the first line, then the row and the one thing that decided it." The pass is kept only if it picks the sheet from after. `no difference` is not kept.

**A captionless look** is the charter's own test, run where a step's page says: one fresh agent, one picture of the model alone (`alone.png`: no drawing, no photograph, no label, the part on what it sits on), and "Read the picture at `<path>`. What is this a picture of? Answer in one sentence. Then say anything in it that looks wrong or unnatural." It passes if the agent, unprompted, names the part as the real thing on the real creature, and nothing it calls wrong is about the part. What it says is written into the baton as it said it. A failure is the next fault to mend.

## Photographs and the web

**The rule.** Any photograph may be fetched to look at and to measure, from anywhere on the web; its license does not have to permit reuse, because it is not reused. Watermarked stock previews and clinical pages are fine: a watermark does not spoil a measurement. A site whose terms bar that use is not used. Photographs live only in `scratch/<part>/photos/`, are never checked in, never placed in a folio, and are deleted when the part closes. A search names anatomy and species only: nothing of the user's or the project's goes out. Facts from papers and books enter the tree in our own words and round numbers, each with its source.

**The tool.** Photographs are fetched with `collage` and with nothing else, from the repo root:

```
just collage "<query>" --out scratch/<part>/photos/<row>/<run> --count 20
```

It asks several sources at once and writes into that folder the numbered images, `manifest.md` and `manifest.json` (each image's address, the page it came from, its domain and its pixel size) and `contact.png`, a numbered sheet of everything kept. It ends by printing, a source a line, how many candidates each gave and why any was skipped.

- **Its sources, as mixed:** Kagi image search, the best by far, about 300 candidates a run, its images fetched through Kagi's own proxy, so the sites they come from are asked only for their `robots.txt`, their TDM file and the image's page, and a site on its barring list not at all; Wikimedia Commons, by category; Wellcome Collection, one image a run; Vecteezy and Depositphotos, watermarked at 950 px; and three museums whose open APIs state each image's license, the Art Institute of Chicago, the Cleveland Museum of Art and the Met, their public-domain works CC0 and so what `--purpose reuse` draws on most. Library of Congress and web pages are off, having given mostly junk: `--sources loc,web` only for a historical or very obscure subject.
- **It costs money.** Each run makes one paid Kagi request, about 1.2 cents. Write the queries down before running any. Never run a query twice: the folder holds its answer. A handful of runs a row, not dozens. A step that needs no fresh photographs runs none. `--sources commons,vecteezy,depositphotos,wellcome,aic,cleveland,met` spends nothing, where a free pass is enough.
- **One run a view or subject, each into a folder of its own,** with a short, specific query: "nostril from below", "nose profile", "alar base", "dog nose close up". Several short queries give a wider and cleaner row than one long one; the catalog sources match every word, so a long phrase gives them nothing or noise.
- **Read `contact.png` first and choose by number.** Then read only those lines of `manifest.md`. Do not open every image. Known noise to pass over on the sheet: Commons guessing a broad category such as "Humans", and Depositphotos giving abstract textures.
- **Delete at once the images not chosen,** and a run's folder that gave nothing. What is kept is deleted when the part closes.
- **The flags:** at most 3 images from one site, so a row draws on many; `--per-domain <n>` raises that only where one archive is plainly the best source. `--min <px>` is the least short side, 600 unless said. `--exclude <domain>` and `--exclude-file <file>` bar more sites. `--pages <url>…` reads the images on pages already known, with or without a query. `--replace` writes over an earlier run in the folder; without it the tool refuses, which protects a row already chosen. `just collage --help` lists the rest, and `just collage providers` which sources a run asks.
- **What it will not do is not worked round.** It names itself honestly and never poses as a browser; it does not contact a site that refuses automated clients or that `robots.txt` bars, and does not use an image whose site says `noai` or `noimageai` or reserves its rights to mining, and says which in its report; it never retries and never waits; `eyewiki.org` is always barred. Where a source refuses, use the other sources or another query. Never fetch round the tool with `curl`, a script, another agent or a pretend browser.

**The manifest** is the tool's own `manifest.md` in each run's folder, kept until the part closes. Under its lines add one line for each domain a chosen image came from: the domain, and that nothing in its terms bars looking and measuring. An image from a site whose terms do bar it is deleted, and its domain goes in the next run's `--exclude`.

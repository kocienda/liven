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
- **A pass is begun by `just parts pass begin <part>`,** which holds and copies the model file; a pass that is taken out, by `pass drop` or a paired look that picks the sheet before, is that copy put back by the tool.
- **One building step at a time on a model file.** A pass is undone by putting the whole file back, so two sessions building in one file destroy each other's work. Before Block, Refine, Vary or Close changes `reels/props/skull.toml`, run `just parts hold <part>`, which writes `scratch/building.txt` or fails where another part holds it; the step's `just parts state <part> pass` frees it. A line left by a session that died is the user's to clear. Gather, Look, Measure, Visualize and Design change no model file and run beside anything.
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

`turn` is degrees about x, then y: front `[0, 0, 0]`, three-quarter `[0, -40, 0]` and `[0, 40, 0]`, profile `[0, -90, 0]`, from below `[-35, 0, 0]` and `[-60, 0, 0]`. As written, the example shows the whole head at three-quarters. For a part, raise `size` (the nose's earlier sheets used 3200) and move `at` until the part and its neighbors fill the picture; check each view by looking, since a turn moves the part off the middle. Those numbers are then fixed in the part's spec, `parts/<part>.spec`, a `view <name> turn <x> <y> <z> size <n> at <x> <y>` line a view, which every command reads; no part writes a judge script of its own. `with` sets the switches and measures; a creature is drawn by its casting's values. The same view, size, light and switches are used for every picture of a part, so two sheets can be set side by side.

## The commands

A rule of the chain that matters is a command that fails, not a sentence. They are `just parts <command> <part>` (`Tools/parts/`, its tests `just test-parts`), which read the checkout their binary is in wherever they are run from, and start every child by its absolute path with an environment of their own (`Ground`).

| Command | What it does, and when it fails |
|---|---|
| `next` | Reads the disk and says the one next thing to do. Run it at the start of a step, after each thing done, and after every compaction |
| `state` | Prints the state. `state pass` runs the step's gate and moves the state only if it passes; `back <step> "<why>"` sends the baton back with its dated line. Every move is written to the ledger, `parts/<part>.ledger`, and the baton's state line is a copy of its last move: a hook refuses an edit of the ledger, and every command refuses while the two disagree, so a hand edit of the state line is caught |
| `hold` | Takes the model file for a building step, `scratch/building.txt`; fails where another part holds it. The step's `state pass` frees it |
| `lists` | Writes the maquette's contour lists into its member, from `contours.spec` |
| `cage` | Writes the maquette's cage into its member, from `cage.spec` |
| `check` | Is the maquette the shape that was traced? Fails on a contour read by nothing, a list no formula reads, an edge that strays past its bound, a hole that is not where the trace has one, or a check that held nothing. Its ledger line records what it held, what was set aside and which views went unchecked, and holding less than at the user's raw look wants a new raw look |
| `sheet` | Draws the aim's stills and its judge sheet, or with a pass's name the model's stills and the pass's sheets, from the views and switches the spec declares. No session tiles a sheet of its own |
| `look` | `look cold` draws the aim's judge sheet afresh, starts a fresh agent itself, hands it the cold look's words whole with that sheet, and records its answers with the sheet's digest; it refuses without a passing check and the user's raw look, and at a third mend of one construction. `look captionless <pass>` does the same with the model alone drawn as it stands, refused while a pass is in flight. The paired look is run by `pass keep` alone, which draws both sheets it shows, the one before from the pass's copy of the model. A typed answer is refused, and no picture a looker sees is read from scratch as it lies |
| `pass` | A building step's passes: `pass begin` holds and copies the model file; `pass keep` draws the sheets after and, from that copy, the sheets before, runs the paired look in an order it chooses and records and, where that look picks the pass, again of a second fresh agent with the two sheets changed over, and keeps the pass only where both pick it, else puts the file back; `pass drop "<why>"` puts it back. Three drops running, or one first fault on three kept passes, and it says diagnose: `pass diagnose "<words>"` |

**The user's word** is never typed by the session. `approved`, `faults` and a raw look reach the ledger only from the user's own prompt, `/part <part> approved`, `/part <part> faults: <what is wrong>` or `/part <part> raw: <what they see>` (a map's `/part <region> map approved`), which a hook on their prompt records (`Tools/parts/Sources/PartsKit/UserWord.swift`); the session's commands for them refuse.

A gate that is thin today (it holds only that a section is filled and its files exist) is made stronger at Close, when a part has shown what its step needs held: the lesson goes into `Tools/parts` first, and into a page only where no command can hold it.

## The maquette

**Where a part has a target, the maquette is the target, drawn** (the method `target` in `parts/<part>.spec`). A target is a mesh with named places, of `atlas targets` (`spikes/outside-in/README.md`). `just parts cage <part>` writes its own points and faces into the member as its cage, each named place a named point, and nothing is traced, typed or fitted. `notebooks/<part>/maquette/target.spec` holds four lines: `target <target.points>`, `yardstick <file>`, `origin <place>`, the place that is the member's origin, and `scale <k>`. The check is the part's exam (`exam score`: the drawn surface against the target both ways, and the yardstick's measures), which the aim passes by what it is. So the check does not judge the aim; the looks beside the photographs do, and their question is whether the target is the right thing to aim at. Photographs give this maquette no coordinate. A second cage fitted to the target is not the way: one can pass the exam and still be a worse form than the mesh it was fitted to (the nose, 2026-12-18, `spikes/outside-in/tools/gridfit.swift`). The member wants an empty `[params]` table until its settings come, since that is what tells Liven the file is a cast member. What follows in this section is the other method, `cage-grid`, for a part with tracings and no target.

The aim of a part is a maquette: a sketch of it in depth, made in Visualize from section 3's contours and never from the part as the model has it. It is rough and it is thrown away: the large forms, an opening as a plain hole, no thickness, no finish to tune. Design reads it and chooses the real construction afresh.

**It is one cage, generated.** A formula surface of your own, and a point typed by hand, are how an aim came out looking like nothing: a cage whose points read the traced contours is right in each traced view by construction.

`notebooks/<part>/maquette/`, tracked:

- **`contours.spec`,** a line a list: `<list> <view> by <x|y> <from> <to> <step> <curve> [<curve>]` reads a curve at even steps along one axis, as `[[k, value], …]` (two curves give the mean of their absolute values, for a left and a right side); `<list> <view> raw <curve>` gives its points as `[[x, y], …]`; `unused <view> <curve> <why>` sets a curve aside. `just parts lists <part>` writes them between the `# CONTOURS` lines of the member.
- **`<part>.toml`,** the member: its measures as `[params]` under the model's own names, a `bingo` block of small functions that read the lists (`item`, `x`, `y`, `mix` between neighbors), and one `mesh` whose `cage` is written between the `# CAGE` lines. A mover is a param a point's formula reads.
- **`cage.spec`:** `row <x> ; <y> ; <z> | <x> ; <y> ; <z> | …`, the rows down the part and the points out from its middle line, each coordinate a formula; every row has the same count and is mirrored across x. `hole <row> <column>` leaves a face out, for an opening. A coordinate that is a bare number was placed by eye and is where the maquette will be wrong. `just parts cage <part>`.
- **A movie a view,** each view `parts/<part>.spec` declares (`front`, `three-quarter`, `profile`, `below`, as "Drawing it" writes one), which `just parts sheet <part>` draws into `notebooks/<part>/out/aim/<view>.png`, refusing a still older than the member or its movie.
- **`views.spec`:** `ground <#rrggbb>`, the stills' ground; `inside <#rrggbb>`, the mesh's `inside` color; `view <view> <origin x> <origin y> <unit x> <unit y>`, where that contour's origin and unit fall on its still, worked from the view's movie; `edge <view> <curve> …`, the curves the model shows there as an outline or a hole. The check fits each trace to the still within a quarter of a unit and a fifth of its size, one size across and down, and no further, so a wrong proportion fails. `CheckMutantsTests` holds the check to that: the traced shape passes, and a copy of it wider and no taller, bumped, moved, or with its hole the wrong size or gone is refused.
- **`list.txt`:** the cold look's statements, a line each.

What it sits on is drawn from the model where that part is built and approved, by placing that member beneath it. No photograph goes into this folder or the folio; a scratch photograph may stand beside a still in a scratch movie.

## Measuring it

- **A surface's faults as numbers:** `liven measure <file>.measure.toml` prints folds, crossings, clearance over what lies under, and what shows through, and paints nothing. It runs in seconds; run it before drawing. `--sweep <param>=lo..hi/n` tries a range; one `--with <param>=<value>` a param. The file's keys are in `docs/liven.md`, "A member's surfaces as numbers"; the tracked examples are `reels/measure/*.measure.toml`.
- **A proportion on a picture,** a photograph or a still of the model: lay a labeled grid over it, read the points' pixel places off the grid, and work the ratio out. Such a reading is good to about three parts in a hundred, so ratios are written to two figures. The grid is a small Swift tool kept in `scratch/<part>/tools/`.
- **A contour off a photograph:** the same grid, the points of a form's outline read in order and written in a share of one named length, then drawn back over the photograph to see that the line lies on the form.
- **Several pictures as one sheet:** a small Swift tool, kept the same way, that tiles them at one size with a label each.
- **The standing gate:** `just skin` holds every finished part of the skin to the numbers it passed on. `./check-looks` and `./check-tests` are the looks and the tests.

## A cold look

A cold look is the only use of another agent in the chain. The maquette's cold look, the paired look and the captionless look are started by the tool (`look`, `pass keep`), which hands the words whole, records the answer in the ledger and refuses one typed. A region's skeleton and whole looks are not yet run by the tool: their gate holds only that the map's line names their sheets (`MapGates`), and the user is asked at both.

The worker's own look comes first and is not a verdict: look at every picture whole before sending it, and mend what is plainly wrong. "Better than the last one" is not an answer to the question.

**A look with a list** is a cold look given something to compare with and something to answer. For a maquette the tool gives its words, whole, with nothing added, by `just parts look <part> cold`. It is a sheet whose every row is our picture beside a photograph of the real thing, and the statements of `list.txt`, one to eight. The words are `Looks.coldPrompt`: an answer for each statement, `<n>=yes` or `<n>=no`, one a line before anything else, or an `objection:` that the picture is not as described, which fails the look. Visualize's gate passes only when the last cold look of the aim as it stands says yes to every statement.

**A paired look** decides whether a pass is kept. Two strangers name different first faults for one picture, so a pass is never judged by setting one agent's words beside another's. `just parts pass keep <part>` writes the sheet from before the pass and the sheet after it as `scratch/<part>/out/<pass>/a.png` and `b.png`, which is which chosen by the tool and recorded before anyone looks, and one fresh agent is asked which picture's model looks more like the real thing, answering `pick=a`, `pick=b` or `pick=none` on its first line and `fault: <one sentence>` on its second; nothing later in its reply counts. A looker may favor a place, the first picture or the second, whatever it shows, so a pass the look picks is looked at once more: the tool changes the two sheets over, records that order too, and asks a second fresh agent. The pass is kept only if both pick the sheet from after, and where the two pick the same place the tool says so, since that is a pick of the place and says nothing of the model. A pass the first look does not pick has one look, as no second could keep it: `pick=none`, or an `objection:` that the pictures are not as described, drops it. `pass keep` refuses a pass whose sheet is the same pixels as the one before, a change that shows nothing.

**A captionless look** is the charter's own test, run where a step's page says: one fresh agent, one picture of the model alone (`alone.png`: no drawing, no photograph, no label, the part on what it sits on), and the words of `Looks.captionlessPrompt`: what it is a picture of in one sentence, then `real=yes` or `real=no`. It is run by `just parts look <part> captionless <pass>`, which records the answer whole. Refine's and Vary's gates pass on its `real=yes`; whether its sentence names the part is not held by a command, and at Vary's stop `next` puts it before the user with the picture. A failure is the next fault to mend.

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

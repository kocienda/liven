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
- **The layers.** The model is built inside out, and each layer of a part has a switch of its own, so that any layer can be drawn bare: the nose's bone and cartilage are `nose_frame` and `nose_ring`, the muscles are `muscles`, the brow's skin is `brow_skin`. A new piece gets a switch the same way. "The skin off" is the same view with the part's skin switch at 0 and every switch beneath it on; a step that draws the skin draws this beside it. What moves is a part of the member that turns or slides, driven by one param, never a surface reshaped in each frame.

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

## Measuring it

- **A surface's faults as numbers:** `liven measure <file>.measure.toml` prints folds, crossings, clearance over what lies under, and what shows through, and paints nothing. It runs in seconds; run it before drawing. `--sweep <param>=lo..hi/n` tries a range; one `--with <param>=<value>` a param. The file's keys are in `docs/liven.md`, "A member's surfaces as numbers"; the tracked examples are `reels/measure/*.measure.toml`.
- **A proportion on a picture,** a photograph or a still of the model: lay a labeled grid over it, read the points' pixel places off the grid, and work the ratio out. Such a reading is good to about three parts in a hundred, so ratios are written to two figures. The grid is a small Swift tool kept in `scratch/<part>/tools/`.
- **Several pictures as one sheet:** a small Swift tool, kept the same way, that tiles them at one size with a label each.
- **The standing gate:** `just skin` holds every finished part of the skin to the numbers it passed on. `./check-looks` and `./check-tests` are the looks and the tests.

## A cold look

A cold look is the only use of another agent in the chain. Start one fresh agent with the Agent tool. Its prompt is the question from the step's page, with the picture's absolute path, and nothing else: none of the baton, none of the passes, no opinion. It must read the picture itself. Its first line is yes or no. A new picture gets a new agent, never the same one again. What it says is written into the baton as it said it.

The worker's own look comes first and is not a verdict: look at every picture whole before sending it, and mend what is plainly wrong. "Better than the last one" is not an answer to the question.

## Photographs and the web

Any photograph may be fetched to look at and to measure, from anywhere on the web; its license does not have to permit reuse, because it is not reused. A site whose terms bar that use is not used. A site that rate-limits or stalls is dropped for the next. Photographs live only in `scratch/<part>/photos/`, each with its source in a manifest, are never checked in, never placed in a folio, and are deleted when the part closes. A search names anatomy and species only; a request's client name is generic. Facts from papers and books enter the tree in our own words and round numbers, each with its source.

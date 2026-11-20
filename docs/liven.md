# Liven

Full-frame graphics drawn frame by frame from two files: a **scene** (what is on
screen and when) and a **style** (what it looks like). The library is
`Sources/LivenKit/` in this package (Swift; AppKit and Core Graphics, no
SwiftUI, nothing fetched to build), and `liven` is its command. In `vids`,
which takes this package as a dependency, `vid scene` is the same command with
the same arguments, and the scenes and styles below are paths in that repo.
What a Short's overture must be is in `vids`' `docs/pipeline.md`, "The
overture"; this page is how one is written and drawn.

```bash
swift run liven check Examples/hello.toml
swift run liven still Examples/hello.toml --out /tmp/hello.png --at 2.6
swift run liven render Examples/hello.toml --movie /tmp/hello.mov
```

In `vids`:

```bash
./vid scene check videos/short-atoms/overture.toml   # read it, say what is in it and what it needs
./vid scene shapes                                   # the vocabulary
./vid scene still <scene> --out /tmp/a.png --at 2.5 [--style paper] [--bind <json>]
./vid overture <slug> [--style paper] [--still 2.5] [--open]   # art/<slug>.overture.mov, ProRes 4444 with alpha
./vid short <slug>                                   # a Short: draws the scene over the head of the movie
```

`./vid` builds the binary when a source is newer than it (into
`~/Library/Caches/vids/`, not the repo) and passes its arguments on.

## The three layers

| Layer | File | Says |
|---|---|---|
| Style | `styles/overture/<name>.toml` | ground, palette, shadow, timing, type |
| Scene | `videos/<slug>/overture.toml` | shapes, their resting poses, their acts, the beats |
| Bindings | made by `vid short` | the rects of the real picture the shapes end on, by name |

A scene never names a hex colour or a curve. It asks for `blue` and for a
`fly`; the style decides what those are. That is where the consistency comes
from, and why `--style paper` redraws any scene in another look.

## A style

`styles/overture/tug.toml` is the look of the Shorts; `paper.toml` is a
second one. Every key is optional: one left out takes the value built into
the package, which is the `tug` look.

```toml
[ground]   color, line, pattern (grid | dots | plain | none), pitch, line_alpha, line_width, to (a second colour: a gradient)
[palette]  <role> = "#rrggbb"; "<role>-dark" is the tone a page's folded corner takes
[shadow]   dy, blur, alpha
[motion]   flight, tuck, clear, move (seconds), spin (the take-off tilt, in resting tilts)
[type]     font
```

`pattern = "none"` leaves the frames transparent wherever no shape is.

A scene overrides its style under `[style]`, key by key, and those overrides
win over whatever style is named, on the command line too. Two of the five
Shorts carry one, kept so their frames stay exactly as posted:
`short-language` (its own amber and green, a lighter shadow) and
`short-layout` (a lighter blue).

## A scene

```toml
size = [1080, 1920]        # the default
fps = 30                   # the default
end = 4.2                  # only for a scene nothing tucks or exits from

[style]
name = "tug"               # the default; `[style.palette]` and the rest override it

[beats]                    # named times. `snap` is special: the ground clears from it, and a tuck starts at it
sessions = 3.42
snap = 5.2

[template.small]           # shared keys; a shape takes them with `like = "small"`, table merged into table
kind = "pill"
size = [440, 116]

[[shape]]                  # drawn in file order, later over earlier
like = "small"
color = "blue"
at = [330, 300]            # the centre at rest; or `corner = [left, top]`
size = [440, 116]          # or one number: a square, or a width for a shape whose content fixes its height
tilt = -4
fly = { land = 0.18, from = [-760, -60] }
move = { at = "sessions", to = [540, 600], scale = 1.35, fade = 0.45, gone = true }
tuck = { cell = "atoms.session" }
```

A time is seconds, a beat's name, or a beat and an offset (`"snap+0.3"`).

### The acts, in order

| Act | Keys | What it does |
|---|---|---|
| `fly` | `land`, `from` (offset from rest) or `from_at` (a place), `flight`, `spin`, `scale`, `fade` | Flown in on an ease-out, at rest at `land`. `scale` is its size at take-off; `fade` seconds of fading in. |
| `appear` | `at`, `dur`, `scale` | Grown from `scale` (0.72) and faded in where it stands, over the back two thirds of `dur`. For the thing three others close into. |
| `move` | `at`, `stagger`, `dur`, `to`, `size` or `scale`, `tilt`, `morph`, `fade`, `gone`, `arc` | A trip to another pose, ease in and out. `morph` turns a page into a row. `fade` is where in the trip it starts to fade out; `gone` removes it at the end. `arc` makes it a throw: steady across and lifted that many px at its middle, a ball's bounce. A move may start before 0 s, so its shape is in flight on frame 0. One table or a list. |
| `tuck` | `cell`, `at` (default `snap`), `stagger`, `dur`, `fit`, `light` | The match cut: onto a rect of the real picture, fading onto it over the last third. `fit` is `rect` (take the cell's width and height), `width` (take its width, keep the shape), or `box` (a mark onto a dot). `light` rings the cell as the shape arrives. |
| `exit` | `at`, `dur`, `by`, `fade` | For a scene with no picture under it: off by `by`, fading unless `fade = false`. |

A shape with neither `fly` nor `appear` is there from frame 0. `stagger` is
multiplied by the shape's place in the file (or its `index`), so six shapes
with `stagger = 0.05` leave one after another. `shadow = false` drops the
style's shadow under one shape.

The scene ends when its last shape has gone. A scene whose shapes never
leave says `end`.

### The shapes

`./vid scene shapes` prints this list from the code.

| Kind | Keys | Is |
|---|---|---|
| `pill` | `color`, `glyph` (session, commit), `word` | a capsule with a glyph and a word |
| `page` | `color` | a page with a folded corner; with `morph`, a row |
| `mark` | `state` (working, awaiting, done, background, idle, error) | Tug's session dot, pulsing as the real one does |
| `wave` | `color` (white) | Tug's thinking wave: three bars on the real wave's 0.96 s loop; `size` is its width |
| `crop` | `crop` (a rect or a name), `span`, `radius`, `grow_up` | a live piece of the capture, playing `span` while it stands |
| `window` | `color`, `radius`, `numeral`, `ink` | a window silhouette; `numeral` is a numeral or a short glyph drawn on it in `ink` (a colour role, the style's ink by default) |
| `laptop` | `color`, `screen`, `tip` | an open laptop from in front and a little above; `tip` (0.24) is the share of its height the keyboard deck takes, so a larger one tips it further toward the viewer. The lid is 0.8 of the box wide and the screen is inset 0.03 of the box's width |
| `rect`, `disc` | `color`, `radius` | a round rect, an ellipse |
| `symbol` | `name`, `color`, `weight` | an SF Symbol in one colour |
| `text` | `text`, `color` | a word or numeral in the style's face, as tall as the box |
| `picture` | `path` | a PNG beside the scene file |

A mark the list lacks is a new type in
`Sources/LivenKit/Shapes/` and one line in `ShapeKinds`,
written once and then free to every scene. Before that, try `symbol` or
`picture`.

### A choreography

One overture is too particular for shapes and acts: the window pile of
`short-layout`, where each landing nudges the windows under it and the
losers are thrown clear. It is its own type (`Pile.swift`), and its scene
file says `choreography = "pile"` with `lands`, `snap`, `until`, `fade`. It
takes its colours and its canvas from the style like any other. Reach for a
new choreography only when the acts above cannot say it.

## Bindings

A Short's shapes end on real UI. The driver writes those rects to
`shot.json` under `notes`, and `vid short` hands every one of them to
the scene under its path: `notes.atoms.session` is the cell `atoms.session`,
the second of `notes.rows.top` is `rows.top.1`. Each is given twice: as it
stands in the frame while the camera holds the recipe's `view` (what `cell`
names) and in captured pixels (what a `crop` shape cuts from). So a new
Short needs no new code in the composer: the driver notes a rect, the scene
names it.

The recipe in `Sources/ComposeKit/ShortRecipes.swift` is now only `"overture": {"view": "<the view
the camera holds>"}`. The composer refuses a cut whose camera leaves that
view before the overture is over, and one whose scene names a rect the
recording does not have.

`vid short` leaves the bindings at `$TUG_SHOTS_OUT/<slug>-overture.bind.json`,
which is where `vid overture <slug>` finds them. A standalone scene has no
bindings; it can write rects of its own under `[cells]`.

## Stills and posters

```bash
./vid scene still <scene> --out a.png --at 4.5
./vid scene still <scene> --out poster.png --panel 4.5,0.62,729,520 --panel 7,0.7,726,1250
```

A `--panel` is `t,scale,from,to`: the scene as it stands at `t`, scaled about
the frame's centre line, with its height `from` set at the still's height
`to`. Two panels make a before-and-after poster on one ground.

## Checking a change to the library

```bash
swift test                     # in this repo: the engine and the TOML reader
```

The five Shorts' scenes were checked against the scripts they replaced
(2026-11-19): 1,069 frames, every file byte for byte the same. A change to
the engine or to a shape that is not meant to move a posted Short must
keep that true: render the scenes before and after to two folders and `cmp`
every frame.

The engine's move into this repository was checked that way (2026-11-20):
the six Shorts' overtures (`short-atoms`, `short-git`, `short-language`,
`short-layout`, `short-status`, `short-shell`) and `vhome`'s `chirp`, 1,149
frames, drawn by `vid scene` before the move and through this package after
it, every file the same; and `short-git` and `chirp` drawn by this repo's
own command, the same again. The rename from Overture to Liven, later the
same day, was checked the same way against the same reference: 1,149 frames
through `vids` and 457 through `liven render`, every file the same. The scenes and styles are in `vids`;
a scene that ends on the real picture needs its bindings, and the same
bindings twice is all a before-and-after comparison asks, so where no
recording is on disk fixed stand-in rects serve. The inputs and the script
are kept in `~/Library/Caches/vids/overture-baseline/`: `inputs/<scene>.bind.json`
for each Short (`short-status` with capture frames in `inputs/capture/`), and
`render.sh`, which draws every scene through a `vids` checkout's `vid scene`:

```bash
B=~/Library/Caches/vids/overture-baseline
V=/u/vids                                # a vids checkout, or a worktree of one
sh $B/render.sh $V $B/before             # before the change
# … make the change …
sh $B/render.sh $V $B/after              # after it (each scene's folder is drawn afresh)
(cd $B/before && find . -name '*.png' | sort) > /tmp/ov-before.txt
(cd $B/after && find . -name '*.png' | sort) > /tmp/ov-after.txt
cmp /tmp/ov-before.txt /tmp/ov-after.txt && while read f; do
    cmp -s "$B/before/$f" "$B/after/$f" || echo "DIFF $f"
done < /tmp/ov-before.txt
```

The same file list and no `DIFF` line is a pass. A difference is a defect
in the change, fixed in the engine, never accepted. This repo's own command
draws the same frames given the same files:

```bash
swift build -c release --product liven
.build/release/liven render $V/videos/short-git/overture.toml --styles $V/styles/overture \
    --frames $B/own/short-git --bind $B/inputs/short-git.bind.json
```

# Liven

Full-frame graphics drawn frame by frame from two files: a **movie** (what is on
screen and when) and a **style** (what it looks like). The engine is
`Sources/LivenKit/` in this package (Swift; AppKit, Core Graphics and Metal, no
SwiftUI, nothing fetched to build), and `liven` is its command. In `vids`,
which takes this package as a dependency, `vid scene` is the same command with
the same arguments, and the movies and styles below are paths in that repo.
What a Short's overture must be is in `vids`' `docs/pipeline.md`, "The
overture"; this page is how one is written and drawn.

```bash
swift run liven check Examples/hello.toml
swift run liven still Examples/hello.toml --out /tmp/hello.png --at 2.6
swift run liven render Examples/hello.toml --movie /tmp/hello.mov
swift run liven check Examples/chirp.toml            # the worked example of groups, cast members, anchors, blink and type
swift run liven check Examples/props/phone.toml      # a cast member's file, drawn standing alone
swift run liven still Examples/props/phone.toml --out /tmp/phone.png --at 1.1 --size 400 --with water=orange
swift run liven render Examples/hello.toml --movie /tmp/hello.mp4 --codec h264
```

A video is ProRes 4444 with alpha, for Final Cut, unless `--codec` says
otherwise: `prores`, `h264` or `hevc`.

| `--codec` | File | Alpha | For |
|---|---|---|---|
| `prores` | `.mov` | yes | Final Cut. What `--movie` writes when nothing is said. |
| `h264` | `.mp4` | no | Anywhere a video plays. |
| `hevc` | `.mov` | yes | The small transparent video Keynote and Safari play. |

H.264 has no alpha, so its frames are drawn on the style's ground color
(`ground.color`) wherever they would be transparent: round the shapes under a
ground of pattern `none`, and behind a ground that clears, which ends on that
color. H.264 and HEVC need a frame with even sides and refuse one without;
ProRes takes any. Neither has a setting for its quality, and neither is
promised to be the same bytes twice, since the Mac's own encoder writes them.
The file is written where `--movie` says, whatever its extension.

A video runs at the movie's `fps`. The fractional rates are timed exactly: a rate within 0.01 of 24000/1001, 30000/1001 or 60000/1001 (written `23.976`, `29.97`, `59.94`) is written on that rational timebase, so a video at 23.976 of `n` frames lasts `n × 1001/24000` seconds and each frame stands at its own exact time. Every other rate is timed in hundredths of a frame, as it always was. Frames are numbered the same either way, so no frame's picture changes with its video's timing.

`liven export` writes every movie of a folder in one go:

```bash
swift run liven export Examples --out /tmp/out --movie --codec h264    # <movie>.mp4 for each
swift run liven export Examples --out /tmp/out --frames                # a folder <movie>/ of frames for each
swift run liven export Examples --out /tmp/out --stills --scale 2      # <movie> <still>.png for each still
```

It takes every `.liven`, `.toml` and `.json` directly in the folder that reads as a
movie, by name, and does not enter folders within it, so `props/` is passed
over. A file that is no movie (a style, a cast member with `[params]`, a
`.bind.json`, a file that does not parse) is listed as skipped, as is a
movie with no stills when stills are asked for. A movie of one frame asked
for a video or for frames is written as `<movie>.png`. `--stills` takes a
still's `--scale`, `--width` or `--height` and `--no-ground`. Each movie is
drawn as `render` draws it, not leniently, with `<movie>.bind.json` beside
it as its bindings where there is one, or `--bind` for them all. A movie
that fails is said in the engine's words and the rest go on. What is
already in `--out` under those names is replaced, a `<movie>/` folder
emptied first. It prints a line for each file written, skipped and failed,
then the count, and exits 1 if any failed. The walk is `FolderExport` in
the engine, which the app's Export Folder… calls too.

`--library <dir>` names a library folder wherever `--styles` is taken, and
stands for `--styles <dir>/styles`; where both are given `--styles` wins.
It also stands for `--moves <dir>/moves`, the library's moves, where
`--moves` is not given, and for `--behaviors <dir>/behaviors` and
`--bingo <dir>/bingo`, the library's behaviors and shared Bingo files,
where those are not given. Every command that reads a movie takes
`--behaviors <dir>` and `--bingo <dir>`.

`--data <name>=<file>` draws the movie's data `name` from a `.csv` or
`.json` file in the place of its own, on every command that reads a movie,
`export` among them, once for each name. `<movie>.data.json` beside a
movie stands in for its data wherever it is drawn, and `--data` wins over
it ("Data: each over rows", below).

`liven curves` lists the curves an act's `ease` can name, each with a line
of its character, and `liven moves [<movie>]` lists the named moves a shape
or group can `enter`, `leave`, `travel` or `accent` with: under each of the
four, a way at a time, the move, its duration, its character, its params and
the laws of motion it serves. With a movie its own
`moves/` comes first, and `--moves <dir>` or `--library <dir>` adds a
library's; a move from a folder names the folder, and a file there that
does not read is one line with its error. Neither draws anything.
`liven behaviors [<movie>]` lists the behaviors a shape, a sprite or a
group can `behave` by ("Behaviors", below): each one's name, its character
and its params, with a movie's own `behaviors/` first, then a library's
(`--behaviors <dir>` or `--library <dir>`), then the built-ins; a behavior
from a folder names the folder, and a file there that does not read is one
line with its error.
`liven bingo` prints Bingo in short: the grammar, the names, the functions,
`each`, the `bingo` block and a worked ring ("Bingo" below).
`liven materials [<movie>]` lists the materials a movie, or with
`--style <name>` a style, may name, one line each with its five numbers,
and what each number says ("Materials", below). `liven check` on a cast
member prints its `material:` line after `rig:`.

```bash
swift run liven bingo
swift run liven curves
swift run liven materials Examples/bounce.liven
swift run liven moves Examples/chirp.toml --library <dir>
swift run liven behaviors Examples/behaviors.liven
```

A value a formula or a simulation works out is read as a number, and two
commands read one without drawing. `liven bingo --eval '<formula>'` works
one formula out and prints its value, a number or a point. Plain
arithmetic needs nothing else; with `--scene <movie>` the movie's `bingo`
block, its markers and its things are in scope and the readers reach them,
`--at <t>` is the time (0 where it is not given), and `--thing <name>`
works it out as one of that thing's own formulas, its names where the
thing's are and `pose` its acts' value of `--key` (`at` unless `size`,
`tilt` or `opacity` is given). A formula that breaks is refused as
`liven check` refuses one, with the offset and what was expected there.

`liven trace <movie> <thing>` prints a thing's values down the movie's
time, `<thing>` its `id`, a group's name or its address (`shape[3]`): a
header, then one line every `--every` seconds (0.25 unless given) from 0
to the movie's end, the time and each key's value to two places, `—` where
it has none (out of the frame, or past what the bake has reached). Its keys
are its `frame` formulas', then a simulated thing's `place`, `velocity` and
states; a thing with neither shows `at`, and `--key` shows one key alone.
Then a line for each thing it hit and when. A key the thing does not have
is refused with the keys it has.

```bash
swift run liven bingo --eval '= sqrt(2) * 100'
swift run liven bingo --eval "= at('ball', 2)" --scene Examples/bounce.liven --at 1
swift run liven trace Examples/bounce.liven ball-3 --every 0.5
swift run liven trace Examples/nudge.liven window-2 --key at
```

`liven fonts [<movie>]` lists the fonts a `text` shape's `font` can name,
under where each was found: the font files in `fonts/` beside the movie,
then the library's `fonts/` (`--fonts <dir>`, or `--library <dir>` for
`<dir>/fonts`), then the faces built into Liven (IBM Plex Sans, Sans
Condensed, Serif and Mono, every weight with its italic), then the faces
installed on the Mac. Each line is the name `font` takes and the name a
person reads. The built-in faces are IBM's, under the SIL Open Font
License 1.1, whose text stands beside them as `LICENSE.txt`;
`THIRD-PARTY-NOTICES.md` names them, and the app's About panel credits
them. A built-in file copied into a `fonts/` folder carries the license
with it, as `IBM-Plex-LICENSE.txt`. `liven outline <movie> <shape>`
writes a `text` shape as a group of paths in the movie file, `<shape>` its
`id` or its address (`shape[3]`); "Converting text to paths" below says
what it writes and when it refuses. With `--pen` it writes instead the pen
path of a text written by hand, as "Correcting a pen path" says. Neither
draws anything.

```bash
swift run liven fonts Examples/hello.toml --library <dir>
swift run liven outline card.liven title
swift run liven outline card.liven title --pen
```

In `vids`:

```bash
./vid scene check videos/short-atoms/overture.toml   # read it, say what is in it and what it needs
./vid scene shapes                                   # the vocabulary
./vid scene style paper                              # a style's values as TOML
./vid scene still <movie> --out /tmp/a.png --at 2.5 [--style paper] [--bind <json>]
./vid overture <slug> [--style paper] [--still 2.5] [--open]   # art/<slug>.overture.mov, ProRes 4444 with alpha
./vid short <slug>                                   # a Short: draws the movie over the head of the video
```

`./vid` builds the binary when a source is newer than it (into
`~/Library/Caches/vids/`, not the repo) and passes its arguments on.

## The three layers

| Layer | File | Says |
|---|---|---|
| Style | `styles/overture/<name>.toml` | ground, palette, shadow, timing, type |
| Movie | `videos/<slug>/overture.toml` | shapes, their resting poses, their acts, the markers |
| Bindings | made by `vid short` | the rects of the real picture the shapes end on, by name |

A movie never names a hex color or a curve. It asks for `blue` and for a
`fly`; the style decides what those are. That is where the consistency comes
from, and why `--style paper` redraws any movie in another look.

## A style

`styles/overture/tug.toml` is the look of the Shorts; `paper.toml` is a
second one. Every key is optional: one left out takes the value built into
the package, which is the `tug` look.

Four looks are built in. `tug` is the Shorts' look and the one a movie that
names no style gets, so their frames stay as posted. `neomod` is the
fallback and the look New writes (below).

`liven` is the app's old look: a near-black ground
of dots at a pitch of 40, a palette of the system's colors and a softer
shadow. It is carried so a movie that names it draws as it did, and the
examples drawn for that dark ground name it. It is loaded by name and never
offered (`Style.withheld`): neither the app's style pop-up nor New lists it.

`tooled` is Tooled, the tooled-leather manner Liven drew in before Neomod,
retired on 2026-12-06 and kept as the preset `Presets/tooled/`
(`Presets/tooled/docs/tooled.md`): a plain dark hide ground, `#594831`, its
palette, its `[drawing]` table, no shadow, IBM Plex Serif Bold and the
built-in cast drawn in it. The engine no longer carries it: a library that
installs the preset (Settings, General, Add Preset…) holds it in its
`styles/` and offers it as any other style folder, and a movie that names
`tooled` where no library holds it is drawn in `neomod` with the note any
missing style gets. It was first named `carved`, and once had a night
look, `tooled-night`, first `carved-night`; a movie that still names any
of the three is read as `tooled`.

`neomod` is Neomod (`docs/neomod.md`), in its one look: the slate blue
enamel of a 1950s console panel, `#5f7b86`, plain, on which every thing
stands as hardware does, a few solid enamel parts on a body cut on a tilt,
no line, one hard shadow straight down (`dy = -6`, no blur) and one part of
each thing lit. It carries the manner's palette (`panel`, `hood`, `plate`,
`cream`, `steel`, `black`, `brass`, the caps, the lights and `letter`, with
`white`, `gray` and `ink` mapped onto cream, steel and black), wobble 0, IBM
Plex Sans Condensed Bold and an engraved label, and names no `twin`. It is the
fallback: File ▸ New writes it, a movie whose style is found nowhere is drawn
in it, and its cast and its manner are what a style with none of its own
falls back to. A movie that still names `default`, the look Neomod replaced,
takes that path and is drawn in `neomod` with the note.

`liven` and Neomod are style folders (below, "Style folders")
carried in the engine: `liven/` holds the old look alone, withheld, and
`neomod/` holds Neomod's one look, its manner, its starter and the built-in
cast drawn in Neomod, the whole of the fallback chain.
`tug` is the engine's own values and is no folder.

`twin` is a top-level key any style may carry: the name of its other half,
the night of a day look or the day of a night one. The app switches a
movie between a style and its twin in one gesture ("The app"), so a pair of
your own, `dawn.toml` with `twin = "dusk"` and `dusk.toml` with `twin =
"dawn"`, gets the switch, as a style folder's day and night looks do. The engine reads the
key and draws nothing by it.

```toml
twin       the name of the style's other half, which the app switches to (optional)
[ground]   color, line, pattern (grid | dots | plain | none), pitch, line_alpha, line_width, to (a second color: a gradient), second, second_line, use
[palette]  <role> = "#rrggbb"; "<role>-dark" is the tone a page's folded corner takes; Neomod's palette stands under every palette, its three skin roles among it (on a light ground, `letter` from its `line` and `edge` from its `cream`), then the roles of Tooled's, retired, that Neomod lacks
[shadow]   dx, dy, blur, alpha (dx moves the shadow across, positive to the right, for a raking light; 0 by default)
[motion]   flight, tuck, clear, move (seconds), spin (the take-off tilt, in resting tilts), jaunt (how far past true its things move, 0 to 2; 0 by default: "The dial: jaunt"), carriage (the carriage behaviors a thing takes while a named move moves it; none by default: "What a moved thing carries")
[type]     font (a face's PostScript name; IBM Plex Sans Bold by default, `system` for Apple's system bold)
[gradient.<name>]  from, to | stops; angle | radial: a blend a path, rect or disc names as its color or stroke
[drawing]  height, line, detail, fine, edge, edge_offset, edge_tone, wobble, [[drawing.size]]: the widths a line, a detail line, a fine line and the light edge are drawn at, and the edge's opacity, by the size a thing is drawn, and how far a moving outline strays
[label]    case, tracking, color, second, least, [[label.size]]: how a member's name is drawn under a sprite that asks for it ("Style folders")
[pen]      band, cell, chip, name, sub, text, cell_sub, rule, connector, core, outline, edge, shadow, good, bad, caution, outside, accent, series: how a diagram is drawn ("Diagrams")
```

`pattern = "none"` leaves the frames transparent wherever no shape is.

A style may carry two grounds. `second` is its other ground's color, and
`second_line` the color its pattern is ruled in there, where that differs. A
movie is drawn on the first unless it says otherwise, and takes the second
with one override, `use`:

```toml
[style]
name = "neomod"
ground = { use = "second" }   # Neomod's deep teal, in place of its slate
```

Everything else of the look is the same on either ground. `neomod` and
`tooled` each carry a second (a deep teal, a bottle green); a style with one
ground is drawn on it whichever a movie asks for. In the app it is the
Ground control at the head of the Style pane's Ground section.

`[drawing]` says how wide lines are drawn, by the height a thing is drawn
at. A shape names a width as `stroke_width = "line"` (an outline),
`"detail"` (a line inside an outline) or `"fine"` (the outline of a thing
whose parts are too narrow for the line), and the light edge (`edge = true`,
under "Paint") takes its width and offset from here. The top-level values
are the large register, at `height`; each `[[drawing.size]]` row is the
values at a smaller height, and between two rows a value is drawn in
proportion to the height. The built-in values are these:

```toml
[drawing]
height = 240              # the height in px the values below are drawn at: the large register
line = 6                  # an outline's line
detail = 4                # a line inside an outline
fine = 3                  # the outline of a thing whose parts the line would fill in
edge = 4                  # the light edge's width
edge_offset = [3, 3.5]    # the light edge's offset, right and down, in px
edge_tone = 1             # the light edge's opacity, 0 to 1
wobble = 0                # how far a moving outline strays, in px at `height`; 0 is none

[[drawing.size]]          # the values at a smaller height; each row's height is below `height`
height = 96
line = 4
edge = 2.5
edge_offset = [2, 2.5]
edge_tone = 0.85          # dimmer as a thing shrinks, since a thin bright edge reads hot

[[drawing.size]]
height = 48
line = 1.5
edge = 1
edge_offset = [0.75, 1]
edge_tone = 0.7

[[drawing.size]]
height = 24
line = 1
edge = 0.75
edge_offset = [0.5, 0.75]
edge_tone = 0.6
```

A row may leave out `detail`, `fine`, `edge` and `edge_offset`: each is then the
row's `line` times the top-level value over the top-level `line`; one that
leaves out `edge_tone` has the top-level tone. A style's
`[drawing]` overrides the built-in values key by key, and its `size` rows,
when it gives any, replace the built-in rows whole. `liven check` refuses an
unknown key, a value at or below 0, an `edge_offset` that is not two
numbers, an `edge_tone` outside 0 to 1, a `wobble` below 0, a `wobble` in a row, a row at or above `height`, and two rows of one height. A thing
outside a cast member is drawn at the top-level values; how a cast member's size chooses
its widths is under "Cast members".

`wobble` is a hand's redrawing, in motion only. While a thing moves, turns
or scales, every outline it draws, its light edge and its core with it, is
bent by up to `wobble` pixels, the more the faster it goes, and redrawn about
eight times a second, held between. At rest the outline is true. A long
side bends along its length, a `rect`'s or a `line`'s as a path's does: an
outline is cut into pieces no longer than 16 px before it is bent. The bend is
worked out from the frame's time alone, so a movie draws the same on every
render, and each shape's bend is its own by its `id`, or with none by the
group or sprite it is in and its place there, so a shape added elsewhere in
the file leaves it as it was. It is one value of the look, stated at `height` and scaled as a line
is, so a row takes none. `tooled` sets 3; every other
built-in look sets 0, which is none.

`[pen]` says how a diagram is drawn in the look ("Diagrams", under "A
movie"): which role each of its parts is painted in, and whether its boxes
are outlined, cast the light edge or cast the shadow. Each color is a
palette role or a `#rrggbb`, and `liven check` refuses a role the style
lacks, an unknown key and a `series` that is not eight roles. These are
`tug`'s, the values a style without a `[pen]` of its own draws in:

```toml
[pen]
band = "#24272d"          # a layer's band
cell = "white"            # a cell on it
chip = "white"            # the chip a crossing's label sits on
name = "white"            # a band's name, the title and a label beside an arrow
sub = "gray"              # a band's second line
text = "ink"              # a cell's name and a chip's label
cell_sub = "#5b616b"      # a cell's second line
rule = "#3a3f47"          # the rule between a band's name and its cells; "none" draws none
connector = "gray"        # a crossing's arrows
# core = "cream"          # a narrower line down each arrow, a tube; absent by default
# outline = "line"        # boxes stroked in this role, at the `[drawing]` line for their height; absent by default
edge = false              # bands and arrows cast the light edge
shadow = false            # boxes and arrows cast the style's shadow; type never does
good = "green"            # the tones
bad = "red"
caution = "amber"
outside = "#3a3f47"       # a layer outside the system
accent = "blue"
series = ["blue", "amber", "green", "pink", "teal", "violet", "orange", "red"]
```

`neomod` draws its boards in `hood` on `plate` faceplates with no line and
one hard shadow straight down, and a layer outside the system on `navy`;
`tooled` draws on `hide` with every box cut in `line`, its arrows as tubes
and the light edge on its bands and arrows.

A movie overrides its style under `[style]`, key by key, and those overrides
win over whatever style is named, on the command line too. A gradient is the
exception: `[style.gradient.<name>]` in a movie adds a gradient, or replaces
the style's of that name whole, never key by key. Two of the five
Shorts carry one, kept so their frames stay exactly as posted:
`short-language` (its own amber and green, a lighter shadow) and
`short-layout` (a lighter blue).

`[style] name` is a style's bare name, looked up in the styles folder, or a
path ending `.toml`, which names the file itself: a relative path is read
from the movie's folder, so a movie and a style saved beside it travel
together. `--style <path>` on the command line stays relative to where the
command is run.

`liven style` prints a style's every value as TOML, the ones its file leaves
out included, in the shape of a style file that would say them all. It
writes nothing, and it is how to learn a style's palette without reading the
engine:

```bash
swift run liven style                          # the built-in `tug`
swift run liven style default                  # a built-in, or a style of the library by name
swift run liven style paper --library <dir>    # `<dir>/styles/paper.toml`; `--styles <dir>` names the folder itself
swift run liven style styles/paper.toml        # a style file
swift run liven style Examples/chirp.toml      # the style a movie is drawn in, its `[style]` overrides applied
swift run liven style Examples/chirp.toml --style default   # the movie's overrides over another style
```

A file of only a style's keys (`name`, `ground`, `palette`, `shadow`,
`motion`, `type`, `gradient`, `drawing`, `label`, `twin`) is a style; any other file is a movie. `--style` is for a
movie: given with a style's name or file, it is refused.

`liven take <movie> <name> --library <dir>` copies the library's cast member or
picture `<name>` beside the movie, as dropping it on the Stage would: a
cast member into `props/` with the pictures it draws, a picture into `pictures/`
with its note. It prints what it copied and how the movie uses the member.
Where the movie already has a member of that name, that one is used and
nothing is copied. It refuses a name the External Cast does not have, and a copy that
would replace a different file beside the movie, writing nothing. It is the
command the assistant takes a member with, and names `--library` once.

```sh
swift run liven take Examples/chirp.toml badge --library ~/Liven
```

`liven reference <video | image> --out <dir>` reads a reference as the app's
Import… reads one ("The app"), with no model, and
writes what it read into a folder: each shot's strip as `shot-<n>.png`, a
labeled grid of its frames; `shots.json`, with the reference's kind and
size, a video's length and cut times, and each shot's strip with a video's
span and frame times, kept to the thousandth of a second, and what was
heard with the rate it was spoken at; and `words.json`, the words as heard
in the words file's form, where the reference has speech. An image is one
shot with no span and no words. It writes no treatment, since writing one
needs a model; the folder is what a person or an assistant reads to write
one. It prints a line for what it wrote, one for each shot and one for what
was heard. It writes into a new or empty folder, or one it wrote before,
whose strips it clears first; a folder holding anything else is refused
before the reference is read. A video longer than three minutes is read
across its whole length by frames sampled at a coarser step, about as many
as a three-minute video's reading holds, and its line says the step.

```sh
swift run liven reference ad.mov --out /tmp/ad-shots
```

### Style folders

A style may be a folder rather than one file: its looks, the cast drawn in
them, and the manner an assistant draws new members by, kept together. A
folder is a style folder when it holds `style.toml`:

```text
ink/
  style.toml          the look `ink`
  style-night.toml    the look `ink-night` (optional)
  manner.md           the manner's text, sent to the assistant (optional)
  manner.toml         its name and two sentences (optional, with manner.md)
  starter.toml        what New Cast Member… writes (optional)
  props/              the style's cast (optional)
```

Each look file is a style file, as above, named by its folder: `style.toml`
is the look `<folder>` and `style-night.toml` the look `<folder>-night`,
whatever `name` the file writes. A movie names a look as it names any
style, `[style] name = "ink-night"`, and each look writes its own `twin`, so
`ink`'s `style.toml` says `twin = "ink-night"` for the app's Day and Night
switch. When a member is drawn alone, its day is the folder's look with the
lighter ground and its night the one with the darker; a folder of one look
draws it on both.

A style's name is looked up in this order: a path ending `.toml`; the
styles folder's `<name>.toml`; its folder `<name>/` (or, for
`<name>-night`, that folder's `style-night.toml`); the folders the engine
carries; a former name (`carved`, `tooled-night`, `carved-night`), read as `tooled` there; and last `tug`.
So a flat file of a name wins over a folder of it, and a library's folder
over a carried one. A style a movie names that is found nowhere does not
stop the movie: it is drawn in the fallback look, the folder that holds
the fallback cast (`neomod`), and `liven check` and the app say which style
was not found and which was used, a note that fails nothing. The movie's
file still names its style, so the movie is drawn in it again once it can be
found. A style named on the command line (`--style`, `liven style <name>`)
that is found nowhere is refused.

**Its cast.** A sprite's cast member is looked for in `props/` beside the movie,
then in the `props/` of the folder the movie's style comes from, then in
the cast the engine falls back to, `neomod`'s. A movie in a
style with no cast of its own draws Neomod's, and a movie in a style folder
with a cast, as the Tooled preset's is, draws that; a style folder's own member
of a name is drawn in its place, and switching the movie's style switches
the cast it draws from. The External Cast is not read by the engine: a member of
the External Cast is taken beside the movie first (`liven take`, "Insert in Movie"),
as before. A style that shares the built-in cast's names is drop-in for it,
so its members should take the same params.

**Its label.** `[label]` says how a member's name is drawn under a sprite with
`label = true` ("Cast members"). Left out, it is the rule Liven has always drawn
by, which the Tooled preset's look writes out:

```toml
[label]
case = "upper"        # upper | lower | title | none
tracking = 180
color = "letter"      # a role or a hex
# second = "paper"    # left out by default: the color on the style's second
                      # ground, where one color cannot read on both
least = 96            # no label below this drawn height

[[label.size]]        # the type's height by the use's drawn height, read
height = 240          # linearly between rows and held past the ends
type = 19
[[label.size]]
height = 96
type = 10
```

`[[label.size]]` rows, when given, replace the default rows whole.
`liven check` refuses a `case` not one of the four, a `tracking` that is
not a number, a `least` below 0, a row's `height` or `type` at or below 0,
two rows of one height, and an empty list.

**Its manner.** `manner.md` is the text an assistant draws by, and
`manner.toml` names it in three strings:

```toml
name = "Tooled"
rules = "with every line a cut in `line`, …"      # one clause: what every drawing follows
shape = "a cast member with `height` and …"              # one clause: what a new member is written as
```

A movie's assistant is sent its style folder's manner, or, where the folder
has none or the style is a flat file, the manner of the cast it falls back
to, the manner of the folder the fallback cast is drawn from, which today is
Neomod's: so a movie in `liven` or `tug` is told Neomod's manner and draws
Neomod's members, the two falling back together. A member is drawn alone on that manner's
folder's day and night looks, or on its one look where it has one, as
Neomod does. `starter.toml` is the cast member New Cast Member… writes,
with `{{name}}` wherever the new member's name goes; a folder with none
takes the fallback's.

**Installing one.** A preset brings a style folder under its `styles/`, and
installing it copies the folder whole into the library's `styles/`, where
the app's style pop-up offers each of its looks. The library's own
`props/` stays the External Cast, apart from any style.

**What a folder can say.** A style folder is assets alone: everything in it
is a style file, a cast member or text, so it can ask for anything those and the
engine's drawing keys can say, and nothing more. A manner that needs a way
of drawing the engine does not have, a brush or a texture it cannot make
from shapes, still needs that added to the engine first.

## A movie

```toml
size = [1080, 1920]        # the Stage's size; the default
fps = 30                   # the tempo, frames a second; the default
end = 4.2                  # only for a movie nothing tucks or exits from
poster = "sessions"        # the frame an exported movie shows as its picture; a time
shutter = 0.5              # the share of a frame's time the shutter is open, 0 to 1: a written frame blurs what moves; 0 by default
samples = 8                # how many pictures a shuttered frame averages, 2 to 32; the default
jaunt = 1                  # how far past true its things move, 0 to 2, over its style's; 0 by default ("The dial: jaunt")

[style]
name = "tug"               # the default; `[style.palette]` and the rest override it

[beats]                    # the markers: named times on the Score. `snap` is special: the ground clears from it, and a tuck starts at it
sessions = 3.42
snap = 5.2
plug = { cue = "it plugs in", on = "plugs" }   # a marker may quote the narration: "Narration", below

[stills]                   # named moments, each a time; they draw nothing
poster = "snap+0.3"

[physics]                  # what a simulation's things share: "Physics", below
gravity = [0, 1800]

[narration]                # what `liven transcribe` makes the words from: "Narration", below
script = "script.txt"

[camera]                   # the movie seen in depth, through a lens: "A camera", below
view = "room.wide"

[template.small]           # shared keys; a shape takes them with `like = "small"`, table merged into table
kind = "pill"
size = [440, 116]

[[shape]]                  # drawn in file order, later over earlier
like = "small"
color = "blue"
at = [330, 300]            # the center at rest; or `corner = [left, top]`
size = [440, 116]          # or one number: a square, or a width for a shape whose content fixes its height
tilt = -4
fly = { land = 0.18, from = [-760, -60] }
move = { at = "sessions", to = [540, 600], scale = 1.35, fade = 0.45, gone = true }
tuck = { cell = "atoms.session" }
```

A template may itself be `like` another, and a shape that takes it takes the
whole chain: each template's keys laid over the one it is like, table merged
into table, and the shape's own over all of them. So the one cut every part
of a thing shares is written once, and each part's template says only what
it adds:

```toml
[template.cut]
kind = "rect"
color = "slate"
radius = 6

[template.flap]
like = "cut"
size = [200, 60]
```

A template's `like` that names no template, and a chain that comes back to
a template it has passed (`template.a` is like itself, `a → b → a`), are
refused. A cast member's templates chain the same way.

A movie with no `[[shape]]` is its ground alone, one frame long unless it
gives `end`: the app's File ▸ New writes one, `size` and `fps` and nothing
else.

A movie in which nothing has an act (no `fly`, `appear`, `move`, `accent`, `tuck`,
`exit`, `blink` or `type`, a cast member's shapes included, and no ground that
clears) is a still: one frame, and it needs no `end`. Given `end`, it holds
that long as a video. The first act a movie gains makes it a movie that
moves, which needs `end` where nothing tucks or exits. So does a shape that
moves while it stands, with no act written: a `wave`, a `crop`, and a `mark`
whose state is working, awaiting or background. A movie holding one is not
a still.

`[stills]` names moments of the movie, a name and a time each, the time
written as any time is, so a still marked on a marker follows the marker. A name
is letters, digits and `_`. A still changes no frame: it is what
`liven still --still <name>` draws and what the app's Export Stills writes.
A pile takes no `[stills]`.

`poster` is the movie's poster frame: a time, written as any time is, so a
poster on a marker follows the marker. Every movie Liven writes from it
(`liven render --movie`, `liven export`, the app's Export Video… and Export
Folder…) carries that frame, the frame nearest the time, held to the movie's
last, in two places: as the file's artwork, a picture of the frame in its
metadata, which is what Finder, Quick Look and Photos show for the movie; and,
in a `.mov`, as the movie header's poster time, the frame QuickTime names as the
poster. An `.mp4` has no poster time, and carries the artwork alone. A
movie with no `poster` is written as ever, and the Mac picks its picture. A
poster changes no frame, and a shot's video from Export Shots… carries it only
where the shot holds its frame. A time before 0, and a marker the movie does
not write, are refused.

`shutter` blurs what moves in every picture Liven writes. It is the share of
a frame's time the shutter stands open, from 0 to 1: with `shutter = 0.5`
at 30 fps a frame is the average of `samples` pictures, 8 by default and from
2 to 32, spread evenly across the 1/60 s from the frame's own time, so a
thing that crosses the frame in that time is drawn as the streak it would
leave on film and a thing at rest stays sharp. It reaches every written
picture: `liven render` and `liven still`, `liven export`, Export Video…,
Export Folder…, Export Stills, Export Shots…'s videos and its animatic. The
Stage plays one picture a frame, as fast as it can, and the Document pane
says so beside the two fields. A frame whose open time lies inside one quiet
span is drawn once, so a still stretch costs what it did; a frame that moves
costs `samples` pictures. A simulated thing stands on the straight line
between the two steps of its bake around each sample's time. `shutter = 0`
and no `shutter` draw the same picture, byte for byte. A `shutter` outside 0
to 1 and a `samples` that is not a whole number from 2 to 32 are refused.

A time is seconds, a marker's name, or a marker and an offset (`"snap+0.3"`).
A number written in digits may stand where the marker does (`"2+0.3"`),
which is what a cast member's time param leaves behind.

A shape, a group or a sprite may say `hide = true`: nothing of it is
drawn, nor of anything in a hidden group however deep, nor of a hidden
sprite's cast member, in the app, in `liven render` and `liven still`, and in every
export. It keeps its place in the draw order and its times in the schedule,
so the Score still shows it. `lock = true` changes no pixel: the app
will not select, drag or paste on a locked thing, nor on anything in a
locked group, until it is unlocked. `wobble = false` keeps an outline true
while its thing moves, in a style whose `[drawing] wobble` would bend it
(`wobble` under "A style" above), and for everything in a group or a
sprite that says it. Each is `true` or `false`, and a
template may say either for the shapes that take it.

A `hide` that is a formula is worked out first, when the movie is read,
before anything else of its thing. One that gives anything but 0 leaves the
thing out of the movie with everything in it: nothing else of it is filled
or worked out, so it has no Score channel and counts for no `clip`, `trace`,
`of`, `on` or reader, and a name that reaches it is refused saying which
`hide` formula left it out. 0 shows it, as `hide = false`. It is how a cast
member turns a part or a shape off by a param (`hide = "= '$hat' == 'none'"`)
at no cost. A plain `true` is the eye's, as above, and the eye pressed on a
movie's thing whose formula shows it writes `true` in the formula's place.

### The acts, in order

| Act | Keys | What it does |
|---|---|---|
| `fly` | `land`, `from` (offset from rest) or `from_at` (a place), `flight`, `spin`, `scale`, `fade`, `arc`, `ease` | Flown in on an ease-out, at rest at `land`. `scale` is its size at take-off; `fade` seconds of fading in; `arc` lifts it that many px at the middle of its way, as a `move`'s does. |
| `appear` | `at`, `dur`, `scale`, `spin`, `hinge`, `parts`, `ease` | Grown from `scale` (0.72) and faded in where it stands, over the back two thirds of `dur`. For the thing three others close into. `spin` is the degrees it is turned from as it starts to grow, turning to its resting tilt, about the point it is placed by or, with `hinge`, about that point of its box at rest, one of the pivot names (`top-left`, `bottom`, …), which stays where it stood as the thing swings round it; a group's box is the box round what it draws. `parts`, on a sprite, is the seconds between a part of its rig and the part it is in: each part appears for itself about its joint, from the rig's root outward, a part made of something that gives passing its size and coming back by its `jaunt`, while the sprite itself only fades in; a thing with no parts appears whole. |
| `move` | `at`, `stagger`, `dur`, `to`, `size` or `scale`, `tilt`, `skew`, `opacity`, `color`, `stroke`, `stroke_width`, `morph`, `fade`, `gone`, `arc`, `spin`, `ease`, `d`, `along`, `orient` | A trip to another pose, ease in and out. `opacity`, `color`, `stroke` and `stroke_width` are where it arrives and holds; see "Paint and opacity on a move" below. `skew` arrives and holds too, and `scale` may be two numbers, a true scale of each axis; see "Skew, flip and pivot" below. `morph` turns a page into a row; `d`, on a `path`, makes its outline another; `along` travels a path in place of `to`, and `orient` turns with it. `fade` is where in the trip it starts to fade out; `gone` removes it at the end. `arc` makes it a throw: steady across and lifted that many px at its middle, a ball's bounce. `spin` is the degrees it turns as it goes, over its `tilt`, a whole turn ending as it stood. A move may start before 0 s, so its shape is in flight on frame 0. One table or a list. |
| `tuck` | `cell`, `at` (default `snap`), `stagger`, `dur`, `fit`, `light`, `ease` | The match cut: onto a rect of the real picture, fading onto it over the last third. `fit` is `rect` (take the cell's width and height), `width` (take its width, keep the shape), or `box` (a mark onto a dot). `light` rings the cell as the shape arrives. |
| `accent` | `at`, `stagger`, `dur`, `scale`, `by`, `tilt`, `fade`, `color`, `wave` (`bump`), `count` (1), `decay`, `ease` | A flourish in place, over whatever the other acts give it, and nothing outside its own `dur`. One table or a list. |
| `draw` | `at`, `stagger`, `dur`, `from` (0), `to` (1), `ease` | On a `path`, `rect` or `disc` with a stroke: the stroke revealed along its length, its drawn end running from `from` to `to`, shares of the outline's length from its start; with `to` below `from` it erases. The fill is left alone. One table or a list. |
| `exit` | `at`, `dur`, `by`, `fade`, `scale`, `spin`, `hinge`, `arc`, `parts`, `ease` | For a movie with no picture under it: off by `by`, fading unless `fade = false`. `scale` is its size at the end as a multiple of its size as it starts to leave; `spin` the degrees it turns as it goes, about its `hinge` where it names one, as an `appear`'s does. `arc` lifts it that many px at the middle of its way. `parts`, on a sprite, is the seconds between a part of its rig and the part it is in: the parts furthest from the root leave first and the root last, each into its joint, and the sprite goes with its root. |
| `blink` | `at`, `off` (0.4), `on` (0.5), `count` (3), `stay` (true) | From `at`: dark for `off` seconds, lit for `on`, `count` times over, then lit for good. With `stay = false` it never relights after the last dark begins, and has left the movie. On a shape or a group. |
| `type` | `at`, and `cps` (20) or `dur` | On a `text` shape only: its characters arrive one at a time from `at`, `cps` a second, or the whole line over `dur` seconds. |

A shape with neither `fly` nor `appear` is there from frame 0. `stagger` is
multiplied by the shape's place in the file (or its `index`), so six shapes
with `stagger = 0.05` leave one after another. `shadow = false` drops the
style's shadow under one shape. Shadows do not stack: where two shapes'
shadows overlap, the ground under them darkens once, as one light would
darken it, and a shape painted over a shadow clears it where it paints; a
soft shadow, one with `blur`, takes the darker of the shadows that reach a
pixel. `opacity`, from 0 (not there) to 1 (as
painted, the default), is how much of a shape or a group shows at rest; a
group's multiplies its shapes', so a shape at 0.5 in a group at 0.5 shows at
a quarter, and every fade an act gives multiplies with it.

`z` puts a thing in front of or behind the things beside it: a number, or a
formula worked out when the movie is read, as `index` is, larger in front. A
shape, a group, a sprite and a part of a cast member take it; a slot does
not. Things are ordered within a *stack*: the top level, each group of the
movie, each sprite, and each part that gives a `z`. A part that gives none,
and a slot, belong to the stack above them, so the shapes of a sprite sort
across its parts: a hand drawn in the arm's part goes in front of the body
by its own `z`. A group, a sprite or a part with a `z` is placed whole, as
one run of its shapes, with its own order inside it kept. In a sprite or a
part everything takes part, a thing with no `z` counting as 0; at the top
level and in a movie's group every shape takes part, and a group takes part
only when it gives a `z`, a group with none keeping the places its shapes
hold. Equal ones keep the file's order, and the things a stack sorts fill
the places its things held among the others, so nothing outside it moves.
Where nothing gives a `z`, the file's order is the draw order. A shape a
`z` moves keeps the `index` its place in the file gave, so its `stagger`
is what it was, and its `clip`, `trace`, `op` and wobble are the file's
too. A cast member's shape may take it from a param,
`z = "= $thumb_front * 2 - 1"`; to change the order in time, give the
thing a `frame.z` ("In each frame: frame"). A thing held in a sprite's
slot goes with the part the slot is in: to send an arm and what its hand
holds behind the body together, write the `z` on the arm's part; to move
the held thing alone, write it on the held thing.

`echo` on a shape, a group or a sprite draws the thing's earlier selves
behind it, a trail: `echo = { count = 6, gap = 0.04, fade = true }`, each key
optional and those its defaults. Copy `j`, from 1 nearest to `count`
farthest, is the thing whole as it stood `j × gap` of its own seconds before (under a clock, the clock's seconds, as `ago` reads them): its place,
size, angle, opacity, `draw`, typing, blink, `clip` and `trace` all as they
were then, so it works alike for acts, `frame` formulas and physics. The
farthest is drawn first, and with `fade` copy `j` shows at
`(count + 1 − j) / (count + 1)` of the thing's strength. A copy casts no
style shadow (a `crop` draws its own as always), draws nothing where the
thing was not in the frame, and none is drawn while the thing is hidden.
A shape's copies go just before it in draw order; a group's, of all its
shapes, just before the first of them drawn. An echo has no Score channel
and cannot be selected. `count` is a whole number from 1 to 32 and `gap`
seconds above 0; `echo = 3` is refused, saying it is a table.

#### Curves

`ease` names the curve a `fly`, `appear`, `move`, `draw`, `tuck` or `exit` travels
on. With none, each moves as it always has: `fly` and `appear` on
`out-cubic`, `move`, `draw` and `tuck` on `in-out-cubic`, `exit` on `in-cubic`. The
names are `linear`; `in-quad`, `out-quad`, `in-out-quad`; `in-cubic`,
`out-cubic`, `in-out-cubic`; `in-quart`, `out-quart`, `in-out-quart`;
`in-expo`, `out-expo`, `in-out-expo`; `back` (overshoots and settles);
`bounce` (lands and bounces); `elastic` (rings past rest); and `spring`,
`spring-soft` and `spring-snappy`, which swing past rest by a quarter, a
tenth and four tenths of the travel. Two forms are written by hand:
`ease = [x1, y1, x2, y2]` is a cubic bezier as CSS writes one, with `x1` and
`x2` from 0 to 1, and `ease = { spring = { bounce = 0.3 } }` is a spring of
that bounce, from 0 to 0.9. A spring overshoots and settles inside the act's
own time, so the act still ends where the Score shows it ending.

Two curves go the other way first, the law of anticipation in
`docs/motion.md`. `anticipate` goes back by 0.08 of the trip over the first
quarter of its time, then out and easing to rest on `out-cubic`;
`anticipate-back` winds back the same and then passes its mark a little and
comes back, as `back` does. Each takes the share it winds back by as a table,
`ease = { anticipate = 0.12 }` or `ease = { anticipate-back = 0.12 }`, from 0
to 0.5. A smaller share winds back for less of the time too, so the curve
runs on to `out-cubic` (or `back`) unbroken as the share falls to 0, and a
share of 0 is that curve exactly. In a move's acts the share may be a formula,
which is how a move follows the dial: `ease = { anticipate = "= 0.08 * jaunt()" }`
winds by the law's share at `jaunt` 1, twice it at 2, and not at all at 0.
The same wind goes before any other curve with `then`:
`ease = { anticipate = 0.1, then = "in-cubic" }` goes back by a tenth of the
trip and then leaves on `in-cubic`, and at a share of 0 is `in-cubic` exactly.
It is how a thing swells before it shrinks away, and how a move whose own
curve is not `out-cubic` winds. `anticipate-back` takes no `then`.
On a turn, a spin or a `move` with `tilt`, the thing turns the other way
first; on `appear`'s scale the wind falls while the thing is still faint, so
a thing that should gather by its size is better written as a `move` from a
size it can be seen at.

A curve that changes speed at once strikes the thing it moves, there, by
that change of speed along the line the thing was traveling ("When it is
struck", under "Materials"). The `in-` curves and `linear` end at full speed,
so each strikes once, where it lands; `bounce` strikes at each of its four
landings, each softer; a bezier written to end at speed, its second handle
below or above its end and not straight under it, strikes once where it
lands, by the slope it ends on, so `[0.3, 0, 0.7, 0.85]` lands at half its
trip's mean speed. Every other curve ends at rest and strikes nothing: the
`out-` and `in-out-` curves, `back`, `elastic`, the springs, a bezier that
ends at rest and the two that wind back.

On `appear`, `ease` shapes the growing, and the fading in stays steady. On a
`move`, it is the trip's one curve: it shapes the size, scale, tilt and
morph, and on a throw (`arc`) the travel across as well, which is otherwise
steady.

#### Accents

An `accent` is a flourish in place: a pulse, a shake, a wiggle, a hop or a
flash. It takes any of five properties, each its peak: `scale` (its size as
a multiple), `by` (an offset, `[x, y]`), `tilt` (degrees), `fade` (how far
it dims, 0 to 1) and, on a shape that has a `color`, `color` (a color it
flashes: a palette role or `#rrggbb`, never a gradient), and changes at
least one of them. Its `wave` says how the
peak is reached: `bump` goes out and back, `count` times; `swing` goes out to
one side and then the other, `count` times; `decay = true` lets either die
away as it goes. With no `ease` its wave runs steadily, so a bump leaves and
comes back at speed, as a thing that was struck does; an `ease` is the curve
its time runs through the wave on, so `ease = "in-out-cubic"` leaves from rest
and comes back to rest, and `out-cubic` goes out fast and eases back. A curve
that goes back before it goes takes a bump the other way first, a dip before
a swell, and one that passes its mark takes it through true at the end. It
runs for `dur` (the style's move) from `at`, staggered by
index on a shape, and is nothing at its start and its end, so it changes no
other act and not when the thing leaves. `fly.spin` multiplies the resting
tilt; an accent's `tilt`, like `appear.spin` and `exit.spin`, is in degrees.

```toml
accent = [
  { at = 1.2, scale = 1.12 },                                              # a pulse
  { at = 2.0, by = [16, 0], wave = "swing", count = 4, decay = true },    # a shake
]
```

#### Paint and opacity on a move

A `move` changes how a shape is painted, and how much of a shape or a
group shows, as it changes where it stands. Each is a target it arrives at
over the move, on the move's curve, and holds until a later move names it
again, as `to` and `tilt` do:

```toml
move = [
  { at = 1.0, color = "teal" },                              # recolored where it stands
  { at = 2.0, opacity = 0.3 },                               # dimmed, and left dim
  { at = 3.0, stroke = "ink", stroke_width = 10 },           # an outline drawn in, on a rect
  { at = 4.0, opacity = 1, color = { from = "teal", to = "blue" } },
]
```

- `opacity` is 0 to 1, a move's arriving value of the shape's or group's
  resting `opacity`. It differs from `fade`, which takes a thing out to
  nothing over the end of its trip: a move gives one or the other, never
  both.
- `color` is on a shape whose kind has a `color` (every kind but `mark`,
  `crop` and `picture`). On a `path`, a `rect`, a `disc` or a `text` it may be a
  gradient, by name or written inline, as their resting `color` may; on
  every other kind it is a palette role or `#rrggbb`. A `page`'s folded
  corner follows it in the color's darker tone. A group draws nothing and
  takes no `color`.
- `stroke` and `stroke_width` are on a `path`, a `rect`, a `disc` and a `text`, as at
  rest. A shape with no stroke gains one as it fades in; one with no fill
  given a `color` is filled as it fades in. A path with neither, drawn in
  the style's `ink`, blends from that ink.

Two colors blend through their premultiplied sRGB values, so a color
blended toward a clear one fades rather than darkening on the way. A color
and a gradient blend as a gradient of the color at the gradient's stops,
and two gradients blend stop for stop, a linear one's `angle` with them.
Two gradients blend only when both are linear or both radial and they have
as many stops; `liven check` refuses a move that asks otherwise, naming the
key it blends from. At its end a move's paint is exactly its target.

#### Drawing a stroke

A `draw` writes a line on as a pen would, and takes it back. Over its `dur`
from `at` (staggered by index) the stroke's drawn end runs from `from` to
`to`, each a share of the outline's length from where the outline starts:
the first point of a path's `d`, and the point a `rect` or a `disc` begins
its outline at. A dash, a cap and a join are the stroke's own, so a dashed
line draws on dash by dash. Before its first draw the stroke stands at that
draw's `from`, so a stroke drawn on from 0 is not there until it starts;
after a draw it holds at that draw's `to`, until the next draw takes it on.
The fill is left alone: a filled `rect` keeps its fill while its outline
draws round it. A shape with no outline, or one with no stroke, is refused;
`fill = false` strokes the outline in `ink`. There are two exceptions, both
said where they belong: a `text` takes a `draw` with no stroke and fills
each letter as the pen finishes it ("Text and fonts"), and a shape a
`trace` names takes one too, since its line is read and need not be seen
("Tracing a line"). A stroke erased to nothing on a
shape with no fill has left the movie.

```toml
[[shape]]
kind = "path"
d = "M 0 40 C 40 0, 80 80, 120 40"
stroke = "ink"
at = [640, 360]
size = [480, 160]
draw = [{ at = 0.5, dur = 1.2 }, { at = 4, dur = 0.6, from = 1, to = 0 }]   # on, then off
```

`enter = "draw-on"` and `leave = "draw-off"` are those two draws as moves.

#### Morphing an outline

A `move` on a `path` may give `d`, and over the move the path's outline
becomes that one, on the move's curve, beside whatever else the move does.
The new outline holds afterwards, so the next move with a `d` starts from
it, and a list of moves can take a shape through several outlines and back.
The `d` is written in the path's `box`, as its own `d` is.

Both outlines are first made of cubics alone, so lines, quads and arcs all
blend, and then their points are paired in order: the first subpath with the
first, its first point with the first point. The two must have as many
subpaths, each open or closed alike, which `liven check` says with both
counts when they do not. Where a pair differs in segments, the one with
fewer has its longest segments split in half until they match, so any two
outlines with matching subpaths morph; two written with the same number of
segments morph exactly as written. Start both at the same corner and go
round the same way, or the shape turns inside out on its way.

```toml
[[shape]]
kind = "path"
d = "M 0 0 H 100 V 100 H 0 Z"                 # a square
box = [100, 100]
color = "teal"
at = [640, 360]
size = 200
move = [{ at = 1, dur = 0.6, d = "M 50 0 L 100 50 L 50 100 L 0 50 Z" },   # to a diamond
        { at = 2.5, dur = 0.6, d = "M 0 0 H 100 V 100 H 0 Z" }]            # and back
```

#### Traveling along a path

A `move` may give `along` in place of `to`, and the thing travels a path:
its center runs the path's length under the move's curve, by distance, so
it keeps an even speed where the path bends tightly and does not hurry
round a long straight. `along` is one of two things:

- **Path data**, as a `path`'s `d`, written in the frame's pixels, or the
  group's for a thing in one. It is laid from where the thing stands as the
  move starts: its first point is there, wherever it is written.
- **The `id` of a `path` or a `text` shape**, the track, which is followed where it is
  drawn: as it moves, scales, turns or morphs, the traveler stays on it,
  so a road drawn on screen and the car on it agree. The traveler goes to
  the track's start as the move begins, and `liven check` notes one that
  does not already stand there, since it jumps. A track may not itself be
  traveling along a shape, nor be in a group that is.

`orient = true` adds the path's direction to the thing's tilt, so an arrow
or a car turns with the road, and after the move it keeps facing the way
the path last ran. `along` beside `to` or `arc` is an error; `size`,
`scale`, `tilt`, `fade` and `gone` go with it as on any move, and a group's
`move` takes `along` and `orient` too. A thing standing at the end of a move
along a path is not dragged on the Stage, since its place is the path's
end: move the path instead.

```toml
[[shape]]
kind = "path"
id = "road"
d = "M 0 300 C 300 0, 600 600, 900 300"
box = [900, 600]
stroke = "ink"
fill = false
at = [640, 360]
size = [900, 600]

[[shape]]
kind = "path"
id = "car"
d = "M 0 0 L 40 15 L 0 30 Z"                   # an arrowhead, pointing along x
color = "teal"
at = [190, 360]                                # the road's start
size = [40, 30]
move = { at = 0.5, dur = 3, along = "road", orient = true, ease = "linear" }
```

#### Clipping to an outline

`clip = "<id>"` on a shape or a group names a `path`, `rect`, `disc` or `text`, and
the clipped thing is drawn only inside that shape's outline, as the outline
stands in each frame. So the mask's own acts animate it: a wipe is a `rect`
that moves, an iris is a `disc` that grows, a reveal along a curve is a
`path` that morphs. The mask is drawn as any shape is; with `hide = true` it
draws nothing and still clips, which is the usual mask. A group's `clip`
reaches every shape in it, however deep, and a shape inside a clipped group
with a `clip` of its own is drawn where both outlines overlap. While the
mask is not in the frame, before it arrives or after it leaves, nothing of
the clipped thing shows. A `clip` that names no shape's `id`, names a kind
with no outline, or names the shape itself is an error.
A union built by `op` that is drawn nowhere and named only as a `clip` (see
"A path") is a cheap mask under the GPU painter, which clips to where any of
its operands covers without combining them.

```toml
[[shape]]
kind = "rect"
id = "wipe"
radius = 0
at = [-320, 360]                               # off the left edge
size = [640, 720]
hide = true
move = { at = 0.5, dur = 1, to = [640, 360] }  # across, revealing the title

[[shape]]
kind = "text"
text = "Liven"
at = [640, 360]
size = 160
clip = "wipe"
```

A blink snaps and does not fade: while it is dark the shape is not drawn at
all, whatever its other acts say, and a group that blinks takes every shape
in it dark with it. A cursor is a `rect` with a `blink`.

A typed line's characters stand where they stand in the whole line, so the
line grows rightward from its left end and nothing slides. The first
character is there at `at`, and before `at` nothing of the line is drawn;
spaces count as characters. `type` goes with `fly` or `appear` on the same
shape. Once the last character is in, the line is the line it would be
without `type`.

```toml
[[shape]]
kind = "text"
text = "$ telnet iphone"
at = [560, 400]
size = [400, 28]
type = { at = 2.6, cps = 30 }              # or dur = 0.5

[[shape]]
kind = "rect"
at = [760, 400]
size = [14, 28]
blink = { at = 4.24, on = 0.52, off = 0.38, count = 3 }
```

The movie ends when its last shape has gone (a `tuck`, an `exit`, a `move`
with `gone`, or a `blink` with `stay = false`). A movie whose shapes never
leave says `end`.

#### Tracing a line

`trace = "<id>"` on a shape or a group names a `path`, `rect`, `disc` or
`text`, as `clip` does, and the traced thing is drawn only under that
shape's line: its outline stroked `trace_width` pixels wide, as far as that
shape's own `draw` has reached. So a pen's line drawn down a letter shows
the letter as the pen passes, which is handwriting: the letters are the
font's, and the path says where the pen goes and when. A wide line swept
across a word, as below, writes it from one end to the other; a narrow one
that follows each stroke of the letters writes it as a hand would, and is
as much work as that path is to draw.

A `draw` with `pen = "hand"` on the text itself works such a path out from
the letters, with no path to write ("Writing by hand").

```toml
[[shape]]
kind = "text"
text = "Liven"
font = "SnellRoundhand-Bold"
at = [640, 360]
size = [900, 220]
trace = "pen"
trace_width = 260

[[shape]]
kind = "path"
id = "pen"
d = "M 0 120 C 150 90, 300 150, 450 120 S 750 90, 900 120"
box = [900, 240]
at = [640, 360]
size = [900, 240]
hide = true
draw = { at = 0.4, dur = 2 }
```

`trace_width` is the named shape's own `stroke_width` where it is not
given, and the line's ends and corners are that shape's `cap` and `join`.
The named shape is usually hidden with `hide = true`, which still traces,
and its `draw` needs no stroke of its own. With no `draw` on it the whole
line shows what is under it; before its first `draw`, nothing shows. A
shape with a `clip` and a `trace` is drawn where both allow. `trace_width`
without `trace` is refused.

#### Skew, flip and pivot

`at`, `size` and `tilt` are not the whole of where a thing stands. A shape or a group also takes `skew`, a two-number `scale`, and (a shape alone) `pivot`. With them, a thing's place is a whole affine transform, written as numbers a person thinks in.

- `skew = [x, y]` shears it, in degrees, each between -90 and 90: `x` leans its vertical lines (the top slides left as `x` grows), `y` its horizontal ones. A skew is a true transform: a skewed `rect`'s stroke, corners and text slant with it.
- `scale` of one number means what it always has: on a shape's move, `fly`, `appear`, `exit` or `accent` it re-lays the box (`w` and `h` multiplied, a `rect` keeping its radius), and on a group it is the group's scale. Two numbers, `scale = [x, y]`, scale each axis alone, and a negative number flips: `scale = [-1, 1]` is a mirror. On a shape a two-number scale stretches what is drawn, stroke and text included; a group takes one at rest too. A group's two-number scale, flip or skew stretches the outlines of the shapes in it and never their lines: a `path`, `rect`, `disc`, `line`, `arc`, `polygon`, `star` or stroked `text` in such a group keeps its `stroke_width`, its `core_width` and its dashes in the frame's pixels, as it does in a group of one scale, so a lid closing by `scale = [1, 0.1]` keeps the line it was drawn with. A negative one-number `scale` on a shape is refused, since a box cannot be less than nothing: a flip is two numbers.
- `pivot` is the point of a shape's box that its `at` places and that its tilt, scale and skew act about: one of `center` (where it is with none), `top-left`, `top`, `top-right`, `left`, `right`, `bottom-left`, `bottom` and `bottom-right`, or `[dx, dy]` in px from the box's center. A named pivot stays the same point of the box through a `size` move. A group takes no pivot: it turns and scales about its origin already.

Since `at` places the pivot, giving a shape a pivot moves its box unless `at` moves with it; the Property Inspector's Pivot does both, so the box stays where it was. `corner` is still the box's top-left at rest. `on` lands on a part's center however the shape it names is pivoted, skewed or scaled. A `tuck` takes a skew to 0, a scale to 1 and the pivot to the box's center, so it lands on its cell exactly. A path built by `op` takes neither `skew` nor `pivot`: it stands where its operands do.

A move's `skew` is a target it arrives at and holds, as `opacity` is; its two-number `scale` multiplies the scale the thing stands at. Each number blends alone, so a quarter turn stays a turn through the middle of a trip.

A sign swinging on its hinge:

```toml
[[shape]]
kind = "rect"
id = "sign"
at = [640, 200]              # the hinge, since pivot = "top"
size = [320, 120]
pivot = "top"
tilt = -8
accent = { at = 1, dur = 2.4, tilt = 16, wave = "swing", count = 3, decay = true }

[[shape]]
kind = "text"
text = "OPEN"
on = "sign"                  # the middle of the sign's box, wherever it swings at rest
size = [220, 60]
```

#### Moves

A move is a named way to arrive, leave, go from one place to another or call
attention, written once and used by name. A shape or a group takes one under
four keys: `enter` (in place of `fly` or `appear`), `leave` (in place of
`exit`), `travel` (a trip to another place) and `accent` (beside or among the
accents written out). A use is the move's name, or a table with `move` and
any of `at`, `dur`, `ease` and the move's params; a trip is always a table,
since it needs `to`, the place it ends:

```toml
enter = "pop"                                          # at 0, in its own time
travel = { move = "hop", at = 2, to = [960, 540] }     # one trip, or a list of them
leave = { move = "slide-out", side = "left" }          # at `snap`, where there is no `at`
accent = ["pulse", { move = "shake", at = 2.4, amount = 24 }, { at = 3, tilt = 6 }]
```

`enter` and `accent` start at 0 where no `at` is given, and `leave` at the
marker `snap` (refused where there is none). A move becomes the act it writes,
so `liven check` and the Score show that act, a `fly`, an `appear`, a `move`,
an `exit` or an `accent`, and the Score labels its bar with the move's name.
`enter` beside `fly` or `appear`, or `leave` beside `exit`, is refused. A
move that writes a `draw` is only for a shape with a stroke, or a text. On a
use that rides a route `travel` is a number, its distance along the route,
and it takes no trip.

The moves are laid out on a grid of role and way. A move's **way** is how
that kind of thing moves, and so which parts the move has:

| Way | What moves that way | The parts its moves have |
|---|---|---|
| in place | a badge, a number, a panel, a label | winds and settles by its size, where it stands |
| on a track | a card, a drawer, a door, a slider | eases, a small wind, and stops true |
| own power | a creature, a character, a pointer with a will | winds, arcs, and lands softly, giving as it lands |
| thrown or dropped | a ball, a coin, a document | no wind, an arc, and a hard strike that bounces by what it is made of |
| built or drawn | a figure, a line, a text | goes part by part, or stroke by stroke |

Choose the move by what the thing is, not by how lively the moment should
be: a card slides, a frog hops, a coin is tossed. How much of each law shows
is the thing's `jaunt` and what it is made of ("The dial: jaunt" and
"Materials"). At `jaunt` 0 every move is the plain move, with no wind and no
give, in its written time. Above 0 a move that serves the law of timing
takes longer for a farther place and a heavier thing, between half and twice
its `dur`, and a soft thing crouches before a hop and settles past its stop,
where metal gives nothing and stops true. A built-in move brings only the
least carriage that makes it read, `settle`, `roll` or `face`, never `stretch`
or `trail` ("What a moved thing carries").

| Move | Role | Way | dur | Params (default) | What it is |
|---|---|---|---|---|---|
| `fade-in` | enter | in place | 0.4 |  | Fades in where it stands: the quietest arrival, for text, captions and supporting things. |
| `pop` | enter | in place | 0.45 | from (0.5) | Grows from half its size past full and settles: a cheerful arrival for something worth noticing, a badge, a number, an icon. |
| `grow` | enter | in place | 0.5 | from (0.2) | Grows smoothly from small to full, about its center: a calm reveal for a picture, a chart, a panel. |
| `slide-in` | enter | on a track | 0.6 | side (left: bottom, left, right, top) | Slides in from beyond an edge and stops true, as a thing on a track does: a panel, a card, a drawer. |
| `swing-in` | enter | on a track | 0.6 | hinge (top-left), turn (-90) | Swings into place about a hinge at one of its corners or edges, and stops true: a sign, a door, a flap. |
| `hop-in` | enter | own power | 0.6 | side (left: bottom, left, right, top) | Hops in from beyond an edge on an arc and lands on its feet, giving as it lands: a creature, a character, a thing with a will of its own. |
| `dart-in` | enter | own power | 0.35 | side (left: bottom, left, right, top) | Darts in from beyond an edge, passes its mark and comes back to it: a quick thing, a bird, a fish, a pointer with somewhere to be. |
| `rise` | enter | own power | 0.6 | distance (120) | Drifts up a little as it fades in: a gentle entrance for captions, labels and the rows of a list. |
| `drop` | enter | thrown or dropped | 0.7 | height (400) | Falls in from above and bounces to rest, playful and with weight: a ball, a block, a title that lands. |
| `toss-in` | enter | thrown or dropped | 0.6 | side (left: bottom, left, right, top), turn (180) | Tossed in from beyond an edge, turning on an arc, and lands hard and bounces by what it is made of: a ball, a coin, a document onto a table. |
| `roll-in` | enter | thrown or dropped | 0.7 | side (left: bottom, left, right, top) | Rolls in from beyond an edge, turning as far as it travels, and slows to a stop: a wheel, a ball, a coin on its edge. |
| `build` | enter | built or drawn | 0.35 | beat (0.12), from (0.6) | Puts a sprite together part by part from its root outward, each part growing from its joint a beat after the one it is in: a figure, a plant, a machine assembling. A thing with no parts grows in whole. |
| `draw-on` | enter | built or drawn | 0.8 |  | Draws its stroke on from start to end, as a pen would: for a line, an arrow or an outline. |
| `write-on` | enter | built or drawn | 1.2 |  | Writes its letters on one after another, each drawn as a pen would and filled as it is finished: for a text. |
| `handwrite` | enter | built or drawn | 1.6 |  | Writes its letters by hand, each stroke along the middle of the letter in the order a pen takes: for a text. |
| `fade-out` | leave | in place | 0.4 |  | Fades away where it stands: the quietest exit, for text, captions and supporting things. |
| `shrink` | leave | in place | 0.4 | to (0.2) | Shrinks toward its center and fades: a tidy exit for a picture, a chart, a panel, the reverse of grow. |
| `burst` | leave | in place | 0.35 | to (1.25) | Swells a little and vanishes: a burst, for something done or dismissed, a bubble, a badge, a notice. |
| `slide-out` | leave | on a track | 0.5 | side (right: bottom, left, right, top) | Backs up a little and accelerates off past an edge, as a thing on a track does: a panel, a card, a drawer leaving for somewhere else. |
| `swing-out` | leave | on a track | 0.5 | hinge (top-left), turn (90) | Swings away about a hinge at one of its corners or edges and is gone: a sign, a door, a flap, the reverse of swing-in. |
| `hop-out` | leave | own power | 0.5 | side (right: bottom, left, right, top) | Gathers itself, hops off on an arc and is gone past an edge: a creature leaving under its own power. |
| `dart-out` | leave | own power | 0.35 | side (right: bottom, left, right, top) | Winds back far and is gone past an edge in a moment: a quick thing leaving, a bird off a wire, a pointer called away. |
| `sink` | leave | own power | 0.5 | distance (120) | Lifts a little, then drifts down as it fades: a gentle exit for captions, labels and the rows of a list, the reverse of rise. |
| `fall` | leave | thrown or dropped | 0.7 | turn (25) | Drops off the bottom with a slight turn, gathering speed as it falls: something let go of, a card, a leaf, a thing dismissed. |
| `toss-out` | leave | thrown or dropped | 0.5 | side (right: bottom, left, right, top), turn (180) | Thrown off past an edge, turning on an arc, at speed from its first frame: a thing discarded, flicked away, passed to someone out of sight. |
| `roll-out` | leave | thrown or dropped | 0.6 | side (right: bottom, left, right, top) | Rolls off past an edge, turning as far as it travels: a wheel, a ball, a thing given a push. |
| `take-apart` | leave | built or drawn | 0.3 | beat (0.12), to (0.6) | Takes a sprite apart from its tips back to its root, each part shrinking into its joint a beat before the one it is in: the reverse of build. A thing with no parts shrinks away whole. |
| `draw-off` | leave | built or drawn | 0.6 |  | Takes its stroke back from end to start: for a line, an arrow or an outline, the reverse of draw-on. |
| `glide` | travel | on a track | 0.6 |  | A straight eased trip to another place that stops true, as a thing on a track does: a slider, a cursor, a card to its slot. |
| `hop` | travel | own power | 0.5 |  | Gathers itself, hops to another place on an arc and lands on its feet, giving as it lands: a creature, a character, a piece moved by its own will. |
| `dart` | travel | own power | 0.35 |  | Winds back far, goes fast on a low arc, passes its mark and comes back to it: a quick thing with somewhere to be, a bird, a fish, a pointer. |
| `step-aside` | travel | own power | 0.4 |  | A short step to a place nearby, lifted a little, that eases to a stop: making room for another, getting out of the way. |
| `toss` | travel | thrown or dropped | 0.5 | turns (1) | Tossed to another place, turning once on an arc, and lands hard and bounces by what it is made of: a ball to a hand, a card onto a pile, a coin. |
| `roll` | travel | thrown or dropped | 0.7 |  | Rolls to another place, turning as far as it travels, and slows to a stop: a wheel, a ball, a thing given a push. |
| `pulse` | accent | in place | 0.5 | amount (1.12) | Swells once and comes back: draws the eye to a thing without moving it, a button, a number, a mark on a chart. |
| `flash` | accent | in place | 0.6 | count (2) | Dims away and back: a soft blink to call attention, for a lamp, a cursor, a label. |
| `press` | accent | in place | 0.35 | amount (0.92) | Dips quickly and eases back, as a button pressed: a control, a key, a card that is chosen. |
| `jiggle` | accent | in place | 0.6 | amount (0.04), count (3) | Wobbles wider and taller about true and stills, as a thing rings after a touch, more and longer the softer it is: a jelly, a cushion, a cheek. |
| `shake` | accent | on a track | 0.5 | amount (16), count (4) | Shakes side to side and stills, stopping true: no, wrong, or locked, for a field, a lock, a control. |
| `nudge` | accent | on a track | 0.5 | amount (24), toward (right: bottom, left, right, top) | A short shove to one side and back, quick out and slow home: making room, a tap from a neighbor, a control that will not go further. |
| `wiggle` | accent | own power | 0.6 | amount (8), count (3) | Rocks about its center and stills: playful attention, for a character, an icon, a thing pleased with itself. |
| `jump` | accent | own power | 0.8 | count (2), height (40) | Hops in place and settles: excitement, or "over here", for a character or an icon that wants to be seen. |
| `nod` | accent | own power | 0.5 | amount (14), tip (5) | Dips with a small tip forward and comes back, quick down and slow up: yes, agreed, a greeting, a thing acknowledging another. |
| `lean` | accent | own power | 1.2 | amount (8), shift (6), toward (right: left, right) | Tips toward one side, holds there and comes back: interest, a look at a neighbor, listening. |
| `take` | accent | own power | 0.7 | amount (1.5), height (18) | Recoils, then stretches up tall and eases back: surprise, a double take, a thing that has just noticed. |

A move is a file, `<name>.toml`, and these forty-five are the built-ins
`liven moves` lists, by the same grid, with the laws each serves. Moves are
looked for in `moves/` beside the movie file first, then in the library's
`moves/` (the app's library, or `--moves <dir>` or `--library <dir>` on the
command), then among the built-ins; the first with the name wins, so a
`moves/pop.toml` beside a movie changes `pop` for that movie alone. A
folder's file is read when a movie first names it, so one that does not
read fails only the movies that use it, with its path. Six built-ins once
had other names, which a movie may still write and `liven upgrade` rewrites:
`move-in` is `slide-in`, `scale-up` is `grow`, `move-out` is `slide-out`,
`scale-down` is `shrink`, `pop-out` is `burst` and the accent `bounce` is
`jump`. One more built-in, `spin-in`, is still read where a movie names it
and is offered nowhere.

```toml
# moves/glide-in.toml
role = "enter"                     # enter, leave, travel or accent: the key it is used under
summary = "Slides in from beyond an edge and stops true: a panel, a card, a drawer."
way = "on-a-track"                 # how that kind of thing moves: in-place, on-a-track, own-power, thrown-or-dropped or built-or-drawn; `liven moves` lists by it
laws = ["anticipation", "timing"]  # the laws of motion it serves, by name (docs/motion.md)
dur = 0.6                          # its seconds, where a use gives none
ease = "out-cubic"                 # its curve, where a use gives none
carriage = ["settle"]              # behaviors it brings its thing, for as long as the move lasts

[params]                           # what a use may set, with the defaults
side = "left"

[choices.side.left]                # a param naming an option: the option's keys become params
dx = -1
dy = 0
[choices.side.right]
dx = 1
dy = 0
[choices.side.top]
dx = 0
dy = -1
[choices.side.bottom]
dx = 0
dy = 1

[acts]                             # enter: one of fly, appear, draw; leave: exit or draw; travel: move; accent: accent (one or a list)
fly = { land = "$end", flight = "$dur", from = ["= $dx * $frame_w", "= $dy * $frame_h"], ease = "$ease" }
```

`way` is one of the five above and `laws` a list of `squash-and-stretch`,
`follow-through`, `anticipation`, `overlapping-action`,
`slow-in-and-slow-out`, `arcs`, `timing`, `secondary-action` and
`exaggeration`; a name outside them is refused, and a file with no `way` is
listed under Other. Beside its role's one act, `[acts]` may write `accent`
entries, a crouch before a hop, say. `carriage` is a list of behaviors
("Behaviors: behave"), each a name or a table with `use`, put on the thing
the move is used on and held to one stretch of its motion: from the start of
the move's first act until a moment past the end of its last, long enough
for the thing to settle, so the thing rests before and after. A style and a
thing may say what a moved thing carries instead ("What a moved thing
carries", under "The dial: jaunt"). An act of the
thing that starts before that moment, the next trip, say, joins the stretch,
which then runs until the thing has settled after its last act; a behavior
two such moves both bring works once across it.

In `[acts]`, `$name` is answered as a cast member's params are: from the params,
the chosen option's keys, and six names every use has, `$at` (the use's
time in seconds), `$dur`, `$end` (`$at + $dur`), `$ease`, `$frame_w` and
`$frame_h`; a param may not take one of those names. A `travel` move has
three more: `$to`, the place its use gives, `$start`, where the thing stands
as the trip starts, and `$distance`, the px between them. The start is the
thing's rest, or where the last move before the trip left it, a written
`move` with `to` or path data `along`, or an earlier trip; a move `along`
another shape's outline before it is not counted. Then a string that
begins with `=` is worked out as arithmetic: numbers, `+ - * /`, a leading
minus and parentheses, with `jaunt()` and `trip_time(dur, distance)` for
the thing the move is used on. `ease` defaults to the curve of the act the
move becomes; an accent move has none unless it writes one, and then its
time runs through its wave on that curve.

#### Choosing motion

Arrivals ease out, departures ease in, and a trip from one place to another
eases in and out: that is what the acts do with no `ease`, and it is right
most of the time. Reach for `back` or a spring for a thing with weight or
cheer (a badge, an icon, a card dropped into place), never for text that must
be read at once; `bounce` and `elastic` are louder still. `linear` is for
motion that does not start or stop, such as a scroll or a drift.

Small things move quickly: 0.2 to 0.3 s for a mark or a button, 0.4 to 0.6 s
for a card or a panel, 0.6 to 0.9 s for a move across the whole frame. A row
of like things arrives one after another, 0.04 to 0.08 s apart (`stagger`),
rather than all at once. Call attention to one thing at a time: two accents
at once pull the eye two ways.

Look at every motion you write: `liven still <movie> --strip <from>,<to>
--out <png>` draws a stretch of it as one picture (see "Stills and
posters").

#### The dial: jaunt

`jaunt` says how far past true a thing moves: 0 is true, 1 is a manner's
full measure of the laws of motion (`docs/motion.md`), and 2 the most, a
number from 0 to 2 and refused outside it. A thing reads it from the
nearest of four places: its own `jaunt`, on a shape, a group or a use, the
nearest group above it winning as `material` does; else the movie's
top-level `jaunt`; else its style's `[motion] jaunt`, which a movie may
override as `[style.motion] jaunt`; else 0. It is fixed for the movie, and
`liven check` prints a `jaunt:` line where any thing's is above 0: the
movie's own and how many things set their own. Neomod's `[motion] jaunt` is
0.25 and every other look's 0, so a movie in Neomod moves a little past true
with nothing written. `docs/motion.md`, "Restraint", says how little to add:
leave the dial where the style sets it, and give a thing its own `jaunt` only
to make the one thing the eye should follow a little livelier.
`Examples/jaunt.liven` is the worked example, a delivery arriving one thing
at a time at Neomod's own setting, one thing given a little more.

At 0 nothing changes: the dial says how much of each law shows, and the
moves and behaviors that follow a law multiply by it. Two functions read it,
in a `frame` or `step` formula, a behavior's among them, and in a move's
arithmetic, where each thing's dial and material are known. A movie's own act values are
worked out before either is, so neither is read there: a move file is how an
act follows the dial. A move's arithmetic reads its thing's material too, by
`material('give')` and the other four keys with no name, which is how a move
settles a soft thing and stops a hard one; and a move file's own `ease` may be
written with arithmetic, each use working it out for its thing.

| Function | Gives |
|---|---|
| `jaunt()`, `jaunt('<name>')` | the dial of the thing the formula is on, or of the thing named |
| `trip_time(dur, distance)` | the seconds a trip of `distance` px takes the thing it is on: `dur` times the square root of `distance` over 600 px, times the fourth root of its material's `weight`, held between half and twice `dur`, and laid toward `dur` as its `jaunt` falls below 1. A thing at `jaunt` 0, and a thing with no material at 600 px, takes `dur` |

`trip_time` is the law of timing: a farther trip and a heavier thing take
longer. A move that times its flight by it writes both the flight and the
landing, since a `fly` lands at `land`:

```toml
# moves/trip-in.toml
role = "enter"
summary = "Flies in from the left over the time the trip takes it."
dur = 0.8

[params]
distance = 1100

[acts]
fly = { land = "= $at + trip_time($dur, $distance)", flight = "= trip_time($dur, $distance)", from = ["= -$distance", 0] }
```

At `jaunt` 1 a `metal` thing (weight 4) takes 1.53 s for that trip, one of
no material 1.08 s and a `leaf` (weight 0.2) 0.72 s; at `jaunt` 0 each takes
0.8 s. The Jaunt dial reel, `reels/jaunt-dial.liven`, shows the two curves,
the dial, weight and distance, first at Neomod's setting and then at full
measure.

#### What a moved thing carries

A thing a named move moves takes carriage behaviors ("Behaviors: behave")
while that move runs, held to the move's stretch as a move file's own
`carriage` is. They come from three places, the nearest winning:

- **the thing's own `carriage`**, on a shape, a group or a cast member's use:
  a list of behaviors, each a name or a table with `use` and its params. A
  thing that writes one carries that list alone over every move made on it,
  its `enter`, `leave` and each `travel` and `accent`, and `carriage = []`
  carries nothing, its moves' own taken off too. It is read on the thing the
  move is written on: a group's `carriage` does not reach the things in it.
- **else its move's own `carriage` and its style's `[motion] carriage`
  together**, the style's use of a behavior standing in for the move's where
  both name it, so a style that adds `settle` keeps a move's `roll`. A movie
  turns its style's off with `[style.motion] carriage = []`, which leaves each
  move's own. A style's is not added at all in a movie whose `jaunt`, its own
  or its style's, is 0 and that writes no `jaunt` on any shape or group.

```toml
[style.motion]
carriage = ["settle"]                      # every thing a named move moves settles as it stops

[[shape]]
kind = "disc"
id = "ball"
material = "rubber"
enter = { move = "toss-in", at = 1 }
carriage = [{ use = "stretch", amount = 0.5 }, "settle"]   # this one also stretches, and carries only these
```

Only the carriage family may be named: `lean`, `stretch`, `settle`, `trail`,
`roll` and `face`, and any other is refused naming the key and the six. A
`parts = true` behavior, `trail`, goes to a sprite's parts and is left out on
anything else. A thing moved by hand-written acts takes none of it, and
nothing carried stirs a thing at rest. Neomod's style carries nothing, and the
built-in moves bring only `settle`, `roll` and `face` (`docs/motion.md`,
"Which move serves which law"). `liven style` prints a style's `carriage`
under `[motion]` where it is not empty.

### Groups

A group is a body: a place, a tilt and a scale of its own, moved by the same
acts, with nothing drawn for it. Shapes join it by name, and from then on
their coordinates are the group's.

```toml
[group.phone]              # nothing is drawn for a group
at = [1400, 500]           # its origin, in the frame
tilt = 0                   # optional
scale = 1                  # optional: its scale at rest
opacity = 1                # optional: how much of it shows, 0 to 1
fly = { land = 0.5, from = [1000, 0], flight = 0.5 }

[[shape]]
in = "phone"               # `at`, `corner`, `fly.from`, `move.to` and `exit.by` are now in the phone's space
kind = "rect"
at = [0, 0]                # on the group's origin
size = [340, 680]
```

A group takes `at`, `tilt`, `scale`, `in` (or `on` and `fit`, below), `clip`, `hide`, `lock`, `wobble` and `clock` (a time of its own for what is inside it, "Clocks" below), and the acts `fly`, `appear`,
`move`, `accent`, `exit` and `blink`. In a group's `fly`, `appear` and `move`, `scale` is the
group's own, so its children grow about its origin; its `move` takes no
`size`, `morph` or `stagger`. A child keeps its own acts, which run in the
group's space: a screen that lights up after its phone has landed is a child
with an `appear`.

Shapes stay one `[[shape]]` list and are drawn in file order, unless a
`z` or a `frame.z` says otherwise, whichever group each is in; a group is
named by its children and does not hold them, and a group that gives a `z`
is drawn as one run of its shapes where its `z` puts it.
A group may be `in` another, and then scales multiply and tilts add down
the chain.

A group is a transform, never a layer: a rigid group draws exactly what the
same shapes placed one by one draw. So a group that fades (an `appear`, a
`move` with `fade`, an `exit`) fades each child by the same amount, and
where two children overlap the lower one shows through during the fade. The
style's shadow is cast under each child, as for any shape, and does not grow
with the group.

A child is gone when its group is, so a movie whose group exits needs no
`end`. A shape in a group cannot `tuck`: a tuck goes to a rect of the frame,
and a child's space is its group's.

### Anchors

A shape may carry a name, `id = "mac"`, and a shape or a group that is in no
group may then be placed by a named part of it instead of by numbers:

```toml
[[shape]]
id = "mac"                 # a name an `on` can use
kind = "laptop"
at = [560, 520]
size = [860, 600]

[group.terminal]
on = "mac.screen"          # its origin is the center of the laptop's screen
fit = 636                  # optional: its scale is the screen's width over 636
at = [0, 16]               # optional, with `on`: an offset from that center

[[shape]]
kind = "rect"
on = "mac"                 # no part named: the whole box
size = [15, 30]
```

`on` is `"<id>"` or `"<id>.<part>"`. Every shape has the part `box`, its
whole rect, which is what a bare id means; a `laptop` also has `screen` and
a `window` has `body`, the window below its title bar. With `on`, `at` is an
offset from the part's center and may be left out; `corner` is not allowed
beside it.

`fit = n`, on a group, sets the group's scale to the part's width divided by
`n`: children written for a part `n` px wide then follow the target when it
is resized in the file. It takes the place of `scale`.

An anchor is resolved once, when the movie is read, with the target standing
at rest (through the resting place, scale and tilt of any group the target is
in; acts are ignored). The target may come later in the file. Nothing follows
a target as it moves: things that move together belong in one group. A
group's name and a shape's `id` are one set of names, and none has a dot.

### States

A movie may name pictures of itself, `[state.<name>]`, and go from one to another with `[[go]]`, the way a slide show goes from slide to slide. A state is a table keyed by a shape's `id` or a group's name, each entry holding what a move can change, as absolute values: `at`, `size` (a shape), `scale`, `tilt`, `skew`, `opacity`, `color`, `stroke` and `stroke_width` (as a move takes them) and a path's `d`. A shape's `scale` in a state is its true scale, one number for both axes or two; a group's is its scale. `at` is in the space the thing's own `at` is written in: its group's, the frame's, or an offset from the part it is placed `on`. A shape of a sprite is named `"<use>/<id>"`, quoted. A kind's own keys (`text`, `radius`, `glyph`) are not a state's to change.

A state is complete: it is the movie as written with the state's entries laid over it. Going to a state takes every thing that any state names to its value in that state, which is its written value wherever the state says nothing. The movie as written is the state `rest`, which a `go` may name and no `[state.rest]` may redefine. A thing no state names is never touched by a `go`. A thing that is not in a picture has `opacity = 0` there: in the state's entry, or at rest for a thing that only some states bring in, and it fades in or out across the go.

A `[[go]]` takes `to`, the state, and `at`; `use`, naming a sprite, makes it a go to one of that sprite's poses instead ("A cast member's poses", under "Cast members"), which may set the sprite's face with `expression`, `face` or `head` beside `to` or in its place ("A person's face") and ease its number and point params with `params`, a table of each param's value, beside `to` or in its place ("A param that moves", under "Cast members"); `dur` (the style's move when not given), `ease` (a curve, as an act's) and `stagger`, the seconds between one thing it moves and the next, are optional, and a go with `use` may run along the sprite's rig with `order`, `lead` and `settle` ("A cast member's poses"). A go moves only the things whose picture changes, groups first in name order and then shapes in the file's order, and each becomes a move of that thing, set among its own moves by when it starts. `liven check` lists it as `goes to <state>`, and the Score labels its bar with the state's name. In the app each go is a flag on the ruler labeled `→ <state>`, or `→ <use>: <pose>` for a sprite's go, `→ <use>: <expression>` for one that sets its face alone and `→ <use>: <pose>, <expression>` for both, the params a go eases named after them, `→ <use>: walk` for a go that eases params alone: a click on it or on a bar it made selects the go, Delete removes it, and the arrows or a drag of the flag move its `at`, in the terms it is written in. A go's bars do not drag: the go is moved on the ruler, and the place a state gives a thing is changed by choosing the state in the Property Inspector's States section and moving the thing there ("A state on the Stage", under "The app"). Renaming a thing renames it in every state. Each move a go makes sets every number it holds, `tilt` among them, so a picture never depends on what ran before it. A thing with a move of its own between two gos is moved by the second whatever the pictures say.

`Examples/states.toml` is three cards and a title. `focus` brings the middle card forward and dims the others; `done` sets the chosen card under the title in green and brings in a caption that stands at `opacity = 0` until then; the last go returns to `rest`:

```toml
[state.focus]
card-left = { at = [380, 600], size = [360, 480], opacity = 0.35 }
card-middle = { at = [960, 620], size = [480, 640], tilt = -2 }
card-right = { at = [1540, 600], size = [360, 480], opacity = 0.35 }

[state.done]
card-left = { opacity = 0 }
card-middle = { at = [960, 600], size = [420, 560], color = "green" }
card-right = { opacity = 0 }
caption = { opacity = 1 }

[[go]]
to = "focus"
at = "pick"
dur = 0.7
stagger = 0.06

[[go]]
to = "done"
at = "settle"
dur = 0.8
ease = "spring-soft"

[[go]]
to = "rest"
at = "back"
dur = 0.9
stagger = 0.06
```

Draw each picture before you look at the motion between them: `liven still <movie> --out <png> --state <name>` draws the movie as it stands in that state, with no timing, every act cleared and every thing at rest with the state's values; `--state rest` draws the movie as written with no acts. A movie that ends in a state says `end`, as any movie whose shapes never leave does.

A go that starts while another move of the same thing is still running is noted by `liven check`, which draws the movie as it is: the later move starts from where the earlier one would end, so the thing jumps there.

### Names

A thing's name is what the Score shows it by and what `in`, `on`, `clip`, `of` and `along` use, so it should say what the thing is in the movie: `ivory-die`, `crimson-die`, `total`, lowercase words joined by hyphens, never a letter or a number alone. A shape's name is its `id`, a group's is the key of its `[group.<name>]` table, and a sprite is named by its `id`, else `<member>#<n>`. There is one name per thing and no separate display name: the file refers to things by it.

`liven check` ends with a note when names say nothing: a shape or a sprite the movie writes that has acts and no `id`, and any `id` or group name of one or two characters. The note fails nothing and the movie draws as it is; give each thing it lists an `id` that says what it is. A still shape with no `id` is not noted, and a cast member's own shapes are the member's file's.

```
note: names that say nothing; give each thing an `id` that says what it is, such as `ivory-die` (the movie draws as it is):
  `ab` (group.ab) is too short to say what it is
  shape[1], a disc with acts, has no `id`
```

In the app anything in a movie is renamed in place, and the rename carries through the file (see "The Property Inspector" and "The Score" under "The app").

`liven check` also notes crowded staging: one thing should arrive at a time (`docs/motion.md`, law 10). A landing is the moment a top-level thing's enter ends, a `fly`'s `land`, an `appear`'s end or a named enter's last act's end, in the movie's time; three or more landings whose first and last are within 0.1 s of one another are noted at the first's time. A sprite counts once and never its parts, the copies of one `each` entry count as one, and a thing inside a group that itself enters counts as that group. The note fails nothing, under `lenient` or otherwise.

```
note: crowded staging, which fails nothing (one thing should arrive at a time):
  at 2.40 s: `cart`, `gal` and `lock` land within 0.1 s of one another
```

### Cast members

A cast member is a saved group: a file of shapes in `props/`, written once, in a
space of their own, and used by name. `props/phone.toml`:

```toml
about = "an original iPhone"  # optional: the member's note, one line saying what it is

[params]                      # the names a sprite may set, and their defaults
lit = 0
water = "blue"

[template.part]               # optional: templates for this file's shapes, which may be `like` another
shadow = false

[[shape]]
like = "part"
kind = "rect"
color = "$water"
at = [0, -32]                 # in the member's own space
size = [276, 414]
appear = { at = "$lit", dur = 0.3, scale = 1.0 }
```

A movie puts a sprite of it on the Stage, one appearance of the member, with a
`[[shape]]` entry whose `cast-member` names it:

```toml
[[shape]]
cast-member = "phone"
id = "phone"                  # optional: the group's name, for `in` and for check
at = [1400, 500]
with = { lit = "chirp", water = "orange" }
fly = { land = 0.5, from = [1000, 0], flight = 0.5 }
```

The entry becomes a group and the cast member's shapes as its children, where the
entry stands, so the cast member keeps its place in the draw order. Beside `cast-member`,
`id` and `with`, the sprite takes what a group takes (`at`, `tilt`, `scale`,
`in`, `on`, `fit`, `hide`, `lock`, `wobble`, `clock`, `fly`, `appear`, `move`, `accent`, `exit`, `blink`), and `size`, the height it is drawn at, for a cast member that states its `height` ("A cast member's sizes" below). The group is
named by `id`, or `<member>#1`, `<member>#2`, … for the sprites of a cast member that give
none; `liven check` lists it as `group phone (sprite of phone)`.

`with` sets params; a name the cast member does not declare is refused. Inside the
cast member's templates and shapes, a string that is exactly `"$name"` becomes the
param's value with its type (a number, a color's name, a marker's name), and
`$name` among other text is replaced by the value written out, so
`"$lit+0.15"` is that marker or that second plus 0.15. A `$` no name follows is
a `$`, so a terminal line `"$ ls"` is itself. The cast member's `bingo`
block reads the params too, so a `let` or a `fn` there is the sprite's own
("The bingo block" below).

**A param that moves.** A number or a point param may move in time, and three
things move one: `with` giving it a formula of `t`, a `[[go]]` with `use` that
eases it with `params`, and a go to a pose that sets it ("A cast member's
poses" below). A param that moves is read in each frame, so the cast member reads
it under `frame` (or in a `let` only `frame` formulas read), where it follows; a
plain value, a text, a quoted name or a formula worked out once that reads it is
refused, saying which use moves it and how, since it is read once when the movie
is read and could not follow. A `with` formula reads `t`, in the time the
sprite's own things run on, the movie's names and the readers (`at`, `size`,
`tilt`, `land`, `leave`, `along`, `heading`, `length`), and not `pose`, `place`,
`ago`, `at_time`, `vel`, `hit` or `overlaps`. A word, a list, or true or false
never moves, so a formula of `t`, a go or a pose that gives one is refused:

```toml
# The movie.
[[shape]]
cast-member = "mannequin"
id = "m"
with = { yaw = "= ease('in-out-cubic', clamp(t / 2, 0, 1)) * 90", walk = 0 }

[[go]]
use = "m"
at = 3
dur = 0.6
ease = "out-cubic"
params = { walk = 2.5 }      # eased from where it stands to 2.5

# The member.
[params]
yaw = 0
walk = 0

[[shape]]
kind = "limb"
from = [0, 0]
to = [0, -40]
width = [10, 6]
frame = { to = "= polar(40 + $walk * 10, $yaw - 90)" }
```

A go eases a param from where it stands to its value over the go's `dur` and
`ease`, a point coordinate by coordinate; each go starts from where the one
before it left the param, and before the first the param is its `with` value
or default. A param a `with` formula moves may not also be eased by a go, nor
by a go to a pose that sets it, and a go may not ease a param of a sprite under
a clock that repeats or runs backward, since a go is on the movie's time:
each is refused. A sprite whose params move stirs only while they do, so a
param a go eases leaves the frames before and after it quiet. The Property
Inspector shows a moving param's value at the playhead under its field, and a
param's rename reaches the poses and gos that name it.

**A casting.** A template that holds `cast-member` is a casting: a cast member with its
params set, under a name a movie places it by. A `[[shape]]` entry whose `like`
names one is a sprite of that member, the template's keys merged under the
entry's own before the use is read, `with` table into table, so the entry
writes only what it changes:

```toml
[template.maya]
cast-member = "neighbor-woman"
with = { skin = "skin-gray", blouse = "orange" }
size = 480

[[shape]]
like = "maya"
at = [600, 620]
with = { blouse = "green" }   # her casting's skin, her own blouse
```

A casting holds only what a sprite holds, and `like`. It is how a series keeps
its people the same from shot to shot: written once in a file every shot
refers to ("Referring to another movie" below), and placed in each shot by name.

Times inside a cast member are seconds, or the movie's markers. A cast member is best written
from 0, the moment it starts, and placed in the movie with its sprite's
`clock = { start = 0.9 }`, which runs everything inside from there ("Clocks"
below); with no clock its times are the movie's. A cast member's shape cannot carry `on` or
`tuck`, which belong to the movie that uses it, and its `in` names one of the
cast member's own parts (below). A cast member's file holds only `about`, `category`, `params`,
`template`, `shape`, `group` (its parts), `pose`, `slot`, `gesture`, `face`, `bingo`, and the `height`, `lines`
and `form` of its sizes (below). `about` is the cast member's note, which
the app's Cast shows and the assistant reads; it draws nothing. `category`
is one word the app's Cast groups it under, as `category = "people"`; the
built-in cast's are `people`, `animals`, `things`, `tech`, `signs` and `plants`, and
a cast member may write any other word. It draws nothing either. A cast member's
shape may carry an `id`, which its other shapes' `clip`, `of` and `along`
name as they would in a movie; each sprite has its own, which the movie knows
as `<use>/<id>` (`phone#1/screen`), so two uses never share one.

**A cast member's parts.** A part is a thing of the member that moves on its own: an
arm, a lid, a flap. It is a `[group.<name>]` of the member's file, and every sprite
makes it a group of its own, `<use>/<name>` (`kid-a/arm-right`), in the sprite's
group, which a movie's state, a `frame` formula's `at('kid-a/hand-right')`
and anything a movie names a group by reach. A part stands at its `joint`,
the point it turns, scales and skews about, written in the cast member's own space
(`[0, 0]` if it says none), and may be `in` another part, so a hand turns
with the forearm it is on. A cast member's shape that says `in = "<part>"` is drawn in
that part, and every number of it is still written where it is drawn in the
cast member's space: the engine stands the part at its joint and moves the shape's
place into the part's space, so a member's numbers read as one drawing,
whichever part each shape is in.
A part may say `hide = "= …"`: a formula that gives anything but 0 leaves
the part out of the sprite with every part, shape and slot in it, worked
out first, so a part a param turns off costs nothing (as the paragraph on
`hide` before "The acts, in order" says).

```toml
[group.arm-right]             # turns at the shoulder
joint = [60, -40]

[group.forearm-right]         # turns at the elbow, and with the arm
joint = [96, -40]
in = "arm-right"

[[shape]]
kind = "rect"
size = [36, 12]
at = [78, -40]                # in the member's space, as if there were no parts
in = "arm-right"

[[shape]]
kind = "disc"
size = 14
at = [120, -40]
in = "forearm-right"
```

A part takes a group's keys but `at`, which its joint is, and `on`, `fit`
and `each`: its `tilt`, `scale`, `opacity` and `hide`, its acts and its
`frame` formulas. A move's `to` for a part is where its joint goes, in the
cast member's space. A `frame` formula on a shape in a part answers in the part's
own space, the joint at its origin, as a formula always answers in its
thing's group's space. A part's name is lowercase letters, digits and
hyphens, starting with a letter, and is one of the cast member's names with its
shapes' ids, so no shape's `id` may take it; `order` and `span` are kept.
A part's `in` that names no part, a part inside itself and an `at` on a part
are refused. A shape of a smaller form (`[form.<name>]`) has no parts and may
not say `in`; a sprite drawn in one still makes its parts' groups, empty, so
every name a movie writes is there.

**A cast member's poses.** A pose is a picture of the member, `[pose.<name>]`, as a
state is a picture of a movie: a table keyed by a part or a shape's `id`, each
entry holding what a state takes, a part's `at`, `scale`, `tilt`, `skew` and
`opacity`, and a shape's as well its `size`, paint and `d`. Its numbers are
written in the cast member's own space, as everything in the file is: a part's `at` is
where its joint goes, and a shape's `at` where it goes, whatever part it is in.
`rest` is the member as written, which no pose redefines. A pose's name is a
part's kind of name, lowercase letters, digits and hyphens, and an entry that
names no part and no shape's `id` is refused, as is a key a state would refuse. An
entry that names a shape repeated by `each` is given to every copy, as a
gesture's is.
A pose may set the member's number and point params too, with `params = {
… }`: a go to the pose eases each with its parts, a go's own `params` laid
over the pose's, and a go to `rest` takes every param any pose sets back to
the sprite's own value. A member drawn alone in a pose shows its params. A
pose's param the member lacks, or one that is a word, a list or true or false,
is refused, and a part named `params` is refused because the key is the pose's.

A movie takes one sprite to a pose with a `[[go]]` that names the sprite, `use =
"<use>"`, and the pose as its `to`, with `at`, `dur`, `ease` and `stagger` as a
movie's go takes them. It moves that sprite's things alone, each that any of its
poses names to its value in the pose, or its written value where the pose says
nothing; `to = "rest"` takes every one back. So two folders open and shut on
their own, with no state for each pairing of them:

```toml
# props/folder.toml
[group.flap]                  # hinged at the top edge
joint = [0, -20]

[pose.open]
order = ["flap", "sheet"]     # the flap opens first, and shuts last
flap = { tilt = -60 }
sheet = { at = [0, -30] }

# the movie
[[go]]
use = "folder-b"
to = "open"
at = 1
stagger = 0.15

[[go]]
use = "folder-b"
to = "rest"
at = 2.5
stagger = 0.15
```

`order` lists the pose's entries a go to it moves first, in that order; the
rest follow, parts and then shapes as a movie's go takes them. A go back to
`rest` takes the order of the pose the sprite's last go went to, reversed, so the
sheet goes back in before the flap shuts. A go with `use` names a sprite whose cast member
has poses and one of its poses or `rest`; anything else is refused with what
there is. A movie's go without `use` never moves a thing only a pose names; a
thing a movie's state and a sprite's pose both name is one thing, and each go moves
it from where the last left it. A sprite drawn in a smaller form rests: a go to one
of its poses moves nothing, and `liven check` notes it. A pose, like a state,
may not move a thing under a clock (`liven check` refuses it). `liven still
<member> --state <pose>` draws a cast member standing alone in a pose, and `check` and
`render` take it too.

**Along the rig.** A go with `use` takes two keys of its own, the laws of
overlapping action and follow through in `docs/motion.md`. `order = "rig"`
starts the parts it moves by how many joints stand between each and the part
that leads, `stagger` apart for each joint, in place of the order above.
`lead` names the leading part; with none it is the rig's root, the first in
name order where a member has several. Parts at the same remove start
together, a step from one root to another counts as one joint, a shape
starts with the part it is in, and a thing in no part starts with the lead's
root. `settle = true` lets each part end its trip as what it is made of: the
part runs the go's `ease` and then passes its mark by `jaunt` times its
material's `give` of its trip, held to 0.3, and swings back across true about
`ring` times four times, all inside the go's `dur`. A part with no material,
one whose `give` is 0 or one at `jaunt` 0 moves by the go's `ease` exactly,
so a wooden trunk stops and its leaf crown passes and comes back:

```toml
[[go]]
use = "gal"
to = "wave"
at = 2
dur = 1
stagger = 0.12
order = "rig"
lead = "arm-right"            # the upper arm goes first; the forearm and the hand follow it
settle = true
```

`order` takes `"rig"` alone. `order`, `lead` or `settle` on a go with no
`use`, a `lead` with no `order`, a `lead` that names no part and `order` on a
sprite whose member has no parts are each refused. A go that also sets a face
moves the face's things as it did. `reels/jaunt-strike.liven` shows a tree
and a person going to a pose both ways.

**A cast member's slots.** A slot is a place in the member that a movie fills: the
laptop's screen, the inside of a folder between its back and its flap. It is a
`[slot.<name>]` of the member's file with `at`, its center in the cast member's space, and
`size`, the box the content is drawn for, `[w, h]`; it may be `in` a part, so
it turns with the lid it is on, `clip` the content by one of the cast member's shapes
named by `id`, and stand `after` or `before` one of them in the member's draw
order (one, not both; with neither, after the member's last shape). Every sprite
makes it a group of its own, `<use>/<name>`, and a movie puts content in it by
naming that group as `in`: a shape, a group of the movie's, or another cast member's
use. Whatever reaches the slot through its `in`, however many groups up, is
drawn at the slot's place among the member's shapes, wherever the movie writes
it; two things in one slot are drawn in the order the movie writes them.

```toml
# props/laptop.toml
[slot.screen]
at = [0, -40]
size = [160, 100]
in = "lid"                    # the screen turns with the lid
clip = "glass"                # nothing shows past the glass
after = "glass"

# props/folder.toml
[slot.inside]
at = [0, 0]
size = [80, 100]
after = "back"                # drawn on the back, under the flap

# the movie
[[shape]]
cast-member = "document"
id = "letter"
at = [0, 0]
scale = 0.4
in = "folder-a/inside"        # drawn between folder-a's back and its flap
```

A slot's content stays the movie's: its `id`, its address and its acts are its
own, and `on`, `clip` and every name the movie writes reach it where it is
drawn. A thing a movie puts `in` a part rather than a slot is moved with the
part and drawn where the movie writes it, above or below the whole member. A
use drawn in a smaller form keeps its slots' groups, drawn at `opacity = 0`, so
the content of a slot rests unseen with it. A slot's name is a part's kind of
name and no other name of the cast member; a slot with both `after` and `before`, an
`after`, `before` or `clip` that names no shape's `id`, and a thing drawn in a
slot of a member it holds itself are refused.

A socket, the point a member holds something by (`hand-left`, `hand-right`),
needs nothing of its own: it is a part, or a shape with an `id`, at the point.
A movie holds a lolly in the kid's hand by putting it `in = "kid-a/hand-right"`,
so it turns with the hand, or reads the point with `at('kid-a/hand-right')`. A
socket that must be drawn among the member's parts, behind the fingers and in
front of the palm, is a slot with no `clip`.

**A cast member's gestures.** A gesture is a movement the member knows, written once
and played by any use: a nod, a wave, a step. It is a `[gesture.<name>]` of the
cast member's file, keyed by a part or a shape's `id`, each entry one accent or a list of
them, with `at` in seconds from the gesture's start and every other key an
accent takes (`dur`, `tilt`, `by`, `scale`, `fade`, `color`, `wave`, `count`,
`decay`). In an entry's `=` arithmetic `jaunt()` gives the jaunt of the thing
the entry is on and `material('<key>')` a number of its material, as they do
in a named move's, and an accent whose arithmetic works out to no change is
left out. A sprite plays it with `play`, one table or a list: `gesture`, its
name; `at`, the time it starts, in seconds or a marker as an act's time is; and
`count`, how many times, from 1 to 100 (1 when not given), each `span` seconds
after the last. A gesture's `span` is its own where it says one, else the
latest end among its accents. An entry keyed by the `id` of a shape copied by
`each` moves every copy, and its `stagger` delays each copy by its place among
them, so the copies go in turn: a keyboard's struck keys, a code window's lines.

A gait states its stride. A gesture that carries the member along, a walk, a
hop, a swim, says `stride` beside `span`: the distance in px that one play
carries it the way it faces, drawn 240 px tall, whatever the cast member's own
`height`, so every manner's drawing of a name states its stride in the same
px. Each drawing works its stride out from its own legs, so the numbers differ
from manner to manner (the dog's walk is 34 in `tooled` and
46 in `neomod`), and a movie that changes its style carries the sprite by the
new one's.
Nothing moves by it; it is said so the movie's writer carries the sprite
`stride` × its drawn height ÷ 240 every `span` seconds, and a planted foot
stays where it was put rather than sliding. A gesture played in place with no
travel, a nod or a hover, states none. A `stride` that is not a number above 0
is refused, and one given by a param is checked once it is filled.

```toml
# props/kid.toml
[gesture.nod]
head = { at = 0, dur = 0.5, tilt = 8 }

[gesture.wave]
span = 0.6
hand = { at = 0, dur = 0.6, tilt = 20, wave = "swing" }

[gesture.walk]
span = 0.8                    # one stride, two steps
stride = 64                   # one play carries the kid 64 px forward
leg-left = { at = 0, dur = 0.8, tilt = 16, wave = "swing" }     # back planted, then forward
foot-left = { at = 0, dur = 0.8, tilt = -16, wave = "swing" }   # the foot kept level
shin-left = { at = 0.2, dur = 0.4, tilt = 40 }                  # the knee bends as the leg comes forward
leg-right = { at = 0.4, dur = 0.8, tilt = 16, wave = "swing" }  # half a stride behind
foot-right = { at = 0.4, dur = 0.8, tilt = -16, wave = "swing" }
shin-right = { at = 0.6, dur = 0.4, tilt = 40 }

# the movie
[[shape]]
cast-member = "kid"
id = "kid-a"
at = [200, 300]
play = [
  { gesture = "nod", at = "hello" },
  { gesture = "walk", at = 2, count = 4 },
  { gesture = "wave", at = 5.5, count = 3 },   # the hand waves on the raised arm
]

[[go]]
use = "kid-a"
to = "wave"                   # the pose that raises the arm
at = 5
```

Each play puts the gesture's accents on the sprite's things at the play's time, a
copy for each `count`, after the accents the cast member wrote there, so `liven check`
lists them as the thing's `accents` and the Score draws each one. An accent
moves a thing about wherever it stands, so a gesture plays on any pose: the
hand of the pose `wave` swings about the raised arm, and a nod nods the head
however it is turned. A gesture holds accents alone, no `move`, `fly` or named
move: a named move is the movie's `accent = "<move>"` on the sprite, as before. It
needs no clock, so a gesture repeated by `count` plays on a posed part, which a
looped clock may not. A play's `at` is in the time the sprite runs on, the movie's
or its clock's. A play naming no gesture of the cast member, a `count` outside 1 to
100, an entry naming no part and no shape's `id`, an accent's `at` below 0 and
more than 10,000 accents made by one sprite's plays are refused. A sprite drawn in a
smaller form rests: its plays move nothing, and `liven check` notes each.

**A member that holds a member.** A cast member may hold another, as a figure
holds its hands or a hand a ring: a `[[shape]]` of its file that says
`cast-member` is a held use, a use like a movie's, with its own params given by
`with` and any key a movie's use takes but `on` and `tuck`. It needs an `id`,
the name the holder and the movie reach it by, holding no `/` and no `.` and
naming none of the holder's params. It may be `in` one of the holder's parts,
where it stands at the part's joint unless it says `at`, written in the
holder's space as every shape of the member is, and follows the part as it
turns. It is drawn where its entry stands among the holder's shapes, as one
piece: a `z` on it places it whole, and its own shapes sort among themselves.
Its form is chosen by the height it is drawn at, its holder's scale counted, so
a figure drawn small draws small hands. What the holder hands down is worked
out in the holder's own scope, values or formulas of the holder's params; a
held member reads nothing of its holder's, but for one thing: a cage of a
member in depth may land its points on and shade its `into` toward a mesh of
a member that holds it, named `holder/<id>` ("A mesh written as a cage"),
and a `with` that hands down a param
the holder's use moves in time is refused, since a moving value is handed down
by a pose or a go. A holder's pose names the held use by its `id`: the entry
moves it as a part's does, and its `params` table sets the held member's
params, which a go to the pose eases and a go to `rest` takes back. A holder's
gesture names it as it names a part. A movie's go reaches it on the holder,
`params = { hand-left = { closed = 1 } }`, or by its own name, `use =
"fig/hand-left"`, with `to`, `params` and a face's keys. In the movie a held
member's things are named through both, `fig/hand-left/fingers`, so a movie
thing goes `in` its slot (`fig/hand-right/grip`) and a holder's `frame` formula
reads it (`at('hand-left/finger-2')`); its shapes and parts have no address,
since they are another file's. A held member may hold another, to any depth.
A member that holds itself, through any chain of members, is refused with the
chain named, and so is a set, which only a movie places. A holder drawn in a
smaller form holds only what that form's own entries hold.

```toml
# props/figure.toml
[group.arm-left]
joint = [-40, -60]

[[shape]]
cast-member = "hand"
id = "hand-left"
in = "arm-left"
at = [-60, 30]                # in the figure's space
size = 40
with = { skin = "$skin", side = 1 }

[pose.fist.hand-left]
params = { closed = 1 }       # the hand's own param

[gesture.wave]
hand-left = { at = 0, dur = 1, tilt = 30 }

# the movie
[[go]]
use = "fig"
to = "fist"                   # closes the left hand
at = 1
```

**A member in depth.** A cast member whose parts' joints give three numbers,
`joint = [x, y, z]`, is a member in depth: a figure with a skeleton, whose
parts turn about any axis and whose forms are drawn as the camera sees them.
Its numbers are in the member's own space, right-handed with x right, y up
and z toward the viewer, in px at the member's drawn height, as a set's marks
are. It is all or none: once one part gives three numbers every part must,
and a part that gives two is refused, naming it. A member whose joints give
two numbers reads as it always has. `liven check` adds `skeleton: <n>
joints` to its `rig:` line.

A part's joint is where it turns. A part in depth, and a use of a member in
depth, takes `turn = [x, y, z]`: degrees about the part's own x, then y,
then z, as its parent stands, each positive counter-clockwise seen from its
axis's tip. A `move`, a pose, a state and a `[[go]]` move `turn` as they
move `tilt`, and a turn is eased the short way round between the two it
goes from and to, so a quarter turn stays a quarter turn through its middle.
`frame.turn` gives three numbers or a turn ("Turns and transforms", below).
A `tilt` on a part or a use in depth, written, posed or a formula's, is one
more turn about z after its `turn`: `tilt = a` is `turn = [0, 0, -a]`, since
flat art's y runs down; so a flat pose's tilts carry over as they are. Its
`at`, `scale` and `skew` are refused there, and `turn` is refused on a flat
part, a flat use and a shape.

```toml
[group.root]
joint = [0, 96, 0]            # three numbers: the member is in depth

[group.thigh-right]
in = "pelvis"
joint = [-14, -6, 0]
turn = [10, 0, 0]             # degrees about x, then y, then z

[pose.sit]
thigh-right = { turn = [80, 0, 0] }
```

A use in depth stands at its root: its place carried into the world (its
`at` and `depth`, the frame's y turned over), scaled by its drawn size, every
group above it counted, and turned by its own `tilt` and `turn`. A use held
by a holder in depth stands at the holder part's joint, moved by its `at`
(written in the part's space as flat art in it is, x right and y down), and
turns with it; held by a flat holder, it stands at the flat part as the frame
has it, laid on the picture plane. A flat member held in a part of a member
in depth stands where the camera sees that part's joint, moved by its `at`:
square to the camera at the scale a thing there is seen at, times the
holder's drawn size, tilted by the part's turn as the camera sees it, and in
front of what that joint is in front of. A movie that holds a member in
depth and states no `[camera]` is seen as it is under a bare one, which
faces the frame and fills the picture with it: its meshes are settled by
depth and its forms by their sheets, so adding `[camera]` changes nothing.
Every joint is worked out once a frame, from the root
down: each part's own turn, then each reach in name order, then each look in
name order.

**Reaches and looks.** A reach turns two bones so the end of the second lands
on a target, as a leg plants a foot or an arm takes a cup; a look turns one
part to face a point, as a head follows a thing.

```toml
[reach.leg-right]
bones = ["thigh-right", "shin-right", "foot-right"]   # each in the one before
space = "world"               # or "member", the default
frame.target = "= …"          # a point in depth; or `target = [x, y, z]`
bend = [0, 0, 1]              # the way the knee bends, in the thigh's parent's space; this is the default
amount = 1                    # 0 to 1, or frame.amount: how far the reach replaces the parts' own turns

[look.head]
part = "head"
space = "world"
frame.toward = "= …"          # or `toward = [x, y, z]`
forward = [0, 0, 1]           # the part's own axis that points at the target; the default
up = [0, 1, 0]                # kept as upright as it can be; the default
limit = 70                    # the most degrees it turns from its own pose; 180, none, by default
```

A reach keeps each bone's length; a target past its reach straightens the two
toward it, held just short of straight. A target in the world holds still
while the use moves, so a planted heel stays where it was put. A part in two
reaches, or in a reach and a look, is refused naming both, and so is a target
formula that reads a joint its own reach or look moves.

**Forms.** A form is a shape `in` a part of a member in depth, drawn each
frame as the outline the camera sees of it, through the movie's camera where
it has one and as the frame is seen face on where it has none. There are three:

- `limb`, between `from` and `to`, each a part's name, its joint, or three
  numbers in its part's space, with `width`, `swell`, `belly` and `flat` as a
  flat limb takes them, its two widths scaled as the camera scales each end.
- `ball`, about `at`, a part's name or three numbers, of `radius` px.
- `block`, about `at`, of `size = [w, h, d]` along its part's x, y and z, the
  hull of its eight corners, each corner of the outline rounded by `radius`
  px.

Each takes the paint keys, and `frame.color`, `stroke`, `stroke_width`,
`opacity`, `z`, `draw`, a ball's and a block's `radius` and a limb's `width`
and `swell`. A form with no `z` of its own is drawn nearer in front, among
its use's shapes, in each frame; a written `z` or `frame.z` places it as it
places any shape, and under a camera, where a use's forms are otherwise each
set down at their own nearness, every form of a use one of whose forms gives
a `z` is set down on one sheet, its nearest, so the order wins; a mark that gives none stays just in front of its form. `ball` and `block` outside a part in depth are refused, and
so is a limb there whose ends are flat. A form takes no `wobble`, `edge`,
`core`, `clip`, `trace`, `op`, `echo`, `physics`, `cast` or `floor`, and none
of the keys that place a flat shape (`corner`, `tilt`, `skew`, `pivot`,
`on`, `stand`, `plane`, `depth` and the acts that move it). `floor` belongs
on the use, never on a form: "Its shadow", below.

**Tones.** `lit` and `shade` on a form split it in two tones by the light,
the movie's `[light]` or the manner's fixed one: a limb along its bone as a
flat limb is split, a ball by a line square to the light's way across it at
`lit` of its width, and a block painted whole in `shade` with each face that
is seen and turned to the light in its color. `shade` is the color's shade at
the light's amount where it is left out. `far = <px>` takes the form's color
and shade a step deeper by the manner's shade rule where its nearest point
stands more than that far behind its use's root joint, the third tone of a
figure whose far arm is behind it.

**Marks.** Every other shape in a part in depth is a mark: flat art, written
y down as every shape is, laid on a form of its part, which it names by `over
= "<id>"`. `side`, `"front"` (the part's +z, and the default), `"back"`,
`"left"`, `"right"`, `"top"`, `"bottom"` or three numbers in the part's
space, says which way the plane it lies on faces; the plane goes through the
form's middle and out to its surface, and the mark's `at`, `size` and `tilt`
place it there in px. A mark with a `side` is drawn only while that side
faces the camera; one with none shows from both sides. A mark is drawn just
over its form and is never hidden by it. It takes no `wobble`, `edge`,
`core`, `clip`, `trace`, `op`, `echo`, `physics`, `cast`, `floor`, `on`,
`fly`, `tuck`, `stand`, `plane` or `depth`, and `over` and `side` anywhere
but in a part in depth are refused.

```toml
[[shape]]
in = "pelvis"
id = "pelvis-block"
kind = "block"
at = [0, -12, 0]
size = [46, 34, 30]
radius = 6
lit = 0.6
far = 20

[[shape]]
in = "pelvis"
over = "pelvis-block"         # a mark: flat art on its form
side = "back"
kind = "rect"
at = [0, 4]
size = [14, 8]
```

**Meshes.** A mesh is a surface in depth that turns to any angle and stays
the same thing: `kind = "mesh"`, only `in` a part of a member in depth. It
is made one of two ways: lofted from `rings` along an `axis`, round things
such as a head, a wheel or a tail, or extruded from a path `d` by `thick`,
things with a flat silhouette and real sides, such as a car's body ("A
slab", below). Writing both is refused. Either way it is painted by the
same keys, shares the same cache and casts the same shadow, so all that is
said of a mesh here holds of both but where a slab is named. A third mesh
lies on a lofted one and is made from it: a lock grown from its surface, or
a shell raised off a region of it ("A shell", below); and a relief is no
mesh of its own but a region of a lofted mesh's own surface stood out or
sunk in ("A relief", below). A lofted mesh may also take its rings from
other meshes of its member in place of writing them, a skin over a skull
("A mesh wrapped over others", below), or stand them anywhere in its part's
space by a function, with no axis, a sheet that folds back over itself
("A mesh of rings in space", below). And a mesh may be written as a cage,
points and the faces between them, of any shape a skin takes, holes and
all, smoothed to the size it is drawn at ("A mesh written as a cage",
below).

A lofted mesh runs along an `axis` of two or more points in its part's
space. Each ring is `{ at, size = [w, d] }`, an ellipse `w` across the part's
x and `d` across its z, or `{ at, radii = [r0, r1, …] }`, three or more
distances from the axis evenly around it, the first at the front; `at` is how
far along the axis, 0 at its first point and 1 at its last, and `shift = [x,
z]` moves a ring off the axis. A ring of size 0 closes an end. `around`
(8 to 256, 32 by default) samples a ring and `steps` (1 to 64, 8 by default)
the stretch between two rings. Both are a floor: a mesh is sampled finer
wherever the picture needs it, so that its surface stands within a quarter
px of the smooth one at the size it is drawn, up to 256 around and 64
between two rings. That size is the use's scale times the camera's at the
mesh, taken in steps of two, 1, 2, 4 and on to 256, and never under 1: a
member drawn at or under its written size is sampled for its written size,
uses near in size share one surface, and a camera that brings a mesh across
a step samples it once more. So a head written 48 px tall and drawn at 480
is as round as one written large, and a mesh more than about 100 px across
is sampled finer than 32 sides even at its written size. The picture's own
scale, a still drawn at 2 times, is not counted. A mesh is painted in two tones by the light,
split where the surface turns from it by `lit` (0 to 1, 0.5 by default, as a
ball's), in `color` and `shade`, `far` as a form takes it, and hides what is
behind it, itself included. It takes `opacity`, `z`, `hide` and
`frame.color`, `frame.opacity`, `frame.z` and `frame.press`, and is refused a gradient, `fill = false`,
`stroke`, `stroke_width`, `draw`, `radius`, `size` and every key a form is
refused, and a lofted one `side`, `at`, `thick` and `rule` too. It is made
once for each size step it is drawn at, the first time a picture asks, and
shared by every use with the same measures at that step, so a turning mesh
cuts nothing.

Seven keys say how the light falls on a mesh, each fixed for the mesh and
set by a member's params as any value is. `tones` (2 to 12, 2 by default)
steps it in that many tones from its color, each a step deeper by the same
rule as its shade ("Light: a scene's own"), or from a `shade` it names, each
a step deeper than the one before. `smooth = true` blends between the tones
in place of a hard edge. `shine` (0 to 1, 0 by default) lays a cap of shine
where the surface faces the light most, its width how much of the lit side
it covers, in the color's `-shine` role, or `cream` where the style names
none, tinted toward it by the light's `shine`. `pattern = { kind, count,
color, turn }` lays a second color by the address: `kind` is `stripes` along
the axis, `bands` round it or `checks` of both, `count` (1 to 64) how many
of the color's, `color` a role or hex and never a gradient, and `turn` the
degrees the pattern slides round, 0 by default. The pattern is stepped in
the mesh's tones as the mesh is, so a stripe in shade takes its color's
shade.

Three more choose among the tones, each off where it is not written, so a
mesh that writes none is painted as it was. `tone_reach`, a role or hex and
never a gradient, names the color its deepest tone reaches: its tones past
its shade divide evenly in OKLab from the shade to that color, in place of
a fixed step each, so twelve tones need not run a skin to black. A mesh of
two tones has no tone past its shade and refuses it; a mesh with `hollow`
steps its hollows' tones on past the reach. `tone`, a whole number 0 or
more, starts every part of the mesh that many tones down its ramp, held to
its last tone, so a neck sits a tone under a jaw that faces the light as it
does and keeps its own modeling. `shaded` paints the mesh a tone deeper,
with a hard edge, wherever another surface stands between it and the
light: `true` or 1 for one tone, 2 for two, `false` or 0 for none, so a
param can turn it off. Its edge is hard and follows a line between the
texels of the light's picture, so it crosses relief cleanly; it reaches up to
the terminator and no further, past which the surface's own turning is its
shade, and relief shading itself thinner than a texel or two, under a ridge,
takes none. The shine is shaded with it, and the drop is held to the last
tone the light steps through. Only the painter knows where the shade falls, so `liven measure`
reads a shaded mesh as if the light reached all of it.

`finish` says how the mesh is painted: `"toned"`, the default, is the
stepped tones above, and `"lit"` paints it smooth, in linear light, from
its one `color`, for a surface judged by whether it looks real rather than
drawn in the manner. Under the lit finish the color is decoded from sRGB,
lit and encoded again, by four terms and no more: a diffuse term that wraps
0.25 past the terminator, so a turning surface has no line where it leaves
the light; the light's `sky` filling the side turned from it, by a share
that is a half at an `amount` of 0 and none at 1; a highlight from the way
to the eye, white, `highlight` strong (0 to 1) and `highlight_size` broad
(0 to 1, a pin to the whole lit side), faded out as the surface turns from
the light; and, for skin, `scatter` (0 to 1, 0 by default), which carries
the wrap up to 0.6 further at full amount and gives the extra light there
the color `scatter_color`, its material's where it writes none, and
required where `scatter` is above 0 and the mesh is made of no material
that scatters, which is refused when the movie is read. Where the
mesh writes no `highlight` or `highlight_size`, each is its material's:
`metal` 0.15 and 0.9, `glass` 0.08 and 1, `plastic` 0.3 and 0.5, `jelly`
0.2 and 0.7, `rubber` 0.5 and 0.15, `flesh` 0.45 and 0.25, `stone` 0.6 and
0.1, `wood` 0.5 and 0.15, `clay` 0.7 and 0.05, `paper` and `cloth` 0.8 and
0.03, `leaf` 0.4 and 0.2, `air` 1 and 0, `bone` 0.55 and 0.12, `cartilage`
0.3 and 0.4 and `muscle` 0.3 and 0.35, size first, and a thing made of
none or of another name 0.35 and 0.3. Where it writes no `scatter`, the
living tissues scatter by their material, the rest not at all: `flesh` 0.3
toward `#b5463a`, `muscle` 0.45 toward `#5a0f14`, `cartilage` 0.35 toward
`#c46a6a` and `bone` 0.15 toward `#c89a6a`; a written `scatter`, 0 among
it, wins, and a `scatter_color` written alone retints the material's
amount, as a `scatter` written alone takes the material's color; the
tissues' were set by eye on a lit head. The rest were settled on the Lit
reel (`reels/lit.liven`), and no dither is added: a ramp encoded from linear
light pixel by pixel showed no band on an egg 700 px tall. A lit mesh reads
neither its `shade` nor its deeper tones, and a pattern's first color stands
in for the color where the pattern lies. Each finish sets the other's keys
aside rather than refusing them, so a member may offer both by one param:
`highlight`, `highlight_size`, `scatter`, `scatter_color`, `occlusion`,
`occlusion_reach`, `bands`, `band_soft`, `mottle`, `mottle_size`, `grain`,
`grain_size`, `grain_way`, `sheen`, `sheen_color` and `wet` are not read on
a mesh in its tones, and `tones`, `smooth` and `shine` are not read under
the lit finish. `hollow` is taken and does nothing under it; what darkens a
recess there is `occlusion`, 0 to 1 (0, none): each point's light and sky
are darkened by that much of the share of the hemisphere about it that the
meshes of its own use close within `occlusion_reach`, px in the member's
own space (16, about an eye's socket on the skull), so a socket under a
brow and the crease beside a nostril go darker while a cheek does not; the
highlight is left as it is. A closed ray is not wholly dark: it gives back
the light the mesh it meets bounces, that mesh's albedo (the linear
luminance of its written color) times 0.6 (`Occlusion.bounce`), so a
narrow gap closed by a bright surface, a lid's margin against its eyeball,
stays partly lit, while every recess still reads darker than a cheek, and
darkest where a dark surface closes it. The bounce is fixed, the same for
every mesh: `occlusion` is the dial. The share is cast once, from every point of the
surface as it is drawn, against every mesh of the use as it rests, 16 rays
a point cosine-weighted about its normal, and kept for every load whose
triangles are the same, so an edit that moves none of them casts nothing
again. It does not follow motion: a lid that closes carries the shares it
had at rest, and a cage whose points move carries the shares of its points
at rest, whether blended or smoothed again. A mesh a `frame.opacity` formula draws at less than full
opacity, one that moves or one held below 1, closes nothing for the others, so a skin faded away leaves
no darkening on what it covered; one that holds at 1, a moving param left at its default, closes as any
mesh does. Another use's surfaces close nothing; that is a cast shadow's
work. A point buried inside another closed mesh of the use, as where two
bones pass through each other, is read open: no light reaches it and no
eye sees it, and read closed it would darken the surface beside it in a
hard seam. A point under an open sheet, a bowl's inside or skin with holes
in it, is cast as any other, so a bone poking through such skin still
reads dark where the skin covers it. That dark stays under the skin: where
an edge of the bone passes through the sheet, the share is cast again where
it crosses, and the covered end is lightened until the blend there meets it,
so the bone standing out beside the line takes no black from the bone the
skin hides. The cast is made when the surface is
first drawn: a lit head in its skin took about 7 s more in its
first picture, and nothing in any picture after. A
slab, a shell and a lock take the finish as a loft does, and toned art over
a lit mesh is lit with it. A mesh that writes no `finish` is painted exactly
as it was.

For a lo-fi look the lit finish's light may be stepped: `bands`, a whole
number from 2 to 64 (0, the default, paints it smooth), cuts the light's
brightness into that many flat steps spaced evenly in the picture's tone,
from dark to light, the highlight stepped with them, and the cast shade,
the sky and the occlusion stepped as part of the light. The hue the light
gives, a skin's scatter among it, is kept; only how bright it is steps.
`band_soft`, 0 to 1 (0), is how soft each step's edge is: at 0 it is hard
but for a pixel's blend, so it is never ragged, and at 1 the steps are gone
and the light is smooth again, so the two together are a dial from a
poster's few flat tones to the smooth finish. Unlike a mesh's `tones`,
which step its own colors by where it faces the light, bands step all of
the light the finish works out.

The lit finish's one color may vary across the surface, as bone's pores,
a skin's blotches, muscle's fibers or wood's grain do. `mottle`, 0 to 1, is
how far blotches `mottle_size` px across (1) lighten and darken it, and
`grain`, 0 to 1, how far streaks `grain_size` px long (1), about an eighth as
wide, do; each size is in the member's own px and must be more than 0. Both
are smooth noise seeded by the shape, read where the surface stands at rest,
so the pattern goes with the surface as it moves, bends, turns, morphs
and is pressed, and two meshes of one color do not wear one pattern. A
surface made again in a frame is read where it stands in that frame, so
there the pattern slides as it moves: a cage whose points move by anything
but a blend of its params, and the stretch a relief's moving `frame.rise`
reaches. Only the
color's lightness changes, by a quarter of it at a full `mottle` and three
tenths at a full `grain`, before it is lit, and art laid over the mesh keeps
its own color whole. A grain runs one way over the whole mesh: along a
loft's axis, from its first point to its last as it stands at rest, unless
`grain_way = [x, y, z]`, a way in the member's own space, turns it; a loft
that curves far from that line wants a `grain_way` of its own. A slab, a cage and a
mesh of rings in space have no axis, so a `grain` written on one with no
`grain_way` is refused, and one its material gives it is left out. Two more
terms light it: `sheen`, 0 to 1, adds light where the surface turns edge-on
to the eye, on the side the light reaches, in `sheen_color` (white where it
writes none), for velvet, cloth and the fine hair on skin; and `wet`, 0 to 1,
adds a second, tight highlight over its own, for a film of water on muscle,
a lip or an eye. Both are stepped with the light by `bands`. Where a mesh
writes none of these, each is its material's: `bone` a mottle of 0.5 at 6
px, `flesh` 0.2 at 10 with a sheen of 0.15, `cartilage` a mottle of 0.2 at 8
and a wet of 0.4, `muscle` a grain of 0.6 at 40 and a wet of 0.5, `stone` a
mottle of 0.6 at 12, `wood` a grain of 0.7 at 60 and `cloth` a sheen of 0.5;
every other material, and a thing made of none, takes none of them and is
painted as it was. A written key wins, 0 among it, so `wet = 0` dries a
muscle.

`soften`, a distance in px, works a mesh's tones from normals smoothed over
that distance on its own surface, so a bump, a dent or a facet smaller than
it steps no tone and an edge of tone runs as one clean line. Nothing of the
mesh's shape moves: its outline, its depth and what it hides are the ones
it had, and only the way each point is taken to face the light changes. The
distance is the member's px, measured along the surface round and along and
never through space, so the two sides of a fold are not mixed, and it scales
with a use as `rim` and `hollow` do, so one number means one size of bump at
any drawn size. 0, the default, and finite; a mesh that writes no `soften`
is painted exactly as it was. It is taken by every mesh lofted on a grid:
one from `rings`, one bent through joints, a `wrap`, a mesh written as rings
in space and a lock grown from another mesh, whose `meld` and a mesh's
`into` are worked after it. A slab, whose edges are creased by design, and
a shell, which has no grid of its own, refuse it, and a relief and a region
take it no more than any paint key. Toned art over a softened mesh takes the
softened tone where it lies; a hollow's deeper tones and a hole's wall keep
their own rule. A relief on a softened mesh loses the creased tone edges of
its fall wherever the distance reaches them, and a line narrower than the
distance, a crease 1 px wide under a `soften` of 4, is lost with the bumps.
It clears what is smaller than the distance and nothing larger: a slope
wider than it keeps its patch of tone, with a cleaner edge.

`soften` may be a distance at each place instead of one for the whole mesh:
`soften = "<name>"` names a `fn` of the member's `bingo` block,
`fn <name>(round, along)`, each a share from 0 to 1, `round` the way round
the mesh from its front and `along` from its first ring to its last, which
gives the distance in px there, 0 or more. It is worked out once when the
movie is read, at the places a mesh written as rings in space is written at
and else at 64 round by 65 along, and blended between them. Each point is
smoothed over its own distance, so a large one clears the patches of a
broad stretch while a small one, or 0, beside it keeps a thin crease that a
single distance would lose: a lower lid's crease 1 mm wide stands as one
clean line under 1.5 mm while the skin about it is smoothed over 96. A
function that gives anything but such a number at any place, a name that is
no `fn` of two parameters, and a name on a mesh no cast member made are
refused.

**Edge line.** `edge_line = { width, color, where, outline }` draws a line
where the mesh ends in front of another surface, or where the two cross, so
a jaw of one tone reads over a neck of the same tone at any view. Nothing
places it: the painter finds it in the picture as painted, from the step in
depth and the change of surface from one pixel to the next, so it holds at
the profile, under either lens and in motion with no param handed in. At a
step it is drawn outside the nearer surface's outline, its whole width over
the farther; at a crossing it is centered, half its width on each side.
`width`, required, is in px of the member and scales with a
use as `rim` and `hollow` do; `width = 0` draws no line, as if the key were
not written, so a param can turn the line off. `color` is a role or hex, the mesh's own
deepest tone where it writes none. `where` is `"same-tone"`, the default,
drawn only where the picture is one tone on both sides, or `"always"`. By
default a line is drawn only against another surface of the same use;
`outline = true` draws it against anything, the ground included, whatever
the tones. At a step the nearer surface's key decides; at a crossing either
surface's does, the wider where both ask. Every mesh may ask, a slab, a
shell and a lock among them, each for its own; art over a mesh is its host's
surface and draws none, and a relief and a region, which are part of their
host's surface, take it no more than any paint key. Only a picture seen
through a camera draws a line: a flat plan, such as a shot that states no
camera in a movie where another shot does, draws none, and a picture in
which no mesh asks is painted exactly as it was.

**Press.** `press`, a distance in px, 0 by default and refused below 0, is
how far a mesh gives where it rests on its use's `floor`. The mesh is
lowered that far toward the floor and every point of it that would then be
below the floor is laid on it, so a wheel with `press = 3` has a flat spot
where it touched along a line and its axle rides 3 px lower. What is
pressed bulges: a point within four times the give above the floor moves
outward along the level part of its own normal, by up to half the give
where its surface stands upright at the floor and by nothing at the band's
top, so a tire spreads at its foot as it flattens. The rule is worked in
the world after the mesh is placed, so the flat spot stays under a wheel
that turns, a bent body flattens wherever its bends put it on the floor,
and a mesh whose lowest point stands clear of the floor gives its `press`
less that clearance, so one lifted by its `press` or more is not touched
and one that comes down gives little by little.
`frame.press` sets it in each frame, which is how a landing squashes, and
re-lofts nothing. Art laid on a pressed mesh and the locks grown from it
are pressed with it against the same floor; a lock takes its host's give
and a `press` of its own is refused. Its shadow and its contact patch are
of the mesh as pressed. A form is never pressed. On a use that names no
`floor`, and at 0, `press` moves nothing.

A mesh that writes no `press` rests by its material ("Materials", below):
it gives its material's `give` times its widest ring across, the larger of
its two measures (a slab's, its path's height), times its use's drawn
scale, so a `rubber` tire 52 across rests 3.12 px down and a `metal` one
not at all. A written `press` wins, 0 among them: `press = 0` keeps a
`rubber` mesh rigid. A `frame.press` is written too.

A place on a mesh is its *address*, `[along, around]`: along its axis from 0
to 1, and around it in degrees from 0 at its front (the part's +z) toward 90
at the part's +x. A mesh with `over = "<mesh id>"`, `address` and an `axis`
is grown from that mesh, a lock from a head: its `axis` starts at `[0, 0, 0]` and is
written in the frame of the host's surface at the address, x around, y along
and z out along the surface's normal. A mark with `over` a mesh is flat art
laid on its surface: it takes `address`, required, and its `at` and `size`
place it about that point in px, its x around and its y down the axis; it is
painted in its own color, untoned, turns with the surface, narrows toward
its edge and is hidden where the surface turns it away. Its `stroke` is cut
flat at the art's own size and lifted as its fill is, so a shut eye's arc or
a mouth's line narrows and hides with the surface too; a `draw` on such a
stroke is refused. Art is cut for the picture as its mesh is: its fill and
its stroke are flattened to a quarter px at the size step its mesh is drawn
at and lifted onto the mesh as sampled for that step, so a mouth's arc on a
member written small and drawn at ten times its size is a curve and not four
straight pieces. Lifted, it is cut where it lies by how the surface bends
under it, so it strays from the smooth surface by no more than a quarter px
of the picture: finely across a relief's steep fall, and over the rest in
pieces of 8 px at most. A pocket's dark about 44 px across is a few hundred
corners shut and about two thousand open. With `toned = true` it is painted in the mesh's tones,
stepped, blended and capped with shine where the mesh is: art in the mesh's
own color takes the mesh's very tones, so a lid or a cheek in the skull's
color is not seen as a patch, and art in another color takes that color's
tones, worked out under the light as a mesh's are; the default is untoned,
as an eye or a mouth wants.

Art is painted only where the surface it lies on is the nearest surface.
Whatever stands in front of that surface there, a shell, a lock, another
mesh or the mesh's own near side, hides the art as it hides the surface,
at every drawn size, at every heading, at any depth in the scene and
however little the cover stands off, so an iris under a lid needs no gap
made for it and no lift written to keep it down. Art over a shell lies on
the shell, and is seen where the shell or the mesh under it is nearest. A
faded cover painted after the art shows the art through it, as it shows
the surface. The rule cuts art at its surface's outline too: art written
to hang past the edge of a slab or the limb of a loft is painted up to the
edge and no further.
Over a lofted mesh a mark is refused `side` and a gradient, and `address` over anything
but a lofted mesh is refused. Art over a mesh takes `clip` and `op` among art over
the same mesh at the same address: the outlines are combined and cut in
their shared flat plane before the surface lifts them, so an eye written as
an `op = "intersect"` of hidden discs, with its iris clipped to it, is
carried whole. Art at another address named by a `clip` or an `of` is
refused, and a mark over any other form takes neither. A mesh, or art on
one, in a group with `clip` or `trace` is refused.

A mark, over a mesh or any other form, takes a written `scale`, one number
or two, read as `frame.scale` is in each frame: `scale = [-1, 1]` mirrors
the right half of a face from its left. No other shape takes a written
`scale`; it is scaled by `frame.scale` or by its group.

A lock meets its host at a crease, and each is toned by its own surface,
so the join shades as a hard line. `meld`, px, shades a lock into its host:
within that far of its foot, measured down its own surface from its first
ring, each of its normals is blended toward its host's at the nearest place
on the host, wholly at the foot and smoothly to nothing at the reach. The
shape is unchanged and the crease remains; only the tone crosses it
unbroken, so a nose's tip grown from the face reads as the face. About a
quarter of the foot's width is enough: a tip whose foot is 22 px across
takes 6. It is worked once, when the lock is lofted; 0, the default, leaves
the join as it was, and a lock grown from a shell, a shell and a slab are
refused it.

Two meshes that cross, neither grown from the other, meet at a crease too.
`into`, the `id` of the other mesh, with `meld`, shades this one into that
one where they cross: within `meld` px of the other's surface each of its
normals is blended toward the other's at the nearest place, wholly where the
two meet and to nothing at the reach. Named one way, this mesh takes the
other's tone whole; where each names the other, each goes halfway. Both are
lofted from rings and neither bends through parts.

The other mesh is one of this mesh's own part or of a part above it, the
nearest first: a roll of skin in a part of its own is shaded `into` the head
its part hangs from. A mesh in a part below is found only where it names
this one back, so two meshes across parts that name each other meet halfway
as two of one part do. The other may carry regions, a head whose lids its
parts carry. The join is worked once, at rest: the other's surface is read
where it stands with every part at its joint and no turn, and the blended
normals then turn with this mesh's part, so a part turned a few degrees
shades as it did at rest, and one turned far from where it rested keeps the
rest pose's tone. The distance is measured to the other's surface as it
stands, relief and all, so a relief sunk under the crossing hands its walls'
tones to this mesh: keep one out from under it. `meld` is best kept under
how far this mesh stands proud of the other, since one shaded over more than
its own height takes the other's tone whole and is no longer seen.

A lofted mesh's degrees round are counted from the way its `front` faces,
`[x, y, z]` in its part's space, toward the viewer unless written: a mesh
whose axis runs toward the viewer writes `front = [0, 1, 0]` so that 0 is its
top. `inside`, a color, paints the mesh's inside, the side seen through a
hole in it; with none the inside is painted as the outside is.

```toml
[[shape]]
in = "head"
id = "egg"
kind = "mesh"
axis = [[0, -110, 0], [0, 110, 0]]
rings = [{ at = 0, size = [0, 0] }, { at = 0.45, size = [180, 170] }, { at = 1, size = [0, 0] }]
color = "cream"
lit = 0.55

[[shape]]
in = "head"
over = "egg"                  # art on the egg, at its address
address = [0.62, -22]
kind = "disc"
at = [0, 0]
size = [20, 20]
color = "black"

[[shape]]
in = "head"
over = "egg"                  # a lock grown from the egg's crown
address = [0.97, 0]
kind = "mesh"
axis = [[0, 0, 0], [0, 4, 16], [0, -6, 30], [0, -22, 32]]
rings = [{ at = 0, size = [14, 14] }, { at = 1, size = [0, 0] }]
color = "bakelite"
```

**A shell.** A mesh with `over`, `address` and a region is a shell: a
surface of its own raised off a region of the mesh it lies on, a cap of hair
on a skull, a beard, a heavy brow, a cuff round a wrist. `over` names its
host, a mesh of its own part lofted from rings, bent or not, a lock or not;
a slab or another shell as host is refused. `address` is the place on the
host its region is written about, and the region is `d`, path data in art's
flat coordinates there, x in px around the host and y in px down its axis,
both measured where the address stands, so a shell is addressed at a ring of
real width and never at a pole, where a degree has no length. The region
may be written instead `through` points, as a path is ("A path through
points"), with `joins`, each point a pair of numbers or of formulas of the
member's params, so a hairline is params and not a string; it is closed, and
made once, so a shell takes no `frame.through`. `rule`,
`nonzero` (the default) or `evenodd`, says what is solid, so a subpath may
be a hole: a bald crown inside a ring of hair. `rise`, required and more
than 0, is how far the shell stands off the host, in px.

`edge` says how the shell comes down to the host at its outline: `wall`,
straight down; `round`, the default, a quarter round; or `taper`, an easy
slope to nothing, which a hairline wants at the temple. `lip` is the width
from the outline the round or the taper works over, `rise` by default, and
is refused with `edge = "wall"`. `swell` is a list of up to 8 of `{ at =
[x, y], rise, reach }`: `at` a point in the region's coordinates, `rise`
added to the shell's own there (less than 0 lowers it) and falling smoothly
to nothing `reach` px away, measured on the surface, so a cap stands thicker
at the crown than at the nape. A shell never stands lower than the quarter
px art stands at.

A region wider than its host is round is kept to half a turn either way and
sewn to itself there, so a band written wider than the host goes all the way
round with no seam. One that runs past an end of the host is kept to the
end, and where that end closes at a point the shell closes on the point with
it: a shell may reach a closed end, so a cap goes over a crown and a full
beard runs whole under a chin. A region that fills nothing on the host is
refused.

In place of `d` the region may be built from art: `of` names a piece of art
laid on the host at the shell's own `address`, whose outline is the region,
or two or more, and `op` combines their outlines in order by a path's own words, `union`, `subtract`,
`intersect` or `exclude`, so a beard is its band less the bare face. The art
is drawn as a path's operands are, so it is usually written `hide = true`,
and hidden art still counts. The region is made once when the movie is
read, so art that moves is refused, as are art over another mesh or at
another address, `of` beside `d` or `through`, `op` without `of` or with one piece,
and `rule` beside them.

A shell is painted as a mesh is, in its own `color`, `shade`, `tones`,
`lit`, `smooth`, `shine` and `far`, with `opacity`, `z`, `hide` and
`frame.color`, `frame.opacity` and `frame.z`; it casts its shadow as a mesh
does and is sampled for the size it is drawn at as its host is. It rides
its host: it bends with the host's bones point by point, so a cuff across an
elbow bends as the arm under it does, and it is pressed with its host
against the same floor. It is refused `thick` (write `rise`), a slab's `at`
and `side`, `rings`, `axis`, `around`, `steps`, `blend`, `pattern`, and a
`press` or `frame.press` of its own.

Art and locks go `over` a shell as over any lofted mesh, at addresses on
the shell's host: one address space serves a whole head, and a light on the
hair is written where it lies on the skull. The art lies on the shell's
surface, and where it runs off the shell's edge it lies on the host; with
`toned = true` it is stepped by the host's surface under it, not the
shell's own, so near a taper or a swell its tone's edge may stand a little
off the shell's. A lock starts at the shell's surface.

A shell carries what lies on its host: a short head of hair, a balding
ring, the cap of a longer hairdo, a beard, a brow, a cuff, a collar. What
leaves the host is not a shell: a fall of hair below the jaw has no host
under it and is a mesh of its own; a tail or a knot is a lock grown from the
shell; a scalloped edge is locks along a shell's edge; and stubble is a
pattern on the skin, not a thickness.

```toml
[[shape]]
in = "head"
id = "cap"
kind = "mesh"
over = "egg"                  # a shell on the egg, all the way round and over its crown
address = [0.7, 0]
d = "M -400 -200 L 400 -200 L 400 4 L -400 4 Z"
rise = 8
edge = "taper"
lip = 14
swell = [{ at = [0, -68], rise = 6, reach = 40 }]
color = "#b0301e"
lit = 0.55

[[shape]]
in = "head"
over = "cap"                  # art on the cap, at an address on the egg
address = [0.87, 45]
kind = "rect"
at = [0, 0]
size = [30, 8]
color = "#e8c020"
toned = true
```

**A relief.** A shape with `kind = "relief"` is part of a lofted mesh's own
surface stood out or sunk in: a brow, a cheekbone, a socket, a nose's
bridge, a lip, the furrow between two lips, the pocket of an open mouth. It
draws nothing of its own and takes no paint; its host is drawn with it as
its surface, so art laid on the host, shells lying on it and locks grown
from it follow it, and the host's tones step across it where its slopes
turn from the light. A face's architecture is a list of named reliefs, each
with its own numbers, where once it was bumps added to the radii of rings,
which a feature narrower than the rings are apart is smeared between.

A relief is written as a shell is. `over` names its host, a mesh of its own
part lofted from rings, bent or not, a lock or not; a slab, a shell and
another relief are refused. `address` is where on the host its region is
written about, and the region is `d`, `through` points, or the art `of`
names, as a shell's is, flat about the address in px. With `width` the
region is a line in place of an area: `d`, or `through` points with
`closed = false`, and everything within half the width of it, a ridge or a
furrow. `rise`, required and not 0, is how far it stands out, px, or in
where it is less than 0. `edge` is `taper` unless written, an easy slope over
`lip`, since skin meets skin so and no grid holds the upright foot of a
`round` one; `round` and `wall` are there for what wants a lip or a cliff.
`swell`s stand it higher or lower about a place, as a shell's do. A relief
takes `id`, `in`, `like`, `each`, `hide` and `lock`, and is refused every
other key of a shape. Its height is added to the host's surface along the
surface's normal, and where reliefs overlap their heights add, so lips are
two raised regions and a furrow sunk between them.

A host with reliefs is sampled as finely as its reliefs need at the size it
is drawn: its grid is laid closer across each relief, within a quarter px of
the smooth surface, and kept as it always was everywhere else, up to 262,144
vertices, past which every relief's grid is laid coarser until it fits. A
host with no relief is lofted exactly as it was. Two hosts with the same
rings and the same reliefs share one surface.

An opening is a relief sunk below the surface: a mouth opens by the skin
between its lips sinking back as a pocket, and its dark and its tongue are
toned art laid on the host there, which sinks with it. Nothing is cut, so
what stands behind the skin is hidden by it and shows where the pocket
sinks behind it: teeth are ordinary meshes of the head and of the jaw,
standing behind the shut skin.

A hole is a relief with `open = true`: where it has come to its full rise,
inside its edge's lip, the host's surface is left out, and what stands
behind shows through it, or the far side of the host in its `inside` color.
The lip is kept, so a relief sunk a little with a `round` edge is a hole
with a sunk rim, as an eye socket's is. Art, locks and shells do not follow
a hole: lay nothing on the part left out.

`rim`, px, gives a hole a wall: the mesh reads that thick at the hole, its
rim turned in that deep and facing the hole, so the edge catches the light
as bone's does. 0, the default, leaves a bare edge. The wall runs the whole
of the hole's edge and hangs straight in from the surface the mesh's rings
give, whatever other relief lies over the edge. It is toned by the light as
any face is, so where it turns toward the light it is painted in the
surface's lit tone and reads as skin down to its foot: give the mesh a
`hollow` where the wall should read as an under side all the way round.

A mesh's `cut = [x, y, z]` cuts it by a plane square to that way, standing
`cut_at` px along it from the part's origin (0): the mesh on the side the
way points to is left out, its end caps with it, so an end is open on a
slant, as a snout's is between the nose's bones and the tip. `rim` on the
mesh gives the cut a wall as it gives a hole one. A mesh grown from another
and one that bends through parts take no `cut`.

`cut_and = [x, y, z]` with `cut_and_at` is a second plane, written as the
first is: with it the mesh is left out only where it stands past both, so
the cut is a notch with a floor and not an end taken off whole, as a snout's
opening is over the bone that carries its front teeth. Neither goes without
`cut`.

`hollow`, px, tones what is sunk in a mesh: each point of it is painted a
tone deeper for every `hollow` px it stands below the surface its rings
alone give, a sunk relief's floor and fall and the wall under a hole's or a
cut's rim. A hole's wall is counted from its own rim, its top one `hollow`
deep at least and its foot the wall's depth below that, so the whole of a
wall is toned deeper, under skin a relief raises as under level skin. The
deeper tones are the mesh's own, carried on past those the
light steps it through, by the one rule of shade, so they are found among
five tones in all for a mesh of five or fewer and twelve for one of more: a
mesh of `tones = 3` has two for its hollows, one of five has none and one of
eight has four. Past the last tone there is no shine. 0, the default,
tones nothing, and a mesh that writes no `hollow` is painted exactly as it
was. A mesh grown from another and a slab take none.

A mesh with relief is drawn close only where its reliefs lie. Its grid is
laid closer across each relief, and away from them the surface is drawn by
its even grid, so a hole or a ridge costs triangles where it is and not
along the whole length and girth of its host. A cell that two reliefs' rows
and columns pass through is drawn by the lines of the reliefs that touch it,
at the step the closest of them needs, and not by another's. Between two
rings a mesh is laid by the steps that stretch's own bend needs for the size
it is drawn at, so a long straight run costs the written `steps` and a tight
turn more.

`frame.rise` sets a relief's rise in each frame, its `pose` the written
`rise`, so a mouth opens in time. The host's surface is stood again for the
frame only where a moving relief reaches, its normals with it, and the art
laid there is carried on it; what grows from the host or lies on it as a
shell stays where the written surface put it, and so does the edge's lip. A
mouth costs about 10 ms a frame while it moves and nothing once it stops,
and a relief whose `frame.rise` reads nothing that moves costs nothing.

```toml
[[shape]]
in = "head"
id = "bridge"
kind = "relief"               # a ridge along a line, standing out more toward its foot
over = "egg"
address = [0.52, 0]
through = [[0, -26], [0, 0], [0, 15]]
joins = "smooth"
closed = false
width = 18
rise = 6
swell = [{ at = [0, 12], rise = 4, reach = 10 }]

[[shape]]
in = "head"
id = "pocket"
kind = "relief"               # the skin between the lips sunk back, opened in time by a param
over = "egg"
address = [0.355, 0]
d = "M -22 6 C -11 -4 11 -4 22 6 C 11 16 -11 16 -22 6 Z"
rise = -15
lip = 3
frame.rise = "= pose * $gape"
```

**A carried region.** A shape with `kind = "region"` is a part of a lofted
mesh's own surface that a part of its member carries: a chin a jaw carries,
a cheek a soft point under the skin pulls. Nothing is cut apart and nothing
is made twice: the mesh stays one surface, inside the region it goes wholly
with its carrier, outside it not at all, and over the region's `lip` it
goes partly, so the skin between stretches as flesh does. Art laid on the
mesh, shells lying on it and locks grown from it follow the region they lie
in, its box holds it wherever its carriers stand, and its shadow and contact
read it as it is carried. A region draws nothing and takes no paint.

A region is written as a relief is. `over` names its host, a mesh of its own
part lofted from rings, bent or not; a slab, a shell, a relief and a lock
grown from a shell are refused. `address = [along, around]` is where on the
host its region is written about, and the region is `d` with `rule`,
`through` points with `joins` and `closed`, the art `of` names with `op`, or
with `width` a band along an open line, flat about the address in px.
`carrier`, required, names the part that carries it, any part of the member
below the mesh's own part, on any branch. `edge` is `taper` unless written,
`round` or `wall`, and `lip`, px, is how far inside the outline its share
falls from whole to nothing, by the edge's kind, as a relief's rise falls;
`lip` is required but on a `wall`, which carries whole to its edge and
takes none. A region takes `id`, `in`, `like`, `each`, `hide` and `lock`,
and is refused every other key, `frame` among them: a region does not move,
only its carrier does.

A point's share of each region is its relief's fall at a rise of 1, and its
place is the mix of its carriers' places by those shares, the rest of it
going with the mesh's own bend: where two regions of different carriers
overlap, the point goes partly with each, their pulls added, and where two
of one carrier overlap it takes the larger. A point is carried by at most
four carriers, the four with the largest shares, and a mesh by at most 64.

`seam` names an open relief over the same host, a slit or a hole, whose hole
the region's edge may run through: the edge across the hole is no edge, so
the region carries whole right up to the hole's rim. So a mouth opens by a
slit cut across the face and a chin region whose top edge runs through it:
the slit's lower rim goes with the jaw and its upper rim stays, the cheeks
past the corners stretch, and the corners themselves go partly, as a mouth's
do. The shares are worked out once, when the mesh is lofted; a carrier that
moves in time lofts, lifts and cuts nothing again, and costs its mesh only
its carriers' places each frame.

```toml
[group.jaw]
in = "head"
joint = [0, -20, 20]
frame.turn = "= [22 * $open, 12 * $swing, 0]"

[[shape]]
in = "head"
id = "chin"
kind = "region"               # the lower face, carried by the jaw, its top edge through the mouth's slit
over = "egg"
address = [0.355, 0]
d = "M -34 0 L 34 0 L 70 -12 L 80 15 C 70 45 40 58 0 60 C -40 58 -70 45 -80 15 L -70 -12 Z"
lip = 14
carrier = "jaw"
seam = "mouth"
```

**A slab.** A mesh with `d` is a path given thickness. `d` is path data
written as every path's is, flat with y down, about its own origin; `thick`
is the slab's whole thickness in px, half each way from the path's plane,
and required; `at = [x, y, z]` puts the path's origin in the part's space
(`[0, 0, 0]` by default); and `side` says which way its front face looks,
one of the sides a mark names, `front` by default. So a car's body is its
side view with `side = "right"` and `thick` the car's width. Every subpath
gets a wall, and `rule`, `nonzero` (the default) or `evenodd`, says what is
solid, so a window cut in the body is a hole through it with walls of its
own. Its edges are square: its two faces are flat, and along its wall two
segments that meet at less than 30° share a normal, so a wheel arch shades
as a curve, while a sharper join stays a corner. The path is flattened once
when the movie is read, at a tolerance fixed by its own size and not by the
size it is drawn at: a curve written as a curve stands within a quarter px
of itself up to 25 times its written size for a path under 40 px across,
and until it is drawn more than 1000 px across for a larger one, and its
wall shades round. A curve written as straight sides, a ring as thirty of
them, is a polygon and is drawn as one, its corners showing when it is
drawn large; write the curve. A slab takes no `rings`, `axis`, `around`,
`steps`, `blend` or `pattern`: a pattern is laid by an address a slab has
no way to say, and its faces take marks instead. `over` and `address`
beside `d` make it a shell, which takes `rise` and no `thick`.

A mark `over` a slab names the face it lies on, `side = "front"` or
`"back"`, and is laid flat on it, a quarter px over the face: its `at`,
`size` and outline are written in the slab's own path coordinates, so a
window traced from the same drawing as the body lands where it was drawn.
It is cut and lifted as art over a lofted mesh is, painted untoned or with
`toned = true` in the slab's tones, turns with the slab and is hidden where
its face turns away; it takes `clip` and `op` among art on the same face.
It takes no `address`, and a mark on the slab's wall is not offered. A face
is one flat tone, so two faces that meet the light at about one angle paint
as one enamel with no line between them: a slab reads as a thing with sides
where its faces fall either side of the light's split, which a lower `lit`
helps.

```toml
[[shape]]
in = "body"
id = "shell"
kind = "mesh"
d = "M -130 -20 L 130 -20 L 136 -60 L 40 -70 L 10 -105 L -60 -105 L -90 -70 L -134 -60 Z"
thick = 84
side = "right"                # the side view, its front face toward the part's +x
color = "red"
lit = 0.35

[[shape]]
in = "body"
over = "shell"                # glass on the near face, in the path's coordinates
side = "front"
kind = "rect"
at = [-25, -86]
size = [60, 28]
color = "hood"
```

**A mesh that bends.** A lofted mesh's `axis` may name parts: a point is
three numbers, as above, or a part's name in quotes, its joint, as a limb's
end is. The named parts run down one chain of the skeleton in the order
written, starting at the mesh's own part or below it, and numbers may stand
only before the first name and after the last, for a tip; a number is in
the mesh's own part's space. A mesh through parts bends as they turn, one
surface with no gap at a joint: an arm through the upper arm, the forearm
and the hand, or a tail through a spine. It is lofted once at rest, through
the joints as the skeleton rests, and bent in each frame by the painter
alone, so bending moves nothing on the processor. Across each joint the
surface turns by a share of that joint's turn, running from none partway
along the stretch before to all of it partway along the stretch after;
`blend`, more than 0 and at most 1 (1 by default), is how much of the
stretch to either side the turn is spread over. At 1 it spreads to the
middle of each stretch, which reads as one smooth curve on a long body of
many joints and as rubber on a short one; an arm wants about 0.4, which
gathers the elbow's turn near the joint and keeps the forearm firm, and a
small `blend` is nearly a crease. A ring keeps its size through a bend, its
tones' edge, its pattern and its shine ride it, and a mesh names at most 16
parts, so a longer creature is two meshes that meet at a shared joint. A
bone's length never changes, so nothing stretches. `blend` on a mesh that
names no part is refused, and a name that is no part of the member, a part
off the chain, a joint standing where the one before it stands and a number
between two names are each refused with the chain named.

What rides a bend goes with it. Art laid at an address bends with the
surface under it and stays on it. A lock grown from a bent mesh rides it
whole, taking the one turn the surface has at its address, so a horn or a
spine stays straight and follows its place on the neck; a lock's own axis
names no part. The mesh's box on the picture, its nearness and its shadow's
box are worked from its joints as they stand, so it is never cut as it
curls, and its shadow on a floor is the bent mesh slid onto it, so a tail's
shadow bends as the tail does.

```toml
[group.upper]
joint = [0, 0, 0]
[group.lower]
in = "upper"
joint = [0, 100, 0]
[group.hand]
in = "lower"
joint = [0, 190, 0]

[[shape]]
in = "upper"
id = "arm"
kind = "mesh"
axis = [[0, -10, 0], "upper", "lower", "hand", [0, 230, 0]]
rings = [{ at = 0, size = [0, 0] }, { at = 0.05, size = [34, 34] }, { at = 0.95, size = [24, 24] }, { at = 1, size = [0, 0] }]
blend = 0.4
color = "orange"
```

**A mesh wrapped over others.** A lofted mesh may write `wrap` in place of
`rings`: its rings are then worked out from other meshes of its member, so
a skin lies over a skull and its muscles as they are made rather than over
a guess at them. `wrap` is a list of one or more `{ mesh = "<id>", depth =
<px> }`, a lone table taken as a list of one: `mesh` names a mesh's `id` in
any part of the same use, and `depth`, 0 or more, is how far the skin
stands off that mesh, measured square to its surface, so a skin 4 px off a
slope is 4 px off it and not 4 px along a ray that meets it slantwise.
`bridge` (px, 0 by default) is the radius of a ball rolled over the
outside of what is wrapped: where the ball touches the grown surface the
skin lies on it, and a hollow narrower than the ball is spanned, so a
crease between two meshes, the hollow at a temple, is closed over at that
radius and never sunk into; the skin is never inside the grown surface.
`stations` (4 to 128, 32 by default) is how many rings stand along the
axis, closer toward its ends as round a pole of a sphere, and `around` (8 to
256, 128 by default for a wrap) is how many rays each ring casts and the
loft's own floor round it; `steps` is 2 by default. It keeps `axis`,
`front`, `hollow`, the cuts, `pattern`, `inside`, the paint keys and
`press`, and is refused `rings`, `over`, `address`, `meld`, `into`,
`blend`, `d`, `thick` and `rule`, and an `axis` that names a part. `bridge`
and `stations` on a mesh with no `wrap` are refused.

Each ring is cast from the axis outward, square to it as a written ring
stands: along each ray the farthest point of every wrapped mesh grown by
its depth is the skin there, then the bridge closes it. Each end of the
axis is judged by its pole, the farthest point of the grown meshes along
the line the axis leaves by. Where there is one, the end must stand on it,
within 1 px either way, and closes there at a point; one that stands
inside or past it is refused, naming how far off it is and the pole's point
in the mesh's part's space, so the end is written there. A pole moves with
the depth, so where the depth is a param the axis's ends are written as
formulas of it, as `"= [0, 100 + $depth, 0]"`. Where there is no pole, a
neck the axis leaves through, the end is an open ring of what it wraps. A
ray that meets nothing takes the radius between its ring's nearest rays
that do, and more than 5% of a wrap's rays meeting nothing is refused,
naming the first: the axis has left the meshes it wraps.

What may be wrapped is a mesh lofted from rings, bent or not, a lock or
not, with its reliefs, cuts and carried regions; a shell; and a slab,
each read as made, finely enough to stand within a quarter px of itself.
A mesh lofted from rings is read by its smooth surface: its triangles say
where a ray leaves it, and the skin is then set on the mesh's own curve
there, grown by the depth, so the skin's tones do not step with the
facets of what it wraps. Where that cannot be done within half a px of the
triangles' answer, at a crease such as a flat cap's corner, where a ray
grazes the surface or where two wrapped meshes cross, the triangles'
answer stands. A shell and a slab are read as triangles alone, so a skin
over a shell may show the shell's facets in its tones when drawn very
large. A hole is read from the triangles: a hole through a wrapped mesh, an
open relief or a cut, lets its rays through to whatever lies within and
reads as a dent in the skin; a bridge wider than the hole spans it, or the
wrap names a mesh without the hole. A form, a relief or a region is not a
mesh to wrap (a relief or a region is part of its host, which is named
instead), and a name that is no mesh's `id` in the member, a mesh a `hide`
leaves out, the wrapped mesh itself, another wrap and anything grown from
one are each refused, naming the entry. A mesh's `into` may not name a
wrapped mesh yet.

A wrap is made once, when the movie is read, from its meshes at rest:
every part standing at its joint with no turn, so a part's `turn`, its
`frame.turn`, its reaches and its looks are poses and none of them moves
the skin, and a part turned at the movie's start is wrapped where it stands
unturned. It is made after every mesh it wraps and before what lies on it,
so its own reliefs, carried regions, shells, locks and art are made on it as
on any lofted mesh, and it is kept by what it wraps as placed and by its
own measures, so uses that wrap the same meshes the same way share one.
Once made it is an ordinary lofted mesh, sampled for the size it is drawn
at. It has no widest ring of its own, so its material presses it by
nothing; a written `press` works as on any mesh.

```toml
[[shape]]
in = "body"
id = "skin"
kind = "mesh"
axis = ["= [0, -110 - $depth, 0]", "= [0, 100 + $depth, 0]"]   # each end on its pole
wrap = [ { mesh = "upper", depth = "$depth" }, { mesh = "lower", depth = "$depth" } ]
bridge = 30
stations = 49
around = 128
color = "skin"
```

**A mesh of rings in space.** The third way to make a lofted mesh is to
write `surface` in place of `rings` and `wrap`: its rings then stand
wherever a function puts them, on no axis, so a ring need be neither flat
nor round and the sheet may fold back and stand over itself, as a lid's
skin tucks under its own fold, which no ring along an axis, no relief and
no wrap can make. `surface` is the name of a `fn` of its member's `bingo`
block, `fn <name>(round, along)`, which gives a point in depth, `[x, y, z]`
in the mesh's part's space: `round` is the share of the way round a ring
and `along` the share from the first ring to the last, each from 0 to 1.
It is worked out once, when the member is read, at `around` places round
(8 to 256, 64 by default) each of `stations` rings (2 to 128, 16 by
default), ring `k` at `along = k / (stations - 1)`, and the surface passes
through every one of those points, smooth round each ring and from each
ring to the next; `steps` (1 to 64, 2 by default) is how many samples are
drawn between two rings. The function reads its member's params, `let`s
and other `fn`s as any formula of the block does, and is worked out that
once alone: a mesh of rings in space stands still in its part. One
that gives anything but a point in depth, or a point that is not finite,
is refused, naming the ring and the place round where it first does, and
a ring whose points all stand at one place is refused, since both ends
are open.

Which side is out is the author's to write: the way round a ring crossed
with the way from one ring to the next points out of the surface. So a
band whose rings run from the middle outward and whose outside faces the
viewer is wound clockwise as the viewer sees it, `[r * cos(360 * round),
-r * sin(360 * round), z]`; wound the other way it shows its `inside`
color and is toned as a surface turned from the light. Both ends are
open, with no cap, and the back of the sheet is seen through them and
painted in `inside`. `rim` (px, 0 by default) gives each open edge a wall
that deep, turned in from the edge against the surface's normal there, so
the sheet reads as having thickness, toned by `hollow` as a hole's wall
is.

`land` sets an end ring down on other meshes of the member, so the skin
starts on the ball or ends on the bone and not merely near it. It is a
list of at most two entries, `{ ring = "first" | "last", on = [ { mesh =
"<id>", depth = <px> }, … ], reach = <share> }`: `ring` says which end,
`on` names one or more meshes by `id` in any part of the same use, each
with the `depth`, 0 or more, the ring stands off it square to its surface,
and a ring is landed once, on every mesh its `on` names. Each point of
the ring is moved to the nearest place that stands its depth off one of
those meshes and no nearer than its own depth to any other, so a point
outside every cover lands on the nearer mesh; only a point whose nearest
landing would stand inside another mesh's cover is moved to the line
where the two covers meet, their crease. A point with no such place is
refused, naming the ring, its degrees round and the two meshes. The
function is therefore written to put the ring near where it should land,
within a few px, and `land` makes it exact. The ring's move is not made
alone, which would kink the sheet: each point's move is added to the
rest of its column, all of it at the landed ring and less with the
distance along, none from `reach` on (a share of the surface, more than 0
and at most 1, 1 by default), so the sheet is carried smoothly and the
other end, landed or not, stays where it is. What a ring may be landed
on is what a wrap may wrap, a mesh lofted from rings, a shell or a slab,
read at rest as a wrap reads it and by its smooth surface where it is
lofted, and never a relief or a region (its host is named), a mesh a
`hide` leaves out, the mesh itself, a wrap or another mesh of rings in
space, nor anything grown from one. `land` on a mesh with no `surface`
is refused.

`cast` sets the whole sheet down on other meshes of the member, so that
nothing under it shows through: where `land` moves an end ring, `cast`
moves every point of the grid. It is a list of the meshes the sheet
covers, written as a wrap's are, `cast = [ { mesh = "<id>", depth = <px>
}, … ]`, each named by `id` in any part of the same use with the `depth`,
0 or more, the sheet stands off it square to its surface, and its
measures are keys beside it on the mesh. The function gives only where
each point is and which way the sheet faces there; the meshes themselves
are read, as they rest, so a `bingo` block need not work out where they
are. Each point is cast along the way its own written sheet faces: a ray
starts `behind` px behind the point, against that way, runs out along
it, and the point is set down where the ray last leaves the named meshes
grown by their depths. So it stands its depth off the outermost of them
and no nearer than its depth to any other, and a part keeps its own
borders, since each point moves along its own sheet's normal and is
wrapped round nothing.

- `behind`, px, 0 or more, is required beside `cast`. It is how far in a
  point may move: a surface farther behind the written point than that
  is not met, so a ray at a sheet's border is not pulled through the
  member to its far side. Write it a little more than the farthest the
  written sheet stands off what it covers.
- `bridge`, px, 0 or more and 0 by default, spans the cast sheet's
  hollows as flesh spans them: a ball of that radius is rolled over the
  sheet's outside and each point is moved out along its ray to where the
  ball would leave it, never back toward its meshes. 0 follows the cover
  into every crease.
- `cast_rows = [first, last]` and `cast_round = [first, count]` say which
  points are cast, in the grid's own rings and points round, by index:
  the rings from `first` to `last`, 0 to `stations` - 1, and round each
  `count` points from `first` on, counted on past the last point to the
  first. Absent, every ring and every point round is cast. A point
  outside the span is exactly where the function put it.
- `cast_reach = [first, last]` and `cast_round_reach = [first, last]`
  ease the cast to the sheet as written over that many rings at the
  first and at the last end of the cast rings, and over that many points
  at each end of the cast points round, 0 by default. With a reach the
  span's own border stands as written and the points inside it take a
  share of their move that rises smoothly to the whole; with 0 the span
  is cast whole to that border. A border pinned to another part's edge,
  or a stretch of the sheet hidden inside the member, is left out of the
  span or eased to this way. `cast_round_reach` goes with a `cast_round`
  that covers less than the whole ring.
- `cast_offset = "<name>"` names a `fn` of the member's `bingo` block,
  `fn <name>(round, along)`, a distance in px at each place, worked out
  once at the mesh's own grid when the member is read. It is added last,
  along the way the cast sheet faces at each point, a part's own
  fullness: positive out, negative in, and cut short where it would
  take a point nearer a mesh than that mesh's depth, so no offset shows
  what is under the sheet. A mesh written at depth 0 holds nothing back.

A point takes its span's share of the cast, of the bridge's lift and of
its offset alike. A point whose ray meets nothing, or where the written
sheet has no way out, stays as written and is not refused, so a sheet
may run past what it covers. The sheet must be written facing what it
covers: a mesh thinner than the sheet's normals are true is missed, as a
bar 28 px across is under a sheet 70 px off it whose normals lean 12°
from it. What a sheet may be cast onto is what a ring may be landed on
and a wrap may wrap, read the same way, and the same things are refused
by name. A mesh that writes both `cast` and `land` is cast first and its
end rings landed on the cast grid, so a landed ring stands where `land`
puts it. `rim` hangs its wall from each end ring where the cast put it.
Once cast the sheet is the ordinary lofted mesh described below, and
what lies on it, art, reliefs, carried regions, shells and locks, lies
on the cast surface; a mesh's `into` may not name a cast sheet.

Refused, each naming the file and the key: `cast` on a mesh with no
`surface`; a `cast` that is not a list of one or more `{ mesh, depth }`
entries, an entry with any other key, and a negative depth; `cast` with
no `behind`, and a negative `behind` or `bridge`; a `cast_rows` or
`cast_round` outside the grid or not whole numbers; a reach below 0 or
longer than the rings or points between the span's two ends, and a
`cast_round_reach` where every point round is cast; a `cast_offset` that
names no `fn` of two numbers or gives anything but a number; and
`behind` or any `cast_` key on a mesh that writes no `cast`.

The cast is worked once when the movie is read, across the cores, and
kept for the process by its grid, its measures and the meshes as placed,
so every use of the member that gives the same params shares one. Its
cost is reading its meshes at a quarter px, as a wrap reads them, then a
ray a point and the bridge: a sheet of 108 rings of 33 points over two
large lofts adds about 130 ms to a load. A mesh that writes no `cast`
is made as it was.

```toml
[[shape]]
in = "body"
id = "sheet"
kind = "mesh"
surface = "sheet"                # a plain tube standing clear of what it covers
around = 64
stations = 21
color = "skin"
cast = [
  { mesh = "high", depth = 4 },
  { mesh = "low", depth = 4 },
  { mesh = "rod", depth = 4 },
]
behind = 90                      # each ray starts 90 px inside the written tube
bridge = 12                      # the crease between the two balls is spanned
cast_reach = [0, 4]              # the last ring stays as written, eased to over four rings
cast_offset = "puff"
```

An address on it is `[along, around]`, as on any lofted mesh: the share
from the first ring to the last, and degrees round, 360 times `round`.
Once made it is an ordinary lofted mesh, sampled for the size it is drawn
at: it hosts art, reliefs, open or not, carried regions, shells and
locks, may be shaded `into` another mesh and be the one another is
shaded into, and takes `hollow`, `pattern`, `inside`, the paint keys,
`press` and `frame.press`, its material pressing it by its widest ring.
What needs an axis it refuses, each with its reason: `rings`, `wrap` and
`d`, since a mesh is made one way; `axis` and `front`, since its rings
stand where its `surface` gives them; `blend`, since it bends through no
parts; the cuts, since its ends are open already; `bridge` where it
writes no `cast`, since it then goes with `wrap`; `over` and `address`,
since it grows from no mesh and lands a ring with `land`; and `thick`
and `rule`, a slab's. It is wrapped by no wrap, and no ring is landed
and no sheet cast on it. The engine does not test the surface for crossing itself: a
sheet that folds over itself without touching is what the kind is for,
and rings that pass through one another paint as two sheets crossing,
which is the author's to avoid.

A band of skin from a loop on a ball out to a loop on the bone behind it,
folding back under itself on the way. Its profile is a smooth curve
through six knots, its distance from the z axis and its z, turned about
that axis, stretched 1.2 across and waved 4 px in z twice round so that
no ring is flat:

```toml
bingo = """
let knots_r = [23 + $gap, 30, 40, 36, 50, 72]
let knots_z = [33, 44, 46, 38, 30, 8]
fn knot(v, k) = v[clamp(k, 0, 5)]
fn through(a, b, c, d, f) = b + 0.5 * f * (c - a + f * (2 * a - 5 * b + 4 * c - d + f * (3 * (b - c) + d - a)))
fn span(along) = min(4, floor(5 * along))
fn curve(v, along) = through(knot(v, span(along) - 1), knot(v, span(along)), knot(v, span(along) + 1), knot(v, span(along) + 2), 5 * along - span(along))
fn prof_r(along) = curve(knots_r, along)
fn prof_z(along) = curve(knots_z, along)
fn band(round, along) = [1.2 * prof_r(along) * cos(360 * round), -prof_r(along) * sin(360 * round), prof_z(along) + 4 * sin(720 * round)]
"""

[[shape]]
in = "eye"
id = "band"
kind = "mesh"
surface = "band"
around = 96
stations = 24
rim = 2                      # each open edge 2 px thick
hollow = 2
tones = 3
color = "#e8c4a0"
shade = "#b98a68"
inside = "#7a4a3a"
lit = 0.55
land = [
  { ring = "first", on = [ { mesh = "ball", depth = "$gap" } ] },    # starts on the ball
  { ring = "last", on = [ { mesh = "bone", depth = "$depth" } ] },   # ends `depth` px off the bone
]
```

**A mesh written as a cage.** A lofted mesh is a grid of rings, so it is
a tube, a ball or a sheet; a skin with a hole in its side, a branch, or a
face whose nostrils open into it is none of those. A mesh may instead
write `cage = { points, faces, creases }`, its control points and the
faces between them, and the engine smooths it by Catmull-Clark to its
limit surface, as finely as the size it is drawn at needs: the fewest
levels whose sag stands within a quarter px at its drawn step, at most
six.

- `points`, one or more, each `[x, y, z]` in the mesh's part's space or
  `{ name = "<name>", at = [x, y, z] }`, each number a formula of the
  member's params if it likes. A named point may also write `land` and
  `shares`, below. A name names one point.
- `faces`, one or more, each three or more points, named or counted from
  0 by their place in `points`, written counter-clockwise as seen from
  outside. A face left out is a hole: an edge on one face alone is an open
  border, and the surface ends there with no wall.
- `creases`, edges kept sharp, each a pair of points `[a, b]` that a face
  runs between. A border and a crease are smoothed as a curve of their own
  points, and a point where three sharp edges meet is a corner.

The faces are checked once, when the member is read: a face naming no
point, one that names a point twice, an edge on three faces, two faces
running an edge the same way (one is wound backward) and a point whose
faces make two fans that touch only there are refused, naming the face,
the edge or the point and, where the cage names its points, their names.

`land` on a point sets it down on other meshes of the member, written as
an end ring's `on` is, `land = [ { mesh = "<id>", depth = <px> }, … ]`:
the point moves to the nearest place that stands its depth off one of
them and no nearer than its depth to any other, or into their crease
where it would stand inside another's cover; a point with no such place
is refused with the two meshes named. What a point may land on is what a
ring may: a mesh lofted from rings, a shell or a slab, and never a
relief, a region, a mesh a `hide` leaves out, a wrap, a mesh of rings in
space or another cage. **The depth is for the points and not the
surface.** The smooth surface stands inside its points, about 0.81 of the
way out on a cage of eight points round, so a skin meant to clear a ball
by a few px lands its points twice or more that far off it: the fixture's
skin lands 16 px off its ball and its surface stands clear.

**A held cage may land on its holder's meshes.** A cage of a member held
in a member in depth may write `mesh = "holder/<id>"` in a point's `land`,
and the same name in its `into`, below: the mesh whose `id` is `<id>` in
the member that holds this use, or, where that one has none, in the member
that holds it, and so on outward, the nearest holder that has the mesh
answering. A member in the middle with a mesh of the same `id` shadows an
outer one. A bare name still names a mesh of the cage's own member, and
the two compose: `mesh = "holder/$face"` with the holder handing in
`face = "skull"`. A holder that has no such mesh is refused, its holders
named nearest first; what a holder's mesh may be is what the member's own
may be, by the same refusals; and a shape's own `id` may not start
`holder/`. The holder's mesh is set down in the cage's part's space
through the rest skeleton of each member and the held use's place as
written, its `at`, `scale` and `turn`, so `depth` and `meld` are px of the
cage's own member: a held use drawn at twice its size lands a `depth = 1`
point half a px of the holder's space off the skin. The landing and the
join are worked at rest and ride the cage's own part, its points going
with its own member's parts and none of the holder's, so the border stays
on the skin while the holder and the held use move together, and parts
from it where a holder's part carries the mesh and not the held use, a
pose, a go or a formula moves the held use from its written place, or the
held member's own parts turn the cage's part; none of these is refused. A
member whose cage names `holder/` and is drawn alone, used by a movie
directly or held by a flat member has no holder in depth: its points stand
as written, its `holder/` `into` entries join nothing, and `liven check`
prints `note: <path>.cage names its holder's meshes (holder/<id>), and this
use is held by no member in depth; its points stand as written`. Only a
cage's point and its `into` take the word: a wrap, a landed ring, a cast
sheet and a lofted mesh's own `into` refuse it, each saying it reads only
its own member's meshes. The fixture under
`Tests/LivenKitTests/Fixtures/cage-held/` holds a patch landed and joined
on its holder's ball, at rest, swung, scaled and two levels down.

A point goes with a part of the member, which is how a cage moves with
its rig. Its `shares = { <part> = <share>, … }` say how much of it goes
with each named part, each more than 0 and together at most 1, the rest
with the mesh's own part; written shares win. A landed point that writes
none goes with the part of the mesh it landed on, half each in a crease
of two; any other point goes with the mesh's own part. A part is any of
the member's, at most four for a point and 64 for a cage. The surface
between points takes their shares as it takes their places, so a skin
landed on a jaw and a head stretches across the line between them as the
jaw turns. A point that writes shares or `land` is written as a table,
`{ at, land, shares }`, its `name` optional.

A cage none of whose points moves is made once and kept as any resting
surface. A point's `at` is read once, so one that reads a moving param is
refused with "read it under `frame`": a moving cage writes `frame.points`,
a formula giving one point in depth for each point the cage writes, in
its part's space, and its surface is smoothed again in each frame from
those points by the map its level keeps, by sums alone. A landed point
is moved by its formula's value plus how far its landing moved it at
rest, so a bulge written on landed skin keeps its landing. `frame.points`
on a mesh that is no cage, or with any other count, is refused.

Where a cage's `frame.points` reads nothing but its use's moving params,
and its points are a straight blend of them, the cage is not smoothed
again in each frame: when the movie is read Liven works out how far a
unit of each param moves every point, bakes the surface's change for
each once, and the GPU blends them by the params' values as it draws.
It tests the blend at a unit of each param, at two and a half of each
and at a mix of all, so a curve such as `sin($bulge)` is never taken for
straight. A number param is one amount and a point param two, at most 16
in all. A cage that reads `t`, the clock, another moment, another thing,
its place or more than 16 amounts, or whose points bend with their
params, is smoothed again in each frame as above, and the picture is the
same either way, its occlusion and its join with it: a moving cage keeps
the darkening it has at rest, and its `into` blends each moved normal
toward what it meets by the pull worked at rest, on the GPU as on the
CPU. `liven check` says which path each moving cage takes, a
line each, `morph: <head>/skin blended on the GPU, 2 shapes` or
`morph: <head>/skin rebuilt in each frame: <why>`, and
`liven timing --rebuild-cages` times a movie with every moving cage
smoothed again, to compare.

```toml
[[shape]]
in = "head"
id = "skin"
kind = "mesh"
color = "#c98a6b"
shade = "#8a5a44"
lit = 0.55
cage = { points = [
  { name = "top", at = [0, 58, 0], land = [ { mesh = "ball", depth = 16 } ] },
  { name = "n0", at = [-16, 41, 38], land = [ { mesh = "ball", depth = 16 } ] },
  # … one line a point, each ring named round
  { name = "b7", at = [-14, -100, 6], land = [ { mesh = "stick", depth = 3 } ] },
], faces = [
  ["top", "n0", "n1"], ["top", "n1", "n2"],   # the crown, a fan round `top`
  # … four faces a line, `["n0", "e0", "e1", "n1"]` left out for the hole
] }
```

Once made, a cage is painted, lit and measured as any mesh: its tones,
`shine` and the paint keys, `finish = "lit"` with its occlusion and the
shade one surface casts on another, `press` and its floor's shadow and
patch, `liven measure`'s folds, crossings, clearance and sight, and
`liven timing --surfaces`, which names it `cage`. It may be a source for
a wrap, a landed ring and a cast sheet, which read it at the level their
quarter px asks; it is made right after the meshes its points land on and
before them. Its address is no loft's, so it takes none of what lies on
one's rows and columns: a shell, a relief and a region over a cage are
refused, each saying a cage has no rows and columns to lay it on. Art and
a lock are laid on a cage by its chart, below. And each key a cage
takes none of is refused with its reason: `rings`, `wrap`, `surface` and
`d`, since a mesh is made one way; `axis`, `front` and `blend`, since it
has no axis; `around`, `steps` and `stations`, since it is smoothed to its
drawn size; the toned `pattern`, whose stripes are counted along an axis;
`over` and `address`; `hollow`, `soften` and `rim`;
the cuts, since a face it should not have is left out; `thick` and
`rule`; `land` on the mesh, since each point lands by its own; `cast`,
`bridge` and the `cast_` keys.

A cage meets another mesh at a crease where it crosses it or lands on it,
since its border stands off what it lies on. `into`, one mesh's `id` or a
list of them, with `meld`, px, shades the cage into them: within `meld` px
of each named surface every painted normal of the cage is blended toward
that surface's at the nearest place, wholly where the two meet and to
nothing at the reach, so a patch raised off a ball reads as the ball where
its border meets it. No point moves; the cage's outline, its landings and
what reads it as a source are as they were. A named mesh is any mesh of the
cage's own member that has triangles: a loft, a mesh bent through joints, a
shell, a slab, a wrap, a mesh of rings in space or another cage, in any
part, or, written `holder/<id>`, such a mesh of the nearest member that
holds this use and has it, read in the cage's own px as above. It is read as it rests, placed into the cage's part through the rest
skeleton with every part at its joint and no turn, once every mesh is made,
so a cage may be shaded into a wrap made over it; the blended normals then
move with the cage. There is no default reach: `into` without `meld`,
`meld` without `into` and a `meld` of 0 or less are refused, as are a name
given twice, the cage itself, a name that is no mesh's `id` in the member,
a mesh of another use (a holder's is named `holder/<id>`, and the refusal
says so), a mesh left out of the movie, and a relief or a
region, which has no triangles of its own and is refused naming its host.
A mesh's own `into` may not name a cage: the cage is shaded into it by
naming it in its own `into`. Six px over a patch 60 px across brings the
step in light across its border down to the ball's own; the fixture under
`Tests/LivenKitTests/Fixtures/cage-join/` holds a raised patch on a lofted
ball and on a wrapped one, joined beside plain.
`Tests/LivenKitTests/Fixtures/cage-moving/` holds such a patch joined,
occluded and moved by a param, drawn still, blended and smoothed again,
which `CageMovingFixtureTests` holds alike and to the still patch.

A point of many neighbors keeps the level high: the sag falls by about
0.6 a level beside a point of eight (0.25 where every point has four), so
a cage with such a point is smoothed to the sixth level at every drawn
size and costs about a second of processor time the first time it is
made; give a crown five or six neighbors where the shape allows. The
fixture under `Tests/LivenKitTests/Fixtures/cage/` is a head's skin of 41
named points and 39 faces landed on a ball and on a stick in a part that
swings, with a hole the ball shows through.

**A cage's chart.** A cage has no `(along, around)`, so what is laid on
its surface is laid by its chart: the cage cut open along its `seams` and
unfolded flat, in px of its own lengths as nearly as a flat sheet keeps
them (a least-squares conformal flattening, worked once from the cage at
rest). `seams` is a list of edges named as `creases` are, by place or
name. A closed cage cannot lie flat uncut, nor can a sleeve, open at both
ends, and one cut too little is refused, the refusal saying where a run of
edges must be marked as `seams`; a patch with one border needs none, and
`seams = []` asks for its chart with no cut. A point may pin its own place
with `chart = [x, y]`, each a number or a formula of params as its `at`
is; a pin moves its island so it holds, and a pin on a point a seam runs
through, which has a place on each side, is refused. A cage with neither
seams nor a pin has no chart, and needs none until something reads one.

The chart is made on the control cage and carried to the surface by the
cage's own smoothing, so a place on it is one place on the surface at
every drawn size, and a cage whose points move keeps the chart it unfolded
at rest. A seam is not a crease: the surface runs on smooth across it, and
only the chart is cut there, a vertex a side. The surface carries the
chart as its `lay`, so a lit material's pattern laid on the surface, a
`weave` above all, is laid by it, and its threads break only at a seam,
as cloth's do. A charted cage takes the lit pattern a cage with no chart
is refused.

Art lies `over` a cage at `address = [x, y]`, px on its chart, or
`address = "<point>"`, one of its points by name, its place on the chart;
it lies flat about that place in chart px, x across and y down as over a
loft, with its `clip`, `op` and `toned`, and is lifted onto the surface
through the chart triangle under each corner, cut to a quarter px at the
size it is drawn, so it turns, narrows and hides with the surface and
moves with its points, blended or smoothed again. A lock grows from a
cage at an address written the same way, its frame at its foot the
chart's two ways across the surface, x and y, and the surface's normal, z,
and rides the cage's carriers there; a lock's `meld` is refused on a
cage. An address that falls on no face of the chart, a point a seam runs
through and a name that is no point are refused by name, and art or a
lock over a cage with no chart is refused asking for its `seams`.

A chart cannot keep every length of a surface that curves both ways.
`liven check` notes a cage whose chart strays more than 30% from its
cage's lengths (`chart: <id> strays …`), since a weave or a mark laid on
it is drawn wider or narrower than written where it strays; give it more
seams or pin its points. It is a note and never a refusal. The fixture
under `Tests/LivenKitTests/Fixtures/cage-denim/` is an open sleeve of 60
points cut down its back by one seam, a barrel whose chart strays 21%,
wearing a twill denim laid on its surface, with a mark on its front and a
post grown from its side, at rest and swelling.

**Routes.** A route is a path a use of a member in depth rides by one
number. `kind = "route"` is drawn nowhere: `through`, two or more points of
three numbers, in the world (x right, y up, z toward the viewer, px, the
frame on z = 0) for a movie's, or in its member's space for a set's, each
inner corner rounded into an arc by `radius` px. A use writes `route` with
the route's `id` and `travel`, px along it from its first point, which acts,
states, gos and `frame.travel` move as they move `depth`; it stands at the
route's point at `travel`, headed along it, turned about y, the heading read
`ahead` px further on (0 by default). `at` and `depth` beside `route` are
refused. A member's formulas read `travel`, the use's own this frame, and
`route_at(d)` and `route_heading(d)`, its route's point in depth and heading
(degrees about y, 0 toward +z) at `d` px, or `route_at('<id>', d)` and
`route_heading('<id>', d)` for a route by name, so footsteps are worked out
from the travel and planted by a reach. `still --guides` draws a route as a
course with a tick every 100 px.

```toml
[[shape]]
id = "path"
kind = "route"
through = [[-400, 0, -600], [0, 0, -200], [300, 0, -500]]
radius = 120

[[shape]]
cast-member = "walker"
id = "w"
route = "path"
travel = 0
move = { at = 1, dur = 4, travel = 900 }
```

**Turns and transforms.** Bingo holds a turn and a transform as values beside
a point in depth. `turning([x, y, z])` is a turn written as a part's `turn`
is, and `turning(axis, a)` one of `a` degrees about the point in depth
`axis`; `transform(at, r)` moves to `at` after the turn `r`. `*` composes
two turns or two transforms, `x * y` doing `y` first; `turned(r, p)` turns a
point in depth or composes a turn, `moved(m, p)` carries a point in depth by
a transform, and `inverse(x)` undoes either. They take no other arithmetic
and are not compared; a turn lands on a `turn` key as its three degrees, and
a transform lands on no key. Four readers read a joint of a use in depth by
its part's name in quotes, the member's own part in a member and
`'<use>/<part>'` in a movie: `joint('p')`, its place in the world;
`joint_seen('p')`, where the camera draws it, in the space `at` answers in
for the reader, and `joint_seen('p', q)` the point in depth `q` of the
part's space drawn the same way, which is how a flat shape is pinned to a
place on a figure; `joint_turn('p')`, its turn in the world; and
`joint_frame('p')`, its transform in the world. Each reads the whole
skeleton of its use, so a part of a use or a reach of it that reads its own
use is refused as a loop. `at` and `size` of a form, a mesh or a mark on one
are refused when the movie is read: each is drawn as its skeleton stands in
depth, through the camera, and has no flat place or size that is where it is
drawn, so read where its part is seen with `joint_seen`.

**Its shadow.** `floor` on a use of a member in depth names the shape it
stands on, as it does on any thing, and draws its true shadow there in
place of the ellipse a flat thing gets. Each form is laid along the light
onto the floor's plane, a limb keeping its widths, a ball the ellipse a
sphere's shadow is and a block the hull of its eight corners laid down, and
each mesh is the mesh itself slid onto the floor; all of it is filled in
the floor's shade, cut to the floor's outline and drawn on the floor's
plane, after the floor and before anything standing on it. Where two
shadows overlap they darken once. The light keeps its way across the floor
but casts from no lower than 30° over it, so no shadow is longer than
about 1.7 times its thing is tall; a light higher than that is honored
exactly. One key covers every form and mesh of the use, the locks grown
from its meshes and what it holds. The same key lays a contact patch under the true shadow: each form and mesh whose lowest point stands within 4 px of the floor lays what of it stands in its lowest 0.15 of its height, cast straight down and painted a tone deeper than the shadow, so the patch lies directly under what touches the floor and cannot leave it. A car's wheels lay four patches and its body none; a walker's planted foot lays one and its lifted foot none, so the patch comes and goes with the step. Where patch and shadow overlap the floor darkens once, in the patch's tone. The shadow asks nothing of the camera,
so once the use and its floor have stopped it is worked out once and kept,
however the camera moves. A flat thing, a billboard among them, keeps its
ellipse.

`Tests/LivenKitTests/Fixtures/skeleton/` holds a figure written this way,
walking a route on the box set under a camera, with its legs reaching for
footsteps it works out from its travel.

**A person's face.** A person of the cast draws no eyes, lids, brows or mouth
of its own. It wears a face: its style's face set draws each part in a few
named states, and a movie says which, by name. Three keys on a sprite set it,
each optional:

```toml
[[shape]]
cast-member = "king"
id = "croesus"
expression = "smug"                       # every part at once, from the style's set
face = { brow-left = "raised", mouth = { to = "smile", amount = 0.4 }, gaze = [1, 0] }
head = { tilt = -6 }

[[go]]
use = "croesus"
expression = "worried"                    # the face changes; the pose does not
at = 4.2
dur = 0.5

[[go]]
use = "croesus"
face = { lid-right = "shut" }             # one part changes; the rest of the face stays
at = 6
```

- `expression = "<name>"` is a whole named face: an expression of the movie's
  own (below), else of the sprite's set. It sets every part, a part it does not
  name at its neutral and the eyes straight ahead. `rest` is the person's own
  resting face, which a sprite with no `expression` wears.
- `face = { … }` then changes the parts it names, over the expression. Its
  keys are `eyes`, `gaze`, `lids`, `lid-left`, `lid-right`, `brows`,
  `brow-left`, `brow-right` and `mouth`. `gaze` is `[x, y]`, the way the eyes
  look: `[0, 0]` is straight ahead, and its length, held to 1, is how far they
  go. Every other value is a state's name, or `{ to = "<state>", amount = <0
  to 1> }` for part of the way from the part's neutral to it. `lids` and
  `brows` set both sides, and a side's own key in the same table wins over
  them, whatever the order.
- `head = { tilt = <degrees>, by = [dx, dy] }` turns and shifts the head,
  added to whatever its pose gives it; either key may be left out. `by` is in
  the member's own px, so it scales with the sprite.

The built-in set, `neomod`'s, and the Tooled preset's name the same states and the
same expressions, so a movie that changes its style keeps its faces:

| Part | States, the neutral first |
|---|---|
| eyes | `open`, `narrow`, `wide` |
| lids | `open`, `half`, `shut`, `happy` (the eye closed in a smile) |
| brows | `level`, `raised`, `knit`, `sad`, `cocked` |
| mouth | `flat`, `smile`, `smirk`, `wry`, `frown`, `wavy`, `grin`, `open`, `wail`, `pucker`, `grit` |

The expressions are `adore`, `angry`, `anguish`, `asleep`, `beam`, `blank`,
`confounded`, `confused`, `eyeroll`, `fear`, `furious`, `grimace`, `grin`,
`happy`, `huff`, `kiss`, `laugh`, `neutral`, `pensive`, `pleading`, `queasy`,
`relieved`, `sad`, `shocked`, `sigh`, `skeptical`, `smile`, `smooch`, `smug`,
`stunned`, `surprised`, `tired`, `unamused`, `weary`, `wicked`, `wink`,
`woozy`, `worried`, `yawn`, `yum` and `zany`, and `rest`. `liven check
<member>` prints what a member wears on a line after its rig: `face: eyes
narrow, open, wide; lids half, happy, open, shut; brows …; mouth …;
expressions adore, angry, …`.

A face changes in time by a `[[go]]` with `use` ("States"), which takes
`expression`, `face` and `head` beside `at`, `dur`, `ease` and `stagger`, and
needs `to` only when it gives none of the three. `expression` on a go replaces
the whole face, and `face` beside it changes what it names; `face` alone
changes only the parts it names and leaves the rest as the last go left them.
`head` on a go replaces the head's setting, and a go without it leaves the
head as it was. Each part whose picture changes moves from where it stood, in
the set's order, the brows first in the built-in sets, then the lids, the eyes
and the mouth, `stagger` apart, so the brows can lift before the mouth opens.
A go may carry a pose's `to` and an expression together. A pose never changes
a face and an expression never moves a body: say both where both are meant. A
gesture plays over any face, so `blink` shuts the lids from whatever they are
set to and gives them back.

A movie names expressions of its own at its top, each a table of the keys
`face` holds, which a sprite or a go names as it names one of the set's. A
movie's own wins over the set's of the same name, a referred file's is read
as its templates are, and none may be named `rest`:

```toml
[expression.doubtful]
brow-left = "raised"
brow-right = "knit"
lids = { to = "half", amount = 0.6 }
mouth = "wry"
gaze = [-0.6, 0.2]
```

A member says where its face sits with `[face]`, and the set draws the parts
there, in the member's own line and scale:

```toml
[face]
set = "neomod"      # optional: the style folder whose set it wears; the movie's style's when not given
at = [0, -76]       # the point between the eyes, in the member's own space
scale = 1           # optional: the set's px to the member's
in = "head"         # optional: the part it is in; `head` where the member has one
after = "hair"      # optional: the shape `id` it is drawn just after, or `before`; after the last shape with neither
skin = "$skin"      # optional: the paint the set's `$skin` takes
flip = false        # optional: the whole face mirrored left to right
lacks = ["mouth"]   # optional: parts of `eyes`, `lids`, `brows`, `mouth` the member does not wear

[face.own]          # optional: this person's own resting features, where they are not the set's
brow-left = "M 101 108 L 115 107 L 115 104 L 101 105 Z"

[face.paint]        # optional: a paint laid over the set's, by part
brows = "cream"
```

`after` and `before` take one shape's `id` for the whole face, or a table by
part, as `after = { eyes = "hair", brows = "spectacles" }`, where the member
draws a shape between two features. `[face.own]` gives any of `lid-left`,
`lid-right`, `brow-left`, `brow-right` and `mouth` as an outline in the set's
space, which is the person's resting state of that part, listed among its
states as `own`; a part the member `lacks` is refused in a `face` and passed
over in an expression. A member with `[face]` may not name a part, a slot or a
shape `eyes`, `eye-left`, `eye-right`, `lid-left`, `lid-right`, `brow-left`,
`brow-right`, `mouth`, `lids` or `brows`, which are the face's things; a
gesture may name any of them, `lids` and `brows` reaching both sides, and a
pose may not. On a member whose face is flipped, `lid-left` and `brow-left`
are the ones drawn on the screen's right, since the sides flip with the face.

A face set is the file `face-set.toml` in a style folder ("Style folders"),
written in a box of 240 × 240 with the point between the eyes at its center:
`[eye]`, `[lid]`, `[brow]` and `[mouth]` hold each part's paint and the name
of its `neutral` state; `[eyes.<state>]` holds a `scale`, and `[lid.<state>]`,
`[brow.<state>]` and `[mouth.<state>]` a `d`, the left side's, the right its
mirror unless the state gives `d-right`, with a lid's `eye` the opacity of
the eye under it; `[expression.<name>]` holds the keys `face` holds, and
`rest` is required; `reach` is how far a gaze of length 1 carries the eyes, and
`order` the order a go moves the parts in. A state is blended from its
neutral, so every state of a part is written in its neutral's commands with
its points in the same order; one with another count of segments is noted by
`liven check` and still loads. A style folder with no set of its own takes
the first of the fallback chain's.

A name that is no expression or no state is refused with the names there are;
so are an amount outside 0 to 1, a `gaze` that is not two numbers, a key that
is not one of the nine and a `head` key other than `tilt` and `by`.
`expression`, `face` or `head` on a sprite whose member has no `[face]` is
refused, naming the member. A face thing under a clock that repeats, holds, runs
backward or is a formula, which a go would move, is refused as a pose's thing
is; in a shot, whose clock runs once, a go changes a face as anywhere. A sprite drawn in a smaller form rests: a
small form draws its resting face itself, and `liven check` notes each
expression, face and head asked of it, which is not shown.

`liven still <member> --expression <name>` draws a member alone in an
expression, and `liven sheet --faces` a whole set ("The cast seen together").
`Examples/expressions.liven` is two people in `neomod`: one goes from rest to
`surprised` with her brows leading, to `smug` with her head tilted and to an
expression of the movie's own, and one waves with a smile in one go and winks
by one lid.

Cast members are looked for in `props/` beside the movie file, or in the folder
given as `--props <dir>` (`props:` to `loadDrawing`), then among the
style's cast and then the built-in cast members ("Style folders"); the first of the
name wins, so a `props/clock.toml` beside the movie stands in for the
built-in `clock`.

**The built-in cast members.** Liven carries a cast of its own: the
cast members' files in the `props/` of the carried style folder `neomod/`
(`Sources/LivenKit/Styles/neomod/props/`), found by style as any style's
cast is, the fallback chain's one folder, drawn in the Neomod
manner (`docs/neomod.md`). The Tooled preset carries the same names drawn in
the Tooled manner ("The built-in cast's contract", below):
everyday things, people in five pairs of a man and a woman and five drawn as
neither, one at each age, each wearing one color through its clothes' param and
taking its skin through a `skin` param, members built from them and hands in
the same skin, animals, plants, tech, devices, hardware, the interface, the
things of a conversation, of making, of ideas and of a home, and glyphs, each
glyph taking its paint through a `paint` param. `liven sheet` draws them
together, or those of one `--category`, and `ls` on a cast's `props/` names
them. A movie uses one as it uses any cast member, `cast-member = "clock"`, with no
file beside it; `liven check clock`, `still` and `render` draw one standing
alone by its bare name where no file has that name. Each has its full form
at its `height`, which is the one form a member must have; a `[form.small]`
with `under = 80`, drawn at 48 and serving every height under 80, where the
full form fails shrunk to 48 px; and, in the members drawn before the rule
of two forms was settled, a `[form.mark]` for 24, kept in the file and no
longer required ("A cast member's sizes"; each manner's "Sizes" says which
members need a small form). The glyphs are the examples a new sign or emoji
is made from.

A thing drawn in Neomod's colors draws in any style: a built-in member, a
cast member of your own, a copy of a built-in you have changed, or a shape in the
movie. Neomod's roles, its enamels, caps, lights, shades and shines and its
`letter`, `cream` and `ink`, stand under every style's
palette, beside the style's own rather than in it: a role the style lacks is
read from Neomod's, and a role the style does define wins. On a light ground
the borrowed `letter` is Neomod's `line` and `edge` its `cream`. Under
Neomod's come the roles of Tooled's palette that Neomod lacks (`hide`,
`line`, `edge`, `cobalt`, `barn`, `sun`, `leaf`, `peony`, `walnut`, `coal`,
`Style.formerRoles`), so a member drawn in the Tooled manner before it was
retired still loads in any look. They have one value on any ground, so
on a dark ground a dark one such as `hood` sinks into it. Neomod's three skin roles, `skin`,
`skin-gray` and `skin-yellow`, are among those laid under, so a person drawn
in any manner loads in any look; a style's own wins. A color neither the style nor those
palettes have is refused as ever.

**A member's name.** A cast member may carry a top-level `label`, the word it is
known by (the built-ins carry theirs, `label = "clock"`), and a
use asks for it with `label = true`: the word is drawn in capitals, tracked
wide, in the style's face and its `letter` color, centered under the lowest
point the cast member's shapes reach at rest: a path's lowest point, a line's lower
end and any other shape's box, each as its `tilt` turns it. It is 19 px tall at a sprite 240 px tall and
up, 10 px at 96, read linearly between, and left out below 96, where it
could not be read. That is the rule a style draws by when it writes no
`[label]` table, and a style's table changes it ("Style folders"). A sprite
that does not ask draws no name; a cast member with no
`label` has none to draw, and `label = true` on it is refused.

A `picture` in a cast member names its file from the cast member's own folder, not the
movie's: `path = "art/badge.png"` in `props/badge.toml` is
`props/art/badge.png`. So a cast member and its pictures are copied together and
draw the same in every movie that uses them. An absolute path is itself.

A picture is any image file ImageIO reads (PNG, JPEG, HEIC and the rest),
drawn as it is. The app keeps a movie's pictures in `pictures/` beside it,
each a member of its Cast by its file's name without the extension, and a
picture's note in `<name>.toml` beside the image, holding `about` alone:
`pictures/lake.png` and `pictures/lake.toml` with `about = "the team at the
lake"`. The engine reads neither the folder nor the note; a sprite is a
`picture` shape whose `path` names the file, `path = "pictures/lake.png"`.

A cast member can be drawn standing alone, which is how an editor shows one:
`loadDrawing(castMember:)` gives the movie that holds one sprite of it, with every
shape at its address in the member's file (`shape[0]` onward) in the layout and
the schedule, and the layout's `origin` saying where the cast member's origin
stands in the frame. Given a movie that uses the cast member, it is drawn in that
movie's style, size and markers with that sprite's `with`, at the center of the
frame, for the movie's `end`. Given none, it is drawn with its params'
defaults in the built-in look, on a frame fitted to its shapes at rest, or in
the pose it is drawn in, so a lid a pose lifts is drawn whole. A member in depth
is fitted to what it draws: each form's outline as the frame sees it with no
camera, and each mesh's box, its bounds' corners as the frame sees them. A
member in depth whose formulas read `travel`, `route_at` or `route_heading`
rides a route, so alone it is drawn standing at the start of one, a straight
route from its place toward the viewer at `travel` 0, which it faces. A
sprite's `clock` comes with it, as its `with` does, so beside a movie the cast member
plays on its sprite's clock; alone, on the frame's. A
time that names a marker nothing supplies reads as 0 there, where a movie
would refuse it, and the drawing's `env.missingBeats` lists it.

The command draws a cast member's file the same way. `liven check`, `still` and
`render` given a cast member's file (a `.toml` in a folder named `props`, or one
with `[params]`) draw one sprite of it alone, in the built-in look unless
`--style` names another. `--size <px>` is the sprite's `size`, and `--with
<name>=<value>`, given once a param, sets its `with`: a value that reads as
a number is one, `true` and `false` are a flag, and anything else is a
word. `--expression <name>` is the sprite's `expression`, for a member with a
face. `--jaunt <n>`, 0 to 2, is the sprite's own `jaunt`, so its gestures
play at that setting rather than its style's. A cast member takes its values only by `--with` and its members' folder is its
own, so `--bind`, `--data`, `--words` and `--props` are refused for one, as
are `--state` and `--still`, which a cast member has none of; `--size`,
`--with`, `--expression` and `--jaunt` are refused for a movie.

```bash
swift run liven check Examples/props/phone.toml
swift run liven still Examples/props/phone.toml --out /tmp/phone.png --at 1.1 --with water=orange
swift run liven check props/lock.toml --size 96 --style styles/tooled.toml   # a style with an `edge` role
swift run liven still adult --style neomod --expression worried --out /tmp/worried.png
```

#### A cast member's sizes

A cast member drawn small should not be its large drawing shrunk: its lines go
hairline-thin and its details turn to noise. A cast member says how it is drawn by
size with four keys of its own. `height` is the height in its own pixels
its full drawing is made at: the pixels of its own space that a sprite's
`size` stands for. `drawn` is the height a sprite that gives no `size` is drawn
at, where that is not `height` itself: a cast member written 450 px tall with
`drawn = 240` stands 240 tall wherever a sprite does not say, a sprite's `scale`
multiplying that. Every member of the built-in cast, in every style, is
written for one box, 240 px tall and drawn at 240, so a member is the same
size in a movie whatever style draws it, and stands in the same proportion
to the others: a kid shorter than an adult, a dog smaller still.
`lines = "scale"` makes its lines follow the
sprite's scale (the default, `"frame"`, keeps every line the width it is
written, whatever the scale). And each `[form.<name>]` is a smaller drawing
of the same thing, its own `height` and the height a sprite is `under` when it
takes the form, with its own `[[form.<name>.shape]]`; its templates, params
and `bingo` are the file's. A shape of any form may carry `shed_below`, the
height a sprite is under when the shape is left out.

```toml
# props/lock.toml
about = "a lock"
height = 240              # the full form's design height, in the cast member's px
lines = "scale"           # its lines follow the use's scale (the default is "frame")

[[shape]]                 # the full form: the body, drawn with an outline and the light edge
id = "body"
kind = "rect"
color = "blue"
stroke = "ink"
stroke_width = "line"
edge = true
radius = 20
at = [0, 40]
size = [200, 160]

[[shape]]                 # the shackle
kind = "arc"
angles = [-90, 90]
stroke = "ink"
stroke_width = "line"
at = [0, -40]
size = [120, 160]

[[shape]]                 # the keyhole, a detail a small use leaves out
kind = "disc"
color = "ink"
shed_below = 160
at = [0, 30]
size = [24, 24]

[form.small]
height = 48               # this form's design height
under = 80                # chosen for a use under 80 px tall

[[form.small.shape]]
kind = "rect"
color = "blue"
stroke = "ink"
stroke_width = "line"
radius = 5
at = [0, 8]
size = [40, 32]

[form.mark]
height = 24
under = 32

[[form.mark.shape]]
kind = "rect"
color = "blue"
radius = 3
at = [0, 4]
size = [20, 16]
```

A sprite asks for its height with `size`, a number of pixels:

```toml
size = [800, 400]

[style.palette]
edge = "#fff4d6"           # the light edge's color: a role `edge = true` needs

[[shape]]
cast-member = "lock"
at = [200, 200]
size = 240                # the full form, at its design height

[[shape]]
cast-member = "lock"
at = [500, 200]
size = 96                 # the full form at 0.4, its keyhole shed, its lines 4 px

[[shape]]
cast-member = "lock"
at = [700, 200]
size = 48                 # the small form, at its own height
```

The sprite's height is its `size`; with none, a cast member that states `drawn` is
that tall, times a sprite's `scale`, and a cast member that states `height` alone and
a sprite with a one-number `scale` is `height × scale` tall. A sprite inside a
group is drawn at that height times the group's `scale` as the file writes
it, and so on up through every group it is in (a two-number scale counts as
the one scale of the same area; a group's `fit` and a scale its acts reach
count as 1), and that height in the frame is the one that chooses the form,
sheds by `shed_below` and sizes a name. The form drawn is
the one with the smallest `under` above that height, or the full form where
none is; the sprite's scale is then its height over the form's `height` (a
`scale` chooses a smaller form by the full form's height, and is turned into
the form's). A sprite with no height known (a `fit`, or a cast member with no
`height`) is drawn in its full form with nothing shed. A `size` beside
`scale` or `fit`, or on a cast member with no `height`, is refused, as is a kept
shape whose `clip`, `trace`, `of` or move's `along` names one `shed_below`
left out. Standing alone with a size, a form's shapes are at their
addresses in its table, `form.small.shape[0]` onward.

The lines follow the style's `[drawing]` ("A style"). In a cast member with
`lines = "scale"` and a `height`, a shape drawn at height `H` has the
line, edge and edge offset the style gives at `H`, and never thinner than
its own scaled down; in one with no `height` its lines are simply scaled.
A cast member taller than the style's `[drawing]` height (240 built in) is the
one exception, for its line: drawn smaller than it is made, its line is
floored as a 240 px thing at the same scale would be, in the proportion
240 is of its own height. A person 416 px tall keeps lines as fine for its
height as it is drawn with, so at 96 px its head, 30 px across, is not
blocked up by the line a thing 96 px tall would take.
With the built-in values, a shape with `stroke_width = "line"` and
`edge = true` in the lock above is drawn:

| Use `size` | Form | Scale | Line | Edge width | Edge offset | Edge tone |
|---|---|---|---|---|---|---|
| 240 | full | 1 | 6 | 4 | [3, 3.5] | 1 |
| 96 | full | 0.4 | 4 | 2.5 | [2, 2.5] | 0.85 |
| 48 | small | 1 | 1.5 | 1 | [0.75, 1] | 0.7 |
| 24 | mark | 1 | 1 | 0.75 | [0.5, 0.75] | 0.6 |

A `dash`, a `core_width` and a rect's `radius` follow the scale with the
line. In a cast member with `lines = "frame"`, the default, every line is drawn at
the width it is written; its light edge takes the style's edge at the
cast member's height where it states one.

In the app a cast member is made, kept and edited without writing its file by
hand: "Save Selection as Cast Member…" writes one from shapes of a movie, the
library folder's `props/` keeps the ones worth using again, a cast member dragged
into a movie is copied to `props/` beside it and used there, and a cast member
opens in a window of its own, where its shapes and its params are edited as
a movie's are. "The app" below says each. A file is taken for a cast member there
when it has `[params]` or stands in a folder named `props`.

**Rigging a member.** A member is rigged in its file once, and every sprite
of it is moved by name: its parts (`[group.<name>]`, each at its `joint`), its
poses, its gestures and its slots, the four sections above. `liven check` on a
cast member's file prints its rig on one line after its summary, a gait with its stride, as `rig: parts flap;
poses open; gestures take; slots inside (200 × 140)`, so a movie's writer reads
what a member offers without opening it. The names are standard by the kind of
thing a member is, so a movie written for one person works for another, and for
the same member drawn in another manner:

| Kind | Parts | Slots and sockets | Poses | Gestures |
|---|---|---|---|---|
| Person | `head`, `eyes`, and by its face ("A person's face") `eye-left`, `eye-right`, `lid-left`, `lid-right`, `brow-left`, `brow-right` and `mouth`, `arm-left`, `forearm-left`, `arm-right`, `forearm-right`, `leg-left`, `shin-left`, `foot-left`, `leg-right`, `shin-right`, `foot-right` | sockets `hand-left`, `hand-right` | `rest`, `wave`, `hips` | `blink`, `nod`, `wave`, `walk` |
| Device | `base`, `keys`, `lid`, `case`, `back` | slot `screen` | `rest` (open), `closed` | `type` |
| Container | `back`, `tab`, `flap` | slot `inside`, between the back and the flap | `rest` (shut), `open` | `take` |
| Sign | `board`, `mark`, `stand` | slot `face`, on the board | `rest`, `lit` | `pulse`, `shake` |
| Animal | `body` (holding every other part), `head`, `eyes`, `lids`, `mouth` (a bird's lower beak), `ears`, `tail`, `wing` (the near wing), `wing-far`, `leg-near`, `leg-far` (two legs in profile), `leg-front-near`, `leg-front-far`, `leg-back-near`, `leg-back-far` (four), and a `shin-` for each leg (`shin-near`, `shin-front-near`) | — | `rest`, `alert` (head up, tail up); a bird's `perch` (its `rest`) and `flight`; a butterfly's `closed` | `blink`, `nod`, `wag` (the tail), `flap` (the wing), and its gait: `walk`, `gallop`, `hop`, `leap`, `swim` or `slither`; a bird's `fly`, `take-off`, `land` and `sing` |
| Plant | `stem` (a tree's trunk is its stem), `crown`, `branch`, `leaf`, `bloom`, `fruit`, `root`, each numbered where a member has several (`leaf-1`, `branch-2`) | socket `perch`, on a branch a bird stands on | `rest`; a tree's `bare`, `autumn` and `blossom`; a flower's `bud` and `wilt`; a leaf's `autumn` | `sway` (wind, a seamless cycle running up the plant), `grow` (it sinks into its foot and comes up from it: the stem, then the branches, then the leaves and the head; a sprite that appears at the gesture's low point, half its stem's `dur` in, comes up from nothing, as the tree of `Examples/flora.liven` does); a tree's `shed` |

A person's eyes, lids, brows and mouth are its face's, drawn by its style's
face set where the member's `[face]` puts them ("A person's face"): a gesture
names them, as `blink` names `lids`, a pose does not, and a movie sets them
with `expression` and `face`.

A limb bends wherever a real one does, each part inside the one above it. A
person's arm is `arm-left` at the shoulder, `forearm-left` at the elbow and
`hand-left` at the wrist; its leg is `leg-left` at the hip, `shin-left` at the
knee and `foot-left` at the ankle, which holds the shoe. An animal's leg is
its `leg-` at the hip and its `shin-` at the joint mid-leg, which holds the
paw or the toes. `walk` is one stride: each leg goes back planted, its foot
kept level, and comes forward with its knee bent, the other leg half a stride
behind. A person steps toward the right and an animal the way it faces. An
animal's walk sweeps a planted leg back at an even pace, its shin turned back
against it so the foot stays flat, lowers its `body` a little as the legs
spread so the foot stays on the ground, and states its `stride`.

An animal moves by its own gait, and each one that carries it states its
`stride`, worked out from the limb that makes it, so a movie that carries the
sprite `stride` every `span` keeps its planted feet still. Four legs step in
their real order: the dog's, the cat's and the turtle's in diagonal pairs, the
horse's walk four beats a quarter apart. A foot that is down for more or less
than half the stride, as in the horse's `gallop`, takes a leg tilt that is a
triangle, rising evenly while the foot is down and falling back quicker while
it swings, written as `swing` accents with counts 1 to 6 whose sizes are its
harmonics; its `stride` is twice the leg's reach over the share of the stride
its foot is down. A gait uneven by nature, the wallaby's and the rabbit's
`hop` and the frog's `leap`, gathers, pushes and lands, and gives `body` a
horizontal `by` against the even carry, so the feet stand still while they
are down and are thrown forward in the air. A `swim` runs a wave down the body
to the tail with the fins working, or paddles its feet under it, a stroke
carrying the body as far as a foot pushes back. The snake's `slither` runs
humps down its rounds, each a part of its own, `segment-1` behind the head to
`segment-20` at the tail, its `stride` the speed the humps travel back so each
stands still on the ground. The butterfly is no bird: `fly` beats its wings,
`wing` and `wing-far`, through edge-on by a two-number `scale`, the body rising
with each downstroke, and `closed` presses them together over its back; it has
no `take-off` or `land`. A play of a gait is one cycle, so a movie plays it
with `count` while a move carries the sprite, as `Examples/animals.liven` does.

A bird flies, perches and sings. `body` holds every other part, so a gesture
lifts the whole bird. It has two wings, `wing` the near one and `wing-far`
behind the body, each one piece that turns at the shoulder, its outline folded
along the back at `rest` and spread long and fingered in `flight`, the two
drawn along one line from the shoulder so a go between them only lengthens and
widens the wing as it turns. `perch` is the bird standing, its `rest` restated;
`flight` lays the body along its line of travel and lifts it, spreads the
wings back and up and tucks the legs under the tail. `fly` is one wingbeat,
played in `flight` with `count`: the wings row from up to back and down, the
far one a little behind, and the body rises on the downstroke. A bird gets
from one to the other by a `[[go]]` to `flight` with `take-off` played as it
starts, a crouch and a push and a first beat, and back by a go to `perch` with
`land`, the wings thrown up to brake and the legs reaching forward. Its beak
is two halves, the lower its `mouth`, hinged at the gape, so a pose or a
gesture opens it to speech, and `sing` lifts the head and opens the beak in the
bird's own call.

`rest` is every member's picture as written. A member need not have every
part of its kind's list, but a part it has takes its name from the list; a
brow, a lid or a mouth that a pose morphs by `d` may be a shape's `id` rather
than a part. Nothing in the engine holds a member to the names: they are the
cast's convention, and each manner's rules for drawing a rigged member are in
its own text (`docs/neomod.md`, and the Tooled preset's `Presets/tooled/docs/tooled.md`).

A part that no kind's list names takes a plain word for the thing it is: a
clock's `hour` and `minute`, a lock's `shackle`, a robot's `antenna`, a code
window's `cursor`, a sign's or a screen's `content`. A built-in member's own
words are in its rig ("The built-in cast's rigs", below), so a movie's writer
need not guess them.

**The built-in cast's contract.** The built-in cast is drawn in more than one
manner, and a movie switched from one style to another draws each member in
the other's drawing. So two members of one name in two styles carry the same
`label`, the same param names, the same part names (sockets among them), the
same slot names, the same pose names and the same gesture names: the names a
`with`, an `in`, a `[[go]]` with `use` and a `play` reach, which the engine
refuses when a member lacks one. What a pose does and what a gesture moves are
each drawing's own, as are its shapes' `id`s, the box of each slot and a
param's default color. A movie that passes a shared role (`red`, `blue`,
`green`, `yellow`, `pink`, `amber`, `orange`, `teal`, `violet`) to a color
param reads in every look.

**A stand-in.** A member whose slot is mostly what it is for, a document's
`face` or a screen, draws a stand-in in it so it reads as what it is alone:
its full form's shapes in a part named `content`, each with `opacity =
"$stand_in"`, and a number param `stand_in`, 1 by default. A movie that fills
the slot writes `with = { stand_in = 0 }`. A sprite drawn in a smaller form draws
a slot's content at `opacity = 0`, so the small and mark forms keep their
stand-in whatever `stand_in` says.


**The built-in cast's rigs.** A built-in member's rig is what `liven check
<name>` prints as its `rig:` line: its parts, sockets and its own words among
them, its slots, its poses and gestures beside `rest`, and its gaits. It is
held as the member's contract, `Tests/LivenKitTests/Fixtures/cast/<name>.toml`,
which gives the member's kind from the table of kinds above and only what it
adds to or changes in the names its kind fills in, and which the member is held
to in every style. What each part draws is said in the member's own file, its
`about` and its comments. Every member's `label` is its file's name.

The rigs hold in `neomod` too, for every built-in name, so a movie that rigs a
member plays the same in both styles.

A person's `skin` param names the role its face, ears, neck, hands and any bare
limb are painted, `skin` by default. Every style offers two tones and no other,
`skin-gray` and `skin-yellow`, its own values or Neomod's beneath it, and `skin` is the
one a person takes unless a sprite says otherwise: the gray in `neomod`, the
yellow in the Tooled preset's `tooled`. A sprite asks for the other by name, as
`with = { skin = "skin-gray" }`, and a movie changes all its people at once by
setting `skin` in its `[style]` overrides. No person has a flesh color.

A gesture moves a part and brings it back, so a gear
that keeps turning is turned by the movie, which reaches its part as
`<use>/wheel`.

A person whose `rest` already has its hands on its hips answers to `hips` all
the same, restating rest, so a go to it from `wave` lands where it stood. A
gesture is accents on the member's parts and shape `id`s; a slot takes none,
so what a movie puts in a slot stays where the movie put it while the member
plays a gesture.

A socket is a part at the point a member holds something by, `hand-left` or
`hand-right` at the palm, so it turns with the forearm it is in; a movie holds
a thing there by `frame = { at = "= at('kid-a/hand-right')" }`, or by putting
it `in` the part. `Examples/rig.liven` is two rigged kids in different poses,
one nodding with a lolly at its right hand's socket and one walking, and a
folder that opens with a document in its inside, from `props/rig-kid.toml` and
`props/rig-folder.toml`.

#### Sets

A set is a cast member a movie stands things in and sees through a camera: a
room, a street, a stage. Beside its shapes and parts it names the places a
sprite stands, the views a camera takes and, where it wants one, a haze:

```toml
[mark.door]                    # a place a sprite stands, in the member's space: x right, y up, z toward the viewer
at = [-300, 0, -900]

[view.wide]                    # a camera's keys, in the same space
at = [0, 420, 1600]
look = [0, 380, -400]
lens = 35

[haze]                         # optional: far things take the sky
from = 800                     # distance from the camera at which it starts, in the member's units
to = 4000                      # distance at which it is `most`; more than `from`
most = 0.5                     # 0 to 1; 0.5 when left out
```

A mark's and a view's points are written in the member's own space about its
origin, with y up and z toward the viewer, as every point in depth is, while
its flat drawing keeps y down. The sprite carries them into the world: a
point `[x, y, z]` stands at the sprite's resting `at`, moved by `x` and `−y`
times its scale through its tilt and flip, and by `z` times its scale toward
the viewer, then through the sprite's own `depth` and `plane`. A mark takes
`at` alone; a view takes a camera's `at`, `look`, `lens`, `roll` and `kind`,
`at` and `look` required, and no `move`, `frame` or `view`. A `$param` in any
of them is filled as the member's other values are.

**Standing on a mark.** `on = "<sprite>.<mark>"` on a top-level shape, group
or use places it on the mark, as `on` places a thing on a part: its `at` and
`depth` are set from the mark when the movie is read, with the set at rest,
and an `at` beside it is an offset on the picture plane, so `at = [0, -150]`
stands a figure 150 above the mark. In a `move`, `on` stands for `to` and
`depth`, and `to` beside it is the offset: a walk from one mark to another is
a move with `on`. A mark that is not the member's is refused, naming the
marks there are. A thing in a shot may say `on` too, naming one of the shot's
own sprites unscoped, as a shot's things name one another; it is the one form
of `on` a shot's thing takes, and a part of a shape stays refused there.

**Seeing through a view.** A camera's `view`, a camera move's `view` and a
go's `view` name `"<sprite>.<view>"`, and a view that is not the member's is
refused, naming the views there are.

**Haze.** `[haze]` gives every thing in the shot its sprite stands in, or in
a movie with no shots every thing, a `distance` ("Far things: distance",
below) by how far it rests from where the camera rests: none nearer than
`from`, `most` at `to` and beyond, and between them in proportion, each
measured in the member's units times the sprite's scale. It is worked out
once, when the movie is read, so a push toward a far wall does not clear its
haze. A written `distance` on a thing or above it wins. `[haze]` needs a
camera and a light where its sprite stands, and two sets that ask for haze in
one shot are refused.

**Its light.** A set may state the light it is seen under, a `[light]`
table with a movie's keys but its lamps: `sky`, `from`, `amount`, `shine`
and `soft`, each a value, a formula and a `$param` refused. Its `from` is in
the member's space with y up, as its marks are, and is turned by its
sprite's written `tilt`. A movie whose `[camera] view` names a view of the
set takes the set's light under its own, so a key the movie's `[light]` or
a shot's writes wins and a key it does not write is the set's. Where the
movie writes no `[light]` at all, the set's makes it a scene only if it
states a `sky`. In a movie with shots each shot takes the light of the set
it holds under the view's sprite name, beneath the movie's `[light]` and
the shot's own, so two shots that stand different rooms under one camera
are each lit by their own. A shot's own `[camera] view` and a go to a view
take no light, and a movie that names no view of a set takes nothing.
Drawn by itself, a set stands under the manner's fixed light with its own
keys laid over it. `Examples/props/room.toml` states one, high, from the
left and a little from behind, `from = [-0.3, 0.9, -0.2]`, so a shadow is
short and falls toward the camera from its thing's foot.

`liven check` on a member with marks or views prints a `set:` line after
`rig:` and `face:`, as `set: marks back, front, middle; views wide, close;
haze`. Drawn alone by `liven check`, `still` or `render`, and in the Cast's
picture, a set is seen through its first view, or the one `--view` names, and
a set with haze stands under a light of its own.

`Examples/props/room.toml` is a box set: a back wall, two side walls, a
ruled ceiling and a floor, each a part with its `plane` and `depth`, open at
the picture plane, with three marks, two views and a haze.
`Examples/box-set.liven` stands a figure of the built-in cast on its middle
mark as a billboard, with her contact shadow on the room's floor and a held
label over her.

### Clocks: a group's own time

A group or a sprite may carry `clock`, a time of its own for everything
inside it. Everything inside runs on the clock: every act's times, every
`frame` formula's `t`, and a shape's own motion. The group's own acts, its
place and what is outside it stay on the time the group stands in. So a cast member
is written from 0 and placed with one key:

```toml
[[shape]]
cast-member = "firework"
at = [340, 620]
with = { color = "pink" }
clock = { start = 0.9 }        # the member's 0 is the movie's 0.9
```

The clock takes five keys, every one optional:

| Key | Is |
|---|---|
| `start` | the time, in seconds or a marker with an offset (`"intro+0.5"`), at which the clock's time is 0; 0 if none |
| `span` | the clock's seconds one pass plays; by default, to the end of the last act inside |
| `mode` | `once` (the default), `loop`, `ping-pong` or `hold` |
| `count` | how many passes a `loop` or `ping-pong` plays; without it, to the movie's end |
| `speed` | the clock's seconds per second outside it, 1 by default; a negative one plays backward |

A `once` runs from `start` on and keeps running past its span, so a cast member
whose rocket takes off before its 0 still plays the run-up before `start`. A
`hold` plays one pass and stays on its last moment. A `loop`, a film loop, plays its span
again and again; a `ping-pong` plays it there and back, each leg a pass. With
`count`, a loop or a ping-pong stops after that many passes and holds the
moment the last ended on; `count` beside a `once` or a `hold` is refused. A
thing that leaves at the end of a pass (a `move` with `gone`, an `exit`) is
drawn again at the next, since its time starts again.

With no `span`, a pass is as long as the latest end of any act inside, in the
clock's time. A `loop`, a `ping-pong`, a `hold` and a negative `speed` need a
span, and a clock with nothing inside that ends is refused: `` `group.spin.clock`
needs `span`: nothing inside has an act that ends, so there is no pass to
repeat ``. A span is at least 0.001 s, written or taken from what is inside: a shorter one is refused. A frame that falls within a millionth of a second of a pass's start is that start, so a loop's seam never shows the end of the pass before for one frame.

What repeats in time is a film loop, a group on a `loop` clock, never the same acts
written out again. A spinner is one turn and a loop:

```toml
[[shape]]
cast-member = "spinner"
at = [340, 540]
clock = { mode = "loop" }      # one turn, again and again

[[shape]]
cast-member = "spinner"
at = [740, 540]
clock = { mode = "ping-pong", speed = 0.5, start = 1 }   # out and back at half speed, from 1 s
```

`Examples/spinner.liven` is those two, and `Examples/walk.liven` a figure
whose legs swing on a `loop` inside a group that crosses the frame on the
movie's time.

Clocks nest: a clocked group inside a clocked group runs on a time worked out
from the outer clock's, which is worked out from the movie's.

A clock may be a formula, for a remap the keys cannot say, such as time that
eases to a stop:

```toml
clock = "= 2 * (1 - pow(1 - min(t / 2, 1), 2))"
```

It gives the clock's time outright, worked out in each frame from `t`, the
time outside the group. It may read `t` and the file's `let`s, `fn`s and
markers, and never a thing: no `at`, `size`, `tilt`, `land`, `leave`, `vel`,
`hit`, `overlaps`, `pose`, `place`, `ago` or `at_time`, since a thing's time
would then be worked out from itself.

A reader reads a thing on its own clock: `at('spinner/arm')` is where the arm
is drawn now. `land` and `leave` give a time on the reader's own clock: read
from outside, the movie's time of the first pass; read from inside the same
clock, the thing's own time, so `t - land('sibling')` means inside a cast member
what it means outside one. A `land` or `leave` read from outside a clock
given by a formula, or one whose `speed` is 0, is refused, since its times do
not map back to the movie's. Under a clock, `ago` and `at_time` name the
clock's moments and wrap through a loop, and `echo`'s `gap` is in the same
seconds: both look back along the thing's own time as it runs now, so a trail
and a follower of the same number agree at any `speed`. At `speed = 2` a gap
of 0.1 is 0.05 of the movie's seconds; running backward, or on a ping-pong's
return leg, the thing's own past is the movie's future, and that is what both
show. Under a formula clock they look back at the rate the formula runs at
that moment.

A thing that leaves under a clock that loops, holds past its leaving or runs
backward never leaves for good, so a movie of one needs `end`.

A simulated thing may be under a `once` with a positive `speed` and no other
clock: a simulation runs one way. Under one, its `physics.from` is in the
clock's time and its forces are scaled to it, and a `step` formula, which
works in the movie's seconds, is refused at a speed other than 1. Anything
else is refused when the movie is read, naming the thing and the clock. A
`go` changes a thing under a `once` with a positive `speed`, a shot's clock
among them, at the go's own time on the movie's line, and may not change a
thing under any other clock, where its change would come round again with
each pass: a state's change is on the movie's time.

### Bingo

Bingo, named after Director's Lingo, works out a value from a rule when the
file is read. A value written as a string that starts with `=` is a formula:
`at = "= polar(300, turn(i / n))"` is a place on a ring, worked out once,
and the shape draws there as if the point had been written. With `each`, one
`[[shape]]` stands for many, each copy working the formula out for itself.
So a movie or a cast member keeps the rule that made it, never a list of answers a
program printed. A formula under `frame` is worked out again in every frame,
from the time and from where other things stand ("In each frame: frame",
below). `liven bingo` prints all of it in short.

#### A value worked out

A formula is any value of a shape, a sprite (its `with` too), a group
or a template, a `[state.*]` and a `go`, and the top-level `end` and
`clear`, `poster`, `[stills]` and `[beats]`.
`size`, `fps`, `style`, `cells` and `choreography` are read before the movie
is, and stay plain. In a cast member, its shapes and templates take formulas and
its `[params]` defaults do not. A whole value can be one (`at = "= …"`), or
one element of a list (`at = ["= i * 40", 300]`). A named move's `[acts]`
are worked out the same way, after their `$` names are filled.

There are five kinds of value: a number, a point, `[x, y]`, a point in
depth, `[x, y, z]`, a list, and a word, `'text'` in quotes. Numbers are
written `12`, `0.5`, `.5` or `1e-5`. Points add and subtract, and a point
times or over a number is scaled; any other pairing is refused with its
kinds (`a point cannot be multiplied by a point`). The operators are
`+ - * /`, a leading minus, and parentheses. One comparison, `<`, `<=`, `>`,
`>=`, `==` or `!=`, takes two numbers and gives 1 or 0, and
`if <cond> then <a> else <b>` takes the first branch for a condition that is
not 0, working out only the branch it takes.

A word is text a formula gives: `= 'disc'`, `= join('Score: ', score)`,
`= if i == 0 then 'blue' else 'ink'`. Two words compare by `==` and `!=`
alone, and a word adds, multiplies and orders with nothing, so `'a' + 1` is
refused with its kinds, as is an `if` whose branches give a word and a
number. An `if` works out only the branch it takes, and holds its branches
to one kind by how the branch not taken is written, never by working it
out: a quoted word, or a `join`, `format` or `mix` of words, on one side; a
number, a point, arithmetic, a comparison, a `sum` or a reader on the
other. A name, an `item`, a `column` or a file's own `fn` may give either
kind, so beside one the `if` is held to one kind only when that branch is
taken. `''` is a word with no letters, a label left blank. A word lands on
a key that takes one, worked out when the file is read like any other value,
so each copy of an `each` may have its own: `color`, `stroke`, `text`,
`font`, `case`, `kind`, a draw's `pen`, an act's `ease`, and a cast member's
`with`. A key that takes a word refuses another kind, saying what the
formula gave (`must be a word: it is written = 2, which gives a number (2)`).
A word a formula gives is drawn as written and never read again as a
formula, so `text = "= '=1+1'"` draws `=1+1`.

A point in depth is three numbers, `[x, y, z]`: x to the right, y up and z
toward the viewer, a right-handed space in which a positive turn about an
axis is counter-clockwise seen from that axis's tip. (Flat art keeps the
frame's y, which runs down.) It adds, subtracts and scales by a
number as a point does, and a point and a point in depth go together in
nothing (`[1, 2] + [1, 2, 3]` is refused). It is how a thing turned in depth
is drawn by formula: write its corners about its own middle, turn them with
`roty` (about the vertical, a point in front going to the frame's right),
`rotx` (its top tipped toward the viewer) and `rotz` (in the frame,
counter-clockwise, against `tilt`), and lay them on the frame with `project`,
which turns y over and gives the point `[x, −y]`, so a point above the origin
in depth is drawn above it. `project(p, lift)` draws a nearer point farther
from the line `y = 0`, `[x, −y·(1 + lift·z)]`, so put the eye's height there
first. Its
depth is `z(q)` of the turned point, so `frame.z = "= z(q)"` draws the nearer
part in front. Angles are degrees, and a quarter turn is exact:
`roty([0, 0, 1], 90)` is `[1, 0, 0]`. No key takes a point in depth; lay it
on the frame first.

A list is any other run of values in brackets: `[p, q]` of two points,
`[1, 'knee', [2, 3]]`, `[7]`, four numbers or more. (Two numbers are a point
and three a point in depth.) A list takes no arithmetic and no comparison,
refused as `a list is taken apart by place, as v[0]`; `v[k]` takes its part
`k`, a whole number from 0, and binds tighter than anything else, so
`-v[0]` is the negation of the part. A point is a list of two numbers, so
`p[0]` is its x and `q[2]` a point in depth's z. `join` writes a list, and
`if` chooses one. A `fn` gives several values as a list its caller takes
apart, and a `let` that holds it is worked out once, so a leg's three joints
are worked out once a frame however many shapes read them:

```toml
bingo = """
fn leg(a) = [[0, 0], polar(80, 90 + a), polar(80, 90 + a) + polar(70, 90 + 2 * a)]
let L = leg(20 * sin(t * 360))
"""

[[shape]]
kind = "limb"
id = "thigh"
from = [0, 0]
to = [0, 80]
width = [30, 22]
frame = { from = "= L[0]", to = "= L[1]" }
```

A key that names a thing is written as it stands and never worked out by a
formula: `id`, `in`, `on`, `clip`, `trace`, `cast`, `onto`, `floor`, `cast-member`, an `of` entry, a move's
`along`, and `behave`. Which thing is which has to be read before anything
is worked out, so a formula there is refused. A quoted name inside a
reader, as `at('ball')`, stays a thing's name and is no word.

`sum(k, count, formula)` is one of two repetitions: it works `formula` out with
the index `k` from 0 to `count - 1` and adds the results, numbers alone or
points alone, so `sum(k, 4, [k, 1])` is `[6, 4]` and a count of 0 gives 0.
`count` is worked out once, before the total starts, and is a whole number
of 0 or more. `k` is a name of the total's
own, seen only inside `formula` as a parameter is, and may not be one Bingo
has; a total may hold another. A file that defines its own `fn sum` keeps it,
and there `sum(…)` calls the file's.

`list(k, count, formula)` is the other: it works `formula` out with the index
`k` from 0 to `count - 1`, bound as `sum` binds it, and keeps the values in
order. It gives what `[f(0), f(1), …]` written out by hand gives, two numbers
a point, three a point in depth and anything else a list, so a ring of 24
radii is `list(k, 24, radius(15 * k))` and never 24 calls written out.
`count` is held as `sum`'s is. `list` is Bingo's own: a file's `fn list` is
refused.

A file never declares again what Bingo has built in. `liven check` notes, and
fails nothing for, a `fn` that takes a built-in's name and a `fn` that gives
what a built-in gives, as `fn dot2(a, b) = x(a) * x(b) + y(a) * y(b)` gives
`dot(a, b)`: it works each `fn` of a `bingo` block and each built-in out on a
few sample numbers, points and points in depth and names the built-in that
agrees. Call the built-in and take the `fn` out.

A bare name is looked for, innermost first, among a function's parameters,
then `i` and `n` under an `each`, then the file's `let`s, then the movie's
markers by name (`= snap + i * 0.05`, in a movie's shapes and in the cast members it
uses, not in `[beats]` itself), then `frame_w` and `frame_h`, the frame's
size, then `light_from`, `light_amount`, `light_sky` and `light_shine`, the light the thing stands under ("Light: a scene's own", below), and last `pi`. A `$name` is a cast member's param and is filled before the
formula is read; in a movie a name is written bare.

A text that really begins with `=` is written with two: `text = "== 4"`
draws `= 4`. No formula starts with `==`, so the two never meet.

#### Many of one: each

`each = n` on a `[[shape]]`, a sprite or a group makes `n` copies of
it, in place of the one written. Under it, `i` is the copy, from 0 to
`n - 1`, and `n` is the count, so `turn(i / n)` steps once round a circle.
`n` is a whole number from 1 up, or a formula giving one, worked out outside
the copies, and no count is too many to make ("Big work", below). `each` may
instead name a list of the movie's data,
`each = "team"`, for one copy per row, each filling `$name` and `$score`
from its row ("Data: each over rows", below).

A written `id` names the copies `<id>-1` to `<id>-n`, so a `clip`, a `trace` or an `of`
can name one; a sprite of a cast member with none is counted `<member>#<count>` per copy,
as its uses always are, and a group `[group.ring]` makes `ring-1` to
`ring-n`. The copies stand where the written one stands in the list, in order
of `i`, so they take consecutive places in the draw order and in `index`.

A group with `each` copies everything whose `in` names it, shapes and
groups, all the way down: each copy's children are `in` that copy, their
`id`s take its suffix, and a `clip`, a `trace`, an `of` or a move's `along` naming one
of them names that copy's. An `each` inside a repeated group is allowed: the
innermost `each` gives `i` and `n`, and ids take the outer suffix first, so
`spark` with `each = 3` in `ring` with `each = 2` gives `spark-1-1` to
`spark-2-3`.

The fireworks example (`Examples/fireworks.liven` and
`Examples/props/firework.toml`) is one firework cast member used six times, each
use placed by its `clock`'s `start`, so the cast member's times run from its burst
at 0. Its two rings are two shapes with `each`, sixteen sparks and eight:

```toml
[[shape]]
like = "spark"
id = "outer-spark"
each = 16
color = "$color"
size = 22
move = [
  { at = 0, dur = 0.55, to = "= outer", ease = "out-quart" },
  { at = 0.55, dur = 1.0, scale = 0.4, fade = 0.2, gone = true, ease = "in-quad" },
]
physics = { from = 0.15, gravity = [0, 1000], drag = 8 }
```

#### The bingo block

A movie or a cast member may name its own values and functions in `bingo`, a
top-level string:

```toml
bingo = """
# Whether a whole number is odd: 1 for an odd one, 0 for an even one.
fn odd(k) = k - 2 * floor(k / 2)
let outer = polar(if odd(i) == 1 then 261 else 310, turn(i / n))
"""
```

A definition starts on a line beginning `let` or `fn`, and the lines after
it continue it until the next, so a long one can wrap; `#` starts a comment,
but not inside a quoted word, so a hex color is written as it is in a
formula (`let warm = '#e8a33d'`).
`let <name> = <formula>` names a value and `fn <name>(<a>, <b>) = <formula>`
a function of as many parameters as it needs. A `let` that reads only what cannot
change between two reads (other such `let`s, the markers, `pi`, the frame's
size, a sprite's params, and functions of those) is worked out once for a
sprite, or once for the movie's own block, and kept. One that reads `t`
and otherwise only those is worked out once for a sprite in each frame, so
a skeleton written as `let`s that follow the time is posed once a frame
however many shapes read it. One that reads `i`, `n`, `pose`, `place`, a
reader, a list or a moment is worked out where it is used, so `outer` above
still gives each spark its own place. A step
formula works every `let` out where it is used. A function sees its parameters, then the place it is called
from. A name is used once in a block, and none may be `i`, `n`, `t`,
`pose`, `pi`, `frame_w`, `frame_h`, one of the four light names, a reader, a marker or a keyword (`if`,
`then`, `else`, `let`, `fn`). A `let` or `fn` may take the name of a
function below, and in that file the name is its own: a file that defines
`fn dist(a, b)` gets its `dist`, so a function Liven adds later never stops
a movie that already used the name. A `let` or a `fn` that reaches itself is
refused: there is no recursion, and `sum` and `list` are the two repetitions, each with its
count worked out before it starts, so every formula ends.

A cast member's block reads the sprite's params, each `$name` filled for the
sprite as it is in a formula of the member's shapes: a number or a point as
written, and a word in quotes (`'$cut'`). So its `let`s and `fn`s are that
sprite's own, and a function that every shape would hand the same params
reads them itself:

```toml
bingo = """
# One finger's curl, 0 to 1: the hand's own, plus what this finger adds.
fn curl(f) = clamp($right_curl + f * 0.05, 0, 1)
let cuff = if '$cut' == 'jeans' then 4 else 0
"""

[params]
right_curl = 0.1
cut = "jeans"
```

A `$name` that is no param is refused with the block's line
(`` `cast member hand: bingo, line 2` asks for `$curl` ``), and a `$name` in
a comment is left alone. A movie's block has no params to read.

The block is read once for the member, and each `$name` filled for each
sprite in what was read, so a hundred sprites of one member with a hundred
different params read its block once, and sprites that give the params the
block reads the same values share one reading. A block that could be read
otherwise filled than as written (a `$name` touching a name or a number
before it, one in `"…"`, one that names a `let` or is called, or a param
whose value is no number at a bare `$name`) is filled and read again for
each sprite, as it always was, and draws the same.

Functions and values a library shares are kept in its `bingo/` folder,
each a `<name>.bingo` file of the same `let` and `fn` lines. Every file in
`bingo/` beside the movie, then in the library's `bingo/` (`--bingo <dir>`,
or `--library <dir>`), is offered to every movie, cast member and behavior under
that movie, below each file's own block: a file's own name wins over a
shared one, a name beside the movie wins over the library's, and two files
of one folder that define one name are refused, naming both. A shared name
that is one of the movie's markers is left out of that movie. A failure inside
a shared definition names its file and line: `` in `fn ring(k)`
(bingo/geometry.bingo, line 3) ``.

#### The functions

Angles are degrees, and y grows downward, so 90 degrees points down.

| Function | Takes | Gives |
|---|---|---|
| `polar(r, angle)` | numbers | the point `[r·cos angle, r·sin angle]` |
| `turn(f)` | a number | `f × 360`, a fraction of a turn as an angle |
| `spread(a, b)` | two numbers or two points, under `each` | `a + (b − a)·i/(n − 1)`, or `a` when `n` is 1 |
| `stagger(gap)` | a number or a point, under `each` | `i × gap`: 0 for the first copy, a `gap` more for each after |
| `grid(cols, gap)` | a whole `cols` from 1 up, `gap` a number or a point, under `each` | `[(i mod cols)·gx, floor(i / cols)·gy]` |
| `rand(seed, …)` | one or more numbers | a number from 0 up to 1, the same for the same seeds on every machine and every run |
| `sin(a)`, `cos(a)`, `tan(a)` | an angle | a number |
| `asin(x)`, `acos(x)`, `atan(x)` | a number, from -1 to 1 for `asin` and `acos` | an angle: `asin` and `atan` from -90 to 90, `acos` from 0 to 180 |
| `atan2(y, x)` | two numbers | the angle from `[0, 0]` to `[x, y]`, from -180 to 180, 0 to the right and 90 down: `angle([x, y])` but for its range |
| `hypot(a, b, …)` | two or more numbers | `√(a² + b² + …)` |
| `sinh`, `cosh`, `tanh`, `asinh`, `acosh`, `atanh` | a number (`acosh` one from 1 up, `atanh` one between -1 and 1) | the hyperbolic functions and their inverses, on plain numbers, not angles |
| `log(x)`, `log2(x)`, `log10(x)` | a number above 0 | its logarithm, natural, base 2 and base 10 |
| `exp2(x)`, `cbrt(x)`, `trunc(x)` | a number | 2 to the `x`; the cube root, negative for a negative number; the whole number toward 0 |
| `deg(r)`, `rad(d)` | a number | radians in degrees, and degrees in radians, for a formula carried from elsewhere |
| `step(edge, x)` | numbers | 0 below `edge`, 1 at or above it |
| `wrap(x, lo, hi)` | numbers, `lo` not `hi` | `x` wrapped into `lo` up to but not at `hi`: `wrap(370, 0, 360)` is 10 |
| `abs`, `round`, `floor`, `ceil`, `fract`, `sqrt`, `exp` | a number (`sqrt` one from 0 up) | a number; `round` takes halves away from zero, `ceil` is the whole number at or above, `fract(x)` is `x − floor(x)`, from 0 up to 1, and `exp(x)` is e to the `x` |
| `len(p)` | a point, in two dimensions or three | its length, `√(x² + y²)` (`+ z²` in depth) |
| `min`, `max` | two or more numbers | a number |
| `mix(a, b, f)` | two numbers, two points, two points in depth or two colors, and a number | `a + (b − a)·f`; for two colors, each a role of the style's palette or a hex color, the color `f` of the way from `a` to `b`, mixed as a move's color change mixes, as a hex word (`#rrggbb`, or `#rrggbbaa` when not opaque) |
| `shade(c)`, `shade(c, depth)` | a color, a role or hex, and a number from 0 to 11 | the color `depth` tones deep (1 when left out) times `light_amount`, as a hex word: a role's named shade at 1, and else each tone a step deeper in OKLab ("Light: a scene's own") |
| `clamp(x, lo, hi)` | numbers | `x`, held from `lo` to `hi` |
| `remap(x, a, b, c, d)` | numbers, `a` not `b` | `x` carried from the range `a…b` to `c…d`, not held to it: `remap(5, 0, 10, 100, 200)` is 150 |
| `x(p)`, `y(p)` | a point, in two dimensions or three | one of its numbers |
| `z(p)` | a point in depth | its z, larger nearer the viewer |
| `rotx(p, a)` | a point in depth and an angle | `[x, y·cos a − z·sin a, y·sin a + z·cos a]`: its top, which is +y, tipped toward the viewer for `a` above 0 |
| `roty(p, a)` | a point in depth and an angle | `[x·cos a + z·sin a, y, −x·sin a + z·cos a]`: turned about the vertical, a point in front going to the frame's right |
| `rotz(p, a)` | a point in depth and an angle | `[x·cos a − y·sin a, x·sin a + y·cos a, z]`: turned in the frame, counter-clockwise for `a` above 0, against `tilt` |
| `project(p)`, `project(p, lift)` | a point in depth, and a number | the point `[x, −y]` of the frame, whose y runs down; with `lift`, `[x, −y·(1 + lift·z)]`, a nearer point drawn farther from `y = 0` |
| `turning(p)`, `turning(axis, a)` | a point in depth of degrees; or a point in depth and an angle | a turn: about x, then y, then z, as a part's `turn`; or `a` degrees about `axis` ("A member in depth") |
| `turned(r, p)` | a turn, and a point in depth or a turn | `p` turned by `r`, or the two turns composed, `p` first |
| `transform(at, r)` | a point in depth and a turn | a transform: the turn `r`, then a move to `at` |
| `moved(m, p)` | a transform and a point in depth | `p` carried by `m` |
| `inverse(x)` | a turn or a transform | the one that undoes it |
| `route_at(d)`, `route_heading(d)` | a number, after an optional route's `id` in quotes | in a member in depth on a route, the route's point in depth and its heading, degrees about y, 0 toward +z, `d` px along it |
| `angle(p)` | a point | its direction, 0 to the right and 90 down, so `polar(len(p), angle(p))` is `p`; 0 for `[0, 0]` |
| `unit(p)` | a point, in two dimensions or three | the point of length 1 in its direction, and the zero point for the zero point |
| `dot(a, b)` | two points, or two points in depth | `ax·bx + ay·by` (`+ az·bz` in depth) |
| `cross(a, b)` | two points in depth | their cross product, the point in depth square to both, by the right hand: `cross([1, 0, 0], [0, 1, 0])` is `[0, 0, 1]` |
| `gauss(d, s)` | numbers, `s` not 0 | a bell, `exp(−d² / 2s²)`: 1 at `d` 0, 0.61 at `d = s`, near 0 past `3s` |
| `superellipse(a, w, d, e)` | an angle and three numbers above 0 | the radius at `a` degrees of a rounded box `w` to the side (at 90 and 270) and `d` deep (at 0 and 180): an ellipse at `e` 2, squarer above it, a diamond at 1 |
| `facing(n)` | a point in depth, or a point of the frame (y down, read as `[x, −y, 0]`), not `[0, 0]` | `dot(unit(n), light_from)`, from -1 to 1: how squarely a face whose normal is `n` is turned to the light |
| `dist(a, b)` | two points, or two points in depth | `len(a - b)`, how far apart they are |
| `smooth(lo, hi, x)` | numbers | 0 at or below `lo`, 1 at or above `hi`, eased between by `3f² − 2f³` |
| `pulse(x, start, length)` | numbers, `length` from 0 up | 1 from `start` up to but not at `start + length`, 0 elsewhere |
| `mod(a, b)` | numbers, `b` not 0 | the remainder of `a / b`, with the sign of `b`: `mod(-1, 3)` is 2 |
| `pow(a, b)` | numbers | `a` to the power `b`; one that is not a finite number is refused |
| `sign(x)` | a number | -1, 0 or 1 |
| `noise(x)`, `noise(x, seed)` | numbers | a number from -1 to 1 that changes smoothly with `x`, the same for the same arguments every run |
| `ease('name', f)` | a curve's name in quotes and a number | the curve's value at `f`, held from 0 to 1 |
| `join(a, b, …)` | one value or more | one word of them in order, a number or a point written as Bingo writes it: `join(i + 1, ' of ', n)` |
| `format(x, 'name')` | a number and a format's name in quotes | `x` as a word: `count` (`1,204`), `percent` (times 100, no decimals, `42%`), `whole` (rounded, no separator), `fixed1` and `fixed2` (one and two decimals) |

`spread`, `stagger` and `grid` read `i` and `n`, so outside an `each` they are refused.
A call with the wrong count or kinds is refused with the function's
signature.

`noise(t)` wanders where `rand(t)` jumps: each whole number takes a value
from `rand`'s hash, eased into the next. `ease` names a curve `liven curves`
lists; a spring of its own bounce or a bezier has no spelling in a formula.

`format` writes its digits with a comma for thousands and a point for
decimals whatever the Mac's region, so a movie draws the same frames on every
machine; a negative number starts with `-`, and one that rounds to zero has
no sign. A color `mix` reads its roles in the movie's style, Neomod's under
its own; where no movie is read (`liven bingo --eval` without `--scene`) two
hex colors still mix and a role is refused.

#### When an expression breaks

A formula that does not read, or works out to nothing a number can be,
stops the file with the value's path, what is written there, and what was
expected at which offset, counted in characters from the `=`; under an
`each`, the copy follows:

```
`shape[0].at` is `= [1, 2] + foo`: `foo` is not a name here (there are: frame_h, frame_w, i, n, pi) at offset 11 (copy 1 of 3, i = 0)
```

An unknown name lists the names there are. A bad `each` says what it gave:
`` `shape[2].each` is 2.5: it is a whole number from 1 up ``. A line of the
`bingo` block names its line, `` `bingo`, line 4: `let r = 3 +`: … ``, and
a `$name` in a movie says it is a cast member's param. `liven check` prints each
and exits 1.

Everything above is worked out once, when the file is read; a value worked
out anew in every frame is written under `frame`, below.

#### Big work

No count in Bingo is held to a number: a `sum` or a `list` of a hundred
million turns, an `each` of a hundred thousand copies, a chain of a hundred
thousand terms and a `fn` of forty parameters are all worked out. A formula
of any size ends one of three ways:

- **A value.** A long chain of one operator, `a + b + c + …`, or of a written
  list's items costs no depth however long it is, and the body of a `sum` or
  a `list` runs as a compiled loop wherever it can, a few nanoseconds a turn
  for arithmetic. A list of numbers alone, of points alone or of points in
  depth alone is held packed, 8, 16 or 24 bytes an item. A `fn` called again
  with the same numbers is answered from what was kept, within a budget of
  memory past which the answers read longest ago are dropped and worked out
  again when asked.
- **A refusal in words, with its place**, where a real resource runs out, and
  there are two. Nesting, parentheses inside parentheses or a call inside a
  call, is held by the stack the thread has left, measured as it goes, so a
  formula nested too deep is refused before the stack runs out:
  `` a formula nested less deep: it is nested too deep to read here ``. A list
  is held by memory: one that would take more than half the Mac's is refused
  before it is made, with its count and its size:
  `` a list this Mac can hold: 10000000000 items would take 74.5 GB, past half its memory (64.0 GB) ``.
  No number in the engine says how deep or how long: the same formula may nest
  deeper on a load's thread than elsewhere, and a list fit one Mac and not
  another. A count no Mac could hold, as `each = 1e19`, is refused as one.
- **A stop.** A load can be stopped while it works, at every loop's turns and
  between its phases: the app stops a load the moment a newer change to the
  movie's files, the assistant's or another app's, asks for another, so that
  change never waits behind a read it replaced, and `liven` stops on an
  interrupt (Control-C) and says `liven: interrupted`. An edit made in the
  window is made on what the read shows, so it waits for the read to land. A
  stopped load is no error of the movie and hands back no drawing.

A formula never crashes Liven and never runs with no way to end it: Bingo has
no recursion and no open loop, so every formula ends, and the stop ends it
sooner. `liven check` notes each formula that took more than 250 ms of
processor time to work out, by its place, its text and its time, a note that
fails nothing:

```
note: formulas that took more than 250 ms of processor time to work out (the movie draws as it is):
  `shape[0].at[0]` `= sum(k, 40000000, sin(k)) * 0`: 338 ms
```

#### In each frame: frame

A `[[shape]]`, a sprite or a group may carry `frame`, a table of
formulas worked out in every frame: `at`, `size`, `tilt` and `opacity`,
and beside them `scale`, `skew`, `color`, `stroke`, `stroke_width`,
`radius`, `draw` and `text` where the thing's kind has them, `z`, and the
outline's own numbers, `from` and `to` of a `line` or a `limb`, `width` and
`swell` of a `limb` and `through` of a path written through points (the
table below). A group is sized by `scale`, so its `frame` takes no `size`. Each
formula gives the key's value in that frame, after every act, so it
decides the thing's place, size, angle, opacity or paint outright; a
group's carries its children with it. A value under `frame` must be a
formula.

Two names are known only here. `t` is the movie's time in seconds, and
`pose` is what the acts give the key now: a point for `at` and `size`, a
number for `tilt` and `opacity`, and for the other keys what the table
says. A formula over `pose` keeps the acts and
adds to them. This one bobs a thing up and down about wherever its acts
put it, twenty pixels each way, once a second:

```toml
frame = { at = "= pose + [0, 20 * sin(t * 360)]" }
```

The other keys set what a move sets, and the frame a formula draws is the
frame a move that reached the same value draws:

| Key | Taken by | Gives | `pose` | For example |
|---|---|---|---|---|
| `scale` | every shape and group | a number for both axes, or a point, as a move's `scale` | a shape's true scale `[sx, sy]`; a group's scale | `scale = "= 1 + 0.1 * sin(t * 360)"` |
| `skew` | every shape and group | a point in degrees, as `skew` | its skew | `skew = "= [10 * sin(t * 180), 0]"` |
| `color` | a kind with a `color` | a color word: a role of the palette, `#rrggbb`, `#rrggbbaa` or a `mix` of two | the color its moves reached, else its own; a gradient's first color | `color = '= mix("teal", "violet", t / 3)'` |
| `stroke` | a kind with an outline | a color word, as `color` | its stroke, as `color` | `stroke = '= if t < 1 then "teal" else "violet"'` |
| `stroke_width` | a kind with an outline | a number of px, held to 0 and up; 0 draws no stroke | its width, a move's where one changed it, else 0 | `stroke_width = "= 4 + 2 * sin(t * 360)"` |
| `radius` | `rect`, `polygon`, `star`, `path`, `ball`, `block` | a number of px, held to 0 and up, in place of its `radius` | its `radius` as written | `radius = "= pose + 10 * t"` |
| `draw` | a kind with an outline | the share of its outline drawn, held from 0 to 1, in place of what its `draw` acts reveal | the share its `draw` acts have revealed; 1 with none | `draw = "= t / 2"` |
| `text` | `text` | a word, or a number written as Bingo writes it, set as the line in this frame | the `text` as written | `text = "= format(t * 1000, 'count')"` |
| `z` | every shape and group | a number: its place in front of or behind the things beside it in this frame, larger in front, ordered as the written `z` is | its `z` as written, else 0 | `z = "= if t < 1 then 1 else -1"` |
| `from`, `to` | `line`, `limb` | a point, the end in this frame, in the space the written end is in; an end no formula sets stays where the acts have it | the end as the acts have it | `to = "= pose + [0, 20 * sin(t * 360)]"` |
| `width` | `limb` | a point, the widths at `from` and `to`, each held to 0 and up | its `width` as written, a point | `width = "= [30 - 10 * t, 22]"` |
| `swell` | `limb` | a number for both sides, or a point for each | its `swell` as written, a point | `swell = "= 8 * t"` |
| `through` | a `path` written `through` points | a list of exactly as many points as it is written through, in its box | its points as written, a list | `through = "= chest(yaw)"` |
| `turn` | a part or a use of a member in depth | three numbers of degrees `[x, y, z]`, or a turn | its turn as its acts have it, three numbers | `turn = "= [0, 30 * sin(t * 360), 0]"` |
| `travel` | a use of a member in depth on a route | a number of px along its route | its travel as its acts have it | `travel = "= 120 * t"` |
| `glow` | a shape with a `glow` | a number from 0 to 1, how much of its glow shows, in place of its `amount` | its `amount` as written | `glow = "= clamp(t - 1, 0, 1)"` |
| `rise` | `relief` | a number of px, out from its host's surface or in where less than 0, in place of its `rise` | its `rise` as written | `rise = "= pose * $gape"` |

A word for `color` or `stroke` that names no color is refused when the
movie is read; so is a key the thing's kind does not have, naming the kind
and the keys its `frame` takes: `text` on a `rect`, `radius` on a `disc`.
A text's line is set in its `case` and measured as it stands in each
frame. A text whose `frame` sets its `text` takes no `type`, no `draw`
and no `frame.draw`, which reveal the letters of one fixed line, and
Convert to Paths and Convert to Pen Path refuse it for the same reason. A
behavior's `frame` may set any of these keys, chained through `pose` as
the old four are, and an `echo` draws each earlier self with what its
formulas gave then. `Examples/frame-keys.liven` counts up, grows a line and
turns a color by them.

A `line` or a `limb` whose `frame` sets `from` or `to` is placed by its ends
alone, standing at their middle, as long as they are apart and turned their
way, as its written ends place it: its `frame` takes no `at`, `size` or
`tilt` beside them and the shape no `pivot`, each refused naming the key. A
limb drawn wider by `width` or `swell` grows in place, its outline at the
scale it was drawn at. A path's `through` builds its outline from the
points in each frame, with the same segments in every frame, so its
`clip`s, its `op`s, its light edge, its hand's wobble, `along`, and a move
`along` it all follow the outline as drawn; a `through` of another count is
refused, and so is one on a path written with `d` or built by `op`, and a
move with `d` on a path whose points a formula sets. Every one of these
outlines is drawn as the same shape written at those numbers would be.

`place` is the thing's own place this frame. In an `at` formula it is the
`pose`; in a `size`, `tilt` or `opacity` formula it is where the thing
stands after its `at` formula, in its group's space, the space
`at('name')` answers in. A thing may not read itself with `at`, so this is
how a `tilt` turns toward something: `tilt = "= angle(at('moon') - place)"`.
A file whose own `let` or a marker already names `place` keeps its meaning.

Eight readers say where another thing stands, how it moves, and when it
comes and goes.
Each takes a thing's name in quotes, its `id` or a group's name, and an
optional copy number from 0 for a thing made by `each`:

| Reader | Gives |
|---|---|
| `at('name', k)` | where it stands now, a point |
| `size('name', k)` | its width and height now, a point; a group has none |
| `tilt('name', k)` | its angle now |
| `land('name', k)` | when its arrival ends: a fly's `land`, an appear's end, else 0 |
| `leave('name', k)` | when it leaves the frame; one that never leaves is refused |
| `vel('name', k)` | how fast it moves now, a point in px/s ("Physics", below); `vel()` the thing's own |
| `hit('a', ka, 'b', kb)` | when two colliding things first touched; the movie's end plus one second if never |
| `overlaps('a', ka, 'b', kb)` | 1 while their bodies overlap now, else 0 |
| `joint('part')` | a joint of a use of a member in depth, its place in the world, a point in depth; `'<use>/<part>'` in a movie ("A member in depth") |
| `joint_seen('part')`, `joint_seen('part', p)` | where the camera draws the joint, or the point in depth `p` of the part's space, in the reader's space |
| `joint_turn('part')`, `joint_frame('part')` | the part's turn in the world, and its transform |
| `world('name')` | where a thing stands in the world, a point in depth, y up: a thing on the picture plane at z = 0, a card, a billboard or a held thing where its standing puts its `at`, which no camera changes; of a use in depth, its joint |

A name is quoted because an `id` may carry a hyphen, which bare would read
as a minus: `at('window-2')`. It is found as a `clip` finds one: inside a
copied group, a name is that copy's; `at('spark', 3)` reads the fourth
copy; in a cast member, a name is the cast member's own shape; and a movie reads a cast member's
shape as `'<use>/<id>'`. A place, size or angle comes back in the space the
reader is written in, through its group, so `at('flash') + [0, 10]` stands
just under the flash whatever groups the two are in. A thing out of the
frame is read where it rests.

No thing may read itself, through others or not. When the movie is read,
every loop that passes through a read is refused, naming each thing round
it and how it reaches the next (`` `window-1` reads `window-2`, which reads
`window-6`, which reads `window-1` ``): a read, a group a thing is in, a
path built by `op` from it, or a move `along` it. `land` and `leave` read
only acts, so they make no loop. A name no thing has, `size` of a group,
and a copy worked out from `t`, `pose` or a reader are refused there too.
A copy may be a `sum`'s index, so `sum(k, 4, at('boid', k)) * 0.25` is four
boids' center. Such a read counts as one of copies 0 to `count - 1` when the
copy is the index itself, else of every copy: a boid whose `frame` totals
over every boid reads itself and is refused; a thing outside them is not.

Every `frame` formula is then worked out at every frame of the movie, once,
when it is read, and the first that fails stops it with the frame it failed
at: `` `shape[3].frame.at` is `= …`: … at t = 2.03 s (frame 61) ``. So a
movie that loads draws every frame. `t`, `pose` and the readers are refused
outside `frame`, saying a formula that reads them is written under `frame`.

A formula that reads no `t`, no other thing (`at`, `size`, `tilt`, `land`,
`leave`, `along`, `heading`, `length`, `vel`, `hit`, `overlaps`) and no
other moment (`ago`, `at_time`), itself or through a `let` or `fn` it
reads, can change only when its `pose` or its `place` does. Liven works
such a formula out once and keeps its value until one of the two changes.
So a cast member whose `frame` formulas read only its params, a face whose
mood is set by `with`, costs the same at any rate and any length, and a
param given a formula of `t` makes just the formulas that read it run in
each frame.

A thing that rests throughout, one with no act but a plain `appear`, no
`physics`, no `op` and no formula that reads the time, another thing that
itself moves, or another moment, is worked out at the movie's first frame
alone: nothing can change it, so that frame's values are its values at
every frame, which is what `liven trace` prints for it. A formula that
reads another thing changes only while that thing, a group above it or a
group above the reader moves, so one that reads only things at rest rests
with them. Uses of one cast member that give a
shape's params the same values share that shape's work when the movie is
read, whatever the other params are, so a sheet of the same figure used
many times is read about as fast as its distinct poses are many. A use
that hands its member a list is worked out whole. Neither changes a frame:
they are how long a movie takes to read, not what it draws.

Every `frame` formula has one kind, fixed when the movie is read: a number,
a point, a point in depth, a word, a turn, a transform, or a list of a fixed
shape, such as a 2×2 matrix, the kind its value has in every frame. A
formula with no one kind, a list whose length is worked out in each frame or
an `if` whose branches give a number and a list, still draws, worked out the
slow way, and `liven check` notes it, a note that fails nothing:

```
note: `frame` formulas with no one kind, which are worked out the slow way (the movie draws as it is):
  `shape[0].frame.opacity` is `= count(list(k, 1 + floor(t), k)) / 10`
```

A formula that reads nothing at all, no `t`, `pose`, `place`, moving param,
other thing, moment, material or jaunt, is worked out once where it is read
and never in a frame, so it has the one kind of its one value and is never
noted. Every formula of the examples and the reels Liven carries is of one
kind.

A formula's value is read, not guessed from a picture: `liven bingo
--eval` works one out and `liven trace` prints a thing's values down the
movie's time (both under the commands, above); in the app the Property Inspector
shows each formula's value at the playhead, the Score graphs it, and
the Stage draws the selected thing's path ("The app", below). There is no
console in the app for typing a formula to try: that is `--eval`'s.

#### Riding an outline: along, heading and length

Three more readers read the outline of a thing that has one, a `path`,
`rect`, `disc`, `text`, `line`, `arc`, `polygon` or `star`, as it stands in
this frame: placed, sized, tilted, morphed and rounded. Each takes the
thing's name in quotes and an optional copy number, as `at` does:

| Reader | Gives |
|---|---|
| `along('name', f, k)` | the point a share `f` of the way along its outline, a point |
| `heading('name', f, k)` | the direction the outline runs there, in degrees, 0 to the right and 90 down, as `angle` gives it |
| `length('name', k)` | the outline's length in px |

`f` is a share of the whole length. On a closed outline it wraps, so
`along('ring', t)` goes round once a second for good; on an open one it is
held from 0 to 1, so a rider stops at the end. An outline of several
subpaths is measured end to end in the order written, as a `draw` reveals
it. The point comes back in the space `at('name')` answers in, so `along`
and `at` mix in one formula, and `heading` is an angle as `tilt` takes it.

A thing rides a track a turn every four seconds, facing along it:

```toml
frame = { at = "= along('track', t / 4)", tilt = "= heading('track', t / 4)" }
```

and at 120 px a second, whatever the track's length, with
`along('track', t * 120 / length('track'))`. The built-in behavior `ride`
is these formulas with a speed or a rate of turns, a start and a choice of
facing ("Behaviors", below).

They are readers with the readers' rules: written wherever `at` may be,
looked through by `ago` and `at_time`, and refused in a loop when the
movie is read. A name that gives no outline is refused, saying which kinds
do: a group and a sprite have none, and a shape inside a sprite is
read as `'<use>/<id>'`. `Examples/ride.liven` has a square and a triangle
riding a ring, one by `ride` and one by the formulas, and a dot running a
line at 120 px a second.

#### Another moment: ago and at_time

`ago(seconds, formula)` works `formula` out as of `seconds` before the
frame's time; `at_time(time, formula)` works it out as of `time`, in
seconds. Each takes exactly two values. `seconds` and `time` are any
number worked out in the frame as it is, so they may read `t`, a marker or
`i`; `ago(0, …)` is now, and a negative `ago` reads ahead. Inside, every
name is as it was then: `t`, `pose` (what the acts gave the key then),
every reader, and the space the reader is written in, its group as it
stood then. They are legal where `t` is, under `frame` and in a `step`
formula, refused elsewhere, and their names are reserved.

A follower stands where another thing stood a moment ago:

```toml
frame = { at = "= ago(0.2, at('leader'))" }
```

A chain is followers of followers, each reading the one before it, so a
string of beads trails a leader; `Examples/beads.liven` makes eight with
`each`, bead `i` reading the leader `0.12 × (i + 1)` seconds back. A
marker names a moment, so `at_time(drop, at('ball'))` is where the ball
stood at `drop`, the same in every frame.

A read inside a moment is still a read, and the loop check counts it: a
thing may not read itself at any moment, through others or not. A shape
whose `frame` is `at = "= ago(0.1, at('trail')) + [2, 0]"` on itself is
refused: `` `trail` reads `trail`: a thing cannot read itself, through
others or not, at any moment: only a simulated thing's earlier place, which
the bake keeps, may be read by itself ``. That is the one exception: a
simulated thing's earlier place and velocity are kept by the bake, so its
`frame` may read its own past, as `dist(ago(0.1, at('ball')), ago(0.2,
at('ball')))`, and any thing may read a simulated thing's past.

Within one sweep or one frame drawn, each formula's value at each moment
is worked out once and kept, so a chain of followers is worked out once
for each thing and moment it reaches, not once for every way of reaching
it; a movie with no moment keeps nothing.

Under a clock, `t` and the moments `ago` and `at_time` name are the clock's
own, and they wrap through a loop as `t` does ("Clocks", above).

### Data: each over rows

A movie can be drawn from data: a list of numbers, of points, of words, or of rows, each row a few named fields. The data is written once under `[data]`, or kept in a file beside the movie, and the thing it draws is written once with `each` over it. So a bar chart of five teams is one bar, copied once per team, and handing the movie other teams draws other bars with nothing else changed.

**Things that differ only by their data are one thing with `each` over that data, and the numbers are never typed into shapes.** Five rects with five heights written in are five answers; one rect over five rows keeps the rule.

#### The data a movie holds

```toml
[data]
scores = [12, 40, 33, 27]                       # numbers
spots = [[100, 200], [300, 200]]                # points
names = ["Ann", "Raj"]                          # words
players = { file = "leaderboard.csv" }          # a CSV with a header row, beside the movie
results = { file = "results.json" }             # a JSON array of objects, or of numbers, points or words

[[data.team]]                                   # rows
name = "Ann"
score = 40
```

Each key under `[data]` is a data name: letters, digits and `_`, not starting with a digit, and no name Bingo keeps (`i`, `n`, `t`, a function's), nor the file's own `let` or `fn`, nor a marker. A value is a list written in place, or `{ file = "…" }`, a `.csv` or `.json` file named relative to the movie's folder (or absolute). `[]` is an empty list.

Data is strict, and `liven check` says where it is not. A plain list is all of the first item's kind; every row has exactly the first row's fields, in any order; a field is named as a `$name` can be, and its value is a number, a point `[x, y]` or a word. A list holds at most 100,000 items. A row's fields keep the order they are written in, and the first names the copy on the Score.

A CSV file is UTF-8 with a header row of field names. A cell may be quoted with `"`, a quote inside it written `""`, and a comma or a line end inside quotes is kept. Every line has as many cells as the header, and blank lines at the end are passed over. An unquoted cell is trimmed of its spaces and tabs; a quoted one keeps them. A column is numbers when every cell in it that is not empty reads as a number written in digits (an optional sign, digits, one `.`, an optional exponent), and words otherwise, so `inf` is a word and a column of `4` and `t` is two words. An empty cell in a column of numbers is refused, naming the file, its line and the field. A number keeps the text its cell wrote: a text draws `007` as `007` and `1.50` as `1.50`, and a formula reads 7 and 1.5. A header with no rows is an empty list of rows.

A JSON file is an array of objects (rows), or of numbers, of two-number arrays (points), or of strings (words). `true`, `false` and `null` are refused where a field or an item is. A row's fields take the order of the first object's keys as written.

#### Many of one, over a list

`each = "team"` on a `[[shape]]`, a sprite or a group makes one copy per row of `team`, in place of the one written, exactly as `each = n` does with `n` the list's count, `i` from 0, ids suffixed `-1` onward, one copy for every row however many there are. An empty list makes none, so data with no rows draws nothing rather than failing. In each copy, `$score` and `$name` are that row's fields, and over a plain list `$item` is the item. They are filled in before anything else reads the copy, so a field works anywhere a value does: inside a formula, a move, a `frame` formula, a `with`, a `clock`.

```toml
[group.bar]
each = "team"
at = "= [140 + i * 200, 880]"
enter = { move = "rise", at = "= 0.2 + i * 0.15" }

[[shape]]
kind = "rect"
in = "bar"
pivot = "bottom"
size = [120, "= $score / most(column(team, 'score')) * 600"]

[[shape]]
kind = "text"
in = "bar"
at = [0, 50]
text = "$name"
```

A whole-string `$score` is the value itself, a number or a point; written inside longer text it is written out, a whole number without `.0` and a point as `[x, y]`; and a CSV number is drawn in a `text`, alone or among words, as its cell wrote it. So a label carries its unit as `text = "$score%"` or `text = "$score pts"`, and a `text` takes a number as well as a word. A value a formula works out is drawn as Bingo writes it, and `format` writes a number as a label wants it: `text = "= join(format($score, 'count'), ' pts')"`. A word from data is drawn exactly as written: a cell `=1+1` is the text `=1+1`, never a formula. A formula reads a field's number or point; a word written bare in one is refused, naming the list, its source, the row and the field, and is written into a text, or in quotes, where it is the row's word as a word: `color = "= if '$team' == 'red' then 'red' else 'ink'"`, or a name a reader reads, as `at('$name')`. A word holding a `'` cannot be filled into quotes, which it would close, and is refused there. `$$` writes a `$`, so `text = "$$$score"` draws `$40`. A `$name` that is no field of the row is refused, naming the fields it has.

A group copied over a list copies everything `in` it with each row, and those things read the row's fields too. An `each` inside such a group may name another list, and the fields of both reach the inner copies, the innermost winning where two share a name. The inner `each` itself is filled with the outer row first, so `each = "= $score"` counts by the row.

`Examples/chart.liven` is the bar chart above, its five teams under `[[data.team]]`.

#### The list functions

A formula reads a list by its name through six functions, and nowhere else: a list is never a value, so `team + 1` or a bare `team` is refused with what takes one. A list argument is a data name, a `column(…)` call, or a `let` whose body is one of those. `count`, `total`, `most` and `least` also take a list worked out, `list(k, count, formula)`, a `fn` that gives one, or a `let` that holds one, so `= most(list(k, 24, reach(k)))` is the greatest of a search with no data behind it; two or three numbers worked out are a point, as written out, and are read as their numbers. A field's name is quoted, as a curve's is in `ease`.

| Function | Gives | Refused |
|---|---|---|
| `count(list)` | the number of items or rows | — |
| `item(list, k)` | the `k`th item from 0, a number or a point | `k` not a whole number from 0 to `count - 1`; a list of words, which reach a text as `$item`; rows, of which `column(team, 'score')` is a list of one field |
| `total(list)` | the sum of a list of numbers; 0 for an empty list | a list not of numbers |
| `most(list)`, `least(list)` | the greatest, the least, of a list of numbers | a list not of numbers; an empty list |
| `column(rows, 'field')` | the list of that field of each row, numbers, points or words | not rows; no such field (naming the fields); values of two kinds |

A file's own `fn` named as one of these wins, as for every built-in. So `= $score / most(column(team, 'score')) * 600` makes the tallest bar 600 px whatever the scores are, and `= total(scores) / count(scores)` is the mean.

Data that changes over time is two lists and a `frame` formula; `item` works in one. A bar growing from last week's figure to this week's:

```toml
[data]
before = [12, 30, 18]
after = [20, 26, 34]

[[shape]]
kind = "rect"
each = 3
pivot = "bottom"
at = "= [200 + i * 160, 800]"
size = [100, 0]
frame = { size = "= [100, mix(item(before, i), item(after, i), ease('out-cubic', clamp(t - 1, 0, 1))) * 10]" }
```

#### A cast member's list

A cast member does not read the movie's data itself; its sprite hands it a list through a list param. A param whose default is a non-empty list of rows, words or points is a list param, and that default is the cast member's sample, what it draws alone. A default of numbers alone is a point or a size, never a list, so a list of numbers reaches a cast member as rows (`[{ v = 12 }, …]`).

```toml
# props/board.toml
[params]
rows = [{ name = "Sample", score = 10 }]
color = "white"

[[shape]]
kind = "text"
each = "$rows"
at = [-120, "= i * 70"]
text = "$name"
```

```toml
# leaderboard.liven
[data]
players = { file = "leaderboard.csv" }

[[shape]]
cast-member = "board"
with = { rows = "players" }
```

A sprite's `with` names the movie's data by a word, or writes a list in place; either is refused where its kind is not the sample's, or where the movie has no such data. In the cast member, `each = "$rows"` runs over the list and its formulas read it by the param's name, `count(rows)`. Inside a copy a row's field wins over a param of the same name. A list param's name may not be one the cast member's `bingo` block takes. `Examples/leaderboard.liven` hands `Examples/props/board.toml` the six players of `Examples/leaderboard.csv`.

#### Handing a movie its data

The movie's `[data]` is the sample it is designed with, and it names every list the movie reads. Two things stand in for it, name by name:

- `<movie>.data.json` beside the movie, a JSON object of data names and lists, `{"team": [{"name": "Ann", "score": 40}]}`, read wherever the movie is drawn: `render`, `still`, `export` and the app all read it, and the app reloads the movie when it appears, changes or goes away.
- `--data <name>=<file>`, a `.csv` or `.json` file relative to the current directory, on `render`, `still`, `check`, `bingo --eval`, `trace`, `outline` and `export`, given as often as there are names.

A name handed in wins over the beside file's, which wins over the movie's own. A name the movie's `[data]` does not hold is refused, saying the names it has, except that `liven export --data` passes over a movie of the folder that does not hold the name, since one file is handed to them all.

```bash
swift run liven render Examples/chart.liven --data team=scores.csv --movie /tmp/chart.mov
swift run liven export reports --out /tmp/out --stills --data team=week-47.csv
```

`liven check` refuses, with the place and what would fit: an `each` naming no data, a `$name` that is no field, a row whose fields differ from the first's, a list of two kinds, a value that is no number, point or word, a CSV field that is no name, a line short of cells or an empty cell in a column of numbers, a word from data written bare in a formula, a file that is missing or does not read, too many copies or items, a data name another name takes, a handed name the movie does not hold, and a list read as a value.

### Narration: markers on the words

A movie with a voice over it times its markers to the words. A marker in `[beats]` may quote the narration in place of a number, and lands on the time a word of the quote is spoken. The times come from the movie's words file, made by `liven transcribe`, so a new take moves every quoted marker, and everything timed to it, with nothing in the movie edited.

#### The words file

`<movie>.words.json` beside the movie holds each spoken word with its start and end in seconds, in the format Phraso reads and writes, so a file corrected in one opens in the other:

```json
{
  "source" : "take.wav",
  "duration" : 12.4,
  "locale" : "en-US",
  "words" : [
    { "text" : "Liven", "start" : 0.12, "end" : 0.48 },
    { "text" : "draws", "start" : 0.52, "end" : 0.81, "heard" : true }
  ]
}
```

Three marks are written only when true. A word's `"heard": true` says it came from the recognizer and no script confirmed it. A word's `"estimated": true` says the script was rewritten there after the take, so its time is estimated between the heard words either side and the take wants recording again there; `liven check` notes each such run with its time and first words. The file's `"estimated": true` says its times were worked out from a speaking rate, not heard in a take; `liven check` notes such a movie, and the movie draws as it is. A word may also carry Phraso's `"break": true`, a card break after it. `source` is the file's record of where its times came from, the take or the script, and is shown as its name; it is never read as a path. The take a movie plays and draws is the one `[narration].audio` names.

The words file is read only by a movie that has a quoted marker. A movie with none never opens it, so a broken words file beside it changes nothing.

#### `[narration]`

`[narration]` says what the words are made from. Every key is optional, and each path is from the movie's folder:

- `audio`, the take: a sound file the recognizer hears (on macOS 26 and later).
- `script`, the text the take reads: a plain text file.
- `rate`, words per minute for an estimate, a number above 0 (150 when absent).

With a take alone, the words are those heard, each marked `heard`. With a script and a take, the words are the script's, at the times they were heard. The two are aligned word against word, with case and punctuation ignored, and a word with a hyphen or a dash in it is compared part by part: `on-device` in the script pairs with `on device` heard, and two script words heard run together as one share its time by their length. A script word the speaker dropped shares the gap between its neighbors. A word the speaker added is kept and marked `heard`. With a script alone, each word is given an even share of a minute at `rate`, with a pause after a comma, semicolon, colon or dash and a longer one at a sentence's end, and the file is marked `estimated`. A movie can then be timed before its take is recorded, and run through `liven transcribe` again once it is.

A script is read as spoken prose, and is often markdown, so what is plainly not spoken is left out before its words are taken: a heading line (`#` to `######`), a table row (a line starting with `|`, or a run of lines with `|` in them that holds a separator row such as `|---|---|`), a rule (`---`, `* * *`), a fenced code block (` ``` ` or `~~~`, the fences too) and an HTML comment (`<!-- … -->`, within a line or across lines). Emphasis marks are dropped from a word's ends, so `*so*` is `so`; everything else is kept as the script writes it. A script with no spoken word in it is refused before a take is heard.

Words made again keep what was done to the words already there. With a take alone, the new words are aligned against the old ones: a word somebody confirmed or corrected keeps its text at the new time, a word still marked `heard` takes what the take says now, a paired word keeps its card break, a word the take no longer says is dropped and reported, and a word only the new take says is kept, marked `heard`. With a script, the script's text wins, and only the card breaks are carried over; to keep a correction there, change the script. A words file that does not read is replaced whole.

#### A marker that quotes the narration

```toml
[beats]
files = { cue = "from two files", on = "files" }
scene = { cue = "The movie says" }
follows = { cue = "the picture follows", on = "follows", edge = "end" }
twice = { cue = "is yours", nth = 2 }
```

- `cue`, the words quoted, required: whole words spoken one after another, matched with case and punctuation ignored and a hyphenated word part by part, so `"on-device"` finds `on device` and `"on device"` finds `on-device`; a quote of `"device"` alone does not, since a quote starts and ends on whole words.
- `on`, the word of the quote the marker lands on: the quote's first word when absent. A hyphenated word may be named whole or by one of its parts.
- `edge`, `"start"` (the default) or `"end"`: which edge of that word.
- `nth`, a whole number from 1: which place, when the narration speaks the quote more than once.

A quoted marker is a number like any other once the movie is read: an act's `at = "files+0.2"`, a formula's `= scene + i * 0.1`, a still and the Score all read its time, and `liven check` writes it among the markers with `(cued)` after it. The examples' `narration.liven` is a movie timed this way, its words estimated from `narration.txt`.

The movie's `end` may name a marker as an act's `at` does, so a movie ends with its narration however a take moves it: `end = "last+0.5"` with `last = { cue = "the picture follows", on = "follows", edge = "end" }` ends half a second after the last word.

`liven check` refuses a quoted marker, saying what it found:

- when the movie has no words file and none was handed in;
- when the narration does not say the quote, naming the nearest lines with their times;
- when it says it more than once and no `nth` says which, listing each place;
- when `nth` is past the places it is said;
- when `on` is not a word of the quote;
- for a missing `cue`, an `edge` that is neither `"start"` nor `"end"`, an `nth` that is not a whole number from 1, and a key it does not know.

#### The commands

```bash
swift run liven transcribe Examples/narration.liven
swift run liven words Examples/narration.liven
swift run liven words Examples/narration.liven --find "the picture follows"
swift run liven check Examples/narration.liven --words other-take.words.json
```

`liven transcribe <movie>` makes the words file from `[narration]` and draws nothing, keeping what the file already there holds as above. It says how many words it wrote and from what, and how many lines of the script were left out as not spoken; with a script and a take, how many paired, and each word not heard or not in the script, with its time; with a take alone over words already there, how many corrections were kept, how many words are no longer said, each with its old time, and how many are said for the first time. While a take is heard, the recognizer's lines, such as downloading its model, are printed as they come. Where a take cannot be heard, because the Mac is older than macOS 26, its recognizer has no model for the language or the file holds no sound, it fails and writes nothing rather than estimate. `--words <file>` writes the words there in place of beside the movie.

`liven words <movie>` prints the narration as lines with the time each starts. A line ends at a sentence's end, a pause of 0.6 s or more, or twelve words. With `--find "<phrase>"` it prints each place the phrase is spoken, with its time and its line. Where the phrase is not spoken, it prints the nearest lines and exits 1. It reads the words file alone, so a movie whose quoted marker is refused can still be looked into.

`--words <file>` on `render`, `still`, `check`, `bingo --eval`, `trace` and `outline` reads the movie's narration from that file in place of the one beside it. `liven export` takes none: each movie of the folder reads its own.

### Shots: a whole video in one file

A movie with shots is one movie file that holds a whole video as a list of shots, each starting on the words that open it. It is written before anything is shot: the script says what is said, and the shots say what is seen while it is said. Most of a talking video is the speaker to camera; the shots say where a picture takes over, beside the speaker, over the speaker, or in place of the speaker, and holds that picture's things under its shot.

```toml
size = [1080, 1920]

[narration]
script = "shots.txt"

[shots]
shoot = "camera"            # "camera" (the default) or "voice-over"
side = "right"              # the half a split's picture takes: "right" (the default), "left", "top" or "bottom"
scrim = { color = "graphite", opacity = 0.6 }   # an overlay's scrim: a role or hex, 0 to 1
corner = "bottom-right"     # a pip's window: "bottom-right" (the default), "bottom-left", "top-right" or "top-left"
inset = 0.3                 # a pip's window's height as a share of the frame's, 0.1 to 0.5
window = "rect"             # a pip's window: "rect", a rounded rectangle (the default), or "disc"
about = "Mostly to camera; a picture where the words want one."

[shot.open]
kind = "graphic"
note = "The title over a held beat"
length = 2.5

  [[shot.open.shape]]
  kind = "text"
  id = "title"
  text = "Shots"
  at = [540, 900]
  size = [900, 140]
  appear = { at = 0.2 }
  exit = { at = "cut-0.5" }

[shot.hello]
kind = "camera"
note = "Hello to camera"
cue = "Every video starts"

[shot.numbers]
kind = "split"
note = "The three numbers beside the speaker"
cue = "three numbers tell"
side = "left"

  [shot.numbers.group.column]
  at = [270, 960]

  [[shot.numbers.shape]]
  kind = "text"
  in = "column"
  text = "100 words"
  at = [0, -300]
  size = [440, 80]
  appear = { at = "hundred" }
```

`Examples/shots.liven` is the whole of it, six shots in three scenes over a script of about forty seconds. `Examples/shot-kinds.liven` shows the other kinds on the same tall frame: a lower third, a `pip` in a disc, `footage`, and a split on the top and then the bottom.

#### The two tables

`[shots]` says how the video is shot. Every key is optional, and a file with `[shot]` tables and no `[shots]` is a movie with shots with every default.

| Key | Value | Default |
|---|---|---|
| `shoot` | `"camera"`, a speaker on camera between the pictures, or `"voice-over"`, pictures alone under a voice | `"camera"` |
| `side` | the half a split's picture takes, `"right"`, `"left"`, `"top"` or `"bottom"` | `"right"` |
| `scrim` | `{ color, opacity }`, the veil an overlay draws over the speaker; `color` a role of the style or hex, `opacity` 0 to 1 | the style's ground color at 0.5 |
| `corner` | the corner a pip's window stands in, `"bottom-right"`, `"bottom-left"`, `"top-right"` or `"top-left"` | `"bottom-right"` |
| `inset` | a pip's window's height as a share of the frame's, 0.1 to 0.5 | 0.3 |
| `window` | a pip's window's form, `"rect"`, a rectangle with rounded corners, or `"disc"` | `"rect"` |
| `about` | a note on the whole video | none |

Each `[shot.<name>]` is one shot, and the shots run in the order the file writes them. A shot's name is letters, digits, `_` and `-`, and is neither `cut` nor `script`, which the prompt's `#script` names.

| Key | Value |
|---|---|
| `kind` | `"camera"`, `"graphic"`, `"split"`, `"overlay"`, `"pip"` or `"footage"`; required when shot to camera, and under a voice-over only `"graphic"` (its default) or `"footage"` |
| `note` | what the shot is, in a few words |
| `cue`, `on`, `edge`, `nth` | where it starts: the words it opens on, as a quoted marker takes them ("Narration", above) |
| `length` | in place of a `cue`: seconds the shot adds to the video, above 0; beside a `cue` with `edge = "end"`, the least seconds a silent shot runs ("A silent shot", below) |
| `side` | a split's own half, over `[shots].side` |
| `scrim` | an overlay's own scrim, merged over `[shots].scrim` key by key |
| `corner`, `inset`, `window` | a pip's own window, each over the `[shots]` key of its name |
| `board` | the frame its board shows on the Storyboard: a marker's name, as `board = "hundred"`, or seconds in the shot's own time, as `board = 1.5` ("A shot's board", below) |
| `camera` | its own camera, `[shot.<name>.camera]`, its keys over the movie's `[camera]`; refused in a `camera` or `footage` shot ("A camera", below) |
| `shape`, `group` | its things: `[[shot.<name>.shape]]` and `[shot.<name>.group.<g>]`, written as a movie's own are |

#### The six kinds

- **`camera`**: the speaker. Liven draws nothing, and the frame is transparent, so the footage shows through. It holds no things.
- **`graphic`**: a picture over the whole frame, on the style's ground. Each kind's name says what fills the frame. A file written before the kind took this name says `"scene"` or `"full"`, either of which is read as `"graphic"` and offered for upgrade.
- **`split`**: a picture on one half, on the style's ground there, beside the speaker on the other half, which is transparent. Its things are written in the half's own space from its top-left corner, `width / 2` wide for a `left` or `right` split and `height / 2` high for a `top` or `bottom` one, and nothing it draws strays onto the other half. A tall frame is split `top` and `bottom`, so each half keeps a usable shape.
- **`overlay`**: a picture over the speaker, on its scrim, which is drawn even with the ground left out, since it is the shot's own.
- **`pip`**: the picture on the whole frame, on the style's ground, with the speaker in a window the editor lays over it. The window stands in a `corner`, in from the frame's two edges by 0.04 of the frame's height; its height is `inset` of the frame's, and its width keeps the frame's proportions for a `rect`, with corners rounded by 0.08 of its height, or equals its height for a `disc`. Its things are written on the full frame, as a movie's are, and kept clear of the window. Liven draws nothing in the window: the video is the picture alone.
- **`footage`**: a picture filmed elsewhere, B-roll or a screen recording, which the editor cuts in. Liven draws nothing, and it holds no things. It is allowed under a voice-over, where there is no camera.

A lower third is no kind of its own: it is an `overlay` whose scrim is clear, `scrim = { opacity = 0 }`, with the name or title low in the frame, so the speaker shows whole above it.

In a movie with shots every thing is in a shot: a top-level `[[shape]]` or `[group.<g>]` is refused, as are `clear` and a `choreography` other than `"movie"`.

#### A shot's own time

A shot is written as a small movie of its own. Its things run on its time: `0` is the moment it starts, every marker it names reads from that moment, and the marker `cut` is its end, its length in its own time. `exit = { at = "cut-0.5" }` leaves half a second before the next shot, whatever the words make its length. From outside a shot, the Bingo function `shot_length("<name>")` gives a shot's length in seconds.

A shot's names are its own, so two shots may each have a `title`. Inside the shot a name is written bare, and its `in`, `clip`, `trace`, `of`, a move's `along` and a formula all read it so; from outside, the movie knows it as `<shot>/<name>`, as it knows a cast member's parts. A thing in a shot may not stand `on` an anchor, since it is already in the shot's group.

A shot is cut hard: an act still running when the next shot starts is not drawn from then on. A clock on a group inside a shot runs as any clock does, and what a clock refuses, such as a `[[go]]` that changes a thing under one that loops, is refused inside a shot too. The shot's own clock runs once, so a `[[go]]` written at the file's top level changes a thing in a shot, a pose or a face, named `<shot>/<id>` in `use` and timed on the movie's line, by seconds or a marker.

#### When a shot starts

A shot with a `cue` starts when its words are spoken. The first shot starts at 0 and takes no `cue`. A shot with a `length` adds that much time to the video, at the place it stands: before the next shot with a `cue`, or after the last word where none follows. Everything after it, every word and every quoted marker, is that much later than the words file says. Each shot ends where the next starts; the last ends at the movie's `end` where written, else after its `length`, else at the last word's end.

So, with shots `a` cued at 10.0 s, `l` with `length = 2` and `b` cued at 20.0 s: `a` runs from 10.0 to 20.0, `l` from 20.0 to 22.0, `b` from 22.0, and a marker quoting a word spoken at 25.0 lands at 27.0. A shot's name is a marker at its start, for anything that wants to name it.

A plain `length` belongs to a pause the take does not hold: a title before the first word, an end card after the last. Where the words are heard from a take rather than estimated, the take may already hold a pause where such a shot stands, and the shot would count it twice: the speaker holds the pause on camera and the shot adds its time after it. So `liven check` notes a plain `length` shot that stands after a pause of a quarter second or more in a heard take, with how long the pause is and the word it follows; make it a silent shot. The movie draws as it is.

#### A silent shot

A silent shot stands in a pause between two spoken words: a picture over the dead air an editor would cut, which still lasts as long as it is asked to. It is written with a `cue` on the word before the pause, `edge = "end"`, and a `length` beside them; a cue of several words names that word with `on`, since a cue lands on its first word:

```toml
[shot.delphi-card]
kind = "graphic"
note = "The oracle at Delphi"
cue = "make it better"
on = "better"
edge = "end"
length = 4
```

It starts as that word ends, and covers the take's pause, from the word's end to the start of the next word spoken. Where the pause is shorter than its `length`, it adds the difference to the video, at the place the next word starts, so the take is silent across the added time exactly as across a plain `length` shot's; where the pause is as long or longer, it adds nothing and runs the pause. With the word ending at 185.28 s and the next starting at 187.2 s, a `length` of 4 runs from 185.28 s to 189.28 s and adds 2.08 s. Like every shot it ends where the next starts, so the next shot is cued on the word after the pause; a next shot cued later leaves the words between spoken in the silent shot, which `liven check` notes and draws as it is. A silent shot that is the last shot runs on to the end of the words, so a word after its pause is spoken in it rather than cut off the video. A `length` beside a `cue` whose `edge` is `"start"` is refused: a shot that starts on a word's start is an ordinary spoken shot.

Before the first word or after the last a plain `length` is still the form, since no word stands before the pause or none after it; a silent shot cued on the last word covers no pause and adds its whole `length`.

It is refused, naming the shot and what it found:

- a shot whose words come before the previous shot's ("the shots run in the order the file writes them");
- a shot with no words after it and no `length`;
- a `cue` on the first shot, and a `cue` beside a `length` without `edge = "end"`;
- a `side` on a shot that is not a split, a `scrim` on one that is not an overlay, a `corner`, `inset` or `window` on one that is not a pip, and things on a camera or footage shot;
- an `inset` outside 0.1 to 0.5, and a `side`, `corner` or `window` that is none of its words;
- a shot's name that is also a `[beats]` name, and `cut` as a `[beats]` name;
- a `board` on a camera or footage shot, a `board` that is neither a marker's name nor seconds from 0, and seconds past the shot's length;
- an unknown key in either table, and `[shots]` with no `[shot]` table.

#### Scenes

A scene is a named section of a movie's shots, as in film: a run of shots. Each `[scene.<name>]` names the shot it opens on, and the scene runs from that shot up to the shot before the next scene's, in the shots' order, whatever order the scene tables are written in.

```toml
[scene.opening]
from = "open"
note = "The title, then hello"

[scene.story]
from = "numbers"
note = "The numbers and a thought"
```

| Key | Value |
|---|---|
| `from` | the shot it opens on, by name; required |
| `note` | what the scene is, in a few words |

Scenes are optional: a movie with shots and none reads, draws and exports as it would without them, and a shot before the first scene's `from` is in no scene. A scene's name is letters, digits, `_` and `-`, and is neither `script`, which `#script` in a prompt names, nor a shot's name. A scene changes nothing a movie draws: it groups the shots wherever they are shown.

It is refused, naming the scene and what it found: a `from` that is missing or names no shot, two scenes that open on the same shot, a scene named `script` or like a shot, an unknown key, and `[scene]` tables in a movie with no `[shot]` table.

#### The camera's cards

Where the speaker will be, a still or a render with `--cards` draws a card in place of the transparent frame: the style's second ground (else its ground) with a rule inset from its edges, the shot's number and name, its first words in quotes and its length. A camera shot has its card over the whole frame, a split on the speaker's half, an overlay under its scrim and its things, and a pip in its window, over the picture, clipped to the window and outlined. A footage shot's card reads Footage with its note. It is off by default, so a shot's picture is written clean; the app turns it on where the video is watched.

#### A shot's board

A storyboard shows each shot as one board, a picture of it at one frame, the board frame. By default Liven chooses it: the fullest frame of the shot, not its last, the moment the last of its things has landed (flown in, appeared, typed or drawn) provided nothing has yet started to leave; else the frame just before the first thing leaves; else the shot's last frame. A camera or footage shot's board is its card, the same on every frame, so it is its first.

`board` chooses the frame instead. A marker's name pins it to that marker, so the board follows the words when the take is retimed; `cut` is the shot's end. Seconds pin it in the shot's own time, from 0 to its length. Either way the board is the first frame at or after that moment.

```toml
[shot.numbers]
kind = "split"
cue = "three numbers tell"
board = "six"        # the moment the third number lands
```

A camera or footage shot takes no `board`, since its board is its card, and seconds past the shot's length are refused. A name that is no marker inside the shot is a note, not a refusal: `liven check` says so, and the board shows the frame Liven chooses, as if no `board` were written. `board` changes nothing a movie draws: it is read only by the storyboard.

#### The commands

```bash
swift run liven transcribe Examples/shots.liven
swift run liven shots Examples/shots.liven
swift run liven still Examples/shots.liven --at 20 --cards --out /tmp/shots.png
swift run liven storyboard Examples/shots.liven --out /tmp/shots.storyboard.png
```

`liven shots <movie>` loads the movie as `check` does and prints its shots, one line each: its number, kind and name, its start and end and its length, the half a split takes and the corner and form of a pip's window, `(adds time)` for a plain `length` shot and, for a silent shot, the pause it covers and the time it adds, as `(silent: covers 1.92 s, adds 2.08 s)`, its first words in quotes (its note where it has none), and `empty` for a shot other than a camera's or footage's that holds nothing. Each scene's line stands before its first shot: its name, its shots by number, its start and end, and its note. Its first line says how many shots, in how many scenes where there are any, how the video is shot, where it ends, and whether the times are estimated from a speaking rate. It takes `--words <file>`, and fails for a movie with no shots. `liven check` carries one line of the same, the shots counted by kind, the silent ones and the scenes counted.

`liven storyboard <movie>` draws the movie's shots as one picture of boards, one a shot in reading order, every board the same size whatever its shot's length, on a gray sheet under a head that names the file, the count of shots and the video's length. Each board is its head (number, kind and name), its picture (the movie at its board frame with the camera's cards on, or a broken shot's reason in the picture's place), its length bar drawn against the longest shot's, with a tick at each marker inside the shot, the pin where the board frame stands, hollow where Liven chose it and solid where `board` pins it, and the length at its right end, and its caption, the shot's note and then the words spoken across it. The movie is read leniently, as the app reads it, so a shot whose cue lands on no word still has its board. It writes `<movie>.storyboard.png` beside the movie unless `--out` says where, prints a `note:` for each `board` that names no marker inside its shot, and takes the load options `render` does: `--style`, `--styles`, `--library`, `--props`, `--moves`, `--fonts`, `--behaviors`, `--bingo`, `--bind`, `--data` and `--words`. It fails for a movie with no shots.

#### Exporting the shots for an editor

Liven stops at its own pictures: it writes the shots it draws, a list of every shot and a guide of the whole video, and the editing, the camera's footage cut in, is done in an editor. `liven export-shots` writes all three into one folder, and the app's File, "Export Shots…" does the same:

```bash
swift run liven export-shots Examples/shots.liven --out "/tmp/shots export"
swift run liven export-shots Examples/shots.liven --out /tmp/list --no-movies --no-animatic
swift run liven export-shots Examples/shots.liven --out /tmp/shots --codec hevc --no-animatic
```

The folder holds:

- **A video for each shot Liven draws**, at the movie's full frame, so it drops onto the editor's timeline in place, with no card and no slate: a `graphic` shot is the whole frame on the style's ground, a `split` its half with the camera's half transparent, an `overlay` its scrim and content with the scrim's opacity in the alpha, and a `pip` the whole frame, opaque, with nothing in its window, since the editor lays the speaker there. A `camera` shot has no video, nor has a `footage` shot, which comes from elsewhere, and nor has a drawn shot that holds nothing yet or one too short to hold a frame; the report names each. Every frame of the video belongs to exactly one shot, the one whose stretch holds the frame's time, so the videos and the camera's shots laid end to end are the video, no frame dropped or doubled. The videos are ProRes 4444 with alpha unless `--codec` says otherwise.
- **The names.** A video is `<number>-<name>`, the number its shot's place among all the shots, camera shots counted, with as many digits as the last shot's number needs and at least two: `01-open.mov`, `03-numbers.mov`. So the folder sorts in the shots' order, the gaps in the numbers are the camera's shots, and a video's name matches its row in the list.
- **The shot list**, `shots.md` to read and `shots.json` for a program: one row a shot, camera shots included, with its number, its scene where the shots have scenes, its kind, name, note, its in, out and length, its video's name, and the lines spoken in it. For a camera shot the lines are what is said to camera, so the list is the shooting script too. A pip's row gives its window, where the editor lays the speaker, as a box in the frame's pixels from its top left with its corner and form; a footage shot's says its video comes from elsewhere. An in is a shot's first frame and an out the frame after its last, written as non-drop frame timecode at the rate rounded to whole frames and as seconds, the exact time a video at that rate stamps the frame. Where the shots have scenes, the list's head names each with its note and its first and last shot, and the table has a Scene column. Where the words are estimated from a speaking rate, the list says so at its head.
- **The animatic**, `animatic.mp4`, the whole video as one H.264 video with the camera's cards on, to lay on a track as a guide: a camera shot is its card, a split shows the card on the camera's half, an overlay its scrim and content over the card, a pip its picture with the card in its window, a footage shot its own card, and a drawn shot that holds nothing yet a card with its note. Before every shot stands a one-second slate: the cast's `clapperboard` in the movie's manner on the style's ground, clapping once, with the shot's scene where it is in one, its number, kind, name and note set under it. Where `[narration]` names a take and the words were heard from it, the take is its sound, silent under each slate and under the time a `length` shot adds and taking up where it left off; with no take, or words that are an estimate, the animatic is silent and the report says why.

**Two timelines.** The slates make the animatic a second longer for every shot, so the list writes each shot's in, out and length twice: on the video's own timeline, which the shots' videos are cut on, and on the animatic's, where shot number `n` starts `n` slates later and its slate one slate before that.

`--no-movies`, `--no-list` and `--no-animatic` leave a part out. The command takes the load options `render` does: `--style`, `--styles`, `--props`, `--moves`, `--fonts`, `--behaviors`, `--bingo`, `--bind`, `--data` and `--words`. Everything is read and planned before anything is written, so these are refused with nothing written: a movie with no shots, nothing chosen, H.264 for the videos where a split or an overlay is to be written, since H.264 has no alpha and would fill what must be transparent with the ground (a pip's video is opaque, so H.264 serves it), and `--codec` with `--no-movies`. A failure part way removes what the export wrote. It ends on a report: the videos in their format, the camera's shots and the footage with no video, each shot left out and why, the list, the animatic and whether it carries its take, and whether the times are estimated.

### A camera

A movie is drawn flat, the frame seen face on, until it states a camera. A movie that states `[camera]` is seen through a lens: the frame is the picture plane of a world in depth, things stand in front of it and behind it ("The world: depth, plane and stand", below), and the camera may stand anywhere, look anywhere and move.

```toml
[camera]                       # the movie's; [shot.<name>.camera] is a shot's, its keys over the movie's
at = [540, 960, 1500]          # where it stands, in the world: x right, y up, z toward the viewer
look = [540, 960, 0]           # the point it looks at
lens = 50                      # focal length in mm, on 35 mm film across the frame's longer side; more than 0
roll = 0                       # degrees, counter-clockwise
kind = "perspective"           # or "orthographic"
view = "room.wide"             # a set's view: gives at, look, lens, roll and kind; a key written beside it wins
aperture = 12                  # how blurred, in px at 1080, a thing far behind the focus is drawn; 0 by default, everything sharp
focus = 1500                   # the distance from the camera, along its line of sight, drawn sharp; its look by default

move = { at = 1.0, dur = 2.0, to = [540, 900, 700], look = [540, 800, -600], lens = 35 }

[camera.frame]                 # formulas worked out in each frame, after the moves
look = "= [540 + 40 * sin(t), 960, 0]"
```

A point in the world is three numbers, x right, y up and z toward the viewer, in the frame's units, with the frame laid on z = 0: its top left corner is `[0, H, 0]` and its bottom right `[W, 0, 0]` for a frame `W` by `H`. So a camera's y runs up where a flat thing's `at` runs down.

**The defaults** make a bare `[camera]` see exactly the flat picture: `look` is the frame's middle, `[W/2, H/2, 0]`; `lens` is 50; `at` is straight in front of the middle, `[W/2, H/2, max(W, H) · lens / 36]`, as far back as lays the film's 36 mm across the frame's longer side on the picture plane; `roll` is 0 and `kind` is `"perspective"`. A movie that adds `[camera]` and nothing else is drawn as it was, line widths and all, and changes only as its keys move. Under `"orthographic"` the lens still says what is seen: the height a perspective lens of that focal length sees at the distance from `at` to `look`.

`at` and `look` are three numbers and not the same point, nor nearer to each other than 0.001 px, where a move or a formula brings them as where they are written; `roll` is reduced to its remainder of 360 before it is used, so a huge roll is the turn it ends on; `lens` is more than 0; `kind` is one of its two words. Every value is read before any formula is worked out, so a `=` value is refused on `at`, `look`, `lens`, `roll`, `kind`, `aperture` and `focus` and anywhere in a `move`: a camera's values in time are a `move`'s or `[camera.frame]`'s. A key outside these ten is refused.

**In time** a camera moves by the means everything else does:

- **`move`**, one table or a list, timed as a thing's move is: `at`, a time or a marker, `dur`, the style's move when left out, and `ease`, any curve, the in-out cubic when left out. `to` is where the camera arrives, with `look`, `lens`, `roll`, `aperture` and `focus`, or a `view`, with any of them beside it winning; a move gives at least one of the seven. Each key a move gives is eased from where it rests to the move's value and holds there; a key it does not give stays where it was. So a push is a move with `to`, a pan a move with `look`, a zoom a move with `lens`.
- **`[camera.frame]`** sets `at`, `look`, `lens`, `roll`, `aperture` or `focus` by a formula in each frame, after the moves, `pose` the value the moves gave the key. It reads `t`, the movie's markers and its `bingo` block, and where a thing stands in the world: `world('<name>')`, `joint`, `joint_turn` and `joint_frame` of a use in depth, and the route readers. So a camera follows a walker by `look = "= joint('walker/chest')"` and `at` a fixed offset from it, and a focus stays on it by `focus` worked out from the same read. The readers that answer on a thing's own plane, `at(…)`, `size(…)`, `tilt(…)`, `along(…)` and the rest, are refused to a camera with the reader to use instead, and so is `joint_seen`, which is the camera's own picture. A formula that reads a thing is checked at every frame of its camera's stretch once the things are made, and refused with its moment where it fails, gives the wrong kind or brings the camera to where it looks. A camera that follows a thing whose place needs the camera, a billboard's or a held thing's joints, a `joint_seen` or a cast shade across planes, is refused when the movie is read, the chain of reads named.
- **A go to a view**: a top-level `[[go]]` with `view` in place of `to` and `use`, and `at`, `dur` and `ease`, as `view = "room.close"`, moves the camera to the set's view at that time. It belongs to the camera of the shot its time falls in, or the movie's, and a go to a view where no camera stands is refused.

A camera's `kind` never changes in time. Its `aperture` and `focus` move as its other keys do: a `move` eases them, so a rack focus is a move with `focus`, and `[camera.frame]` sets them by formula. A camera's moves stir the whole picture in their stretches, a `[camera.frame]` formula that reads the time the whole movie, and one that reads things only where what it reads stirs, so a camera that follows a walker stops when the walker stops; a moving camera costs what a moving thing over the whole frame does.

Under a moving camera a frame is held by how it looks, never byte for byte: the painter keeps what it cut for a neighboring scale step, so a frame drawn after others may differ from the same frame drawn alone in a few pixels by a few levels, which no viewer sees. `FramesAtOnceTests` holds `Examples/camera-push.liven` drawn on many threads at once to the frames drawn alone by `LookTolerance.standard`, as a look is held.

**Focus.** A camera with an `aperture` above 0 draws what stands at its `focus` sharp and blurs the rest by how far it stands from it: a pixel whose depth is `s` from the eye is blurred by `aperture × |s − focus| / s` px at 1080, held to 24, so a thing far behind the focus is blurred by about the aperture and a thing near the eye more, up to the most. `focus` is a distance from the camera along its line of sight, more than 0, and by default the distance to its `look`, which it follows as the camera moves until a `focus` is given. Each pixel's blur weighs its neighbors by their own depth, so a sharp thing's edge does not smear into a blurred ground behind it. It is in every picture, the Stage's included. `aperture = 0`, and a movie with no camera, draw exactly the picture they did and keep no depth for it. A negative aperture and a focus at or below 0 are refused, as written and where a move or a formula brings them. `liven check`'s `camera:` line names the aperture and the focus where an aperture is stated.

**A shot's camera.** In a movie with shots, `[shot.<name>.camera]` is a shot's own: its keys stand over the movie's key by key, a `move` it gives replaces the movie's, and it runs on the shot's own time, from the shot's start, as the shot's things do. A shot that gives none takes the movie's, also on the shot's time. A `camera` or `footage` shot takes none: a real camera films it, and a `[shot.<name>.camera]` there is refused. A split's camera sees the whole frame, and its half stays a cut of the picture, so the default camera's vanishing point is the frame's middle and not the half's; give the split its own camera, with `at` and `look` over its half, where that is wrong for it.

**Near and far** are worked out in each frame, never written: the far limit is four times as far as the farthest corner of the resting world is from the eye, the resting world taking in every route a use rides with the rider along it, and never less than the frame's diagonal, and the near limit is the far one over 50,000. A thing more than that, four times the resting world's reach, from the eye is cut. So is a thing that flies in from far beyond the world as it rests.

**What stays the picture's.** The style's ground, the camera's cards, an overlay's scrim and a pip's window are the picture's, not the world's: each is drawn square to the camera, filling the frame as it does flat, whatever the camera does. A poster of panels is flat, so a movie with a `[camera]` shows one frame as its poster.

`liven check` says what the camera is on a `camera:` line: its kind and lens, as `camera: perspective, 50 mm`, or the view it is seen through, as ``camera: the view `room.wide` ``, with how many shots give their own. `Examples/camera-push.liven` pushes from a room's wide view to its close one and back by two gos.

### The world: depth, plane and stand

Under a camera every thing stands somewhere in the world. Three keys say where and how, on a shape, a group, a use and a cast member's part:

| Key | Takes | Default | In time |
|---|---|---|---|
| `depth` | a number, positive away from the viewer, in the units of the space its `at` is written in | 0 | a `move`'s `depth`, a state's, `frame.depth` |
| `plane` | `"front"`, `"up"`, `"down"`, `"left"`, `"right"` or `[x, y, z]`, not all 0 | `"front"` | fixed |
| `stand` | `"card"`, `"billboard"` or `"held"` | `"card"` | fixed |

- **`depth`** is how far behind the picture plane a thing stands, times the scale of the groups above it: `depth = 400` on a top-level thing stands it 400 units back, and on a thing in a group scaled by 0.5, 200. `at` stays two numbers, the place on the thing's own plane. A `move` with `depth` arrives there and holds, eased as its `to` is; a move without it leaves the depth where it rests.
- **`plane`** turns a card to face a way in the world, about its own `at`, by the shortest turn that takes `front` to it. So a floor, `up`, is drawn as seen from above with its far edge at the top; a ceiling, `down`, with its far edge at the bottom; a left wall, which faces `right`, with its far edge at its right. `[0, 0, -1]`, facing away, turns about the upright. A plane inside a mirrored group turns with the mirror, so a left wall becomes a right wall.
- **`stand`** says how a thing faces the camera. A **card** is flat art laid on its plane, and cants and narrows as the camera moves about it. A **billboard** stands at its place in the world and turns about the upright to face the eye, so it is seen from the front however the camera stands, and grows and shrinks with its distance: a figure that walks toward the camera. A **held** thing faces the camera square and keeps its written size wherever it stands, as a label does. What is above a billboard or a held thing places it and does not tilt it.

`plane` beside `stand = "billboard"` or `"held"` is refused, since such a thing faces the camera; so is a `stand` inside a billboard or a held thing, which already faces it. `depth` and `plane` inside one are allowed and compose. Neither `plane` nor `stand` takes a formula or a state; a `=` value there is worked out once, when the movie is read. Under no camera the three keys are read and checked and draw nothing differently, and `liven check` notes it once.

Depth composes as places do: a group's depth and plane carry everything in it, and a thing's own are laid over its group's. `Examples/props/room.toml` is a room built so, five planes of a cast member, each a part with its own `plane` and `depth`.

**"In the frame" means on the thing's plane.** A thing's pose, outline, clip, trace, light edge and lamp are worked out flat exactly as in a flat movie, and lie on the thing's own plane; only the picture carries that plane into the world. So `at`, `size`, `along`, a `clip`, `on` and `floor` all answer in the frame's coordinates on the plane of the thing they read. A formula on one plane that reads a thing on another gets numbers from the other plane, which is seldom what was meant: `liven check` notes a `frame` formula, a `clip`, a `trace` or a move's `along` that names a thing standing on another plane. A thing's place in the world is read by `world('<name>')`, which no camera changes; only `joint_seen` reads the camera.

**What is in front.** Things that share a plane keep their listed order, as they do flat, and `z` sorts them as it does flat. Planes are ordered by depth, far to near, and where planes cross the depth settles it. Two things that are both not opaque and cross, and a faded plane with a faded thing on it, are ordered by their middles' depths, which can be wrong where they cross: keep what is faded off what it would cross.

**Lines.** A line drawn on a card narrows with it under a camera, cut in its plane, so a thing that comes toward the camera grows whole, its lines with it. A held thing's lines keep their written width on the picture.

**The style's shadow** stays what it is flat, an offset in the picture's pixels whatever a thing's depth; a set states a light, under which it is not drawn ("Light: a scene's own", below).

A cast member's form, its `shed_below` and its line factor are chosen from its written `size` and the groups above it when the movie is read, as they are flat. The camera changes none of them, so a sprite does not change its form as the camera nears it.

`Examples/walk-in-depth.liven` walks a billboard from a room's back mark to its front one, growing as she comes, with no scale written.

`Examples/follow-in-depth.liven` walks the depth mannequin along a route across the same room's floor, its true shadow on the floor, followed by a camera whose `look` and `at` read its chest.

### Physics

A thing may be simulated from a moment on: from then its place is worked out
step by step from forces, collisions and rules of its own, rather than read
from its acts. So a frame is a function of its time and the file, no longer
of its time alone. The simulation is worked out once, when the movie is read,
and kept, so every frame is still a lookup and a movie draws the same every
time it is drawn.

A simulated thing may stand under no clock but a `once` with a positive
`speed`, since a simulation runs one way ("Clocks", above).

The movie says what its simulated things share in `[physics]`:

```toml
[physics]
gravity = [0, 1800]          # px/s², downward; none by default
rate = 120                   # steps a second, a whole number from 10 to 1,000; 120 by default
walls = ["bottom", "left", "right"]   # the frame's edges a colliding thing stays inside; true for all four
planes = ["room/floor"]       # the shapes a thing simulated in depth bounces off ("Physics in depth", below)
```

A shape, a group or a sprite is simulated by its own `physics` table:

```toml
physics = { from = "drop", mass = 2, drag = 0.3, collide = { bounce = 0.7, friction = 0.1 } }
physics = { gravity = [0, 260], spring = { to = "anchor", stiffness = 40, damping = 4, length = 80 } }
physics = { flock = { radius = 120, separation = 1.2, speed = 300 } }
physics = { pushed = false, collide = true }   # a floor or a paddle, moved by its acts
physics = { state = { heat = 0 }, step = { heat = "= heat + dt", velocity = "= pose * (1 - 0.2 * dt)" } }
```

| Key | Value | Default |
|---|---|---|
| `from` | when the simulation takes it: seconds, a marker, or a marker and an offset | 0 |
| `until` | when the simulation hands it back to its acts: seconds, a marker, or a marker and an offset, after `from` | none: to its end |
| `mass` | a number above 0 | 1 |
| `gravity` | a point in px/s², in place of the movie's | the movie's |
| `drag` | a number from 0, per second | 0 |
| `spring` | a table, or a list of up to 8: `to` (a thing's name, or a point in the thing's own space), `stiffness`, `damping`, `length`, each from 0 | 50, 5, 0 |
| `collide` | `true`, or `{ bounce, friction }`, each from 0 to 1 | 0.5, 0.2 |
| `body` | `{ radius = r }` or `{ box = [w, h] }`, in place of its shape's | its shape's |
| `flock` | `true`, or `{ radius, separation, alignment, cohesion, speed }` | 120, 1, 1, 1, none |
| `pushed` | `false`: moved by its acts, colliding | true |
| `state` | its own values, by name, at their starting values: numbers or points | none |
| `step` | formulas, each replacing `place`, `velocity` or a `state` value at every step | none |
| `depth` | `true`: simulated in depth as well, a sphere bouncing off `[physics] planes` ("Physics in depth", below) | false |

**The handover.** Its acts own a simulated thing until the first step at or
after `from` at which they have it in the frame. There the simulation takes
the place its acts gave it and the velocity they were moving it at, over the
step before. From then it owns the thing's place, an `exit`'s or an
`accent`'s offset included; its acts keep its size, tilt, opacity, paint,
draw, blink, typing and leaving, so a spark can fade and be `gone`. A move
with `gone = true` still takes it out of the frame, which is how a particle
ends.

**Handing it back.** With `until`, the simulation lets the thing go at the
first step at or after that moment, and its acts own it again from there.
It is at rest where the bake left it: its velocity is dropped, so `vel`
reads `[0, 0]`; it is no longer a body, so nothing collides with it,
`overlaps` reads 0 and a ball still falling passes through it; and the bake
works it out no further, so a movie whose simulated things all have an
`until` is baked only to the last of them. Its acts carry on from where it
lay: an `exit`, an `accent` or a `move` that starts after `until` moves it
from that place, a `move`'s `to` taking it from there to the place it
names. A touch it made before `until` is kept, so `hit` still answers.
`until` is written, never found: to hand a thing back once it settles, read
when it settles with `liven trace` or the graph lane under its row in the
app, and write that moment, a marker or a time, as its `until`.

**The steps.** Step `k` is at `k / rate` seconds exactly, counted from 0,
and every simulated place is in the frame's pixels, so things in different
groups and cast members collide with each other, and moving one thing's `from`
moves no other thing's steps. A frame between two steps stands between
them, on the straight line. So a movie drawn at 24, 30, 60 or 29.97 fps puts
each simulated thing at the very same place at every time the rates share.
Each step, worked out from the state at the end of the one before:

1. A thing whose handover is now takes its place and velocity from its acts.
2. Every other simulated thing adds up its forces and moves: its velocity
   first (`v += a · dt`), then its place (`p += v · dt`).
3. Colliding bodies are pushed apart.
4. Each thing's `step` formulas replace the values they name.

Every force and every formula reads the state the step began with, so the
order of the file changes nothing.

**Forces.** `gravity` adds itself to the acceleration, whatever the mass.
`drag` takes away `drag · v`. A `spring` pulls toward its `to`, a thing's
place a step ago or a point: `(stiffness · (distance − length) · toward +
damping · (its velocity − v)) / mass`, with a point's velocity 0. A thing
`flock`s with the other copies of its own `each` that flock, under the same
group: each copy within `radius` of it is a neighbor; it moves away from
them, the nearer the harder (`separation · 800 · Σ unit(p − q) · (1 − d /
radius)`), toward their mean velocity (`alignment · 2 · (mean v − v)`) and
toward their mean place (`cohesion · 1.5 · (mean q − p)`), in px/s², and
`speed` caps how fast it goes. `flock` on a thing made once, or by no
`each`, is refused.

**Bodies and collisions.** A colliding thing's body is a circle for a `disc`
(half the larger side of its size now), an unturned box of its width and
height now for a `rect`, and for any other shape or a group a circle round
its outline's bounds now; `body` sets a radius or a box instead. A body is
centered on its outline's box, so it shrinks with a shrinking spark. Bodies
are resolved in four passes, pair by pair in a fixed order: they are pushed
apart, the lighter further, then their speeds toward each other bounce back
by the larger `bounce`, and their sliding is slowed by their `friction`: a contact takes away at most `friction` times the speed its bounce turns back, and never more than the sliding speed, so a body slides the same way at any `rate`, and one at rest on a floor, closing slower than gravity adds in two steps, takes no bounce and stays at rest. Bodies are tested only at each step, so a body fast enough to cross a thin one between two steps passes through it: raise `[physics] rate`, or make the thin one thicker. A
thing moved by its acts that collides is written `pushed = false`: it
pushes and is never pushed, like a floor or a paddle, and takes only
`collide` and `body`. `walls` are the frame's edges, which a colliding
simulated thing bounces off by its own `bounce` and `friction`.

**Its own rules.** `state` gives a thing values of its own, carried from step
to step, and `step` gives formulas that replace `place`, `velocity` or a
`state` value at every step, after the forces, so a rule has the last word.
A step formula reads `dt`, a step's length in seconds; `t`, the step's time;
`place` and `velocity`, in the frame's pixels; each `state` value by name;
and `pose`, what the forces and collisions gave the key this step (for a
`state` value, its value before). Each is the value at the end of the step
before. The readers work in a step too, in the frame's space, a step ago. A
`state` name may not be one of these, a reader, a word of Bingo's, or a
`let` or `fn` of the file.

**Reading a simulation.** `at`, `size` and `tilt` reach a simulated thing as
they reach any other: a `frame` formula reads where the simulation has it.
`vel('name', k)` is how fast a thing moves, a point in px/s in the reader's
space: a simulated thing's from the simulation, any other's from its place
1/120 s ago against its place now, whatever the movie's rate. A thing may
read its own, which is then the speed its acts give it. A formula that reads
`vel` stirs while the thing it names does, and the whole movie only where
that thing is simulated. `hit('a', ka, 'b', kb)` is when two colliding bodies first
touched, or the movie's end plus one second if they never do, so `t >
hit('ball', 'floor')` is true from the touch on; one of the two must be
simulated. `overlaps('a', ka, 'b', kb)` is 1 while their bodies overlap now.
A ball may fade from the moment it lands, or turn to face where it goes:

```toml
frame = { opacity = "= if t > hit('ball', 'floor') then 0.4 else 1", tilt = "= angle(vel('ball'))" }
```

None of the three is a reserved name: a file whose `bingo` block defines a
`let` or `fn` `vel`, `hit` or `overlaps` keeps its own.

`ago` and `at_time` read a simulated thing's past from the bake, between
steps as a frame does; before its handover, its acts' place. In a step
formula a moment falls on the step it lands in and reads the simulation as
the step before it ended, as the step's own names do: `place`, `velocity`
and each `state` value, and every reader a step ago. A step formula may
never read ahead of its own step: a moment after it is refused, as
`a moment no later than this step`.

**What it may not read.** The simulation reads only its own state and
things moved by their acts alone. So a step formula, a spring's `to`, a
pusher, a simulated thing's own groups and a colliding thing's `frame.size`
may not reach a thing whose place is worked out from the simulation,
through any read, group, `op` or `along`; such a read is refused when the
movie is read, naming both things and the way between them. A `frame`
formula of a thing moved by its acts may read a simulated thing freely, and
a copy's `frame` may read its mates'.

**Refused when the movie is read**, each naming the value, as
`` `shape[3].physics.drag` ``: a key the tables above do not list; a value
of the wrong kind or out of its range; `pushed = false` with anything but
`collide` and `body`, or without `collide`; a simulated thing in a simulated
group, at any depth; a spring's `to` naming no thing, or itself; `frame.at`
or `tuck` on a simulated thing, whose place is the simulation's; an `until` at or before its `from`; a `step`
key that names nothing it carries, or a value under `step` that is not a
formula; `hit` of two things not both colliding, or neither simulated. A step
formula that fails at some step stops the movie with the step it failed at:
`` `shape[3].physics.step.velocity` is `= …`: … at t = 2.03 s (step 243) ``.
A spring, a drag or a spring's `damping` too strong to be worked out stably at
the movie's `rate` is refused, naming the thing and the least `rate` that
holds it, as `` `ball.physics`: its spring is too strong to be worked out
stably at 120 steps a second … `[physics] rate = 121` holds it ``; a heavier
thing is held where a light one is not. A simulation that leaves the numbers,
a place more than a million pixels outside the frame or no number at all,
stops the movie with the thing, the moment and its likely cause, rather than
stopping the program.

**Baked once.** The simulation is worked out when the movie is read,
`liven render`, `liven export` and `liven check` to its end, and
`liven still --at 6` only as far as second 6. Its every step is kept while
its things times steps stay under two million; past that, the whole state is
kept every so many steps and the steps between are worked out again when a
frame asks, to the same bits. A movie with no simulated thing is read and
drawn exactly as before. In the app, the simulation is worked out off the
main thread, and the window keeps the frames it has meanwhile ("The app").

### Materials: what a thing is made of

A material says what a thing is made of, and so how it behaves when it
meets another: how much speed it gives back, how it grips, how far it
gives and how that ends, and how heavy it is. It also says how a mesh with
the lit finish looks where the mesh writes nothing of its own (its look,
below); it gives no other kind of thing a color, a tone or a shine.

**The five numbers.** A style writes its materials as `[material.<name>]`
tables beside its palette; a movie may write its own, over its style's by
name. A key a table leaves out is the neutral value, which is how a body
with no material behaves:

| Key | What it says | Range | Left out |
|---|---|---|---|
| `bounce` | how much speed it gives back as one side of a contact | 0 to 1 | 0.5 |
| `friction` | how much it grips as one side of a contact | 0 to 1 | 0.2 |
| `give` | how far it deforms, as a share of its size: under its own weight at rest, and in proportion when struck | 0 to 1 | 0 |
| `ring` | how a deformation ends: 0 eases back once, 1 wobbles past true several times | 0 to 1 | 0 |
| `weight` | how heavy it is beside other things of its size; 1 is what a body with no material weighs | above 0 | 1 |

```toml
[material.rubber]
bounce = 0.85
friction = 0.9
give = 0.06
ring = 0.4
weight = 1
```

**Its look.** A table may also write the lit finish's keys, which a mesh
with `finish = "lit"` made of it takes where the mesh writes none (see
"The lit finish", above): `color` and `opacity`, then `highlight`,
`highlight_size`, `scatter`, `scatter_color`, `mottle`, `mottle_size`,
`grain`, `grain_size`, `sheen`, `sheen_color` and `wet`, each in the range
the mesh's own key takes. A color is a role of the style or a hex. A look
key left out is the lit finish's neutral value: no scatter, mottle, grain,
sheen or wet, a plain highlight, full opacity and a white sheen. A mesh's
own key always wins, and a mesh with no lit finish takes nothing of it.
`mottle_size` and `grain_size` are px of the member's own space, as a
mesh's are, and the library's numbers are for a member about 120 px tall:
a member drawn far larger or smaller writes its own sizes.

Seven more look keys belong to the real end of a material (below), each 0
to 1 and 0 for none, so a look that writes none draws as it always did,
and each read on a lit mesh as on a material, the mesh's own winning:

| Key | What it does |
|---|---|
| `anisotropy` | stretches the highlight across the pattern's way, or the grain's (`grain_way`, else the loft's axis): brushed metal, satin, a fiber's sheen; at 0 the highlight is round |
| `coat` | a clear coat's highlight, lit by the surface before any bump, so varnish and polish stay glassy over pores and figure; grows toward grazing by Fresnel |
| `coat_size` | how broad the coat's highlight is |
| `fresnel` | how far the highlight and the fills grow toward grazing |
| `reflection` | a reflection of the light's `sky` above and its own shade below (the sky at 0.3 in linear light), weighted by Fresnel: polished marble and varnish read mostly by what they reflect. A material may write it only under `real`, so the dial moves it from none |
| `wear` | eases what stands proud, an edge with a tight bend at rest, toward a worn tone, and grimes what is closed in (low occlusion); broken up by noise |
| `wear_color` | the worn tone; the color lifted in lightness where it writes none |

**Patterns.** A material may carry a pattern, worked out where the mesh
is painted, at every pixel and at any size: `pattern = { kind = … }` in
its table. A lit mesh made of it wears it; a toned mesh, art over a mesh
and every other kind of thing do not. There are four kinds:

| Kind | What it is | Laid |
|---|---|---|
| `rings` | a log's growth: its rings about a pith, with latewood, sapwood, pores, rays and up to eight knots | in space |
| `veins` | sheets of vein through a stone, warped, swelling, with veinlets, a cloud and depth | in space |
| `weave` | threads in a sheet, plain, twill or satin, with slubs, dye streaks and fuzz | on the surface |
| `cells` | cells for granite, sandstone, terrazzo and pebbled leather, a palette of up to four and creases | in space |

A pattern laid in space is a field in the member's own space, read where
the surface stood at rest, so it goes with the surface as it bends, turns
and moves, and a block of wood shows end grain on one face and long grain
on another, as a real one does. One laid on the surface is laid by the
mesh's own lengths round and along it, so a weave follows a sleeve; a cage
has no such lengths, and is laid by its chart ("A cage's chart"), a
surface pattern on a cage with no chart refused when the movie is read.
`place = "space"` or `"surface"` overrides a kind's own
placement, and `seed` chooses one board of an oak from another; a mesh's
seed is worked from its name already, so two uses of one member are two
boards with nothing written.

Every kind takes three weights, each 0 to 1: `color_share`, how much of
the pattern's color is laid on the material's; `bump`, how far its slope
tilts the light; and `gloss`, how far it moves the highlight's size and
strength. A pattern drives the light as well as the color: its bump tilts
the shading normal and moves no point of the surface, and its way, a
fiber's or a warp's, is the way `anisotropy` runs across. Where a pattern
is given, `mottle` and `grain` are read along it, so a wood's streaks follow
its rings.

Every feature fades to its own mean as it shrinks: a ring, a pore, a vein,
a thread or a cell is whole at 4 px of the picture and gone at 2, and a
bump that fades widens the highlight instead, so a twill seen small is the
cloth's own matte color and nothing shimmers as it moves.

`liven materials` prints each kind's keys with what each means; they are,
by kind:

- `rings`: `pith` and `way` (a point on the pith and the way it runs, in
  the member's space), `lean` and `bend` (how it leans and bows along its
  length), `width` (a ring, px), `spread` (how ring widths vary), `waver`
  (a strength an octave), `latewood` and `latewood_edge`, `early_color` and
  `late_color`, `sapwood` and `sapwood_color`, `pores`, `pore_length` and
  `pore_dark`, `pore_size` (a pore's width across, a share of the ring where
  it is left out), `rays`, `ray_length` and `ray_dark`, `taper` (how far a
  ring's radius grows a px along the pith, so a face along it shows one
  cathedral), `knot_flow` (how many of its own radii round a knot the
  trunk's rings swirl into an eye; written, a knot's rise is measured along
  its own way, so a face meets it stretched by 1 over the sine between
  them), and `knot_1` to `knot_8`, each `[along, round, rise, size, start,
  dead]` and, as a seventh number, its `check`, how dark a split along the
  grain through its heart is.
- `veins`: `way` (the way the sheets face), `spacing`, `veins` (a count a
  spacing), `warp` (a strength an octave), `width`, `swell`, `dark`,
  `vein_color`, `veinlets`, `veinlet_angle`, `veinlet_reach`, `cloud`,
  `cloud_size`, `depth`, `ground_color`, `ground`, `breaks` (how far a
  vein's strength falls along it, down to gaps), `bands` (the stretch
  between two bands the veins gather into, clear stone between),
  `band_width` and `band_cloud` (how far a band is clouded toward the vein's
  color). The bands' layout never moves with `real`; `breaks` and
  `band_cloud` do.
- `weave`: `weave` (`plain`, `twill` or `satin`), `twill_count`,
  `twill_angle`, `pitch`, `turn`, `scale`, `warp_color`, `weft_color`,
  `profile`, `slubs`, `streaks`, `fuzz`, and `drawn`, `flecks` and `rib`.
  `drawn = "threads"` draws a twill or a satin as threads rather than
  cells: a twill at its written angle (held to 15 to 80 degrees), its picks
  `pitch` times the angle's tangent long and each thread's float one pick on
  from the one before, so its line runs smooth with no step of a whole
  thread; each float round across itself and rising from its dips, lit by
  the bump; the weft showing in each dip as a fleck, `flecks` the most of
  it the seed hides under the warp beside it, so it scatters rather than
  lines up; and a twill's `rib`, a ridge across its line lighter on its
  crest and darker in its groove, its own feature, kept at its own width
  once its threads are under the pixel. On a closed loft, laid unturned or
  turned half round, its round is fitted to a whole count of its repeats,
  the count nearest its widest ring, and each ring is drawn round by its
  degrees, so the seam meets on a whole thread and the warp runs down the
  surface as its degrees do, converging at a pole; a shell's weave is laid
  by its host's lengths and never fitted. Left out, `drawn` is `cells` and
  the weave is drawn as before; a plain weave draws its cells either way,
  fitted round a closed loft when drawn as threads.
  The dial moves `flecks` and `rib` from none, never `drawn`.
- `cells`: `size`, `jitter`, `color_1` to `color_4`, `share_1` to
  `share_4`, `crease` and `crease_width`.

**Millimeters.** A pattern's lengths are px of the member's own space,
unless its material says `unit = "mm"`: then every length of its pattern
(a ring's width, a pore's length, a spacing, a pitch, a cell's size and
the rest), its pith's place and a knot's along, start and death are
millimeters. A cast member says how many px a millimeter is at its
written size with a top-level `mm`, which its use carries and a use, a
part or a group may name in its place; the pattern is laid in the
member's own space, so a use's scale scales it with the member. An oak
written in millimeters keeps its true proportions on a board and a
table leg alike. A material's `unit` is found through `like` as its other
keys are, `unit = "px"` writes the default again, and a lit mesh made of
a material in millimeters with no `mm` above it is refused when the
movie is read.

A lit mesh may write a `pattern` table of its own, which lays itself over
its material's key by key (its lengths always px); a param read there (`bump = "= $bump"`) lets a
use change it. A mesh's `pattern` whose `kind` is `stripes`, `bands` or
`checks` is still the toned finish's.

**The real end and the dial.** A material's table is its caricature, the
look Neomod draws a thing in. `[material.<name>.real]` beside it holds its
real end, key by key, for the look keys and its pattern alike, and `real`,
0 to 1, says how far from the one toward the other a thing is drawn:

```toml
[material.oak]
like = "wood"
color = "#b08050"
pattern = { kind = "rings", pith = [0, -200, -1200], way = [1, 0.02, 0.05], width = 3, early_color = "#c89a64", late_color = "#7a4f2c", seed = 5 }

[material.oak.real]
coat = 0.4
pattern = { waver = [0.6, 0.3, 0.15], latewood_edge = 0.95, pores = 60, rays = 40 }
```

A key the real end leaves out is the same at both ends, and both ends are
found through `like` key by key, so `wood` may name `rings`, `oak` set its
numbers and `pine` change them again. Each number moves by its own rule: a
color or a width blends from one end to the other, a feature such as a
ray fades in over its own stretch of the dial, an octave's strength is
multiplied by it, and a count's extra features each pass a threshold of
their own, so the caricature's features are always among the real ones.
The dial never moves the field: a pattern's kind, placement, seed, pith,
way, spacing, weave, pitch and size are written in the material's own table,
and its real end may not write them, nor a count lower than the
caricature's, nor a physics key.

`real` is read as `jaunt` is: a shape's, a group's or a use's own, else the
nearest group's, else the movie's top-level `real`, else its style's
`[material] real`, and else 0. Neomod's is 0.3. It is fixed for the movie,
so a `frame` formula does not move it; a use may set its own.

`Tests/LivenKitTests/Fixtures/patterns/kinds.liven` draws each kind on a
slab, a ball and a cage at both ends of the dial, and `reels/patterns.liven`
sets each beside its Before, the same color with today's mottle and grain.
A whole 1080 frame of a pattern costs from about 4 ms (`weave`) to 27 ms
(`veins`, `cells`) of GPU time over a plain lit surface on an M-series Mac
(`Fixtures/patterns/cost.liven`, which `PatternCostTests` holds within
120 ms).

**The swatch stage.** `liven swatch <material>` draws a material as a flat
swatch of a known size in millimeters under the stage's own studio light,
so it is judged as a sample and not on whatever shape a movie gives it,
and beside a photograph of the real thing:

```sh
liven swatch oak --out /tmp/oak.png                                        # 100 mm square at real 0, 0.3 and 1
liven swatch denim --size 120,80 --density 3 --real 0,1 --out /tmp/denim.png
liven swatch fixture-marble --scene Tests/LivenKitTests/Fixtures/patterns/veins.liven \
    --picture spikes/material-patterns/reference/marble.jpg --picture-mm 150 --out /tmp/marble.png
```

Each swatch is a lit slab `--size` millimeters across, one number for a
square or `<w>,<h>`, 100 unless given, drawn at `--density` px a
millimeter, 4 unless given, which is its member's `mm`, so a material
written in millimeters shows its true scale. It is drawn once at each stop
of `--real`, 0, 0.3 and 1 unless given, left to right, each labeled. The
stage's light is its own and fixed: a source 25 degrees wide from the upper
left and front, a soft fill from the right, a quarter of the light returned
from the light gray ground, two softboxes and a ceiling panel for a
polished surface to show, and the tone curve's whole shoulder, all seen
square on by an orthographic camera. `--picture` sets a picture beside the
swatches at the same scale, `--picture-mm` millimeters across, the swatch's
width unless given: it is read where it is, such as a spike's ignored
`reference/`, and copied nowhere, so a photograph that may not be kept in
the tree never enters it. A material is the style's (`--style`, else
Neomod), or one written in a movie's `[material.<name>]` tables, which
`--scene` lays in with their real ends, in that movie's style unless
`--style` says. The sheet is written to `--out` and nothing else is.

**Families and `like`.** A table may name the material it is like with
`like = "<name>"`, its family, and then takes every key it leaves out from
that material, physics and look alike, so it writes only how it differs:

```toml
[material.oak]
like = "wood"
color = "#b08050"
mottle = 0.2
mottle_size = 4
grain_size = 40
```

A key is found on the material's own table, else on its family's, else on
that family's family, and so on up the chain, and else it is the neutral
value. At every link the name is looked for first in the movie's and the
style's own tables, then in those lent to every style, so a movie or a
style that writes `wood` changes every lent material like it. A `like`
naming the material's own name is the one of that name further down, so a
movie's `[material.wood]` with `like = "wood"` changes the lent wood by the
keys it writes and leaves the rest. A `like` naming no material, or a chain
that comes back to itself, is refused when the movie is read, naming the
file and the chain.

**The library.** Neomod's `materials.toml` holds the materials lent to every
style as its colors are, so a member that says `material = "rubber"` loads
in `tug` and in a look of your own: twenty families, the sixteen of
Neomod's palette (`docs/neomod.md`, "The palette") and `liquid`, `ceramic`,
`hide` and `keratin`, and under them their members, `oak` and `walnut`
under `wood`, `gold` and `steel` under `metal`, `water` and `honey` under
`liquid`, `skin-fair` under `flesh` and the rest. A name found nowhere is
refused when the movie is read, with the names there are. `liven materials`
prints them by family, each family with its members indented under it,
each line its five numbers as found and the look keys its own table writes;
`liven check` on a cast member names the chain of what it is made of,
`material: oak ← wood`; and the Property Inspector's Material pop-up offers
a submenu a family, the family first and its members under it.

**Who names one.** `material = "<name>"` is a key of a shape, a group, a
cast member's part, a cast member's file (a top-level key) and a use. The
nearest wins: a shape's own, else its part's and the parts above it, else
its member's top-level `material`. A use's `material` stands in for the
member's top-level one alone, so a movie can make a car's body `wood` and
leave its `rubber` tires. In a movie's own shapes and groups it is the
shape's, else the nearest group's above it. A thing with no material
anywhere above it has none, and is read exactly as it was before materials
were. Every member of the built-in cast names one, and a part of another
substance that moves on its own names its own: a tree's crown is `leaf`.
The Property Inspector's Arrange pane sets a sprite's or a shape's with its
Material pop-up, None taking the key out.

**A written number wins.** A written `bounce` or `friction` in `collide`, a
`mass`, or a mesh's `press` is used in place of the material's; `press = 0`
is written, and keeps a soft mesh rigid.

**A contact between two materials** combines them by one rule. Bounce is
the product of the two sides, so the deader side rules: a `rubber` ball
gives back 0.77 of its speed on `metal`, 0.13 on `cloth` and nothing on
`clay`. Friction is the square root of the product, as two bodies' always
was. Each side's mass is its material's `weight` where it writes no `mass`.
Where either side has no material the contact is worked as it was. Against
the frame's edge a body takes its own numbers alone, so a palette dropped
on the frame's bottom bounces each material to its own height.

**At rest,** a mesh with no written `press` gives by its material (see
"Press", above).

**When it is struck.** The bake keeps, for every simulated body, how hard
it was struck at each contact that bounced rather than rested, against
another body or the frame's edge. A thing that is not simulated is struck by
its acts: a `fly` or a `move` strikes wherever its curve changes speed at
once ("Acts", above, says which curves do), by that change of speed in px/s,
worked out from the curve, the distance and the time when the movie is read.
A move `to` a place strikes along its line, a thrown one along its parabola
as it comes down and one `along` written path data along the path; an `exit`,
a `tuck`, a move that ends `gone` and a move along another shape's outline
strike nothing. These functions read a material, that record and a thing's
motion in a formula:

| Function | Gives |
|---|---|
| `material('<key>')`, `material('<name>', '<key>')` | the number the readers use, for the thing the formula is on or the thing named: the written one where there is one, the neutral value for a thing with no material; fixed for the movie |
| `impact('<name>', k)` | `[when, speed, line]`, the latest strike at or before now: its time, the change of speed in px/s and the way the thing was traveling into it, a point of length 1 in the frame; `when` is the movie's end plus one second before the first |
| `squash('<name>', k)` | a share of the thing's size, signed, positive flattened and negative stretched: how it gives after its latest strike |
| `stretch('<name>', k)` | a share of the thing's size, 0 or more: how far it lengthens at the speed it moves now |
| `accel('<name>', k)` | how its speed changes now, a point in px/s² in the reader's space, from three places 1/120 s apart (a simulated thing's from the bake) |
| `carry('<name>', k)` | a point, a share of the thing's size, signed: where its soft body carries on past its motion, by its material's `give` and `ring`, the sum of its changes of speed over the last 0.8 s each worn away by `squash`'s curve; 0 for a thing with no `give` |
| `rolled('<name>', k)` | degrees: how far it has turned rolling, the way it has gone across the frame since it was first drawn over half its height, clockwise going right; in a behavior held to a stretch (`during`, a move's carriage), since the stretch's start |
| `hang('<name>', k)` | a point, px: from the thing's pivot, a part's joint, to the middle of its rest box, fixed for the movie, so `y(hang()) > 0` is a part hung below its joint |

`vel`, `impact`, `squash`, `stretch`, `accel`, `carry`, `rolled` and `hang`
may each be written with no name, `stretch()`, `carry()`, for the thing the
formula is on, which is how a behavior reads the thing it is put on, as
`jaunt()` and `material('give')` always have. The no-name form is read in a
`frame` formula alone and refused anywhere else. `accel`, `carry` and
`rolled` stir while the thing they read moves, `carry` for 0.8 s after; they
are refused in a `step` formula and of a thing in depth.

`squash` is the one curve of how a thing deforms after it is struck. It
starts at `give` times the struck speed over 1000 px/s, held to 0.5, and
falls away over 0.8 s as the square of the time left, crossing true about
`ring` times four times as it does: `metal` gives 0 always, `rubber`
flattens a little and stretches as it leaves, `clay` flattens and comes
back without crossing, `jelly` quivers. A thing with no material, a `give`
of 0, or no strike gives 0. It deforms nothing itself; a `frame` formula
reads it. A simulated body's size is its body, so the thing drawn
squashing is best another than the body, which can then be set down by as
much as it flattens:

```toml
[[shape]]
kind = "disc"
id = "ball"
color = "rose"
at = [400, 160]
size = 100
frame.at = "= at('body') + [0, 50 * squash('body')]"
frame.scale = "= [1 + squash('body'), 1 - squash('body')]"
```

`reels/materials.liven` drops the thirteen, pairs them, rests a mesh by its
give, squashes four balls by one formula and shows a written number
winning.

A thing its acts move may read its own strike, so a ball flown in on an
`in-` curve squashes where it lands with no simulation, and on `bounce` at
every landing:

```toml
[[shape]]
kind = "disc"
id = "ball"
material = "rubber"
at = [640, 545]
size = 110
fly = { land = 1.45, flight = 0.45, from = [0, -560], ease = "in-cubic" }
frame.at = "= pose + [0, 55 * squash('ball')]"
frame.scale = "= [1 + squash('ball'), 1 - squash('ball')]"
```

`stretch` is the law of stretch as a curve: the thing's material's `give`
times its speed over 2000 px/s, held to 0.3, and 0 for a thing with no
material or one that stands still. Like `squash` it deforms nothing itself
and is not multiplied by `jaunt`; a formula reads it, turns the thing to its
heading by `vel` and keeps its area:

```toml
frame.tilt = "= if len(vel('blob')) > 1 then angle(vel('blob')) else 0"
frame.scale = "= [1 + stretch('blob'), 1 / (1 + stretch('blob'))]"
```

`reels/jaunt-strike.liven` lands two balls, bounces them, and sends a jelly
disc across and through the air.

### Physics in depth

A simulated thing moves in the picture's plane, against the frame's edges,
until its `physics` says `depth = true`. Then it is simulated in the
world's depth as well: it falls across a room's floor, comes forward
toward the viewer and bounces off the room's walls. The switch is the
thing's own, so one movie can hold flat things and deep things side by
side, and a movie that writes no `depth = true` is simulated exactly as
it was.

```toml
[physics]
gravity = [0, 980]
planes = ["room/floor", "room/back-wall", "room/left-wall", "room/right-wall"]

[[shape]]
cast-member = "ball"
id = "ball"
material = "rubber"
at = [560, 260]
depth = 1000
size = 120
floor = "room/floor"
physics = { from = 0.5, depth = true, body = { radius = 60 }, collide = true }
```

**Three numbers.** A deep thing's place is `x`, `y` and its `depth`, each
with a speed, in the frame's pixels and the senses its keys already have:
`x` right, `y` down and `depth` away from the viewer. So its `at` and
`depth` are where it starts, and nothing is converted. At its handover it
takes its depth and the speed its acts were moving it in depth, as it
takes its place; from then to its `until` its depth is the simulation's,
and it takes no `frame.depth`. It is handed back at rest at the depth it
lay at. Gravity stays a pair, down the picture: nothing falls toward the
viewer.

**Where it may stand.** A deep thing stands in the frame's own space: at
the top level, or in groups none of which stands in the world by a
`depth`, `plane` or `stand` of its own, so its three numbers are the
world's by one fixed rule. A box set placed at the frame's middle, as
`props/room.toml` is in `Examples/box-set.liven`, makes the world the
frame's: x from its left wall at 0 to its right at 1280, y down to its
floor at 720, and depth back from its open front at 0 to its back wall at
1400.

**Its body is a sphere**: half the larger side of a `disc`, the radius a
`body = { radius }` writes, and for any other shape a sphere about its
bounds. A use of a member in depth has no flat bounds to find one from,
so it writes its `body`'s radius. A deep thing does not roll or spin; one
that should look as if it rolls turns by a `frame` formula from its
speed, as the Motion reel's egg turns by its own `place`.

**Planes.** `[physics] planes` names the shapes a deep thing bounces off,
by `id`, as `floor` names one: a set's walls are named from the movie,
`room/floor`, since a movie cannot write `physics` into a cast member's
shapes. Each is its shape's box as it stands on its plane in the world,
not an endless sheet, so a ball that rolls past a floor's open front edge
falls off it. A plane is solid from both sides, and a ball is pushed out
on the side its center stands. Planes meet deep things alone, and `walls`
flat things alone. In a movie with shots a plane is named by its shot,
`<shot>/room/floor`.

**A plane's material** is its shape's, by the rule of who names one
("Materials", above), so a room whose floor says `material = "wood"` is a
wooden floor to every movie. An entry may be a table that names its
`shape` and gives it another `material`, or writes a `bounce` or a
`friction`, which wins as a written number does everywhere:

```toml
planes = [{ shape = "room/floor", material = "cloth" }, "room/back-wall"]
```

A ball and a plane meet by Materials' rule for two sides: bounce the
product, friction the square root of the product, so one ball is lively
on wood and dead on cloth. A ball with no material meets every plane
with its own numbers, as it meets the frame's edges. A plane never
deforms, whatever its `give`. A ball's grip takes its speed along a
floor at the first landing, so a ball meant to travel across a room is
thrown low and hard, or is made of something that grips less.

**The crossing.** A ball whose center stood on one side of a plane at one
step and on the other at the next, having crossed inside the plane's box,
met the plane between the two steps: it is a contact at the crossing,
pushed back to the side it came from. So a fast small ball does not pass
through a floor with no thickness.

**Two deep things** collide by the rule two flat bodies do, with the third
term added: the same passes, the same share by weight, the same resting
speed, the same combining of two materials and the same record for
`hit`. A thing moved by its acts that pushes, `pushed = false`, may say
`depth = true` too, and pushes deep things as a sphere, its speed in
depth read from its acts. A deep thing and a flat one never touch: they
are two simulations side by side in one bake.

**Reading a deep thing.** `at`, `vel`, `hit` and `overlaps` keep their
answers for every flat thing; `hit` and `overlaps` of two deep things read
their spheres. `vel('ball')` stays a pair across and down the picture,
and `world_vel('ball')` gives a deep thing's speed in the world, `[x, y,
z]` with y up and z toward the viewer, the pair of `world('ball')`
("In each frame: frame", above). In a deep thing's `step`
formulas `place` and `velocity` are three numbers, `[x, y, depth]`, as
its state holds them, and a formula that gives two is refused; a `state`
value may be three numbers too. A `spring` pulls in depth: its anchor's
depth is the named thing's, or the third number of a written point, the
picture plane where it writes two. `liven trace` prints a deep thing's
`depth` beside its place, the app's graph lanes offer it, and the guides
draw its course where the camera sees it.

**Struck and squashed.** The bake keeps, for a deep thing, how hard it was
struck at each contact with a plane or another deep sphere that bounced
rather than rested, its change of speed across all three axes, so
`impact` and `squash` answer for it as for a flat body. A lofted ball
squashes by itself: a mesh in a simulated use, with no written `press`
and no `frame.press`, is pressed on its floor in each frame by its
material's `give` at rest plus its use's `squash`, times its height
("Press", above). So a `rubber` ball flattens as it lands and recovers, a
`jelly` one quivers, a `clay` one stays flattened and a `metal` one does
nothing, with no formula in the movie. A written `press` or `frame.press`
wins and nothing is added to it; a thing with no material is not
squashed; it squashes against its floor alone, not a wall; and a flat
`disc` is not a mesh and squashes only by a formula over `squash`.

**Refused when the movie is read**, each naming the value: a box body
beside `depth = true`; `flock` beside it, since a flock moves in the
picture's plane alone; `frame.depth` on a deep thing; a deep thing inside
a group that stands in the world by a `depth`, `plane` or `stand` of its
own, naming the group; a use of a member in depth simulated in depth with
no `body = { radius }`; a spring's `to` of three numbers on a thing that
is not deep; a `planes` entry that names no shape's `id`, with the ids
there are, or a key an entry does not take; `hit` or `overlaps` of a deep
thing and a flat one; `world_vel` of a thing that is not deep, pointing
at `vel`; and a deep thing's `step` formula for `place` or `velocity` that
gives anything but three numbers.

`Examples/bounce-in-depth.liven` throws a rubber ball and drops a clay one
in the box set. `reels/motion.liven` is the Motion reel: a ball in a room,
a dozen poured into it, what the floor is made of, a floor that ends, and
everything together, each beside the same thing done in the flat.

### Light: a scene's own

A movie is drawn on a panel until it states a light. On a panel the light
is the manner's own and fixed: it comes from the upper left, a body's
shade is on its lower right, and every solid part throws the style's hard
shadow. A movie that states `[light]` is a scene, a place things stand
in, with a sky of its own, and the style's shadow is drawn on nothing in
it, a cast member's own shapes and its label included. Everything else a
light gives, the shade side of a limb, a cast shade, a contact shadow, a
far thing's pull toward the sky, a plane's tone and a lamp's steps, is
worked out from the light rather than drawn by hand.

```toml
[light]
sky = "#b9dfea"            # required: a role or hex, the scene's own sky
from = [-0.3, 0.15, 0.8]   # toward the light: x right, y up, z toward the viewer
amount = 1                 # 0 to 1, how deep its shade is; 1 is the palette's tones
shine = 0.5                # 0 to 1, how strong a shine is
soft = 6                   # px, how wide the edge of a shade one lit surface casts on another is; 0 is hard
size = 0                   # degrees, the angle the light's source subtends; 0 is a point
bounce = 0                 # 0 to 1, how much light the ground returns to a lit surface's shade side
ground = "#5a5246"         # a role or hex, the ground's color where a thing names no floor
tone = 0                   # 0 to 1, the tone curve's shoulder: bright lit light rolls into white

[[light.lamp]]             # any number
id = "lamp"
at = [860, 360]            # where it stands, in the frame
reach = 260                # px, more than 0
steps = 2                  # a whole number from 1 to 6
color = "#fff3cf"          # the color it tints toward
glass = "bulb"             # a shape or group whose opacity it shows at

[[light.fill]]             # any number
from = [0.15, 0.2, 1]      # required: toward the fill light, as `from` is
color = "#ffffff"          # a role or hex, its color
amount = 0.5               # 0 or more, how strong it is; 1 is as strong as the main light
size = 0                   # degrees, as the light's own `size`

[[light.panel]]            # any number: the surround a polished surface reflects
from = [0.6, 0.5, 0.6]     # required: toward the panel's middle, as `from` is
size = [40, 30]            # required: degrees it subtends, one for a square or [across, up]
brightness = 1             # 0 or more, how bright it is; 1 is as bright as a white sky
color = "#ffffff"          # a role or hex, its color
```

`sky` is required; `from` is three numbers, not all 0, and is made of
length 1, the manner's upper left when left out; `amount` and `shine` lie
from 0 to 1, 1 and 0.5 when left out. Every value is fixed for the movie,
read before any formula is worked out, so a `=` value there is refused,
and so is a key outside these twelve. `soft` is 0 or more, 6 when left out:
every surface in depth casts a shade on a surface painted with
`finish = "lit"`, from this light along its `from`, and `soft` is how
wide that shade's edge is in the world's px. A surface drawn at less
than its whole opacity casts as much shade as it is opaque, the shades of
several such surfaces multiplying, so a mesh faded away by
`frame.opacity` takes its shade away with it. `size`, from 0 to below 180,
0 when left out, is how wide the light's source is, as the angle it
subtends: a softbox near a thing is tens of degrees, the sun half of one.
A surface painted with `finish = "lit"` takes a highlight widened and
softened to match, its peak lowered as it spreads, and its wet lobe and
clear coat alike; where `soft` is not written, a shade's edge widens with
it too, by the penumbra a caster 60 px over its receiver throws under that
source. 0 is the point the light always was. `bounce`, 0 to 1 and 0 when
left out, is the light the ground returns: a surface painted with
`finish = "lit"` is lit from straight below as by a fill as strong as
the light's `amount` times `bounce`, a source 120 degrees wide, so its
shade side and underside take the ground's color rather than only the
sky's. Its color is the floor the thing stands on, the flat `color` of
the shape its own `floor` or its use's names, else the light's `ground`,
else the sky at a third of its strength, the ground a reflection shows.
A `[[light.fill]]` is a
light beside the main one, as many as a scene states: each lights every
surface painted with `finish = "lit"` from its own `from` by the same
wrapped diffuse and highlight, in its `color` at its `amount`, white and
0.5 when left out, its highlight widened by its own `size` as the main
light's is, and casts no shade, so a fill from the front lifts what
the main light leaves in shade, such as eyes under a brow. A surface in
its tones takes no fill. A `[[light.panel]]` is a panel of the surround,
a bright soft-edged rectangle on the sphere round the scene, as many as a
scene states: it lights nothing, and is seen only in what a polished
surface reflects. A surface whose `reflection` is above 0 sees the sky,
the ground and every panel along the way the eye's ray leaves it, each
panel laid over the sky behind it in its `color` at its `brightness`,
white and 1 when left out, its edges level and plumb as seen from the
scene's middle (a panel straight overhead or underfoot squared to x),
softened by a share of its lesser side and blurred as the reflection's
horizon is; and under a surround the clear coat reflects them too, by its
unbumped normal at its own strength and size, so a varnish or a lacquer
shows the studio's softboxes. A scene that states no panel reflects as it
always did, and its coat is the highlight alone. `size` is one angle or
two, each more than 0 and below 170. `tone`, 0 to 1, is the tone curve: a
filmic shoulder laid on once where a surface painted with `finish = "lit"`
has its color encoded, so light past its knee, three quarters of white at
`tone = 1` and nearer white as `tone` falls, rolls into white and never
clips, a bright highlight fading out with no flat disc, and light below the
knee is kept as it was. It touches nothing else: flat art, a mesh in its
tones and the ground keep their exact colors beside a toned thing. Where
the light writes none it takes its style's `[material] tone`, which a
movie's own top-level `[material] tone` sets for it as `real` is set, and
else 0, the light clipped as it always was. A set's light takes no fill and no
panel; the movie's own `[light]` writes them. A lamp's `id` is its light's own, used
once. A movie with shots may give a shot its own light,
`[shot.<name>.light]`, read by the same rules: its keys stand over the
movie's, and a `lamp`, `fill` or `panel` list it gives replaces the movie's whole. A shot
whose movie states no light, and gives none of its own, is on a panel.

#### What a formula reads

A formula reads the light it stands under, the shot's or the movie's, or
on a panel the manner's:

| Name | Gives | On a panel |
|---|---|---|
| `light_from` | `[x, y, z]`, length 1, toward the light, in depth: x right, y up, z toward the viewer | `from`'s default |
| `light_amount` | a number, 0 to 1 | 1 |
| `light_sky` | a word, the sky in hex | the style's ground color |
| `light_shine` | a number, 0 to 1: a use's own `shine` where it gives one, else its light's | 0.5 |
| `facing(n)` | `dot(unit(n), light_from)`, from -1 to 1: how squarely a face whose normal is `n` is turned to the light, `n` a point in depth or a point of the frame, whose y runs down, read as `[x, −y, 0]`, not `[0, 0]` | as in a scene |
| `shade(c)`, `shade(c, depth)` | a word in hex: the color `c`, a role or hex, `depth` tones deep (1 when left out, 0 to 11) times `light_amount` | at amount 1 |

The four names are known everywhere a formula is, and none of them
changes in a movie's time, so a `let` that reads them is worked out once.
A use's `shine` (0 to 1) is how strong a shine is on that use, which a
cast member's formula reads as `light_shine`.

`shade` is the one rule every deeper tone the engine draws is worked out
by. A role the style gives a `<role>-shade` takes it at depth 1, so
`shade('cream')` is `cream-shade`; a hex color that is a role's own takes
that role's shade; any other color, a param's skin or a floor's hex, is
made a tone deeper in OKLab with its hue kept, L, a and b each times 0.83.
Between 0 and 1 the color is mixed toward its shade, and past 1 each tone
takes the 0.83 again, so `shade('$skin', 1.25)` and `shade('$skin', 2.4)`
are a far limb's lit and shade sides, the third tone of a figure in depth.
Depth is times the light's amount, so a scene with `amount = 0.5` has
shade half as deep.

#### A limb's two tones: lit and shade

A `limb` with `lit`, from 0 to 1, is painted in two tones with a hard edge
along its bone: the side toward the light, `lit` of its width, in its
`color`, and the rest in `shade`, which is its color's shade at the
light's amount where it names none; such a limb's `frame.color` carries
its shade side with it, so a limb that goes from near to far by formula
changes both its tones. Which side is which comes from the
light's direction in the frame and is worked out in every frame, so a
limb that swings keeps its shade on the side away from the light, and a
group turned or flipped turns the limb and not its shade. It works on a
panel too, by the manner's light. A lit limb takes a color, never a
gradient, and a body (`fill = false` is refused).

#### Three shadows

- **The panel shadow** is the style's `[shadow]`, drawn on a panel only.
- **A cast shade** is one part's shade on the part behind it: a `path`
  with `cast`, the `id` of the shape in front, `onto`, the `id` of the
  shape it falls on, and `reach`, how many px it falls. In every frame its
  outline is the caster's outline moved `reach` away from the light, laid
  on the receiver's outline, so it follows both as they move. Its color is
  the receiver's flat `color` in shade at the light's amount, unless it
  gives a `color` of its own; it takes no `d`, `op`, `of` or `through`.
  Write it after the receiver and before the caster, so it lies on the one
  and under the other.
- **A contact shadow** is where a thing meets a floor. `floor`, on a
  shape, a group or a use, names the shape the thing stands on, which has
  an outline and a flat `color`. In every frame the thing is drawn with
  one ellipse under it, as wide as its footprint, what it draws in its
  lowest quarter (a plant's pot, never its leaves), and a fifth of its
  height wider; a fifth as deep as it is wide or tall, the smaller, and
  leaning a quarter of that away from the light; laid on the floor's
  outline,
  in the floor's color in shade at the light's amount, and drawn just
  before the thing's first shape. A thing drawn under 80 px tall has none.
  `floor` is a scene's: under no light it is refused. Once the thing and
  its floor have stopped moving, the shadow is worked out once and kept
  for every later frame, unless the thing has a `clip`.

#### Far things: distance

`distance`, from 0 to 1, on a group or a use, pulls every color painted in
it toward the light's sky by that share, a mix in sRGB that keeps each
color's alpha: its roles and hex alike, the defaults of its shapes, a
gradient's stops, a `frame.color`, its contact shadow and a lamp's tint.
Distances nested inside one another combine as `1 − (1 − a)(1 − b)`, so
two of 0.3 make 0.51. Shade is worked out first and pulled after, so a far
thing keeps its shade on the side away from the light. `distance` is a
scene's: under no light it is refused.

#### Planes and lamps

`faces` on a shape makes it a plane and says the way it faces: `front`,
`up`, `down`, `left`, `right`, or `[x, y, z]` (x right, y up, z toward
the viewer, not all 0). A plane turned from its light, where
`dot(faces, light_from)` is below 0, takes its color's dimmer tone, half a
tone deep at the light's amount; one turned to it keeps its color. A plane
takes a flat written `color`, never a gradient. It works on a panel too,
where the manner's upper-left light leaves a `left` face lit and dims a
`right` one.

`lamp` on a shape names a lamp of its light, `[[light.lamp]]`, and tints
it, right after it is painted, in hard-edged steps about the lamp: step
`k` of `n`, from the outside in, is a disc of radius `reach × (n − k + 1)
/ n` laid on the shape's outline and filled `k / (n + 1)` of the way from
its color to the lamp's. A lamp with a `glass`, a shape's or a group's
name, shows at the opacity that thing stands at in each frame, so a lamp
that comes on fades its steps in with it and a lamp that is out tints
nothing. A shape that names a lamp has an outline, and stands under a
light.

#### The light in the world

Under a camera ("A camera", above) the light's `from` is a direction in the
world, and the rules above hold on every plane:

- **A lit limb on a card** takes its lit side from the light turned into
  its card's plane, so a limb on a left wall is lit as a thing on that wall
  is. `faces`, `lamp`, `facing(n)` and `light_from` read as they do flat:
  `faces` already says a way in the world, and the four names are fixed for
  the movie.
- **A billboard and a held thing** take the light as a thing facing the
  viewer does, however they have turned to face the camera: a billboard is
  flat art that always shows its front, and its shade side is part of that
  art, so a camera move changes none of its tones.
- **A contact shadow** whose thing and floor stand on one plane is drawn as
  it is flat. Where they stand on different planes, as a billboard on a
  room's floor does, the ellipse is laid on the floor's plane about the
  place the thing's foot meets it, leaning along the light laid on that
  plane, and drawn on the floor, after it. The foot is found as the thing
  stands facing front, so a billboard's shadow stays where it stands
  however the camera moves round it.
- **A cast shade** whose caster stands on another plane than its receiver
  is the caster's outline carried along the light onto the receiver's plane
  and laid on the receiver's outline; on one plane it is the `reach` above.
  The cast `path` itself stands on its receiver's plane: one that does not
  is refused, so write it in the group its receiver is in. A light parallel
  to the receiver's plane, or a caster on the far side of it from the light,
  casts nothing.
- **Haze** is a set's: its `[haze]` gives far things a `distance` by how far
  they rest from the camera ("Sets", under "Cast members").

#### A scene, worked

```toml
size = [1080, 1080]

[style]
name = "neomod"

[light]
sky = "#b9dfea"
from = [-0.3, 0.15, 0.8]

[[light.lamp]]
id = "lamp"
at = [860, 360]
reach = 260
glass = "bulb"

[[shape]]
kind = "rect"
id = "wall"
radius = 0
at = [540, 380]
size = [1080, 760]
color = "#f1e2c4"
faces = "front"
lamp = "lamp"

[[shape]]
kind = "rect"
id = "floor"
radius = 0
at = [540, 920]
size = [1080, 320]
color = "#e0b07a"
faces = "up"

[[shape]]
kind = "disc"
id = "bulb"
at = [860, 360]
size = 40
color = "#fff3cf"

[group.block]
at = [360, 760]
floor = "floor"

[[shape]]
kind = "rect"
id = "chest"
in = "block"
radius = 0
at = [0, 0]
size = [200, 200]
color = "red"

[[shape]]
kind = "path"
in = "block"
cast = "arm"
onto = "chest"
reach = 24

[[shape]]
kind = "limb"
id = "arm"
in = "block"
from = [-40, -140]
to = [60, -20]
width = [36, 30]
color = "cream"
lit = 0.6

[[shape]]
cast-member = "potted-plant"
at = [800, 760]
size = 240
distance = 0.3
floor = "floor"
```

The wall is tinted in two steps about the bulb; the block stands on the
floor with its contact shadow under it, leaning right, away from the
light; the arm is cream on its upper-left side and `cream-shade` on the
other, and casts its shade on the chest down and to the right; the plant
stands a little back, every tone of it pulled 0.3 toward the sky, with its
own contact shadow. None of it casts the style's shadow.

### Behaviors: behave

A behavior is a named piece of motion in every frame: a file of `frame`
formulas, `physics` and `echo` that a shape, a sprite or a group puts on
itself with `behave` and a few params, rather than writing the formulas
out. `orbit`, `follow` and `jitter` are behaviors; so is anything a movie
writes as a file of its own.

```toml
[[shape]]
kind = "disc"
id = "moon"
color = "teal"
at = [340, 400]
size = 44
behave = { use = "orbit", around = "sun", radius = 190, period = 3 }
```

`behave` is a behavior's name, a table with `use` and its params, or a
list of either, applied in order:

```toml
behave = "jitter"
behave = { use = "follow", of = "ball", lag = 0.1 }
behave = [{ use = "orbit", around = "sun", radius = "= 80 + i * 20" }, "jitter"]
```

A param's value may be an `=` formula, worked out where the thing is, so a
copy made by `each` gets its own (`radius` above). `liven behaviors` lists
the behaviors a movie can use, each with its params and their defaults.

**One after another.** Each behavior's `frame` formula for a key works on
what the one before it gave: its `pose` is that value, the first one's the
acts'. The thing's own `frame` formula for the key comes last, so it can
adjust what every behavior gave. `[orbit, jitter]` is an orbit that jitters.
Physics is not a chain, since a thing has one simulation: the behaviors'
`physics` tables are merged key by key, a later use over an earlier and the
thing's own `physics` over all, except that their springs are joined (at
most eight), each spring whole. A table inside them, `collide`, `flock`,
`state` or `step`, is merged key by key too, so a thing's own
`collide = { bounce = 0.9 }` keeps the `friction` its behavior gave. A
thing's own `physics` that is no table is refused. The thing's own `echo`
wins; else the last behavior's that has one.

**Where they are found.** A behavior is looked for in `behaviors/` beside
the movie file first, then in the library's `behaviors/` (the app's
library, or `--behaviors <dir>` or `--library <dir>`), then among the
built-ins, the first of the name winning, so a `behaviors/jitter.toml`
beside a movie changes `jitter` for that movie alone. A file that does not
read fails only the movies that use it, naming its path.

**A behavior's file.** `behaviors/<name>.toml`:

```toml
# behaviors/orbit.toml
summary = "Circles a point or a thing, once every `period` seconds."

[params]
around = { kind = "place" }        # no default: every use gives it
radius = 120                       # a number
period = 4
phase = 0

[frame]
at = "= $around + polar($radius, turn(t / $period) + $phase)"
```

Its keys are `summary` (one line, required), `params`, `choices`, `frame`
(any key a `frame` formula sets, each a formula), `physics` (the keys a
thing's `physics` takes), `echo` and `bingo` (its own `let` and `fn`
lines), and it writes at least one of `frame`, `physics` and `echo`. A
param written plainly takes its kind from its default: a number, or two
numbers for a point. As a table it says its kind and, when it has one, its
default: `{ kind = "time", default = 0 }`. The kinds are `number`, `point`,
`time` (seconds, or a marker with an offset, as an act's time),
`thing` (a thing's name) and `place` (a point or a thing's name). A param
with no default is one every use gives. A plain string default names one of
the options of `[choices.<param>]`, whose keys become params where it is
chosen, as in a move. No param is named `use`.

Four more keys say how a behavior is listed, when it works and what it
reaches:

- `family` is `"carriage"`, `"life"` or `"relation"`, the heading
  `liven behaviors` lists it under; a file with none, or a family Liven
  does not know, is listed last under "Other".
- `during = ["$from", "$until"]` is the stretch it works in, two times,
  each a `time` param's `$name` or a number. Where a use writes either
  param, the behavior's formulas are worked out with their time held
  inside the stretch: before the first the thing stands as they give it
  there, which for a formula written from `t - $from`, as every built-in
  of life but `bob`, `drift` and `jitter` is, is as its acts have it; from
  the second on it holds the value it had there. A use that writes
  neither is worked out as with no window. A `time` param's default may be the word `"never"`, which
  only `during` may read: `until = { kind = "time", default = "never" }`
  works for the rest of the movie. A formula that reads a `"never"` param
  is refused. A behavior with `during` writes `frame`.
- `parts = true` hands the behavior from a sprite to each of its parts, so
  each part works it out about its own joint with its own material, and
  the sprite itself is left as it was. Such a behavior writes `frame`
  alone, no `physics` and no `echo`.
- A number param may take its default from the thing's material:
  `bounce = { kind = "number", default = 0.7, material = "bounce" }` is the
  thing's material's `bounce` where it has one and 0.7 where it has none,
  and a number the use writes wins over both. The word is `"bounce"`,
  `"friction"` or `"weight"`, and the param must fill its key's place in
  `physics`.

`$name` is filled from the use. Inside a formula it is written as Bingo of
its kind: a number or a point as itself, a time as the seconds it comes to,
a thing as `'ball'`, so a reader reads it, and a place as `[x, y]` or
`at('ball')`. In any other value a whole `$name` is the value as the use
gave it, so `spring = { to = "$to" }` takes the name or the point.
A `thing` or `place` param naming a thing whose name holds a `'` is refused
at the use, naming the param, since a name is read quoted.

A behavior's formulas see their own file: its `bingo` block over the
library's shared files, the thing's `i` and `n`, `frame_w` and `frame_h`,
and in a `frame` formula `t`, `pose`, `place` and the readers. They do not
see the movie's or cast member's own block, nor its markers by name: a time param
reaches them as seconds already.

A behavior reads neither the movie's markers nor its data, so that a library
file means the same in every movie. A marker or a count reaches one as a param,
written in the thing's own scope, where the markers and the data are:

```toml
[[shape]]
kind = "disc"
id = "dot"
behave = { use = "fall", from = "drop + 0.2" }                         # a marker, as a time param

[[shape]]
kind = "disc"
id = "ring"
behave = { use = "orbit", around = "dot", radius = "= 40 + 10 * count(team)" }  # a count of the movie's data
```

**The built-ins.** Twenty-seven, each a file as above, which `liven
behaviors` prints by family and a movie's own file of the name replaces.
Each is held to a law of motion; `docs/motion.md`, "Which behavior serves
which law", says which.

*Carriage: how a thing answers its own motion.* Each reads the thing's own
motion, needs no other thing, and multiplies by its `jaunt` ("The dial",
`docs/motion.md`): at `jaunt = 0` it does nothing, so a movie gives the
things it carries a `jaunt`, its own, a group's or the movie's. Each has one
param, `amount`, a share of what its law gives, its law's full number at 1.
Its default is low, since carriage is felt rather than seen: `lean` 0.25,
`stretch`, `settle`, `trail` and `face` 0.5, and `roll` 1 (`docs/motion.md`,
"Which behavior serves which law"). `roll` and `face` multiply by `jaunt`
held to 1, so below 1 a wheel turns that share of what it rolls; one that
must roll true writes its `amount` as 1 over its `jaunt`.

| Name | What it does | Writes |
|---|---|---|
| `lean` | Tips toward its change of speed: forward as it pulls away and back as it stops, more for a heavier thing, held to 15°. | `tilt` |
| `stretch` | Lengthens along its way as it speeds and flattens along its strike where it lands, by its material's `give`, keeping its area; nothing to `metal`. | `scale`, `skew` |
| `settle` | Carries on past a stop and sways back true, by its material's `give` and `ring`; nothing to `metal`. | `skew` |
| `trail` | On a sprite, turns each part about its joint the way it carries on past the sprite's motion, by the part's own material, each further part a little later, held to 30°. A part hung below its joint swings its end back; one standing above it, a head, tips its top back. A part with `jaunt = 0`, a planted leg, stays. | each part's `tilt` |
| `roll` | Turns as far as it rolls across the frame, clockwise going right, by half its height. | `tilt` |
| `face` | Tips its nose up as it climbs and down as it dives, never past upright and never flipped, easing back below 60 px/s. A drawing that faces left is flipped by its own `scale = [-1, 1]`, which `face` keeps. | `tilt` |

*Life: what a thing does standing.* Each stirs while it lives, from its
`from` (0) to its `until` (`"never"`), and keeps a standing thing from
reading as a still.

| Name | What it does | Params, with defaults |
|---|---|---|
| `breathe` | Swells and eases on a slow breath, by its material's `give`; nothing to `metal`. | `amount` 1, `period` 3.5 |
| `sway` | Turns a little each way about its pivot, as in a breeze. | `angle` 4, `period` 3, `phase` 0 |
| `bob` | Rises and falls on a steady loop. | `height` 20, `period` 1, `phase` 0 |
| `hover` | Rises and falls in the air, tipping a little as it goes. | `height` 10, `tip` 3, `period` 2 |
| `drift` | Wanders slowly about where it stands, turning a little. | `distance` 60, `turn` 8, `speed` 0.25, `seed` 0 |
| `jitter` | Wanders a little about where it stands, quickly. | `amount` 12, `speed` 1.5, `seed` 0 |
| `spin` | Turns steadily, `turns` a second. | `turns` 0.5 |
| `tick` | Steps round `step` degrees each `every` seconds, each step eased in and out over `move` seconds and, by its `jaunt`, passed a little and brought back. | `step` 6, `every` 1, `move` 0.15 |
| `flicker` | Dims and recovers quickly, never the same way twice, easing in from its `from`. | `amount` 0.4, `speed` 8, `seed` 0 |

*Relation and force: a thing moved by another thing, a place or a force.*

| Name | What it does | Params, with defaults |
|---|---|---|
| `follow` | Goes where a thing was a moment ago. | `of` (thing, required), `lag` 0.2, `offset` [0, 0] |
| `look-at` | Turns to face a point or a thing. | `target` (place, required), `offset` 0 |
| `orbit` | Circles a point or a thing, once every `period` seconds. | `around` (place, required), `radius` 120, `period` 4, `phase` 0 |
| `ride` | Rides a thing's outline, at a speed in px a second or in turns a second, facing along it if asked. | `thing` (thing, required), `speed` 0, `turns` 0.25, `start` 0, `face` `"no"` or `"yes"` |
| `ripple` | Bobs once as a wave from a thing passes it, the wave leaving when the thing lands. | `of` (thing, required), `height` 24, `speed` 600, `period` 0.5, `decay` 4 |
| `fall` | Drops under gravity from a moment on. | `from` (time) 0, `gravity` [0, 1500] |
| `bounce` | Drops under gravity and bounces off what it meets, as what it is made of. | `from` (time) 0, `gravity` [0, 1500], `bounce` (its material's, else 0.7), `friction` (its material's, else 0.1) |
| `toss` | Is launched at `velocity` from a moment on, then gravity has it. | `from` (time) 0, `velocity` [300, -900], `gravity` [0, 1500] |
| `swing` | Hangs from `pivot` and, let go at `angle`, swings and dies away over `decay` seconds, its period by its length unless `period` is given. | `pivot` (place, required), `angle` 30, `period` 0, `decay` 3, `from` (time) 0 |
| `spring-to` | Is pulled to a point or a thing by a spring. | `to` (place, required), `from` (time) 0, `stiffness` 50, `damping` 5, `length` 0 |
| `float` | Comes down slowly, eased into its fall and rocking side to side, the lighter its material the slower. | `speed` 120, `sway` 40, `rock` 18, `period` 1.6, `from` (time) 0, `until` (time) `"never"` |
| `flock` | Moves with its fellow copies: apart, aligned and together. | `from` (time) 0, `radius` 120, `separation` 1, `alignment` 1, `cohesion` 1, `speed` 200 |

**About the thing's pivot.** A behavior that writes `tilt`, `scale` or
`skew` turns and deforms the thing about the point the engine turns it
about: a shape's `pivot`, a group's origin. A behavior sets no pivot, so a
plant that sways from its foot, or a person who leans from her feet, is a
shape with `pivot = "bottom"` or a sprite in a group whose origin stands at
its feet, with the behavior and the `move` on the group.
`reels/jaunt-behaviors.liven` carries the cart and the gal that way.

**A known limit of `stretch`.** It lays its axis along the thing's way in
the frame, not along the thing's own turned axes, so on a thing turned far
by its acts or by `face` the stretch leans off its heading by that turn: it
is exact for a level thing and off by a few degrees under `lean`. A thing
that turns while it stretches is put in a group that carries the stretch, the
turn on the thing and `behave = "stretch"` on the group.

**`wiggle` is read as `jitter`.** The behavior was renamed; a movie that
writes `behave = "wiggle"`, alone, in a list or as a `use`, draws what it
drew, and `liven upgrade` writes it as `jitter`. The accent move `wiggle`
keeps its name. A movie's own `behaviors/wiggle.toml` is not read for
`jitter`; rename the file.

The carriage and life behaviors and `follow` through `ripple` and `swing`
and `float` write `frame` formulas; `fall`, `bounce`, `toss`, `spring-to`
and `flock` write `physics`, so they need nothing else of the movie but,
for `bounce`, something to meet:
`[physics] walls = true` makes the frame's edges solid. Their `physics` is
merged with the thing's own, so a thing whose `physics` says `depth = true`
takes three of them in depth ("Physics in depth", above): `fall` drops it
down the picture, gravity being a pair; `bounce` bounces it off the
`[physics] planes` and the other deep things, never the frame's edges, so
a deep thing needs a plane to meet; `spring-to` pulls it to a thing at
that thing's depth or to a point on the picture plane, its `to` being a
place of two numbers; and `flock` is refused beside it, since a flock
moves in the picture's plane alone. `Examples/behaviors.liven`
and `Examples/behaviors-physics.liven` use every one but `ride`, which
`Examples/ride.liven` uses.

**What is refused**, naming the use and the behavior, as
`` `shape[2].behave[0]` (follow) needs `of` ``: a behavior no folder has,
with the names there are; a key that is not one of its params, with the
ones it has; a value of the wrong kind; a param it requires and the use
does not give; and on a group, a behavior that writes `frame.size`, since a
group is sized by `scale`. A behavior's file is refused for a key it may
not have, no `summary`, nothing to put on a thing, a `$name` that is no
param, a param of an unknown kind, and a formula or a `bingo` block that
does not read. A formula that breaks at some frame names its use:
`` `shape[3].behave[1] (orbit).frame.at` is `= …`: … ``.

### The shapes

`./vid scene shapes` prints this list from the code.

| Kind | Keys | Is |
|---|---|---|
| `pill` | `color`, `glyph` (session, commit), `word` | a capsule with a glyph and a word |
| `page` | `color` | a page with a folded corner; with `morph`, a row |
| `mark` | `state` (working, awaiting, done, background, idle, error) | a status dot, pulsing in its live states |
| `wave` | `color` (white) | a thinking wave: three bars rising and falling on a 0.96 s loop; `size` is its width |
| `crop` | `crop` (a rect or a name), `span`, `radius`, `grow_up` | a live piece of the capture, playing `span` while it stands |
| `window` | `color`, `radius`, `numeral`, `ink` | a window silhouette; `numeral` is a numeral or a short glyph drawn on it in `ink` (a color role, the style's ink by default). Part: `body`, below the title bar |
| `laptop` | `color`, `screen`, `tip` | an open laptop from in front and a little above; `tip` (0.24) is the share of its height the keyboard deck takes, so a larger one tips it further toward the viewer. The lid is 0.8 of the box wide and the screen is inset 0.03 of the box's width. Part: `screen` |
| `rect` | `radius` and the paint keys | a round rect, filled in `color` (blue); see "Paint" below |
| `disc` | the paint keys | an ellipse, filled in `color` (blue) |
| `path` | `d`, `box`, `rule`, `radius` and the paint keys, or `op` and `of` | any outline, written as SVG path data in `d`, or built from other shapes; `radius` rounds its straight corners; see "A path" and "Rounded corners" below |
| `symbol` | `name`, `color`, `weight` | an SF Symbol in one color |
| `text` | `text`, `font`, `tracking`, `align`, `wrap`, `leading`, `bullet`, `hang`, `below`, `gap` and the paint keys | a line of type as tall as the box, or lines wrapped at a measure, in the style's face or the one `font` names; see "Text and fonts" below |
| `picture` | `path` | an image file beside the movie file, or beside the member's file for one a cast member names: any format ImageIO reads, such as PNG, JPEG or HEIC |
| `line` | `from`, `to` and the paint keys but `color` and `fill` | a straight line from `from` to `to`, in the space `at` is written in; see "Lines, arcs, polygons and stars" below |
| `arc` | `angles`, `close` and the paint keys | part of the ellipse in the box, from `angles[0]` to `angles[1]` degrees clockwise from 12 o'clock, open or closed by `close` |
| `polygon` | `sides`, `radius` and the paint keys | a regular polygon of `sides` corners in the box, the first at 12 o'clock, filled in `color` (blue), its corners rounded by `radius` |
| `star` | `points`, `inner`, `radius` and the paint keys | a star of `points` points in the box, the first at 12 o'clock, its inner corners at `inner` of the way out, filled in `color` (blue), its points and inner corners rounded by `radius` |
| `ball` | `at`, `radius`, `lit`, `shade`, `far` and the paint keys | a sphere in a part of a member in depth, drawn as the circle the camera sees; see "A member in depth" |
| `block` | `at`, `size`, `radius`, `lit`, `shade`, `far` and the paint keys | a box in a part of a member in depth, `size = [w, h, d]` along the part's axes, drawn as the outline the camera sees with its corners rounded by `radius`; see "A member in depth" |
| `route` | `through`, `radius` | a path in depth a use of a member in depth rides by `travel`, drawn nowhere; see "A member in depth" |

Every shape also takes the keys that place and time it (`at` or `corner`,
`size`, `tilt`, `skew`, `pivot`, `opacity`, `in`, `on`, `clip`, the acts)
and `shadow`, `hide`, `lock` and `wobble`; `liven shapes` lists them.

A mark the list lacks is a new type in
`Sources/LivenKit/Shapes/` and one line in `ShapeKinds`,
written once and then free to every movie. Before that, draw it: a thing
the kinds lack is drawn from `path`, `rect`, `disc` and the figures
(`line`, `arc`, `polygon` and `star`), or taken from the cast, which has
a cast member for many a thing. A `picture` is for a photograph or supplied art,
never a stand-in for a drawing. A `symbol` comes last, for an interface
glyph a movie quotes on purpose.

#### A path

A `path` draws any outline. `d` is SVG path data, every command of it,
absolute (capitals) and relative (lower case): `M` moves the pen, `L`, `H` and
`V` draw lines, `C` and `S` cubic curves, `Q` and `T` quadratic ones, `A` an
elliptical arc, and `Z` closes the outline back to where its `M` began. One
`d` may hold several outlines, each from its own `M`, so a mark with a hole is
one shape.

```toml
[[shape]]
kind = "path"
d = "M 3 12 L 9 18 L 21 6"
box = [24, 24]
at = [540, 960]
size = 300
```

`d` is written in `box`, a width and a height with the origin at the box's top
left and y running down, as an SVG `viewBox` is. The box is scaled to fill the
shape's `size`, so an icon written once in a 24-unit box draws at any size, and
with `size` one number the box's own shape sets the height. With no `box`, `d`
is written in the shape's resting `size`, in pixels. Either way the path is an
ordinary shape: `at`, `corner`, `tilt`, groups, anchors, cast members and every act
work on it.

With `color` the path is filled, by `rule`: `nonzero` (the default) or
`evenodd`, which leaves a hole wherever two outlines overlap. With neither
`color` nor `stroke` the path is a line: stroked in the style's `ink`, 6 pixels
wide, with round ends and corners. `liven check` names a `d` that does not read
by the shape's address and the character where it breaks: "`shape[2].d`: a
number after `C` at offset 14".

Look at every path you write with its points over it: `liven still <movie>
--at <t> --guides --out <png>` draws each anchor and control point (see
"Stills and posters").

In place of `d`, a path may be written through points, which a formula can
move ("A path through points", below), or built from other shapes ("A path
built from other shapes").

#### Writing a path

Write a path's points the way a drawing tool would draw them, and the four
things below keep it right.

- **The box is the path's own space.** `box = [w, h]` is a width and a
  height, and every number in `d` is measured in it: `x` from 0 at the box's
  left to `w` at its right. The box is then stretched to the shape's `size`,
  so `d` never needs to know where the shape stands or how big it is drawn.
  Keep the outline inside the box: a point past its edge is drawn past the
  shape's edge, outside what the Stage selects.
- **y runs down.** `y` is 0 at the box's top and `h` at its bottom, as in an
  SVG and as in the frame, so `M 0 0` is the top left, a point with a larger
  `y` is lower, and a curve's control point above the line has the smaller
  `y`. A shape that comes out upside down was written with y running up.
- **Write an icon in a small box.** A mark written in `box = [24, 24]`, with
  round numbers, reads as itself: its points are few and easy to check, and
  the same text draws it at any `size`, from a 40-pixel badge to the whole
  frame. Write a large drawing in its own pixels only where the path is the
  movie's own picture at one size. A `stroke_width` is in the frame's pixels
  whatever the box, so a small box never thins a line.
- **Two outlines that morph well are written alike.** A move's `d` blends
  point with point in order ("Morphing an outline"), so write the second
  outline as the first was written: the same number of subpaths, each closed
  or open as its partner is, starting at the matching corner and going round
  the same way, and with the same number of segments where you can. A
  square to a diamond is four lines to four lines, the square starting at
  its top left and the diamond at its top, both going clockwise; a circle
  is best written as four quarter curves, so it can become any four-sided
  shape.

Then look at it: `liven still <movie> --at <t> --guides --out <png>` draws
each anchor as a dot and each control point as a smaller dot on its handle, so a
point in the wrong place or a curve bent the wrong way shows at once. A
drawing made elsewhere is better imported than retyped ("Importing an SVG
drawing", below), and one drawn in the app with the pen is already written
this way.

#### A path through points

In place of `d`, `through` lists the points a path passes, 2 to 256 points
`[x, y]` in its box (or its `size`, with no `box`, as `d` is). `joins` says
how the outline passes each: `"corner"` (the default), a sharp turn at the
point; `"smooth"`, a curve through it; or a number, a round of that radius
in the box's units. One value is every point's, or a list gives one for
each point, exactly as many. `closed` joins the last point to the first,
true unless it is written `false`, and an open path's first and last
points take no round.

```toml
[[shape]]
kind = "path"
id = "chest"
box = [100, 120]
size = [100, 120]
through = [[16, 0], [84, 0], [98, 46], [80, 120], [20, 120], [2, 46]]
joins = [14, 14, "smooth", "corner", "corner", "smooth"]
color = "cream"
```

A chest that narrows at the waist, its shoulders rounded. A hat's brim, an
ellipse in depth through four smooth points, and a palm of five rounded
corners:

```toml
through = [[0, 20], [60, 0], [120, 20], [60, 40]]
joins = "smooth"

through = [[10, 0], [70, 0], [80, 50], [50, 90], [0, 60]]
joins = 8
```

The outline is one run of curves, and its segments are fixed by the joins
alone, never by where the points stand: each edge from a point to the next
is one curve, and each round one curve more. A smooth point's curves leave
it along the line from the point before to the point after; a round's ends
stand `r / tan(θ/2)` along each edge from its corner, held to half of each
edge; a round of 0, or across a straight line, is a curve of no length,
kept. So a closed path of six points with two rounds has eight segments in
every frame, whatever a formula does to its points.

That is what `frame.through` is for: a list of exactly as many points,
worked out in each frame, builds the outline again from them, and a clip,
an `op`, a light edge and a hand's wobble all see the same segments.
Turned in depth with the functions of "Bingo", the chest above becomes a
trunk that yaws:

```toml
bingo = """
# The chest's corners about its middle with y up, the eye at that height, laid in its box.
fn corner(p, yaw) = project(rotx(roty(p, yaw), 12), 0.004) + [50, 60]
fn chest(yaw) = [corner([-34, 60, 10], yaw), corner([34, 60, 10], yaw), corner([48, 14, 0], yaw), corner([30, -60, -4], yaw), corner([-30, -60, -4], yaw), corner([-48, 14, 0], yaw)]
"""
```

with `frame = { through = "= chest(30 * sin(t * 180))" }` on the path. A
`through` of another count is refused when the movie is read, naming both.
`through` beside `d` or `op`, and `joins` or `closed` without `through`, are
refused, each naming the key. The Stage does not drag a `through` path's
points; they are edited in the file.

#### A path built from other shapes

In place of `d`, a path may give `op` and `of`, and its outline is built from
other shapes' outlines: `of` names two or more shapes with an outline (`liven
shapes` lists them) by `id`, and `op` combines them in order, the first with the second, that with
the third, and so on.

| `op` | Leaves |
|---|---|
| `union` | everything inside any of them |
| `subtract` | the first, less every later one |
| `intersect` | only what is inside all of them |
| `exclude` | what is inside an odd number of them, so where two overlap is empty |

```toml
[[shape]]
kind = "disc"
id = "plate"
at = [640, 360]
size = 400
hide = true

[[shape]]
kind = "disc"
id = "bite"
at = [800, 260]
size = 160
hide = true
move = { at = 1, dur = 0.6, to = [780, 280] }

[[shape]]
kind = "path"
op = "subtract"
of = ["plate", "bite"]
color = "amber"
```

The operands are taken as they stand in each frame, so moving, growing,
turning or morphing one animates the result; they are usually hidden, and a
hidden one still counts. The result is painted by its own paint keys and
takes `draw`, `clip` (and can be what another shape clips to), `appear` and
`exit` for their fade, `blink`, `hide` and `lock`. It has no place of its own,
since its place is its operands': `at`, `corner`, `size`, `skew`, `pivot`,
`on`, `fly`, `move`, `tuck`, `accent` and `physics` are errors on it, and
so is any key of its `frame` but `opacity` and `z`, which place nothing; a
move cannot travel `along` it, and the Stage does not drag it. It may
stand in a group or in a cast member: with `in`, or as a cast member's shape, it is drawn
where its operands are, which stand in that group, and the group's fade and
`hide` reach it. `liven check` names an `of` that names
no shape, names a kind with no outline, or names the path itself, directly or
through another path built by `op`. Core Graphics does the geometry. A
`union` that is hidden or paints nothing, with no `radius`, `echo`, `reach`
or `physics`, and whose outline nothing else reads (no `trace`, further `op`,
`floor`, move `along` it, or formula's `along`, `heading` or `length`), is
read only as a `clip`: the painter then clips to its operands' joint
coverage, each filled by its own rule, and never combines them, which keeps a
silhouette many lines are clipped to cheap while it moves. It stands at the
box of its operands together, which is its union's box. A
`radius` on the result rounds the straight corners of the combined outline,
in the pixels of the space the path is written in (see "Rounded corners").

#### Paint

`path`, `rect`, `disc`, `text`, `line`, `arc`, `polygon` and `star` share the keys that paint an outline:

| Key | Is | Default |
|---|---|---|
| `color` | the fill: a paint, as below | blue on a `rect` and a `disc`; none on a `path` |
| `fill` | `false` leaves the inside empty, drawing the outline alone | `true` |
| `stroke` | the outline's paint; none means no outline | none |
| `stroke_width` | the outline's width, in the shape's pixels | 6 |
| `cap` | the ends of an open outline: `butt`, `round` or `square` | `round` |
| `join` | the corners: `miter`, `round` or `bevel` | `round` |
| `dash` | lengths in pixels, dash then gap, repeating: `[12, 8]` | none |

```toml
[[shape]]
kind = "disc"
fill = false
stroke = "teal"
stroke_width = 10
dash = [24, 12]
at = [540, 960]
size = 400
```

A paint is a palette role or `#rrggbb`, as everywhere, or `#rrggbbaa`, whose
last two digits are its opacity (`#ff000080` is red at half); or the name of
a gradient the style defines; or a gradient written in place, as a table:

```toml
[style.gradient.dusk]                    # or [gradient.dusk] in a style file
stops = [[0, "violet"], [0.6, "pink"], [1, "amber"]]
angle = 90

[[shape]]
kind = "rect"
color = "dusk"
stroke = { from = "white", to = "teal", radial = true }
at = [540, 960]
size = [800, 500]
```

A gradient is `from` and `to`, each a color, or `stops`, a list of
`[place, color]` pairs with places from 0 to 1 in order. It is linear at
`angle` degrees, 0 (the default) running left to right and 90 top to bottom,
or with `radial = true` it runs from the center out to the box's edge, an
ellipse the box's own shape, so a radial `disc` ends at its rim in its last
color. A gradient spans the shape's box, so it travels, grows and tilts with
the shape; on a stroke it spans the same box, and the stroke shows the part of
it the outline crosses. A name is a palette role before it is a gradient.
Gradients are for these three kinds; the other marks keep their flat colors,
and the ground keeps its own `to`.

The stroke is centered on the outline, so half its width lies outside the box,
and it is drawn over the fill. Its width is the frame's pixels whatever a
path's `box`. A shape with nothing to fill, a `path` with no `color` or any of
the three with `fill = false`, and no `stroke` is stroked in the style's
`ink`, since an outline with no paint at all would draw nothing. With none of
these keys a `rect` and a `disc` draw exactly as they always have: filled, with
no outline.

Three more keys draw the Tooled manner's lines (`Presets/tooled/docs/tooled.md`):

| Key | Is | Default |
|---|---|---|
| `edge` | `true` draws the light edge: the outline again in the palette's `edge` color, offset right and down by the style's `edge_offset`, behind every shape of the group or sprite it is in | `false` |
| `core` | a second, narrower line run down the stroke, in its own paint, with the stroke's cap, join and dash: a tube drawn as one shape | none |
| `core_width` | the core's width, a number or `line`, `detail` or `fine` | half the stroke's |

`stroke_width` and `core_width` may name a width of the style's `[drawing]`,
`"line"` for an outline, `"detail"` for a line inside one or `"fine"` for the
outline of a thing whose parts the line would fill in, in place of a
number ("A style"). The light edge is stroked at the style's `edge` width,
or at the shape's own stroke width where it has no fill (an open line), with
the shape's cap and join, clipped as the shape is, faded with it and cut to
what its `draw` has revealed. Each edge in a group or sprite is drawn just
before that group's first shape, so no edge lies over a neighboring part,
and the light falls from one side however the thing is turned. An `edge`
is drawn in the role `edge`: the style's own, or the one laid under it
(Neomod's `cream` on a light ground). A `core` needs a stroke
(`liven check` refuses one on a shape with none), and a `core_width` at or
above the stroke's.

```toml
[style.palette]
edge = "#fff4d6"
peony = "#e8657a"

[[shape]]                  # a neck as one tube: an ink line with a peony core, and the light edge behind it
kind = "path"
d = "M 0 100 C 20 40 60 20 100 0"
box = [100, 100]
stroke = "ink"
stroke_width = 18
core = "peony"
core_width = 10
edge = true
at = [540, 960]
size = [300, 300]
```

#### Glow

`glow` on a shape draws light round it: its own coverage, blurred, in a
color, under the shape and at no offset. It is a table of `color`, a role of
the style or hex, which it needs, `blur`, how far the light spreads in px of
the frame, as the style's shadow's `blur` is (16 by default, above 0 and at
most 400), and `amount`, how much of it shows, from 0, none, to 1, the
default. `frame.glow` sets the amount in each frame, so a lamp that comes on
is a formula of `t`, and a glow fades with its shape's `opacity`. A glow is
light, not a shadow, so the rule that a shadow darkens a place once leaves it
alone, and a shape may cast both.

```toml
[[shape]]                  # a neon legend that comes on after a second and hums
kind = "text"
text = "OPEN"
color = "#ff5fa8"
glow = { color = "#ff5fa8", blur = 28 }
frame = { glow = "= clamp(t - 1, 0, 1) * (0.75 + 0.25 * sin(7 * t))" }
at = [540, 960]
size = 200
```

A glow is one shape's: a group and a cast member's use that write `glow` are
refused, and so are a form, a mark and a route; give it to the shapes inside.
A `frame.glow` on a shape with no `glow` is refused, since it has no color
or blur to show.

#### Lines, arcs, polygons and stars

Five kinds are written by numbers rather than path data. Each is an outline
painted by the paint keys, as a `path` is, so it takes a stroke, a `draw`, an
`edge` and a `core`, and may be clipped to, traced and combined by `op`.

A `line` runs from `from` to `to`, each a point in the space `at` would be
written in: the frame's, or its group's or cast member's. It is placed by its ends,
so `at`, `corner`, `size` and `tilt` are errors on it, as are two ends at one
point; the engine stands it at their midpoint, its length its width and its
direction its tilt, so a move, a `frame` formula or an act moves and turns
it as any shape. It has no fill: it is stroked in `ink` unless its `stroke`
says otherwise. On the Stage a line is dragged by its ends; it is not
resized or turned there, and its ends are typed in the Property Inspector.

```toml
[[shape]]
kind = "line"
from = [240, 960]
to = [840, 760]
stroke_width = "line"
draw = { at = 0.5, dur = 0.8 }
```

A `limb` is the flesh on a bone. It runs from `from` to `to` as a line does
and is placed by them as a line is, so it takes no `at`, `corner`, `size` or
`tilt`, but it is an outline with a fill: `width[0]` across at `from` and
`width[1]` at `to` (one number is both), tapering between, each end a half
round about its point. Two limbs that share a joint and a width there meet in
one round, so a thigh and a shin are one leg however the knee bends. `swell`
pushes each side out at `belly` of the way along (0.05 to 0.95, 0.4 by
default), by that many pixels, or in where it is negative: `[left, right]`
going from `from` to `to`, one number both. It is a muscle: a calf is a shin
with a swell high on one side. `flat` cuts an end square at its point, `from`,
`to` or `both`: a hem or a cuff. It fills in `color`, blue by default, and
takes a stroke as a `path` does.

Every number of it may be a formula, so in a cast member whose measures are
params a build is changed by changing them: the bones are the data and the
flesh follows.

```toml
[[shape]]
kind = "limb"
from = [540, 700]           # the knee
to = [540, 960]             # the ankle
width = [90, 56]
swell = [0, 22]             # a calf, on the right going down
belly = 0.3
flat = "to"                 # the trouser's hem
color = "navy"
```

Its ends, widths and swell may also be set in each frame by `frame.from`,
`frame.to`, `frame.width` and `frame.swell` ("In each frame: frame"), so a
bone moves by formula and the flesh follows it. That is how a limb is drawn
turning in depth: a forearm pointed at the viewer is short and thick, its
`to` near its `from` and its width up, and seen from the side long and
tapered. A formula over the time does both:

```toml
[[shape]]
kind = "limb"
from = [540, 700]           # the elbow
to = [700, 700]             # the wrist, seen from the side
width = [56, 40]
frame = { to = "= [570 + 130 * abs(cos(t * 90)), 700]", width = "= [56 + 20 * abs(sin(t * 90)), 40 + 24 * abs(sin(t * 90))]" }
color = "skin"
```

An `arc` is part of the ellipse inscribed in its box, from `angles[0]` to
`angles[1]` in degrees, 0 at 12 o'clock and growing clockwise; the second is
past the first, and the sweep is at most 360. `close` leaves it open
(`none`, the default), closes it with a `chord`, or runs it through the
center as a `pie`. An open arc has no fill unless it gives a `color`, as a
`path`.

```toml
[[shape]]
kind = "arc"
angles = [-90, 90]          # the top half, from 9 o'clock to 3
stroke = "ink"
at = [540, 960]
size = [400, 400]

[[shape]]
kind = "arc"
angles = [0, 120]
close = "pie"
color = "amber"
at = [540, 1400]
size = [300, 300]
```

A `polygon` is regular, its `sides` corners (a whole number, 3 to 64) on the
ellipse inscribed in its box, the first at 12 o'clock. A `star` has `points`
points (2 to 64) on that ellipse, the first at 12 o'clock, between them
inner corners on the same ellipse scaled by `inner` (0.05 to 0.95, 0.4 by
default). Both fill in `color`, blue by default, as a `rect` does.

```toml
[[shape]]
kind = "polygon"
sides = 6
color = "teal"
at = [340, 960]
size = [240, 240]

[[shape]]
kind = "star"
points = 5
inner = 0.45
color = "yellow"
stroke = "ink"
at = [740, 960]
size = [240, 240]
```

#### Rounded corners

A `polygon`, a `star` and a `path` take `radius`, in pixels, 0 by default,
which rounds every corner where two straight segments meet into an arc of a
circle tangent to both, as a `rect`'s `radius` rounds its corners. A star's
inner corners are rounded by the same rule as its points. The rounded
outline is the shape's outline for everything that reads one: its fill and
its stroke, a `clip` or a `trace` that names it, an `op` that takes it, a
move that travels `along` it, a `draw`, the light `edge` and the wobble.

```toml
[[shape]]
kind = "polygon"
sides = 3
radius = 24            # a soft triangle
color = "amber"
at = [340, 960]
size = [240, 240]

[[shape]]
kind = "path"
d = "M 0 12 L 12 0 H 40 V 24 H 12 Z"
box = [40, 24]
radius = 10            # a tag: its four corners and its point rounded alike
color = "teal"
at = [740, 960]
size = [400, 240]
```

- **Held to what the corner has room for.** The arc at a corner runs back
  along each side; that reach is held to half the shorter of the two sides,
  so neighboring corners never overlap, and where it is held the corner takes
  the radius that reach gives. At a right angle the reach is the radius
  itself, which is a `rect`'s hold to half its box; a star's sharp point is
  held well before its radius, so a large radius softens it rather than
  cutting it off.
- **A join with a curve is left as written.** On a `path`, only a corner
  between two straight segments is rounded: where a curve meets a line, or
  another curve, the join is the one the path draws. A curve drawn straight,
  its control points on the line between its ends, counts as a straight
  segment. An open path's two ends are not corners; a closed path's closing
  corner is one.
- **An `op` path rounds the combined outline**, the corners the operands make
  together, not each operand's.
- **A morph is rounded in each frame.** A move's `d` pairs and blends the path
  data as written, and the blended outline is rounded, so a square with a
  radius becomes a diamond with the same soft corners.
- **It scales with a sprite** as a `rect`'s does: in a cast member whose lines
  follow its scale (`lines = "scale"`), a radius of 40 drawn at half size is
  20, and the corners keep their shape.
- **It is the kind's own key.** A move and a state cannot change it, and a
  radius below 0 is an error.

#### Text and fonts

A `text` is one line of type, as tall as its box. It is set in the style's
face (`[type] font`) unless it names its own. Liven's content is set in IBM
Plex, which is built in: the `tug` look sets its type in Plex Sans Bold, the
`neomod` look in Plex Sans Condensed Bold and the `tooled` look in Plex Serif Bold, and
a face that cannot be found, the style's or a fallback's, is drawn in Plex
Sans Bold. Apple's system face (SF) is drawn only where a
movie or a style asks for it by name, as `system`:

```toml
[[shape]]
kind = "text"
text = "Handwritten"
font = "SnellRoundhand-Bold"   # a face's PostScript name, or a family's name
tracking = 40                  # more space between letters, in thousandths of the size
align = "left"                 # center (the default), left or right, in the box
case = "title"                 # upper, lower or title; as typed where none is said
at = [640, 200]
size = [1000, 140]
```

`font` is looked for in four places, the nearest first: the font files in
`fonts/` beside the movie (`.ttf`, `.otf`, `.ttc`, `.otc`), then those in
the library's `fonts/`, then the faces built into Liven, which are IBM
Plex Sans, Sans Condensed, Serif and Mono in every weight with its italic,
then the faces installed on the Mac. It takes a
face's PostScript name (`Helvetica-Bold`), which is what `liven fonts`
lists in its first column, or a family's name (`Helvetica`), which gives
the family's regular face, or `system` for the system's bold, Apple's SF,
which nothing draws unless it is named. The built-in regular faces are
`IBMPlexSans`, `IBMPlexMono` and `IBMPlexSerif-Regular`, and Sans
Condensed's faces are named `IBMPlexSansCond-…`. A font file
in either folder is used by the movie alone and installed nowhere, so a
movie that keeps its font in `fonts/` beside it draws the same on any Mac,
as one in a built-in face does, the copy Liven carries winning over any
the Mac has installed; one that names a face of the Mac's draws only where
that face is. A name none of the four has is refused, in words that name
the four.

`case` sets the letters in capitals (`upper`), in small letters (`lower`),
or with each word's first letter a capital and the rest as typed
(`title`). The file's `text` stays as typed; everything that reads the
letters, `type`, the outline, a `draw`, a `trace` and Convert to Paths,
reads them cased. Any other word is refused.

`wrap`, px, sets a text as lines that break between words at that measure,
its box's height the size of one line and each line after it `leading`
times that lower (1.4 unless given); a formula may give it. `bullet`, a
color, draws a dot before the first line, `hang` px left of the text's
left edge, and the lines after it stand under the first. `below = true`
stands a text under the text written before it in the file, its first line
`gap` px under that text's last line (by default that text's own line
spacing), its own `at` giving only how far across it stands; `below` may
name a text by its `id` instead. The first text of such a run writes its
own `at`. These
are what a notebook's column is set with (`docs/folios.md`).

A text has an outline, the contours of its letters in reading order, and so
takes what `path`, `rect` and `disc` take:

- **The paint keys.** `color` is its fill (white where none is said),
  `stroke` an outline round each letter, and either may be a gradient
  ("Paint"). `fill = false` leaves the letters hollow.
- **`clip`, `trace`, `along` and `op`** may name a text by its `id`: a
  picture clipped to a word, a dot traveling round its letters, a word cut
  out of a rect.
- **`draw`.** A `draw` on a text writes it: the pen runs along the letters
  in order, and each letter is filled as its contours are finished. This is
  the one place a `draw` touches the fill. A text with a `stroke` is written
  in that stroke; one with none is written by a thin pen in its fill, which
  a finished letter no longer shows, so it needs no stroke to be drawn.
  `enter = "write-on"` is that draw as a move. With `pen = "hand"` the draw
  writes the letters as a hand would instead ("Writing by hand").
- **`type`** shows the first so many characters, as before, and an outlined
  text types the same way.

A text with only a color is drawn as it always was, by the Mac's text
drawing; one with a stroke, a gradient, a `draw` or a `trace` is drawn from
its outline.

#### Writing by hand

`pen = "hand"` on a text's `draw` writes its letters as a hand would, with
no pen path for anyone to draw. The engine works out from each letter's
shape where a pen goes: the letter thinned to its middle line, cut into
strokes where its lines meet, and the strokes put in a hand's order.
Strokes go left to right and top to bottom, a vertical is drawn downward
and a horizontal rightward, a bowl on a stem's left comes before the stem,
a stroke that starts where the last ended carries on without a lift, and
dots and crossbars wait until the rest of the letter is done. The draw's
time is shared among the letters and their strokes by length, with a short
lift between strokes, and each letter shows only under the pen's line so
far, as wide as the letter's own stroke is there. A finished letter shows
whole.

```toml
[[shape]]
kind = "text"
text = "Liven"
font = "SnellRoundhand-Bold"
at = [640, 360]
size = [900, 220]
draw = { at = 0.4, dur = 2.4, ease = "linear", pen = "hand" }
```

`enter = "handwrite"` is that draw as a move, linear, in 1.6 seconds. A
letter the rules cannot read, one with no middle line to follow or more
strokes than a hand would write, is wiped on from its left across its box
in its share of the time, so no frame is ever missing a letter. The rules
are for writing left to right; other scripts take what the rules make of
them, or the wipe.

`pen` takes `hand` alone, and only on a `text`'s `draw`. A text written by
hand is written by hand in every one of its `draw`s or in none. A `draw`
with no `pen` writes the letters as before, and `write-on` and `trace` are
unchanged.

The pen path the rules worked out is drawn by `still --guides`,
`draw_frame`'s `guides` and the Stage, over the text: each stroke as a
line, with a dot where the pen comes down and a ring where it lifts. Where
it is wrong, Convert to Pen Path writes it into the movie to be mended
("Correcting a pen path").

#### Converting text to paths

A text's letters can be written out as paths, for what a live outline
cannot do: editing a letter's points, or morphing one letter by a move's
`d`. `liven outline <movie> <shape>` does it from the command, and Edit,
"Convert to Paths" in the app. It is one way: the paths no longer know the
text, its font or its spacing.

```
Converted `Outline it` to the group `title`: 9 paths, one a glyph.
```

What it writes:

- A group that stands where the text stood and takes its name: the text's
  `id`, or a name made from its words (`outline-it`) where it has none. The
  group carries the text's `at` (a `corner` as the center it gave), `tilt`,
  `in`, `on`, `clip`, `trace`, its acts, `hide`, `lock` and its note.
- One `path` a glyph, in reading order, in the text's place among the
  `[[shape]]` entries, so the draw order holds. Each is in a box of its own
  bounds and carries the text's paint, `shadow` and `index`.
- A `draw`, a `type` and a `tuck` are not carried, since a group has none;
  the line it ends with names any it dropped. A gradient then spans each
  letter and no longer the word, and each letter casts its own shadow.

A text that another shape names as its `clip`, `trace`, `along` or `of` is
not converted, since a group has no outline: the movie is read again before
it is saved, and the error is shown.

**A font whose file restricts it is refused.** A font file declares what
may be done with it in the `fsType` field of its `OS/2` table, and
converting is refused where that says Restricted License embedding, where
Preview & Print is the most it allows (that level is for a document opened
read-only, and paths in a movie are there to be edited), and where only the
font's bitmaps may be embedded. It goes ahead for Installable and Editable
embedding, and for a font with no such table. Every font the line is set in
is asked, a fallback for a missing character among them, and the refusal
names the font and the reason:

```
Convert to Paths is refused for the font Example Script (`ExampleScript-Regular`): its file declares Restricted License embedding, under which the font is not modified, embedded or exchanged without its owner's permission. The text draws, draws on, writes by hand and traces as it is; what is refused is writing the font's outlines, or a line worked out from them, into the movie
```

Nothing else is gated: a text drawn, drawn on with `draw` or `write-on`, or
revealed with `trace` renders frames from the font and writes none of its
outlines anywhere. A refusal is not to be worked round by writing the
letters as `path` data by hand. A font's license may restrict more than its
file declares; which fonts a movie uses is its author's choice to make.

#### Correcting a pen path

A text written by hand can have its pen path written out, for a letter the
rules got wrong: `liven outline <movie> <shape> --pen` does it from the
command, and Edit, "Convert to Pen Path" in the app, as one undo step.

```
Wrote the pen path of `Hit` as the hidden path `hit-pen`: 7 strokes; the text now traces it.
```

What it writes:

- A hidden `path`, `fill = false`, just before the text among the
  `[[shape]]` entries: one subpath a stroke in the order the pen writes
  them, in a box the text's size, standing where the text stands with its
  `tilt`, `skew`, `pivot`, `in`, `on`, `index` and moves. Its `id` is the
  text's with `-pen` after it, or a name made from its words. A wiped
  letter is a line run up and down its box from left to right.
- The text's `draw`, or its `enter = "handwrite"`, moved onto the path as a
  plain `draw` with its times.
- On the text, `trace` naming the path and a `trace_width` wide enough that
  every letter is whole once the line is drawn.

The text keeps its font and its letters, and the movie draws as before:
nothing before the draw, and the text whole after it. From then on it is
an ordinary trace ("Tracing a line"): drag the path's points, or edit its
`d`, and the letters follow. A text that is not written by hand, one whose
draw its template gives, and one that already has a `trace` are refused.

**Convert to Pen Path sits behind the same license gate as Convert to
Paths**, since a pen path is a line worked out from the font's outlines,
and it is refused for the same fonts in the same words. Writing by hand
with `pen = "hand"` renders frames and writes nothing of the font, so it is
never gated. A refusal is not to be worked round by writing the pen path
as `path` data by hand.

#### Importing an SVG drawing

`liven import` takes two kinds of file. Given markdown, a Tug transcript, it
writes the transcript's figures as `[[diagram]]` tables ("A figure from a
Tug transcript", under "Diagrams"); given anything else, an SVG drawing.

`liven import <drawing.svg> --out <member.toml>` converts an SVG file once into
a cast member of `path` shapes, which is then ordinary movie text: each shape can be
edited point by point, restyled, drawn on with `draw` and morphed by a move's
`d`. It is a conversion and not a picture format, so nothing reads the SVG
again. The command ends by saying how many shapes it wrote and what it could
not carry:

```
wrote badge.toml: 14 shapes in a box of 24 × 24; not carried: text ×2, filter ×1
```

It takes `svg`, `g`, `path`, `rect`, `circle`, `ellipse`, `line`,
`polyline`, `polygon`, `use`, `defs`, `linearGradient`, `radialGradient` and
`clipPath`; `transform`, flattened into each path's points; and `fill`,
`stroke`, `stroke-width`, `stroke-linecap`, `stroke-linejoin`,
`stroke-dasharray`, `fill-rule`, `opacity`, `fill-opacity`,
`stroke-opacity` and `color`, as attributes or in an inline `style`,
inherited as SVG inherits them. Everything else is counted by element where
it stands in the file and named in that last line, so nothing is dropped
silently: text, images, filters, masks, patterns, markers, symbols, `<style>`
sheets and animation among them. `title`, `desc`, `metadata` and an editor's
own elements draw nothing and are passed over.

What it writes:

- The viewBox (else the drawing's `width` and `height`) is the cast member's space,
  one unit to a pixel, and its center is the cast member's origin. Use the cast member with
  `scale` to draw it larger.
- Each element drawn is one `path`, in drawing order, whose `box` and `size`
  are its own bounds, so its `d` is written one unit to a pixel and a
  gradient spans the element, as SVG's default does. Each has
  `shadow = false`, since nothing in an SVG casts the style's shadow.
- Colors are hex, with the opacity of the element and its groups folded into
  `#rrggbbaa`. SVG's defaults are written where Liven's differ: an element
  with no `fill` is filled black, and a stroke gets its width, `cap = "butt"`
  and `join = "miter"`.
- A gradient is written in place: its stops (from the gradient its `href`
  names, where it has none), at the angle its two ends make across the
  element. A radial one runs from the center out; its own center and radius
  are not carried.
- A `clipPath` is a hidden `path` with an `id`, `clip-1` onward, that each
  shape it clipped names as its `clip`.

```toml
about = "Imported from badge.svg"

[[shape]]
kind = "path"
d = "M 0 0 L 30 0 L 15 15 Z"
box = [30, 15]
color = "#ffa50080"
shadow = false
at = [25, 27.5]
size = [30, 15]
```

### Diagrams

A `[[diagram]]` is a figure of how something is built, written as names and
order alone: Liven lays it out inside its box and draws it in the look, with
no coordinates in the file. Its `form` names what kind of figure it is;
Liven draws `layers`, the strata a request passes down and what crosses
each boundary, and `states`, what a thing can be and what moves it from one
state to another ("A states diagram", below). `flow`, `sequence`, `stack`
and `tree` are the other forms a diagram names, and each is refused as not
drawn yet.

```toml
[[diagram]]
id = "save"                # its name; `diagram-<k>` when left out
form = "layers"
at = [540, 960]            # the box's center, as a group's `at`; or `on`
size = [960, 1500]         # the box it is laid out in
title = "A keystroke passes through three layers before it is saved"

[[diagram.layers]]         # top to bottom
name = "Editor"            # one line, cut with … where it does not fit
sub = "the browser"        # up to two lines
below = { via = "HTTP", down = "a JSON patch", up = "the new revision" }
cells = [ { name = "Keymap", sub = "binds the chord" }, { name = "Buffer" } ]

[[diagram.layers]]
name = "Server"
below = "one transaction"  # one two-headed arrow with this label on a chip
cells = [ { name = "Save handler" }, { name = "save_revision", mono = true } ]

[[diagram.layers]]
name = "Storage"
tone = "outside"           # a layer beyond the system the figure explains
cells = [ { name = "documents", mono = true } ]
```

A layer is a band across the box with its name and `sub` at its left and its
`cells` beside them, sharing the rest of its width. `below` is what crosses
into the next layer: a string is one arrow each way with that label, and a
table says what goes `down`, what comes back `up` and the channel between
them (`via`, set in the code face); either may stand alone. `mono = true`
sets a cell's name in the code face. The last layer takes no `below`.

Everything follows the box. The type, the gaps and the arrows are all one
measure, the largest that lets every name fit across the box and the whole
stack fit down it, held between 2.2% and 5% of the frame's shorter side; the
stack stands centered in the box. A `sub` or a crossing's label wraps to two
lines and the second is cut with … where it runs on. At the least type a
name too wide is cut with …, and a stack too tall for its box runs past it;
both are noted.

The entry's other keys are a group's: `at` or `on`, `scale`, `tilt`,
`opacity`, `in`, `enter`, `leave`, `accent`, `clock` and the rest, so a
diagram flies in, fades and is placed as a group is. It takes no `each`,
`frame`, `physics` or `behave`, since it is laid out once, and no `=`
formula anywhere. It is refused with no `form`, a form Liven does not draw,
no `size` or one not two numbers above 0, no layers, a layer with no name or
no cells, a cell with no name, and an `id` with a dot or one already a name.
An unknown key, a `tone` other than `outside`, a `mono` that is not true or
false, a `below` table naming none of its keys and a `below` on the last
layer are noted and left out; over six layers or four cells in a layer is
noted and drawn. `liven check` prints a diagram as one line, its form and
how many parts it drew, and its notes under their own heading.

A diagram draws beneath the movie's own shapes, in the file's order among
diagrams, and its parts are named so a thing can stand `on` one: the group
is `<id>`, its title `<id>/title`, layer `n` the group `<id>/layer-<n>`
with its `band`, `rule`, `name` and `sub-<j>`, and cell `c`
`<id>/layer-<n>/cell-<c>` with its `name` and `sub-<j>`, so
`on = "save/layer-2/cell-1"` stands a thing at the middle of that cell. A
crossing's parts are under `<id>/layer-<n>/below/`: `arrow`, `head-down`,
`head-up`, `chip` and `label-<j>` for a string, and `down`, `up`, their
`-head` and `-label-<j>`, `via-chip` and `via` for a table. No part is
written by the file, so none is edited in the app: the entry is.

#### A states diagram

A `states` diagram is what a thing can be, and what moves it between
states. It is written as two lists, as names and order alone:

```toml
[[diagram]]
id = "link"
form = "states"
at = [540, 960]
size = [960, 1500]
title = "A dropped connection retries until it is closed"
start = "idle"             # the state it begins in; the first on the main line when left out
# orient = "vertical"      # or "horizontal"; left out, the layout chooses
states = [
  { id = "idle", name = "idle", sub = "no socket yet" },
  { id = "connecting", name = "connecting", sub = "handshake in flight" },
  { id = "open", name = "open", sub = "frames flow", tone = "good" },
  { id = "closed", name = "closed", end = true },
  { id = "backoff", name = "backoff", tone = "caution", under = "connecting" },
]
transitions = [
  { from = "idle", to = "connecting", label = "connect()" },
  { from = "connecting", to = "open", label = "hello", tone = "good" },
  { from = "open", to = "closed", label = "close()" },
  { from = "open", to = "connecting", label = "the server drops it", dashed = true },
  { from = "connecting", to = "backoff", label = "refused", tone = "caution" },
  { from = "backoff", to = "connecting", label = "timer fires" },
]
```

A state is a box with its `name` and up to two lines of `sub`; `tone` is one
of `good`, `bad`, `caution` and `outside`, painted from the look's `[pen]`,
and `end = true` gives it a second outline inside its first. The states
without `under` stand on the main line in the order written, the path when
all goes well; a state `under` another on the main line hangs beside it,
for a failure or a side exit. The start is a dot with a short arrow into
`start`.

A transition joins two states by their `id`s, with an optional `label` on a
chip, a `tone` and `dashed = true`. Where it goes follows from where its two
ends stand: to the next state on the line it is a straight arrow; between
any other two on the line it runs round over the line in a lane of its own,
the shorter lanes nearer; between a state and its side state it crosses the
gap between the rows; and from a side state into another column it runs
back along the side row, or round beyond it where another side state stands
in its way. A transition from a state to itself, between two side states,
or into a side state from anything but its own is dropped and noted.

With `orient = "horizontal"` the main line runs across the box, its side
states beneath it; with `"vertical"` it runs down, its side states to its
right and its lanes down its left. A written `orient` is always followed.
Left out, the figure is laid out both ways and drawn the way whose measure
is larger, across where both reach the cap, so a tall box draws a long line
down it and a wide one across it. The measure is held between the same
floor and cap as `layers`', and the figure stands centered in its box; at
the floor, a title wider than the box is cut with … and a figure too large
for its box runs past it, each noted. A main line of over five states
across, or seven down, more than one side state beside a state, and more
than three lanes are each noted and drawn.

A slip is noted and left out, and the movie draws: a state with no `id` or
no `name`, an `id` given twice, an `under` that names nothing, itself or a
side state, a `start` that names nothing, an `orient` that is neither word,
an unknown key, a `tone` not one of the four, and a transition that names a
state that is not there. A states diagram is refused only with no `states`,
or none with both an `id` and a `name`.

Each state is the group `<id>/state-<n>`, `n` counting the states as
written, with its `box`, `ring` for an end state, `name` and `sub-<j>`, so
`on = "link/state-2/box"` stands a thing at the middle of that state. The
start is `<id>/start/` with its `dot`, `line` and `head`, and transition `k`
is `<id>/transition-<k>/` with its `line`, `head`, `dot`, `chip` and
`label-<j>`, all in the diagram's group. `Examples/states-diagram.liven` is one,
drawn down a tall frame, in each look.

In a movie with shots, a diagram is written in a shot as `[[shot.<name>.diagram]]`,
known as `<shot>/<id>` and in the shot's group, as a shot's shape is; one
outside every shot, in a camera or footage shot, or standing `on` an anchor
is refused. `Examples/layers.liven` is a diagram in each look.

#### A figure from a Tug transcript

A Tug transcript exported as markdown holds each of its figures as a fenced
`tugdiagram` block of JSON. Liven reads that text itself and writes each
`layers` or `states` figure as the `[[diagram]]` that draws it, by rote and
with no model, so names, labels and order arrive exactly as written:

```
liven import <transcript.md> [--out <diagrams.toml>]
```

Without `--out` it prints the tables, ready to paste into a movie, each
placed at the default frame's center in a box of the frame less 60 px on
every side (`at = [540, 960]`, `size = [960, 1800]`; move or resize it
after). Each figure's `id` is its title in kebab case, cut at a word to 40
letters. A figure in a form Liven does not draw yet, `flow`, `sequence`,
`stack` or `tree`, writes nothing and is named in a comment after the
tables, as is a fence that is not a JSON object or names no form; nothing
is approximated. With `--out` the tables go to that file and those lines
are printed instead. A file holding no figure Liven draws ends in an
error.

Liven owns this reading, and needs nothing of Tug's to do it. The fields it
reads by name are its own diagram fields, which were made Tug's names on
purpose: an entry's `title`, `start` and `orient`; a state's `id`, `name`,
`sub`, `tone`, `end` and `under`; a transition's `from`, `to`, `label`,
`tone` and `dashed`; a layer's `name`, `sub`, `tone`, `below` and `cells`;
a cell's `name`, `sub` and `mono`; and a crossing's `via`, `down` and `up`.
It leaves out `tugdiagram`, `motion` and the keyed table's `key`, `what`
and `where`, which a Liven diagram does not draw. Any other field is
carried into the table, where the diagram's reader notes it and leaves it
out, so a field the format gains is said rather than lost.

### A choreography

One overture is too particular for shapes and acts: the window pile of
`short-layout`, where each landing nudges the windows under it and the
losers are thrown clear. It is its own type (`Pile.swift`), and its movie
file says `choreography = "pile"` with `lands`, `snap`, `until`, `fade`; every
other file draws by the default choreography, `movie`, once written `scene`,
which is read as `movie` and offered for upgrade. It
takes its colors and its Stage from the style like any other. Reach for a
new choreography only when the acts above cannot say it. Its times are edited
on the app's Score ("The app"); what it does with them stays in code.

The nudge, a window answering another's arrival by where the two stand, is
written in Bingo in `Examples/nudge.liven`: six windows that fly in, five
of them pushed by `frame` formulas that read where the next ones stand and
when they land. Tests compare it with the pile frame by frame. The pile
itself, its snap and its losers thrown clear, stays in code.

### Referring to another movie

A series of movies shares a frame, a rate, a look and a cast. Each movie names
the files it shares with a top-level `refer`, one path or a list, read from the
movie's own folder:

```toml
refer = "../show.liven"           # or a list: ["../show.liven", "../look.liven"]
end = 2

[[shape]]
like = "maya"                     # a casting the shared file gives
at = [480, 620]
```

A referred file is an ordinary movie: it opens, checks, draws what it draws
and exports like any other, so the series' shared values are changed by
opening it. What it gives a movie that refers to it, laid under the movie's
own values:

- `size` and `fps`, where the movie writes none;
- `[style]`, `[physics]`, `[light]` and `[camera]`, table into table, so a movie that changes one
  setting keeps the rest;
- `[template.<name>]`, `[data].<name>` and `[cells].<name>`, by name: the
  movie's own of a name wins whole;
- its `bingo` block, whose `let` and `fn` names the movie reads below its own
  block and above `bingo/` beside it.

Nothing else is given: the picture and its timing (`[[shape]]`, `[group]`,
`[beats]`, `[stills]`, `poster`, `[state]`, `go`, `[narration]`, `end`, `clear` and
`choreography`) are each movie's own. A referred file may refer in turn. The
nearer file wins: the movie's own values over what it refers to, an earlier
file of a list over a later one, and a file over what it refers to itself. A
`refer` that comes back round to a file on its way is refused when the movie is
read, naming the loop, and so is a file that is not there, a cast member, and a file
that does not parse. A movie whose `choreography` is `pile` takes only `size`,
`fps`, `[style]` and `[cells]`, since a pile reads nothing else.

A path a referred file writes in what it gives, a style named by its `.toml`
or a data list's `file`, is read from that file's folder. Each referred file's
folder is looked in after the movie's own and before the library, for cast members,
moves, behaviors, Bingo files, fonts and pictures, so a member in `props/`
beside the shared file serves every shot.

**Taking a group or a shape.** A movie draws a group or a shape a referred file
draws with `take`, which names a `[group.<name>]` or a shape's `id`:

```toml
[[shape]]
take = "title"
id = "title"                      # the group's name; `title#1` without it
at = [960, 180]
fly = { land = 0.5, from = [0, -400] }
```

The entry becomes a group at its own place, with what the group holds, as it
stands in the referred file, inside it; a taken shape stands at the entry's
`at`. Beside `take` and `id` the entry takes a group's keys. The taken group's
own place, scale and acts are not carried, and what is taken reads its times
from the taking movie's markers. A thing that moves by `each`, `on`, `tuck`,
`frame`, `behave`, `physics` or a formula is refused, and so is a `clip`,
`trace`, `of` or `along` that names a thing outside what is taken.

`liven check` says what a movie was given:
`refers to: ../show.liven (gives size, fps, style, 1 template, 1 data list, bingo)`.
In the app the Property Inspector's References section lists the movie's
references, each as its file's icon and name, the path as written its
tooltip, with Open and Remove as two small icons at its right; a file that
is not there is named in the caution color and has Remove alone. The plus at
the section's head adds one. The Document section shows a value the movie
takes with the file it came from under it. Every edit writes the movie's own
file: changing a taken value writes the
movie's own over it, and the shared file is changed by opening it. What is
taken is not the movie's to edit on the Stage. The assistant reads a referred
file and never writes one. A copy of the movie, by Save As… or a template,
names the same files from its new place, and the referred files are never
copied. `Examples/series/` is a series: `show.liven` and two shots in `shots/`.

## Bindings

A Short's shapes end on real UI. The driver writes those rects to
`shot.json` under `notes`, and `vid short` hands every one of them to
the movie under its path: `notes.atoms.session` is the cell `atoms.session`,
the second of `notes.rows.top` is `rows.top.1`. Each is given twice: as it
stands in the frame while the camera holds the recipe's `view` (what `cell`
names) and in captured pixels (what a `crop` shape cuts from). So a new
Short needs no new code in the composer: the driver notes a rect, the movie
names it.

The recipe in `Sources/ComposeKit/ShortRecipes.swift` is now only `"overture": {"view": "<the view
the camera holds>"}`. The composer refuses a cut whose camera leaves that
view before the overture is over, and one whose movie names a rect the
recording does not have.

`vid short` leaves the bindings at `$TUG_SHOTS_OUT/<slug>-overture.bind.json`,
which is where `vid overture <slug>` finds them. A standalone movie has no
bindings; it can write rects of its own under `[cells]`.

Outside `vids`, a movie's bindings are the file `<movie>.bind.json` beside it, wherever the movie is drawn: `chirp.toml`'s and `chirp.liven`'s are both `chirp.bind.json`. `liven export`, the app's Export Folder… and the app's window all read that one file (`FolderExport.bindingsFile`), so they agree by construction, and a folder of movies carries its bindings with it. `liven render --bind` and `liven still --bind` name another file, as an explicit override.

`--bind` also takes a shoot bundle, the folder `liven shoot run` writes, with `--shoot-view x,y,w,h` saying where the shot window stands in the movie's frame: its anchors become the movie's crops and cells. "Shoots", near the end of this reference, says how a bundle is made and read.

A movie's data is handed to it the same way, as `<movie>.data.json` beside it or with `--data <name>=<file>`; "Data: each over rows" says how.

## A movie's file

A movie's own extension is `.liven`. Its text is TOML, exactly as a `.toml` movie's is: the extension gives the Finder a type it opens in Liven and tells apart from any other TOML file, and leaves room to change later without changing what a movie is called. A `.toml` movie reads, edits and exports as it always has and is never renamed behind anyone's back, and a `.json` movie is the engine's other reader. Only movies take the extension: styles and cast members stay `.toml`, since each is found by its bare name in `styles/` and `props/`, and bindings stay `<movie>.bind.json`. Every place that picks movies by extension (`SceneFiles` in the engine) takes all three.

TOML stays the syntax on its merits. Notes are comments, and JSON has none, so a note written by hand would need a field and lose its place; `[[shape]]` reads as a list of things and diffs line by line; people and models write it well; and `SceneFile`'s lossless editing, every posted Short and `vids` stand on it. JSON5 and JSONC have no reader in Apple's frameworks and would be a second parser of the package's own for less, and YAML's meaningful indentation and implicit types are a hazard in a file a model writes.

## The app

`Liven.app` opens a movie, plays it, and edits it on the Stage, in the Property Inspector and on the Score, writing each
change straight back to the file it opened by the rules of "What an edit
keeps" below. Build it with `./build` (`--dev` for Liven Dev, a second app with its own bundle id, settings and icon
that stands beside Liven, `--unoptimized` or `--whole-module` to compile another way, `--out <path>` to put it
elsewhere, `--no-launch` to leave a running Liven alone), which gives a signed `Liven.app` at the package's root, or
`.build/Liven Dev.app`; `Liven.xcodeproj` builds the same app from the same
sources, plist and icon. Its code is `Sources/LivenApp/` (AppKit, no SwiftUI)
over `Sources/LivenAppCore/`, the logic that needs no window and is tested in
`Tests/LivenAppTests/`. A movie's window opens at once and shows the movie once it has been read, and an edit is saved and shown once the movie has been read again, the Stage keeping its picture meanwhile.

Down the window's left, the full height, is the sidebar: the assistant,
where a sentence goes to an AI that writes the movie, and the Cast, its
second tab. The app exports a
movie, or every movie of a folder, as a video in three formats, as frames
or as stills.

```bash
./build
open -a ./Liven.app Examples/chirp.toml      # or open a .liven, .toml or .json movie from the Finder
```

- **The File menu.** New, New Cast Member…, Open…, Open Recent, Close,
  Save…, Save As…, Import… and Export, a submenu. What is made from a
  movie's script is reached where it is used: Make Cast for Script… from
  the Cast's head and Make Shots for Script… from the Shots tab.
  The library is chosen in Settings ▸ General.
- **A new movie.** File, "New" (⌘N) opens an untitled movie at once, asking
  nothing: a `.liven` file holding `size` and `fps` on an empty Stage, the
  size and rate Settings' New movies give, Vertical HD at 30 fps until they
  are changed. Until it is saved it is an untitled document as any Mac
  app's is: its window is "Untitled", then "Untitled 2", it has no file of
  its own, and it is in no list of recent documents. Its text is kept in
  `~/Library/Application Support/Liven/Drafts/`, every edit written there as
  usual; File, "Save…" (⌘S), or the question closing it asks, copies it
  where the panel says with what is beside it and goes on there, and
  closing it with Delete removes it. Quitting does as the Mac is set to:
  where it keeps an application's windows, an untitled movie is not asked
  about and opens again, untitled, at the next launch, as it does after a
  crash; where it closes them, each is asked about. It writes `[style] name` too, the look Settings'
  New movies names, `neomod` until that is changed.
  Format, "Stage Size…" sets `size` on an open movie, from the standard
  video sizes (4K UHD, HD, 720p, their vertical forms and square), each with
  its half width beside it, so two half-width movies stand side by side in
  the full one, or a custom width and height; the shapes stay where they are
  written.
- **The toolbar.** Along the window's title bar, as Keynote's: at the left
  the sidebar toggle and the Control Panel, Back One Frame, Play (Pause while
  playing), Forward One Frame and the loop toggle; in the middle Insert's
  items, Shape (a pull-down of the kinds with their symbols), Path (the
  pen), Text, Symbol,
  Picture and Cast Member (a pull-down of the cast members to use); at the right the
  Property Inspector toggle. It holds no tab selector: the sidebar's tabs
  stand at the head of their own rail, and the Property Inspector has none.
  Each item does what its menu item does and is offered when that
  is, so the two never disagree. View, "Customize Toolbar…" rearranges it,
  and the arrangement is kept for every window.
- **The Window menu.** Above the open windows it lists the parts of a
  movie's window by Director's names: Stage (⌘1), Control Panel (⌘2), Cast
  (⌘3), Score (⌘4), Storyboard (⌘5), Audition (⌘6), Property Inspector and
  Library Palette. Storyboard is offered only for a movie with shots, and
  Audition for every movie and never a cast member's window. Liven holds them
  all in one window, so each brings that window forward and shows its part
  there: the Stage takes the keys, the Control Panel shows the toolbar, Cast
  chooses the sidebar's Cast tab, Score expands the Score, Property
  Inspector shows the Property Inspector, and Library Palette opens its
  sections at the top, where the selected sprite's In Each Frame lists its
  behaviors and adds the library's. A still's window offers no Score and no Control
  Panel.
- **Selecting.** A click selects the topmost thing under it, and for a shape
  in a group the outermost group; a double-click goes one level in, Shift-click
  adds to the selection, a drag on empty Stage selects by rectangle, and
  Escape steps out a level, then clears. A sprite is one thing and cannot
  be entered. The selection is drawn as outlines, and kept across a reload
  wherever its addresses still mean something.
- **Moving, sizing and tilting.** Drag a selection to move it; with one thing
  selected, eight handles size it (Shift keeps the aspect at a corner) and the
  knob above it tilts it, in whole degrees, or steps of 15 with Shift; the
  diamond beside the knob skews it across its width, in whole degrees up to 89
  either way, or steps of 15 with Shift, keeping its skew along its height, and
  back to none takes `skew` away as the Property Inspector's Skew field does. A
  gesture writes the key that holds what was dragged, in that key's own terms:
  `at` or `corner` for a shape at rest, `size` in the form it has, `tilt`, `skew`; the
  `move` it stands at the end of at the playhead, if it does; a group's own
  `at`, `scale` or `fit`; a child in its group's space, and a thing placed
  `on` a part as its offset. A key that came from a template is written on the
  shape. A thing in motion at the playhead can be selected and not dragged, and
  a toast says so. A place, size or angle a `frame` formula decides is dragged
  only when the formula reads `pose`, which moves with what the drag writes;
  one that does not is refused, a toast quoting the formula and pointing to
  the Property Inspector.
- **The Editor Header.** The Stage and the Script are the movie's two
  editors, one at a time in the middle of the window, and the strip above
  them is theirs, the Editor Header. At its left, "Stage | Script" shows
  which editor is up and switches between them, as Window, "Stage" (⌘1) and
  "Script" (⌘0) do. While a state is shown on the Stage the header wears
  the go markers' tint, and a band at its right says the state's name and
  that what is changed is kept in it, so that is plain with the States
  section closed or scrolled away; a click on the band shows the Property
  Inspector and opens its States section. A cast member's window has no
  Script and no header.
- **The Stage's zoom.** At the Editor Header's right, while the Stage is
  up, is its zoom, as in Final Cut Pro's viewer: the percentage shown,
  100% being one pixel of the movie to one point of the screen, and under
  it Fit and the levels from 12.5% to 600%. View ▸ Zoom In (⌘=) and Zoom
  Out (⌘-) step a level about the Stage's middle, Zoom to Fit (⇧Z) fits the
  frame again, and a pinch zooms about the pointer. Zoomed past the Stage,
  scrolling pans the frame, which always covers the Stage along a side it
  overflows. The frame is drawn at the movie's own pixels, so a zoom past
  100% shows them larger, as an export would have them. A cast member's
  window zooms by the menu and a pinch.
- **A state on the Stage.** The Property Inspector's States section lists
  Rest, the movie as written, then each
  state in the file's order. Choosing a state draws the Stage as the state's
  picture, under a band naming it and with a colored border, and leaves the
  Score where it was; a double-click on a go's flag chooses the state it
  goes to, and Rest or Play goes back to the movie in time. A thing the state
  gives a value has its handles filled and a dot on its Score channel, and
  Modify ▸ Reset to Rest takes out every value the state gives the selected
  things. In a state a move, a resize, a turn, a skew, or a position,
  size, angle, opacity or paint typed in the Property Inspector is written into
  `[state.<name>]` rather than on the thing: each key the gesture changes, as
  the thing's own value under that state's name, and an override that comes
  back to what the movie writes is taken out. A shape with no `id` is given
  one, `<kind>-<n>`, so the state can name it. Only where a thing is and how
  it is painted changes in a state: the Property Inspector's other fields, its Acts and
  Note, and every command that adds, removes or reorders things (Insert,
  Paste, Delete, Duplicate, Modify's orders, Convert to Paths, Save Selection as
  Cast Member… and a drop) are held until Rest, and a toast says why. In the
  section a click on a row chooses its state, and a double-click on the
  chosen state's name renames it in place, carrying the new name through
  every `[[go]]` to it; a name refused (`rest`, one taken, one with a space,
  a dot or a quote) is said in a toast and the row goes back, and Escape
  leaves it as it was. Under the rows, + (New State…) asks for a name, writes
  an empty `[state.<name>]` after the last state and chooses it, refusing
  the same names; − (Delete State…) asks first, saying how many gos go with
  it, and takes out the state and those gos; and Add Go to This State
  writes a `[[go]]` to the chosen state at the playhead. Each is one undo
  step. The section is not there for a pile, a `.json` movie or a cast
  member, and is dimmed while the Script is up; closed, its header says the
  state chosen. A prompt sent while a
  state is chosen says which state the Stage shows, and its frame is the
  state's picture.
- **A thing's path.** With one thing selected whose `frame` formula writes
  its `at`, or that is simulated, the Stage draws the path it takes over
  the whole movie, as `--guides` draws it: a hairline through where it
  stands at every frame, a tick across it at each frame, so the ticks
  spread where it is fast and bunch where it is slow, and a ring where it
  is at the playhead. Each copy an `each` makes draws its own. A thing
  moved by its acts alone draws none.
- **Snapping and nudging.** A drag snaps to the frame's edges and center lines
  and to the edges and centers of everything else drawn, never to its own
  group or its own parts, and draws a guide on each line it meets; Command
  suspends it. A drag starts once the pointer has moved three points, so a
  click moves nothing. With a selection the arrow keys nudge it a pixel, ten
  with Shift; with none they step frames.
- **Editing a path's points.** A double-click on a selected `path`, or
  Return, shows its anchors as squares and the handles that pull its curves as
  dots on lines, drawn as `--guides` draws them; Escape leaves. Drag an anchor
  to move it with its handles, or a handle to move that handle: a smooth
  point, whose two handles stand in line, keeps them in line, and Option
  breaks them. A click selects an anchor, Shift-click adds or takes one away,
  and a drag across empty Stage selects every anchor inside; a drag moves all
  the selected anchors, the arrows nudge them, and Delete removes them, never
  the last point. Option-click on the outline adds a point there without
  changing the outline, and a double-click on an anchor switches it between
  corner and smooth. Points snap as shapes do. Each gesture is one undo step
  and rewrites the whole of `d` as absolute `M`, `L`, `C` and `Z` with its
  numbers to two places, so the first edit of a hand-written `d` changes how
  it is spelled and not what it draws; a quadratic is written as the cubic
  that draws it. A path whose `d` is a cast member's `$` param or comes from a
  template, one built by `op`, and one standing at the end of a move that
  changes its `d` are not edited on the Stage, and a toast says why.
- **Delete, Duplicate and Modify.** Delete removes the selected shapes with
  their notes. Edit, "Duplicate" (⇧⌘D) copies them as written, comments
  included, to the end of the file, where they draw over everything, less
  their `id`. Modify, "Bring to Front" (⇧⌘F), "Bring Forward" (⌥⇧⌘F), "Send
  Backward" (⌥⇧⌘B) and "Send to Back" (⇧⌘B) move them in the file, whose
  order is the draw order, leaving every table and section comment where it
  was. The three take shapes and a sprite, not a group, whose shapes are
  spread through the file.
- **Dictation.** Edit, "Start Dictation" (⌘D), starts the Mac's own
  dictation in whatever text has the keys: the Script, a head's or a Shots
  row's field, the prompt, or any other field. While it runs the item reads
  "Stop Dictation", and ⌘D again stops it. With no text holding the keys it
  is off. It is the Edit menu's one dictation item; the Mac's own Start
  Dictation… is not added. Dictation is turned on in System Settings ▸
  Keyboard, and Liven needs no setting of its own.
- **Convert to Paths.** With one text selected, Edit, "Convert to Paths"
  writes it as a group of paths, one a glyph, as `liven outline` does
  ("Converting text to paths"), as one undo step, and selects the group. The
  toast says what was made and names any key not carried. A font whose file
  restricts it is refused, and a toast says which font and why. A text in a
  cast member's own window is not offered it.
- **Convert to Pen Path.** With one text written by hand selected, Edit,
  "Convert to Pen Path" writes its pen path into the movie as a hidden path
  the text traces, as `liven outline --pen` does ("Correcting a pen path"),
  as one undo step, and keeps the text selected. A font whose file
  restricts it is refused as Convert to Paths is. While a text written by
  hand is selected, the Stage draws its pen path over it.
- **Insert.** The Insert menu, and the toolbar's Shape, Path, Text, Symbol, Picture
  and Cast member, add a shape of any kind: Pill, Page, Mark, Wave, Crop,
  Window, Laptop, Rect, Disc, Symbol, Text, Picture, with Pill, Mark and Wave offered only while a preset that names them is installed (Presets, below). The new shape is the last
  `[[shape]]` in the file, so it draws over everything, stands at the frame's
  center at a size that suits the frame, and is selected. It is written with
  its kind, the keys there are to change (a color even where it is the
  default), `at` and `size`. "Picture…" asks for an image and writes its path
  from the movie's folder; Crop is offered only when the movie has bindings
  with a crop to show. Insert writes no `end`: a movie of shapes with no acts
  is a still. A wave, a crop and a mark in a live state move while they
  stand, so inserting one writes `end` where the file has none, 4 seconds
  for a still. The first act added to a still (Add Act) writes `end` in the
  same edit where the file has none, since from then the movie moves and its
  shapes never leave.
- **The pen.** Insert ▸ Path, or the toolbar's Path, draws a path on the
  Stage: a click places a corner, and a press and drag places a smooth
  point, pulling its handles. A click on the first point closes the path;
  Return or Escape ends it open, and a double-click places the last point and
  ends it. The finished path is one `[[shape]]`, last in the file, whose
  `box` is its bounds in whole pixels with `size` the same, so a unit of its
  `d` is a pixel and it stands exactly where it was drawn; it is stroked in
  `ink`, written as one undo step, and left selected with its points shown to
  edit. A path of fewer than two points writes nothing.
- **The Property Inspector.** A column 270 points wide down the window's right side,
  and every control in it is one edit, saved and undone as a gesture on the
  Stage is. View, "Hide Property Inspector" (⌥⌘I) puts it away for every window. It
  holds still while the movie plays. It is one list of sections, each under
  a header that opens and closes it: what is selected first (its kind's
  fields, Font for a text, Arrange for several things, Position, Size,
  Rotate, Clock, In Each Frame, Params, Face, Acts and Note), then the movie's
  (States, Document, Markers, Stills, Data, References, Cells and Style), and a cast
  member's window's View and Params. Only the sections that apply to the
  window and the selection show; the rest keep their places, hidden. Above
  the list stand the selection's head, its kind or name and its Name field,
  and the line saying it is locked or that a state holds some of its fields.
  Clock, In Each Frame, Markers, Data, References and Cells start closed and the rest
  open. A click on a header opens or closes it, Option-click opens or
  closes all of them, and a header dragged moves its section. With a header
  focused, Left and Right close and open it, Space or Return toggles it, Up
  and Down go to the header above or below, and ⌥⌘ with Up or Down moves its
  section. A closed section's header may
  say one thing, States the state chosen, Markers how many there are (`8 markers`) and Style the style's name. The
  order and what is closed are kept for every window, and View, "Reset
  Inspector Sections" puts them back as they first were. A click on an
  act's bar in the Score opens Acts at that act.
  - *Document:* the
    Stage size from the table or typed, the tempo as a pop-up of the
    standard rates (23.976, 24, 25, 29.97, 30, 50, 59.94 and 60 fps, a
    file's other rate shown as one more item marked as the file's, so opening
    a file never changes it), `end` with the
    movie's length under it, the style as a pop-up of the styles folder's
    styles (`neomod · built-in`
    first, each where
    the folder has no file of that
    name, then each look of every style folder in it; `liven`, the old
    dark look, is never listed, and the engine's own
    look, `tug`, is listed as built in only for a
    movie that names it or is drawn in it, and otherwise only as the
    library's file of that name, which installing the Tug preset leaves), which
    writes `style.name`, with "Choose Library Folder…" as its last item, and
    the movie's stills by name and time, where a click goes to one. Under
    the Shutter and Samples fields, Jaunt is the movie's top-level `jaunt`, the same slider and
    field as a thing's, grayed at its style's where the movie writes none;
    a pile has none. A
    movie with data has a Data section after the stills, one row a list:
    its name, how many items of which kind (`5 rows`, `3 numbers`), and
    where it came from, `in the movie`, the file's name (`team.csv`,
    `chart.data.json`) or `handed in`. The window watches the
    `<movie>.data.json` beside the movie whether or not it is there yet, and
    every file `[data]` names, so the movie reloads when its data changes.
    Save As… carries the files `[data]` names and the
    `.data.json` beside the movie, renamed to the copy's own.
  - *Markers:* every movie's window has it, a cast member's never. One row a
    marker the Score draws, earliest first, two at one time in the file's
    order: its name, its time in the ruler's units, and under them, in
    quotes, the words it quotes where it is cued. Stills, gos and a
    movie's shot markers are not listed; they keep Stills, States and the
    Shots tab. The row of the marker selected in the Score is the
    selected row, and the two follow each other: a click on a row selects the
    marker and puts the playhead on it, a double-click on the selected row's
    name renames it in place as the ruler does, Delete removes it, and the
    foot's + adds a marker at the playhead as Score, "Add Marker at Playhead"
    does, − removing the selected one. Each is the edit the Score makes, one
    undo step, refused where the Score refuses it. A movie with no markers
    says so, with + still there.
  - *Style* edits the look for this movie alone: every control
    writes one key of the movie's own `[style]` overrides (`style.palette.blue`,
    `style.shadow.blur`), never the style file, so no other movie changes.
    It holds the style's name; Day and Night at its head, whenever the
    movie's style names a `twin` that can be found (among the built-in looks,
    beside the style's own file or in the styles folder), a two-segment control that
    writes the other's name into `style.name` as one undo step and keeps the
    movie's overrides, which is also View ▸ Switch to Night or Switch to Day
    (⌥⌘N) and the toolbar's Day and Night item, each reading which way it
    goes; Ground (color, a second color for a
    gradient, pattern, pitch, and the line's color, alpha and width);
    Palette (a row per role with a color well and its hex, the `-dark` tone
    beside its role, and Add Role; a role is removed only where the movie's
    override added it); Shadow; Motion, its times and its Jaunt, a number
    field from 0 to 2 that writes `[style.motion] jaunt`; and Type, a family and a typeface,
    with a warning for a font the Mac does not have. A value the movie
    overrides is marked, a section's Reset removes that table's overrides,
    and Revert to Style removes them all. "Save as New Style…" writes the
    look as it stands as a new style file with every key of all five tables,
    then, as one edit, names it in the movie and removes the overrides, so
    the movie draws the same frames from the new file. Saved in the styles
    folder it is named by its bare name, anywhere else by its path from the
    movie. Undo restores the movie and leaves the new file.
    "Embed Style" is the other way to make a movie stand alone: it writes
    every key of the look as it is drawn, the whole palette with it, into
    the movie's own `[style]`, and removes `style.name`, as one edit, so the
    movie draws the same frames with no styles folder at all. An override
    cannot say a ground has no second color, so a movie embedded this way
    and drawn with a styles folder whose `tug.toml` gives `ground.to` takes
    that one key from it.
  - *Name:* with one shape, group or sprite selected, the pane opens with
    its name, "Unnamed" for a shape with none. A name typed there and
    entered renames it through the whole file as one edit: its `id` (or a
    new one), every `in`, `clip`, `of`, a move's `along`, every `on = "<name>.<part>"` and every quoted name a `frame` formula or the `bingo` block reads (`at('flash')`, `'flash/core'`) that names it, and
    for a group its table's key and every header and dotted key under it,
    with nothing else in the file moved. Naming a sprite that had no
    `id` renumbers the unnamed uses of the same cast member after it (`phone#2`
    becomes `phone#1`), and what named them by number goes with them. An
    empty name, one with a dot and one already taken are refused in a toast,
    saying why, and the field goes back to the name it had. A renamed
    group stays selected under its new name. One undo puts every byte back.
  - *One shape:* its kind and address, then the kind's own fields, each key
    as the control that suits it: a pop-up of the style's colors with their
    swatches and "Custom…" for any other, a pop-up of a key's choices, a
    number with a stepper, a text field. A key the file does not say shows
    the engine's default. A value the engine refuses is not saved, and the
    toast says why. A `path` shows Path Data (`d`), Box, Fill Rule, and
    Operation and Of for one built from other shapes. The paint of a `path`,
    a `rect` or a `disc`, its Color and its Stroke, is a pop-up of the
    style's colors, then the style's gradients by name, then Gradient, which
    writes one in place starting from the color there was, and Custom… for
    any other color; None takes away a paint the shape has no default for.
    A gradient written in place shows its Stops (`0 blue, 0.5 white, 1
    violet`, or colors alone, spread evenly), Linear or Radial, and a
    linear one's Angle. Then
    Position, Size and Rotate, which write what a drag would: the key that
    holds the number at the playhead, in its own terms. They are grayed while
    the thing is in motion. Jaunt, after Material, is a slider and a field
    from 0 to 2 in steps of 0.05: the thing's own `jaunt`, or grayed the one
    it takes from a group, the movie or the style. The slider's first half
    covers 0 to 0.5 and its second 0.5 to 2, since a manner moves well below
    1 and the low settings are the ones chosen. Setting it writes `jaunt` on
    the thing and emptying the field takes it out, one undo step named Jaunt;
    under a state it is held as Material is. Under them, a shape's or a group's Clip and
    Trace are each a pop-up of the movie's named paths, rects, discs and
    texts; None takes the clip or the trace away. A trace's width is the
    named shape's Stroke Width, or `trace_width` written in the file. Under
    them, In Each Frame shows, first, the thing's behaviors in the order
    they apply: each a pop-up of the behavior it uses, Move Up, Move Down
    and Remove, and its params as fields, a thing a pop-up of the movie's
    things, a choice a pop-up of its options, the rest typed, an empty
    field showing the default; changing the behavior keeps the params the
    new one also has. Add Behavior under them offers every behavior the
    movie can use, its summary its tooltip, and adds it after the others,
    with what it requires filled in with another thing of the movie, a
    library's copied into `behaviors/` beside the movie first; one undo
    takes both back. A rename of a thing is carried into every behavior
    param that names it. Then In Each Frame shows each `frame` formula the thing has, Position,
    Size, Angle and Opacity, as text: a formula typed sets it, an empty field
    removes it (and `frame` once it is empty), and text that is no formula
    is refused in a toast. A new formula is written in the text or by the
    assistant. Under each formula is its value at the playhead, to two
    places as `liven trace` prints it, `—` where the thing is not in the
    frame; it changes as the playhead moves, and a thing an `each` copies
    shows its first copy. When the movie does not read because a formula
    breaks, that formula's field has `liven check`'s message for it under
    it in red, with the offset and what was expected, and the others show
    no value until the movie reads again. A simulated thing shows, under
    its formulas, its Place, its Velocity and each of its states at the
    playhead, `—` before its handover or past what the bake has reached,
    and none of them from its `until` on, where its acts hold it again.
    A
    text's fields are Text and Color, then a Font section, then Fill,
    Stroke, Stroke Width, Cap, Join and Dash as a path has them. The Font
    section holds the family pop-up at full width, each family set in
    itself under Internal Cast, External Cast, Built-In Cast and On This Mac, with "Style's Face"
    first, which takes `font` away; the typeface pop-up, the chosen
    family's faces by their style names, with the size beside it, which is
    the text's box height, the same number the Size section shows; the case
    segments AA, aa and Aa, which write `case` and take it away when the lit
    one is pressed; Tracking; and Align as three segments. Choosing a family
    writes its regular face, or its first where it has none, and the file
    keeps one PostScript name in `font`. A `font` this Mac cannot place is
    shown as written, with a caution mark, and its typeface pop-up is empty.
  - *Acts:* the thing's name and address, then a row for each act it has, in the engine's order, with its
    time. The triangle opens a row to the act's keys, an unsaid key showing
    its default; the minus removes the act. "Add Act" lists the acts the
    thing may still take and adds one at the playhead. A second `move` turns
    the first into a list. A `move` shows its Path Data (`d`, on a `path`),
    Along, a field of path data that lists the movie's named paths, and
    Orient. `draw` is offered to a `path`, a `rect` and a `disc`; added to
    one with no stroke, it writes `stroke = "ink"` with it, since a draw
    reveals the stroke. An act the thing's template gives is shown grayed
    under "from template" and is changed in the template; a shape whose
    template gives its moves is given another in the text. A named move's
    use is a row too, headed by the move's name, among the acts it becomes:
    `enter` with the arrivals, a trip after the moves, each accent in its
    place in the list, `leave` with the exits. Its fields are Move, a pop-up
    of the moves of its role; At, and for a trip To, the place it ends;
    Duration and Ease, each showing the move's own where the use says
    none; and one field for each of the move's params, a choice a pop-up of
    its options. Setting one writes a use given as a name alone as a table,
    `enter = { move = "slide-in", side = "top" }`; choosing another Move keeps
    `at`, `dur`, `ease` and a trip's `to` and drops the params the new move
    does not take. Add Act's Enter, Leave, Travel and Emphasis submenus list
    the moves of each role under a heading for each way, a move's summary its
    tooltip, and add a use at the playhead,
    `enter = { move = "pop", at = 1.2 }` (Enter only where the thing has no
    `fly`, `appear` or `enter`, Leave only where it has no `exit` or `leave`;
    an accent always). A trip is written with `to` 300 px to the right of
    where the thing is written, to be set in its To field, and is offered to
    a thing in a movie and never in a cast member's file, nor to a use that
    rides a route. A move from the library is copied into `moves/`
    beside the movie first, so the movie keeps it wherever it goes, and Undo
    takes the copy away with the use.
  - *Note:* the comment lines above the thing's table, as text. Leaving the
    field, Tab or ⌘Return saves it; emptied, the comment goes.
  - *A group:* its name, then Position with Scale (or Fit, where it has
    `fit`), and its note; its acts are under Acts.
  - *A sprite:* the cast member's name and a field for each param its file
    declares, the cast member's default grayed in it; what is typed is written in
    `with` as a number when it reads as one and as a string otherwise. A
    param whose default is a color, a role of the style's palette or a hex,
    is a pop-up in place of a field, each color with its swatch: a skin
    param (named `skin`, or a skin role its default) offers the three skins,
    `skin`, `skin-yellow` and `skin-gray`, and any other color the palette's
    roles less the skins and the `-dark` tones. Custom… opens the color panel
    and writes any color as hex, and Default, shown while the use gives its
    own, takes it out of `with`. A cast member's window chooses a color param's
    default from the same pop-up. Then Position and note, as for a group.
  - *Face:* for a sprite whose cast member wears a face ("A person's face"),
    after Params. Expression is a pop-up of `rest`, the movie's own
    expressions and the set's. Eyes, Lids, Brows and Mouth each have a pop-up
    of the part's states and a slider for how far toward the state; Lids and
    Brows have a link button, and a row for each side while the two are
    apart. Gaze is a square pad with a knob, dragged to where the eyes look
    and double-clicked for straight ahead, and Head tilt a field in degrees.
    Each control writes the fewest keys of `expression`, `face` and `head`
    that say the face: a part the expression already gives is not written,
    `rest` is no `expression` at all, and a table left empty is taken out.
    The section is dimmed while a state other than Rest is shown.
  - *Several things:* how many, the fields they all have, and the Position,
    Size and Rotate numbers they all hold; Acts asks for one thing. A field whose values differ says
    "Multiple", and a value set is set on every one, as one edit. While any
    of them is in motion the numbers are grayed under a line saying so.

  Typing in a field is typing: Space and the arrows go to the text, and the
  movie does not start playing.
- **The Score.** Under the Stage, left of the Property Inspector, the Score
  says when everything happens, from the engine's own schedule of the movie.
  Its top strip, the Score Header, is the transport, as a player's is: a disclosure button and the
  time at the left, the end's at the right, and centered between them Go to
  Start, Back One Frame,
  Play or Pause, Forward One Frame and Go to End, then the loop toggle and a
  zoom slider; under it the ruler: the time on top, its ticks and labels heading
  the Score, and under them a band for the markers, the stills and the end,
  nearest the channels they time; under that is a channel for each thing the file
  writes. View, "Ruler Units" counts the ruler and the Score Header's time in
  Seconds, Frames (numbered from 0, as the app numbers them) or
  Timecode (`HH:MM:SS:FF` at the movie's rate), one choice for every window,
  kept; a time typed anywhere is still read as the movie writes it.
  A press on the ruler puts the playhead there and a drag scrubs. The
  boundary above the Score drags, and its height is kept for every
  window. A window opens with the Score collapsed to the Score Header and, under
  it, the ruler as a track of its own: a rounded well the width of the
  Score with the whole movie in it, its time, markers, stills and end, the
  time played washed in the accent up to the playhead. It plays, scrubs and
  moves a marker as the ruler does, and there is no zoom while it is
  collapsed. The channels are mostly the assistant's to
  write; the Score Header's disclosure button or View, "Expand Score" (⌥⌘T)
  shows the channels in that window, and "Collapse Score" folds them again.
  Settings' Score pane, "Expand the Score in new windows", opens every
  new window expanded. The scale shows the whole movie and half a
  second past its end; the slider, or a pinch, zooms in to a frame every 8
  points.
  - *Channels:* in file order, the first shape at the top; a group's channel stands
    where its first child does, with a disclosure triangle over its
    children, indented; a sprite is one channel. A channel is named by its `id`,
    else its kind and, for a `text` or `pill`, its words, with its address
    beside, and at its right an eye and a lock. A thing with `frame` formulas
    says which after its name, `= at, tilt`, since a formula has no start
    and no end to draw as a bar; where there is no room for the address too,
    the address gives way. Its lane holds a bar for each
    `fly`, `appear`, `move`, `accent`, `tuck` and `exit`, a thin strip under it holds
    `blink` and `type`, and a faint band behind both shows when the thing is
    there. Each bar carries its act's keyframes as dots: a fly's take-off and
    landing, an appear's, tuck's, exit's and type's start and end, each step
    of a move's, and each change of a blink between dark and lit. A
    double-click on a channel's name opens it for typing; Return renames the
    thing as the Property Inspector's Name does, and Escape or a click elsewhere
    leaves it. Dots that
    would stand closer than a bar's ends at the zoom are not drawn.
  - *Graphs:* a channel whose thing has `frame` formulas or is simulated has a
    graph button left of its eye. It opens a lane under the channel for each
    key, its formulas' keys, then a simulated thing's Place, Velocity and
    states, drawing that key's value over the whole movie as the engine
    worked it out: a number as one line, a point as two, its x and its y,
    each scaled to its own range, with its least and its greatest marked
    and written. The pointer over a lane draws a line at its time and reads
    the frame's time and the value there. Another press closes the lanes.
    A copy's channel opens its own. A graph is read and never edited: a press
    on a lane selects nothing and drags nothing, and a value is changed by
    its formula, not by its curve.
  - *Hide and lock:* a click on a channel's eye writes `hide = true` on that
    thing, and another removes it; its lock writes and removes `lock = true`
    the same way, each one undo step. A hidden channel keeps its bars, grayed and
    faded, and its thing is in no picture. A locked thing draws and plays, but
    a click on it on the Stage passes through to what is under it, its channel
    and its bars refuse a click, a drag and a paste with a line saying so,
    Delete and Modify's orders refuse it where it was selected before it was locked,
    and its Property Inspector fields are grayed. A thing in a hidden or locked group is
    hidden or locked with it. The export
    sheet, and Export Folder's, says how many hidden things are left out.
  - *Selecting:* a click on a channel's name selects that thing as a click on
    the Stage would, Shift adding to it; a click on a bar selects its thing
    and that act, which opens in the Property Inspector's Acts. What is selected
    on the Stage has its channel highlighted and scrolled into view.
  - *Draw order:* a channel's name dragged up or down among its siblings moves
    its `[[shape]]` entry there, and a group's channel moves every entry of the
    group together, one undo step, a line between channels showing where it
    will land; the first channel is drawn first, under the rest. A drag stays
    among the channels of its own group: a thing goes into or out of a group by
    its `in`, and Modify's four orders still move things too.
  - *Dragging a bar* moves the act in time in the terms its time is written
    in: a number stays a number, and a time written from a marker keeps its
    marker and changes its offset (`"telnet+1.6"` to `"telnet+1.75"`); a
    `tuck` with no `at` gains `at = "snap+…"`. Dragging a bar's end writes
    what sets its length: a fly's `flight`, an appear's, move's, tuck's or
    exit's `dur`, a type's `dur` or `cps`. A click on a dot puts the playhead
    on it and selects the act; a drag writes that dot's time and keeps the
    act's others: an end writes the length, a start moves the act's time and
    writes its length anew so the end stays, a fly's landing moves with its
    `flight` so the take-off stays, and a blink's first change writes `at`,
    the end of each dark spell `off` and the start of each later one `on`.
    A named move's bar writes its use: its body and its start the use's `at`
    (a use with none is timed from 0, or from `snap` for a `leave`, and gains
    one), a fly from a move by its take-off; its end the use's `dur`, its own
    or the move's, scaled by the bar's new length over its old, so a `pop`
    whose bar is 0.54 s dragged to 1.08 s writes `dur = 0.9`.
    A drag snaps within 6 points to the playhead, the
    markers, the end, 0 and the other bars' ends, with a guide, and ⌘ suspends
    it; Settings' Score pane turns off the markers, the bars' ends or the
    playhead each on its own, and 0 and the end always snap. Otherwise times
    are hundredths of a second. The Stage shows the
    change while the mouse is down, and it is saved when the mouse comes up.
  - *Markers and the end:* each marker is a filled tag in the ruler's band. Tags
    that would cover one another stand in lanes, the earlier on top, up to
    three; a tag with no lane left shrinks to its line and a dot at the top of
    the band, its name in a tooltip, and stands open while it is selected or
    pressed. The band, and with it the ruler, the collapsed Score's track and
    the height the Score folds to, grows a lane at a time with the lanes in
    use, and zooming in parts the tags again. The stills, the go flags and the
    end share the lanes with the markers. Dragging
    one writes `beats.<name>` and everything timed to it follows; a
    double-click on empty ruler, or Score, "Add Marker at Playhead", adds
    `beat` (then `beat2` …) and opens its name for typing, and a double-click
    on a marker's name renames it, with every time in the file that names it.
    A name is letters, digits and `_`. Where the file says `end` its marker
    drags as a time does; where it does not, the length is the shapes' and
    is written first in the Property Inspector.
  - *Delete and the arrows:* with an act or a marker selected, Delete removes
    it, never the shape, and ← and → move it by a hundredth of a second, a
    tenth with Shift. A marker something still names is refused,
    and a toast says why in the engine's words.
  - *Cut, copy and paste:* with an act selected, Edit, "Copy" puts its
    table on the pasteboard as one line of TOML,
    `move = { at = 2, to = [400, 300] }`, which an editor takes as it is;
    "Cut" is Copy and Delete. "Paste" writes it on the selected channel with its
    start at the playhead, written as the marker the playhead stands on, else in
    seconds, and its other keys as copied; a fly lands its flight after the
    playhead. A `move` joins the channel's moves in time order; any other act the
    channel has already is replaced, as a `fly` and an `appear` replace each
    other, and a toast says which went. A `type` on a thing that is not a
    `text`, an act a group does not take, a `tuck` on a shape in a group and a
    `move` on a thing whose moves are its template's are refused, saying why.
    Text from an editor pastes the same way when it is one act's table, as
    `move = { … }`, `[move]` and its keys, or a list of one move.
  - *What it does not change:* an act a thing takes wholly from its
    template is hatched and changed in the template, in the text; a `.json`
    movie shows its channels and is changed in
    its text, each with a line saying so; a file that does not read keeps
    its last Score, grayed, until it reads again.
  - *A pile:* a movie with `choreography = "pile"` has a channel for each of its
    windows, "window 1" to "window 6", captioned `lands[i]`, with one bar
    from its take-off, a flight of 0.42 s before it lands, to its land, and
    the window there until the fade ends; its `snap`, `until` and the fade's
    end are markers in the ruler's band. Dragging a window's bar, or either
    of its dots, writes that window's entry of `lands`, the take-off moving
    with it; dragging `snap` or `until` writes it, and dragging the fade's end
    writes `fade`, its length past `until`. Each is one undo step, snaps as a
    bar does, and draws as it goes. A window takes off no earlier than 0,
    `until` comes no earlier than `snap`, and the fade is not under 0. A click
    on a window's channel or bar selects it alone, the arrows move it or a
    marker, and Delete and a rename are refused: a pile's times are its whole
    file. The Document pane has no End for a pile, and a Cells section names
    its four `slots` and its `tray` and whether each comes from the bindings,
    from the movie's own `[cells]`, or is not given and drawn as a stand-in.
  - *Stills:* each of the movie's `[stills]` is a tag in the ruler's
    band, an outlined tag with a diamond, apart from a marker's filled one.
    Score, "Add Still at Playhead" writes `still` (then `still2` …) at the
    playhead's time and opens its name for typing. A click puts the playhead
    on it, a drag writes its time in the terms it is written in, a
    double-click on its name renames it, and Delete and the arrows act on it
    as on a marker.
  - *The poster frame:* the movie's `poster` is a flag in the ruler's time
    band, the Storyboard's board-frame flag: a pole with a solid pennant at its
    top and a faint line down through the rows, named on hover. Score, "Set
    Poster Frame at Playhead" writes it at the playhead, and a right-click on
    the ruler offers "Set Poster Frame Here", at the frame clicked; either
    writes the name of a marker within half a frame, else seconds. "Clear
    Poster Frame" is in both menus. A click on the flag selects it, in the
    selection's color, and puts the playhead on it; a drag moves it, snapping
    as a still does, in the terms it is written in; the arrows nudge it and
    Delete clears it. Each is one undo step.
  - *A still's window* has no Score: while nothing in the movie has an
    act or moves as it stands the Score is out of the window and the
    Stage takes its room,
    "Expand Score", Play and the two Add … at Playhead commands are
    disabled, and the prompt stays. The Score returns with the edit that
    gives the movie an act, wherever that edit came from.
  - *Onion skin:* View, "Onion Skin" (⌥⌘O) turns it on for the window: while
    the movie is paused the frames around the playhead are drawn as ghosts
    behind the frame's things and in front of its ground, those before it
    tinted red and those after blue, the nearest strongest. A hidden thing is
    not ghosted. Two are drawn each side, a frame apart, until Settings'
    Score pane says otherwise.
    The frame asked for is always drawn before its ghosts, so scrubbing never
    waits on them, and none is drawn while playing. A still has no onion skin.
- **Copies and formulas.** A thing with `each` is one thing the file
  writes, and the app edits it as one. On the Score it is one channel, closed
  the first time it shows, drawing the first copy's bars across the life of
  them all; its triangle opens a channel a copy (`outer-spark-1` to
  `outer-spark-16`, or `#1` onward with no `id`; a copy made over a list is
  named by its row's first field, so the chart's bars read `Ann` to `Bo`),
  and a copy's channel cannot be
  dragged to reorder. A click on any copy on the Stage selects the written
  thing, and every copy is outlined, with no handles: a drag would move one
  copy, so it is refused in a toast ("`shape[2]` is drawn 16 times
  by its `each`: …"), and so is a thing in a repeated group and a path's
  points. A value written as a formula is never overwritten by a gesture: a
  Stage or bar drag that would set it, and a marker's drag on the ruler, are
  refused, naming the formula. The Property Inspector shows a formula as text in its
  field, whole or as the element it is (X alone for
  `at = ["= i * 40", 0]`), with no stepper, its whole text in the tooltip;
  what is typed there is written as typed. Typing text that starts with `=`
  into a number field makes the number a formula, and typing a number over a
  formula makes it a number again. An act's fields take a formula the same
  way. A rename of a thing with `each` carries `<old>-<k>` to `<new>-<k>`
  wherever a `clip`, `trace`, `of` or `along` names a copy.
- **Saving and undo.** Every gesture ends in one edit and one save: there is
  no Save command and nothing unsaved, so the file an editor or a model reads
  is what the Stage shows. A file changed on disk under a gesture is never
  overwritten: the app reads it again and applies the gesture there if what it
  names is still there, and otherwise drops it and says so in a toast. ⌘Z
  undoes one gesture at a time, by text, giving the file's bytes back; an
  edit made anywhere else clears the undo steps, which describe a file that no
  longer exists.
- **A simulated movie's edit.** A movie with `physics` is saved on its checks
  (every key read, every formula and read checked) and its simulation worked
  out after, off the main thread, so a large simulation never holds the
  window. Meanwhile the Stage keeps the frames it has, and a toast says
  "Working out the physics… 42%"; when the bake is in, the new frames replace
  the old, and Play pressed meanwhile plays then. A bake that fails, such as a
  `step` formula refused at some step, shows as a movie that does not read,
  in the engine's words, and ⌘Z puts the file back. A drag on a small
  simulation (things times steps up to 200,000) shows its result as it goes;
  on a larger one, the simulated things stand where their acts put them until
  the drag ends. A drag of a simulated thing moves where it starts, never where
  it is at the playhead: it writes the key that held its place when the
  simulation took it. Its channel on the Score has a `physics` bar from its
  `from` to its `until`, or to its end where it has none. The bar's start
  drags `from` and its end drags `until`, each in the terms it is written in,
  a marker kept a marker, and its body drags both; an end with no `until` does not
  drag, nor one a formula or a param gives, and Delete on the bar says to
  remove `physics` in the text.

- **Playing.** Space plays and pauses, ⌘L loops, ← and → step a frame, Home
  and End go to the ends, and the ruler goes anywhere. Playback follows the
  clock: a frame that is not drawn in time is skipped rather than shown late,
  and a cache of up to 1 GiB per window keeps the frames just ahead of the
  playhead, so a movie too heavy to draw at its rate plays smoothly once it has
  been drawn.
- **Playing the take.** A movie whose words were heard in a take plays the
  take with the picture: Play starts it at the playhead's time, and the take
  is the clock while it plays, so the frame shown is the one for the time
  the take has played and a late frame is skipped rather than the sound
  held. Past the take's end the clock goes on as it does with no take. A
  scrub pauses both; a loop starts both again at the start. Settings ▸
  Score ▸ Sound mutes it.
- **Linking a file in the prompt.** Typing `@` lists files: those in the
  movie's folder, the folders of the files its `refer` names, and the
  library, eight rows at a time, each with its icon and the folder it is
  in; with nothing typed, each folder's top level, folders first. What
  follows the `@` narrows the list, a file's
  name matched before its path and the matched letters marked; `@/` or
  `@~` lists that folder's children instead. `.git`, what a `.gitignore`
  ignores and files that hold secrets are never listed. Tab on a folder
  goes into it, and Return or Tab on a file puts it in the text as a link,
  drawn as one chip of the file's icon and its name: one Delete takes it
  out, the arrows step over it, and the prompt's own Undo brings it back.
  Edit, "Insert File…" (⇧⌘I), links the files chosen in a panel; a file
  or folder dropped or pasted on the text is linked where it lands; and a
  picture pasted with no file behind it is kept beside the movie's
  transcript and linked. A link to a file no longer there is drawn in the
  caution tone. Sent, a link is its path in backticks. Through Claude Code
  that is all, and the model reads the file with its tools when the
  request needs it. Through the Anthropic API, which cannot read a file,
  a linked text file's words and a linked picture go with the request,
  the picture at most 2576 px on its longest side; a folder, any other
  kind of file, or text past 256 KB stops the prompt. Through either, a
  link to nothing stops it. Every problem is said at once in a toast, and
  the text stays to be fixed. In the transcript a sent prompt's links are
  chips: a click opens the file, a movie or a cast member in Liven and
  anything else as the Finder would, and the menu holds Show in Finder,
  Copy Path and Insert into Prompt.
- **A script, a take or a picture on the prompt.** A text file, a sound
  file (or a video's sound) or a picture dropped on the strip under the
  prompt's text, or chosen with its paperclip, stands there as a tile:
  a script's first spoken words and its count of lines, a take's waveform
  and length, a picture's thumbnail, each with its name and its role,
  Narration or Reference. A tile shows a ✕ under the pointer; a click
  selects it and opens a preview (the picture whole, ← and → going through
  the strip's pictures, the take with Play, the script as text), and
  Delete takes it off. While files are dragged over the assistant the
  strip shows itself as a drop target saying what it would do with them,
  as "Narration from take.wav", and lights under the pointer. A file
  dropped on the text is a link, never an attachment, so a take dropped
  there is only named; the strip is where it becomes the narration. A
  file the strip cannot take says why on its own tile, with Link Instead,
  which puts it in the text as a link, and the tile goes after a few
  seconds. Under a sent prompt in the transcript its attachments stand as
  the same strip, which cannot be changed.
  Sending it makes it the movie's narration, as one undo step: a take is
  copied into `audio/` beside the movie (as `<name> 2` where a different
  file has the name), a script to `<movie>.script.md`, `[narration]` names
  them, and the words file is made as `liven transcribe` makes it. A take
  that cannot be heard writes nothing, and the turn says why. While a take
  is heard, the recognizer's lines, such as downloading its model, are the
  turn's text as they come. A take sent again keeps the corrections and card
  breaks made in the block, as `liven transcribe` keeps them. A movie that
  does not read because a marker quotes words it has none of yet takes its
  narration all the same, and reads once it has. A prompt sent
  with its attachments asks the assistant once the narration is set; with
  nothing typed, it sets the narration and asks nothing. A second take or
  script takes the place of the first, and the older file is left in the
  folder. A picture is a reference, never the narration: sent with nothing
  typed, it is imported ("Import" below); sent with words, it goes with
  them as a picture read for its story and never its look. A video on the
  prompt is imported, with what was typed as the user's own words, and is
  made the narration only when that choice is pressed; a recording with
  no picture is a take.
- **The narration block.** Under the prompt that sent it, a script or a
  take shows the movie's narration as the words file stands now, never a
  copy: a line with the take's name and length, or the script's and that
  its times are estimated; Play with the take's waveform, the take being the
  file `[narration].audio` names, where it is there and the times are not
  estimated; and the words as
  chips, a word heard and not confirmed in the caution tone and a word a
  marker lands on marked with the marker's name. A narration of more than
  sixty words starts folded to its first thirty, under a button, Show All
  Words with their count, that shows them all in an area that scrolls, and
  Show Fewer Words folds them again. A word is corrected in place,
  as Phraso corrects one: the first click selects the whole word and a
  second places the caret; Return and Escape keep the edit; Delete on the
  whole word takes it out; a chip left empty is taken out; Tab and
  Shift-Tab go word to word; a click in the gap between two words puts one
  in, taking the pause between them or half the word before; Return on a
  heard word confirms it. Each correction writes the words file as one undo
  step and the movie is read again, so a correction that takes out a word a
  marker quotes shows the movie's refusal until it is undone.
- **The Sound channel.** With the Score's channels open and a narration
  beside the movie, a lane under the ruler draws the take's waveform and
  each word at its time, a cued marker tied to its word. A marker dragged along
  the ruler snaps to the words' starts. Carried down onto a word on the
  lane, it is written as a cue of that word: the fewest words, up to four,
  that the narration says once, with `on` where the quote does not start
  with the word, or the word with `nth`; a cued marker keeps its `edge`. A
  cued marker dropped on no word, or nudged with the arrows, stays where its
  word is, and a toast says to drag it onto another word.
- **Selecting words.** A click on a word, in a block or on the lane, selects
  it and puts the playhead on its start; a drag across the words, or
  Shift-click, selects a run of them. The words selected are outlined in
  the accent everywhere they are shown, and kept beside the Stage's
  selection, so a shape and a phrase can be selected at once.
- **Editing elsewhere.** The window watches the movie and every file it was
  drawn from (its style, its cast members, its pictures, its bindings) and redraws
  when one changes, at the time it was showing, playing if it was. A change
  that does not read keeps the last picture under a toast with the engine's
  message and line; the toast goes when the file reads again. While the
  assistant is writing, a change that does not read shows no toast: the window
  keeps its picture and reads the files again when the turn ends.
- **Toasts.** What the window has to say stands in toasts, small cards in a
  stack in the top trailing corner of the editor area, under the Editor
  Header and over whichever editor is up, the newest on top. Each window has
  its own stack, and nothing goes to the system's notifications. A card is
  neutral, with its kind's color in its icon alone: a failure red, a refusal
  amber, a guide in the accent, a done green (amber with a warning when it
  left something behind), a note gray and progress a spinner. A done goes
  after 4 s and a refusal after 6 s, the clock stopping while the pointer is
  over the card or the window is in the background; a failure, the bake's
  progress, a note and the pen's guide stand while they hold and go when they
  end. Every card has a close button under the pointer, and a condition
  closed by hand stays closed until what it says changes. At most four cards
  stand, a fifth pushing out the oldest that is timed, never one that holds.
- **The library.** Settings ▸ General's Library row, Choose…, sets the one library
  folder for every window, as `--library` does: a folder holding `styles/`,
  `props/`, `pictures/`, `fonts/`, and the `moves/`, `behaviors/` and
  `bingo/` movies find their named moves, behaviors and shared Bingo in. Its `props/` and `pictures/` are
  the Cast's External Cast members, which every movie sees, each picture with its
  note beside it as a movie's are. Its `styles/` is the styles folder, where every
  window looks a style's name up; with no library a movie gets a built-in
  look, and a movie naming any other style says it cannot find it. The open
  panel can make a new folder, and the app makes nothing in a library until
  something is saved into it. "Close Current Library" goes back to the built-in
  look. A styles folder chosen before there was a Library setting keeps
  working until a library is chosen.
- **Presets.** A preset is a folder of library files with a `preset.toml`
  naming it, installed into the library and removed from it whole. The app
  carries none: Settings ▸ General's Presets row lists none until one is
  added with "Add Preset…", which asks for the folder holding the
  `preset.toml`, and the app remembers the folder. This repository keeps
  one in `Presets/tug`: the Shorts' `tug` and `paper` styles, with the kinds
  `pill`, `mark` and `wave` and the `pile` choreography. Each preset added
  has Install or Remove; with no library Install asks for one first. One
  not installed has Forget, which stops remembering it. A folder that is
  gone, or whose `preset.toml` no longer reads, is shown as missing and
  brings nothing; Forget drops it. Install copies the preset's files into the library, asking
  before it replaces a file of the same name that differs; Remove takes the
  files that are still as installed and names any it kept because they were
  changed. While Tug is not installed, Insert and the toolbar's Shape do not
  offer its kinds, but a movie that already has one draws it, its fields are
  all there, and the Property Inspector's title is the kind's plain name ("Pill");
  while it is installed, the title names the preset ("Pill · Tug"). Which
  kinds and choreographies are a preset's to bring is the engine's mark, not
  the preset's: `pill`, `mark`, `wave` and `pile` are marked, and a preset
  that names any other kind brings nothing more. The assistant is told which
  kinds and choreographies the app does not offer, and not to use one unless
  the movie already does. The engine and the command draw every kind and the `pile`
  choreography whichever presets are installed.
- **The window.** Every window, a new movie's or one opened from disk,
  opens at the size you last left a window at, kept within the screen,
  whatever the movie's aspect. Before there is one it opens at most 1300
  points wide (less on a smaller screen) and about half the screen's
  height, the sidebar, the Stage and the Property Inspector standing about
  6 : 11 : 4 across it. A panel that is hidden leaves its share out of the
  window.
- **The sidebar.** Down the window's left, the full height, its share of
  the window wide, with Message, Cast and Shots at its head. A tab
  chosen is that window's alone; a new window opens on the tab chosen last.
  Drag its right edge to make it wider or narrower, from 260 to 640 points;
  the window keeps the width, and the next window opens at its share
  again. View, "Hide Sidebar" (⌃⌘S), or the
  toolbar's sidebar button, hides and shows it in every window; View,
  "Message" (⌥⌘K) and "Cast" (⌥⌘L) choose a tab, showing the sidebar
  where it was hidden. The Stage, the Score under it and the Property Inspector
  have the rest of the window.
- **The Cast.** The sidebar's Cast tab lists the members a movie can put
  on screen, cast members, pictures and fonts, in three parts: "Internal Cast", what stands
  beside the open movie (its `props/`, its `pictures/`, its `fonts/`, and any image its
  shapes already name from elsewhere in its folder), "External Cast", the
  library folder's `props/`, `pictures/` and `fonts/`, and "Built-In Cast", the
  cast members Liven carries ("Cast members"), less any the Internal Cast has its own cast member of by
  name, since that is the one its uses draw. Each member is a picture over
  its name and its note: a cast member drawn by the engine with its params'
  defaults in the style the movie names (the built-in look where the cast member
  does not draw in that one), a picture as its image, a font as its name
  set in its own face. The members stand in a grid that fills the panel's
  width: a row holds as many as fit at the thumbnail size, and they stretch
  so the row ends at the right margin, laid out again as the sidebar is
  dragged. The slider at the panel's foot sets the thumbnail size, from 64
  to 192 points wide, and the choice is kept for every window; under 88
  points a member shows its name alone, without its note. The panel keeps
  nothing of its own: it shows what the folders hold and reads them again
  when a file is added, removed or changed. A part with no member shows its
  head alone, and with no library chosen the External Cast is left out
  (Settings ▸ General chooses one). Styles are not cast: the Style pop-up
  is where one is chosen.
- **Finding a member.** At the panel's head are a search box and a
  control of two segments. The control arranges each part's members "By
  Name", one run in alphabetical order, or "By Category", under a head for
  each category that has any: People, Animals, Things, Tech, Signs and Plants,
  the built-in cast's, then any other word a cast member's `category` writes,
  then Other for a cast member that writes none, then Pictures and Fonts. The
  choice is kept. The search box narrows every part as it is typed in: a
  member stays where each word typed is in its name, its category or its
  note, those whose name starts with it first, and a part with none left
  is not shown.
- **Adding a picture.** An image file dropped on a part of the panel joins
  it, copied into that part's `pictures/`; one of that name that differs
  is asked about first.
- **Adding a font.** A font file (`.ttf`, `.otf`, `.ttc`, `.otc`) dropped
  on a part of the panel is copied into that part's `fonts/`, and one
  dropped on the window into `fonts/` beside the movie; a toast says the
  names its faces go by, which a `text` shape's `font` then takes. A
  double-click on a font, or its "Insert in Movie", sets a lone selected
  text in it, and otherwise adds a line of text in it; a font of the External Cast is
  copied beside the movie first, so the movie carries it. A font's menu has
  "Insert in Movie", "Edit Note…", "Move to Trash…" and, on one of "Internal
  Cast", "Add to External Cast" and "Update from External Cast".
- **Adding a drawing.** An SVG file dropped on a part of the panel is
  converted into paths, as `liven import` converts it ("Importing an SVG
  drawing"), and written into that part's `props/` as a cast member named after
  the file; where the part has a cast member of that name, the new one takes a
  number after it rather than replacing it. A toast says how many shapes it
  wrote and what it could not carry.
- **A member's menu.** Control-click a member for "Insert in Movie", "Edit
  Cast Member" on a cast member, "Rename…" on a picture, "Edit Note…", and on one of
  "Internal Cast" "Add to External Cast" and "Update from External Cast"; a picture has
  "Move to Trash…" too. Rename moves the image and its note and rewrites
  every `path` in the movie that names it, as one undo step. Edit Note
  writes the one line the assistant reads (a cast member's `about`, a picture's
  `<name>.toml`); left empty it clears it, and Undo takes it back. Move to
  Trash says first how many places in the movie still name the picture.
- **A movie's members and the External Cast's.** A movie's copy of a member and
  the External Cast's change only when asked. "Add to External Cast" copies a member of "Internal
  Cast" into the library, and "Update from External Cast", offered where the External Cast
  has a member of that name that differs, copies the External Cast's over the
  movie's. A cast member carries the pictures it names, to the same place beside
  it, a picture its note, and a font its note and, for a built-in IBM Plex
  file, IBM's license; each asks before replacing a file that
  differs, listing the files. A picture a cast member names by a whole path, or
  one outside the cast member's folder, stays where it is, and a toast says so.
- **Using a cast member.** Drag a cast member from the Cast, or a cast member's `.toml` from the
  Finder, onto the Stage: it writes one sprite, a `[[shape]]` entry with
  `cast-member` and `at`, where it is dropped, last in the file so it draws over
  everything, and selects it. Dropped anywhere else in the window it goes
  to the center of the frame, which is also where a double-click on a cast member
  of "External Cast", "Insert in Movie" from a cast member's menu, and Insert, "Cast Member"
  put one; Insert's Cast Member menu lists the Internal Cast's cast members, then the External Cast's, then
  the built-ins, as the Cast does. A cast member is content, so the movie gets its own copy first,
  `props/<name>.toml` beside it with the pictures the cast member names, and draws
  with `liven` anywhere; a later change to the External Cast's original does not
  move it. Where the movie already has a cast member of that name, that is the one
  used, and a toast says so when the two differ. A built-in has no file to
  copy: its sprite is written by name alone, and a sprite of it draws anywhere
  Liven draws. Its sprite shows its params in the Property Inspector and has no Edit
  Cast Member, and Save As… carries nothing for it. It is one edit: `end` is
  written by Insert's rule, with the cast member's own length where its acts set
  a still moving and run longer than 4 seconds. Undo takes the sprite out and
  leaves the copy.
- **Using a picture.** Drag a picture from the Cast, or an image file from
  the Finder, onto the Stage: it writes one `picture` shape naming it,
  where it is dropped, last in the file and selected, at the image's own
  pixels or six tenths of the frame's width where it is wider. An image
  from outside the movie's folder, a member of "External Cast" among them, is
  copied into `pictures/` beside the movie first, with its note; where the
  movie has a picture of that name already, that is the one used, and a
  toast says so when the two differ. A double-click on a picture and "Insert
  in Movie" put one at the center of the frame. Undo takes the shape out
  and leaves the copy.
- **Import.** File, "Import…" (⌥⇧⌘I), is how a file comes into a movie
  from outside it. Its panel says "Choose what to import: a script, a
  take, a picture, a video, a Tug transcript, an SVG drawing or a font."
  and takes several files and folders at once. The same import is reached
  by dropping files from the Finder on the window, by pasting files, and
  by the strip under the prompt: a picture, a video or a Tug transcript
  there sent with nothing typed is imported, and a Tug transcript or a
  video sent with words is imported with the words as what was asked.
  Where a drop lands decides what it does, by one rule: the strip under
  the prompt attaches, the prompt's text links, and everywhere else in
  the window (the Stage, the Score, the Storyboard, the Script, the
  inspector, the toolbar, the transcript, the Shots tab) imports. On a
  movie under way a cast member, a style, a movie's own picture or a
  `.toml` or `.liven` is placed as before, and on a part of the Cast a
  picture, a font or an SVG drawing joins that part. A blank movie, one
  with no sprite, shot or narration, imports everything but a file Liven
  itself writes, and while files are over its window the whole window is
  one target, outlined, reading "Drop to import". Only an export refuses
  a drop; a drop while a request runs waits and is imported when it ends,
  and a toast says so.
  A folder is its files, to any depth, less hidden files and those Liven
  writes beside a movie (`.toml`, `.json`, `.liven`, a `.script.md`, a
  `.treatment.md`, a `.storyboard.png`). A set holds one take and one
  script: of two takes a sound file is kept over a video and of two of a
  kind the longer, of two scripts the longer, and a toast says "Left out
  `<name>`: `<kept>` is the take, since …" for each file left out.
  A script may be text or markdown, RTF, Word (`.doc`, `.docx`), PDF, or
  a caption file (SRT, WebVTT): each is read for its plain text, a PDF's
  lines joined into paragraphs and a caption file's cues set as
  paragraphs with their timings dropped, and that text is what
  `<movie>.script.md` holds.
  Liven sorts each file by what it is, and some land at once, by rule,
  asking nothing: a font is copied into `fonts/` beside the movie; an SVG
  drawing is converted by `liven import`'s rule into a cast member in
  `props/` beside the movie, and a toast says "Added `<name>` to the
  Internal Cast. Drag it onto the Stage to use it." and what it could not
  carry; a script or a take becomes the movie's narration, as one sent on
  the prompt does, and so does a video with sound that runs past the three
  minutes a reference is read up to, since it can only be the narration. A
  take always leaves a script: where none comes with it, its heard words
  are written as `<movie>.script.md`, prose in paragraphs, a new one at a
  pause of about a second or after about five sentences, which aligns
  with the words one for one. A video made the take is never copied: its
  sound is written as `audio/<name>.m4a` and the video stays where it is.
  A script imported later replaces the one made from the take, its words
  timed by the take; where that script is not exactly the text the take's
  words make, because it was edited or written by hand, Liven asks before
  replacing it, and Undo puts it back either way. The reply says what the
  narration now is, its word count and its length: "The narration is now
  `audio/talk.m4a` and `talk.script.md`: 412 words, 2:51." A movie or a
  cast member's file is named in a toast ("is a Liven file, and is opened
  or dragged from the Cast, not imported."), and so is a file Liven does
  not import, with what Liven does import; neither stops the rest.
  A picture, a video and a Tug transcript saved as markdown with a
  `tugdiagram` figure are read with no model: a video cut into shots where
  its picture changes, each shot a strip of up to eight frames, its sound
  heard for its words and their speaking rate, and a video past three
  minutes read across its whole length by frames sampled at a coarser
  step, so its reading holds about as many pictures as a three-minute
  video's and the assistant is told the step, how far a cut may be from
  where the reading puts it; a transcript read as its headings, paragraphs and
  figures in order, each `states` or `layers` figure written as a
  `[[diagram]]` ("A figure from a Tug transcript", under "Diagrams") in the
  movie's frame. Then the assistant is asked, once, in the movie's own
  conversation, with what it read, where the movie stands (its treatment,
  script, words, shots, sprites and what its script's cast comments say
  the cast lacks) and the line a movie is made along: a treatment of the
  reference's story, never its art, a script, the shots where the movie
  is a video, the cast, and the movie. It writes nothing yet: it proposes
  two to four choices, shown under its reply as buttons, the likely one
  first, each saying what it would write. A press sends that choice as the
  next prompt, and typing instead answers just as well. A choice that
  makes a video the narration, or a picture a member of the cast, is
  carried out by Liven itself when pressed, as a script dropped on the
  prompt is. The choices of the last reply stay pressable after the turn
  ends, and a new prompt retires them; while a request runs, a press waits
  ("A choice waits until the request running now has ended."), and so does
  an import ("Import waits until the request running now has ended."). The
  turn's prompt in the transcript reads "Import `<names>`", with the files
  as its tiles. With no AI connection set up the files that land by rule
  still land; a narration's turn ends on two buttons of Liven's own, Open
  Script, which shows the script in the Script, and Set Up AI…, which
  opens Settings ▸ AI, and a picture, a video or a transcript that could
  only be proposed about is named in a toast: "No AI connection is set up,
  so Liven cannot propose what to do with `<names>`. Set one up in
  Settings ▸ AI." Each
  rung of the line, once done, ends the same way, proposing what comes
  next from the movie as it then stands, so a movie is made a step and a
  choice at a time.
- **What Next?** Edit, "What Next?", and the sparkles button beside the
  prompt's paperclip, ask the same question with no file: the assistant
  reads where the movie stands and proposes what comes next, as choices.
  A blank movie with nothing in its conversation, saved or not, shows,
  centered over the transcript, "Drop a script, a take, a picture or a
  video on the window, or type what you want." with What Next? under it;
  it goes once a turn starts. With no connection the button is
  hidden, and the menu item says so in a toast.
- **Using a style.** Drag a style's `.toml` from
  the Finder onto the window: it writes `style.name`, the edit the Style
  pop-up makes, and leaves the movie's own `[style]` overrides. A style in
  the styles folder is named by its bare name, any other by its path.
- **Save Selection as Cast Member.** Modify, "Save Selection as Cast Member…" asks for a
  name, writes what is selected as `props/<name>.toml` beside the movie,
  and, as one edit, takes the selection out and leaves one sprite of the cast member
  where it stood, so the movie draws the same frames. It takes loose shapes
  or one group; places are rewritten about the cast member's origin, each marker a
  time names becomes a param the sprite hands in, and the templates the shapes
  take are copied. It refuses, in a toast, what a cast member cannot hold: a group
  with anything else, a shape of a group without its group, a sprite, a
  `tuck`, an `id` something outside the selection uses. "Add to External Cast"
  in its panel copies the new cast member to the library too. A cast member of that name
  already there is asked about first. Undo restores the movie and leaves
  the member's file.
- **A cast member's window.** A cast member is edited in a window of its own, since a
  change to it reaches every movie that uses the file. Edit, "Edit Cast Member"
  with a sprite selected, the "Edit Cast Member" button of a sprite's Property Inspector, "Edit
  Cast Member" in a cast member's menu in the panel, and a double-click on a cast member of
  "Internal Cast" open the member's file as a document; so does opening from the
  Finder a `.toml` in a folder named `props` or one with `[params]` (a file
  of bare `[[shape]]` entries opened from the Finder is a movie, which it
  also is). The Stage, the Property Inspector and the Score are the movie's,
  pointed at the member's file: its shapes are `shape[0]` onward, a place is
  written in the cast member's own space, and every gesture is one edit saved at
  once and undone as in a movie. Each window showing a movie that uses the
  cast member redraws as the file changes.
  - *What stands round it.* Opened from a sprite, the cast member is drawn in that
    movie's style, size and markers with that sprite's `with`, at the center of
    the frame with none of the sprite's own acts; opened from "Internal Cast",
    with the movie's first sprite of it. Opened from "External Cast" or the Finder
    it stands alone: its params' defaults, Neomod's one ground, a frame
    fitted to its shapes. A time naming a marker nothing there supplies reads
    as 0, and a toast says which markers.
  - *Params.* With nothing selected the Property Inspector shows Params: each name
    with its default to type over, a button to remove it, and Add with a
    name and a default (0 where none is typed). A removal is refused in the
    bar while a `$name` still uses the param. A param is renamed with the
    "…" button beside it, across the cast member and the files that
    hand it in. It asks for the new name, then shows a sheet listing what it
    will change ("Rename `color` to `tint` in card.toml and 2 movies that set
    it?"), and on Rename writes, as one change: the cast member's `[params]` key, every
    `$color` in the cast member's templates and shapes that the engine reads as that
    param (`$colorful` is another param and is left), and the `with.color` of
    every sprite of the cast member in the movies of the folder whose `props/` holds it,
    and, for the library's cast member, in the library's `templates/`. A movie in
    another folder holds its own copy of the cast member and is not changed; the
    sheet says so. Every file's new text is made and checked before any is
    written, so a name already taken, a file that would not read after it, a
    `with` written as a dotted key or a `.json` movie that sets the param
    stops the whole rename with nothing changed. Open movies take the change
    through their own edit path; closed ones are rewritten keeping every
    other byte. One Undo in the cast member's window puts every file back, and is
    refused, changing nothing, where any of them has changed since.
  - *A value a param holds.* A field whose value is written with a `$`
    shows it as written (`$lit`, `$lit+0.15`) under a menu of the params,
    to bind it to another, and "Release to Plain Value", which writes the
    value with each param's default in its place. "Param", under a shape's
    fields, binds any field to a param. A drag, a nudge or a typed number
    on a place or a size a param holds is refused in a toast, naming the
    param.
  - *What is not offered.* A cast member's shape may say less than a movie's, so
    Add Act has no `tuck`, Insert has no Cast Member, there is no Name and no group (a double-click on a channel's name says in a toast that a cast member's shapes take no names, and that a use is named in the movie that uses it),
    and neither Insert nor Add Act writes an `end`; markers, stills, the
    Stage size, bindings, templates and dropped cast members and styles are the
    movie's and are not offered either.
  - *Its subtitle* says it is a cast member and how many movies of its folder (the
    movies beside `props/`) use it.
  - *Day and Night, and each form.* The cast member's Property Inspector has a View section
    with Form, Full, Small or Mark, and Light, Day or Night, where there are
    two grounds to choose between. A cast member opened alone is drawn in the
    fallback manner's folder, today Neomod, on its one ground `neomod`, with
    no Light to choose; a manner whose folder has a day and a night look
    gets both. One opened from a movie whose style names a twin switches
    between that style and its twin, as View, "Switch to Night" (⌥⌘N) and
    the toolbar's item do for a movie. A form is drawn at
    the size a movie would draw it, so the member looks as it will when
    used; a form the cast member does not have is grayed out, and while Small or
    Mark is shown every edit is refused and the pane says to choose Full.
    Neither choice changes the member's file, and both last while the window
    is open.
  - *Its assistant* draws the member and nothing else. The sidebar's
    conversation in a cast member's window is the cast member's own, kept with its AI
    settings as a movie's is, and the assistant is told to draw in the
    manner of the movie's style, or of the cast it falls back to (Neomod),
    from a built-in or cast member near the thing, in the built-in members'
    shape, by a loop of write, draw alone on the manner's ground, or on its
    day and its night where it has both, look and fix. It is told nothing of motion: asked for the member to
    move, it says a movie is where a member moves and draws it at rest. It
    checks the cast member with `liven check` and draws it with `liven still
    --style neomod`, which its window shows as Check and Draw
    cast member. Over a starter from New Cast Member it rewrites the starter's comments to
    say what the member is.
- **New Cast Member.** File, "New Cast Member…", or the plus at the head of "Internal Cast"
  or "External Cast" in the panel, asks for a name and writes a starter cast member in
  the movie's manner, Neomod's by default, as `props/<name>.toml` in that part, beside the movie
  in front from the File menu or into the External Cast where no saved movie is in
  front, then opens it as a cast member's window. The starter is a tag on a cord,
  one small thing drawn every way the manner draws, each way said in a
  comment beside it, to be drawn over by hand or through its assistant. A
  name that is no file's name, or one a cast member there already has, is refused
  in the sheet with the reason, and the name is asked for again.
- **Make Cast for Script.** The page at the head of "Internal Cast" in
  the Cast panel sends one prepared prompt in the
  movie's own conversation. The script is the one `[narration].script`
  names, else the lines of the words file beside the movie; with neither,
  a text file is chosen in an open panel and read as a script attached to
  the prompt is, and `[narration]` is not changed. The prompt asks the
  assistant to list the things the script names, each marked as in the
  cast, Internal Cast, External Cast or Built-In Cast, or missing, and to draw nothing
  yet; the list comes back in the transcript, and the user confirms it or
  confirms it with changes by answering there. Then each missing member is
  drawn as a cast member beside the movie, one at a time, by the loop a cast member's
  assistant draws by, and finished before the next is begun. The movie's
  own file is never changed by the job; the members are used in the movie
  afterward, by hand or by a sentence. It is not offered in a cast member's
  window.

  A script may say its own cast in HTML comments, which the narration never
  speaks and a rendered script never shows. A comment that begins with the
  word `cast` or `not cast` is an annotation; any other is left alone.

  | Written | Means |
  |---|---|
  | `<!-- cast: crow, fence-post -->` | These are members, named exactly as written |
  | `<!-- cast: red-bicycle = a child's bike with a basket -->` | A note on how to draw it |
  | `<!-- cast: maya as woman-2 -->` | Use the member the cast already has; nothing is drawn |
  | `<!-- not cast: sun, hills -->` | Leave these out though the script names them |
  | `<!-- cast only -->` | The list is the annotations alone; nothing is inferred |

  Names are separated by commas; a note runs from its `=` to the end of
  the comment, commas and all, so a noted member is the last of its
  comment. A name is a member's name as the cast spells one, lowercase
  words joined by hyphens, and may be annotated on any number of lines,
  beside the line the thing appears in. A comment inside a fenced code
  block is not a comment, as the narration reads it. The app reads the
  annotations before anything is sent and looks each name, or each `as`
  member, up in the Internal, External and Built-In Cast in that order,
  the first part that has it the one said; the prompt then carries a fixed
  list, each member as written, in the cast with its part or missing, with
  its note, each `as` with the member it is drawn as and each name left
  out, which the assistant keeps unchanged, adding what else it finds in
  the script, or nothing under `cast only`. The script still goes whole,
  its comments in place. A wrong annotation sends nothing: a `cast` comment
  of no form, a name not spelled as a member's (`Red Bicycle` is refused,
  never respelled), an `as` naming a member no part has, a name both cast
  and not cast, or one name given two notes or two `as` members. Every
  problem is said at once, each with its line. A script with no annotation
  sends the prompt as it always was.
- **A treatment from a reference.** An Import of a picture, a video or a
  Tug transcript proposes a treatment first where the movie has none.
  Chosen, the assistant is sent each shot's strip as a picture, the
  reference's shots with their spans and spoken words, and writes the
  treatment, the reference's story told shot by shot, a logline and for
  each shot its roles, action, words, point and casting against the cast's
  three parts, taking the narrative and never the art (no color, palette,
  layout, framing or likeness), to `<movie>.treatment.md`
  beside the movie and stops, changing nothing else. Confirmed, or
  confirmed with changes, it makes the movie: each member the treatment
  marks as to be made, first, one at a time, as Make Cast for Script…
  makes them; then, where the reference has speech, the treatment's words
  as the movie's script, `<movie>.script.md`, named in `[narration]` with
  the reference's measured rate and written with the treatment's casting
  as cast annotations, beside the line that first speaks of each role:
  `cast: <role> as <member>` for a role cast as a member the cast has,
  `cast: <member> = <note>` for one made for the movie, the note what it
  is in the story and never how the reference drew it, and `cast only` at
  the end where the casting covers every role, so Make Cast for Script…
  run later lists the same members by the same names; and the movie shot
  by shot, its things timed to markers that quote those words; with no
  speech, a marker at
  each shot's start. The reference's sound is never copied beside the
  movie or named as its take, so the movie is narrated later by its own
  take, which moves every quoted marker. The app, never the assistant,
  makes the words file: whenever `[narration]` names a script and no take,
  and the words file is missing or an estimate out of step with that
  script and rate, the app writes the words estimated from the script, as
  `liven transcribe` would, and a words file heard from a take is never
  replaced.

  A Tug transcript is read as text: its headings and paragraphs in order,
  each list item a paragraph of its own, and each figure it holds written
  as its `[[diagram]]` table in the movie's frame. It has no shots and no
  spoken words, so the prompt sends the prose with a placeholder where each
  figure stood, asks for shots that follow the document's argument, hands
  each figure over as its table to paste unchanged into the shot that shows
  it, and offers each keyed part's sentence as the line spoken while that
  part is shown, with the part a thing stands `on`; a part's file path is
  never sent. The script is written at the default rate. A markdown file
  on the prompt that holds a figure is a reference, tiled "Reference"; one
  that holds none is a script, as before. Sent with nothing typed or with
  words, it is imported, the words going with the import as the user's
  own.
- **The Shots tab.** The sidebar's third tab, and Window, "Shots",
  lists a movie's shots ("Shots: a whole video in one file"), a row a
  shot in the video's order, in three parts: its number, name and length;
  then its kind, the fields its kind alone has and the stage it has
  reached; then its note, on one line or two, the row as tall as its note.
  It quotes none of a shot's words; the Script shows them. A shot is
  *proposed* while nothing is drawn in it, *drawn* once it holds a sprite,
  and *timed* once the movie's words were heard from a take; a camera shot
  is never drawn, so it goes from proposed to timed. The stages are read
  from the movie each time and kept nowhere, and the foot counts them with
  the video's length. A click on a row selects its shot and puts the
  playhead on its start; the row of the shot under the playhead is marked.
  The list keeps its place as the movie is saved and read again: the row
  being edited, or else the top row showing, stays where it stood, found by
  its shot's name, or by its place for a shot just renamed.

  The list edits the shots, each change one undo step. A row's kind,
  name and note are fields, a split has its Side (Left, Right, Top or
  Bottom), a pip its Corner, Inset and Window, an overlay its Scrim, 0 for
  a lower third, each written only where it is not what `[shots]`
  gives, and a shot that adds time, a silent shot among them, has its
  length, its tip saying which it is; any other shot runs
  from its words to the next shot's, which is no number to type. A click
  into a field selects all it holds, so typing or dictating replaces it; a
  click in a field already being typed in places the caret. A field
  being typed in draws its own padded box with an accent border, in
  place of the system's focus ring, and a faint one while the pointer
  is over it, its text standing in the same place either way. A kind
  changed takes out the keys the new kind does not hold, and a shot that
  holds sprites is refused `camera` and `footage`. A rename is carried through the
  shot's Marker and every name that reads the shot. In the foot, New Silent
  Shot puts a silent shot after the selected one ("New Silent Shot",
  below), its name taking the keys; Remove Shot
  asks first where the shot holds sprites, since it takes them with it;
  Split at Playhead starts a new shot of the same kind on the first word at
  or after the playhead, and the sprites stay in the first half; New Shot,
  ⌘Return, in the Score menu and the toolbar, does the same from the Stage,
  the Score and the Storyboard, on the selected shot or else the one the
  playhead is in; Move Shot
  Up and Down change a shot's place with its neighbor's, and the two
  exchange their starts, so each place in the video keeps its cut.

  A cut is moved on the Score. Each shot's Marker stands on the ruler at
  its start, and dragged onto a word of the Sound channel it writes the
  shot's `cue` as the fewest words the narration says once; no time is
  typed, and the first shot's Marker does not move. The ruler shows each
  shot's stretch with its name and kind, over them a band naming each scene
  with its note across its run of shots, and the Score folds every shot to
  one row that opens to the sprites in it, closed at first but for the
  selected shot's.

  Play Shot Only, in the tab's foot, holds Play inside the selected shot,
  from its Marker to the next, and Loop then repeats that stretch, so a
  shot is worked on as if it were a movie of its own.

  The Stage draws the camera's cards, a card where the speaker will be
  with the shot's number and name, its first words and its length: a
  camera shot is its card, a split shows the card on the camera's
  half, an overlay its scrim and sprites over the card, so a title is
  seen as it will sit over the speaker, and a pip the card in its window.
  An export has no cards: the
  camera's part of a frame is left for the camera's own picture. A new
  sprite, inserted, dropped or drawn with the pen, goes into the shot the
  playhead is in, in that shot's own space, and a camera or footage shot
  takes none.
  Arrange, Duplicate and a row's reorder work inside one shot, and a
  sprite's name is its shot's own.

  The sound follows the video's time. Where a shot adds time of its own, a
  title before the first word or an end card after the last, the take is
  silent across it and takes up again after it, and the words on the Sound
  channel stand at the video's times, later than the take's by each such
  shot's length.

  Make Shots for Script…, the button in the tab, proposes
  the shots. The command finds the script as Make Cast for Script… does;
  where the movie has none it asks for a text file, which becomes the
  movie's narration, since a shot's cue quotes it. Where the movie does
  not say `shots.shoot` it asks once, To Camera or Voice-Over. It then
  sends one prepared prompt in the movie's own conversation: the assistant
  writes `[shots]` and one `[shot.<name>]` a shot, each with its kind,
  its note and the words it starts on, and where the script has headings
  one `[scene.<name>]` a heading, opening on the first shot under it with
  the heading's words as its note, or, where it has none and breaks into
  more than about twelve shots, a `[scene.<name>]` for each group of shots
  a viewer would follow as one, draws nothing, and stops. A scene is only
  ever a table: the prompt says never to write a section as a comment in
  the movie file. Run again on a movie whose shots have no scenes and more than
  twelve shots over a script with no headings, it asks for the groups. The
  proposal is then in the list to be read and edited, which is the
  confirming step. Run again on a movie that has shots, it keeps every
  shot and scene as it stands, name, kind, note and cue; with rows selected it
  proposes again for those shots' stretch of the script alone, and a shot
  that survives keeps its name, so nothing drawn in it is lost. A movie
  with sprites of its own and no shots is refused: shots are made in
  a new movie. The command waits while a request is running. Every prompt
  sent in a movie with shots carries them, and with one shot selected it
  says that is the shot being worked in, with its span and its words, so
  "this shot" in a request means it.

  Make Cast for Script… reads the shots' notes with the script, since a
  note often names a thing the prose never does. So the order of the tools
  is treatment, script, shots, cast.

  A video shot to camera goes round one loop. Before the shoot, the times
  are an estimate from the script: the shots are proposed, drawn and
  played against words spoken at the script's rate. After the shoot,
  rough-cut the camera track in Final Cut, export its audio, and give that
  to Liven as the take, on the prompt or as `[narration].audio`. The words
  are then heard from the take, every cut lands on what was said, and each
  shot's stage reads timed. Nothing else is needed.

  Edit, "Check Transcription…" reads the script made from the take for
  what the recognizer likely misheard. It is offered only where the words
  were heard from a take. It sends one prepared prompt in the movie's own
  conversation, as Make Cast for Script… does: the assistant lists each
  doubt with the words around it, what it thinks was said and why, changes
  nothing, and stops. Once the list is confirmed, or confirmed with
  changes, it makes each fix as an edit of the script and of nothing else.
  A fix of one word for one keeps the take's time for that word, as typing
  it in the Script does, so the shot's stage stays timed; a fix that adds
  or cuts words is timed between its heard neighbors and marked for
  recording again. A script changed on disk is followed the same way: its
  words are revised against the take's, never estimated afresh, and a cue
  on a fixed word quotes it again. The command sits in Edit beside What
  Next?, Make Cast for Script… and Make Shots for Script….

  The loop happens in one window: the script is written in the Script,
  the shots are made and moved there and in the tab, drawn on the Stage,
  and played against the words, without leaving the movie.
- **The Storyboard.** For a movie with shots, the Editor Header's switch reads
  Stage | Script | Storyboard, and Window, "Storyboard" (⌘5), shows the
  movie's shots in the Stage's place as an even grid of boards, one a
  shot in reading order, as `liven storyboard` draws them ("A shot's
  board"): its head with its number, kind, name and stage, its picture at
  its board frame with the camera's cards on, its bar, and its caption,
  the note over the words spoken. Every board is the same size, the row
  filling the pane's width;
  the slider at the pane's foot sets the size, which is kept for every
  window. The pictures are drawn off the main thread, and a change to the
  movie draws again only the boards it moved. A broken shot's board says
  why in its picture's place. A board whose `board` names no marker inside
  its shot draws its flag hollow, as Liven's own choice is.

  A board's bar is its shot's own timeline, from the shot's start to its
  cut whatever the other shots' lengths: the play button, the track, and
  at the right a readout of where the knob stands against the shot's
  length, as `0:05.1 / 0:10.4` (on the smallest boards the knob's time
  alone). The one knob on the track stands at the frame the board shows,
  its board frame at rest, and the track is filled in the accent from the
  shot's start up to it. A marker inside the shot is a short notch under
  the track, and the pointer resting on it names the marker. The board
  frame is a small flag above the track where the knob comes home, hollow
  where Liven chose it and solid where `board` pins it.

  The play button plays the shot in place through the window's Play: the
  knob rides the playhead, and once the shot ends or is stopped the board
  holds the last frame it played for a moment, longer while the pointer
  moves over it, then shows its board frame again. A press or a drag on
  the track moves the window's playhead to the shot's frame under the
  pointer, and the board shows it, stopping a play as a drag on the
  Score's ruler does; the board holds it the same way after the release.
  A camera or footage shot's board keeps its track and its readout but
  has no knob and no flag, takes no seek and no pin, and its play button
  stays faint, since its card is the same on every frame.

  A click on a board selects its shot everywhere, in the Shots tab and
  on the Score, and puts the playhead on its start; the board of the shot
  the playhead is in carries a dot before its head. A double-click on the
  picture opens the Stage there. The arrows move the
  selection, left and right a board, up and down a row, and Space plays
  the selected shot alone, stopping at its end, or looping it while Loop
  is on, as Play Shot Only does.

  The pointer across a picture glances through it: the board shows the
  shot at that point, its left edge the shot's first frame and its right
  its last, with a hairline on the track there. The playhead does not
  move, and the board's own frame comes back when the pointer leaves. The
  gestures that edit are each one undo step:

  - **Set the board frame.** Whenever the knob stands away from the flag,
    after a seek or a play, a small flag button between the track and the
    readout, Set as Board Frame, writes the frame the board shows as the
    shot's `board`, seconds in its own time cut down to hundredths, or a
    marker's name where the frame is within half a frame of one. The same
    command is in the board's menu. The flag itself is taken up by a press
    above the track and dragged to another frame, which writes `board` the
    same way, a marker's name where it is dropped within 6 points of the
    marker's notch, so the board follows the marker. A press on a solid flag
    chooses it, and Delete, or Remove Board Frame in the board's menu,
    takes the `board` out, back to the frame Liven chooses. A press on the
    track seeks and never pins. Score, "Set Board Frame at Playhead" writes
    the frame the playhead is on into the shot it is in, a marker's name
    where one falls within half a frame; it is refused outside a shot and
    for a camera or footage shot, whose board is its card.
  - **Note.** A double-click on the caption's note edits it in place;
    Return or a click away writes it, and Escape keeps the old one.
  - **Split.** Between two words of the caption a cut mark stands under
    the pointer, and a click there splits the shot before the second
    word, as Split at Playhead does. A `board` in seconds past the cut goes
    with the new shot, at its place in the new shot's time; a marker's
    name stays where it is.
  - **Move.** A board dragged by its head or picture and dropped between
    two others takes its shot there, past as many places as it crosses,
    and each place keeps its start, as Move Shot Up and Down do.
- **The Audition.** Every movie's window has a fourth editor for refining its
  cast members: the Editor Header's switch reads Stage | Script | Audition,
  or Stage | Script | Storyboard | Audition for a movie with shots, and
  Window, "Audition" (⌘6), shows it in the Stage's place. A cast member
  comes on from the Cast: Audition on its menu, Audition 3 Members on a
  menu of several selected with Command- or Shift-click, or Audition All on
  a category's head's menu, each bringing the Audition up, or by a drag
  from the Cast or the Finder onto the Audition, outlined with "Drop to
  audition" while it is over it. A dropped member comes on and is never
  placed in the movie; one already on is selected and scrolled to; a cast
  member's file in no part of the cast is refused, since the Audition edits
  a member where the movie finds it; and any other file dropped there is
  imported, as anywhere in the window. Who is on
  audition is the window's and is written in no file of the movie's; it is
  kept under `~/Library/Application Support/Liven/Auditions/` with each
  member's Before, so a quit, a crash or a closed window leaves it, and the
  members are back when the movie's window next opens.

  Each member is a row of two halves, Before at the left and Now at the
  right. Before is the member's file as it came on, held until Keep or
  Discard, so a run of prompts is judged against one picture; Now is its
  file as it stands, watched, and drawn again on any change, by hand or by
  the assistant. A member with no change shows one picture across the row.
  Each half is built round one large stage: the member's full form at the
  size the slider at the pane's foot sets, from 240 to 720 points and 480
  to start, kept for every window. Under the stage is a strip of each pose
  of a rigged member, small. The row's head has a button for each gesture
  and each pose, and a press plays it on the stage in both halves at once,
  a pose gone to from rest and back; nothing else moves. A click on a pose
  in the strip holds it on the stage, and a click on it again, or on the
  stage, puts the stage back at rest; a play ends on what the stage held.
  The stage, a pose held on it and every play are drawn in one frame, the
  member's steady frame, worked out to hold it at rest, in every pose and
  through every frame of every gesture, so the member is one size still
  and moving and a gesture that reaches out stays in view. For a member
  whose file states its `height`, a Sizes disclosure under the halves
  folds the ladder at 240, 96, 48 and 24 px, each in the form a use that
  size draws, Before over Now at each size; it is closed until opened, and
  open or closed for every row and every window. The foot's ground
  is the movie's manner's day, its night where the manner has both, or the
  movie's own look, and writes nothing. A file the engine refuses keeps its
  last picture: as it was while the assistant is still writing, and once the
  turn has ended, dimmed, with the message `liven check` prints under it.

  Keep, on a row, makes Now the new Before; Discard writes Before back over
  the member's file, one write that puts back exactly what it held,
  and takes a member made new on audition away. Keep All and Discard
  All at the foot do it for every changed member. A click on a row selects
  it and the arrows move the selection. The ✕ before a row's name, Delete
  on the selected row, and Take Off Audition on a row's menu, beside Edit
  Cast Member, take a member off; taking a changed member off asks Keep,
  Discard or Cancel first, and so does closing a window with changed
  members.

  A member's part decides what its file is. An Internal Cast member is its
  file beside the movie. An External Cast member is the library's file,
  changed in place, and its row says that a change there changes every
  movie that uses it. A Built-In Cast member is never written where Liven
  carries it: at its first change it is copied to `props/<name>.toml`
  beside the movie, which stands in for the built-in by name, so Discard
  removes the copy and the built-in draws again.

  While the Audition is up, a prompt goes in the movie's own conversation
  but works on the members on audition: it is told each one's name, file
  and part, and is sent the Audition's picture, both halves, in place of
  the Stage's frame, the first six members in it and the rest by name. The
  assistant is told to draw those members and nothing else, in the movie's
  manner, by the same write, draw and look loop a cast member's own window
  runs under, and to leave the movie file alone: through Claude Code only
  the roster's files may be edited, and through the Anthropic API its member
  tools find each by name wherever it is, the library's included. The
  prompt's undo step stays the movie's, which an audition does not change;
  Discard is the way back for a member. With any other editor up, a prompt
  is the movie's as ever.
- **The Script.** Window, "Script" (⌘0), shows the movie's script in the
  Stage's place, and "Stage" (⌘1), or the Editor Header's switch, brings the Stage back. It is the file
  `[narration].script` names, plain markdown, styled as it is typed with
  every mark left on screen; what is not spoken, a heading, a rule, a
  table row, a fenced block or a comment, is in a quieter tone, so a line
  that would be spoken by mistake is seen. Typing is written to the file
  at a pause, and each commit is one undo step.

  The Script keeps its place. A save, a field edited in a head, or a head
  or band growing or shrinking leaves the view where it was: the head being
  edited, or else the line at the top, stands where it stood. It scrolls to
  the playhead's word only when the playhead moves, by Play, the Score, a
  marker, a chosen shot, or Previous and Next Shot, and New Shot scrolls to
  its new head.

  A movie's shots stand in the script as heads above their first
  words, each with the times it starts and ends at in the video, its
  number, kind, name, note and length; the kind, name and note are
  fields, as in the tab, boxed as there, and a click into one selects
  its shot, as a click on the head does, and all the field holds, so
  the tint and the field's box appear together. The heads divide the script into sections: a
  rule, the head as a bar the Script's whole width, and under it the
  shot's text, from its first word up to the next shot's first word, the
  first section from the top of the text and the last to its end, so
  every line, a blank one or a comment included, stands under one head,
  and the rule is the cut. A shot that starts inside a line starts a row
  of its own on screen; the file's lines are not changed. A shot with no
  words of its own is a bar alone. The selected shot's section is tinted
  whole in the accent. A movie's scenes show twice: beside the line
  numbers, a bracket the whole height of each scene's shots with the
  scene's name set down it from its top, the selected shot's bar inside
  it; and over the head of the shot a scene opens on, a band with its
  name and note, read and never edited. Shots before the first scene have
  no bracket and no band. A head is never a
  character of the file: the movie file is still the one place that says
  where the cuts are. New Shot, ⌘Return, in the Score menu, the Script's menu and
  the toolbar, starts a shot on the word at the caret, of the kind of the
  shot it divides, its `cue` the fewest words said once. In a movie with
  no shots it makes the first, as Add Shot does, and where the caret is
  past the first word cuts a second there. With words selected it makes
  a shot of exactly those words, cutting at the selection's first spoken
  word and at the first spoken word after its last, as one undo step: an
  end that stands on a cut already is not cut again, and cuts inside the
  selection stay. Words carved out of a `camera` shot are `graphic`, since
  they are nearly always a cutaway, and otherwise take the divided
  shot's kind; the shot after them keeps it. The new head is scrolled to
  and its name is selected for typing: type the name, Tab to the note,
  and Return or Escape puts the keys back in the text where they were.
  A head is dragged from anywhere on it, its number, its ground, its name
  or its note, once the press moves four points; a click that does not
  move selects the shot, or edits the name or note under it, and the
  kind's menu and a kind's own fields stay controls. While it is dragged,
  a ghost of the head stands above the line it would land on, and the
  words the shot would gain are tinted green and those it would lose
  orange. It lands on the start of a word, the nearest, with a sentence's
  start pulling from a little farther and a paragraph's from farther
  still; within a few points of any word's start it lands on that word.
  A head dropped on any word starts its shot on that word. Within the
  shot's own words or the shot's before it, this moves the cut, as a
  Marker dropped on the Sound channel does. Past a neighbor, the shot
  moves to follow the shot holding that word, carrying its kind, name,
  note and sprites, and the words it leaves join the shot before it, as
  on Remove Shot. A scene stays at its place in the script: one that
  opened on the shot opens on the shot that followed it, and one left
  with no shot goes. A `board` in seconds past the end of a shot the
  drop shortens is taken out. It is one undo step. The first shot does
  not drag, and no shot is dropped on a word a shot starts on.

  A silent shot has a head of its own with no text under it, between
  the paragraph its pause follows and the next, showing its kind, name,
  note and length as any head does. Dragged onto a word, it moves its
  pause to just before that word, its `cue` rewritten to the word before
  and its table moved to follow the shot holding that word; dropped on a
  word inside a shot, it splits that shot on the word and stands between
  the halves, so the words after a pause are never spoken in the silent
  shot. A drop on the first word, on its own pause, or on a pause another
  silent shot covers is refused, a toast saying why.

  New Silent Shot, ⇧⌘Return, in the Score menu, makes a `graphic` shot
  of three seconds in a pause, its `cue` the fewest words said once,
  `edge = "end"` and its `length`. In the Script, with the caret on the
  first word of a shot it stands in the pause before that word; with the
  caret inside a shot it splits the shot at the caret's word and stands
  between the halves, as one undo step; its head is scrolled to and its
  name takes the keys. In the Shots tab it is the foot's plus, and in the
  Storyboard a board's menu, each putting the silent shot after the
  selected shot; elsewhere it follows the shot the playhead is in. Where
  no shot before it holds a word, it stands before the first word and
  writes `length` alone.

  A head clicked takes the keys, a quiet outline drawn inside its bar,
  never while one of its fields is typed in: ⌥← and ⌥→
  move its cut one word, and with Shift one sentence, never past the
  shot before or after it; Delete removes the shot as Remove Shot does,
  asking first where it holds sprites; and Return opens its name for
  typing, Return or Escape giving the keys back to the head. Score ▸
  Previous Shot (⌃⌘↑) and Next Shot (⌃⌘↓) go to the head before or
  after, from a head or from the caret in the text, selecting the shot
  and scrolling to it. The selected shot's words are marked by a bar
  beside the line numbers, down every line they stand on, so where it
  ends shows without reading down to the next head.

  A shot can be asked for while writing, in a comment:
  `<!-- shot projects-note: the note as written -->`, with an optional
  kind before the name, as in `<!-- shot split projects-note: … -->`; with
  none the shot is `graphic`. A length after the name, as in
  `<!-- shot graphic delphi-card +3s: The oracle at Delphi -->`, asks for
  a silent shot instead: it takes no words, and is made in the pause
  after the last spoken word before the comment, as New Silent Shot makes
  one there, splitting the shot it falls in; it is refused before the
  first spoken word. The length is `+` and seconds above 0, the `s`
  optional. A comment that names a shot the movie already
  has is an ordinary comment, read by nothing. Any other is a pending
  shot, drawn as a dashed head above its comment's line with a Make Shot
  button. Make Shot, or New Shot with the caret in the comment, makes the
  shot over the paragraph after the comment: it starts on the first
  spoken word after the comment, and a cut is made at the next paragraph's
  first spoken word unless one stands there, that tail keeping the kind of
  the shot it divided. The comment is then taken out of the script, and
  the shot takes the comment's name, kind and note, as one undo
  step across the script and the movie. Score ▸ Make All Shots from
  Comments makes every pending shot as one step, the last first so each
  paragraph keeps its own shot; one that cannot be made, a name already
  taken or a kind that is no kind, stays in the script and a toast says
  why. One that lands on the wrong words is fixed by dragging its head.
  Typed just inside `<!-- `, the Script offers `shot` and `cast:` to
  complete the comment's opening word. Insert Shot Note, in the Script's
  menu and the Score menu, types `<!-- shot name: what it shows -->` on
  its own line before the caret's, with `name` selected so typing names
  the shot, as its own undo step. A pending comment whose name a shot
  cannot take (letters, digits, `_` and `-`, and not `cut`, `script`, a
  marker's or a scene's name), whose kind is no kind or whose length is
  no length is underlined on
  its line, the reason its tip, as a cast annotation's problem is. Make
  Shots for Script… sends the pending comments as a fixed list, each
  shot to be written as it says, and proposes the rest around them.

  The cuts follow the script. An edit that changes a shot's opening words,
  or makes its quote said twice, rewrites its `cue` so the shot starts on
  the same word, and a marker that quotes the narration follows the same
  way. An edit that takes out every word of a shot removes the shot,
  asking first where it holds sprites. The script, the words and the movie
  change together and are undone together. Where the words are an
  estimate, they are estimated again as the script is typed, and the
  heads' lengths, the Score and the tab follow.

  The caret, the playhead and the word spoken are one place: a click in
  the script puts the playhead on that word, the word spoken at the
  playhead is marked, and while the video plays the Script turns over to
  keep it in view. Selecting a shot in the tab or on the Score marks its
  head.

  The line numbers select whole lines: a press on a number selects that
  line with its break, a drag extends line by line either way, held past
  the top or bottom the Script keeps scrolling and extending, and
  Shift-click extends the selection to the line clicked. A wrapped line has
  one number. Tab indents the selected lines, or at the caret goes to the
  next stop, and Shift-Tab outdents them, by Settings, "Editing". The line
  keys move the line the caret is on, or every selected line: ⌥↑ and ⌥↓
  move it, ⇧⌥↑ and ⇧⌥↓ duplicate it, ⇧⌘K deletes it, and ⌘[ and ⌘]
  outdent and indent it. Each is one change, written and undone as typing
  is.

  The Text menu, after Edit, holds Tug's text commands: Make Uppercase
  (⌥⌘U) and Make Lowercase (⌥⌘L); Un/Comment Lines (⌥⌘/), disabled in a
  script since markdown has no line comment, and Un/Comment Block (⇧⌥⌘/),
  which wraps the lines in `<!-- -->` so they are not spoken; Add Line
  Breaks, which breaks a paragraph where the Script wraps it, and Remove
  Line Breaks; Educate Quotes and Straighten Quotes; Increase Quote Level
  (⌘'), Decrease Quote Level (⇧⌘') and Strip Quotes; Zap Gremlins, which
  takes out the invisible characters that are not spaces, tabs or breaks;
  and under a rule the line keys above by name, Move Line Up and Down,
  Duplicate Line, Delete Line, Shift Left and Shift Right. Each works on
  whichever text editor has the keys, the Script or the prompt, and is
  disabled where none has them; the two case commands need a selection,
  and a command with nothing to change does nothing.

  Edit ▸ Find opens a bar over the editor that has the keys: Find… (⌘F),
  Find Next (⌘G), Find Previous (⇧⌘G), Use Selection for Find (⌘E), Find
  and Replace… (⌥⌘F), which shows the replace field under the find field,
  Replace (⌥⌘G) and Replace All (⌥⇧⌘G). Every match is marked and the bar
  counts them, "2 of 5" once one is selected. Its three toggles, match
  case, whole words and a regular expression, are kept for every window,
  and a regular expression's replacement may name its groups as `$1`.
  Replace All is one change, undone as one. Return in the find field finds
  the next match, Shift-Return the previous, Return in the replace field
  replaces, Tab moves between the two, and Escape closes the bar. ⌘E is
  also File ▸ Export ▸ Video…: while the Script or the prompt has the keys it
  finds the selection, and beeps with nothing selected; anywhere else it
  exports.

  Edit adds Copy as Plain Text (⌥⇧⌘C), Paste as Quote (⌥⌘V), which puts a
  `> ` before each line pasted, and Paste as Plain Text (⌥⇧⌘V). Undo names
  what it undoes: Typing, Paste, Cut, Delete, Drag, Paste as Quote,
  Correct Spelling, Replace All, or the Text menu command. A Control-click
  or right-click in either editor shows Tug's menu: the spelling guesses
  for a misspelled word with Ignore Spelling and Learn Spelling, Look Up,
  Cut, Copy, Paste and Select All, and in the Script, after a rule, New
  Shot Here and Mention Selection.

  In the Script alone, the line the caret is on is shaded the whole width,
  every row of it where it wraps; View ▸ Show Invisibles draws a dot for
  each space and an arrow for each tab, a choice kept for every window;
  and a status line under the text says the caret's line and column, with
  the characters selected, and counts the script's lines, words and
  characters.

  An edit made elsewhere, in another editor or by the assistant, is read
  in as the file changes. Liven did not see it, so a cut whose words it
  took out cannot follow: the shot's head and its row say its words are
  gone, the rest of the video still draws, and the fix is to drag the
  head onto a word, or put the caret on one and choose Cue Shot at Caret
  from the head's menu.

  The cast annotations are checked as they are typed: inside a `cast:` or
  `not cast:` comment the Cast's names are completed, and a problem Make
  Cast for Script… would report is underlined on its line, with what is
  wrong under the pointer. With a stretch of prose selected, Make
  Shots for Script… proposes again for the shots that stretch covers.

  The prompt names the script with `#`: `#script` is the whole of it,
  `#script:lede` is the section under the heading "Lede" (the heading's
  words lowercased and joined by `-`, a second heading of the same words
  `-2`), `#script:a few words#` is the stretch that says them, found as a
  cue is and said once, `#<shot>` is a shot, `#<scene>` a scene with each
  of its shots, `#open..numbers` the run of
  shots from one to the other, in either order, and `#numbers:words`,
  `#numbers:note` and `#numbers:markers` that part of a shot alone.
  Lines are named by the lines themselves: choosing lines from the `#`
  list, Mention Selection, or a drag of lines writes a chip that keeps
  their words and is drawn as their numbers as the script stands, so an
  edit above them moves the numbers and the chip still names the same
  lines; once their words change, the chip turns the caution tone.
  `#script:12` and `#script:12-18` typed by hand stay numbers, read
  against the script when the prompt is sent. Each is drawn as a chip,
  and the prompt carries what it names: the text, the numbered lines and
  when they are spoken, the section with its lines, the stretch with when
  it is spoken, the shot's kind, note, span and words, each shot of a run
  the same, or the part asked for, said empty where it is. A shot named
  whole, alone or in a run, also carries the picture its Storyboard board
  shows, up to six to a prompt. A mention that names nothing, lines whose
  words are gone, a line past the last, a section, a stretch or a shot
  that is not there, or a part a shot does not have, stops the prompt
  with every problem in a toast, and the text stays to be fixed.
  A color written as hex, as `#ff8800` or `#fff`, is the prompt's own
  text and no mention, unless a shot has that name.
  What is selected in the Script goes with a prompt, so "this" means it,
  and Edit, "Mention Selection", puts its lines into the prompt as a chip
  that keeps them.

  A mention can be dragged into the prompt, too: lines selected whole,
  dragged from the Script's line numbers or from the text, a shot's head
  dragged out of the Script's side (past its top or bottom the head
  still moves its cut, the Script scrolling), a board from the
  Storyboard, or a row from the Shots tab. Each lands as a chip
  where it is dropped, or at the
  caret when dropped elsewhere on the Message tab, and a drag held over
  the sidebar's tabs for half a second shows the Message tab. In the
  transcript, a sent prompt's mentions are chips as they were in the
  prompt: a click on one shows the Script with those lines selected, the
  Storyboard with those shots selected (the Stage where the movie has no
  Storyboard), or opens a cast member's file, and one whose lines or shot
  are gone says so in a toast; its menu puts it back into the prompt.

  Once the words were heard from a take, the script may still change: the
  words outside the edit keep their heard times, and each rewritten
  stretch is timed between the heard words either side of it and marked
  as wanting the take again. The stretch is underlined in the caution
  tone, its shot's stage in the tab turns the same tone, and `liven check`
  notes it. Recording the take again and giving it to Liven clears it.

  A movie whose narration names no script shows Start Script, which
  writes `<movie>.script.md` beside it and names it in `[narration]`, as
  one undo step, starting empty. A movie whose words were heard from a
  take and that has no script, one made before a take always left one,
  has its script written from those words the first time the Script
  shows, as one undo step with no question, in the paragraphs an import
  writes, so the two agree word for word. Any movie with a script may
  show it; the heads are a movie's shots.
- **Cast members and bindings.** Cast members are `props/` beside the movie. A movie is opened
  leniently, as `liven check` opens it, so a cell no bindings name is drawn as
  a stand-in rect. Its bindings are `<movie>.bind.json` beside it, which the
  window watches, so a file that appears, changes or goes away redraws the
  movie. A movie's bindings are that file and nothing else: it is put
  there, changed or taken away in the Finder or by whatever writes it.
- **Save As.** File, "Save As…" (⇧⌘S) copies the movie to a new name and
  place, as a `.liven` unless a `.toml` is typed, with the cast members, pictures,
  bindings, data and narration (its words file, take and script) it draws from, and opens the copy in the window's place. The
  file it came from is left as it was. A `.toml` movie opened and edited
  stays a `.toml`. Save As is how a movie is started from another, with
  what it uses; a series that shares its start does so by `refer`.
- **Exporting.** File ▸ Export holds Video…, Frames…, Frame…, Stills…,
  Shots…, Storyboard… and Folder…, in that order. "Video…" (⌘E), "Frames…"
  (⇧⌘E, a folder of PNGs) and "Frame…" (⌥⌘E, the frame on screen) write
  what `liven render --movie`, `liven render --frames` and `liven still`
  write for the same movie, styles and bindings. Export Video's panel has
  Format: ProRes 4444 with alpha (a `.mov`, the format until another is
  chosen), H.264 (an `.mp4`, drawn on the style's ground color) and HEVC
  with alpha (a `.mov`), which are `--codec prores`, `h264` and `hevc`; the
  name takes the format's extension, the format is kept for the next
  export, and a frame with an odd side is refused by the last two with the
  reason. Export
  Frame's panel has Size (1×, 2×, or Custom: a width or a height in pixels,
  the other following so the frame keeps its shape, up to 16,384 a side)
  and Background, which unchecked leaves the ground out and the picture
  transparent where nothing stands; it is grayed where the style's pattern
  is `none`. The choices are kept for the next export. On a frame one of the
  movie's stills names, the panel offers `<movie> <name>.png` and writes the
  still at its own time. "Export Stills…" asks for a folder and writes every
  still as `<movie> <name>.png` with the same options; each is the file
  `liven still --still <name>` writes with the matching size and
  `--no-ground`. A movie of one frame has no video and no folder of frames,
  so those two are disabled for it. Video, Frames and Stills run under a
  sheet with a bar and Cancel; a canceled export leaves nothing behind.
- **Export Folder.** File ▸ Export ▸ Folder… writes every movie of a folder
  in one go, as `liven export` does. It asks for the folder of movies, then
  for the folder to write into, with Write under it: a video in each of the
  three formats, Frames, or Stills with Export Frame's Size and Background.
  With no one frame to measure, Size is said in words, and a Custom size
  with no side typed is each movie's own. What was chosen is kept for the
  next time. The movies are the `.liven`, `.toml` and `.json` files directly in the
  folder that read as movies, and the files are named as the command names
  them: `<movie>.mov` or `<movie>.mp4`, a folder `<movie>/` of frames,
  `<movie> <still>.png`, and `<movie>.png` for a movie of one frame. Each
  movie is drawn strictly, as `liven render` draws it, with the library's
  styles and the `<movie>.bind.json` beside it, so a movie that needs a
  cell no bindings give fails instead of exporting a stand-in. Where names
  it would write are taken, it asks once, saying how many files and folders
  it would replace. It runs in a window of its own that shows the movie
  under way, its place among the movies, and its frames, so the movies'
  windows stay usable. A movie that fails is noted and the rest go on;
  Cancel removes the file under way and keeps the movies already finished.
  It ends in a list: each file written, each file passed over with why,
  each movie that failed in the engine's words, with Show in Finder.
- **Export Shots.** File ▸ Export ▸ Shots… writes a movie's shots out for an
  editor, as `liven export-shots` does ("Exporting the shots for an
  editor"): a video for each shot Liven draws, the shot list and the
  animatic, into a folder the panel offers as `<movie> shots`. Under the
  panel are three checkboxes, the shots' videos, the shot list and the
  animatic, and the videos' Format, which is grayed with no videos; what
  was chosen is kept for the next time. It exports the movie as edited,
  with the styles, library and bindings the window draws with. The engine's
  refusals come before anything is written, each in an alert: a movie with
  no shots, nothing chosen, and H.264 for a split or an overlay. Where names
  it would write are taken, it asks once, saying how many files it would
  replace.
  It runs under a sheet with one bar across every video and the animatic,
  and Cancel, which removes everything it wrote. It ends in the engine's
  report, the same lines the command prints, with Show in Finder. The menu
  item is enabled only for a movie with shots.
- **Export Storyboard.** File ▸ Export ▸ Storyboard… saves a movie's
  storyboard as one PNG, the picture `liven storyboard` writes, offered as
  `<movie>.storyboard.png`. It exports the movie as edited, with the
  styles, library and bindings the window draws with, and refuses a movie
  with no shots and one with a broken shot, with that shot's reason.
- **The assistant.** The sidebar's Message tab is the transcript, a
  status bar and the prompt entry, top to bottom, drawn by Underling
  (`Sources/Underling/`), the foundational framework the app is built on,
  whose transcript is Tug's rebuilt in AppKit. The entry works as Tug's
  does: three lines tall at rest, it grows with what is typed to
  half the sidebar's height and then scrolls, and it styles its markdown as
  it is typed (headings, emphasis, code, links, quotes, lists) without
  hiding a character of it. Return on a list item starts the next one at
  the same indent, with the same bullet or the next number (a task starts
  unticked); Return on an item with nothing in it ends the list; Tab and
  Shift-Tab nest an item under the one above and bring it back out; Return
  in a quote carries its `>`. Inside a code fence the keys are plain.
  Elsewhere Tab and Shift-Tab and the line keys are the Script's, by
  Settings, "Editing": Tab indents the selected lines or goes to the next
  stop, Shift-Tab outdents, ⇧⌥↑ and ⇧⌥↓ duplicate the line, ⇧⌘K deletes
  it, and ⌘[ and ⌘] outdent and indent it; ⌥↑ and ⌥↓ stay the history's,
  so the prompt has no key that moves a line. A chip goes whole with its
  line. The Text menu, Edit ▸ Find's bar, Edit's three variants and the
  context menu work in the prompt as in the Script. Settings, "Message",
  "Show line numbers" puts the Script's line numbers beside the prompt,
  with their gestures; they are off until it is checked.
  Say what to change ("add a small
  green circle near the bottom", "make this one blue") and press the round
  arrow button, or Shift-Return or ⌘Return; Return makes a new line. ⌘↑ at
  the start of the text and ⌘↓ at its end, or ⌥↑ and ⌥↓ anywhere, walk the
  prompts sent before for this movie, and what was typed on the way is kept.
  What is typed and not sent is kept for the movie too, between launches. The
  AI changes the movie file
  itself, and the Stage redraws as it does. With the prompt go the
  playhead's time, the addresses of what is selected, and one picture of the
  Stage at the playhead, so "this one" and "that looks crowded" mean
  something. Where the movie has a narration, its lines go too, each with
  the time it starts, as `liven words` prints them, read again for each
  prompt so a correction is seen; past 60 lines each goes as its start and
  first words alone. A sentence says whether the times were heard in a take
  or estimated. A phrase quoted in the prompt means those words of the
  narration. Words selected in the narration's block or on the Score's
  lane go as their text and time span, so "this", "here" or "these words"
  may mean them, and with a shape selected as well, "make this land on this"
  means the shape and those words. Typing `!` at the start of a word opens a list of the motion
  the movie may name, the moves under a heading for each role and way that
  has one, such as Enter: in place, then Behaviors and Curves:
  the named moves and behaviors (the movie's own `moves/` and `behaviors/`,
  the library's and the built-ins) and the curves, each with its time or
  character and a small looping picture of
  it, drawn by the engine, a move's on a square of rubber at the `jaunt`
  Neomod's style states, or 1 where it states none, a trip from one place
  to another and `build` and `take-apart` on the built-in robot. What follows the `!` narrows the list: names
  that start with it first, then names that hold it, then names with its
  letters in order. ↑ and ↓ move through it, Return or Tab puts the name in,
  a click does the same, and Escape closes it and leaves the text. A name
  the movie knows is drawn as a chip in the accent color, and Delete just
  after it takes the whole name out. A sent prompt carries, after what was
  typed, what each `!name` in it means: the move with its role, time and
  curve, how a movie writes it and the act it draws as, or the curve and
  where `ease` takes it, or the behavior, how `behave` writes it and its
  params; a name that is more than one, such as `bounce`, says each.
  Every prompt also carries the cast: one line a member, its name, its kind, its part,
  a cast member's params with their defaults, a movie picture's `path` and its note,
  so "add a phone" finds the member named `phone`; Built-In Cast is always sent, so the list is never empty. Past 100 members External Cast is
  sent by name and kind alone. Typing `#` in the prompt offers the cast's
  names first in its list, under one Cast heading before the script and the shots, each member with its kind,
  its part (Internal, External or Built-In Cast), its note and its picture, narrowed as the word is typed and taken, left and drawn
  as a chip as a `!` name is. The sentence is sent as typed, and each member it names
  with `#` (`#logo`, `#lamp post`, the longest name that fits) gets a line
  saying which member it is and its picture as the Cast panel draws it:
  attached through the API, a file to read through Claude Code. A member
  whose name is also a shot's is listed under each; chosen from the Cast,
  it is written `#cast:<name>` and drawn as the chip `#<name>`, so the
  prompt says which it means, and a bare `#<name>` that is both is the
  shot. A `#word` that names nothing stops the prompt where the movie has
  a script or shots, and is left as typed where it has neither.
  Typing `&` offers the fonts in the
  same list, under Internal Cast, External Cast, Built-In Cast and On This Mac: each face by the
  name a person reads, with its family and its first letters set in it.
  The chip shows that name, and what is sent is the name `font` takes
  (`&SnellRoundhand-Bold`); a sent prompt carries a line for each face it
  names, saying which face it is, where it was found and how a text shape
  writes it. An `&` that names no face, as in "Simon & Sons", is left as
  typed. The assistant is told that Convert to Paths is the user's to run,
  that a restricted font refuses it, and never to write a font's letters as
  path data in its place, and the same of Convert to Pen Path and a pen
  path. The assistant is told to use a member where
  one fits, and to take a member of the External Cast before using it: taking copies
  the member beside the movie with the files it carries, as a drop does,
  and where the movie already has a member of that name that one is used,
  nothing is copied and the answer says so. It answers with how to use the
  member, a cast member's name or a picture's `path`, and shows in the transcript
  as "Take from External Cast". The assistant reaches the library no other way.
  Through Claude Code a new cast member it is asked for is written to
  `props/` beside the movie, and through the API, whose tools change the
  movie file alone, it is drawn in the movie. The transcript is drawn as Tug's, at 13 points unless
  Settings says otherwise, its names, times and the line a turn ends on
  sized from that:
  each prompt is a row, an orange outlined person beside "You" and its
  time, and each reply under it a lavender robot beside the model's name.
  Its words can be selected, so Edit, "Copy" copies them; a row and a step
  carry no Copy button of their own. A reply is what it said drawn
  as markdown, with code fences under a header carrying the language and a
  copy icon, and a wave while it works. Each step the AI took is a block
  that folds, as Tug's do: a header with a dot (pulsing while it runs,
  green when done, red when it failed), the step in Liven's words ("Edit
  movie", "Check", "Draw frame at 3 s", "Read liven.md"), a clock while it
  runs and then its result ("+2 −1", "passed", "2 problems"), and a
  chevron. Folded at first, it opens to what the step did: an edit or a
  file written is the movie's lines before and after, removed in red and
  added in green, with three lines either side and the rest left out; a
  check or a command is its output; a still the AI drew, or a picture it
  looked at, is the picture, which a click opens in a window of its own. A
  read is a header alone. A failed step folded shows its error's first line
  under the header. The AI's thinking, when the connection gives it, is a
  note headed Thinking with its first line beside it, open while the turn
  runs and folded once it ends. When a turn ends the wave gives
  way to one line, `✓ OK • 8.4s • 18.7K tokens • ⧉ COPY`, with Interrupted or
  Error in place of OK, and the turn's one Copy, which carries its word and
  puts the reply on the pasteboard; it and a code fence's copy icon darken
  under the pointer. The prompt entry is set in the mono face, a little
  larger than the transcript; Settings, "Message" sets both sizes and
  the entry's face. The transcript keeps its last line in view until it is
  scrolled up, and follows again when it is scrolled back down or a prompt
  is sent. The status bar's three cells, Tug's, each a small spaced label in
  a ticked bracket over its value, say what the turn is doing (Idle,
  Waiting, Streaming, Working, Done, Error, Stopped, between two ring-and-dot
  lights), how long it has run, and the context used over the model's
  window ("38.5K / 1M", the window muted), orange past 75% and red past
  90%. Each cell keeps its width as its value changes; a sidebar too narrow
  for all three leaves out TIME. The arrow turns
  into a red square while it works; the square, Escape or ⌘. ends the request
  and leaves whatever was already written. A prompt sent while one is at work
  (Shift-Return, or the plus beside the square) waits and goes when that one
  ends; stopping puts the prompts that waited back in the editor. The chip
  under the entry names the connection in use over the model, effort and
  mode this movie's conversation runs with ("CLAUDE CODE" over "Opus 5.5 ·
  High · Auto"); pressing it opens the panel that sets them in a sheet,
  for this movie alone, taken by its next prompt.
  A prompt is one undo step: Edit, "Undo Prompt" gives back the
  file's bytes as they were before it was sent. A movie keeps one
  conversation, so a prompt can follow on from the last, and it is kept
  between launches: the transcript, its pictures and what the AI needs to go
  on (the Claude Code session, the API's messages) are written to
  `~/Library/Application Support/Liven/Transcripts/`, one folder per movie,
  when a turn ends and when the window closes, and the movie opens with its
  transcript scrolled to the end. Nothing of it is written beside the movie.
  A prompt running when the app quits is kept as stopped. If Claude Code no
  longer has the session, the next prompt begins a new one and its reply
  says the AI no longer remembers what came before. Save As… gives the new
  movie a copy of the transcript, and its first prompt forks the Claude Code
  session, so the two movies remember what came before the copy and nothing
  of each other after it. The new movie's conversation is told that the old
  file is no longer its movie, and Claude Code is refused any edit to it, so
  it never goes on changing the file the window left. Save As… is dimmed while
  a prompt runs. A movie moved in the Finder starts empty.
  View, "Clear Transcript…", also on the transcript's own menu, asks and
  then empties it and forgets the conversation. A request that fails says why in the
  connection's own words, with a button to the AI settings under the entry.
  Edit, "Compact Conversation" has the AI go on from a summary of the
  conversation so far, so a long one stops climbing toward the model's limit
  without being thrown away. A click on CONTEXT in the status bar runs it too,
  and a right-click there offers it as a menu; typing `/compact` in the prompt,
  with an optional focus after it (`/compact keep the cast decisions`), runs it
  with the focus added to what the summary keeps. While a request runs the
  menu item is dimmed and a typed `/compact` waits its turn. The transcript keeps every turn and marks the place with a divider,
  "Compacted · before → after". Under the API connection a conversation also
  compacts by itself before the next prompt once a turn fills 60% of the
  model's window; Claude Code compacts its own session near the window's end,
  which draws the same divider.
- **Settings.** Liven, "Settings…" (⌘,) has six panes, chosen in its
  toolbar: each a form of labels on the left and controls on the right, the
  window as tall as the pane, with a line of help under a control only where
  its label does not say enough. The panel toggles (sidebar, Property Inspector,
  Score) are the window's and stay in View.
  - *General:* the Appearance, System, Light or Dark (Light and Dark hold the app to
    that look whatever the Mac is set to); the library folder, as a pop-up
    showing the folder with
    Choose…, Reveal in Finder and Close Current Library; and New movies, the Stage
    size, tempo and look File, "New" starts on; and Presets, the
    preset folders added, each with Install or Remove (and Forget), and
    Add Preset….
  - *Score:* the ruler's units, the onion skin's frames each side and the
    frames between them, what a drag snaps to: markers, acts' starts and
    ends, the playhead, and Sound, whether a take plays with the movie.
    Open windows follow at once.
  - *Export:* the format Export Video starts on, and what Export Folder
    writes: videos, frames or stills.
  - *Editing:* how Tab indents in both text editors, the Script and the
    prompt: "Tab inserts spaces" (on by default) or a tab character, and the
    Tab width, 1 to 16 (4 by default). Open windows follow at once.
  - *Message:* the transcript's text size, the prompt entry's text size,
    the prompt's font, Monospaced or Proportional, and "Show line numbers"
    beside the prompt (off by default). Open windows follow at once.
  - *AI:* "Connect through" chooses how the prompt reaches the AI, one of
    two; a status row under it says, with a colored dot, whether that
    connection is ready ("Signed in · Max", "Not signed in", "No key"), the
    account in its tooltip, with the button that fixes it beside; and Test
    Connection sends a short request, showing a spinner and then a
    checkmark with how long the reply took, or the error in one line.
  - *Claude Code*, the `claude` command signed in on this Mac, found on the
    `PATH`, at `~/.local/bin/claude`, or at a path chosen in the pane, which
    shows where it was found, with Choose…, Reveal in Finder and Look on the
    PATH; Sign In and a link to get it where needed; and the defaults for
    new conversations, in a panel of three controls: the model, from the
    list Claude Code itself reports when it is reached (the pane asks it
    each time it shows, with no prompt sent and nothing billed), kept for
    next time, each its name over its description, the older versions
    behind Show Older Models; before it has ever been reached the list is
    Claude Code's default alone. The effort, on a slider ticked at the
    levels the model takes, High unless another is chosen, moved down when
    a model is chosen that does not take it, and hidden for a model that
    takes none. And the mode, five choices each beside what it does:
    Default (asks before edits and commands),
    Accept Edits, Plan, Auto (the model approves or denies each call) or
    Bypass (runs everything, with a warning), Auto unless another is
    chosen. The panel sums them up over itself, "Opus 5.5 · High · Auto".
    A movie's conversation keeps the settings it began with, whatever the
    defaults become after; those and the choices made from the entry's chip (or View, "AI Settings…", ⌃⌘I)
    are kept with its transcript, go with it through Save As… and are gone
    after Clear Transcript, when its next conversation takes the defaults
    again. It starts blank wherever the movie is: it runs in Liven's own
    folder (`~/Library/Application Support/Liven/Claude`) with the movie's
    folder added, and loads none of your Claude Code settings, hooks,
    `CLAUDE.md` files or memory, nor a project's that the movie sits in.
    It is spoken to over Claude Code's control
    channel (`--input-format stream-json --permission-prompt-tool stdio`),
    so a call the mode cannot decide is put to you rather than denied
    unasked. It shows in the reply where the call would be, in the
    caution color, `needs your approval`, with the command or path in
    full and three buttons: Allow, Deny, and Always Allow for This Movie,
    which keeps that exact command (and the one file outside the movie's
    folder it reaches, where that is why it asked) with the movie's
    settings, so its next prompts run it without asking. STATE reads
    Waiting and the wave stops while it waits; the row takes the keyboard,
    so Return allows and Escape denies, and stopping the turn denies it.
    A call you denied reads `denied by you`. Without asking it may read
    and edit files in the movie's folder and run the `liven` the app
    carries to check the movie, draw stills of it, list the shapes
    (`liven shapes`), the curves (`liven curves`) and the named moves
    (`liven moves`), the behaviors (`liven behaviors`) and Bingo
    (`liven bingo`), work a formula out
    (`liven bingo --eval`), print a thing's values down the movie's time
    (`liven trace`), and print a style's values
    (`liven style`), read the movie's narration and find where a phrase is
    spoken (`liven words`, never `liven transcribe`, since making the words
    is the user's), and, with a
    library chosen, take a member of the External Cast beside this movie (`liven take`,
    allowed with the library's folder and the movie filled in); it is told to
    draw a strip (`--strip`) of every motion it writes and look at it, and to
    draw a path it writes or changes with `--guides` and look at its points. It is told never
    to produce a movie or a cast member with a script or a program, but to write what repeats once
    with `each` and what is worked out as an `=` formula, and it is given what `liven bingo`
    prints, and the behaviors with the rule that where a named behavior does
    what a thing needs it uses it with `behave` before writing a `frame`
    formula or a `physics` table out. It is told to read a value a formula or a simulation works out
    as a number, with `--eval` or `trace`, rather than judge it from a
    picture, and to check a change about where or when a thing lands, stops
    or touches that way before it finishes.
    It is told to land a thing on a word with a marker that quotes the
    narration and an act timed to that marker, never with the word's time
    typed in, so a new take moves it; to mend a refused cue by quoting more
    or by `nth`; never to write the words file; to pace by the Shorts'
    defaults unless asked otherwise (the first act at 0 s, one thing
    arriving at a time, a thing landing on its word or just after, a thing
    to be read standing at least as long as its line is spoken, and `end` a
    marker on the last word's end plus 0.5 s); and, asked to pace a movie to
    its narration, to do it in one pass, check it, read the landings back
    with `liven words --find` and `liven trace`, and say which marker stands
    on which word. It is told what a treatment is, as the API is: a
    reference's story shot by shot, never its look, written beside the movie
    and stopped on until the user confirms it, its words then the movie's
    script with the words file left to the app, and the reference's sound
    never the movie's. It is told to run
    each `liven` command alone, by its full path, since a command chained
    after a `cd` or piped into another is refused even when its parts are
    allowed, and to name the app's styles folder with `--styles` and its
    moves folder with `--moves`. A call
    that is refused shows in the reply as one line in the caution color,
    `not allowed`, with the command and Claude Code's reason folded under
    it. Its stills go in
    the session's own pictures folder (`<tmp>/Liven/<session>/`, removed
    when the app quits), never beside the movie, and it is told to draw and
    read one before finishing whenever its change is something to be seen,
    a pose, a direction or a color. The app's environment's API keys and
    tokens are not passed to it, so it uses its own sign-in.
  - *Anthropic API*, with a key kept in the Keychain and nowhere else (the
    pane shows only whether one is set, with Save and Remove Key), and the
    same panel with its model and effort alone: a model from those the key
    may use (Claude Opus 5.5 unless another is chosen), and the effort the
    API's list says it takes (High unless another is chosen); a movie's own
    are set from the chip, as for Claude Code. The AI changes the movie through two tools, one that
    replaces a single exact stretch of the text and one that writes it whole,
    and looks at it through a third, `draw_frame`, which takes a time in
    seconds or a marker's name and answers with the frame the engine draws
    from the movie as it stands, as an image, or with `through` a strip, and
    with `guides` the points of every path over it (it is told to look at a
    path it writes that way);
    a fourth, `take_member`, takes a member of the External Cast by name as `liven take`
    does, and changes nothing in the movie file; a fifth, `list_fonts`,
    lists the fonts a text shape's `font` can name as `liven fonts` does,
    all of them or those whose name holds a word;
    a sixth, `evaluate_formula`, works one formula out against the movie
    as `liven bingo --eval` does, and a seventh, `trace_values`, gives a
    thing's values down the movie's time as `liven trace` does, and it is
    told to read a value with them as Claude Code is; neither changes the
    movie; an eighth, `read_narration`, reads the movie's narration as
    `liven words` prints it, whole or where a phrase is spoken, and it is
    told to pace to it as Claude Code is; a ninth, `write_treatment`,
    writes `<movie>.treatment.md` whole, and a tenth, `write_script`,
    writes `<movie>.script.md` whole and answers with the words the app
    then estimates from it; neither changes the movie file, and both are
    for a treatment and the movie made from it;
    a change that does not read is not saved, and the AI is told the
    engine's error to fix it. A prompt stops after 16 rounds. A request the
    model declines says so, and on models that take it the API answers
    declined requests from its recommended fallback model in the same call.

  On first use the app chooses Claude Code if it is installed and signed in,
  else the API if a key is set; with neither, the assistant says "Set up an
  AI connection to use the prompt" beside a button to the AI pane. The app
  carries this reference (`liven.md`), the engine's bundle with the carried
  style folders and the `liven` command in its resources, and both
  connections are given the reference's part on writing a movie and the
  rules of the movie's manner ("Style folders") for drawing a thing, told
  to check with the command, and told to give every shape and
  group they make an `id` that says what it is (see "Names").

## Stills and posters

```bash
./vid scene still <movie> --out a.png --at 4.5
./vid scene still <movie> --out poster.png --panel 4.5,0.62,729,520 --panel 7,0.7,726,1250
liven still <movie> --out a.png --still poster --scale 2 --no-ground
```

A still of one moment is at `--at <t>` in seconds or `--still <name>`, a name
of the movie's `[stills]`. Its size is the frame's, or one of `--scale <n>`,
`--width <px>` and `--height <px>`: the frame keeps its shape, up to 16,384
pixels a side. Shapes are drawn at the scale, not enlarged, and shadows
scale with them, so a 2× still is the 1× still with twice the pixels.
`--no-ground` leaves the ground out. These are `liven`'s; `vid scene` in
`vids` takes `--at` and `--panel`.

A `--panel` is `t,scale,from,to`: the movie as it stands at `t`, scaled about
the frame's center line, with its height `from` set at the still's height
`to`. Two panels make a before-and-after poster on one ground.

A `--strip` is `from,to[,count]`: motion as one picture. It draws `count`
moments (8 unless given, 2 to 24) evenly from `from` to `to`, both ends
included, each a time in seconds or a name of the movie's `[stills]`. Each
frame is 360 px on its longer side, over its time, in rows of up to six
for a tall or square frame and three for a wide one, with 8 px gutters on a
mid-gray sheet. It takes none of `--at`, `--still`, `--panel`, the size
options or `--no-ground`.

```bash
liven still Examples/chirp.toml --strip 0,2,8 --out /tmp/strip.png
```

`--guides` draws over a still of one moment, or over each frame of a strip,
the points of every `path` written with `d` as it stands then: each anchor
as a dot, and each control point as a smaller dot on a hairline to the
anchor it pulls. A move's `along` is drawn as a hairline, the line the thing
travels. They are drawn in one magenta that is no style's, a pixel wide at
any size, and only where they are asked for: a frame, a video and a still
without `--guides` are drawn as ever. A hidden path and one built by `op`
have no points of their own. A bezier is hard to write blind, and one look
at its handles shows what the numbers did. A text written by hand has its
pen path drawn the same way, each stroke a line with a dot where the pen
comes down and a ring where it lifts. A thing whose `frame` formula
writes its `at`, or that is simulated, has its path over the whole movie
drawn too: a hairline through where it stands at every frame, a tick
across it at each frame, and a ring where it is at that moment.
`--guides` is not for a poster's `--panel`s.

```bash
liven still <movie> --at 1 --guides --out /tmp/points.png
```

`--folio` checks a notebook's folio as it draws it and prints a line
`folio: …` for each fault of layout: text in the title block or past one of
its cells, two texts that
overlap or stand closer than 16 px side by side, two leaders that cross,
and a drawing that spills from its window (`docs/folios.md`, "Drawing
them"). It draws the still as ever and does not fail on a fault. Where
the folio draws leaders, it also picks their color from the candidates
the folio's `callout_color(k)` offers, the first that stands out from
what the leaders cross, prints it as `folio-callout: …`, and draws the
still with it handed in as the data list `callout` (rule 9).

`--cards` draws a movie's camera cards (see "Shots"), on a still and on `render`; a movie with no shots draws as ever.

## The cast seen together

`liven sheet` draws members of the built-in cast together as one picture, each on its style's ground with its name under it, so a member is judged beside the others and not alone: siblings that look alike, one idea drawn three ways across the styles, a member too small beside its neighbors. It reads the style folders of the tree its `liven` was built from (`Sources/LivenKit/Styles/`), not the bundle a build copied beside it, and says which folder it read; a `liven` whose tree is gone reads its bundle's.

```bash
swift run liven sheet --style neomod --out /tmp/neomod.png                              # every member
swift run liven sheet --style neomod --category animals --out /tmp/animals.png          # one category
swift run liven sheet --style tug,neomod horse tree crowd --out /tmp/two.png              # each in each style
swift run liven sheet --style neomod --category tech --sizes --out /tmp/tech-sizes.png  # the sizes view
swift run liven sheet --faces --style neomod --out /tmp/neomod-faces.png                # a style's face set
```

`--style` names a style, or several joined by commas, each drawn in the order given: a member's cells stand side by side, one a style, so one idea is seen in each. Members are named after the options, or `--category <word>` draws every member whose `category` is that word, or, with neither, every member the styles' casts hold, by category in the Cast panel's order and by name within one. A name a style's cast lacks, or a category no member has, is refused. Each member is drawn as one sprite `--size` px tall (160 unless given), at that size wherever it fits its cell, so the members keep their sizes beside one another. `--columns <n>` sets how many members stand across. A member that cannot be drawn is named on the sheet and in what the command prints, and the command exits 1.

`--faces` draws one style's face set ("A person's face") in the place of the cast: a column a member, the people `adult`, `kid`, `elder`, `lady` and the emoji `face` unless members are named,; a row for each state of each part, set over the neutral face; then a row for each expression. Each cell is the member's head drawn large, so a state is judged on every head that wears it. It takes one `--style` and none of `--category`, `--size`, `--sizes` and `--columns`.

`--sizes` asks what each member's smaller forms ("A cast member's sizes", above) are for. Each member is drawn four times: its full form as a sprite 48 px tall beside its small form at 48, and its small form at 24 beside its mark at 24. Each cell draws the form it is headed with, whatever the height would choose, with the lines and the shed shapes of a sprite of that height; it is drawn at 2×, the pixels of a Retina screen, and each pixel enlarged whole with no smoothing, so the sheet shows what a screen would. A form the member does not have is left plainly empty.

## A member's surfaces as numbers

`liven measure` reads a member's surfaces as they would be drawn and prints their faults as numbers, painting nothing. It is a check to run before a surface is drawn: a table that shows a new fault says where to look, and a sweep narrows a number before anyone looks. The picture stays the judge. The table says where something is wrong; it never says that something looks right, and whether a forehead reads as a forehead is not a number here.

```bash
swift run liven measure skin.measure.toml                      # what a measure file names, a row a setting
swift run liven measure props/mask.toml --surface skin --over bone --over muscle --from 0,0,1
swift run liven measure skin.measure.toml --sweep brow=0.02..0.1/5
swift run liven measure skin.measure.toml --with plain:brow=0.04 --with heavy:brow=0.1,fore_round=2.2
```

It loads the member as `liven check` does, makes each surface at the step it is drawn at, carried by its bones, its carriers and its press as the painter carries it (`Scene.surfaceReading(at:)`), and measures one of them, the one `surface` names by its whole name or its shape's `id`. Each fault is given where an author can act on it: the surface, its address (`along` a share, round in degrees), for a mesh of rings in space its ring and its place round as its member's `surface` function counts them, and its point in the member's own space, in px and, with `mm`, in mm. At most five places are given a measure (twelve of what shows through), no two within 8 member px; `places` says how many, and `except`, a list of spheres in the member's own space, each `{ at = [x, y, z], radius = r }` in px, leaves every place inside one out of the lists and the counts alike, so a baseline of places that are no fault, written down once, leaves a measure's counts to the faults (`PlaceRule`).

- **Folds.** The edges between two of its triangles whose faces turn past `angle`, and the places where it crosses itself. Corners at one place are joined first, so a seam of the grid is no edge.
- **Clearance**, where `over` names the surfaces under it: each vertex's signed distance to the nearest of them, negative where one stands through it. The least, how many vertices stand under `floor`, and the worst places.
- **Shows through**, where `over` names the surfaces under it and `from` the ways it is seen from: the vertices of the surfaces under it that a view sees with the measured surface behind them, within `depth` member px (30 by default) of it, counted by surface, with how far in front the farthest stands and the worst places (`ShowsThrough`). It is clearance as the picture has it: it reads no normal, so an open border or a back face of the bone cannot turn its sign.
- **Tones**, for a toned mesh. A mesh with `finish = "lit"` has none: the table says it is lit, its `[map]` is not read, and an `also` that names one is refused. Folds, crossings, clearance, sight and seams are read on it as on any surface. For a toned mesh: each vertex's tone under `light` by the painter's own rule (`SurfaceTone` in `LivenEngine`, held equal to the fragment shader by `SurfaceToneTests`), the islands of one tone smaller than `area`, and each tone edge's stray from a least-squares quadratic fitted over `window` px of it, a closed edge read all the way round. Beside the worst places, each run of edge with at least `window` of it seen is listed by its mean stray, roughest first, with its worst stray and its length, and the whole band's mean stray, each run counting by its length, is a column of the table: a band with ten tongues reads rougher by its mean than one with one tongue of the same size, which the worst stray cannot tell apart. `also` names more toned surfaces, a name or a list, whose tones are read with the measured surface's under the same light and from the same ways, each reported and each with its islands and mean stray in the table, for a band of shade that lies across two surfaces, as the shade under a brow lies across the brow's skin and the eye's.
- **Seams**, where `seam` names the surfaces it meets: along each one's open border within `reach` of the other, the widest gap and the sharpest turn between their normals.
- **A tone map**, where `[map]` asks for one: the band from one way over a box in the member's own space, read from the view and not from one mesh, so it reads a band that lies across two skins at once (`ToneMap`, `SurfaceToneMap.swift`). Rays toward the viewer through every surface but art meet the nearest, and each is toned by the painter's rule from the normal blended across the triangle it met. It prints as a picture in characters, a digit the tone of the measured surface or an `also` surface, `+` the shine, `#` any other surface and a blank none, which is the picture's crop as text: read in a glance and diffed between two runs. From rays `step` apart it reads each tone edge inside the box, its length, its mean and its largest stray from a smooth curve over `window`, and its tongues, the stretches of edge straying more than `tongue` from that curve, two less than half a window apart counting as one; and the islands under `area`. The band's mean stray, each edge counting by its length, its tongues and its islands are columns of the table, so a sweep ranks bands. `step` (member px, 1 by default) and `tongue` (member px, 1.5 by default) were settled on the fixture band `Tests/LivenKitTests/Fixtures/measure/band.measure.toml`, a tube's band drawn clean and ragged by a param: at a `tongue` of 1.5 the ragged band's count held from a step of 0.5 to 2 and the clean band read no tongue and no mean stray at any step. The map's islands are not stable across steps; read them beside the edges, never rank by them alone.

A measure file, `<name>.measure.toml`, writes down what is measured once, so the check is one command and the same every time. It is read strictly, and a key it does not know or a value of the wrong kind is refused with the file and the key named.

```toml
member = "props/mask.toml"         # relative to this file
surface = "skin"
over = ["bone", "muscle-r", "muscle-l"]
seam = ["lid-r", "lid-l"]
from = [[0, 0, 1], [0.64, 0, 0.77], [1, 0, 0]]   # the front, three-quarter and profile
mm = 1.11                          # member px a mm
light = [-0.3, 0.85, 0.55]

[with]                             # given in every setting
covered = 1

[[setting]]
name = "plain"

[[setting]]
name = "heavy"
with = { brow = 0.1, fore_round = 2.2 }
```

Its keys: `member` and `surface`, required; `over`, `also` and `seam`, a name or a list; `floor` (member px, 0 by default), `angle` (degrees, 120 by default), `area` (member px², 200 by default), `window` (member px, 24 by default), `depth` (member px, 30 by default, beside `over` and `from`), `reach` (member px, 8 by default), `places` and `except`, `light` (the way toward it in the world, the surface's own by default), `mm`, `at` (seconds, 0 by default) and `size` (the height in px the member is drawn at); `from`; `sweep`; `[map]`; `[with]`; and `[[setting]]` tables of `name` and `with`, in the order the table prints them. Each key but `member` has a flag of the same name, which stands in for the file's value, and `--with <setting>:<name>=<value>,…` names settings that replace the file's while a plain `--with <name>=<value>` gives a param to every setting. One setting with no name prints its measures; named settings print a table, a row a setting, and then each setting's places under its name. `--sweep <param>=<from>..<to>/<count>` loads every setting at each of `count` values, a row a value, and leaves the choosing to the reader. Settings, a sweep and `--size` are for a cast member's file; a movie writes its own params. `--except` is written `<x>,<y>,<z>,<radius>`, once a sphere. `--grid <rings a..b> <round c..d>` prints, after the measures, the measured surface's vertices in that block of a mesh of rings in space, a line a ring and place round with its point in the member's own px and, with `mm`, in mm, which is how a quest reads its grid without dumping it through a hidden text. It lists the vertices at the written rings and places alone; `--every` lists every vertex the surface is drawn with inside the block, those between the written places too, each at its own fractional ring and place printed to four places, which is how the stretches between rings are read where a mesh is drawn finer than written. `liven measure --help` prints the command's own usage.

A tone map is a table of its own:

```toml
[map]
from = [0.64, 0, 0.77]                  # one way toward the viewer, the member's own space
box = [[-20, -35, 0], [95, 40, 140]]    # two corners in the member's own space
step = 1                                # member px between the rays its numbers are read from
tongue = 1.5                            # member px a stretch of edge strays to be a tongue
columns = 72                            # characters across its picture, 64 by default
```

**`from` is what makes the table about the picture.** A member's surfaces have parts no view shows: an edge tucked into the bone, a strip that closes a sheet through the head, the back of a fold under the skin. Measured whole, those parts fill the table on a round the eye passes. `from` gives the ways toward the viewer, in the member's own space (x right, y up, z toward the viewer; a member turned `turn = [0, -40, 0]` is seen from `[0.64, 0, 0.77]`), and every measure then counts only what is seen from one of them (`SurfaceSight`): a vertex is seen where a ray from it toward the viewer leaves every surface drawn, art aside, behind it, whichever way the vertex faces, and for clearance a vertex counts where it or the nearest point of the surface under it is seen, so bone standing through the skin is counted and skin buried in the bone is not. Give the views the picture is seen from.

How long it takes is mostly the reading: a member of some hundred meshes took 8 to 10 s for one setting, `from` included, about half of it making the surfaces. Settings load at once, each on a thread of its own with its share of the performance cores, and are measured across the cores: its five settings took about 16 s in one run, where in turn four took 30.

### What the measures can and cannot tell

The measures were calibrated on the kept rounds of a skin laid over a head's bone and muscles, work since taken out of the tree: each round's member measured at one setting and three views, beside the verdict its picture was given.

- **Crossings tell a fold.** With `from`, a skin the eye passed from the judge's views crosses itself nowhere, and each round the eye failed for a fold, a back face or bone through crosses itself hundreds of times (340, 427, 2,017). Where the count is not zero, the places say where. It also counts a pleat too fine to show at the judge's size, which the eye passed and a later round found: read a count above zero as a fold to look for, not as a failed picture.
- **The sharpest edge near 180° is a sheet doubled back.** Rounds with a fold read 176° to 180°; clean rounds read no more than about 160°. At the default 120° the count of such edges parts the pleated rounds (103 to 274) from the clean ones (10 to 31), though a sheet pushed into a fold by bone under it may show in the sharpest edge and the crossings alone, and the places found the crease along one column of the grid that took seven drawn rounds to find. At 60° the count is the grid's ordinary turns and tells nothing.
- **Clearance at a floor of 0 tells bone through skin.** Every round has a baseline of places under 0 where an edge is tucked into the bone on purpose; they stand at the same addresses every round, so read the places, not the least. Over that baseline a speck the eye saw reads as a place 0.4 to 0.5 mm through, and it is gone in the round that mended it; bone through skin across a forehead reads as a thousand vertices, 17 mm through at its middle. A floor above 0 counts skin that is merely close and tells less.
- **Signed clearance misleads over a bone with open edges; read shows through there.** The sign is read off the normal of the nearest triangle of the surface under it, and a bone's cut edges and the hole between its ridges turn that normal: on those rounds the clearance read 17 mm under at the forehead's midline where the picture showed skin. Shows through asks the picture's question instead, whether a view sees bone with the skin behind it, and it tracked the picture on every round it was read. Its count is of vertices, so it grows with how finely the bone is cut; compare it between rounds of one member, and keep `depth` short of the bone's own thickness so the far side of a thin bone is not counted.
- **Tone islands tell a blotch on the surface measured, and only there.** At 200 px² the round with a blotch of shade read 19 islands beside 13 to 15 for the rounds after it was mended. A round failed for a blotchy band read like its neighbors on the brow's skin; the diagnosis beside it found most of that band's shade on the eye's skin, which the brow's measure does not read. Measure each skin a fault may lie on.
- **The tone map ranks bands; it passes none.** On those rounds, each read with the brow's skin and both eyes' skins (`also`), from the front and from the three-quarter view over the near brow, the map's mean stray and tongues ordered the rounds as the eye did: q97's blotch 0.54 px and 8 tongues from the front, 0.43 px and 7 from three-quarters; q103's band, with its flick and notch, 0.38 px and 6, 0.32 px and 4; q110's, wavy and angular, 0.34 px and 1, 0.29 px and 0. The wider softening the eye found barely different read barely different, 0.35 px and 1, 0.27 px and 1. The same rounds' mean stray on the brow's skin alone read the other way, 0.38, 0.42 and 0.52 px from q97 to q110, since most of the band lies on the eyes' skin, which shows why the map is read from the view. No kept round had a band the eye passed, so there is no threshold: compare rounds of one member by their map, and let the picture pass the one worth keeping.
- **A tone edge's stray, the seams' gaps and turns, and the count of folds at 60° did not part the rounds** the eye passed from those it failed, and are printed to say where to look, not to pass or fail a round.
- **Nothing here tells a likeness**, a lit wedge whose cause is the light's angle rather than a lump, or whether a structural idea is right. Those were about one round in five, and the picture is the only judge of them.

## Spikes

A spike asks one question about how something should look, and answers it by drawing it in rounds and looking. Each is a folder `spikes/<name>/` holding `spike.toml`, which states the spike, its `notes.md`, its movies at the folder's top level, and `props/` and `styles/` where it needs its own. `spikes/README.md` holds the rules, and the `/spike` skill (`.claude/skills/spike/`) is the procedure.

```bash
swift run liven spike --list                 # every spike: name, state, round, question
swift run liven spike likeness               # draw the spike's current round
swift run liven spike canted-wall --round    # start the next round and draw it
swift run liven spike landing --spikes /tmp/spikes  # a spike in another spikes folder
```

`spike.toml` says five things and nothing else: `question`, the one question in a sentence; `opened`, the day it opened, written `"YYYY-MM-DD"`; `state`, `"open"` or `"closed"`; `round`, the round being drawn, from 1; and `findings`, where its findings went, which a closed spike must say. A file missing a key, holding one it does not know, or giving one a value of the wrong kind is refused with the file and the key named; `--list` shows such a spike as refused and exits 1.

`liven spike <name>` draws every movie of the spike into `out/r<n>/`, `n` its round: a sheet per movie, `<movie>.png`, of its named stills (`[stills]`) where it has them and otherwise eight frames across its length, each labeled, and `index.png`, every movie of the round on one sheet under the spike's name, round and question, which is the picture a round is judged by. Each movie is read leniently with the cards on, and reads the spike's own `styles/` and `props/` before the carried ones. A movie that fails to load is named with why and drawn on the index as a box; the rest are drawn, and the command exits 1. Drawing again replaces the round's folder whole. `--round` writes `round` one higher into `spike.toml`, touching nothing else in the file, and draws the new round, leaving the last round's pictures where they are; a closed spike draws no more rounds. A spike with no movie says there is nothing to draw and writes nothing. Two movies of one name, or one named `index`, are refused before anything is written. The command reads the carried styles from the tree its `liven` was built from, as `liven sheet` does, and says which folder it read. The pictures are never tracked, and nothing in the tree reads a spike.

## Shoots

A shoot drives a real app, the *subject*, through a few moments a movie is timed by, and keeps where its interface stood while it did. A movie's `crop` and `tuck` name those places as bindings, so a graphic lands on the app's own controls rather than on rects measured by hand. The words: the **subject** is the app, launched by Liven and spoken to over a socket; the **shoot file** says what to launch, how big its window is, what to measure and what to do when; an **anchor** is a named rect of the subject's window; and the **shoot bundle** is the folder a shoot leaves, holding `shoot.json`. The bundle holds the pictures too: Liven's agent films the subject's window through perform ("The agent and its grants", below), and the frames sit in the bundle beside the record that says when each was taken.

```bash
liven shoot check overture.shoot.toml          # read and check it; launches nothing
liven shoot run overture.shoot.toml            # conduct it; writes overture-shoot/
liven shoot run overture.shoot.toml --out /tmp/take
liven still overture.liven --at 2 --out f.png --bind overture-shoot --shoot-view 0,0,1280,828
```

### The shoot file

A shoot file's name ends `.shoot.toml`; it is never read as a movie.

```toml
# overture.shoot.toml
movie = "overture.liven"        # optional: the movie whose [beats] a time may name
from = 0                        # optional: the movie time perform starts at, seconds or a beat (needs `movie`)
end = "out"                     # optional: when perform ends, seconds or a beat; default the last act's time
pictures = false                # optional: keep no pictures; or a [pictures] table, below; default frames of the app
background = false              # optional: true promises the shoot needs no front of the screen

[subject]
app = "dev.liven.fake"          # a bundle id or a path to a .app; or `command`, exactly one of the two
# command = ["../build/fake-subject", "--flag"]
args = []                       # optional
env = { LIVEN_FAKE_SOCKET = "{socket}" }
size = [1280, 800]              # the window's content size in points
launch_timeout = 60             # optional, seconds
settle_timeout = 30             # optional, seconds

[setup]                         # optional
command = ["./stage"]           # run with LIVEN_SHOOT_SOCKET set, in the shoot file's folder
timeout = 300                   # optional, seconds
pass = ["TUG_REPO"]             # optional: TUG… variables of the caller's it is given all the same

[anchors]                       # optional: name = the subject's anchor string
strip = "css:.strip"
"bars.0" = "css:.bar"

[pictures]                      # optional: how perform is filmed; every key optional
filter = "application"          # "application", every window of the app inside its main window's frame, or "window"
movie = "prores"                # also write a movie of the frames: "prores", "h264" or "hevc"; default frames alone
fps = 30                        # the movie's frames a second
cursor = false                  # the cursor in the picture
shadow = false                  # a lone window's shadow in the picture

[[act]]                         # any number
at = "snap+0.25"                # seconds, a beat, or a beat with a signed offset
kind = "key"                    # the verb defaults to "act"; its fields stand beside it
key = "k"
modifiers = ["cmd"]
mark = "palette"                # optional: record a mark at this act's `sent`

[[act]]
at = 4.5
verb = "fake.echo"              # a core verb (not hello or quit) or <app>.<verb>
word = "hi"

[[act]]
at = "land"
mark = "land"                   # only `at` and `mark`: sends nothing, records a mark at `at`
```

The subject is told where to listen through its environment: `{socket}` in an `env` value is the socket's path, which some value must name, `{id}` is the shoot's id and `{home}` the user's home folder. Unknown keys are refused at every level, but an `[[act]]`'s keys other than `at`, `verb` and `mark` are its verb's fields, passed through. `size` is two positive numbers. A time is a number of seconds at or past 0, a beat of the movie, or a beat with `+<n>` or `-<n>`; a beat needs `movie`, which is read for its `[beats]` alone. Every time is a movie time, and perform's own clock starts at `from`, so an act before `from` is refused, and so is an `end` before the last act, which perform would end before it sent. An `act` names its `kind`: `key`, `type`, `click`, `drag` or `menu`, and its fields are checked against the kind as the subject protocol gives them (`key = "k"` with `modifiers = ["cmd"]`, never `keys = "cmd+k"`), a field the kind does not take refused; a field named `id` or `method` is refused on any act, since those are the request's own. A shoot with `background = true` is refused at launch unless its subject's `hello` declares `background`, and refused when it is read for a system subject, which holds the front of the screen. A `command`'s program must exist and be runnable; anchor strings are not empty; anchor and mark names are each given once.

### The four phases

A shoot runs in four phases, and a failure names the one it stopped in.

1. **launch**: make the socket folder, launch the subject, connect within `launch_timeout`, and ask `hello`. A subject that speaks a protocol other than 1, or lacks an `<app>.<verb>` an act needs, is refused.
2. **stage**: `window.setContentSize` to `size`, then run the setup program if there is one, then `wait` for `settled` within `settle_timeout`.
3. **measure**: `locate` each anchor in name order, then `window.get` once, which is the window the bundle records.
4. **perform**: start the clock, send each act at its time in order, and wait until `end`.

After perform, and after any failure once the subject is launched, the subject is told to `quit` and given 10 s to exit before it is ended, and the socket folder is removed, on every way out, a failure in launch or stage included. A cancel is honoured before each call to the subject, so it ends whichever phase it lands in, not only perform. Each call to the subject waits for its answer for as long as the call asks (a `wait`'s `timeoutMs`, or the `timeoutMs` field of any verb) plus 5 s, and 30 s for a call that names none; a `connect` stops retrying as soon as a launched `command` has exited. An interrupt (`SIGINT`, `SIGTERM` or `SIGHUP`, as when the terminal or the session running the command goes) ends the wait in hand, quits the subject the same way, writes no bundle and exits 130. A shoot that films is conducted by Liven's agent, not by the command, since macOS charges a recording to whatever runs the recorder: the command checks the file, finds or opens the agent, refuses before launching anything where the agent lacks Screen Recording, and hands it the file and its movie's beats. The agent runs the four phases, starts filming after measure on the window at its final size, which `window.get` names, and writes the bundle; an interrupt of the command tells the agent to stop, and a command that goes away without a word, its connection closing, cancels the shoot all the same. The agent starts no process of its own: a process it started would have it as its responsible process and could record the screen and drive other apps under its grants. So the setup program and a `command` subject are started by the command, which the agent asks over its connection (`shoot.wait` hands it what to start; `shoot.spawned` and `shoot.exited` say back what came of it), and they write to the command's stderr; an app is opened through LaunchServices, which makes it its own responsible process. A shoot with `pictures = false` films nothing and is conducted by the command itself, with no agent and no grant, unless its subject is a system subject ("Shooting any app", below), which only the agent can drive. Each shoot's sockets live in `/tmp/liven-<uid>-<first 8 of its id>/`, owner-only: `subject.sock`, where the subject listens, and `shoot.sock`, where Liven listens for the setup program.

### The setup program

A shoot that has to put the app in a state first, open a document or sign in, names a `[setup]` program. It runs in the shoot file's folder with `LIVEN_SHOOT_SOCKET` set, and speaks the same wire to Liven, which forwards to the subject over its one connection: every core verb but `quit` (`hello` is answered from the one Liven already has) and every `<app>.<verb>` the subject offers. Two methods are Liven's own: `anchor`, with a `name` and a `rect` in window points, which the bundle records as measured `by: "setup"`, and `note`, with a `name` and any JSON `value`, which goes into the bundle's `notes` as written. Each is answered `{}`; a name may be given once, and an anchor named both by the program and in `[anchors]` fails measure. A program that exits non-zero, is ended by a signal or runs past its `timeout` fails stage. A call it forwards waits as a call of Liven's own does, its `timeoutMs` plus 5 s, but never past what is left of the program's `timeout`, and one made after that is answered that the time has run out.

Neither the program nor the subject inherits the caller's environment whole. A subject app, and a `command` subject, is given only what an app needs, `PATH`, `HOME`, `USER`, `LOGNAME`, `SHELL`, `TMPDIR`, `LANG` and `LC_*`, with the shoot's `env` over them. The setup program is given the caller's environment less every variable whose name starts `TUG`, which would point the tools it runs at the caller's own Tug instance, its ledgers and its session; the names `[setup]` `pass` lists are put back, each a `TUG…` name, and `LIVEN_SHOOT_SOCKET` is set over them.

### The bundle

`liven shoot run` writes the bundle to `<stem>-shoot/` beside the shoot file, or to `--out`, whole or not at all: it is written into `<folder>.partial`, the frames filmed into `<folder>.recording` are moved in as `frames/` with the movie beside them, and the whole is moved into place. A shoot replaces only a bundle of its own: an `--out` that names anything else, a folder without a `shoot.json` or a file, is refused before anything is launched, and a bundle it replaces is moved aside to `<folder>.replaced` first and put back if the new one cannot be moved in. Its `shoot.json`:

```json
{
  "shoot": 1,
  "id": "4f1c…",
  "started": "2026-12-08T17:03:11Z",
  "subject": {"protocol": 1, "name": "Fake", "bundle_id": "dev.liven.fake", "version": "1", "capabilities": ["background"], "verbs": ["fake.echo"]},
  "window": {"content": [1280, 800], "frame": [100, 80, 1280, 828], "scale": 2, "windows": [4127]},
  "anchors": {"strip": {"rect": [12, 40, 300, 24], "by": "locate", "anchor": "css:.strip"},
              "rail": {"rect": [0, 28, 48, 800], "by": "setup"}},
  "marks": {"palette": 1.502, "land": 6.0},
  "acts": [{"at": 1.5, "time": "snap+0.25", "verb": "act", "mark": "palette", "fields": {"kind": "key", "key": "k", "modifiers": ["cmd"]},
            "sent": 1.502, "answered": 1.531, "value": {"deliveredAt": 1796748046129.2, "uptimeMs": 140869950.6}}],
  "notes": {"view": {"x": 1}},
  "length": 6.0,
  "movie": {"file": "overture.liven", "from": 0},
  "pictures": {"folder": "frames", "frames": [{"file": "frame-00000.png", "time": 0.017}, …], "origin": [0, 0], "scale": 2,
               "filter": "application", "rate": 60, "start": -0.33, "length": 0.94, "dropped": 0, "contentScale": 1,
               "content": {"x": 0, "y": 0, "w": 1280, "h": 832},
               "events": [{"time": 0, "kind": "started", "width": 2560, "height": 1664}], "movie": null}
}
```

The bundle keeps its own shapes whatever the subject answered: `subject` and `window` as above, rects as `[x, y, w, h]`. Every time is seconds from perform's start: an act's `at` is when it was due, `sent` when it went and `answered` when its answer came, and an act that records a mark names it as `mark`, so a mark is found by its act's name and not by its place in the list. Acts and frames are timed on one clock, the host's uptime clock that ScreenCaptureKit stamps each frame by, so an act's `sent` and a frame's `time` compare directly. `length` is perform's length, and `movie` is `null` for a shoot that names none. `pictures` is `null` for a shoot with `pictures = false`, and otherwise says what was filmed: each frame's file in `folder` and its time in perform seconds, a frame before 0 showing the window as perform began; `origin`, where the window's top-left stands in the frame's pixels, which a crop is shifted by; `scale`, pixels a point; `start` and `length`, the recording's own start and length; the frames `dropped`; and `events`, the stream's starts and stops with their times. A frame is written only when the window changed, so the times are uneven; `movie` names the movie, at `fps`, each of whose frames shows the latest picture at or before its time. On success the command prints one line, `{"acts", "anchors", "bundle", "late", "length", "marks", "notes"}`, with `frames` and any `movie` for a shoot that filmed, `late` the most any act was sent past its time; on failure, `liven: shoot: <phase>: <reason>` and exit 1. `liven shoot check` prints one line a scheduled act to stderr and `{"acts", "anchors", "length", "marks", "setup"}` to stdout, and each problem as `liven: <file>: <where>: <what>`, exiting 1.

### Bindings from a bundle

`--bind <bundle>` reads `shoot.json` as a movie's bindings; any version but 1 is refused. With `s` the pictures' own `scale` where the bundle holds pictures and else the window's, `fw` and `fh` the size of its `frame`, and each anchor `[x, y, w, h]` in window points:

- each anchor is a crop, `[x·s, y·s, w·s, h·s]` in captured pixels, shifted by `pictures.origin` once a bundle holds pictures, and `point` is `s`;
- a `crop` shape at movie time `t` cuts from the frame of `pictures.frames` in `pictures.folder` latest at or before `t`, perform's own seconds;
- `--shoot-view vx,vy,vw,vh` says where the window's frame is drawn in the movie's frame, in frame pixels, and each anchor is a cell there, `[vx + x·vw/fw, vy + y·vh/fh, w·vw/fw, h·vh/fh]`, each axis scaled on its own; with no view there are no cells.

`--shoot-view` is refused without a bundle. A program that names its own views of the window, as `vids` does, works its view out as a rect first and hands that in.

### Shooting Tug

Tug's debug app-test build answers the subject protocol on its harness socket, under the launch contract of Tug's `tuglaws/subject-door.md`: its own instance, named `apptest-shoot-<id>`, with every ledger inside that instance's folder, which `quit` reclaims. `Tests/LivenShootTests/Fixtures/tug.shoot.toml` is that contract as a shoot file:

```toml
[subject]
app = "dev.tugapp.app.apptest"     # or the .app's path, where several builds stand
args = ["-ApplePersistenceIgnoreState", "YES"]
size = [1280, 800]

[subject.env]
TUGAPP_TEST_SOCKET = "{socket}"
TUG_INSTANCE_ID = "apptest-shoot-{id}"
TUGAPP_NATIVE_EVENT_MODE = "pid"
TUGAPP_HARNESS_VISIBLE = "1"
TUGAPP_CLIP_MODE = "1"
TUG_CHANGES_DB = "{home}/Library/Application Support/Tug/instances/apptest-shoot-{id}/changes.db"
# … and TUG_PROMPT_HISTORY_DB, TUG_SESSIONS_DB, TUG_SESSION_INDEX_DB, TUG_SEMANTIC_DB, TUG_REPORT_GAPS_DB the same way

[anchors]
body = "css:body"

[[act]]
at = 0.5
kind = "key"
key = "Escape"
```

Build the bundle with `just app-test-build` in a Tug checkout, and shoot it while that checkout stands: the bundle starts its server from the tree it was built in, and one built in a worktree since removed never comes up, `hello` answering `NotReady`. A setup program stages the deck with `tug.seedDeck` and the rest of Tug's `tug.` verbs, which `hello` lists.

### Shooting any app

An app that knows nothing of Liven is shot through a *system subject*: `adapter = "system"` in `[subject]`, and Liven speaks the protocol for it through macOS's Accessibility and synthesized events, with nothing asked of the app. The same shoot file's shape serves it, the same four phases run and the same bundle is written, so a movie binds to it as it binds to a cooperating app. Only Liven's agent holds the Accessibility grant a system subject needs (`liven grants --request`), so every system shoot is handed to the agent, filmed or not, and is refused before launch where the grant is not held.

```toml
# note.shoot.toml
movie = "beats.liven"
end = 5.6

[subject]
adapter = "system"
app = "com.apple.TextEdit"      # a bundle id or a path to a .app, opened through LaunchServices
documents = ["note.rtf"]        # optional: files it opens, relative to the shoot file
size = [640, 420]
# running = true                # drive the one instance already running, by bundle id: not launched, not quit

[anchors.text]                  # an anchor is an Accessibility query, a table
role = "textArea"               # the element's role: `textArea` is read as `AXTextArea`
path = [{ role = "scrollArea" }]  # optional: the steps from the window down to it

[anchors.bold]
role = "checkBox"
description = "bold"            # at most one each of `title`, `description`, `identifier` and `value`

[[act]]
at = "bold"
kind = "press"                  # by the element's Accessibility action
anchor = "bold"

[[act]]
at = "menu"
kind = "menu"
path = ["Format", "Font", "Italic"]

[[act]]
at = "type"
kind = "type"                   # a synthesized key a character
text = "Typed at a beat."

[[act]]
at = "type+1"
verb = "wait"
condition = "quiet"
```

**The subject.** `app` names it by bundle id or path, `command` is refused, and `documents` are the files LaunchServices hands it as it launches. Liven launches an instance of its own and waits within `launch_timeout` for it to show a window; with `running = true` it drives the one instance of the bundle id already running instead, where it stands, which the command says on stderr before it does, and leaves running after. `args` and `env` are passed at launch, and `-ApplePersistenceIgnoreState YES` is added to `args` unless they already name it, so an app that restores its windows starts with none; there is no socket, so no value need name `{socket}`. The subject's window is its main window, else its focused one, else its first; `window.setContentSize` sets its frame through Accessibility as the size plus AppKit's standard title bar, 28 pt, since Accessibility does not say where an app's content starts. `hello` answers with the app's name, bundle id, version and pid, the capabilities `window`, `locate` and `settled`, the core verbs as its `verbs` and none of its own, and never `background`, so `background = true` is refused for it, and an act's `verb` may be a core verb alone. `quit` presses the app's own Quit, the menu item whose key is ⌘Q, as a person choosing Quit would; an app with none is ended.

**Anchors.** Each anchor is a table, a query of steps, its own last and its `path` above it: each step a `role`, written as Accessibility names it (`AXButton`) or with the prefix left off (`button`), and any of `title`, `description`, `identifier` and `value`, each matched whole. A control with no title of its own, a toolbar's checkbox, is usually named by its `description`, the words a screen reader says. Each step is found depth first, in the order the app lists its children, beneath what the step before it found, the first beneath the window, and the anchor's rect is the last one's frame in window points, the space a cooperating subject answers in. `locate` gives an anchor up to 5 s to appear, since a web view builds its Accessibility tree only once a client first asks, and with each try it sets `AXManualAccessibility` on the app, which Chromium, and so every Electron app, waits for before it shows its web content.

**Acts.** Actions come before events. `press` performs the anchor's Accessibility press, or clicks its middle where it has none; `set` sets its value to the act's `value`, text, a number or true or false; `menu` picks the item its `path` of titles names, from the menu bar down, by the item's own action, a title matching by its words before a tab where an app writes its key equivalent into the title. None of the three moves the pointer or needs the subject frontmost. What has no action is a synthesized event: `key` (`key` and `modifiers`, as for a cooperating subject), `type` (`text`, a key a character, `delayMs` apart, 30 by default), `click` (an `anchor`, at its middle, or `x` and `y` in window points; `button` and `clickCount`) and `drag` (`from` and `to`, `steps` and `stepDelayMs`). A `press` of an anchor with no press action is a click, and is checked as one. A click's point and a drag's two points are checked twice: when the file is read, each must lie inside the window, `size` plus the 28 pt title bar; and when the event is sent, the window under the point on screen must be the subject's, or the shoot stops rather than click another app's window lying over it. A shoot types what its file says and nothing else: no pasteboard, no keychain, no environment. While another app holds Secure Event Input, as a password field does, macOS hands synthesized keys to no one and a `key` or `type` act is lost without an error; a system shoot is for a Mac at which no password is being typed. `wait` takes a `condition`: `settled`, the window's frame still for 0.5 s; `quiet`, its elements' roles, titles, values and frames unchanged for `quietMs`, 500 by default; and `exists` and `gone`, an `anchor` found or not found; each within `timeoutMs`.

**The front of the screen.** Synthesized events go to the frontmost app, so a system shoot holds the screen while it performs: before perform the subject is brought to the front, within 3 s or the shoot fails, and before every synthesized event the adapter sees that it still is; an act that finds another app frontmost stops the shoot, `perform: TextEdit is no longer frontmost (Finder is): …`, rather than send keys or clicks elsewhere. Do not use the Mac while a system shoot performs. **Escape**, pressed by a person at any time during perform, stops the shoot, `perform: stopped by the stop key (Escape)`, and releases any key or button held; the shoot's own events carry a mark the key passes over, so an Escape the shoot types does not stop it. The key is read for perform alone, through an event tap that listens only, which macOS allows on the agent's Accessibility grant, and is armed before the first event is sent or the shoot is refused. Secure Event Input hides the key from the tap as it hides every key, so while another app holds it Escape stops nothing.

**What it cannot reach.** A system subject sees only what an app shows Accessibility, and these were met on 2026-12-08:

- TextEdit, an AppKit document app: everything a shoot asked for. Its scroll area starts 4 pt lower than the content size counts.
- Typora, a WebKit web view: its paragraphs, by `textArea` and `value`, a few tenths of a second after its window shows. Its web area has no press action, so a press of it is a click.
- VS Code, Electron: its editor's text area locates, but as the hidden input at the caret, one point wide, not the editor as drawn; an anchor on the drawn editor is another element or a point in the window.
- Sublime Text, drawn by the app itself: only the title bar's controls and texts. Its editor, tabs and sidebar have no elements, so a shoot of it clicks at window points and acts by keys and menus.

An app carries its own state into a shoot. Typora saved what the shoot typed into the document it opened, and Sublime Text reopened its last session, unsaved text included, so a shoot's documents should be copies made for it and an app that restores its windows may not start as the file expects. macOS draws its capture control, a button in the title bar of the frontmost window, while the agent films, and it is in the frames.

### The agent and its grants

Recording another app's window takes macOS's Screen Recording grant, and macOS charges a grant to the process responsible for the one asking: for a command run from a terminal or a Tug session, that terminal or Tug, never Liven. So the command never asks. Liven.app carries an agent, a windowless app with one bundle id, `com.kocienda.liven.agent`, for every build, and the command opens it through LaunchServices, which makes it its own responsible process, and asks it. It runs from `~/Library/Application Support/Liven/Agent/LivenAgent.app`, outside any app, since macOS charges a request from an app nested in another to the outer one; a build installs it there and registers it, and `liven grants` installs it again whenever the one Liven.app carries differs. It answers on `/tmp/liven-<uid>-agent/agent.sock`, an owner-only folder and socket that answers only its owner, and of its owner's processes only one signed by the agent's own Developer ID team: the socket's audit token names the caller, and the caller's code is checked against `anchor apple generic and certificate leaf[subject.OU] = "<team>"`, a caller that fails being answered `NotAdmitted` and closed. So the `liven` Liven.app carries is admitted and a `swift build` of it, signed ad hoc, is not; an agent that is itself signed ad hoc has no team to check and admits any caller of its owner's. It takes one client at a time, says in `hello` whether a shoot is running (`busy`), and ends after five minutes with nothing to do, a shoot running counting as something; a client that goes cancels its shoot, and an outcome no one collects is dropped rather than keeping the agent busy. `SIGINT`, `SIGTERM` and `SIGHUP` end it as `quit` does, after stopping a running shoot and waiting up to 20 s for it to quit its subject. `liven grants`, and the install that reaches for a new agent, never quit one in the middle of a shoot: they refuse, and say so.

```bash
liven grants                   # Screen Recording and Accessibility as the agent holds them
liven grants --request         # ask macOS for what it lacks and open its pane of System Settings
liven grants --open accessibility
liven grants --json
```

The grants belong to Liven's agent, whichever app or terminal starts a shoot, and one grant serves Liven, Liven Dev and every worktree's build signed by the same identity. macOS asks for Screen Recording again about once a month: it shows the agent an alert saying it is asking to bypass the system's window picker, decided when a recording starts and never in the middle of one. Its approvals record, `~/Library/Group Containers/group.com.apple.replayd/ScreenCaptureApprovals.plist`, keeps for the agent when it last showed the alert and from when it shows it again, 30 days on, and `liven grants` reads it and says both, and in its `--json` as `screenRecordingAlert`; a record it cannot read, or that holds no entry for the agent, is passed over in silence. What the alert does to a recording that starts while it stands unanswered has not been seen, so before a shoot that runs unattended past that date, run one recording while you are at the Mac to answer it.

### The recorder

The agent films a subject with ScreenCaptureKit, and is the only part of Liven that does. One stream takes the subject's whole application by default, so its menus, popovers and sheets, each a window of its own, are in the picture, cropped to its main window's frame; with `--one-window` it takes that one window alone, for a subject that draws everything there, and `--shadow` keeps its shadow. The main window is the one whose number `window.get` gave first, or else the application's largest, and only the subject's own process's windows are looked at, by the pid its `hello` gave or the one Liven launched: a second instance of the same bundle id, a release build beside a test build, is never filmed. The application the filter takes is the main window's own `owningApplication`. A stream the system stops is started again, except when a person stopped the recording from the menu bar (`SCStreamError` -3817, `userStopped`), which fails the shoot, `perform: the recording was stopped from the menu bar`, and is never restarted. The buffer is sized from the window's frame at the display's scale, rounded up to even sides, so the window is never scaled; a window drawn smaller than its buffer, as one with its shadow can be, has the stream started again once with its buffer grown to match. The stream asks for 60 frames a second and each complete frame is kept at its own time; a stretch in which the window did not change has no frames, since the system sends none. A stream the system stops is started again on the window as it then stands, and each stop is kept with its code and its message. The cursor is left out unless asked for. A window under others is filmed as it draws itself, not as the screen shows it: a window wholly covered by another app's window, and told by AppKit it was hidden, kept sending 57 frames a second of its own content, with no gap over 33 ms, for three seconds through the application filter and fifteen through `--one-window`, so a shoot need not hold the front of the screen for its pictures.

```bash
liven shoot record --app dev.tugapp.app --seconds 10 --out /tmp/tug-take
liven shoot record --app dev.tugapp.app --seconds 10 --out /tmp/tug-take --movie prores --fps 30
```

It writes each frame as `frames/frame-NNNNN.png` and the record as `recording.json`: the frames with their times in seconds from the recording's start, its starts, stops and failures, the window's content rect and scale, and how many frames were dropped. Frames are written as PNG by several encoders at once, the Mac's performance cores but two, and a frame that arrives while every encoder is busy is dropped and counted rather than queued: a window that fills a 6K display, 5748 × 3344 pixels, kept about 49 of its 57 frames a second on an M4 Max, and the line the command prints first says what any recording kept and dropped. With `--movie`, a movie is written from the frames afterwards, through the same writer every movie of Liven's is, each of its frames at `--fps` showing the latest picture at or before its time. H.264 takes at most 4096 pixels a side and HEVC 8192, and a larger recording is refused with the format that would take it.

A shoot of Tug through its subject door (`Tests/LivenShootTests/Fixtures/tug.shoot.toml`, its app-test build, with perform held for 30 s by `end`) filmed its 1280 × 832-point window as 2560 × 1664 pixels through the application filter: 1,694 frames, between 56.0 and 57.0 a second in every 5 s stretch, gaps a median of 17 ms, 33 ms at the 95th and 50 ms at worst, none dropped and the stream never stopped, 711 MB of PNG. Tug redraws its window about that often with nothing in it changing, so the rate is Tug's and not the recorder's ceiling. The recorder of Liven's first study of this, asking 30 a second of the same window for 330 s, kept 29.3 a second with gaps of 34, 37 and 48 ms: the shoot keeps nearly twice the frames at half the median gap, its worst gap about the same. The file as written ends perform half a second in, after its one act, and films 32 frames.

### The subject protocol

This is the protocol, version 1, and all of it: an app that answers these verbs can be shot, and its author needs nothing else. It is the protocol Tug's subject door speaks, as Tug's `tuglaws/subject-door.md` states it, and Liven follows that text where the two could differ. The subject listens on the socket its environment names and takes one client, kept for the whole shoot; when that client disconnects the subject exits, as it does after `quit`, so a shoot that dies leaves no subject behind. Liven sends one request at a time and waits for its answer before the next, so a subject need never answer out of order, though an answer to a request Liven gave up waiting on is passed over by its `id`. Each message is one JSON object on a line of UTF-8, at most 16 MiB before its newline; a longer line is refused with a `ProtocolError` whose `id` is `null`, and the connection closed. Liven sends `{"id": <int>, "method": <string>, …fields}`; the subject answers each with the same `id`, either `{"id": n, "ok": true, "value": <any>}` or `{"id": n, "ok": false, "error": {"name": str, "message": str}}`, the `name` a word such as `ProtocolError`, `AnchorError` or `NotReady`; a bare string as the `error` is read as its message. A rect is `{"x", "y", "width", "height"}` and a size `{"width", "height"}`, in points; *window points* have their origin at the top-left of the window's frame, y growing down and the title bar included.

| Verb | Request fields | Answer `value` |
|---|---|---|
| `hello` | none | `{"protocol": 1, "name": str, "bundleId": str, "version": str, "pid"?: int, "capabilities": [str], "verbs": [str]}`, `protocol` a whole number, `verbs` every verb it answers, the core verbs among them, `hello` and `quit` included |
| `window.get` | none | `{"contentSize": size, "contentRect": rect, "frame": rect, "scale": num, "windowNumber": int, "windowNumbers": [int]}`: `contentRect` the content in window points, `frame` the window in screen points from the top-left of the main display, `windowNumbers` every visible window, main first |
| `window.setContentSize` | `width`, `height` in points | the size granted, `{"width", "height"}`, which may differ from the size asked, as a window held to a screen or a minimum is; the bundle keeps what `window.get` then says |
| `locate` | `anchor`, a string the subject defines | the rect in window points, `{"x", "y", "width", "height"}`; one that matches nothing is `AnchorError` |
| `act` | `kind` and its fields: `key` (`key`, a character or a named key such as `Escape`, and `modifiers`, of `cmd`, `shift`, `alt` and `ctrl`), `type` (`text`), `click` (`x`, `y` in window points; optional `button` and `clickCount`), `drag` (`from` and `to`, each `{"x", "y"}`; optional `steps` and `stepDelayMs`), `menu` (`identifier`) | `{"deliveredAt": num, "uptimeMs": num}`, when it was delivered, in epoch milliseconds and on the host's uptime clock |
| `wait` | `condition`, `"settled"` or a string the subject defines; `timeoutMs` | `{"held": bool}`; the deadline passing is `held: false`, not an error, and a condition it cannot read is `ConditionError` |
| `quit` | none | `null`, and then the subject exits |
| `<app>.<verb>` | the subject's own | the subject's own |

`capabilities` are words: `background`, drivable without being frontmost, and `clip`, the presentation a recording wants. An app's own verbs are named `<app>.<verb>` and listed in `verbs`. A method the subject does not know is answered `ok: false` with an error naming it. A shoot's socket folder is its own and owner-only, for a subject that refuses a socket in a folder another user owns.

## What an edit keeps

A movie, a style and a cast member are written by people and models as well as by
the app, so the app treats the file as the document. `SceneFile` in
`LivenKit` reads one and changes it one value at a time, and an edit
rewrites only the characters of what it touches:

- **Comments, blank lines, key order, spacing and spelling stay.** A file
  read and written untouched is the same bytes. A number keeps its spelling
  (`1_000`, `0.50`) until it is changed, and a value set to what it already
  is changes nothing.
- **An address names any value**, to the leaf: `beats.plug`,
  `style.ground.pattern`, `shape[3].fly.land`, `shape[0].move[1].dur`. A
  shape has no name in the file, so it is `shape[n]`, its place in the file,
  which is also its place in the draw order.
- **A changed value** is written plainly: a whole number as an integer
  (`862`), any other in the shortest form that reads back the same, a string
  in double quotes, an array as `[a, b]`, a table as `{ k = v, k = v }`. Its
  neighbors in an array or an inline table keep their bytes, and a comment
  at the end of its line keeps its column while the line still fits before it.
- **A new key** goes after its table's last key line, or before the `}` of an
  inline table; **a new element** matches its array, on the one line or on a
  line of its own with its neighbors' indent and trailing comma; **a new
  shape** goes after the last one, after a blank line, with its keys in the
  order the app gives.
- **A shape's note** is the comment lines directly above its `[[shape]]`, with
  no blank line between, and the comment at the end of the header line. It
  moves and is deleted with the shape. A comment set apart by a blank line,
  such as a section rule (`# ---- the cable … ----`) or the file's prose
  header, belongs to no shape and stays where it is, so moving a shape (how
  the draw order changes) never carries a heading with it.
- **A save writes only over what was read.** If the file on disk is not the
  bytes the app read or last saved, because an editor or a model changed it,
  the save is refused and says what is there now; nothing is overwritten.

- **A renamed key** changes its own characters and nothing else of its line,
  so a marker renamed keeps its place in `[beats]`, its value and its comment;
  the app renames every time in the file that names it in the same edit. A
  key set in a table the file does not have (Add Marker in a movie with no
  `[beats]`) starts the table, above the first table there is.

Nothing is reformatted that an edit did not touch, and the file's meaning
(templates, `like`, groups, cast members) is the engine's: setting a key on a shape
that inherits it from a template writes the key on the shape.

## Old files

A name a movie file is written in can change. Liven writes today's names and still reads the old ones: a file that holds an old key is drawn exactly as it would be in the new one, and nothing is written until it is asked for.

| Old key | Today's key | Where |
|---|---|---|
| `prop` | `cast-member` | a `[[shape]]`, a `[template.<name>]`, and a shape of a cast member's file |
| `breakdown` | `shots` | the top of a movie file, as `[breakdown]` or as dotted keys |

A table that writes both keys is refused, naming the table and saying which to keep.

A value can change too, and is read the same way:

| Old value | Today's value | Where |
|---|---|---|
| `kind = "scene"` | `kind = "graphic"` | a `[shot.<name>]` |
| `kind = "full"` | `kind = "graphic"` | a `[shot.<name>]` |
| `choreography = "scene"` | `choreography = "movie"` | the top of a movie file |

The same words under the same key anywhere else, a param or a data row's field, are the file's own and stay.

A cast member's face is read the same way. A member that draws its face as Liven's people once did, a part `eyes` holding one eye shape made twice and shapes with the ids `lids`, `brows` and perhaps `mouth`, is read as the same member wearing its style's face set:

| Old shape | Today's | Where |
|---|---|---|
| the eye in `eyes`, `id = "lids"`, `id = "brows"`, `id = "mouth"`, `[group.eyes]` | `[face]` | a cast member's file |

`[face]` says where the set sits, the point between the two eyes at the scale their distance gives, read from each shape as it is placed through its template. What differs from the set's resting face is kept: an outline as the member's own in `[face.own]`, a paint in `[face.paint]`, a face mirrored whole as `flip`, a member with no mouth as `lacks`. Each run of features keeps its place among the member's other shapes, in `after` or `before`, by part where a shape is drawn between two features. A pose's entries for `lids`, `brows` and `mouth` are taken out, since a pose leaves the face as it is.

A member the rule cannot carry exactly is left as written, with nothing said, and draws as it did: one whose feature is not a plain path, whose eye is placed by a param, whose pose or gesture names its eye by its `id`, or whose face has no named shape beside it. It takes no expression until it is given a `[face]`.

In the app, a `.liven` or `.toml` file opened in old names shows a sheet, "<file> uses names Liven no longer writes", listing what was renamed and where. Save writes the new names over the file, Save As… writes a copy in the new names with the cast members, pictures and bindings it uses beside it and leaves the old file as it is, and Close leaves the file untouched. Until one is chosen the app edits nothing in it. A cast member opened as a document is offered Save and Close.

The command does the same for many files at once:

```sh
liven upgrade <file | folder>… [--dry-run]
```

It rewrites each `.liven` and `.toml` file named, or found under a folder named, over the bytes it read, changing the old keys and values and nothing else: comments, order and spacing stay. It prints a line for each file it changed, as `scene.liven: prop → cast-member ×3, kind = "scene" → kind = "full" ×1`, and ends on a count of the files upgraded, refused and already current; `--dry-run` prints the same and writes nothing. A `.json` movie is never rewritten: it is drawn upgraded as it is read, and the command says so. Folders named `.build`, `.git` and `.tug` are not entered, and the command exits 1 where any file was refused.

## Checking a change to the engine

```bash
./check-tests                  # in this repo: every test, split across the cores, about a minute
./check-looks                  # in this repo: every look, seconds
```

`./check-looks` is the check to run after a change to the engine, once, after
the last edit. It builds this checkout's `liven` in release and draws every
look of the set `Looks/looks.toml`: a still of each example at the moment its
entry names, the whole built-in cast in each manner, and a frame of each posted
Short, from copies of its styles and bindings in `Looks/shorts/`. Each picture
is compared with its reference in `LIVEN_LOOKS` (default
`~/Library/Caches/liven/looks`), where `looks.json` records the commit the
references were drawn from, whether that tree had changes, and when; a check
prints that stamp first. The comparison is by how a picture looks, not by its
bytes: a pixel or two moved, or an edge drawn a shade differently, passes, and
a difference a viewer would see fails, a thing moved, recolored, missing or
added. It prints `pass <name>` or `FAIL <name>` and why for each look as it
finishes, then `<n> looks, <d> differ`, and exits 0 only when nothing differs.
A failing look leaves three pictures in the temporary folder it names, its
reference, how it draws now, and the two compared, the reference faint with
every pixel off in red and every failing tile outlined. `--only <name>` checks
the looks named alone.

The references are drawn on purpose, never by a check: `./check-looks
--accept`, or `--accept --only <name>` for the looks named, draws them again and
writes the stamp. Accept only when a look is meant to change, and only from a
tree whose looks are right; with no references a check says how to draw them
and exits 1. A new example gets an entry in `Looks/looks.toml`, or
`swift test` fails naming it; the head of that file says how to choose its
moment. `just looks` runs the check, and `just ci` runs the tests and then it.

The engine has one painter, written in Metal, and the references are its
own. `--sheets <dir>` also writes `<name>.png` for each look checked, its
reference, how it draws now and where the two differ, side by side. A shape
kind says how it is painted in `ops`, the marks the painter paints.
`liven timing <movie>` says where a picture's time went, and how many meshes
it asked of the tessellation cache, those cut because the cache held none and
those found there apart: a warm picture of a camera move that brings nothing
to another scale step cuts none. With `--surfaces` it lists the surfaces of
the last picture, largest first: each one's triangles and vertices, the step
it is drawn at, its grid and its kind (a loft with relief, a plain loft, a
slab, a shell or art), and then the triangles by part, a part the last word
of a surface's name. A picture asked of
a Mac with no Metal device is refused with a plain error.

`liven timing <movie> --load` says how long the movie takes to read, which is
what opening it and every edit in the app wait on. It prints three lines, each
with wall and processor time: a cold load; a warm load after one use's first
number param is raised by 1 (or the first shape's `at` x, where no use has
one), handed what the cold load worked out, as the app's window hands each
load of its movie the one before it; and a cold load of the same edit. The
warm line says how many cast member entries it took from the memory. Under
each line is a line of the load's phases, each with its wall clock, its
processor time (all cores added up) and the cores it kept busy, the one over
the other: `expand`, the file read and its cast members
expanded; `build`, the shapes built and placed and the checks made; `sweep`,
the `frame` formulas worked out across the movie, or its simulation baked;
and `rest`, what has stopped posed once. `--at`
and `--frames` still paint pictures, from the last load. With `--bingo-calls`
each load also lists where Bingo's time went by function, the file's own
`fn`s marked: the calls worked out, the calls of a `fn` answered from what was
kept by their arguments, and the milliseconds inside each, its own and with
the calls it made. A formula worked out as a flat program, where a cast
member's file is read or in a frame, a `let` kept for a sprite and a mesh's
`surface`, `soften` or `cast_offset` grid among them, is not walked call by
call: its time is
one row, `(flat formulas)`, and the calls of a file's `fn` it made one more,
`(flat fn calls)`, with those answered from what was kept beside them. Both
are always listed. Counting slows the load, so its totals are read without
the flag. `--workers <n>` has the load's splits use `n` threads: at 1 the
processor time is the work itself, with no core waiting on another.

`swift test` also holds `Examples/chirp.toml` to the movie it restates. The
original `chirp`, 25 shapes placed by hand, is kept unedited as
`Tests/LivenKitTests/Fixtures/chirp-flat.toml`; the example is the same
picture written on a group, a cast member, an anchor, `blink` and `type`. The test
draws both at all 208 frames and compares the bitmaps: frames 0 to 77 and
frame 207 must be the same byte for byte, and on the frames between, every
differing pixel must lie inside the terminal's page (x 296 to 824, y 325 to
591). That rect is allowed because the difference there is the point: a line
that types on is not a line that fades in whole, and a cursor that snaps is
not four rects fading. Everything else in the frame is a rigid restatement
and may not move a pixel, so a failure outside the page is a defect in how
the engine maps a group, an anchor or a cast member, and is fixed there.

The posted Shorts are held by how they look, never byte for byte: a frame of
each is a look of `./check-looks`, and a change that is not meant to alter
how a posted Short looks must leave every one passing. The comparisons below
are the record of how they were held while Core Graphics painted them, byte
for byte; the GPU painter is not held to those bytes.

The five Shorts' scenes were checked against the scripts they replaced
(2026-11-19): 1,069 frames, every file byte for byte the same.

The engine's move into this repository was checked that way (2026-11-20):
the six Shorts' overtures (`short-atoms`, `short-git`, `short-language`,
`short-layout`, `short-status`, `short-shell`) and `vhome`'s `chirp`, 1,149
frames, drawn by `vid scene` before the move and through this package after
it, every file the same; and `short-git` and `chirp` drawn by this repo's
own command, the same again. The rename from Overture to Liven, later the
same day, was checked the same way against the same reference: 1,149 frames
through `vids` and 457 through `liven render`, every file the same. The movies and styles are in `vids`;
a movie that ends on the real picture needs its bindings, and the same
bindings twice is all a before-and-after comparison asks, so where no
recording is on disk fixed stand-in rects serve. The inputs and the script
were kept in `~/Library/Caches/vids/overture-baseline/`: `inputs/<movie>.bind.json`
for each Short (`short-status` with capture frames in `inputs/capture/`), and
`render.sh`, which draws every movie through a `vids` checkout's `vid scene`:

```bash
B=~/Library/Caches/vids/overture-baseline
V=/u/vids                                # a vids checkout, or a worktree of one
sh $B/render.sh $V $B/before             # before the change
# … make the change …
sh $B/render.sh $V $B/after              # after it (each movie's folder is drawn afresh)
(cd $B/before && find . -name '*.png' | sort) > /tmp/ov-before.txt
(cd $B/after && find . -name '*.png' | sort) > /tmp/ov-after.txt
cmp /tmp/ov-before.txt /tmp/ov-after.txt && while read f; do
    cmp -s "$B/before/$f" "$B/after/$f" || echo "DIFF $f"
done < /tmp/ov-before.txt
```

The same file list and no `DIFF` line was a pass. The recipe still draws
every posted Short through a `vids` checkout, which is how `vids`' own build
of the package is checked: look at what it drew rather than `cmp` it. This
repo's own command draws the same frames given the same files:

```bash
swift build $(Scripts/build-config.sh optimized args) --product liven
$(Scripts/build-config.sh optimized link)/liven render $V/videos/short-git/overture.toml --styles $V/styles/overture \
    --frames $B/own/short-git --bind $B/inputs/short-git.bind.json
```

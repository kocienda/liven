# Folios and notebooks

How the work on a design is shown while it is being made. The model is Leonardo's anatomical notebooks: drawings
and the words about them on one sheet, the sheet a record of what was tried and seen, kept in order. The notebook
in the tree is the materials', `notebooks/materials/`.

A **folio** is one sheet: a Liven movie drawn as a single still. A **notebook** is a subject's folios in order,
kept in `notebooks/<subject>/`. Every folio is drawn on the same paper by the same grid in the same three voices,
which `notebooks/folio.liven` gives.

## What is drawn as a folio

**Every sheet drawn for the user to look at is a folio.** A spike's round, a demo of a cast member or a move, a
study, a comparison, a diagram of a design: each is laid out on the folio's paper, its drawings in windows with
their names and sentences, the column saying what was tried and seen, the title block along the foot. It is never a
bare movie on its style's ground with its drawings set out in a grid of their own, and never the dark index
`liven spike` and `liven still --strip` lay out alone. Those two are the engine's working views, for a quick look
while writing a movie; what is shown and judged is the folio.

The drawings keep their own look inside their windows: a Neomod head is still drawn on its own light and in its
own colors, and the window, not the style's ground, is what stands behind it. A movie that moves is shown by the
Motion kind below, a row a moment with its time under each, beside the video where the motion itself must be
seen.

A folio belongs to a notebook, `notebooks/<subject>/`, when the work is a design kept in order. A spike's folios
stand in the spike's own folder (`spikes/README.md`, "What is reviewed"), referring to `../../notebooks/folio.liven`
first, and give their own `[data] sheet` so the title block names the spike and the sheet rather than the
specimen's.

## The layout

1. **One folio asks or answers one thing, and its title says it** as a sentence or a claim: "oak, from the
   board to the leg", "a polish is judged where the highlight crosses an edge". Never a bare subject ("the metals").
2. **One paper a folio.** Every folio is 3600 by 2100 on one flat paper (`paper`), its drawings in windows
   (`window`), bone drawn as bone: cream with putty windows, or brown kraft with tan ones (see "The two papers"). A
   ground is never a gradient.
3. **One grid.** The title stands over the leaf, the leaf holds the windows (`leaf_x`, `leaf_y`, `leaf_w`,
   `leaf_h`), the column at the right holds the text (`column_x`, `column_y`, its measure `column_w`), and the
   title block runs along the foot (`foot_at`, `foot_y`). The helpers `cell`, `window_at`, `window_size`,
   `caption_at` and `statement_at` place a window in column `col` of `across` and row `row` of `down`.
4. **A window holds one drawing**, with its name under it and one sentence saying what to see. The drawing stays
   inside its window.
5. **At most seven windows a row.** A survey that needs more is several folios.
6. **A comparison holds everything equal but the thing compared**: the same view, size and light across a row,
   and the thing at rest beside the things changed.
7. **Color is spent only on meaning**, and the column names each color used (a legend, or a line under a name:
   "a part at work turns orange").
8. **Marks are red**: landmarks, rules read off a reference, their letters and numbers, and the heading of their
   key. Where the drawing is red itself, the marks are the palette's `blue` instead.
   The frame a render is measured by is navy. A rule stands over the drawing it measures (`depth = -1000`),
   never under it, since it is read across the drawing.
9. **A part is named by a callout** where the reader must find it on the drawing: its name in navy capitals and
   what it does under it, in the window's margin beside the drawing, and a leader from the words to a dot on the
   part (`callout`, `callout-note`, `leader`, `leader-dot`). The leader and its dot are one bright color with no
   casing or outline, chosen for each folio by what it draws: `liven still --folio` reads the drawing just beside
   every leader and round every dot, and takes the first of the paper's candidates (`callout_color` in
   `notebooks/folio.liven`) that stands out from all of it by 0.18 in OKLab, else the one that stands out most and
   a warning. The candidates in order are green `#00c853`, magenta `#ff2bd6`, cyan `#00b8ff`, yellow `#ffd000`
   and violet `#8b5cff`: bright hues a drawing seldom has, never red, which is the marks, nor orange,
   which is a part at work. A drawing in cream, putty, bone and red keeps the green; a
   folio of leaves takes the magenta. A folio that wants one color whatever it draws writes its own
   `let callout_count = 1` and `fn callout_color(k)`, and the check warns if that color is lost. The leaders stand
   nearer than the drawing (`depth = -1000`) so it never covers them. Lay the callouts on both sides so no two
   leaders cross: on each side, set the names in the order of their dots' heights, each name level with its
   dot or as near as the names' spacing lets it. Keep a name and its line short enough for the margin. Letters
   and a key in the column (folio 1's N, T, M) are for marks too many or too close for callouts.

## The words, in three voices

10. **Names** are engraved capitals, widely spaced, in navy: the title, a window's caption, a heading of the
   column (`title`, `caption`, `legend-head`, `key`).
11. **Statements** say what the model is, in the present tense, in dark gray capitals: a window's sentence and the
    column's legends (`statement`, `legend`). "A species is a table of measures and a dentition."
12. **Notes** are the working hand: serif italic, sentence case, in sepia (`note-head`, `note`). Each run of notes
    is headed by its date and what it was ("11 December, after Leonardo's head"), and says what was tried, what
    was seen, what is still wrong, or what comes next. **A folio that is open carries at least one note.** A note
    is never edited once a later one stands under it; it is history, and a later note corrects it.
13. **A param is written as the file spells it**, in the code face (`param`), under the plain words that say it:
    THE LIPS PRESSED over `lip_press`.
14. **A statement holds no number the file can give.** Where a number can be worked out, a formula gives it
    (`frame = { text = "= join('crown to chin ', format(bottom - top, 'fixed2'))" }`); where it cannot, the
    statement says it without the number ("every measure a param, by module"). A note may hold a number, since
    it is dated: it says what was so that day.
15. **A reference drawing** may stand in a window beside the model, credited in its caption, only where its
    license lets it be copied (`spikes/README.md`, `reference/`). Otherwise the folio carries what was measured
    off it, never the picture.

**The column is stacked, never set by hand.** Each block of the column is one text that wraps at the column's
measure (`wrap`) and stands under the block written before it (`below = true`), its `gap` measured from the last
line of the block above to its own first line, so no line is cut or placed by hand and a sentence changed moves
everything under it. The first block writes `below = false` and its own `at`, `[column_x, column_y]`. The blocks
are templates of `notebooks/folio.liven`:

| Template | Is | Gap above |
|---|---|---|
| `column-head` | a heading of the column, a name | 104 |
| `para` | a paragraph of statements, at `column_w` | 44 |
| `point` | a point of a list of statements | 43 |
| `column-note-head` | a run of notes' date and round | 88 |
| `column-note` | a note's paragraph, at `column_w - 40` | 52 |
| `column-note-point` | a point of a note | 46 |

The gaps make the sections read apart: a heading stands farthest from what is above it, a note's head next, and
the blocks inside a section closest. A text under a drawing may wrap too (`wrap = 470`), or stack under a text of
its own (`below`, `gap`).

**A list is set as points.** A `point` draws its own bullet at the column's edge (`bullet`, a color), its lines
hang 28 px in from it (`hang`), and it stands a third of a line clear of the point before, so where one point ends
and the next begins is seen without reading. A point that names a thing opens with the name and a colon. A list
is never a paragraph of sentences run together, and a paragraph is never cut into points.

## The record

16. **Every folio has a title block** along its foot, as an architect's drawing set carries one: cells for the
    notebook, the sheet's name, the dates it was drawn and its state (open, settled, or failed for a proof that
    failed and is kept as the record), and at its right end the sheet's number set large, the notebook's letter
    and two digits (`S-03`), over "03 of 07". A folio writes
    `like = "title-block"` and `with = { name, drawn, state }` (`notebooks/props/title-block.toml`); the notebook,
    the letter and the numbers come from the `sheet` data list the draw script hands it, so they never go stale
    as folios are added. On kraft the block stands on the windows' tan (`ground`). It carries no commit, since a
    folio is drawn before the commit that keeps it exists; the notebook's history is git's.
17. **A folio is drawn before a round is called done, and it is what is reviewed.** Its notes are the round's
    record: a note or a brief points to the folio and does not repeat what it says.
18. **A settled folio is not redrawn into a new one.** A new finding is a new folio, or a dated note on an open
    one; the settled folio stays as it was. A folio whose drawing changes under it because its subject changed
    is drawn again and given a note saying what changed, and it is open until that is answered.
19. **The notebook has an index**, folio 0, `00-index.liven`: each folio placed small from `out/`, in the order
    of its number, with its number, its name and its state, and in the column what the notebook asks. The tiles
    are laid by `tile_at(k, across, down)`, `tile_w`, `tile_h` and `tile_caption_at`, the `k`th of `across` a row
    in `down` rows, as large as the leaf lets them; choose `across` and `down` to fill the leaf (three by three
    for seven folios, four by three for twelve). A folio added is added to its list.

## The kinds

Each kind has its shape. The materials notebook's folios are surveys; the other kinds have no folio in the tree.

| Kind | Shows | Shape | Example |
|---|---|---|---|
| Schematic | what a thing is made of | a few large windows, its parts named and colored, or called out | none yet |
| Survey | one param or pull, a window per value | an even grid, at rest first | materials 1, materials 8 |
| Comparison | castings, or before and after | a row or a column a member, equal in all else | none yet |
| Measure | the model ruled against a reference | one window, its rules and their key in the column | none yet |
| Motion | a strip of frames in time | a row a moment, its time under each | none yet |

## Making one

A folio is a movie in its notebook's folder, named `<nn>-<name>.liven`, which refers to the folio first and to
the castings it draws after:

```toml
refer = ["../folio.liven", "../../reels/people-castings.liven"]
end = 1

[[shape]]
like = "paper"

[[shape]]
like = "title"
text = "six people, each a setting of one figure"
at = "= title_at"
```

Every value the folio gives, its size, templates and grid, comes from the nearer file first, so a casting never
changes the paper. `like` is read before `each` fills a row, so a window whose drawing is a different casting each
time is written out, one entry a window.

## The two papers

The folio is drawn on cream by `notebooks/folio.liven`, or on brown kraft by `notebooks/folio-kraft.liven`, which
refers to it and gives only what changes. A folio changes paper by the first file of its `refer` and by nothing
else, so it places everything through the grid's helpers, its column's words included (`column_x`, `column_y`).

| | Cream | Brown |
|---|---|---|
| paper | `cream` | #9b7350 |
| windows and the column's panel | `plate` | #c9ad87 |
| names | `hood` | #1f2a36 |
| statements | #46525e | #2e2a26 |
| marks' heads and keys | `red` | #8a1a1e |
| notes | #7a4e2d | #3a1f0e |
| params | #6f706a | #3e2f22 |
| a point's bullet | #e2262c | #8a1a1e |
| the title block's ground | clear | #c9ad87 |
| callouts | chosen by the drawing, green #00c853 first | the same |

**The column's words never stand on the brown.** They stand on a panel of the windows' tan (`column`), placed by
each folio round its words, 32 px in from its edges; on cream the panel is the paper's own color and shows nothing.
The title and the captions stand on the paper in either.

## Drawing them

`just notebook <subject>` builds `liven`, draws every folio of `notebooks/<subject>/` into its `out/`, which is
ignored, and draws the index last; `just notebook materials 03` draws one. `notebooks/folio.liven` drawn alone is the
specimen of the paper, the grid and the voices.

Each folio is drawn with `liven still --folio`, which checks it as it draws and prints a `folio:` line for each
thing wrong; the draw script repeats them as warnings after its run and does not fail on them. It checks that:

- where the folio has a title block, the column's words, the captions and the callouts stand above it, and each
  of the block's own words stays in its cell;
- no two texts overlap, and two side by side on one line stand at least 16 px apart;
- no two leaders cross;
- a drawing that reaches into a window stays inside it.

It also picks the callouts' color (rule 9), prints it as a `folio-callout:` line with how far each candidate stands
out, and draws the folio in it, handed in as the data list `callout`; a `folio:` warning says when none stands out.

A scale bar says what it measures with `scale-label` beside it ("10 mm").

## Later

The title block, the stacked column and `--folio` took over what `liven folio` was first meant for: the numbers
are stamped from the folder, the column lays itself out, and the folio is checked as it draws. What is left of it
is the windows: a command that lays out a folio's windows, captions and tiles from a short list, as
`StoryboardSheet` lays out shots, so a folio names its drawings and no window is placed by hand. In the app, a
notebook could be a fifth editor beside the Audition: a member's folios drawn live from its file, their notes
typed in place.

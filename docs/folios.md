# Folios and notebooks

How the work on a design is shown while it is being made. The model is Leonardo's anatomical notebooks: drawings
and the words about them on one sheet, the sheet a record of what was tried and seen, kept in order. The first
sheet drawn this way was the skull's schematic, "a skull, from the landmarks out", and these rules are read off it.

A **folio** is one sheet: a Liven movie drawn as a single still. A **notebook** is a subject's folios in order,
kept in `notebooks/<subject>/`. Every folio is drawn on the same paper by the same grid in the same three voices,
which `notebooks/folio.liven` gives.

## The layout

1. **One folio asks or answers one thing, and its title says it** as a sentence or a claim: "a skull, from the
   landmarks out", "a pull is judged from the front and three-quarter on". Never a bare subject ("the eyes").
2. **One paper a folio.** Every folio is 3600 by 2100 on one flat paper (`paper`), its drawings in windows
   (`window`), bone drawn as bone: cream with putty windows, or brown kraft with tan ones (see "The two papers"). A
   ground is never a gradient.
3. **One grid.** The title stands over the leaf, the leaf holds the windows (`leaf_x`, `leaf_y`, `leaf_w`,
   `leaf_h`), the column at the right holds the text (`column_x`), and the colophon runs along the foot. The
   helpers `cell`, `window_at`, `window_size`, `caption_at` and `statement_at` place a window in column `col` of
   `across` and row `row` of `down`; `line_y` and `note_y` place a line of the column.
4. **A window holds one drawing**, with its name under it and one sentence saying what to see. The drawing stays
   inside its window.
5. **At most seven windows a row.** A survey that needs more is several folios.
6. **A comparison holds everything equal but the thing compared**: the same view, size and light across a row,
   and the thing at rest beside the things changed.
7. **Color is spent only on meaning**, and the column names each color used (a legend, or a line under "a pull":
   "a muscle at work turns orange").
8. **Marks are red**: landmarks, rules read off a reference, their letters and numbers, and the heading of their
   key. Where the drawing is red itself, as muscle is, the marks are the palette's `blue` instead (folio 3 of the
   skull). The frame a render is measured by is navy.
9. **A part is named by a callout** where the reader must find it on the drawing: its name in navy capitals and
   what it does under it, in the window's margin beside the drawing, and a leader from the words to a dot on the
   part (`callout`, `callout-note`, `leader`, `leader-dot`). The leader and its dot are one bright cyan with no
   casing or outline, a color that stands off cream, putty, bone and red muscle alike, and they stand nearer
   than the drawing (`depth = -1000`) so it never covers them. Lay the callouts on both sides so no two
   leaders cross, and keep a name and its line short enough for the margin. Letters and a key in the column
   (folio 1's N, T, M) are for marks too many or too close for callouts.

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

Lines are set by hand, about forty characters to a line of the column, since a text shape does not wrap; a run of
lines is a `[data]` list drawn by one entry with `each`.

**A list is set as points.** Each point of a list in the column starts with a `bullet` at the column's edge, its
lines hang 28 px in from it, and a point stands a third of a line clear of the one before, so where one point
ends and the next begins is seen without reading. A point that names a thing opens with the name and a colon.

## The record

16. **Every folio has a colophon**: the notebook, its number, its name, the dates it was drawn and whether it is
    open or settled. It carries no commit, since a folio is drawn before the commit that keeps it exists; the
    notebook's history is git's.
17. **A folio is drawn before a round is called done, and it is what is reviewed.** Its notes are the round's
    record: `notes/liven-method.md` and a brief point to the folio and do not repeat what it says.
18. **A settled folio is not redrawn into a new one.** A new finding is a new folio, or a dated note on an open
    one; the settled folio stays as it was. A folio whose drawing changes under it because its subject changed
    is drawn again and given a note saying what changed, and it is open until that is answered.
19. **The notebook has an index**, folio 0, `00-index.liven`: each folio placed small from `out/`, with its
    number, its name and its state, and in the column what the notebook asks. A folio added is added to its list.

## The kinds

Each kind has its shape; the first folio of each in the skull notebook is its example.

| Kind | Shows | Shape | Example |
|---|---|---|---|
| Schematic | what a thing is made of | a few large windows, its parts named and colored, or called out | skull 1, skull 7 |
| Survey | one param or pull, a window per value | an even grid, at rest first | skull 4, skull 5 |
| Comparison | castings, or before and after | a row or a column a member, equal in all else | skull 2, skull 6 |
| Measure | the model ruled against a reference | one window, its rules and their key in the column | skull 3 |
| Motion | a strip of frames in time | a row a moment, its time under each | none yet |

## Making one

A folio is a movie in its notebook's folder, named `<nn>-<name>.liven`, which refers to the folio first and to
the castings it draws after:

```toml
refer = ["../folio.liven", "../../reels/skull-castings.liven"]
end = 1

[[shape]]
like = "paper"

[[shape]]
like = "title"
text = "a pull is judged from the front and three-quarter on"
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
| colophon, params | `gray` | #3e2f22 |
| callouts | #00b8d9 | #00b8d9 |

**The column's words never stand on the brown.** They stand on a panel of the windows' tan (`column`), placed by
each folio round its words, 32 px in from its edges; on cream the panel is the paper's own color and shows nothing.
The title, the captions and the colophon stand on the paper in either.

## Drawing them

`just notebook <subject>` builds `liven`, draws every folio of `notebooks/<subject>/` into its `out/`, which is
ignored, and draws the index last; `just notebook skull 03` draws one. `notebooks/folio.liven` drawn alone is the
specimen of the paper, the grid and the voices.

## Later

A command, `liven folio`, could lay out a folio from a short list of windows and lines, as `StoryboardSheet` lays
out shots, and stamp the colophon. In the app, a notebook could be a fifth editor beside the Audition: a member's
folios drawn live from its file, their notes typed in place.

<!-- brief-skeleton v1 -->

# Scenes drawn from data: each over rows

**Purpose:** `each` repeats a thing a number of times and each copy knows only its number. A chart, a leaderboard or a title per name needs each copy to know its row of some data. Let a scene hold or be handed data, and let `each` run over it.

---

## Purpose {#purpose}

Lingo had lists and property lists, and a Director movie could build its stage from one. Liven's own reason is nearer home: the Shorts are already drawn from outside data, the rects a driver measures and hands to the scene as bindings. The same idea for numbers and words makes a scene a template for any data it is given.

This is the seventh of seven arcs, opened after `liven-film-loops`.

---

## Evidence {#evidence}

**[F01] `each` takes a count.** "`each = n` … `n` is a whole number from 1 up, or a formula giving one." A copy has `i` and `n` and nothing else of its own. **(verified, from `docs/liven.md`, "Many of one: each")**

**[F02] Bingo has two kinds of value.** "There are two kinds of value: a number and a point, `[x, y]`." There is no list, and `[a, b]` already means a point, so a list cannot be written with brackets inside a formula without a two-item list meaning two things. **(verified, from "A value worked out")**

**[F03] Bingo has no strings, and a prop's params already carry them.** A formula gives a number or a point. But `Props.substitute` (`Sources/LivenKit/Prop.swift`) fills `$name` in any value with a param's value, typed when the whole string is one name, so a prop's `text = "$label"` takes a word from its use. **(verified, by reading `Prop.swift` lines 220 to 246)**

**[F04] Bindings carry rects from outside.** A scene's bindings are the `<scene>.bind.json` beside it (`FolderExport.bindingsFile`), handed to `loadDrawing(scene:style:styles:props:bindings:lenient:)`; the reference's "Bindings" says they are the rects of real UI, each named by a path, which a `cell` or a `crop` names. They are places only. **(verified, from `CLAUDE.md` and the reference)**

**[F05] The app watches the files a scene is made of.** `Watching` reloads a document when its files change. **(verified from `CLAUDE.md`)**

---

## Decisions {#decisions}

**[B01] A scene has data by name.** A top-level `[data]` table. A value under it is a list of numbers, a list of points, a list of words, or a list of rows, each row a table of named fields:

```toml
[data]
scores = [12, 40, 33, 27]

[[data.team]]
name = "Ann"
score = 40

[[data.team]]
name = "Raj"
score = 33
```

Or it names a file beside the scene, `data.team = { file = "team.csv" }`, a CSV with a header row or a JSON array of objects, read by Liven's own Swift.

**[B02] `each` may name a list.** `each = "team"` makes one copy per row. `i` and `n` are as ever, and each field of the copy's row is a `$name` in the thing's values, filled as a prop's param is [F03]: `text = "$name"`, `size = ["= $score * 6", 40]`. A list of plain numbers, points or words gives `$item`. This is how a word reaches a `text` with no strings added to Bingo.

**[B03] A list is a third kind of value, and it only comes from data.** A formula reads one by its name. There is no way to write one inside a formula [F02].

| Function | Gives |
|---|---|
| `count(list)` | how many |
| `item(list, k)` | the `k`th, from 0; a number or a point |
| `total(list)`, `most(list)`, `least(list)` | over a list of numbers |
| `column(rows, 'field')` | a list of one field of each row |

So a bar's height against the tallest is `"= $score / most(column(team, 'score')) * 600"`.

**[B04] Data can be handed in from outside.** `liven render`, `still`, `check` and `export` take `--data <name>=<file>`, which stands in for the scene's data of that name, and a `<scene>.data.json` beside a scene is read as the bindings file is [F04]. The scene's own `[data]` is then the sample it is designed with.

**[B05] A prop takes data through its use.** `with = { rows = "team" }` passes a list by name to a prop's param, and the prop's `each = "$rows"` runs over it. A prop does not read the scene's `[data]` itself, as it does not read the scene's `bingo` block.

**[B06] `liven check` says what does not fit.** A name that is no data, a field a row lacks (with the fields it has), a row that differs in its fields from the first, a file that does not read (with its line), and the 1,000-copy limit of `each`.

**[B07] The app shows and watches data.** The Document pane lists a scene's data with each one's count and source, and a data file is watched like any other the scene is made of [F05]. The timeline's folded row for an `each` over rows names its copies by the row's first field.

**[B08] The assistant is told.** The reference gains data inside the range it is sent, with the rule that things which differ only by their data are one thing with `each` over that data, and the numbers are never typed into shapes.

**[B09] The posted Shorts do not move.** `./check-frames` prints `1149 frames, 0 differ`.

---

## Open Questions {#open-questions}

- **Number formats for a label.** `text = "= $score"` draws the number as Bingo writes it. A chart wants `40%` or `1,204`. That needs a way to format a number as text, which is the narrow string support listed as L11 when Bingo was set beside Lingo and not yet decided. Either this arc adds `text = { value = "= …", format = "percent" }`, or labels wait for that decision.
- **Data that changes over time.** A bar that grows from one data set to another over a move. A `move` with `size` from a formula already animates one set; two sets is a state, and the transitions work may already say it. Check before adding anything.

---

## Non-goals {#non-goals}

- **Fetching data.** No URL and no network. A file beside the scene or one handed on the command line.
- **Lists written inside formulas, and property lists.** See [B03].
- **A chart kind.** No `bar-chart` shape. A chart is `each` over rows; a prop can package one.
- **Editing data in the app.** A data file is edited where it lives, and the app follows it.

---

## Exit {#exit}

**An arc**, opened after `liven-film-loops`. Its work:

- `[data]` read, inline and from a CSV or a JSON file, with its errors.
- `each` over a list, with `$field` and `$item` filled per copy.
- The list value and its functions.
- `--data` and the `<scene>.data.json` beside a scene.
- A prop's data through `with`.
- The Document pane, the watching, the row names.
- A bar chart and a leaderboard in `Examples/`, which the tests read.
- The reference and the instructions.
- `./check-frames` at `1149 frames, 0 differ`.

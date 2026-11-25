# Liven Bingo words: a word as a value, numbers as text, and the small helpers

**Purpose:** A Bingo formula gives a number or a point and nothing else. So a formula cannot choose a color per copy, cannot draw `1,204` or `40%`, and the common shapes of time are written each time as a hand-rolled `if`.

---

## Purpose {#purpose}

Three items of the outline this arc comes from need the same thing: "numbers as text: a counter ticking up to `1,204` or `40%`", "strings by formula: a color or kind chosen per copy", and a color under `frame`. Each was left open by an earlier brief. The sketch of 2026-11-24 settles them with one decision, a third kind of value, and puts it second of six arcs so the `frame` keys arc can stand on it. The small helpers ride along because they touch the same function table.

---

## Evidence {#evidence}

**[F01] A value is a number or a point.** `Bingo.Value` has two cases, `number` and `point` (`Sources/LivenKit/Bingo.swift` lines 10 to 12). **(verified)**

**[F02] The tokenizer already reads a quoted name.** A `'name'` is a `quoted` token and expression (`Bingo.swift` lines 57, 187, 345). It is used where a function takes a name that is not a value: `ease('name', f)`, the readers, `column(rows, 'field')`. Those calls are read before any value is worked out (the comments at lines 1444 and 1449). **(verified)**

**[F03] Three briefs left this open.** `liven-bingo-load-brief.md`: "There are ... no strings" [its B04] and "Choosing a color or a kind per copy by formula is not in this arc". `liven-bingo-math-brief.md`: "Colors and strings as values. Not decided". `liven-bingo-data-brief.md`: "`text = \"= $score\"` draws the number as Bingo writes it. A chart wants `40%` or `1,204`", naming the narrow string support "L11 ... not yet decided". **(verified, by reading the three briefs)**

**[F04] The helpers are missing.** `Bingo.functions` has `round`, `floor`, `mod`, `smooth`, `mix`, `clamp`, `spread` and `grid`. It has no `remap`, `fract`, `ceil`, `pulse` or `stagger`, and no function that gives text. **(verified, `Bingo.swift` lines 1405 to 1525)**

**[F05] A word from data is refused bare in a formula.** `Filler` fills every `$name` and refuses a word written bare in a formula (`Sources/LivenKit/Filler.swift` lines 44 and 116). **(verified that the refusal exists; what it does with a `$name` inside quotes was not read)**

---

## Decisions {#decisions}

**[B01] Bingo gets a third kind of value, a word.** A quoted literal in a value's place is a word: `'accent'`, `'#ff8800'`, `'Hello'`. Where a function reads a name that is not a value [F02], the quoted name stays what it is today. The alternative was a table on the key, `text = { value = "= …", format = "percent" }`; it solves labels and nothing else, and the color and the per-copy choice would each need their own device.

**[B02] What a word does.** `==` and `!=` compare two words. `if … then … else …` may give a word on both branches. `join(a, b, …)` gives one word of its parts in order, a number written as Bingo writes it. Arithmetic on a word is refused, and so is mixing kinds across the branches of an `if`.

**[B03] A key says which kind it takes, and refuses the others.** A formula on a key that takes text must give a word; on a key that takes a number or a point, a word is refused. The refusal names the key, what it takes and what the formula gave, as the number-or-point refusals do today.

**[B04] In this arc a word is worked out when the scene is read.** It may land on the paint keys (`color`, `fill`, `stroke`), `text`, `font`, `case`, `kind`, a draw's `pen`, an act's `ease`, and a `with` value handed to a prop. It may read `i` and `n`, so a color or a kind can differ per copy: `color = "= if i % 2 == 0 then 'accent' else 'ink'"`. Keys that name other things (`id`, `in`, `on`, `clip`, `each`, `prop`, `behave`) stay literal: the load resolves structure before values, and a name that a formula decides cannot be renamed by the app.

**[B05] `format(x, 'name')` gives a number as a word.** The names are `'count'` (`1,204`), `'percent'` (the value times 100, no decimals, `%`), `'whole'` (rounded, no separator), `'fixed1'` and `'fixed2'`. The separators are fixed, a comma for thousands and a point for decimals, whatever the Mac's region is, so a scene draws the same frames everywhere. This answers the data brief's L11 [F03].

**[B06] A color is a word, and `mix` takes two of them.** A word that names a role of the style's palette or is a hex color is a color where a paint key takes it. `mix('ink', 'accent', f)` gives the hex color `f` of the way between them, mixed in sRGB as a move's color change is. So a row of copies can run from one color to another when the scene is read, and the `frame` keys arc has its color function ready.

**[B07] A data word reaches a formula in quotes.** `'$name'` in a formula is the row's word as a word. A bare `$name` that holds a word stays refused [F05], with the refusal now saying to quote it.

**[B08] The helpers.** `remap(x, a, b, c, d)` carries `x` from the range `a…b` to `c…d`, not held; `fract(x)` is `x − floor(x)`; `ceil(x)`; `pulse(x, start, length)` is 1 from `start` up to `start + length` and 0 elsewhere; `stagger(gap)` is `i × gap` over the copies of an `each`, refused outside one as `spread` is.

**[B09] Everything that shows Bingo shows words.** `liven bingo` lists the new functions and says what a word is; `liven bingo --eval` prints a word in quotes; `docs/liven.md` documents all of it, which is how the assistant's instructions get it; the inspector shows a word-valued formula's value as it shows a number's. One example scene uses a formatted label and a per-copy color.

**[B10] The posted Shorts' frames do not move.** `./check-frames` must print `1149 frames, 0 differ`.

---

## Calls you have not seen {#unseen-calls}

- `join` is in [B02]; without it a label cannot read `Score: 1,204`. To leave it out, strike it there.
- The format names and their fixed separators are in [B05]; to add a name or follow the Mac's region, change it there.
- `kind` may be a formula and the keys that name other things may not [B04]; to narrow or widen the list, edit it there.
- Colors mix in sRGB [B06]; I did not read how a move mixes them, and the arc should match the move whatever it does.
- `pulse` and `stagger` have the signatures in [B08]; to change either, change it there.

---

## Open Questions {#open-questions}

- Whether `Filler` fills a `$name` inside a quoted literal today [F05] was not read. If it does not, [B07] is a small change to `Filler`; the decision stands either way.

---

## Non-goals {#non-goals}

- **A word under `frame`.** A color or a text that changes in each frame is the next arc, `liven-bingo-frame-keys`. Here a word is worked out once.
- **String functions.** No `upper`, `substring`, `length` of a word or pattern matching. `case` already sets capitals, and Bingo is not for text processing.
- **A `text = { value, format }` table.** Rejected in [B01].
- **Formats by pattern.** No `'#,##0.0'`. Five named formats; a sixth is one line.

---

## Exit {#exit}

An arc. First the value: the `word` case, a quoted literal as a value, `==`, `if`, `join` and the refusals, tested through `liven bingo --eval`. Then where a word may land at load [B04] and `'$name'` [B07]. Then `format` and color `mix`. Then the helpers. Then the listing, the reference, the inspector and the example, and `./check-frames`.

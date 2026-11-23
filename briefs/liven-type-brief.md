# Liven type: a Font section in the inspector, `case`, and handwriting worked out from the letters

**Purpose:** The inspector's Font field is a combo box of PostScript names, which is not how anybody chooses a font. And the two ways type can be written on are an edge traced round each letter, or a pen path somebody has to draw by hand; there is no way to ask for handwriting and get it.

---

## Purpose {#purpose}

The user asked, on 2026-11-22, after the fonts arc landed (`e054b32`), with two pictures: a Font section as Keynote and Phraso have it (a family pop-up; a typeface pop-up beside a size field with a stepper; a segmented case control; a Tracking field with a stepper), and Liven's Font field as it stands, a combo box listing `SnellRoundhand-Bold`, `STSongti-SC-Black` and so on.

> Font menu needs to be a proper Keynote and Phraso style piece. This: [the first picture]. Not this: [the second].
>
> We also need one more way to *trace* text, and that's a heuristic-driven scheme that mimics handwriting in the way a human would do it.

Two things are wanted. The inspector should choose a font the way a person does, by family and then typeface, with size, case and tracking beside it. And type should be able to appear as handwriting with no pen path drawn by anyone: the engine works out where a pen would go.

---

## Evidence {#evidence}

**[F01] The Font field is a combo box of PostScript names.** `ShapeFields.table["text"]` holds `ShapeField("font", "Font", .font)`, and `ShapePane` draws `.font` as a `ComboEntry` whose items are `ShapeFields.fonts(_:)`, every face's PostScript name, the scene's first, then the library's, then the Mac's (`Sources/LivenAppCore/ShapeFields.swift`, lines 122 to 128; `Sources/LivenApp/ShapePane.swift`, lines 116 to 123). **(verified)**

**[F02] The catalog already knows what a family pop-up and a typeface pop-up need.** `FontCatalog.Face` carries `name` (the PostScript name), `family`, `display` (the name a person reads), `place` (scene, library or Mac) and, internally, `style` ("Regular", "Bold"); `FontCatalog.faces` lists every face once, nearest place first (`Sources/LivenKit/Fonts.swift`). `style` is not public. **(verified)**

**[F03] A text shape's keys are `text`, `font`, `tracking`, `align` and the paint keys, and its size is its box's height.** `Word` in `Sources/LivenKit/Shapes/Basic.swift` reads them; `tracking` is in thousandths of the size; the letters are as tall as the box, so the shape's `size` is the type's size. There is no key for case. **(verified)**

**[F04] Tracking and Align are generic rows today.** Tracking is `.number(-200...1000, step: 10, places: 0)` and Align a `.choice` pop-up, each a labelled row like any other field (`ShapeFields.swift`, lines 126 to 127). The inspector has no segmented control among its field controls (`ShapeField.Control`). **(verified for the table; that no segmented control exists among the pane's controls was read from the `Control` cases, and `PaneViews.swift` was not opened)**

**[F05] Type can be written on in two ways, and neither is handwriting without work.** A `draw` on a text runs the stroke round each letter's contours and fills the letter when they are whole; `write-on` is that as a move. `trace = "<id>"` shows a shape only under another shape's line, `trace_width` wide, as far as that shape's `draw` has reached, and the line is a `path` somebody draws or the assistant writes (`Scene.clip(_:_:_:)` and `traceShape` in `Sources/LivenKit/Scene.swift`; `docs/liven.md`, "Tracing a line"). **(verified)**

**[F06] The fonts brief ruled a derived centreline out.** `briefs/liven-fonts-brief.md`, Non-goals: "A centreline worked out from the font. Computing a glyph's middle line is large and unreliable where strokes join, and single-line fonts are not what Core Text hands back." This brief reverses that. **(verified)**

**[F07] The pieces a derived pen path needs are in the engine.** `Word.glyphs(h:shown:)` gives one `CGPath` a glyph in reading order; `PathMeasure` measures and trims an outline by share of its length; the trace's reveal is a clip to a stroked path (`CGPath.copy(strokingWithWidth:…)`); `Guides` draws a path's points and a move's `along` over a still (`Basic.swift`, `PathMeasure.swift`, `Scene.swift`, `Guides.swift`). **(verified by reading; nothing was run)**

**[F08] A glyph's middle line can be had from a bitmap with Core Graphics alone.** Fill the glyph into a small bitmap, thin it to a one-pixel skeleton (Zhang–Suen thinning is the usual method), and take each skeleton point's distance to the edge as half the stroke's width there. This is knowledge of image processing, not a reading of this code, and nothing was built to try it. How well the skeleton of a high-contrast serif or a heavy display face reads is not known.

**[F09] Convert to Paths is gated on the font file's `fsType`.** `FontEmbedding` in `Sources/LivenKit/TextPaths.swift` refuses Restricted License embedding, Preview & Print as the most the file allows, and bitmap-only embedding, for every font the line is set in, before any outline is read. Drawing, `write-on` and `trace` are not gated, since they write nothing of the font into a file. **(verified)**

**[F10] The posted Shorts' frames must not move.** `CLAUDE.md` requires `./check-frames` to print `1149 frames, 0 differ` after any change to the engine. A text with a colour alone is drawn by the `CTLine` route for that reason (`Word.outlined(_:)`). **(verified)**

---

## Decisions {#decisions}

**[B01] The inspector's text fields become a Font section laid out as the user's picture has it.** Under a "Font" heading: a family pop-up at full width; a typeface pop-up with a size field and stepper beside it; a segmented case control; a Tracking field with a stepper; and Align as a three-segment control. Text and the paint fields stay as rows around it.

**[B02] The scene file is unchanged by the pane: `font` still holds a PostScript name.** The pane shows what the name means. The family pop-up lists families, each set in itself, under This Scene, Shared and On This Mac, with "Style's Face" first, which takes the key away. The typeface pop-up lists the chosen family's faces by their style names and writes the chosen face's PostScript name. Choosing a family writes its regular face, or its first where it has none, which is the rule `FontCatalog.face(named:)` already follows. `Face.style` becomes public for this ([F02]).

**[B03] A font the catalog cannot place is shown, not hidden.** A `font` typed by hand, or one this Mac lacks, shows its written name in the family pop-up with a caution mark, and the typeface pop-up is empty. The combo box's typing is not kept: `&` in the prompt and the file itself are where a name is typed.

**[B04] The size field writes the text's `size`.** The letters are as tall as the box ([F03]), so the field is the box's height, with a stepper. It is the same value Arrange's Size shows; both stay, and either edits it.

**[B05] A text shape takes `case`: `upper`, `lower` or `title`.** The user chose to include it. With none, the text reads as typed. The engine applies it to the words before the line is set, so `type`, the outline, a `draw`, a `trace` and Convert to Paths all see the cased letters; the file's `text` is not rewritten. The segmented control shows AA, aa and Aa, and pressing the lit segment takes the key away. The "Spoken" segment of the user's picture is Phraso's and is not carried.

**[B06] A `draw` on a text takes `pen = "hand"`, and `enter = "handwrite"` is that as a built-in move.** It is the third way to write type on, between the two of [F05]: no pen path is drawn by anyone. `write-on` and `trace` stay exactly as they are, and a `draw` with no `pen` is today's.

**[B07] The engine works the pen's path out from each glyph, in a new `Sources/LivenKit/Handwriting.swift`.** Four stages: the glyph thinned to its middle line, with the stroke's width kept at each point ([F08]); the skeleton cut into strokes at its joins, short spurs pruned, a crossing passed through by the straightest way on; the strokes ordered and given a direction; and the draw's time shared among them. A glyph's pen path is worked out once and kept, since it depends on the font and the glyph and scales with the size.

**[B08] The heuristics are a hand's.** Strokes go left to right and top to bottom. A vertical is drawn downward and a horizontal rightward. A stroke that starts where the last one ended continues with no lift, which is what joins a script face. Dots and crossbars wait until the rest of the letter is done. Time is shared by length, with a short lift between strokes.

**[B09] The reveal is the trace that exists.** Each letter's fill shows only under the pen's line so far, stroked as wide as the letter's own stroke is there ([F07]), and a finished letter shows whole, so no sliver is left where the line fell short of an edge. Nothing new is clipped or composited.

**[B10] A letter the heuristics cannot read falls back to a wipe.** A glyph that yields no usable skeleton is revealed left to right across its box in its share of the time. Nothing is refused and no frame is empty. This is the answer to the unreliability the fonts brief named ([F06]), together with [B11].

**[B11] The derived pen path can be seen and corrected.** `still --guides`, `draw_frame`'s `guides` and the canvas draw it over the text. "Convert to Pen Path" writes it out as a hidden `path` with a `draw`, and a `trace` on the text that names it, as one undo step, so a letter the heuristics got wrong is mended by editing points. `liven` gets the same as a command, as `liven outline` stands beside Convert to Paths.

**[B12] Convert to Pen Path sits behind the licence gate; handwriting drawn live does not.** The user's answer: "yep. must respect licenses." A pen path is a line derived from the font's outlines, and writing it into a scene is refused wherever Convert to Paths is ([F09]), with the same words for the font and the reason. A `draw` with `pen = "hand"` renders frames and writes nothing of the font anywhere, as `write-on` and `trace` do, so it is not gated. Both connections' instructions say that a refused Convert to Pen Path is not worked round by writing the pen path by hand.

**[B13] Text with none of the new keys draws exactly as it does today.** `case` and `pen` are read only where written. `./check-frames` at `1149 frames, 0 differ` is the proof ([F10]).

---

## Open Questions {#open-questions}

- **How well the heuristics read real faces.** Script faces and even-weight sans faces are expected to write well; high-contrast serifs and heavy display faces have ambiguous skeletons ([F08]). Strips of a handful of faces, looked at, settle which fall back to the wipe too often and whether the thresholds for pruning and joining want tuning. It does not change what is built.
- **How wide the pen's line is.** [B09] says as wide as the stroke there. A fixed multiple of the local width, or one width a glyph, may look better where a stroke swells; a strip settles it.

---

## Non-goals {#non-goals}

- **A change to what `font` holds.** A family and a typeface as two keys were not chosen: the file keeps one PostScript name, and the pane derives the rest ([B02]).
- **A font panel, or the system's Fonts window.** The section is in the inspector, as the user's picture has it.
- **"Spoken".** It is Phraso's ([B05]).
- **Small caps, or case from the font's own features.** `case` changes the characters; OpenType features stay out, as the fonts brief left them.
- **Stroke order from a table of letters.** The order comes from the shapes by rule ([B08]), so it works on any face and any script the rules suit; no per-letter data is kept.
- **Handwriting for scripts written right to left or top to bottom.** The rules of [B08] are for left-to-right writing. Other scripts fall to whatever the rules make of them, or to the wipe.
- **A pen that varies its pressure or speed along a stroke.** Time is by length with lifts ([B08]); easing within a stroke is left for later.
- **A change to `write-on` or `trace`.** Both stay as they landed ([B06]).

---

## Exit {#exit}

**An arc**, `liven-type`. A shape for its first steps, in the order they depend on each other:

1. `case` on a text shape in the engine, with `./check-frames` at `1149 frames, 0 differ` ([B05], [B13]).
2. The Font section: the family and typeface pop-ups, the size field, the case segments, Tracking and Align, with a font the catalog cannot place shown as written ([B01] to [B04]).
3. The pen maker: middle line, strokes, order and timing, with the wipe for a glyph it cannot read, tested on recorded glyphs ([B07], [B08], [B10]).
4. `pen = "hand"` on a `draw`, the reveal, and `handwrite` among the built-in moves, with strips of several faces looked at ([B06], [B09], and both open questions).
5. The pen path in the guides, Convert to Pen Path in the app and from the command, behind the licence gate ([B11], [B12]).
6. `docs/liven.md` and `CLAUDE.md` for all of it, and both connections' instructions.

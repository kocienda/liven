# Liven fonts: a face per text shape, `&` in prompts, and type as an outline

**Purpose:** A scene can choose only one face, through its style, and type is flat paint that nothing else can read. The user wants full font support: a way to name a font in a prompt, and type turned into paths so its appearance can be animated as if handwritten.

---

## Purpose {#purpose}

The user asked, on 2026-11-22:

> Let's add full font support.
> - I want some way to indicate a font in prompts, like maybe &<font>... with completions. would that work?
> - also want the ability to turn type into paths so we can animate the appearance of type like it's being handwritten. Make sense?

Three things are wanted. A text shape should be able to use any font, and a scene should be able to carry its fonts with it. The prompt entry should complete font names after `&`, as it completes moves after `!` and the cast after `@`. And type should be available as an outline, so that it can be drawn on, revealed as handwriting, and converted to path shapes.

---

## Evidence {#evidence}

**[F01] A scene has one face, set by its style.** `[type] font` is the only font key. `Style.font` defaults to `IBMPlexSans-Bold` and `Style.type(_:)` makes the `NSFont` (`Sources/LivenKit/Style.swift`, lines 40, 83 to 84, 114 to 120). A `text` shape reads `text` and `color` and nothing else (`Word` in `Sources/LivenKit/Shapes/Basic.swift`). **(verified)**

**[F02] A missing font is drawn in the system's bold face without a word.** `Style.type(_:)` ends `NSFont(name: font, size: size) ?? NSFont.boldSystemFont(ofSize: size)`. The reference says the inspector's Type section warns of a font the Mac does not have (`docs/liven.md`, about line 1214); nothing in the engine or `liven check` does. **(verified for the engine's fallback; that `liven check` is silent was read from the absence of any font test in `Sources/LivenKit`, not from running it)**

**[F03] Text is not an outline.** `Word.draw` calls `drawWord` or `drawWordStart` (`Sources/LivenKit/Shapes/Shape.swift`, lines 127 to 147), which draw a `CTLine` in one color, centered on the shape's origin, with the font's size the box's height. `Word` does not conform to `Outlined` (`Sources/LivenKit/Paint.swift`), so it takes no `stroke`, no gradient and no `draw`, and no `clip`, `along` or `op` can name it. **(verified)**

**[F04] The outline machinery text needs already exists.** `Outlined` gives an outline to a stroke, a clip, a boolean, a move `along` it, a `draw` and the guides. `Paint.stroke(_:_:w:h:drawn:)` trims the stroke to the share a `draw` has revealed through `PathMeasure.trimmed(to:)`, which runs the subpaths in order and does not run the jump between them (`Sources/LivenKit/Paint.swift`, lines 72 to 78; `Sources/LivenKit/PathMeasure.swift`, line 146). So an outline whose subpaths are a line's glyph contours in reading order draws on letter by letter with no change to `draw`. **(verified by reading; not run on glyph contours)**

**[F05] A `draw` leaves the fill alone, and refuses a shape with no outline.** `docs/liven.md`, "Drawing a stroke": "The fill is left alone: a filled `rect` keeps its fill while its outline draws round it. A shape with no outline, or one with no stroke, is refused." For type this would show every letter filled while its edge draws, which is not a write-on. **(verified)**

**[F06] A font's outline is the edge of each letter, not a pen's line.** A `draw` on glyph contours traces round each letter. Handwriting, where the letter appears along the stroke a pen would make, needs a centerline, which a font does not hold. This is knowledge of font formats, not a reading of this code.

**[F07] A hidden outline that other shapes name is already a pattern.** `SVGImport` writes a `clipPath` as "a hidden outline the clipped shapes' `clip` names" (`CLAUDE.md`, the layout of `Sources/LivenKit/`). A centerline path that a text shape names stands the same way. **(read from the project's own description; `SVGImport.swift` was not opened)**

**[F08] `&` is free, and a provider is one trigger.** `MotionCompletion` holds `!` and `CastCompletion` holds `@` (`Sources/LivenAppCore/MotionCompletion.swift`, line 39; `Sources/LivenAppCore/CastCompletion.swift`, line 26). A provider is an `UnderlingCompletionProvider` with `trigger`, `sections`, `items()`, `knows(_:)`, `isNameCharacter(_:)` and `previewFrames(for:side:scale:)`. A chip is drawn only for a name the provider knows (`UnderlingCompletion.chips(in:trigger:)` with a `knows` test, `MotionCompletion.swift`, line 154). **(verified)**

**[F09] A completion name cannot hold a space.** `CastCompletion.isNameCharacter` allows letters, digits, a hyphen, an underscore and a dot, "a space may not, since the word ends there". A PostScript name (`SnellRoundhand-Bold`) fits that rule; a family name ("Snell Roundhand") does not. `[type] font` already takes a PostScript name ([F01]). **(verified)**

**[F10] Moves resolve in three places, nearest first.** `MotionCatalog` finds a move in `moves/` beside the scene, then the library's `moves/`, then the built-ins, and `liven moves` prints the list (`CLAUDE.md`). The library folder holds `styles/`, `props/`, `pictures/`, `templates/` and `moves/`; it has no `fonts/`. **(read from the project's own description)**

**[F11] The posted Shorts draw type through `Style.type(_:)`.** `Word` and `Pill` both call `env.style.type(_:)` (`Basic.swift`, lines 154 to 156; `Sources/LivenKit/Shapes/Pill.swift`, line 51), and the `tug` look's face is the default. The frame rule in `CLAUDE.md` requires `./check-frames` to print `1149 frames, 0 differ`. Glyphs filled as paths may not match a `CTLine`'s pixels byte for byte. **(the call sites are verified; the pixel difference is an expectation, to be settled by `./check-frames`)**

**[F12] A font file declares its embedding permissions in its `OS/2` table.** The `fsType` field is a 16-bit value at byte offset 8. As recalled from the OpenType specification, and not checked against its text in this session: 0 is Installable embedding; `0x0002` is Restricted License embedding (the font must not be modified, embedded or exchanged without the owner's permission); `0x0004` is Preview & Print (embedding in documents opened read-only); `0x0008` is Editable embedding; `0x0100` forbids subsetting; `0x0200` is Bitmap embedding only (no outline data may be embedded). `CTFontCopyTable` with `kCTFontTableOS2` reads the table. The arc confirms the bit values against the specification before relying on them.

---

## Decisions {#decisions}

**[B01] Fonts resolve in one catalog: `fonts/` beside the scene, then the library's `fonts/`, then the faces installed on the Mac.** It is the order moves resolve in ([F10]), so a scene's own file wins and a scene folder carries its type with it. A font file found in either folder is registered for the process alone; nothing is installed on the Mac. The catalog is the engine's, in a new `Sources/LivenKit/Fonts.swift`, on Core Text alone.

**[B02] A `text` shape may name its face with `font`, and takes `tracking` and `align`.** `font` is a PostScript name or a family name, looked up in the catalog; without it the style's `[type] font` stands, as today. `tracking` spaces the letters and `align` says whether the shape's origin is the line's center (today's, and the default), its left or its right. The size stays the box's height ([F03]).

**[B03] `liven check` notes a font the catalog cannot find, and `liven fonts` lists the catalog.** A missing font is today drawn in another face with no word ([F02]). The note names the shape and the font; whether it fails the check or only notes follows what `check` does for a missing move. `liven fonts` prints the catalog's faces by where each was found, as `liven moves` prints the moves, and both connections' instructions carry its text or name the command, as they do for moves.

**[B04] `&` completes fonts in the prompt, as a third provider.** `&` is free ([F08]). The token is the PostScript name, which holds no space ([F09]) and is what `font` takes; the panel's row and the chip show the readable name ("Snell Roundhand Bold"). The sections are This Scene, Shared and On This Mac. A row's preview is the name set in its own face, one still frame. A sent prompt carries, for each `&name`, a line saying the face, its family and where it was found, as `!name` and `@name` carry theirs. `&` in ordinary prose stays text, since a chip needs a known name.

**[B05] The app shows a font where it shows a style's.** A text shape's inspector gains Font, Tracking and Align. Font files are members of the Cast under This Scene and Shared, with Add to Shared and Update from Shared carrying them, and a font file dropped on a part is copied into that part's `fonts/`.

**[B06] A `text` shape gives its glyph contours as a live outline, and stays text.** With an outline it conforms to `Outlined` and takes the shared paint keys, a `draw`, and a `clip`, `along` or `op` that names it ([F04]). The outline is of the letters shown, so the `type` act still works. The words stay editable; nothing is written into the scene but the keys.

**[B07] Text with none of the new paint or reveal keys draws exactly as it does today.** `font`, `tracking` and `align` alone stay on the `CTLine` route. Only a text shape that asks for a stroke, a gradient, a `draw` or a `trace` is drawn from its outline. This is what keeps the posted Shorts' frames still ([F11]), and `./check-frames` is the proof.

**[B08] A `draw` on text fills each letter as its outline completes, and `write-on` is that as a move.** The rule that a `draw` leaves the fill alone ([F05]) holds for `rect`, `disc` and `path` and is not changed. Text is the exception, written into the reference as such: the stroke runs letter by letter and a letter's fill appears when its contours are whole. `enter = "write-on"` is the built-in move for it, as `draw-on` is for a draw.

**[B09] `trace` reveals a shape under a centerline path as that path draws, and it lands in this arc.** The user chose both looks. A shape with `trace = "<name>"` shows only where the named path's stroke, `trace_width` wide, has been drawn so far, so letters appear along a pen's line ([F06]). The centerline is a `path` the user draws with the pen tool or the assistant writes, hidden as an SVG's clip outline is ([F07]), and its own `draw` acts set the timing. The mechanism is a clip, so it is read where `clip` is read and works on any shape a `clip` works on; handwriting is its use on text.

**[B10] Convert to Paths writes each glyph as a `path` shape in a group, and `liven outline` does the same from the command.** It is one way and one undo step, for morphing a letter or editing its points, which a live outline cannot offer. The group stands where the text stood and takes its name.

**[B11] Convert to Paths and `liven outline` refuse a font whose file restricts it.** The user's rule: "If we know that a license restricts the convert-to-paths operation, we should *refuse to do it*. Respect the licenses!" The machine-readable signal is `fsType` ([F12]). The operation is refused when the font declares Restricted License embedding, Preview & Print as its most permissive level (a scene with converted paths is an editable document, which that level does not cover), or Bitmap embedding only. It is allowed for Installable and Editable embedding, and for a font with no `OS/2` table, where nothing is known. The refusal names the font and the reason, in the app and on the command line, and the assistant's instructions say that it is refused and why, so it does not work round it by writing the outlines itself. The reference says in a line that a font's license may restrict more than its file declares, and that the choice of font is the user's.

**[B12] The live outline is not gated.** A `draw` or a `trace` on text renders frames from an installed or carried font, which is ordinary use, and writes no outline data into any file. Only the two operations of [B11] write a font's outlines out.

---

## Open Questions {#open-questions}

- **How a letter's fill arrives in [B08].** It may appear at once when its contours close, or fade in over a short tail. This is a question of how it looks, and seeing both in a strip settles it.
- **Whether `fsType` level 4 should refuse.** [B11] reads Preview & Print strictly, which is the conservative reading of the user's rule. If the specification's text, once checked ([F12]), supports converting under it, the user decides whether to allow it.

---

## Non-goals {#non-goals}

- **More than one line, or more than one face, in a shape.** Settled with the user: one line of one face per shape. Multi-line text, mixed runs, variable-font axes and OpenType features are left for later.
- **A centerline worked out from the font.** Computing a glyph's middle line is large and unreliable where strokes join, and single-line fonts are not what Core Text hands back. The centerline is drawn or written ([B09]).
- **The faces `pill`, `symbol` and the numerals draw in.** They keep the style's face or their own fixed one; `font` is a `text` shape's key.
- **A change to `[type] font`.** The style's face stays the default and its key is not renamed or widened.
- **A license dialog, or a database of licenses.** The app reads what the font file declares and refuses on that. It does not ask the user to affirm a license and does not look licenses up.
- **Installing fonts on the Mac.** A carried font is registered for the process and no further.

---

## Exit {#exit}

**An arc**, `liven-fonts`. A shape for its first steps, in the order they depend on each other:

1. The catalog, `font`, `tracking` and `align` on a text shape, the `liven check` note and `liven fonts` ([B01] to [B03], [B07]), with `./check-frames` at `1149 frames, 0 differ`.
2. The app's side of that: the inspector's fields, fonts in the Cast and the library's `fonts/` ([B05]).
3. The `&` provider, its previews and what a prompt carries ([B04]).
4. Text as an outline, the `draw` exception and `write-on` ([B06], [B08]).
5. `trace` ([B09]).
6. Convert to Paths and `liven outline`, behind the `fsType` gate, after the bit values are confirmed against the specification ([B10] to [B12], [F12]).
7. `docs/liven.md` and `CLAUDE.md` for all of it, and both connections' instructions.

<!-- tug-brief: 71e22e59 -->
# A Tug transcript as a reference

**Purpose:** Make Treatment from Reference… reads only images and movies, so an explanation written in Tug, with its diagram, cannot be made into a scene. The user wants it read, and wants its diagrams carried into Liven exactly.

---

## Purpose {#purpose}

The user asked that Make Treatment from Reference… "should be able to take a PDF, like this one... Especially, as in this case, when there is a diagram that was produced by Tug." The example was a Tug turn exported as a PDF: a `states` diagram of how Tug plans and builds work, its keyed table, and five paragraphs explaining it.

Reading the PDF turned out to mean reconstructing the diagram from its picture and its loose words. The user then asked whether the same turn exported as markdown "would have sufficient information in it to understand the full details of the diagram". It does, and the user settled on markdown: "Let's just do Markdown now. Defer PDF." They also agreed that the converter this needs should stand on its own, as `liven import` and an Insert item, because "Sounds useful."

---

## Evidence {#evidence}

**[F01] The PDF carries no diagram spec.** It is one page written by Quartz's `PDFContext`, with no embedded file, no metadata naming Tug and no `tugdiagram` text. What it does carry is vector text: every state name, label, table cell and sentence can be extracted, but not which label belongs to which arrow, which state hangs under which, or which lines are dashed. Read with `strings`, `mdls` and the page itself. **(verified)**

**[F02] Tug's markdown export carries the whole spec.** The same turn as `.md` holds the figure as a fenced `tugdiagram` block of JSON: `form`, `orient`, `title`, `start`, every state with `id`, `name`, `sub`, `tone`, `end`, `under`, `key`, `what` and `where`, and every transition with `from`, `to`, `label`, `tone` and `dashed`. The prose follows as headings, bold leads and paragraphs. Read from `~/Desktop/tug-session-lovely-halo-23649901-turns.md`. **(verified)**

**[F03] Liven's diagram fields are Tug's, minus the keyed table.** Liven's `states` form reads a state's `id, name, sub, tone, end, under` and a transition's `from, to, label, tone, dashed` (`StatesForm.stateKeys`, `transitionKeys`), and the entry's `title`, `start` and `orient`. `layers` reads a layer's `name, sub, tone, below, cells`, a cell's `name, sub, mono` and a crossing's `via, down, up` (`Layers.swift`). Those are Tug's names exactly, as `briefs/liven-diagrams-charts-brief.md` [B02] intended ("a Tug spec can be rewritten as a Liven one by rote"). What Liven lacks is `key`, `what` and `where`, which that brief's [B11] dropped on purpose. **(verified)**

**[F04] The example figure fits Liven's `states` form.** The main line runs sketch → brief → devise → review → implement → audit → joined (an end state). There are four side states, each `under` a main-line state, and two lanes back over the line. That is within Liven's budget for a vertical figure (seven down, one side state beside each, three lanes). Liven draws only `layers` and `states`; `flow`, `sequence`, `stack` and `tree` are refused as not drawn yet (`Diagram.swift`, `docs/liven.md` "Diagrams"). **(verified by reading; the converted figure has not been drawn)**

**[F05] A Liven `[[diagram]]` needs a box that Tug's spec does not have.** It needs `size`, the box it is laid out in, plus `at` or `on`, and takes an optional `id`. Tug's spec has no coordinates at all, and its `tugdiagram` and `motion` keys mean nothing to Liven. An unknown key on a Liven diagram is noted and left out, so the scene still draws. **(verified, `docs/liven.md`)**

**[F06] A markdown file on the prompt is a script today.** `Attaching.attachment(for:)` makes any text file a `.text` attachment, which is the narration's ("Narration" under its tile), never a reference. A reference is a picture on the prompt, or whatever file the menu item chose. **(verified, `Sources/LivenAppCore/Attaching.swift`, `Treatment.referring`)**

**[F07] `liven import` converts an SVG today and nothing else.** It takes one path and `--out`, writes a cast member's file through `SVGImport`, and prints what it could not carry. File ▸ Import SVG… is its counterpart in the app. **(verified, `Sources/liven/main.swift`, `LivenApp.swift`)**

**[F08] The reference reader and the treatment prompt know two kinds.** `ReferenceReading.Kind` is `image` or `movie`. `Treatment.prompt` describes a reference by its shots, their spans and the words heard in them, and the menu's panel allows `[.image, .movie]`. **(verified, `ReferenceReading.swift`, `Treatment.swift`, `DocumentWindowController.makeTreatmentFromReference`)**

---

## Decisions {#decisions}

**[B01] Markdown is the document a treatment reads; PDF is deferred.** A Tug transcript exported as markdown holds the figure itself [F02], while a PDF holds a picture of it [F01], from which an assistant could only guess the structure. Tug already exports the markdown, so nothing waits on Tug. PDF comes back as its own work if Tug's PDF export ever embeds each fence's spec, or if page pictures and text turn out to be wanted anyway.

**[B02] A reference may be a markdown document, a third kind beside image and movie.** Its reading is text alone: its headings and paragraphs in order, and each `tugdiagram` fence parsed as JSON. Nothing is recognized and nothing is rendered. The menu's panel allows markdown. Like every reference, the document is read for its story, and its look never reaches the scene (`briefs/liven-reference-treatment-brief.md` [B01]).

**[B03] On the prompt, a markdown file holding a `tugdiagram` fence is a reference; any other stays a script.** This keeps [F06]'s behavior for every script the user already drops, and makes a Tug transcript a reference without a question. Sent with nothing typed, it makes a treatment, as a picture does. Its tile reads "Reference". The rule is one test over the file's text, so the tile can say which it is before anything is sent.

**[B04] Liven translates a Tug figure itself, with no model: a converter in LivenKit.** It takes one Tug `states` or `layers` spec and writes the equivalent `[[diagram]]` TOML table. Fields carry over by name [F03]. `tugdiagram`, `motion`, `key`, `what` and `where` are dropped. Any other key carries over, so Liven's own reader notes it. An `id` is minted from the title in kebab case, made unique against the scene's names. `at` and `size` are the caller's to give [F05]. It is exact because it is rote, and it keeps the assistant from retyping names it could get wrong.

**[B05] A Tug figure in a form Liven does not draw is named, never approximated.** For `flow`, `sequence`, `stack` and `tree` [F04], the converter reports the form and the title and writes nothing. When Liven gains a form, the converter gains that form's translation.

**[B06] A document's treatment proposes its own shots.** A document has no timeline and no cuts. The document branch of `Treatment.prompt` sends the prose in order and asks for shots that follow its argument. Each converted figure is handed over as its ready `[[diagram]]` table, to be pasted unchanged into the shot that shows it. The treatment's shape, the stop before anything is drawn, and what a confirmed treatment becomes are all unchanged (reference-treatment brief [B03], [B07], [B08]).

**[B07] The prose becomes the script, made speakable.** A document has no heard words, so the confirmed treatment's script is its prose rewritten to be spoken, at the default rate. Markers quote it as they do now. Each dropped `what` [B04] is an exact sentence about one state or cell, and the prompt offers it as that part's narration, the line said while the part is lit. A thing stands `on = "<id>/state-<n>/box"` while it is spoken. `where` is not offered; a file path has no place in a video.

**[B08] The converter is also `liven import <file>.md`.** Given markdown, `import` prints each drawable figure's `[[diagram]]` table to standard output, or writes them to `--out` when it is given. It then prints a line for each figure it could not draw [B05]. Without `--out`, `at` and `size` are a 1080 × 1920 frame's center and its box less a margin, the default frame. An SVG goes on exactly as before [F07].

**[B09] The converter is also Insert ▸ Diagram from Tug….** It chooses a markdown file and inserts one drawable figure as a `[[diagram]]` at the frame's center, sized to the frame less a margin, as one undo step. When the file holds several drawable figures, a sheet lists them by title and the user picks one. A file with none says so and inserts nothing, naming any figure it could not draw.

**[B10] This reverses two non-goals of `briefs/liven-diagrams-charts-brief.md`, and says so.** That brief ruled out "reading Tug's JSON specs as a file format" ("no importer is built") and "a movie made from a Tug explanation". The user now wants both. That brief's [B01] still holds, and [B11] below makes it binding here.

**[B11] The importer stays separate from Tug: no cross-project dependency of any kind.** This is the user's rule for this work. Nothing of Tug's is linked, vendored, fetched, run or read from disk: no Tug code, crate, tool, `tugtool` call, Tug checkout, Tug path or Tug app. Liven builds, tests and imports on a machine that has never had Tug. The converter reads the transcript's text alone, in Swift, on Foundation alone, and Liven owns its own reading of the `tugdiagram` format: the field names it accepts are written down in Liven's code and `docs/liven.md`, not taken from Tug. If Tug's format changes, Liven's reader is updated in Liven, or the two drift (diagrams brief [B14]); nothing in Tug is ever changed for Liven's sake. The tests' transcript is a fixture copied into `Tests/LivenKitTests/Fixtures/`, never read from outside the repo.

---

## Open Questions {#open-questions}

- **The margin around an inserted or imported figure's box.** [B08] and [B09] give the box as the frame less a margin. The number is found by drawing the example figure in the built-in looks.

---

## Non-goals {#non-goals}

- **PDF.** Deferred by the user [B01]. Reconstructing a diagram from page pictures and loose text was the first proposal and was set aside because it guesses what the markdown states.
- **Looking up the Tug session a transcript names.** The export's header names its session, and `tugtool session show` could return the fence. Ruled out by [B11]: it would tie Liven to Tug's tools, and the markdown already holds the fence.
- **Asking Tug to embed specs in its PDF.** A change to Tug, outside this repo, and only needed if PDF returns.
- **Key discs, the keyed table, or `where` in a Liven diagram.** Still dropped, per the diagrams brief's [B11]. A `what` is reused as narration [B07], never drawn.
- **Approximating Tug forms Liven does not draw.** A `flow` drawn as a `states` figure, or as hand-placed shapes, would claim a structure it does not have [B05].
- **Charts.** A `tugchart` fence in the transcript is left to the prose and the treatment. Liven draws no chart forms yet.

---

## Exit {#exit}

An arc. Its parts, in the order they depend on each other:

- The converter in LivenKit, depending on nothing of Tug's [B11], with tests that take the example transcript's figure, copied into the repo as a fixture, to a `[[diagram]]` that `liven check` reads with no notes, plus a `layers` spec and one form not drawn yet.
- `liven import` given markdown.
- The `.document` reading and the document branch of the treatment prompt, the menu panel's markdown type and the prompt's rule from [B03].
- Insert ▸ Diagram from Tug… with its picking sheet.

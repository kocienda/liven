<!-- tug-brief: fd03eb18 -->
# Text editing, files and references in the Script and the prompt

**Purpose:** Liven's two text editors, the Script and the assistant's prompt, fall short of the editing Tug's text card and prompt already have, the prompt cannot link an arbitrary file or name everything in the document, and two small surfaces draw wrongly. This brief settles what parity means, how a file gets into a prompt, and what `@` and `#` name.

---

## Purpose {#purpose}

The user's notes, from using the Storyboard and the Script on a real video:

- "Storyboards clip the thumb on the left."
- "The editor must allow scrubbing in the line number gutter to select whole lines. Look... you need to *seriously* look at all the features we added to the text card editor in /u/src/tug and bring parity to the script editor in Liven. Be sure that the message editor gets similar support."
- "We need a Text menu with commands to help with text editing. Again, see /u/src/tug."
- "We need a complete way to attach/link files in the message prompt just like we do in Tug."
- "Not Tug-related: we need a complete way to refer to script portions and scene names that goes beyond what we already have."
- Of the inspector's References rows: "Show me the file here! Icon and file name! Not truncated illegible path! Trim down the buttons to right-aligned icons with tool tips."

"Scene names" are the names of a breakdown's shots, as the Breakdown and the Storyboard list them.

---

## Evidence {#evidence}

**[F01] The Storyboard's pin is cut by its board's bounds.** `StoryboardPane` draws a board's length bar `side` = 2 pt in from the board's edge (`Sources/LivenApp/StoryboardPane.swift`, `private static let side: CGFloat = 2`), and draws the pin as a 10 pt dot centered on its place, with a selection ring 2.5 pt outside it. A pin at 0, which is every camera and footage board (`Storyboard.defaultFrame` returns the shot's first frame for a kind that is not drawn) and any shot Liven pins at its start, has more than half its dot outside the view. The user's screenshot shows boards 1, 3, 5, 7 and 10, all camera shots, with the pin cut. **(verified, read from the code and the screenshot)**

**[F02] The Script's ruler takes no mouse events.** `UnderlingScriptLineRuler` in `Sources/Underling/ScriptView.swift` is an `NSRulerView` that draws line numbers and overrides no mouse method. **(verified)**

**[F03] The two editors share no editing logic.** The Script is `UnderlingScriptTextView` (`Sources/Underling/ScriptView.swift`); the prompt is `EntryView` with its own text view (`Sources/Underling/EntryView.swift`), `EntryEditing` and `EntryGrammar`. Neither sets up find, and the app's menu bar (`Sources/LivenApp/LivenApp.swift`) is File, Edit, Insert, View, Format, Modify, Playback, Score, Window, Help: no Text menu, and Edit holds Undo, Redo, Cut, Copy, Paste, Select All and the Stage's items only. **(verified)**

**[F04] Tug's text card and prompt share one set of editing modules.** Under `tugdeck/src/components/tugways/` in `/u/src/tug`: `gutter-line-selection.ts`, `editor-tab-key.ts`, `editor-comments.ts`, `editor-line-breaks.ts`, `editor-quote-lines.ts`, `editor-smart-quotes.ts`, `editor-gremlins.ts` and `editor-find-engine.ts` serve both `TugTextCardEditor` and the prompt's `TugTextEditor`. **(read by a survey of the source; nothing was run)**

**[F05] Tug's gutter gestures.** `onGutterMouseDown` in `gutter-line-selection.ts`: a press on a number selects the whole line with its break (the last line to the document's end); a drag extends line by line in either direction, the moving end under the pointer; past the top or bottom edge a 33 ms timer keeps extending while the pointer is held; Shift-click extends the existing selection; Control-click and other buttons pass through. A wrapped line has one number, on its first row. **(surveyed)**

**[F06] Tug's Text menu is twelve commands.** `MenuBarBuilder.swift` lines 436–483, third in the menu bar after File and Edit, laid out after BBEdit's; the chords are in `command-registry.ts`:

| Command | Chord | What it does |
|---|---|---|
| Make Uppercase | ⌥⌘U | the selection; nothing at a bare caret |
| Make Lowercase | ⌥⌘L | its twin |
| Un/Comment Lines | ⌥⌘/ | the language's line comment; disabled where it has none, markdown among them |
| Un/Comment Block | ⇧⌥⌘/ | `<!-- -->` in markdown |
| Add Line Breaks | | the soft wraps of the touched lines made real newlines, trailing space dropped at each |
| Remove Line Breaks | | each touched paragraph's lines joined by one space, blank lines kept; a bare caret takes its paragraph |
| Educate Quotes | | straight to curly, over the selection or the whole text, skipping fenced and inline code |
| Straighten Quotes | | the reverse |
| Increase Quote Level | ⌘' | `> ` on every touched line, nesting on repeat |
| Decrease Quote Level | ⇧⌘' | one level off |
| Strip Quotes | | every level off |
| Zap Gremlins | | control and zero-width characters deleted, the odd spaces made plain spaces |

"Touched lines" are every line the selection covers, a selection ending at column 0 not taking that last line. Each command is one transaction, so one undo. All twelve work in the prompt too. **(surveyed)**

**[F07] The rest of Tug's editing.** Tab indents the selected lines, Shift-Tab outdents, and Tab at a caret inserts to the next stop, with soft tabs and a tab width as settings. From the editor's keymap, in no menu: move line up and down (⌥↑ ⌥↓), duplicate line (⇧⌥↑ ⇧⌥↓), delete line (⇧⌘K), outdent and indent (⌘[ ⌘]); in the prompt ⌥↑ and ⌥↓ are history. Find and replace is one bar over one engine: Find… ⌘F, Find Next ⌘G, Find Previous ⇧⌘G, Use Selection for Find ⌘E, Find and Replace… ⌥⌘F, Replace ⌥⌘G, Replace All ⌥⇧⌘G, with case, whole word and regex kept app-wide, a count with the current match, and Replace All one undo step. Edit has Copy as Plain Text ⌥⇧⌘C, Paste as Quote ⌥⌘V and Paste as Plain Text ⌥⇧⌘V, and Undo and Redo name what they undo (Typing, Paste, Cut, Delete, Drag). The context menu is spelling guesses with Ignore and Learn, Look Up, the clipboard items, Select All. The text card alone has a full-line highlight of the current line, spaces and tabs shown on request, and a status bar with the caret's line and column and counts of lines, words and characters. **(surveyed)**

**[F08] What Tug's editor does not have.** No go to line, no multiple cursors, no bracket-match highlight, no auto-pairs, no live spelling underlines, no sort lines. **(surveyed: searched for and not found)**

**[F09] How Tug links a file.** An atom is one character (U+FFFC) in the text with a parallel record of its kind, label and value; it draws as a chip, is stepped over and deleted whole, is restored by undo, and is copied as plain text plus a private pasteboard type that pastes back as a chip. Four doors insert one: `@` with completion, a drop from the Finder with a caret drawn where it will land, paste, and Session ▸ Insert File… (⇧⌘I), an open panel taking several files. Completion: an index of the project honoring `.gitignore` and a secret filter (`.env*`, `*.pem`, `*.key`, `id_rsa*`, `id_ed25519*`, `secrets.json`, `credentials.json`, `.aws/credentials`, `.npmrc`, `.ssh/**`); eight rows; with nothing typed the top level; fuzzy scoring in which a match in the file's name always beats one in the path alone, a query holding `/` is matched against the whole path, and shorter paths win ties; the matched letters marked; Tab on a folder descends and keeps the list open; a query starting `/` or `~` lists that folder on disk; trailing punctuation is left out of the query; moving back into a typed `@token` reopens the list. A file is sent as its path in backticks and never read into the message; a picture is sent as an image block, downsampled to 2576 px on its long edge and 5 MB encoded. In the transcript the chip stays a chip, opening its file, with Show in Finder, Copy Path and Insert into Prompt in its menu. No line ranges on a file atom. **(surveyed)**

**[F10] Liven's prompt takes three kinds of file, on a row.** `Attaching.attachment(for:)` in `Sources/LivenAppCore/Attaching.swift` takes a text file as a script, a file with sound as a take and an image as a reference picture, and refuses the rest. They stand as chips in `UnderlingAttachmentRowView` above the text; a drop or a paste of files on the text goes to the same row (`EntryView.onFiles`). A sent script or take becomes the scene's narration (`Narrating`), and a picture sent with nothing typed makes a treatment (`Treatment`). **(verified)**

**[F11] The prompt's four completion characters.** `@` the cast (`CastCompletion`), `!` moves, behaviors and curves (`MotionCompletion`), `&` fonts (`FontCompletion`), `#` the script and the shots (`ScriptCompletion`). Each provider has one trigger (`UnderlingCompletionProvider.trigger`). **(verified)**

**[F12] What `#` names today.** `#script`, `#script:12`, `#script:12-18`, `#script:some words of it#`, and `#<shot>` (`Sources/LivenAppCore/ScriptCompletion.swift`, `ScriptMentions`). A mention that names nothing refuses the prompt. Lines are named by number, so a mention made before an edit to the script names other words after it. **(verified)**

**[F13] The API connection has no file tool.** Claude Code reads a path with its own tools; the Anthropic API connection's tools are `draw_frame`, `take_member`, `list_fonts`, `evaluate_formula`, `trace_values`, `read_narration`, `write_member`, `draw_cast_member`, `write_treatment` and `write_script`. **(verified from the project's own layout notes; the tool list was not re-read in `AnthropicAPI`)**

**[F14] The References rows.** `DocumentPane` (`Sources/LivenApp/DocumentPane.swift`, lines 137–151) draws each referred file as its written path with `Open` and `Remove` as two titled `LiveButton`s and `Add…` beneath. In the user's screenshot the path reads `../../…–1.liven`. **(verified)**

---

## Decisions {#decisions}

### The two fixes

**[B01] The bar is inset by the pin's ring.** The board's length bar stands in from both edges by the radius of the pin's selection ring, in what is drawn and in the hit test, so a pin and its ring are whole at 0 and at the bar's end. The bar's geometry is the engine's (`StoryboardSheet.bar`), which is also the sheet's; the inset is the pane's, and the sheet is checked for the same cut and left alone where it has room.

**[B02] A referred file is shown by its icon and its name.** Each References row is the file's own icon, its file name in the body face, whole, truncated only where the name itself is longer than the row, and at the row's right two small icon buttons, Open and Remove, each with a tooltip. The path as written is the row's tooltip. A file that is not there is in the caution tone and its tooltip says so. Add… becomes a plus at the section's head, as the Cast's heads have. The rule behind it holds wherever this brief shows a file: icon and name, never a path truncated in the middle.

### Text editing

**[B03] One set of editing logic, in Underling, serves both editors.** Each command is a function from text and selection to an edit, with no window, tested in `Tests/UnderlingTests/`; the Script's text view and the prompt's both apply the edits it returns. This is Tug's own arrangement ([F04]) and it is what makes "the message editor gets similar support" true by construction rather than by a second implementation.

**[B04] Parity is everything Tug's editor has, and nothing it lacks.** In: the line numbers' selection ([F05]) in the Script, and in the prompt behind a line-number setting that is off by default; Tab and Shift-Tab on lines with soft tabs and a tab width as settings; the line keys; find and replace; the three Edit variants and named undo; Tug's context menu, with the Script's own items after it. In the Script alone: the current line highlighted, spaces and tabs shown on request, and a status line of the caret's line and column and the counts. Out, because Tug has none ([F08]): go to line, multiple cursors, bracket matching, auto-pairs. Out, because a script is one markdown file: folding, per-language highlighting, the file type and line ending popups. The user agreed to both exclusions.

**[B05] The prompt keeps what is its own.** Tab and Shift-Tab still carry its lists and quotes where it has them now, Return still sends, and ⌥↑ and ⌥↓ stay history, as in Tug's prompt.

**[B06] A Text menu after Edit, with Tug's twelve commands on Tug's chords.** The commands and chords of [F06], in that order, each reaching whichever text editor has the keys and each one undo step, the items disabled where none has. Un/Comment Lines is disabled in both editors, markdown having no line comment; Un/Comment Block is the one that matters in a script, since `<!-- -->` is how a line is kept from being spoken.

**[B07] The line keys are listed in the Text menu.** Move Line Up and Down, Duplicate Line, Delete Line, Shift Left and Shift Right stand in the menu under a rule, on the chords of [F07]. Tug leaves them unlisted in its editor's keymap; a command with no menu item is one nobody finds, and Liven's menus are built in AppKit, where listing one costs a line.

**[B08] Find and replace is one bar for both editors.** Edit ▸ Find's seven commands on Tug's chords ([F07]), the options kept app-wide, Replace All one undo step.

### Files in the prompt

**[B09] `@` is files.** `@` opens Tug's path completion ([F09]) and the cast's names leave it ([B14]). The user's call.

**[B10] A link in the text and an attachment on the row are two things, and both stay.** A file linked in the text is only named: the assistant is told where it is. A file on the row changes the scene as it does today ([F10]): a script or a take becomes the narration, a picture is a reference and makes a treatment when sent alone. The user first chose one mechanism for everything, then, shown that it would need new doors for the narration and the treatment, chose to keep the row.

**[B11] Where a file lands decides which it is.** Typed with `@`, chosen in Insert File… (⇧⌘I), or dropped or pasted on the text: a link at the caret, any file. Dropped on the row or chosen with the row's paperclip: an attachment, a script, a take or a picture, anything else refused there with the reason and offered as a link. While a file is dragged over the sidebar the row shows itself as a drop target and says what it would do with that file ("Narration from take.m4a", "Reference picture"), so the choice is seen before the drop. This changes one thing from today: a take dropped on the prompt's text is a link, and the row is where it becomes the narration.

**[B12] Naming a file works as well as in Tug.** The user's condition on [F13]: "we need to do better at letting me specify linked file paths then! Tug does this fine." So the whole of [F09]'s completion is in scope, over the scene's folder, every folder its `refer` reaches and the library: the index with `.gitignore` and the secret filter, the fuzzy ranking with the name before the path, eight rows, the matched letters marked, Tab into a folder, `/` and `~` for any file on the Mac, the list reopening on a typed `@path`, trailing punctuation left out. A row is the file's icon, its name, and its folder in the quieter tone; a chip is icon and name with the whole path its tooltip. A link is Tug's atom: one character, deleted whole, stepped over by the arrows, selected by a double-click, restored by undo, copied and pasted as a chip. What is sent is the path in backticks, which Claude Code reads; through the API connection a linked text file is sent as its text, a picture as a picture downsampled to Tug's limits, and anything else refuses the prompt with the reason before it goes. A picture pasted with no file behind it is kept beside the scene's transcript and linked like any other. In the transcript a chip stays a chip: a click opens the file, a scene or a cast member in Liven and anything else in its own app, and its menu has Show in Finder, Copy Path and Insert into Prompt.

**[B13] The row is made to look great.** The user's words. It becomes a strip of tiles under the text beside a paperclip at the entry's edge, absent while empty. A picture is its thumbnail; a take a sliver of its waveform with its length; a script a page with its first words and its count of lines. Each tile says its file's name, whole, and its role in the quieter tone, Narration or Reference. A tile's ✕ shows under the pointer, Delete removes the selected tile, and a click opens a preview: a picture full size and paged by the arrows, a take played, a script read. A tile still being read pulses until it is ready; a refused file says why in place and never joins the row. A sent prompt keeps the same strip, read-only, under its text in the transcript.

### References

**[B14] `#` names what is in the document: the cast, the script and the shots.** The cast's names move from `@` to `#`, beside the script and the shots that are there now ([F11]), in three sections, Cast, Script, Shots. The user's call: "all three". Where a cast member and a shot share a name the list shows both and the chip remembers which was chosen, so a sent prompt is never ambiguous. Every place that tells the assistant or the user that `@` names a cast member, the entry's keys, the instructions of both connections, the reference, is changed with it.

**[B15] References go beyond what `#` does today, for the script and the shots.** Added to [F12]: a heading of the script and the section under it (`#script:Lede`); a run of shots (`#open..numbers`); a shot's parts, its words, its note, its markers; and a shot's chip carries the shot's picture, the board the Storyboard draws, with its span and its words, so the assistant sees the shot it is asked about. By gesture as well as typing: lines dragged from the ruler, a selection in the Script (Edit ▸ Mention Selection, which exists), a head in the Script, a board of the Storyboard, a row of the Breakdown, each dropped on the prompt as its chip. A chip in the transcript goes to what it names: the lines in the Script, the shot on the Storyboard.

**[B16] A mention of the script's lines survives an edit.** It is kept as the words it covered, so a chip made before an edit names the same stretch after it; where the words are gone the prompt is refused, as a mention that names nothing is today. A line number is an address that goes stale the moment a line above it moves ([F12]), and a refusal is better than a prompt about the wrong lines.

### Order

**[B17] Five arcs, in this order.** The two fixes ([B01], [B02]); the shared editing logic with the ruler's selection, the Tab and line keys ([B03]–[B05], the keys of [B07]); the Text menu and find ([B06]–[B08]); files in the prompt, with the cast's move to `#` and the row's new look ([B09]–[B14]); references ([B15], [B16]). The second is the base of the third, and the atom of the fourth is what the fifth's dragged chips are made of. The first depends on nothing and can land at once.

---

## Open Questions {#open-questions}

- **Where the file index lives.** Tug's is a feed of its own server process; Liven has none. Whether the index is built once per window and kept current by the file watching the app already has (`Watching`), or walked on each query, is a choice about cost on a large library that reading the code alone does not settle. It changes how [B12] is built, not what it does.
- **How an atom is held in an AppKit text view.** Tug's is one character with a parallel record in a web editor. In `NSTextView` the candidates are a text attachment with its own cell or an attributed run drawn as a chip, which is what the prompt's completion chips are today (`UnderlingCompletion.chips`). Which of the two carries a file's path through undo, copy and paste is to be found by trying both.

---

## Non-goals {#non-goals}

- **Renaming a Liven file from scene to movie.** The request stumbled on the word: a file is a scene, a breakdown's parts are shots, one kind of shot is `kind = "scene"`, and the user's own word for a shot was scene. The user said "Maybe we need to revisit this." It is a decision of its own and a large one, the word being in the engine's API (`loadDrawing(scene:)`, `SceneFile`, `SceneSchedule`), the exported type `com.kocienda.liven-scene`, 622 places in `docs/liven.md` and 299 source files. Nothing here depends on the answer: this brief says "shot" for a breakdown's parts, as the file and the app do today.
- **One mechanism for every file.** Considered and withdrawn by the user ([B10]): with no row, making a script or a take the narration and a picture a treatment each needed a new door.
- **Files joining `@` as a section after the cast.** The first proposal; the user gave `@` to files alone and moved the cast ([B09], [B14]).
- **A new character for the script and the shots.** Offered when the cast moved to `#`; the user chose all three on `#`.
- **Names of sprites, groups, markers outside a shot, states and stills in the prompt.** A misreading of "scene names"; not asked for.
- **Line ranges on a linked file.** Tug's file atom names a file and no lines ([F09]); the script's lines are named through `#`.
- **What Tug's editor lacks** ([F08]) and what a single markdown file has no use for ([B04]).
- **Setting the narration by a menu command or by a drop on the Sound channel.** Proposed only as the replacement for the row; with the row kept it is not needed.

---

## Exit {#exit}

**Five arcs** on this brief, in the order of [B17].

1. **The fixes.** The pane's bar inset with its hit test, checked against a pin at 0 and at the end, chosen and not; the References rows redrawn, with a missing file and a long name looked at.
2. **Shared editing.** The edits as windowless functions in Underling with their tests; the ruler's press, drag, Shift-click and edge scrolling in the Script; the prompt's optional ruler and its setting; Tab, Shift-Tab and the line keys in both, the prompt's own keys kept.
3. **The Text menu and find.** The menu and its routing to whichever editor has the keys, with the items' enabled state; the find bar in both editors; the Edit variants and named undo; the context menu; the Script's current line, invisibles and status line.
4. **Files in the prompt.** The atom, first, since the two open questions are both about it; then the four doors, the completion and its index, what each connection sends, the transcript's chips; the cast's move to `#` with every place that says otherwise; the row's tiles, its drop target and its previews.
5. **References.** The new mentions and what each carries, the shot's picture among them; mentions of lines kept as words; the drags from the ruler, the Script's heads, the Storyboard and the Breakdown; a chip's click going to what it names.

`docs/liven.md`, "The app", and the layout notes in `CLAUDE.md` are brought up to date in each arc for what that arc changes.

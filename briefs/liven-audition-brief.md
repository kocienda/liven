<!-- tug-brief: 20806447 -->
# Audition: a fourth editor for refining cast members

**Purpose:** Refining a cast member from the prompt today means opening it as a document of its own, one member at a time, with nothing to compare it against. The user wants a place in the movie's window to work on one member or several related ones by typing, see each change as it lands beside the member as it was, and throw the changes away when they go wrong.

---

## Purpose {#purpose}

The user asked for "a new middle pane, to go with the Stage, the Script and the Storyboard", a "cast authoring and improving view": "select a cast member, and type messages in the message pane on the left, and work specifically to refine and improve individual cast members, and perhaps even groups of related cast members, and see those changes happen live".

Three things were added as the shape settled:

- "Let me see a constant view of the *before* so it's easier to evaluate changes. This should include the feature to *discard* changes if they go off track."
- For a member of the External Cast: "Changes must populate across projects."
- The name is **Audition**.

---

## Evidence {#evidence}

**[F01] The window has three editors behind one switch.** `EditorHeader.Editor` is `stage, script, storyboard` (`Sources/LivenApp/EditorHeader.swift`), its segmented control set to 2 or 3 segments by `storyboarded`. `StateChoice.headed` and `StateChoice.storyboarded` (`Sources/LivenAppCore/StateChoice.swift`) say when the header and the third segment show; neither shows in a cast member's window. `WindowPart` (`Sources/LivenAppCore/WindowParts.swift`) names the Window menu's parts, ⌘0 to ⌘5 taken. `DocumentWindowController.show(editor:)` swaps the pane. **(verified)**

**[F02] A member is already drawn alone at any ground, size and form, with no window.** `CastMemberDocument.draw(_:in:look:bake:)` (`Sources/LivenAppCore/CastMemberDocument.swift`) draws a `SceneFile` in hand through `loadDrawing(castMember:text:…size:)`, on the manner's day or night ground or the movie's style, in the full form or a named `[form.<name>]`. It takes the text, so bytes that are not on disk can be drawn: the Before half needs no second file. `CastSheet.forced` (`Sources/LivenKit/CastSheet.swift`) forces a form at a height, which `liven sheet --sizes` uses for the 48 px and 24 px columns. **(verified)**

**[F03] The Storyboard is the pattern for a pane of pictures.** `StoryboardPane` (`Sources/LivenApp/StoryboardPane.swift`) is a collection view of cells whose pictures are drawn off the main thread and kept by a key, with a size slider at its foot, and its file's header says it "is built as the Cast's grid is". **(verified)**

**[F04] A request names one file, and the cast member rules are a whole branch chosen by one flag.** `PromptRequest` (`Sources/LivenAppCore/AIConnection.swift`) holds `scene: URL` and `castMember: Bool`; with the flag, Claude Code runs under `ClaudeCode.castMemberPrompt` and the API under its cast member system prompt and tools, each written for the one file `scene`. A movie's request runs under the movie's prompt, which already carries `casting` and `makingMembers`. There is no request that says "the movie's conversation, working on these member files". **(verified)**

**[F05] The API's member tools reach only the movie's own `props/`.** `write_member` resolves a name through `memberFile` and writes `props/<name>.toml` beside the movie, answering "Saved `props/<name>` beside the movie" (`Sources/LivenAppCore/AnthropicAPI.swift`, `writeMember`). `draw_cast_member` draws a member beside the movie. Neither can write or draw a file in the library. **(verified)**

**[F06] A prompt's undo step restores the movie's text and nothing else.** `PromptUndo` (`Sources/LivenAppCore/Prompting.swift`) holds one `before` string, the scene's. A member file the assistant writes during a movie's turn is not put back by Undo today. `FileWrite` (`Sources/LivenAppCore/Cast.swift`) is the existing value for one file's text before and after, either of which may be no file, with `apply` and `reversed`. **(verified)**

**[F07] A movie's own member wins by name, and a built-in is a real file in a signed bundle.** `CastMembers.expand` reads `props/` beside the movie before the style folder's and the fallback chain's; `Cast.builtInFile(named:scene:styles:)` gives a built-in's file under the app's resources. The Cast panel already has Add to External Cast and Update from External Cast on a member's menu (`Sources/LivenApp/LibraryPanel.swift`). **(verified)**

**[F08] Files are already watched and redrawn.** `Watching` (`Sources/LivenAppCore/Watching.swift`) and `CastMemberDocument.Setting.watched` drive a redraw when a watched file changes. A watch on files outside the movie's folder, the library's, exists for referred files (`Referring.named(by:)`). **(verified)**

---

## Decisions {#decisions}

**[B01] The editor is named Audition and is the fourth editor of a movie's window.** A fourth case of `EditorHeader.Editor`, a fourth segment after Storyboard, a `WindowPart` with Window ▸ Audition on ⌘6. It is offered for every movie and never in a cast member's window, as the header itself is ([F01]). The user chose the name over Screen Test.

**[B02] A roster of members is "on audition", a row a member, kept with the window and written in no file.** A member comes on by Audition in its Cast menu, on a selection of several members, or on a category's head, which brings the category whole; each brings the Audition up. A row's menu takes it off and offers Edit Cast Member, which opens the member's document as today. The roster is window state, like the Storyboard's size: what a movie's members are is the files, and who is being looked at is not a fact about the movie.

**[B03] Every row is two halves at all times: Before at the left, Now at the right.** Each half draws the member alone on one ground, the same way at the same sizes: the full form large, then the ladder at 240, 96, 48 and 24 px, each in the form a use that size would draw, then each pose of a rigged member. A gesture's press plays it in both halves at once. A member with no change yet shows its one picture across the row. The user asked for "a constant view of the before"; a toggle or a hold-to-compare was the first sketch and is replaced by this.

**[B04] Before is the member's bytes as it came on audition, pinned until Keep or Discard.** It is not re-pinned at each turn, so a run of prompts is judged against one picture. Before is drawn from the kept bytes through the text the draw already takes ([F02]). The bytes are kept under the app's folder in Application Support, keyed by the member's file, so a quit, a crash or a closed window leaves them, and a member that has kept bytes is back on the roster when its movie's window next opens.

**[B05] Keep and Discard are per row, with Keep All and Discard All at the pane's foot.** Discard writes the Before bytes back over the member's file, as one `FileWrite` ([F06]), and removes a member that was made new on audition. Keep makes Now the new Before. Taking a changed member off the roster, and closing the window with changed members, asks Keep or Discard first. Discard is the way back for a member's file; the prompt's own undo step stays what it is, the movie's text ([F06]), since an audition turn does not change the movie ([B08]).

**[B06] An External Cast member is edited in the library, in place.** The user's rule: "Changes must populate across projects." The row carries a line saying it changes every movie that uses it. A movie holding its own member of that name is not changed, as today ([F07]). Before and Discard matter most here, since nothing else undoes a write to the library.

**[B07] A Built-In Cast member is copied beside the movie at its first change.** The bundle's file is never written ([F07]). The copy is `props/<name>.toml` beside the movie, where it wins by name, and its Before is the built-in's bytes, so Discard removes the copy and the built-in draws again.

**[B08] An audition prompt goes in the movie's own conversation, under the cast member rules, for the roster's files.** No second transcript. While the Audition is up, the request says which members are on audition, each with its file's path and the part of the cast it is in, and carries the pane's picture, both halves, in the place of the Stage's frame; past six members the picture holds the first six and the rest go by name, as board pictures do. The instructions are the cast member branch's own words (`castMemberDrawing`, the drawing loop, `stillness`), widened from "the member" to "these members": draw them and nothing else, in the movie's manner, and leave the movie file alone. This needs a request that is the movie's but names member files ([F04]); the cast member document's own branch is left as it is.

**[B09] Both connections can write and draw every file on the roster, and no other member file besides those beside the movie.** Through the API, `write_member` and `draw_cast_member` resolve a name on the roster to its file wherever it is, the library included, and answer with where it was saved ([F05]). Through Claude Code, the roster's files are allowed for the turn's edits and the rest of the library is not. A built-in on the roster resolves to the copy [B07] makes.

**[B10] Now redraws when its member's file changes, off the main thread.** The roster's files are watched, the library's among them ([F08]), and pictures are kept by member, bytes, ground and size as the Storyboard keeps its boards' ([F03]). A file the engine refuses keeps its last picture, with the message `liven check` prints under it.

**[B11] The pane's foot holds a size slider and the ground.** The ground is the manner's own, or the movie's look, with day and night offered only where the manner has both ([F02]). Neither writes anything to a file.

---

## Non-goals {#non-goals}

- **Promoting an External Cast member to the Built-In Cast.** Deferred by the user ("this promotion seems problematic"). The built-in cast is the source tree's style folders, each name drawn in both manners with a contract the tests hold, so a promotion is a change to Liven's source and not a thing the app does to a library. It is taken up later by itself, if at all.
- **Editing on a canvas in the Audition.** The pane shows, plays, compares, keeps and discards. Hand edits, params and the inspector's panes stay in the cast member's own document.
- **A second conversation per member or per roster.** One movie, one transcript.
- **Changing the cast member document.** Its window, its prompt branch and its tools stay as they are.
- **Before as a toggle, or pinned at each turn.** Replaced by [B03] and [B04] at the user's word.
- **Copying an External member beside the movie before editing it.** Proposed and refused: the change is to reach every project ([B06]).

---

## Exit {#exit}

**An arc.** Its raw material, in an order that keeps each piece testable without a window before the pane exists:

- The roster and its kept bytes in LivenAppCore: who is on audition, Before by member, Keep, Discard as a `FileWrite`, a built-in's copy, what survives a quit.
- What a row draws, as a list of takes (form, height, pose) read from the member's file, each drawn through the existing cast member draw.
- The request: the movie's conversation naming member files, the instructions' widened words in both connections, the API tools resolving roster names, Claude Code's allowed files.
- The pane, built as the Storyboard's is, the fourth editor, the Window menu's item and the Cast's menu items.
- The prompt's context lines and the two-halves picture.
- `docs/liven.md`, "The app", and `CLAUDE.md`'s layout entry for the new files.

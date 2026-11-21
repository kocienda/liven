<!-- brief-skeleton v1 -->

# Clay's blocks, and a transcript that outlives its window

**Purpose:** After `liven-clay-brief.md`, the transcript shows what the AI said but only a one-line header for what it did, and the whole conversation is lost when the document closes. The user wants the response's blocks as Tug shows them, and wants a scene's transcript to survive.

---

## Purpose {#purpose}

From the user's notes of 2026-11-21, among what porting Tug's prompt and transcript means:

> blocks and formatting for the response content that come back from the AI

and, asked whether a scene's transcript should survive closing the document:

> yes. let's maybe put this in a Liven Application Support directory, eh?

The sketch they approved split the port in two: rows, markdown, the wave, the status bar and the end-state line first (`liven-clay-brief.md`), then tool blocks with their bodies and thinking blocks. This is that second part, with the saved transcript, and the last of three briefs from those notes. It lands after `liven-clay-brief.md`. It also completes `liven-names-stills-brief.md`: once the AI can draw a frame to check its work, the transcript should show the frame it looked at.

---

## Evidence {#evidence}

**[F01] After the Clay arc, a tool call and a thinking block are headers that do not open.** `liven-clay-brief.md` [B10]: a row with a state dot, the tool's name and target, or the word Thinking; and its [B03]: Clay's model already carries each tool call's name, target, input, result and state, and thinking's text, `Codable`. **(from that brief; true once it lands)**

**[F02] Liven's AI has a short list of tools.** Through Claude Code: `Read`, `Edit`, `Write`, and `Bash` for `liven check` and, after `liven-names-stills-brief.md`, `liven still` (`Sources/LivenAppCore/ClaudeCode.swift:46–66`). Through the API: `replace_in_scene`, `write_scene` and, after that brief, `draw_frame` (`AnthropicAPI.swift:41,55`). **(verified for today's; the additions from that brief)**

**[F03] Tug's blocks share one header and fold.** Surveyed in `/u/src/tug` on 2026-11-21 (by a delegated read; I have not opened these files myself): every tool block has the header `[lifecycle dot] Name target… <result badge> | [Copy] [⌄]`; the dot is the only colour and the only status signal (running, done, error, interrupted), pulsing while running; a live elapsed clock shows while the call runs; blocks mount collapsed, a collapsed block being its header alone with, where there is one, a notice band holding the first line of an error. Bodies are of kinds: terminal text, diff, file, JSON tree and others; an unknown tool falls back to the JSON tree. Thinking is a note on the same chrome: a label, a one-line preview when collapsed, Copy and fold; open while it streams, closed once the turn is committed. A fold animates its height. **(as surveyed)**

**[F04] A conversation is one Claude Code session or one API history, and neither is kept.** `ClaudeCodeConnection` makes a new `session = UUID()` each time it is made, starts it on the first prompt and resumes it after (`ClaudeCode.swift:46,262`); the API connection holds its message history in memory (`ToolLoop.history`). The app writes nothing to Application Support. The entry's drafts and histories are kept in the defaults, keyed by the scene's path (`PromptEntry`). **(verified)**

**[F05] A session's pictures are temporary.** Frames sent with a prompt, and the stills the AI draws, are in `<tmp>/Liven/<session>/`, removed when the app quits (`ClaudeCode.pictures`, `discardAllPictures`). **(verified)**

---

## Decisions {#decisions}

**[B01] A tool call is a block with Tug's header, folded by default.** In Clay: the state dot, pulsing while the call runs; the tool's name and its target; while it runs, an elapsed clock; when it ends, a short result ("3 lines", "passed", "failed"); Copy, which takes the call's input and result as text; and a chevron that folds and unfolds the body with an animated height. A failed call shows the first line of its error in a band under the header while folded [F03]. Clay knows the header and the fold; what a given tool is called and which body it gets comes from the host.

**[B02] Clay has three body kinds, and a host says which a call uses.** *Text:* a command and its output, monospaced, long output scrolling within a capped height. *Diff:* removed and added lines, marked and tinted, from an old and a new text. *Image:* a picture fitted to the body's width, opening at full size on a click. A call the host gives no kind is shown as text of its input and result. Three, and not Tug's seven or more, because Liven's tools need no others [F02]; a new kind is added to Clay when a host needs it.

**[B03] Liven maps its tools onto those kinds.** `Edit` and `replace_in_scene` are diffs of the scene before and after the call; `Write` and `write_scene` are diffs against what was there, or the text for a new file; `Read` is a header alone, its target the file's name; `liven check` is text, its header's result "passed" or the count of problems; `liven still` and `draw_frame` are images of the frame drawn [F02]. The header names the tool in Liven's words ("Edit scene", "Check", "Draw frame at 3 s"), not Claude Code's. An image block's picture is copied into the saved transcript's folder as it arrives, since its source is temporary [F05].

**[B04] Thinking is a folded note.** The label Thinking, a one-line preview of its text while folded, Copy and fold; its body is the thinking drawn as markdown. Open while it streams, folded when the turn ends [F03]. Where a connection reports that the model thought but gives no text, the note is a header alone.

**[B05] A scene's transcript is kept in Liven's Application Support folder and comes back when the scene is opened.** The user's choice. Under `~/Library/Application Support/Liven/Transcripts/`, one folder per scene, named by a hash of the scene's standardized path, holding the transcript as JSON (Clay's model is `Codable`), the pictures its image blocks show, and a small file naming the scene's path for a person looking in the folder. It is written when a turn ends and when the document closes. Opening the scene shows the transcript as it was, scrolled to its end.

**[B06] The conversation itself resumes, not only its picture.** The saved transcript carries what each connection needs to go on: the Claude Code session's id, so the next prompt resumes that session, and the API's message history. If Claude Code no longer has the session, the prompt starts a new one and a line in the transcript says the AI no longer remembers what came before. A turn that was running when the app quit is saved as stopped.

**[B07] The transcript follows the scene by path, and the user can clear it.** A scene saved under another name with Save As… starts with a copy of its transcript; a scene moved in the Finder starts empty, since nothing ties the two paths, and the old folder stays until cleared. The sidebar's menu has Clear Transcript, which empties it, forgets the session and removes the folder, after asking. Nothing of a transcript is ever written beside the scene or into it: a scene's folder holds what draws, and a conversation is the app's.

---

## Non-goals {#non-goals}

- **Tug's other body kinds** (JSON tree, file, search, agent) **and its thirty per-tool blocks.** Liven's tools need three [B02].
- **Sticky block headers and syntax colouring in code.** Not in the user's list; later if wanted.
- **Keeping a transcript in the scene file or beside it.** Rejected [B07].
- **Following a scene moved in the Finder.** It starts empty [B07]; bookmarks are not worth their weight here.
- **Syncing transcripts between Macs.**

---

## Exit {#exit}

**An arc** in this repo, the last of the three, after the Clay arc. Its shape, as raw material: the block header and fold in Clay [B01]; the three body kinds [B02] and thinking's note [B04]; Liven's mapping of its tools, with the image block showing a still the AI drew [B03]; then the saved transcript, its folder, its pictures and the resumed session, with Save As… and Clear Transcript [B05]–[B07]. Clay's logic is tested in `ClayTests` (a diff's lines, a header's result words, the fold's states); Liven's in `LivenAppTests` (the mapping, where a transcript is kept, what a save writes and a load restores, a lost session). `docs/liven.md`'s "The app" and `CLAUDE.md` are brought up to date. The proof is `swift test`, `./check-frames` printing `1149 frames, 0 differ`, and the built app: a prompt whose reply edits the scene, checks it and draws a still, each seen as its block, folded and unfolded; then the app quit and opened again on the scene, the transcript there with its picture, and a second prompt that the AI answers knowing the first.

<!-- brief-skeleton v1 -->

# Clay: Tug's prompt and transcript, native, down the window's left side

**Purpose:** Prompting in Liven is cramped and its transcript is poor: a strip along the window's bottom with the AI's words in a small folded text view. The user wants the whole of it moved to the left of the canvas at the window's full height, and wants the prompt and transcript experience Tug already has, rebuilt in Swift as a package other native apps can use.

---

## Purpose {#purpose}

From the user's notes of 2026-11-21:

> The prompt entry experience and transcript display from the AI is kinda bad. It's cramped. I think that maybe we should move this whole kit and caboodle to the *left* of the stage/canvas, so that it can be the full height of the window. Let's do that.

> The interaction and experience in writing prompts, and then reading the response from the AI in this transcript is also bad. We've spent *so much time* in Tug making this UI and UX good. We need to dig and and start porting that code and its behaviors to Swift so we can use it in full native apps.

They listed what that means: a single prompt entry at the bottom with the transcript above; markdown prompt input with its light text styling; icons and labels for *You* and the responding model; the wave animation while the model thinks; a Z2-like status bar, "simpler than it is in Tug, but let's lay it in"; blocks and formatting for the response; and Z1B end-state lines after each prompt and response.

The sketch made in reply was approved, "especially the build and packaging strategy", with a name asked for: "something *foundational*, like: Clay or Ground." And on whether a scene's transcript survives closing its document: "yes. let's maybe put this in a Liven Application Support directory, eh?"

This is the second of three briefs from those notes. It lands after `liven-names-stills-brief.md` and before `liven-clay-blocks-brief.md`, which fills in the tool and thinking blocks this one leaves as headers and keeps the transcript between launches.

---

## Evidence {#evidence}

**[F01] The prompt is a strip under the timeline.** `PromptView` (`Sources/LivenApp/PromptView.swift`, 440 lines) is pinned to the window's bottom between the library panel and the inspector: an editor three lines tall at rest, a toolbar with the connection's name and a round send button, one status line, and the exchange in a 150 pt text view behind a disclosure control (`exchangeHeight`). The library panel is a column down the window's left (`LibraryPanel`), toggled by the toolbar's Library item. **(verified, the code and the built app)**

**[F02] A turn is recorded as strings.** `Exchange.Turn` holds the prompt, `steps: [String]` (a few words each), one `reply` string, a state (running, finished, failed, stopped) and a thinking flag; `ConnectionProgress` is `.thinking`, `.saying(String)` and `.working(String)` (`Sources/LivenAppCore/Prompting.swift`, `AIConnection.swift:37–41`). No times, no token counts, no tool inputs or results. **(verified)**

**[F03] Both connections receive what a transcript needs and discard it.** Claude Code's stream-json carries `system` (session, model), `stream_event` with `content_block_start` and `content_block_delta` for text, thinking and tool use, `assistant` messages and a closing `result`; the reader turns a tool use into a phrase ("Editing the scene") and keeps the text (`ClaudeCode.swift:153–250`). The API's event stream and tool loop are read the same way (`AnthropicAPI.swift`). Usage and timing fields in those streams are not read today; that they are present in `result` and in the API's `message_delta` is my understanding of the two formats, to be confirmed against recorded streams in the tests' fixtures. **(the reading verified; the fields' presence not)**

**[F04] A document's conversation ends with its window.** The exchange lives with the open document. `ClaudeCodeConnection` makes `session = UUID()` when it is made (`ClaudeCode.swift:262`), the first prompt starts that session and later ones resume it; nothing is written for the next launch. The app uses no Application Support folder today. **(verified, grep)**

**[F05] The entry's keys, history, queue and draft are already Tug's.** `PromptEntry` (`LivenAppCore`) and `PromptView`: Return is a new line and Shift-Return or ⌘Return sends; Escape or ⌘. stops; a prompt sent while one runs waits; ⌘↑/⌘↓ at the text's edges and ⌥↑/⌥↓ anywhere walk history, keeping what is typed. **(verified)**

**[F06] Tug's Session card is web content, with no native twin.** Surveyed in `/u/src/tug` on 2026-11-21 (by a delegated read; I have not opened these files myself). It is React, CodeMirror 6, a markdown parser in WASM and CSS animation, shown in web views; `tugapp/` holds no native version of any of it. Its vocabulary is `tuglaws/design-decisions.md`, D97: the transcript list; per turn **Z1A** (the attribution row: icon, name, time), **Z1C** (the in-flight wave) and **Z1B** (the end-state line); **Z2**, the status bar under the list; then the prompt entry with its toolbar.

**[F07] What each Tug piece does, as surveyed.**
- *Rows:* no bubbles; a 36 px icon gutter and 4 px gap, then the body; "You" and the model's label ("Opus 4.8"), 16 px semibold; a 12 px muted timestamp. Row gap 16 px.
- *Entry styling:* GFM, no syntax character ever hidden: headings bold in a keyword colour, emphasis italic, strong bold, inline and fenced code in the mono face and a code colour, links in a string colour, quotes muted, `~~` struck through, list items hang-indented. The grammar is `tugdeck/src/lib/markdown-text-style-grammar.ts`, 237 lines.
- *Markdown:* paragraphs, h1–h3 at 1.25/1.15/1.05 em, lists, tables, code fences with a header (language, Copy), inline code, links, quotes with a 3 px rule, rules. Body 14 px at line height 1.6. While streaming, the text is rendered again as it grows, batched to one change a frame, only changed blocks rewritten.
- *Wave:* three bars, each `scaleY` on a shared 960 ms loop; states running, paused, stopped (rest pose), completed, aborted. Under the in-flight reply's body.
- *Z2:* cells of a 9 px uppercase mono label over a 12 px value: STATE (Idle, Sending, Waiting, Streaming, Working, Done, Error…), TIME (`Xm SSs`), CONTEXT (`123.4K / 200K`, caution at 75%, danger at 90%), and Tug's own JOBS and ARC.
- *Z1B:* `[badge] • <duration> • <N> tokens • [Copy]`, the badge OK, Interrupted or Error; durations as `850ms`, `4.2s`, `42s`, `3m 07s`; tokens as `950`, `12.3K`, `1.25M`. Only on a committed turn; the user's row carries a plain OK and Copy.
- *Scroll:* following the bottom is the resting state; a user's scroll up leaves it; returning to within 60 px of the bottom takes it up again.

**(as surveyed)**

**[F08] The wave's keyframes are already in Swift.** `Sources/LivenKit/Shapes/Wave.swift` holds `period = 0.96`, the bar and gap proportions and `tracks`, the stylesheet's keyframes per bar, taken from Tug's `tug-progress-wave.css`. **(verified)**

**[F09] Foundation reads markdown.** `AttributedString(markdown:)` (macOS 12 and later; the package's floor is 13) parses GitHub-flavoured markdown and marks block structure with presentation intents: paragraphs, headings, lists, quotes, code blocks with their language, tables. It is Apple's, so nothing is fetched. How it behaves on text cut off mid-construct, as a stream is, has not been tried. **(the API is known; streaming behaviour unverified)**

---

## Decisions {#decisions}

**[B01] The port is a target of its own named Clay, with no dependency on Liven.** The user's choice of a foundational name; Clay and not Ground, because `Style.Ground` is already a type in the engine. `Sources/Clay/` is a library product, AppKit and Foundation only, importing neither `LivenKit` nor `LivenAppCore`, with `Tests/ClayTests/`. It holds the transcript's model, the views and the logic under them. It lives in this repo until a second app wants it, and is written so that lifting it into its own package moves a folder and changes no line. Liven's own types meet it only in `LivenApp` and `LivenAppCore`.

**[B02] Clay is a rewrite of behaviours, not a translation of code.** Tug's card is web technology with no native twin [F06]; what crosses is what it does and its measurements [F07]. Where Tug's sizes are px they become points. The scope is the user's list; Tug's file atoms, typeahead, attachments, dictation, themes, sticky row headers and its full scroll state machine do not cross here.

**[B03] A transcript is turns of blocks, with times and tokens.** Clay's model: a transcript is turns; a turn has the user's prompt with its time, and the reply as blocks in arrival order, each text, thinking or a tool call (name, a short target, input, result, and a state of running, done or failed), with the turn's start, end, token count and outcome (finished, failed with words, stopped). The model is `Codable`. Liven's `Exchange` and `ConnectionProgress` are replaced by it: both connections report blocks, times and usage instead of phrases [F02], [F03], and the readers' tests gain recorded streams that carry them. What the window's own status line and undo step need (`PromptUndo`) is kept.

**[B04] The assistant is a sidebar down the window's left, full height; the library is its second tab.** Top to bottom: the transcript, the status bar [B09], the prompt entry. About 360 pt wide, resizable by its edge within limits, the width kept; hidden and shown from the toolbar and View. The canvas, the timeline under it and the inspector keep the rest, and the timeline takes back the height the strip had. The library, which is also on the left [F01], becomes the sidebar's other tab, Assistant and Library, chosen by a segmented control at the sidebar's head and by the toolbar; a prop still drags from it to the canvas. `PromptView` and the bottom strip go.

**[B05] The entry is one field at the sidebar's foot, with Tug's light markdown styling.** An `NSTextView` that grows with what is typed up to half the sidebar's height and then scrolls, styled as typed by a Swift port of Tug's grammar: headings, emphasis, strong, inline and fenced code, links, quotes, strikethrough and hanging list indents, no syntax character hidden [F07]. Its keys, history, queue and kept draft stay as they are [F05]; its toolbar keeps the connection's name and the send button, which is Stop while a turn runs with the queue's plus beside it. The placeholder stays "Say what to liven."

**[B06] A row is Tug's: an icon, a name, a time, then the body, with no bubble.** A 36 pt gutter with an SF Symbol, a person for the user and a sparkle for the model; "You", or the model's name as the connection reports it, shortened as Tug shortens it ("Opus 5.5"), else the connection's name; a muted timestamp, the send time on the user's row and the end time on the reply's. The user's prompt is drawn as markdown too. Sizes and gaps are [F07]'s.

**[B07] Replies are drawn as markdown blocks, parsed by Foundation.** Paragraphs, headings, lists, quotes, rules, tables, links, inline code, and code fences with a header carrying the language and a Copy button [F07], [F09]. While a reply streams it is parsed again as it grows, at most once a frame, and only the blocks whose text changed are rebuilt. If Foundation's parser proves unusable on a growing text, the fallback is to split the text into blocks ourselves at blank lines and fences and hand each closed block to it; that choice is made in the arc from what [F09] leaves unverified, and no parser is fetched either way.

**[B08] The wave shows under the in-flight reply, and each turn ends in a Z1B line.** The wave is three layers on Tug's loop, in Clay, with Tug's rest and stopped poses, shown from the send until the turn ends. Clay carries its own copy of the keyframes, since it cannot import the engine, and a test in `LivenAppTests`, which sees both, holds Clay's table equal to `Wave.tracks` [F08]. When a turn ends, the wave gives way to the line `OK • 42s • 12.3K tokens • Copy`, with Interrupted and Error in place of OK, Tug's formats for the duration and the count, a dash where a figure is unknown, and Copy putting the turn on the pasteboard as markdown. The user's row carries OK and Copy.

**[B09] The status bar has three cells: STATE, TIME, CONTEXT.** Tug's Z2 with its JOBS and ARC left out, as the user allowed. STATE is one word with a dot (Idle, Sending, Waiting, Streaming, Working, Done, Error, and Stopped); TIME is the running or last turn's length; CONTEXT is tokens used over the model's window, turning caution at 75% and danger at 90%, and shows the used figure alone where the window is not known. The host gives Clay the window's size for a model; Liven keeps a small table for the Claude models it offers.

**[B10] Tool calls and thinking are drawn here as one-line headers.** A tool call is a row with a state dot, the tool's name and its target ("Edit scene.liven"); thinking is a row saying Thinking. Neither opens. Their bodies, the fold, and the image, diff and text kinds are `liven-clay-blocks-brief.md`'s, which is why the model of [B03] already carries inputs and results.

**[B11] The transcript follows its bottom until the user scrolls away.** New content keeps the last line in view; a scroll up by the user stops that; coming back within 60 pt of the bottom, or sending a prompt, starts it again [F07]. Tug's full state machine is not ported.

**[B12] Type and colour come from one tokens value.** System fonts, the system's monospaced face for code, and semantic `NSColor`s, at Tug's sizes and spacing [F07], gathered in one struct a host may replace. This keeps Clay native in a native app and leaves a door for a theme later.

---

## Open Questions {#open-questions}

- **Whether Foundation's parser serves a streaming reply.** [F09] has not been tried on text cut mid-table or mid-fence. Settled in the arc's first step on the markdown, by feeding it a real reply a few characters at a time; [B07] names the fallback, so it changes how blocks are found, not what is drawn.

---

## Non-goals {#non-goals}

- **Tool and thinking block bodies, and keeping the transcript between launches.** The next brief's.
- **File atoms, typeahead, attachments, dictation, themes, sticky headers.** Tug has them; nothing here needs them yet [B02].
- **A fetched markdown parser or a web view.** The repo fetches nothing to build, and a web view is not the native port the user asked for.
- **Tug's fonts.** System faces [B12].
- **JOBS and ARC cells.** Tug's own [B09].
- **A change to what a prompt does.** The connections, their settings, what goes with a prompt and its undo step stay as they are; only what they report grows [B03].

---

## Exit {#exit}

**An arc** in this repo, after the names and stills arc. Its shape, as raw material: the `Clay` target and its tests, with the transcript model [B01], [B03]; both connections reporting into it, with recorded streams [B03]; the markdown question answered and the block renderer [B07]; rows, the wave and the end-state line [B06], [B08]; the status bar [B09]; the styled entry [B05]; then the sidebar with its two tabs and the bottom strip removed [B04], with headers for tool calls and thinking [B10] and the follow rule [B11]. Clay's logic that needs no window (the styling grammar's spans, block splitting, the formats for durations, tokens and stamps, the state word, the follow rule) is tested in `ClayTests`. `docs/liven.md`'s "The app" and `CLAUDE.md`'s layout describe Clay and the sidebar; `briefs/liven-prompt-brief.md` gains a line saying its strip was replaced here. The proof is `swift test`, `./check-frames` printing `1149 frames, 0 differ`, and the built app: a prompt through Claude Code watched from send to end, the wave running, the reply's markdown with a code fence and a list, the Z1B line with a real duration and count, the three cells moving, the library reached from its tab and a prop dragged from it.

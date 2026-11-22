<!-- brief-skeleton v1 -->

# The prompt: say what to liven, and an AI writes the scene

*The prompt strip along the window's bottom that this brief describes was replaced by the assistant sidebar of `briefs/liven-clay-brief.md`: the transcript, status bar and entry, drawn by Clay, down the window's left. What it says about the connections, the exchange and the entry's keys still holds.*

**Purpose:** A scene is made by writing a file by hand or by dragging shapes, and the fastest way one has ever been made is by a model writing the file from a sentence. The user wants that inside the app: a place to type what to liven, an AI that writes or changes the scene, and a settings panel that says how the app reaches the AI.

---

## Purpose {#purpose}

The user, on 2026-11-20, after the editing stage was briefed (`briefs/liven-editing-brief.md`):

> Also, finally, to be clear, I want a prompt entry area where I say what I want to *liven* (i.e. animate/visualize). Also, how do I get access to the AI the app needs?

Two ways to reach the AI were put to them: through Claude Code, already installed and signed in on their machine, or through the Anthropic API with a key. Their answer:

> both. we'll need a screen or panel in settings to configure the AI connection.

So three things are wanted: a prompt entry area in the app; two connections behind it, Claude Code and the Anthropic API; and a settings panel that configures the connection. `briefs/overture-app-brief.md` already holds the reason this is worth having ([B06] there): `chirp` was made from one sentence of the user's by a model writing a file, and the app must not remove that path. This puts the path in the window.

---

## Evidence {#evidence}

**[F01] The app already redraws when a model changes the file.** `Sources/LivenApp/Document.swift` watches the scene and every file it is drawn from, reloads on a change, and keeps the last good picture under a bar with the engine's message when the change does not read. Anything that edits the scene file on disk, the app shows. **(verified)**

**[F02] The app has no settings window.** Its two settings, the styles folder and a scene's bindings, are menu commands that write to a `Settings` struct over the app's defaults (`Sources/LivenAppCore/SceneLoad.swift:62`, `Sources/LivenApp/LivenApp.swift`). **(verified)**

**[F03] Claude Code is on this machine and runs without a terminal.** `~/.local/bin/claude`, version 2.1.325. `claude --help` gives `-p/--print` to answer and exit, `--output-format stream-json` with `--verbose` and `--include-partial-messages` for progress as it happens, `--permission-mode` (`acceptEdits` among its choices), `--permission-prompts none` so anything that would ask is denied, `--allowedTools` and `--tools` to limit what it may use, `--add-dir`, `--append-system-prompt`, `--model`, `--session-id` and `--resume`. `claude auth` has `login`, `logout` and `status`. **(verified, `claude --help` and `claude auth --help` on 2026-11-20; no prompt was run through it this session)**

**[F04] Tug is the model for driving it.** `/u/src/tug/tugcode/src/spawn-config.ts` finds `claude` on the `PATH` and then at `~/.local/bin/claude`, because an app launched from the Finder may not have the user's shell `PATH`; it removes `ANTHROPIC_API_KEY`, `ANTHROPIC_AUTH_TOKEN` and `CLAUDE_CODE_OAUTH_TOKEN` from the environment so the session uses the user's subscription; and it launches with `--output-format stream-json --input-format stream-json --verbose --include-partial-messages --permission-mode … --append-system-prompt … --add-dir … --settings …`. `/u/src/tug/tugrust/crates/tugcast/src/feeds/claude_auth.rs` reads the login from `claude auth status --json` (email, subscription type, auth method), drives `claude auth login`, and tells four states apart: not installed, signed out, signed in, and no answer. **(verified by reading both files; Tug's code is TypeScript and Rust and is read for its approach, not copied)**

**[F05] The Anthropic API is one HTTPS endpoint, and Swift has no official SDK for it.** `POST https://api.anthropic.com/v1/messages` with `x-api-key`, `anthropic-version: 2026-10-21` and a JSON body; `"stream": true` answers as Server-Sent Events. The current default model is `claude-opus-5-5`, at $4 per million input tokens and $20 per million output, with a 1M-token context and thinking always on; its effort defaults to `medium`; it refuses a forced `tool_choice`; and a request may be declined with `stop_reason: "refusal"`, for which the documented default is the `fallbacks: "default"` parameter under the beta header `server-side-fallback-2026-07-01`. A key is made in the Anthropic Console and is billed per use, apart from a Claude subscription. **(from the Claude API reference bundled with Claude Code 2.1.325, cached 2026-11-03; no request was sent this session)**

**[F06] A scene and its reference are small.** `Examples/chirp.toml` is 164 lines and `docs/liven.md` is under 500, so a whole scene and the whole reference fit in one request many times over. **(verified by line counts earlier in this work; tokens were not counted)**

**[F07] The engine can check a scene without drawing it.** `loadDrawing(…lenient: true)` and `Drawing.summary` are what `liven check` prints: what is in the scene and when, or the error with its line. `SceneFile` reads text and refuses with `TOML, line N: …`. **(verified, `Sources/liven/main.swift`, `Sources/LivenKit/Drawing.swift`)**

---

## Decisions {#decisions}

**[B01] The window has a prompt entry area.** The user's words above. It sits along the bottom of the document window: a text field that grows to a few lines, Return to send and Shift-Return for a new line, a button that is Send when idle and Stop while a request runs (revised 2026-11-20 on the user's word that "the prompt entry needs to be a lot more like the prompt entry component in Tug" and "we already have the behaviors for prompt entry that I want. In Tug.": the entry is Tug's, so Return makes a new line and Shift-Return or ⌘Return sends, the editor rests at three lines and grows upward to twenty, ⌘↑/⌘↓ at the text's edges and ⌥↑/⌥↓ walk the prompts sent before, a prompt sent while a request runs is queued behind it, the draft and the history are kept per scene, and the button is a round arrow that turns into a stop square), and above it the exchange for this document, newest last, each turn being what was asked and what the AI said it did, folded away by a disclosure control. While a request runs the area shows what the AI is doing as it arrives. A prompt on a scene with nothing in it makes the scene; a prompt on one with shapes changes it.

**[B02] There are two connections, Claude Code and the Anthropic API, and the prompt works the same through either.** The user's "both". One protocol in `LivenAppCore`, a connection, takes a prompt and a scene file and reports progress, a closing message and a failure; the prompt area knows nothing else about which is in use. A third provider is not designed for.

**[B03] The app has a Settings window, and its AI pane configures the connection.** The user's words above. Liven ▸ Settings… (Command-comma) opens a window with two panes: General, which shows the styles folder the menu already sets [F02] (the menu commands stay), and AI. The AI pane has a choice between the two connections and, under it, that connection's settings and its state in one line, with a Test button that sends one small request and says what came back.

**[B04] The Claude Code connection finds `claude`, uses the user's own login, and says which of four states it is in.** As Tug does [F04]: look on the `PATH`, then at `~/.local/bin/claude`, with a field in the pane to name another path; remove the three Anthropic auth variables from the environment; read `claude auth status --json`. The pane shows "Not installed" with where to get it, "Signed out" with a Sign In button that runs `claude auth login`, "Signed in as … · plan", or "No answer" with a Retry. A model popup offers Claude Code's own default and passes any other choice as `--model`.

**[B05] Through Claude Code, the AI edits the scene file itself and the app redraws.** The app runs `claude -p` in the scene's folder with stream-json output [F03], the prompt, and an appended system prompt that says what Liven is, which file is the scene, and where the reference and the checker are. It may read and edit files in the scene's folder and run the bundled checker, and nothing else: edits are accepted without asking, anything that would prompt is denied, and the tool list is limited to reading, editing and that one command. The app's watcher shows each change as it lands [F01]. A document keeps its Claude Code session while it is open, so "make the plug bigger" after "draw a cable" is one conversation.

**[B06] The app bundle carries what the AI reads and runs.** `Liven.app` ships `docs/liven.md` and the `liven` command inside it, put there by `Scripts/bundle-app.sh` and the Xcode project. Claude Code is pointed at both [B05], and checks its scene with `liven check` before it finishes; the API connection sends the reference and checks with the engine in process [B08].

**[B07] The API connection keeps its key in the Keychain and talks to the API with `URLSession`.** A secure field in the AI pane; the key is stored with Apple's Security framework, never in the defaults, a file or a log, and the pane shows only that one is set. Requests are plain HTTPS as in [F05], which keeps "nothing fetched to build". The model defaults to `claude-opus-5-5`, with a popup filled from the API's model list once a key is set; effort is sent explicitly as `high`; requests stream; `fallbacks: "default"` is on with its beta header, and the pane says so; a `refusal` is shown as the AI declining, not as an error.

**[B08] Through the API, the AI changes the scene with two tools the app carries out and checks.** The request carries the reference as a cached system prompt, the scene's text and the prompt. The model is given `replace_in_scene` (one exact stretch of the file's text for another) and `write_scene` (the whole file), chosen freely since a forced choice is refused [F05]. The app applies each to the text, reads the result with the engine [F07], and answers with the checker's summary or its error with the line, so the model corrects its own mistake; the loop ends when the model stops calling tools, or after a fixed number of rounds with a message saying so. Each accepted change is saved through `SceneFile`'s guarded save, so the picture updates as the work goes and a file changed by someone else meanwhile is not overwritten.

**[B09] The AI is told what the user is looking at.** With the prompt go the scene's path, the playhead's time, and the addresses of whatever is selected on the canvas (`shape[7]`, `group.cable`), so "make this one blue" means something. The selection exists once the canvas arc of `briefs/liven-editing-brief.md` has landed.

**[B10] A prompt is one undo step, and Stop leaves the file readable.** Undo after a prompt restores the scene's text as it was before the prompt was sent, by the editing brief's undo and under its rule that a file changed by someone else clears the stack. Stop ends the Claude Code process or cancels the request; whatever was already written stays and undo removes it. A request that fails says why in the prompt area, in the connection's own words (not signed in, no key, the API's error message), with a button to open the AI pane.

**[B11] With no connection ready, the prompt area says so.** On first use the app chooses Claude Code if it is installed and signed in, else the API if a key is set. If neither is, the prompt field is replaced by one line, "Set up an AI connection to use the prompt", and a button that opens the AI pane [B03].

**[B12] The proof is recorded streams, then one live prompt through each connection.** The parsers (Claude Code's stream-json lines, the API's Server-Sent Events), the request body, the tool loop of [B08] and the four login states of [B04] are plain logic in `LivenAppCore`, tested against recorded output with no network. Then, in the built app, on a copy of `Examples/hello.toml`: one prompt through Claude Code that adds a shape, seen on the canvas and in the file's diff with its comments intact, and undone back to the original bytes. The same through the API needs the user's key in the Keychain; with none set, that run is not made and the report says so plainly.

**[B13] The AI is sent a picture of the canvas.** The user, on 2026-11-20, answering this brief's one open question: "sure!" With each prompt goes one frame of the canvas at the playhead, drawn by the engine as `liven still` draws it, so the model can look at what it drew and "that looks crowded" means something. Through the API it is an image block in the user turn; through Claude Code it is a PNG written beside the scene's session (outside the scene's folder, so it is never mistaken for part of the scene) and named in the prompt for the model to read. It changes neither connection's shape [B02]; it is one more part of the context of [B09], and its cost in tokens is the reason it is a single frame at a modest size rather than several.

---

## Open Questions {#open-questions}

None. The one this brief was written with, whether the AI should see the picture, is settled as [B13].

---

## Non-goals {#non-goals}

- **Other AI providers, and Claude through Bedrock, Vertex or Foundry.** Two connections were asked for [B02].
- **An Anthropic SDK dependency.** There is none for Swift, and nothing is fetched to build [B07].
- **Keeping conversations between launches.** The exchange lives with the open document [B01], [B05].
- **Letting the AI run arbitrary commands or edit outside the scene's folder.** [B05].
- **Installing Claude Code for the user.** The pane says where to get it [B04].
- **Showing cost in dollars.** The API connection may show the tokens a request used; pricing changes and is not the app's to state.
- **Sound, and anything about `vhome`.** Settled in `briefs/liven-viewer-brief.md`.
- **SwiftUI.** AppKit only, the repo's rule.

---

## Exit {#exit}

**An arc**, in this repo alone, opened after the canvas arc of `briefs/liven-editing-brief.md` has landed, since it uses that arc's writable document, undo and selection [B09], [B10]. Its shape, as raw material: the Settings window with its General pane [B03]; the connection protocol and the Claude Code connection, with detection, login state and the stream-json reader [B02], [B04], [B05]; the bundle carrying the reference and the command [B06]; the prompt area wired to it, with progress, Stop and undo [B01], [B10], [B11]; then the API connection, with the Keychain, the request, the event-stream reader and the tool loop [B07], [B08]; then the context sent with a prompt, the picture of the canvas among it [B09], [B13]; then the runs of [B12]. `docs/liven.md`'s section on the app gains the prompt and the AI settings, and `briefs/overture-app-brief.md`'s status records it.

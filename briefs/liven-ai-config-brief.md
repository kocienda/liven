# Liven's AI: what it may run, how it is configured, and never a silent denial

**Purpose:** The assistant ran into Claude Code's permission wall mid-turn: a harmless command was denied automatically, the denial filled the transcript, and the turn was spent. Liven has no way to ask the user, no way to choose how much the AI may do, and only a four-item model pop-up. This brief settles what the AI may run, ports Tug's AI Model Settings (model, effort, mode) to AppKit, and adds the approval surface Tug has, so a call is never again denied without the user being able to say yes.

---

## Purpose {#purpose}

The user's report, on a screenshot of a reply to "roll two dice, having them land on 4 and 3 to make 7…": **"Pretty huge gap here."** The reply shows a step `Run cd /Users/kocienda/Mo…p -n -i "palette\|#" | head -40` marked **failed**, opened to Claude Code's full refusal ("Permission for this tool use was denied. It requires approval, and this session has no approval surface — nobody can answer a permission prompt here — so it was denied automatically…"), and then the model thinking again.

The user's direction: **"We may need to bring over the Tug way of configuring the AI"**, pointing at Tug's AI Model Settings (a Model list with descriptions and *Show Older Models*, an Effort slider from Low to Max, a Mode control of Default · Accept Edits · Plan · Auto · Bypass, shown both in Settings as defaults and per session from a chip under the entry). Then: **"I want a complete brief to cover this work so we don't trip over this again. Let's make a comprehensive fix now."** Comprehensive includes Tug's Default mode, which needs the approval surface.

---

## Evidence {#evidence}

**[F01] Liven runs Claude Code with nothing able to answer a prompt.** `ClaudeCode.arguments` (`Sources/LivenAppCore/ClaudeCode.swift`) passes `-p`, `--permission-mode acceptEdits`, `--permission-prompts none`, `--tools Read,Edit,Write[,Bash]`, and `--allowedTools` of `Read`, `Edit`, `Write`, the session's pictures folder, and only `Bash(<liven> check *)` and `Bash(<liven> still *)`. The prompt goes on standard input as plain text. Anything outside the allow list that would ask is denied automatically. **(verified, read from the code)**

**[F02] The denied call wanted things Liven could have allowed or supplied.** The command chained `cd <repo>; Liven.app/Contents/Resources/liven shapes; grep -n "liven" -A40 Sources/LivenKit/Style.swift | grep -n -i "palette\|#" | head -40`. It wanted the shape list (`liven shapes`, harmless, not allowed) and a built-in style's palette, which it went to the engine's source for because no allowed command prints a style. **(verified, from the screenshot and `liven`'s verbs: `render|still|check|shapes|export`, no style verb)**

**[F03] A chained command can never match a per-command allow rule.** Claude Code's refusal says so itself: "This Bash command contains multiple operations. The following part requires approval: cd …; Liven.app/Contents/Resources/liven shapes; grep …". Even a command that is allowed is denied when it is chained after a `cd` or piped. The instructions in `ClaudeCode.systemPrompt` never tell the model to run `liven` alone. **(verified, from the refusal text and the code)**

**[F04] The refusal is shown whole.** The failed step opened to Claude Code's paragraph of refusal, longer than the rest of the reply, in the tool block's text body. **(verified, from the screenshot)**

**[F05] Liven's model choice is a fixed four-item list.** `SettingsAIPane.claudeModels` is `Claude Code's default`, `Opus`, `Sonnet`, `Haiku`, stored as `ClaudeCodeModel` (`AIConnection.swift`) and passed as `--model`. It has no descriptions, no current models by version, no effort and no mode. **(verified)**

**[F06] `claude` 2.1.325 takes everything Tug's panel sets.** `claude --help` lists `--effort <level>` (low, medium, high, xhigh, max), `--permission-mode` (choices `acceptEdits`, `auto`, `bypassPermissions`, `manual`, `dontAsk`, `plan`), and `--permission-prompts` (`host` or `none`). **(verified, `claude --help` on this machine)**

**[F07] Tug takes its model list from Claude Code, never from a constant.** `tugdeck/src/lib/model-catalog.ts`: claude's `initialize` control-response carries `models[]` (value, display name, description, the effort levels each supports); Tug persists the last non-empty list and reads it back as the fallback, with "NO hardcoded seed" and an honest single *Default* row before any session has reported. Older versions of a family fold behind *Show older models* (`lib/model-picker-data.ts`, `foldOlderModels`). Effort levels follow the chosen model, and a model change clamps a stranded level **down** (`ai-config-editor.tsx`). **(verified, read from Tug's source)**

**[F08] Tug answers permission prompts over Claude Code's control channel.** `tugcode/src/spawn-config.ts` spawns claude with `--input-format stream-json` and `--permission-prompt-tool stdio`; `tugcode/src/session.ts` receives a `control_request` of subtype `can_use_tool` carrying the tool and its input, and answers allow or deny. `tugcode/src/capabilities.ts` parses the `initialize` response. Liven's prompt is plain text on standard input, so it can neither send `initialize` nor answer `can_use_tool` today. **(verified that the code exists and what it is named; the exact message shapes are Tug's to read, not reproduced here)**

**[F09] Tug's words for effort and mode.** From `ai-config-editor.tsx`. Effort: Low "Quick edits and simple tasks", Medium "Balanced thinking", High "Tricky bugs and harder tasks", Extra-High "The hardest problems", Max "Maximum thinking budget". Mode: Default "Prompts before edits and commands", Accept Edits "Auto-approves file edits", Plan "Read-only; plans without changes", Auto "Model approves or denies each call", Bypass "Runs all tools without prompts". **(verified)**

**[F10] The Anthropic API connection runs its own tool loop.** `AnthropicAPI.swift` offers the model only Liven's own tools (`draw_frame` and the file edit), with its model list fetched from the API. Claude Code's permission modes mean nothing there. **(verified)**

---

## Decisions {#decisions}

### What the AI may run

**[B01] The allow list carries every read-only `liven` verb the AI needs: `check`, `still`, `shapes` and a new `style`.** `liven shapes` lists what a scene can draw and changes nothing; refusing it was the immediate cause of [F02]. Allowing what is safe and useful keeps the AI off the approval path for its ordinary work in every mode.

**[B02] `liven style [name]` is a new verb that prints a style's values as TOML.** With no name it prints the scene's own style; with a name, a built-in (`tug`, `liven`) or a library style, resolved as the app resolves it (`--library`, as the other verbs take it). It is the honest answer to "what is this style's palette", the question that sent the model into `Style.swift`. It writes nothing. It is the engine's or the command's to own, so it lands in `Sources/liven/` over what `Style.swift` already holds. It is documented in `docs/liven.md` beside `shapes`, so the reference the AI reads first names it.

**[B03] The instructions tell the AI to run each `liven` command alone, and what each one is for.** `ClaudeCode.systemPrompt` gains one paragraph: run `liven` by its full path, one command per call, never after `cd`, never piped or chained, because a chained command is refused ([F03]); `shapes` lists the kinds and their keys; `style` prints a style's values; read the reference rather than the engine's source. This is what makes [B01] work in practice.

**[B04] A refused call is drawn as one line, with Claude Code's text folded under it.** The step reads, for example, `Run liven shapes · not allowed`, its header in the caution tone rather than failure red. The body holds the command and Claude Code's refusal, folded, for whoever wants it. A denial is a decision made by the mode or by the user, not an error in the tool, and it should not dominate the reply ([F04]). A denial the user made through [B11] reads `denied by you`.

### Tug's AI Model Settings, in AppKit

**[B05] One panel, the same three controls as Tug's, built in AppKit.** No SwiftUI, by the project's rule.
- **Title:** the summary line ("Opus 5.5 · High · Auto") and one line saying what the panel applies to.
- **Model:** a list (`NSTableView`). Each row has the display name over its description, a check on the current one, and older models folded behind a *Show Older Models* button.
- **Effort:** a stepped `NSSlider` with tick marks at only the levels the current model supports, labelled under it, with [F09]'s description of the level beneath.
- **Mode:** an `NSSegmentedControl` of Default · Accept Edits · Plan · Auto · Bypass, with [F09]'s description beneath. Bypass carries a one-line warning beneath it in the caution tone while chosen.

The panel's logic needs no window and lives in `LivenAppCore`, tested in `Tests/LivenAppTests/`: the catalog, folding older models, which effort levels a model supports, clamping effort down on a model change, the summary line, and the arguments each choice writes.

**[B06] The model list comes from Claude Code's `initialize` handshake and is kept; nothing is hard-coded.** As Tug does ([F07]): whenever Liven's connection to `claude` answers `initialize` with a non-empty `models[]`, Liven saves it in its defaults and reads it back for every later panel. Before any handshake has ever answered, the list shows one honest row, *Default*, and the panel says the list fills in once Claude Code has been reached. The status probe Settings ▸ AI already runs is one more place the handshake happens. The four-item `claudeModels` list ([F05]) is removed.

**[B07] Effort follows the model.** Only the levels the chosen model supports are offered ([F07]). Choosing a model that does not offer the current level moves it down to the nearest one it does, never up. The choice is passed as `--effort`. A model that reports no effort levels hides the slider.

**[B08] Mode is passed as `--permission-mode`, and Auto is the default.** The mapping:

| Liven | `--permission-mode` |
|---|---|
| Default | `manual` |
| Accept Edits | `acceptEdits` |
| Plan | `plan` |
| Auto | `auto` |
| Bypass | `bypassPermissions` |

Liven's allow list ([B01]) is passed in every mode, so its own verbs never ask. Auto is the default for new conversations: it lets a reasonable call through, such as the `grep` in [F02], without a prompt, and still refuses a dangerous one. Accept Edits stays available for anyone who wants today's behaviour. Bypass is offered because Tug offers it, with the warning in [B05].

**[B09] Settings ▸ AI holds the defaults for new conversations; a chip under the entry sets this scene's.**
- **Settings ▸ AI:** under Claude Code, the panel replaces the Model pop-up, titled as Tug's is, "Defaults for new conversations. Existing ones keep their settings."
- **The entry's toolbar:** the "Claude Code" label becomes a small two-line chip in Tug's style: "CLAUDE CODE" over the summary, for example "Opus 5.5 · High · Auto". Pressing it opens the same panel as a sheet on the document window, titled "Settings apply to this scene's conversation", with Cancel and OK.
- **Where a scene's settings live:** with its transcript, in `TranscriptStore`, so they survive relaunch and go with the scene's conversation (copied by Save As…, removed by Clear Transcript, which returns the scene to the defaults).
- **When a change applies:** on the next prompt, since each prompt is a fresh `claude` run resuming the session. A change made while a request runs waits for the next one.

**[B10] The Anthropic API connection shows Model and Effort, never Mode.** Its tools are Liven's own ([F10]), so there is nothing for a mode to govern. Its models keep coming from the API, as now. Effort maps to the API's own control for it where the model supports one, and the slider is hidden where it does not. The chip shows "ANTHROPIC API" over "Model · Effort".

### The approval surface

**[B11] Liven answers permission prompts itself, with an Allow and Deny row in the transcript.**
- **How it is wired:** the Claude Code connection moves from a plain-text prompt on standard input to Claude Code's stream-json control channel (`--input-format stream-json`, with Liven as the host that answers prompts), as Tug does ([F08]). It sends `initialize` at spawn, which also gives [B06] its catalog. It answers each `can_use_tool` request.
- **What a request looks like:** it appears in the reply, where the step would be, as a row in the caution tone: what the AI wants to do in Liven's words (`ToolPresenting` already names a call), the command or path in full, and **Allow**, **Deny**, and **Always Allow for This Scene** (which adds the exact command to this scene's allow list, kept with its settings). The status bar's STATE reads *Waiting* while a request stands. The wave stops. Return allows and Escape denies while the row has focus.
- **Which modes reach it:** a request arrives in Default mode for anything outside the allow list, and in Auto mode only when Claude Code's own classifier defers to the user. Accept Edits, Plan and Bypass reach it rarely or never, by their nature.
- **Nothing is denied silently again:** `--permission-prompts none` is removed. A request with no answer waits; stopping the turn denies it.

**[B12] The plain-text path goes away, and the turn's reading moves to the control channel, as one change.** Tug proves the control channel works with this `claude`. Keeping both paths would double the reader and the tests for no gain. The stream-json reader `ClaudeCode` already has keeps reading the same events, and the run's standard input changes from one block of text to framed messages: the `initialize` request, the prompt as a user message, then the answers to `can_use_tool`. Tests over recorded transcripts cover the handshake, a request answered allow, one answered deny, and a turn stopped while a request waits.

**[B13] Tug's source is the reference, read rather than recalled.** Where the message shapes, the handshake order or the capability fields are in question, `tugcode/src/session.ts`, `spawn-config.ts` and `capabilities.ts` and Tug's recorded wire fixtures (`tugrust/crates/tugcast/tests/fixtures/stream-json-catalog/v2.1.325/`) are what the work follows, and a recorded exchange from Liven's own `claude` is captured into `Tests/LivenAppTests/` fixtures before the reader is written against it.

---

## Open Questions {#open-questions}

- **Whether Auto is open to this account.** If `--permission-mode auto` is refused for this account or model, the first run says so, and the default falls back to Default with the approval row. The work checks this against the real `claude` before choosing the default in code. It settles itself on first contact, so it does not block the arc.

---

## Non-goals {#non-goals}

- **Widening the allow list to general shell commands.** Allowing `grep`, `cat` or `cd` by rule would make the allow list a policy written in Liven. Auto mode and the approval row are what decide calls outside Liven's own verbs.
- **Keeping `--permission-prompts none` as an option.** That flag is the bug: it is what made the denial silent and unanswerable.
- **A hard-coded model list, even as a seed.** Rejected for the reason Tug gives ([F07]): a constant goes stale and shows the wrong list on launch. One honest *Default* row stands until Claude Code has reported.
- **Mode for the Anthropic API connection.** Its tools are Liven's own; there is nothing to permit.
- **Editing Claude Code's permission rules from Liven.** Tug's *Edit Permission Rules…* opens Claude Code's own settings. Liven's per-scene *Always Allow* ([B11]) covers what a Liven user needs; the global rules stay Claude Code's.
- **Showing Claude Code's version and changelog.** Tug's panel shows them. Liven's chip says only the connection and the settings; the version is in Settings ▸ AI's status row already.

---

## Exit {#exit}

An arc. Its natural order:

1. **What the AI may run** ([B01]–[B04]):
   - the `liven style` verb and its documentation;
   - `shapes` and `style` added to the allow list;
   - the instructions' paragraph;
   - the denied step drawn as one line with its text folded.

   This lands first and alone closes most of the gap the user hit.
2. **The control channel** ([B11]–[B13]): Claude Code spoken to over stream-json, with `initialize` at spawn and `can_use_tool` answered. The reader and its tests are written over captured fixtures before the UI depends on them.
3. **The catalog and the settings' logic** ([B06]–[B08]):
   - the kept model list;
   - effort per model;
   - the mode mapping;
   - a scene's settings kept with its transcript;
   - the arguments each choice writes.

   All of this is in `LivenAppCore`, tested.
4. **The panel** ([B05], [B09], [B10]): in Settings ▸ AI as defaults, and as the sheet behind the entry's chip.
5. **The approval row** ([B11]): Allow, Deny and Always Allow for This Scene, STATE's *Waiting*, the keys.

Each step ends with `swift test` passing. The arc ends with the app built and driven:
- a prompt that needs `liven shapes` runs without a prompt;
- in Default mode a prompt that needs a `grep` shows the approval row, and both Allow and Deny produce the right turn;
- a model or effort change from the chip shows on the next reply's model name;
- Settings ▸ AI's panel lists the models Claude Code reported.

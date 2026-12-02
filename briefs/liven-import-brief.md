<!-- tug-brief: d6bbdaf3 -->
# Liven: one Import the assistant answers, and a trimmed File menu

**Purpose:** Starting a project in Liven means choosing among commands whose differences are hard to remember, in a File menu that has grown to 24 items. This brief settles one way in, Import, which the assistant answers by looking at the file and the project, and what leaves the menu and the app.

---

## Purpose {#purpose}

The user asked: "How do I start a project and get up and running? I think the File menu has gotten shaggy. I think we need to trim down the options and features."

Three things were named:

- "I don't think we need Templates as an idea in the app."
- "I also don't know what *bindings* are even for."
- Make Cast for Script…, Make Treatment from Reference… and Make Breakdown for Script…: "it's hard for me to even remember what each of these things do and which one I should choose." The user asked for "a single command that can intelligently pivot or give me options for what I want to do when I submit an external asset/image/script to the app".

On how that one command decides, the user said: "We don't need to complete guess or have some rote set of rules, eh? We can *look* at the movie we're making to understand where it is in development and propose intelligent options."

---

## Evidence {#evidence}

**[F01] The File menu has 24 items.** `fileMenu()` in `Sources/LivenApp/LivenApp.swift` builds them: six about starting (New, New from Template…, New Cast Member…, and the three Make commands), Open…, Save…, Save As…, Choose Library Folder…, Close Current Library, Save as Template…, Import SVG…, Choose Bindings…, Remove Bindings, seven exports (Movie, Frames, Frame, Stills, Folder, Shots, Storyboard) and Close. AppKit adds Open Recent. **(verified)**

**[F02] The three Make commands are three rungs of one line.** The line is reference, treatment, script, breakdown, cast, scene. Each command has its own prepared prompt (`Treatment.prompt`, `BreakdownForScript.prompt`, `CastForScript.prompt` in `Sources/LivenAppCore/`) and each stops for a yes. Only the treatment's prompt says what a confirmed stop becomes (the cast, the script, the scene); the other two end at their stop. **(verified, from the files' own comments and `CLAUDE.md`)**

**[F03] The prompt sorts a file by fixed rules.** `Attaching.attachment(for:)` makes a text file the narration, a figured markdown file a reference, anything with sound a take and an image a reference. Its header comment says "A movie on the prompt stays a take; one is read as a reference only through Make Treatment from Reference…". `Treatment.referring` makes a picture a treatment where nothing was typed and a reference picture where words were. **(verified)**

**[F04] Liven already reads a file with no model.** `ReferenceReading` cuts a movie into shots and strips and reads a Tug transcript as text and figures; `Transcribing` hears a take for its words; `Dropping` writes an SVG as a group or a cast member and copies a picture or a font. **(verified, from `CLAUDE.md` and the files' presence)**

**[F05] Liven already knows much of where a project stands, in separate places.** `BreakdownList` gives each shot's stage (proposed, drawn, timed); `PromptContext` sends the shots, the narration's lines and the cast list with a prompt; `CastForScript.annotations` reads what a script names against the cast; `BreakdownForScript.refusal` knows a scene with sprites of its own. No one value says the whole of it. **(verified, from `CLAUDE.md`; the stage logic was not read line by line)**

**[F06] The transcript already draws a question with answer buttons.** Underling's `ToolAsk` and `UnderlingAskView` put an ask on a tool call before it runs, with its detail and answer buttons, and the status reads Waiting meanwhile. **(verified, from `CLAUDE.md`)**

**[F07] The Claude Code connection answers one kind of request on the control channel.** `Sources/LivenAppCore/ClaudeControl.swift` handles `can_use_tool` and nothing else. Claude Code's own question tool is believed to arrive as a `can_use_tool` request for a tool named `AskUserQuestion`, answered by allowing it with the answers filled into its input. This is inference from the SDK's documented behavior and was not tried here; one run that asks a question through the connection would confirm it.

**[F08] Two of the Make commands also live beside their things.** Make Cast for Script… is the page at the Internal Cast's head, and Make Breakdown for Script… is in the Breakdown tab's foot. Make Treatment from Reference… is in the File menu alone. **(verified, from `CLAUDE.md`)**

**[F09] Bindings are a Tug Short's affair.** `docs/liven.md`, "Bindings": a Short's shapes end on real UI, the driver writes those rects, and `vid short` in `vids` hands them to the scene. Outside `vids` they are `<scene>.bind.json` beside the scene, which the engine's `FolderExport.bindingsFile`, `liven export` and the app's window all read. Nothing in the app writes one. The posted Shorts' frames are drawn with them. **(verified)**

**[F10] "Template" names two things.** The app's templates are whole scenes copied with their files: New from Template…, Save as Template…, the library's `templates/`, a preset's `templates/` (`Sources/LivenAppCore/Templates.swift`, `Library.swift`, `Presets.swift`). The engine's `[template.<name>]` tables, which a shape takes with `like`, are a different thing in the scene format. **(verified)**

**[F11] `Presets/tug/` carries no templates.** It holds `preset.toml` and `styles/`. **(verified)**

---

## Decisions {#decisions}

**[B01] One command, Import…, replaces five.** Make Cast for Script…, Make Treatment from Reference…, Make Breakdown for Script…, Import SVG… and Insert ▸ Diagram from Tug… become Import…, reached from the File menu, a file dropped on the window, a paste, and the prompt's strip. The five differ only in which file is given and which rung is meant [F02], and that is what the user cannot keep straight.

**[B02] Liven looks, with no model, and writes nothing while it looks.** It reads the file as it does today [F04] and reads the project's development as one value: whether there is a treatment, a script, a take, words heard or estimated, how many shots and each one's stage, what the script names that the cast lacks, and sprites outside any shot. The pieces exist [F05]; the one value is new.

**[B03] The assistant proposes what to do; no table of rules decides.** One prepared prompt carries the file's reading, the development and the rules of the line, and asks for two to four choices, the likely one first, each saying what it would write. It takes the place of the three Make prompts. This is the user's direction, and it lets Import say what a rule cannot: that a take is a new reading of the script already there, that a script changes three shots and the rest can be kept, that a picture is the dog the script names.

**[B04] A scene under way is treated as a new one is.** Import on a scene that already has shots or sprites gets the same look and the same proposal. The earlier suggestion to offer only the asset readings there is withdrawn; the fixed rule it rested on is what [B03] removes.

**[B05] A dropped file always asks before anything is written.** Import never acts at once because the assistant is sure. One press is cheap, and a wrong guess that writes files is not. To be revisited only if asking proves a nuisance in use.

**[B06] The choices are buttons under the reply.** They are drawn as an ask is drawn [F06]; pressing one sends it, and typing something else is always allowed.

**[B07] Through the API the choices are a tool; through Claude Code they are its own question tool over the control channel.** The app already answers that channel [F07]. A fenced list the app reads from the reply is the fallback for Claude Code, taken only if the question tool cannot be made to work.

**[B08] The line chains by the same proposal, with no fixed next rung.** Each rung ends on its stop and a fresh set of choices for what comes next, proposed from the project as it then stands. Today only the treatment carries on [F02].

**[B09] What Next? is Import with no file.** It is the same look at the project and the same choices, and it is what an untitled window offers beside its invitation to drop a script, a take, a picture or a movie, or to type what is wanted.

**[B10] A file with one reading still lands by rule and with no request.** A font or an SVG goes into the cast; a script or a take becomes the narration. Where no connection is set up, Import says so and offers those alone, so the app starts a project without the assistant as far as it can today.

**[B11] Re-running a rung stays where its things are.** The Cast panel's head, the Breakdown tab's foot and the Script keep their commands [F08], so nothing is lost from the menu's trim.

**[B12] The File menu is nine items.** New, New Cast Member…, Open…, Open Recent, Close, Save…, Save As…, Import… and Export. Choose Library Folder… and Close Current Library leave it; the library is chosen in Settings ▸ General, where it already is.

**[B13] Export is a submenu of the seven exports.** Movie, Frames, Frame, Stills, Shots, Storyboard and Folder, with their key equivalents kept. It is the small change; one Export… panel with a kind chooser may follow and is not this work.

**[B14] Templates leave the app.** New from Template…, Save as Template…, the library's Templates part and a preset's `templates/` go [F10]. Save As… copies a scene with what it uses, and `refer` is the better shared start for a series. No shipped preset loses anything [F11].

**[B15] The engine's `[template.<name>]` and `like` stay.** They are the scene format's, not the app's idea of a template [F10].

**[B16] Bindings leave the app's surface and stay everywhere else.** Choose Bindings…, Remove Bindings and the bindings file the settings remember go. The engine, `--bind`, `liven export` and the silent read of `<scene>.bind.json` beside a scene stay, because `vids` and the posted Shorts' frames depend on them [F09]. An overture opened in the app still draws on its real rects.

---

## Open Questions {#open-questions}

- **What the docs and the assistant's instructions say of templates and bindings after this.** `docs/liven.md`, "The app", describes both at length, and the reference's part on writing a scene is sent to the assistant. What is removed from the app is removed from those words; whether "Bindings" keeps its section as an engine matter alone is settled by reading it when the work reaches it, not by the user.

---

## Non-goals {#non-goals}

- **One Export… panel.** Considered, and left for later [B13].
- **Acting at once on the assistant's confidence.** Rejected [B05].
- **A fixed table from file kind to action.** Rejected as the way Import decides [B03]; kept only for a file with one reading and for no connection [B10].
- **Offering only asset readings on a scene under way.** Rejected [B04].
- **Removing bindings from the engine or the command.** The posted Shorts' frames do not move [B16].
- **Removing the scene format's `[template.<name>]`.** [B15].
- **Changing what a rung does.** A treatment, a breakdown and a cast are made as they are today; only how one is reached and what follows it change.

---

## Exit {#exit}

**Arcs**, and more than one, since the parts stand apart:

- **The trim.** The File menu at nine items with Export as a submenu, Templates out of the app, and the bindings commands and their remembered file out. It touches no assistant code and can land first. Its tests are those of `Templates`, the library's parts, `Presets` and the bindings choice in `SceneLoad`, each ended by the code's removal, with `./check-frames` unmoved.
- **The look.** The project's development as one value in LivenAppCore, read with no model and tested with no window, from the pieces `BreakdownList`, `CastForScript` and `BreakdownForScript` already hold.
- **The proposal.** Choices as buttons in Underling's transcript, the tool through the API, the question tool through Claude Code with [F07] confirmed first, and the one prepared prompt in place of three. It waits on the look.
- **Import and What Next?.** The one command on the menu, the drop, the paste and the strip, the untitled window's invitation, the five old commands removed, and the by-rule landings where there is one reading or no connection. It waits on the proposal.

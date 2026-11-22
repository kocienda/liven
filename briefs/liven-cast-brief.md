# Liven: the Cast, and Tug out of the app

**Purpose:** The Library is a file cabinet the assistant cannot see, and the app offers Tug's content as if it were its own. The Library becomes a Cast of named members a prompt can refer to, and Tug's content becomes a folder the user may add.

---

## Purpose {#purpose}

The user's notes, 2026-11-22:

> Let's remove the built-in nature of the Tug content. Liven is a standalone app. It shouldn't be offering UI to link to Tug quite so explicitly.

> Honestly, I don't really understand what a Library even is in this app. What I can imagine wanting is something more like the *Cast* in Macromedia Directory, where an asset gets a name, and I can then refer to it in prompts and have the model produce results with those elements.

And on Tug's content, once the removal was agreed:

> We need to package up the Tug resources so I *could* add them back if I wish, but pointing at the folder containing those resources.

Two things are wanted. An asset should have a name, and a sentence to the assistant should be able to use that name and get the asset on screen. And nothing of Tug should be carried or offered by the app unless the user brings it.

---

## Evidence {#evidence}

**[F01] The Library is one chosen folder of `styles/`, `props/` and `templates/`, and the panel lists what the folders hold.** `Sources/LivenAppCore/Library.swift` (`Library.Section`), `Sources/LivenApp/LibraryPanel.swift`. Props already has two parts, "This Scene" (`props/` beside the scene) and "Library". **(verified)**

**[F02] The assistant is told nothing of the library.** `ClaudeCode.systemPrompt` names the scene, the reference, the checker, the pictures folder for stills and the styles folder. `PromptContext.lines` sends the playhead, the selection and one canvas frame. Neither lists a prop. Claude Code's working folder is the scene's own (`--add-dir` of `room`), so a library prop is out of its reach. **(verified)**

**[F03] The assistant cannot copy a picture.** Claude Code's tools are `Read`, `Edit`, `Write` and four read-only `liven` verbs (`ClaudeCode.arguments`). A prop that names a PNG cannot be brought beside a scene with those. **(verified)**

**[F04] A picture has no name of its own.** It is a `path` on a `picture` shape, read from the scene's folder, or from the prop's folder inside a prop (`docs/liven.md`, the shapes table; `Sources/LivenKit/Prop.swift`). `docs/liven.md` says a picture is a PNG. No folder or panel lists pictures. **(verified for the docs and the prop reader; which image formats the engine's reader accepts was not checked)**

**[F05] A prop file refuses any top-level key but `params`, `template` and `shape`.** `PropFile.init(name:text:at:)` in `Sources/LivenKit/Prop.swift` throws on any other. A note in a prop file needs the reader changed. **(verified)**

**[F06] A copy of a prop with its pictures already exists as one value.** `PropCopy` in `Library.swift` lists the files, says which differ, and performs the copy; `Dropping.swift` uses it for a drop. **(verified)**

**[F07] The panel's pictures of members are already drawn off screen.** `Sources/LivenAppCore/LibraryPictures.swift` draws a prop with its params' defaults. **(verified)**

**[F08] Tug shows in the app in these places.** **(verified)**

- `App/Presets/tug/` (a `preset.toml` and the `tug` and `paper` styles), copied into the bundle by `Scripts/bundle-app.sh` line 54, and read by `Preset.shipped()`.
- Settings ▸ General's Presets row (`SettingsWindow.swift`).
- `Offering` in `Presets.swift`: Insert offers `pill`, `mark` and `wave` only while the preset is installed, and titles them "Pill · Tug".
- `Style.builtIn = ["liven", "tug"]`, which the Style pop-up lists.
- `ShapeKinds.all`'s summaries for `mark` and `wave` ("Tug's session dot", "Tug's thinking wave"), which `liven shapes` prints and the assistant reads.
- `ClaudeCode.commands`, which gives `tug` as an example style name.

**[F09] The app knows which kinds to withhold only because it carries the preset.** `Offering.preset(of:)` looks a kind up in the shipped presets. With no shipped preset, every kind would be offered. **(verified)**

**[F10] The engine's fallback look is the one named `tug`.** `Style.name = "tug"`, and `Style.load` takes `tug` with no file as the type's own values. `Tests/LivenKitTests/Fixtures/vids/vhome-chirp.toml` names it. `vids` builds on this package and its posted frames are held by `./check-frames`. **(verified)**

**[F11] Two earlier briefs decided what this one changes.** `briefs/liven-library-brief.md` [B03] gave the panel three sections. `briefs/liven-tug-preset-brief.md` [B01] and [B02] made a preset a bundle shipped inside the app, with Tug the first. **(verified)**

---

## Decisions {#decisions}

### The Cast

**[B01] The sidebar's Library tab becomes the Cast, and what it lists is a member.** The user's call. A member is a named thing a scene can put on screen: a prop or a picture. "Prop" stays the name of the drawn kind. The tab, View's item (⌥⌘L) and the panel's words say Cast.

**[B02] The Cast has two parts: "This Scene" and "Shared".** **(my call on "Shared")** "This Scene" is what stands beside the scene. "Shared" is the library folder's members, which every scene sees. This is the split the panel already has for props [F01], extended to pictures. A member of Shared is copied beside the scene before it is used, as a prop is today.

**[B03] The folder keeps the name "library".** **(my call)** Settings ▸ General's Library row, File's Choose Library Folder… and `--library` are unchanged. The folder still holds `styles/` and `templates/`, which are not cast, so calling the folder the Cast would be wrong. "Add to Library" and "Update from Library" on a member become "Add to Shared" and "Update from Shared".

**[B04] Styles and templates leave the panel.** The user's call. Neither appears on screen, so neither is a member. A style is still chosen in the inspector's Style pop-up and by dropping a style's `.toml` from the Finder. A template is still File ▸ New from Template… and Save as Template…. What goes is the panel's two sections, the drag of a style out of the panel, and the double-click on a template in it. This reverses `liven-library-brief.md` [B03] in that part.

**[B05] A picture is a member, kept in `pictures/`.** **(my call on the folder)** A scene's picture members are the image files of `pictures/` beside it; Shared's are those of `<library>/pictures/`. A member's name is its file's name without the extension, as a prop's is. "This Scene" also lists a picture the scene's shapes already name from elsewhere in its folder, so an existing scene's pictures show without being moved. The engine does not change: a use is still a `picture` shape with a `path`.

**[B06] A picture joins the cast by being dropped, and is used as a prop is.** An image dropped on the panel is copied into `pictures/` of the part it was dropped on. Dropped on the canvas it is copied beside the scene and one `picture` shape is written where it fell, last in the file and selected, as one edit. A member of Shared dragged to the canvas is copied beside the scene first. A picture member can be renamed and removed from the panel; a rename carries every `path` in the scene that names it, as one undo step.

**[B07] A member may carry a note, one line saying what it is, and it is optional.** The user's call. **(my call on where it is kept)** A prop keeps it as a top-level `about = "…"` in its file, which the prop reader learns to accept [F05]; the word matches `preset.toml`'s `about`. A picture keeps it in `<name>.toml` beside the image, holding `about` alone, absent where there is no note. The panel shows the note and edits it. Every copy of a member carries its note.

### The assistant

**[B08] Every prompt carries the cast list.** One line a member: its name, its kind, a prop's params with their defaults, the part it is in, and its note where it has one. It goes with each prompt in `PromptContext`, beside the playhead and the selection, since the cast changes between prompts. Both connections send the same lines. This is what lets "add a phone" find the member named `phone` without being pointed at it [F02].

**[B09] `@name` in the prompt names a member.** Typing `@` in the prompt entry offers the cast's names and completes one. The sentence is sent as typed. For each member named this way the prompt carries a line saying which member it is, and the member's picture as the panel draws it [F07], travelling as the canvas frame does: attached for the API connection, a file to read for Claude Code. Underling's entry knows nothing of Liven, so it gains a completion hook that a host fills; Liven supplies the names.

**[B10] The assistant takes a member of Shared with one new action.** **(my call)** `liven take <scene> <name> --library <dir>` copies the member and the files it carries beside the scene, by `PropCopy` and its like for a picture [F06], [F03]. Claude Code is allowed it as it is allowed `still`; the API connection gets a tool that does the same. Where the scene already has a member of that name, that one is used and the answer says so, which is the rule a drop follows. With this the assistant needs no access to the library folder itself.

**[B11] The assistant is told how to use the cast.** Its instructions say: use a member by its name where one fits; take a member of Shared before using it; a prop is used with a `[[shape]]` entry naming `prop`, a picture with a `picture` shape naming its `path`; a new prop the user asks for is written to `props/` beside the scene. `docs/liven.md` already says how a prop and a picture are written, and stays the reference.

### Tug

**[B12] The app carries no preset.** The user's call. `App/Presets/` leaves the bundle, the bundle script and the Xcode project. This reverses `liven-tug-preset-brief.md` [B01] and [B02] in the words "shipped inside the app"; a preset's layout, manifest, Install and Remove stay as they are.

**[B13] Tug's content is a preset folder in this repo, outside the app, which the user can add.** The user's call. **(my call on the place)** The folder moves to `Presets/tug/`, as it is. Settings ▸ General's Presets row lists no preset until one is added, and gains "Add Preset…", which asks for a folder holding a `preset.toml`. The app remembers the folder and offers Install and Remove for it as it does today. A remembered folder that is no longer there is shown as missing and brings nothing.

**[B14] The engine says which kinds and choreographies are a preset's to bring.** **(my call)** `ShapeKind` gains a mark, set on `pill`, `mark` and `wave`; `pile` is marked the same way. The app offers a marked one only while an installed preset names it, and titles it with that preset's name then. Without this the app could not withhold them once it carries no preset [F09]. With no preset added, Insert, the toolbar's Shape and the inspector's kind choices do not show them, and a scene that already has one draws it, shows its fields and exports as ever, under a plain title.

**[B15] Nothing the app or the command prints says Tug.** The summaries of `mark` and `wave` in `ShapeKinds.all` are reworded to say what each draws. The assistant's instructions drop `tug` as an example, and say not to use a kind the app does not offer unless the scene already has one. The Style pop-up lists `liven` as the one built-in look; `tug` shows there only for a scene that names it or is drawn in it, or when the library's `styles/` holds a file of that name, as it does once the preset is installed.

**[B16] The engine draws everything it draws today, and the posted Shorts' frames do not move.** Every kind, `pile`, the name `tug` and the fallback look stay in `LivenKit` [F10]. The changes there are a mark on a kind, a prop file's `about`, reworded summaries and a new command verb, none of which reaches a frame. `./check-frames` must print `1149 frames, 0 differ`.

**[B17] AppKit and Core Graphics only, nothing fetched, and the documents follow.** `docs/liven.md`'s "The app" says the Cast, pictures as members, the note, `@name`, `take` and Add Preset… as each lands, and loses what [B04] and [B12] remove. `CLAUDE.md`'s layout is brought up to date with it.

---

## Open Questions {#open-questions}

- **Which image formats a picture member may be.** `docs/liven.md` says a `picture` is a PNG, and the engine's reader was not read for this brief [F04]. If it reads only PNG, a dropped image of another format is either refused or converted to PNG on the way in. Reading the reader settles what it takes; converting is then a small call for whoever walks the work, and I would convert.
- **How long a cast list may get.** A line a member is cheap for a cast of twenty and not for one of five hundred. A limit past which Shared is sent as names alone would bound it; the number wants a look at a real library.

---

## Non-goals {#non-goals}

- **Moving `pill`, `mark`, `wave` and `pile` out of `LivenKit` into `vids`.** It is the complete separation, and it needs a way for a host to register its own kinds, with `pile` reaching into the app's timeline. Considered and put off; [B14]'s mark is what this work does instead.
- **Renaming or removing the `tug` look in the engine.** Posted scenes name it and unnamed ones fall back to it [F10].
- **A hidden setting that brings the Tug kinds back.** Rejected for Add Preset…, which does it in the open and for any preset.
- **Styles or templates as members.** Rejected in [B04].
- **Sounds, text, scripts or numbered slots, as Director's cast had.** A member is a prop or a picture. More kinds wait for something that draws them.
- **The assistant writing into Shared.** It takes from Shared and writes beside the scene. Add to Shared stays the user's gesture in the panel.
- **A change to where the engine looks for a prop or a picture.** A use is written as it is today.

---

## Exit {#exit}

**An arc.** The Tug half and the Cast half do not depend on each other, and the Tug half is the smaller, so it can land first:

- Tug: the mark on a kind and the offering read from it; the preset folder moved out of `App/`; Add Preset… and the remembered folder; the reworded summaries, instructions and Style pop-up; `./check-frames`.
- The Cast's own files: `pictures/` as a section, a member's `about` in a prop file and beside a picture, the copy of a picture member with its note.
- The panel: Cast with "This Scene" and "Shared", pictures listed, dropped, renamed and removed, the note shown and edited, styles and templates gone.
- The assistant: the cast list in `PromptContext`, `liven take` and the API tool, the instructions, then `@name` with Underling's completion hook and the named members' pictures.
- `docs/liven.md` and `CLAUDE.md` with each.

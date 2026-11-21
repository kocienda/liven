<!-- brief-skeleton v1 -->

# A scene's files: bindings beside it, params renamed through, and `.liven`

**Purpose:** Three things about the files around a scene were left loose when the plan finished: a scene's bindings are found one way by the app and another by `liven export`, a template leaves its bindings behind, and renaming a prop's param breaks the scenes that set it. And the scene's file format, TOML, was never chosen on purpose.

---

## Purpose {#purpose}

The stage 7 audit (`ac88981`, 2026-11-21) left three items for the user to weigh. On 2026-11-21 they answered each:

> Bindings are not carried with a template. ↑ we probably want this, yes?
>
> Export Folder… in the app reads only the bindings it remembers per scene, where liven export also reads a .bind.json beside the scene. ↑ bring this together and make it consistent, yes?
>
> Renaming a prop's param changes only the prop's text, not the scenes that use it. ↑ we need to propagate these changes, yes?

They also asked:

> Why `.toml` as the file format? We don't use this anywhere else? Why not json or something else. I'm not necessarily against `.toml`. I just want the choice to be considered, and it hasn't been.

The proposals made in reply were approved: bindings beside the scene, one rule everywhere, carried by templates; a param's rename carried to its uses; TOML kept, with "We stay with TOML"; and a scene extension of its own, "yes. gives us flexibility down the line, even if we stick with pure TOML right now."

This is the third of four briefs from that review. It does not depend on the other three and may land in any order among them.

---

## Evidence {#evidence}

**[F01] The app finds a scene's bindings in its defaults; `liven export` beside the scene.** The app keeps one bindings file per scene path under the defaults key `Bindings`, set by File ▸ Choose Bindings… (`Settings.bindings(for:)`, `Sources/LivenAppCore/SceneLoad.swift:84–116`), and opens with it (`OpenOptions.bindings`). `FolderExport.Reading` takes the bindings from a caller, else `FolderExport.bindingsBeside`, which reads `<scene>.bind.json` beside the scene (`Sources/LivenKit/FolderExport.swift:40–47, 250–252`). The app's Export Folder… passes its remembered files (`BatchExport.swift:60–63`), so a scene with a `.bind.json` beside it and none remembered exports with stand-ins, or fails where a cell must be bound. **(verified)**

**[F02] Templates carry props, pictures and styles, not bindings.** `TemplateCopy` copies a template's props and their pictures, its own pictures and a style it names; the header names no bindings (`Sources/LivenAppCore/Templates.swift:1–12`). A scene made from a template that needs cells draws with the lenient stand-in `[0, 0, 100, 100]` (`Canvas.swift:66`). **(verified)**

**[F03] A prop's params are set by its uses' `with`, and rename exists only as text.** A use is a `[[shape]]` with `prop = "phone"` and `with = { lit = "chirp", water = "orange" }`; inside the prop, `"$name"` and `$name` in text stand for a param (`docs/liven.md`, the props section). The prop window adds a param, changes its default and removes it once nothing uses it; "Renaming is done in the text, since the uses that hand a param in are in scenes" (`Sources/LivenAppCore/PropDocument.swift:8–10`). A drop from the library copies the prop into `props/` beside the scene (`Dropping`, `Library`'s `PropCopy`), so the scenes that use one prop file are the scenes of the folder that holds that `props/`, and for a library prop, the library's `templates/`. **(verified)**

**[F04] Notes are comments.** A shape's note is the comment lines directly above its `[[shape]]` header and the header's trailing comment; it moves and is deleted with the shape (`SceneFile`, `docs/liven.md`, "What an edit keeps"). `SceneFile` keeps every byte an edit does not name. **(verified)**

**[F05] Everything already written is TOML.** The posted Shorts' overtures, `vhome`'s `chirp`, the overture styles, the examples and props, and `Tests/LivenKitTests/Fixtures/`; the engine also reads a `.json` scene, which the app opens as a viewer and cannot edit (no `SceneFile`). The user's own tooling uses TOML too (`.tugtool/config.toml`). **(verified)**

**[F06] The app claims every TOML file.** `App/Info.plist` declares one editor type, "Liven Scene", as `public.toml` (imported, conforming to `public.plain-text`) at rank Alternate, and a viewer type for `public.json`. Code that picks files by extension, all on `"toml"` and `"json"`: `FolderExport.swift:133`, `Library.swift:65,86`, `PropDocument.swift:24,263`, `Templates.swift:47,138`, `Dropping.swift:24`, `Styling.swift:401`, `Prop.swift:18` (props), and the open and save panels in `LivenApp.swift:47`, `LibraryActions.swift:139`, `StylePane.swift:165–174`. **(verified, grep)**

---

## Decisions {#decisions}

**[B01] A scene's bindings are the file `<scene>.bind.json` beside it, wherever a scene is drawn.** The app opens a scene with that file and watches it; Export Folder… and `liven export` both read it through `FolderExport.bindingsBeside`, so they agree by construction [F01]. One rule because the user asked for it consistent, and beside the scene because that is the rule the command already has and a folder of scenes then carries its bindings with it. `liven render --bind` and `liven still --bind` stay as an explicit override for the command.

**[B02] Choose Bindings… puts the chosen file in that place; Remove Bindings takes it away.** Choosing a file elsewhere copies it to `<scene>.bind.json`, asking first when one is there and differs; Remove Bindings deletes it, after asking. The per-scene memory in the defaults is retired. A scene opened with a remembered file and none beside it is offered, once, to copy the remembered one into place; the defaults entry is dropped whichever is chosen.

**[B03] Templates carry their bindings both ways.** Save as Template copies `<scene>.bind.json` to `templates/<name>.bind.json`; New from Template copies the template's to the new scene's name, listed with the other files it would replace that differ [F02]. A template whose cells are bound then makes a scene that draws its real rects, not stand-ins.

**[B04] Renaming a param rewrites the prop and every use that sets it, as one undo step.** The prop window gains Rename… on a param. It rewrites `$old` to `$new` wherever the prop file uses it (as `PropDocument` finds uses today) and renames the `with` key in every use of that prop in: the scenes of the folder whose `props/` holds the prop file, and, for a library prop, the library's `templates/` [F03]. Open documents among them take the edit through their own edit path; closed files are edited through `SceneFile`, keeping every other byte. A sheet first lists the files ("Rename `color` to `tint` in `phone.toml` and 3 scenes that set it"), and says that scenes elsewhere hold their own copy of the prop and are not changed. A file that would not read after the rename stops the whole rename, unchanged. Undo restores every file.

**[B05] TOML stays the syntax.** The choice is now made on its merits: notes are comments, and JSON has none, so hand-written notes would need a field and lose their place [F04]; `[[shape]]` reads as a list of things and diffs line by line; people and models write it well; `SceneFile`'s lossless editing, every posted Short and `vids` stand on it [F05]. JSON lacks comments and is noisy to hand-write; JSON5 and JSONC have no reader in Apple's frameworks and would be a second parser of our own for less; YAML's meaningful indentation and implicit types are a hazard to a file a model writes. A language of Liven's own is Bingo's question, deferred.

**[B06] A scene takes its own extension, `.liven`, and its own type.** The app exports a type `com.<the app's bundle prefix>.liven-scene`, conforming to `public.plain-text`, with the extension `liven`, as its Owner-ranked editor type, so the Finder opens a scene in Liven, shows it as a Liven document, and can tell one from any other TOML file [F06]. The text inside is TOML exactly as now. `.toml` and `.json` scenes still open as they do, at the rank they have. The reason is the user's: the extension gives room to change later without changing what a scene is called.

**[B07] Only scenes change extension; styles, props and bindings keep theirs.** A style and a prop are found by bare name in `styles/` and `props/`, by the engine, the command and `vids` [F06]; changing their extension changes that lookup everywhere for nothing a user sees, since neither is double-clicked into being a scene. Templates are scenes, so a template is `.liven` when saved as one, and a `.toml` template still lists. A bindings file stays `<scene>.bind.json`, so `chirp.liven`'s is `chirp.bind.json`.

**[B08] New and Save as Template write `.liven`; an existing `.toml` is never renamed behind the user's back.** A `.toml` scene opened and edited stays `.toml`; Save As… offers `.liven`. Everywhere that picks scenes by extension [F06] takes `liven` beside `toml` and `json`: Export Folder… and `liven export`, the library's templates, the open panels. `liven`'s verbs read a `.liven` file as they read a `.toml` one. `vids` is not touched: it names its scene files by path.

---

## Non-goals {#non-goals}

- **Leaving TOML.** Considered and decided [B05]; JSON, JSON5, YAML and a language of our own are each rejected there with the reason.
- **Renaming styles or props to a new extension.** Rejected [B07].
- **Converting existing `.toml` scenes.** Nothing is renamed on disk; the examples and the fixtures stay `.toml`, and `Fixtures/` is never edited.
- **Carrying a rename into scenes outside the prop's folder.** Each folder holds its own copy of a prop [F03]; the sheet says so [B04].
- **Changing `liven render --bind`.** It stays an explicit override [B01].

---

## Exit {#exit}

**An arc** in this repo. Its shape, as raw material: bindings beside the scene in the app, Choose and Remove Bindings, the one-time offer for a remembered file, and Export Folder… on `bindingsBeside` [B01], [B02]; then templates carrying bindings [B03]; then Rename… on a param with its sheet and its undo across files [B04]; then the `.liven` type in `App/Info.plist` and the Xcode project, and every place that picks a scene by extension [B06]–[B08]. Logic goes in `LivenAppCore` with tests (the files a rename touches and what it writes in each; which files are scenes; what a template copy carries). `docs/liven.md` says where bindings live, how a param is renamed, and what a `.liven` file is, with [B05]'s reasons in a short paragraph; `CLAUDE.md` is brought up to date. The proof is `swift test`, `./check-frames` printing `1149 frames, 0 differ`, and the built app: a `.liven` scene double-clicked in the Finder, a template with bindings made into a scene that draws its real rects, Export Folder… agreeing with `liven export` on a folder with a `.bind.json`, and a param renamed across a prop and two scenes and undone.

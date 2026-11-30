<!-- tug-brief: b6a23456 -->
# Liven refer: a scene names the file it shares with other scenes

**Purpose:** Scenes that belong together cannot say so. Each one writes its own frame, its own look and its own use of every cast member, so the same person, color or number can come out differently from one scene to the next.

---

## Purpose {#purpose}

The user asked:

> I also want to be able to *refer* to other liven files so that scenes can be related, use the same content and cast members in the same way.

Asked what "the same content" covers (cast members, templates, data, or shapes taken straight from another scene), the answer was:

> all of these, but mostly cast members and the way they're treated.

So the center of the work is continuity of the cast: one person, cast once, drawn the same way in every scene of a series. Shared frame, look, data and shapes come with it.

This is one of the workflow features that follow Make Treatment from Reference…: a treatment has several shots, and the scenes made from it need one place to agree.

---

## Evidence {#evidence}

**[F01] Scenes in one folder already share files, and only files.** A scene's props are found in `props/` beside it (`loadDrawing` in `Sources/LivenKit/Drawing.swift`, whose `Env` takes the scene's `folder`), and `pictures/`, `fonts/`, `moves/`, `behaviors/` and `bingo/` are found the same way, then in the library. Two scenes in one folder draw the same prop file. **(verified, read in the code and in `CLAUDE.md`'s layout)**

**[F02] Nothing shares what a scene writes in itself.** `size`, `fps`, `[style]` and its overrides, `[physics]`, `[template]`, `[data]` and the `bingo` block are read from the one scene file (`loadDrawing(text:at:)`, `sceneValues`). There is no key that names another scene. **(verified)**

**[F03] How a cast member is used is written again in every scene.** A sprite is a `[[shape]]` with `prop`, `with`, `size` and the group keys (`Props.useKeys` in `Sources/LivenKit/Prop.swift`). Nothing carries a use's `with` and `size` from one scene to another, so a person's skin or height is retyped each time. **(verified)**

**[F04] A template cannot carry a cast use.** `BingoValues.swift` merges a shape's `like` only where `prop` is absent (`if d["prop"] == nil, let like = …`), and `Props.useKeys` holds no `like`, so a use that writes one is refused. A probe scene with `[template.maya] prop = "woman-2"` and `[[shape]] like = "maya"` failed `liven check` with "`shape[0].kind` is missing". **(verified, by the probe)**

**[F05] "Offered below the file's own" is already the rule for shared things.** `SharedBingo` gives every scene the `let` and `fn` lines of `bingo/` below the scene's own, a name in an earlier folder winning over a later one; the cast is looked up scene first, then the style folder, then the fallback chain. **(verified, `Sources/LivenKit/SharedBingo.swift`)**

**[F06] An edit writes one file by address.** `SceneFile` changes values by address in the file it read and saves without touching the rest; the app's one edit path (`Editing` in LivenAppCore) writes the scene. A value that came from another file has no address in the scene. **(verified from `CLAUDE.md`'s layout; `Editing` not re-read for this brief)**

**[F07] The app watches the files beside a scene.** `Watching` in LivenAppCore watches the scene, its bindings, `<scene>.data.json` and `<scene>.words.json`. A file elsewhere is not watched. **(read from `CLAUDE.md`'s layout, not from the file)**

**[F08] The posted Shorts' frames must not move.** `./check-frames` must print `1149 frames, 0 differ` after any change to the engine (`CLAUDE.md`, Rules). None of those scenes can name a key that does not exist yet. **(verified, as the project's rule; not run for this brief)**

---

## Decisions {#decisions}

**[B01] A scene refers with one top-level key, `refer`.** `refer = "show.liven"`, or a list of such paths, each read from the scene's folder. One key is enough to say every relation this brief makes, and a path from the scene keeps a folder of scenes movable as a whole.

**[B02] The file referred to is an ordinary scene file.** It opens in the app, passes `liven check`, draws and exports like any other. No new file type and no new extension: a series' shared file is a scene that may have no shapes, and any scene may be referred to.

**[B03] What a referred file gives is what it names, laid under the scene's own.** `size`, `fps`, `[style]` (its name and its overrides, table merged into table), `[physics]`, `[template.*]`, `[data]` lists and the `bingo` block's `let` and `fn` lines. The scene's own of a name wins. This is the rule of [F05], so nothing new has to be learned to predict which value is read.

**[B04] The picture and its timing are never inherited.** A referred file's `[[shape]]`, `[group]`, `[beats]`, `[stills]`, `[state]`, `[narration]` and `end` stay its own. A scene that refers draws only what it writes or takes by name ([B06]). Inheriting shapes silently would make a scene's picture depend on a file the reader is not looking at.

**[B05] A template may carry a cast use, and that is a casting.** `[template.maya]` may hold `prop`, `with`, `size`, `label` and the other keys a use takes, and a `[[shape]]` with `like = "maya"` becomes that use, its own keys laid over the template's and `with` merged table into table, so a scene may change one param and keep the rest. This lifts the restriction of [F04]. It works inside one scene; through `refer` a person is cast once for a series. This is the center of the work, per the user's answer.

**[B06] A scene takes a group or a named shape of a referred file by name.** A `[[shape]]` entry names the thing, a `[group.<name>]` or a shape's `id` in a referred file, and becomes a group in the scene holding those shapes as written there, with the entry's own place, scale and acts, as a sprite of a cast member does. The taken shapes keep their acts; a marker they name is read from the taking scene's markers and refused, naming it, where the scene has none. The key's name is settled when the arc is opened; `take` is the working word.

**[B07] A referred file's folder is one more place files are looked for.** Its `props/`, `pictures/`, `fonts/`, `moves/`, `behaviors/` and `bingo/` are looked in after the scene's own and before the library. Scenes in one folder need nothing ([F01]); this makes a shared file in another folder work.

**[B08] A referred file may refer on, and a loop is refused.** In a list, an earlier file wins over a later one, and a file's own values win over what it refers to. A loop is refused when the scene is read, naming the files in it.

**[B09] An edit writes the scene's own file, always.** The inspector shows a value taken from a referred file as taken, and changing it writes the scene's own over it ([F06]). The referred file is changed by opening it.

**[B10] The app follows the reference.** Each referred file is watched and the scene redrawn when it changes ([F07]). The Document pane lists a scene's references with Add, Remove and Open.

**[B11] The assistant reads a referred file and never edits it.** The user's answer: "read only". The prompt's context names the referred files and lists their castings, and the instructions, the same through both connections, say to use a casting before casting anyone anew and never to write a referred file.

**[B12] A referred file exports like any other scene.** The user's answer to whether a referred file with no shapes of its own exports in Export Folder: "sure". Nothing skips it.

**[B13] A scene with no `refer` reads exactly as before.** `./check-frames` stays at `1149 frames, 0 differ` ([F08]).

---

## Open Questions {#open-questions}

- **How `[cells]`, gradients and a style's other named tables come across.** [B03] names the main ones; whether every named top-level table follows the same rule or some are held back is settled by reading each reader when the arc is planned.
- **What Save As… and a template's copy do with `refer`.** A scene copied to another folder has a path that no longer resolves. Rewriting the path and copying the referred file are both defensible; the user has not said.

---

## Non-goals {#non-goals}

- **Sequence.** A scene that starts where another ends, or a file that orders scenes into one movie, is not part of this. `refer` says what scenes share, never when they play.
- **The treatment writing a shared file and a scene per shot.** It is where this leads and it needs `refer` first.
- **Inheriting a whole picture.** Rejected in [B04]: a scene laid over another scene's shapes would hide what is drawn.
- **A new file type for the shared file.** Rejected in [B02].
- **The assistant editing a referred file.** Rejected in [B11], by the user.

---

## Exit {#exit}

**An arc.** Its work falls in this order, each part usable when it lands:

1. The engine reads `refer`: the values of [B03] laid under the scene's own, chains and the loop refusal of [B08], the folders of [B07], and the frame gate of [B13].
2. A casting: a template carries a cast use ([B05]).
3. Taking a group or a shape by name ([B06]).
4. The app: watching, the Document pane's References, and taken values in the inspector ([B09], [B10]).
5. The assistant: the context's castings and the read-only instruction ([B11]).
6. `docs/liven.md`, `CLAUDE.md` and an example of two scenes that share one file.

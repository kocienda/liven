<!-- tug-brief: 93dc9347 -->
# The document is a movie, and what it exports is a video

**Purpose:** The word *scene* means three different things in Liven today. The document becomes a *movie*, as in Director, and what it exports becomes a *video*. That frees *scene* for a section of a breakdown, which `briefs/liven-breakdown-scenes-brief.md` adds.

---

## Purpose {#purpose}

The user: "Let's resolve the issue with the *scene* term with respect to the app. Let's call a file/document a *movie* à la Director, and let's reserve the *scene* term for a section in a breakdown/storyboard."

This brief covers the words only: the document, the exported file, and the two file values that say `scene`. Scenes as sections of a breakdown are the second brief, and they can't land until *scene* is free.

---

## Evidence {#evidence}

**[F01] *Scene* names three things today.** **(verified)**, read from the sources.
- **The document**, everywhere the app, the assistant, the docs and the command speak of it. `docs/liven.md` says *scene* 635 times, `Sources/liven/main.swift` 132 times, and 141 files under `Sources/LivenApp` and `Sources/LivenAppCore` use it.
- **A shot kind.** `Breakdown.Kind.scene` in `Sources/LivenKit/Breakdown.swift` is the shot Liven draws over the whole frame. Under `breakdown.shoot = "voice-over"` it is the default kind, and the refusal says "every shot is a scene or footage".
- **A choreography.** `choreography = "scene"` in `Sources/LivenKit/Drawing.swift:152` is the default, against `pile`, and is listed in `Choreographies.all`.

**[F02] The document's name was settled once, the other way.** `briefs/liven-director-words-brief.md` [B03] reads "The document stays a scene". Its reason was that Export Movie… already writes a real movie, so *movie* would get two meanings. Its non-goals list "Renaming the document to 'movie'" as rejected. **(verified)**

**[F03] *Movie* names the exported file in three places.** These are the File menu's Export Movie… (`Sources/LivenApp/LivenApp.swift:461`), Export Movie…'s Format and the Settings line "Export Movie… and Export Folder… start on this format." (`SettingsWindow.swift:526`), and the engine's `writeMovie` and `MovieFormat`. **(verified)**

**[F04] The breakdown already calls the finished thing a video.** `Breakdown`, `ShotList`, `Animatic` and `docs/liven.md` say "the whole video", "the video's timeline" and "the video's length". **(verified)**

**[F05] `Upgrade` only renames keys.** `Sources/LivenKit/Upgrade.swift` is a table of key renames, each one scoped by address (`renames`, `Upgrade.Step`). It has no row that rewrites a value, and `kind = "scene"` and `choreography = "scene"` are both values. **(verified)**

**[F06] The file type is named for a scene.** `App/Info.plist` and `App/Info-debug.plist` export or import `com.kocienda.liven-scene`. The memory note `uti-changes-need-logout` records that a change to the type reaches the Finder only after a logout. **(verified)**

---

## Decisions {#decisions}

**[B01] The document is a movie.** This reverses `briefs/liven-director-words-brief.md` [B03] by the user's decision on 2026-12-02. Every place that names the document to the user or the assistant says *movie*:
- **The app:** windows, menus, panes, refusals and prompts. *This Scene* is already the Internal Cast. Wherever a sentence says "the scene" and means the file, it now says "the movie".
- **The assistant:** both connections' instructions and tool descriptions (`ClaudeCode`, `AnthropicAPI`).
- **The command:** `liven`'s help, errors and summary lines.
- **The docs:** `docs/liven.md` and `CLAUDE.md`.

The amendment goes into `briefs/liven-director-words-brief.md` in the same change, beside [B03] and its non-goal, as [B07]'s amendment for `prop` was written. `ClaudeCode.olderWords` names *scene* beside *movie*, so the assistant still understands a user who says *scene* for the file.

**[B02] What a movie exports is a video.** Export Movie… becomes **Export Video…**, its Format becomes the video's format, and the Settings line says Export Video…. This answers [F02]'s objection: *movie* means only the document, and *video* means only the file the export writes, which matches the breakdown's own word ([F04]). Export Frame…, Export Frames…, Export Stills…, Export Folder… and Export Shots… keep their names.

**[B03] The shot kind `scene` becomes `full`.** *Full* means the whole frame, alongside `split`, `overlay` and `pip`, which each draw part of it. It is the default under a voice-over, and every refusal, help line and doc that names the kind says `full`. The user chose the word.

**[B04] The choreography `scene` becomes `movie`.** That is what the default choreography draws. `pile` is unchanged.

**[B05] Old values are read and offered for upgrade, through `Upgrade` alone.** `kind = "scene"` in a shot and `choreography = "scene"` at the top level are read as `full` and `movie`, and the app's upgrade sheet and `liven upgrade` rewrite them. `Upgrade` gains value renames, scoped by address the same way its key renames are ([F05]), so it stays the one place an old spelling lives. A file that writes both the old and the new value in one place is refused, as a table with both keys is.

**[B06] Code names, file names and the file type do not change.** This follows `briefs/liven-director-words-brief.md` [B08].
- **Code:** `Scene`, `SceneFile`, `SceneLoad`, `SceneLayout`, `SceneSchedule`, `writeMovie`, `MovieFormat` and the rest keep their names.
- **The type:** the `.liven` extension and `com.kocienda.liven-scene` stay, so files the Finder already knows keep opening in Liven ([F06]).
- **Files beside a movie:** `<scene>.words.json`, `.data.json`, `.bind.json`, `.script.md`, `.treatment.md` and `.storyboard.png` keep their names. Where the docs show the pattern, they write `<movie>`.
- **The command:** `liven`'s verbs and flags stay, since `vids` and scripts read them.

**[B07] The posted Shorts' frames don't move.** Nothing here changes how a file draws. `./check-frames` must still print `1149 frames, 0 differ`.

---

## Open Questions {#open-questions}

- **Which of `liven`'s user-facing lines mean the file?** Some lines say *scene* for the file, and those change. Others name a key or a value the file writes, and those keep the file's own spelling. Settle each one by reading `liven --help` and `liven check`'s output when the work starts, by [B01] and [B06].
  - **Settled.** The usage writes `<movie>` for the file each verb takes (`liven render <movie>`, `liven check <movie>`, `liven bingo --scene <movie>`), and `liven shots <video | image>` for a reference. Every help line, refusal, note and summary that says "the scene", "a scene" or "this scene" for the document says movie, the engine's among them (`liven check`'s style note "the movie is drawn in `neomod`", the font list's "beside the movie", the data, refer, breakdown and state refusals); the files beside it are written `<movie>.words.json` and the rest. What an export writes is a video: `export-shots` reports "2 videos in H.264" and a shot "has no video". The verbs, every flag (`--movie`, `--scene`, `--no-movies`), the JSON report, the keys and values a line quotes (`kind = "scene"` in the upgrade table, `[narration]`) and `vids`' own `vid scene` keep their spelling.

---

## Non-goals {#non-goals}

- **Scenes as sections of a breakdown.** That is `briefs/liven-breakdown-scenes-brief.md`, which depends on this brief landing first.
- **Renaming code types.** Covered by [B06], for the reason given in `briefs/liven-director-words-brief.md` [B08].
- **Renaming the `.liven` file type or its identifier.** Files the Finder knows would lose their icon and their owner until a logout ([F06]), and the user would gain nothing they can see.
- **Calling the exported file a movie too.** That was [F02]'s objection to *movie*. *Video* answers it ([B02]).

---

## Exit {#exit}

An arc. A rough order:
1. Add value renames to `Upgrade` and the two value rows ([B05]), with tests.
2. Rename the kind and the choreography in the engine, the docs and `Examples/` ([B03], [B04]).
3. Change the app's, the assistant's and the command's words for the document and the export ([B01], [B02]).
4. Amend `briefs/liven-director-words-brief.md` ([B01]).
5. Run `./check-frames` and the tests last ([B07]).

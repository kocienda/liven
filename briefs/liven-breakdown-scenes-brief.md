<!-- tug-brief: e61b021c -->
# A breakdown is made of scenes

**Purpose:** A breakdown is a flat list of shots, with nothing between a shot and the whole video. A *scene* becomes a named section of a breakdown, a run of shots, as in film. Every surface that shows the shots groups them by scene.

---

## Purpose {#purpose}

The user: "let's reserve the *scene* term for a section in a breakdown/storyboard."

This brief depends on `briefs/liven-movie-words-brief.md`, which frees the word. Until that lands, *scene* still means the document, a shot kind and a choreography.

---

## Evidence {#evidence}

**[F01] A breakdown has no level between a shot and the video.** `Breakdown` in `Sources/LivenKit/Breakdown.swift` reads `[breakdown]` and one `[shot.<name>]` table per shot, in file order. Each shot starts on its `cue` or at the end of the shot before it. Nothing groups shots. **(verified)**

**[F02] The breakdown was first described in sections.** In `briefs/liven-breakdown-format-brief.md` the user described Director's markers as dividing "a certain section of the CD", and [B01] there made a shot "a section" of the file. **(verified)**

**[F03] The script's headings are already read.** `Narration.headings` (`ScriptHeading`, each with a level, text and line) is read by the same scan that reads the spoken words. The prompt's `#` completion offers script sections by their headings' slugs. **(verified)**, read from `CLAUDE.md` and the sources it names.

**[F04] Shots are shown on six surfaces.** **(verified)**
- the Storyboard (`StoryboardPane`, `StoryboardListing`)
- the Breakdown tab (`BreakdownPanel`, `BreakdownList`)
- the Score (`TimelineShots`, `TimelineRows`)
- the shot list, `shots.md` and `shots.json` (`ShotList`)
- the animatic's slates (`Animatic`)
- Make Breakdown for Script… (`BreakdownForScript`)

---

## Decisions {#decisions}

**[B01] Scenes are written in the movie file as `[scene.<name>]`.** Each table has `from = "<shot>"`, the shot the scene opens on, and an optional `note`. A scene runs from its `from` shot up to the shot before the next scene's `from`, in shot order. This mirrors `[shot.<name>]`, so a scene can be named and addressed the way a shot is. The user chose to write scenes in the file over taking them from the script's headings with nothing written, because the file is where the breakdown lives ([F01]).

**[B02] Scenes are optional.** A breakdown with no `[scene.*]` tables reads, draws and exports exactly as it does today. Shots before the first scene's `from` belong to no scene and are shown ungrouped.

**[B03] Scenes are read strictly.** These are refused, with the file's line, as the breakdown's other refusals are:
- a `from` that names no shot;
- two scenes that open on the same shot;
- `[scene.*]` in a movie with no breakdown;
- a scene name that is also a shot's name.

**[B04] Every surface in [F04] groups shots by scene.**
- **Storyboard:** a header over each scene's run of boards.
- **Breakdown tab:** a scene row that opens to its shots.
- **Score:** a band above the shots.
- **Shot list:** a scene column in `shots.md` and `shots.json`.
- **Animatic:** each slate names the scene with the shot.
- **Make Breakdown for Script…:** proposes scenes from the script's headings ([F03]) along with the shots.
- **`#` completion:** offers a scene, and a sent mention carries its shots.

**[B05] `liven breakdown` and `liven check` show scenes.** The listing puts each scene's line before its shots, and the summary line counts scenes.

**[B06] `docs/liven.md` and `Examples/breakdown.liven` show scenes.** The reference gets a section on `[scene.<name>]`. The example groups its six shots into scenes, and the tests read it.

---

## Open Questions {#open-questions}

- **Can a scene be edited in the app before it is a proposal from Make Breakdown?** Add Scene, rename, and moving a scene's start are the obvious edits, by `BreakdownEditing`'s rules. Whether the first arc carries them or leaves them to the file and the assistant is for the arc's door to weigh.
- **Does a scene hold a board of its own on the Storyboard?** Today a board is a shot. The header in [B04] might be enough. Settle it by looking at the Storyboard once the headers are drawn.

---

## Non-goals {#non-goals}

- **Taking scenes from the script's headings with nothing written in the movie.** Rejected for [B01]. The headings are where a proposal comes from ([B04]), not where scenes live.
- **Scenes in their own files.** The whole video stays one file, as `briefs/liven-breakdown-format-brief.md` [B01] settled.
- **Nested scenes, or sequences above scenes.** One level is all that was asked for.
- **Renaming the document, the export, the shot kind or the choreography.** That is `briefs/liven-movie-words-brief.md`.

---

## Exit {#exit}

An arc, opened after `liven-movie-words` lands. A rough order:
1. The format: read `[scene.<name>]` with its refusals, and the engine's `Breakdown` exposing each shot's scene ([B01]–[B03]).
2. The command's listing and summary ([B05]), then the docs and the example ([B06]).
3. The surfaces in [B04]: the Breakdown tab and the Storyboard, then the Score, the shot list and the animatic, then Make Breakdown's proposal and `#` completion.

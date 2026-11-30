<!-- tug-brief: 45a66fde -->
# Breakdown in the app: a Breakdown tab, Make Breakdown for Script…, and a Score that folds by shot

**Purpose:** With the breakdown format in the engine, a breakdown can be written by hand. The user wants the app to propose one from a script, to show it as a list that can be worked through over days, and to keep a long file manageable on the Score. It has to be a workflow that can be left and picked up, and not a single command.

This is the second of three briefs. It builds on `briefs/liven-breakdown-format-brief.md`, whose decisions it cites as "format [B..]"; `briefs/liven-breakdown-export-brief.md` follows.

---

## Purpose {#purpose}

The user asked: "How can we add another tool to help me annotate the script with proposals for the scenes and cuts for how to shoot the script." On where it lives: "Do we need some kind of *project* concept with a document type to support it? If that seems like overkill, then maybe we need some *some* sort of interface and affordance. I don't just want a one-shot. Feels like this needs to be a workflow."

Once the breakdown moved into the scene file, the user saw what the surface is: "If we make this possible, it helps to answer the question of what is in that breakdown tab and how it relates to all the shots that the breakdown calls out and describes." On the file's size: "I'm really not worried about size. We can (and should!) add some Score features to keep things manageable."

---

## Evidence {#evidence}

**[F01] The sidebar has two tabs.** `Sidebar` (`Sources/LivenAppCore/Sidebar.swift:10`) has `case assistant, cast`, drawn by `SidebarView` and `LibraryPanel`. **(verified)**

**[F02] Make Cast for Script… is the model for a prepared prompt.** `CastForScript` (`Sources/LivenAppCore/CastForScript.swift`) finds the script (`script(for:)`: `[narration].script`, else the words file's lines; `script(chosen:)` a picked file), builds one prompt (`prompt(_:annotations:)`) that asks for a list and a stop, and is sent in the scene's own conversation by `DocumentWindowController.makeCastForScript`. It is in the File menu and at the Internal Cast's head, and hidden in a prop's window. Its prompt is held by `Tests/LivenAppTests/CastForScriptTests.swift`. **(verified)**

**[F03] The instructions are the same words through both connections.** `ClaudeCode` holds each part (`casting`, `treating`, `pacing`, `reading` and the rest) and the Anthropic API connection sends the same text; `pacing` already "lands a thing on a word by a beat that quotes the narration, never its time typed in". **(verified, from `CLAUDE.md` and `Sources/LivenAppCore/ClaudeCode.swift`)**

**[F04] A marker can already be dragged onto a word.** `NarrationLane` draws the words under the ruler with each cued marker tied to its word, and "a beat carried onto a word [is] written as the fewest words the narration says once"; words are snap targets (`Sources/LivenAppCore/NarrationLane.swift`, `TimelineNarrationView`). **(verified, from `CLAUDE.md` and `docs/liven.md` near line 4383)**

**[F05] The Score already folds a row.** `TimelineRows.foldedAtFirst(_:)` (`Sources/LivenAppCore/TimelineRows.swift:246`) starts closed each written row with copy rows under it. It folds copies, not groups by a rule of their own, and nothing folds a stretch of time. **(verified)**

**[F06] The take's own time is the clock while it plays.** `SoundClock` (`Sources/LivenAppCore/NarrationSound.swift`) plays the narration's take with the scene, "its own time the clock while it plays so a late frame is skipped". A shot with a written `length` makes the video's time run ahead of the take's (format [B07]). **(verified, from `CLAUDE.md`; the second sentence follows from the format)**

**[F07] A prompt already carries what is selected.** `PromptContext` sends the playhead, the selection, the selected words, a frame of the Stage and the narration's lines with their times, cut past 60 lines (`NarrationList`). **(verified, from `CLAUDE.md`)**

**[F08] Every edit is one write through `SceneFile`, undone as one.** `Editing` is "the one edit path with its save, re-apply and undo", and a rename already carries a name through everything that reads it (`Renaming`). **(verified, from `CLAUDE.md`)**

**[F09] The engine gives the shots.** By format [B13] one schedule says each shot's number, kind, name, note, start, end, length, first words, whether it holds anything and whether its times are estimated. **(a decision of the format's brief, not yet code)**

---

## Decisions {#decisions}

**[B01] The scene file is the project, and the sidebar gains a third tab, Breakdown.** No project document: the user asked whether one was overkill, and with the breakdown in the file it is. The tab stands beside the Assistant and the Cast ([F01]) and is the file's shots in order, one row a shot: its number, kind, name, note, first words, length and stage. Selecting a row puts the playhead on the shot's marker and shows that shot on the Score. A file with no shots shows the tab empty, with Make Breakdown for Script… in it.

**[B02] A shot's stage is worked out from the file every time, and nothing stores it.** So the work can be left for a week, the script changed in another editor, and the list is still true. There are three stages, read from the engine's schedule ([F09]):

| Stage | Is |
|---|---|
| proposed | the shot is in the file and holds nothing |
| drawn | the shot holds something |
| timed | the words are from a take, not an estimate |

A `camera` shot is never drawn, and its row says so; it goes from proposed to timed. This answers the user's "must support any scene type": every kind has a stage by the same rule. A cut whose words the script lost is not a stage: it is `liven check`'s refusal, shown as the app shows any.

**[B03] The tab edits the breakdown, each change one undo step.** A row's kind, note, side and name are fields; a shot is added, removed, split at the playhead and moved up or down. A rename carries the shot's name through everything that reads it, its marker among them ([F08]). Removing a shot that holds things asks first, since it removes them.

**[B04] A cut is moved by dragging its marker along the words.** A shot's marker shows on the ruler and the Sound channel as a marker does, and carrying it onto a word writes the shot's `cue` as the fewest words said once ([F04]). No time is typed.

**[B05] Make Breakdown for Script… proposes the shots and stops.** It is in the File menu beside Make Cast for Script… and Make Treatment from Reference…, hidden in a prop's window, and in the Breakdown tab. It finds the script as Make Cast does ([F02]). Where the file does not say `shoot`, it asks once: voice-over or to camera. It sends a prepared prompt in the scene's own conversation, which asks the assistant to write `[breakdown]` and the `[shot]` tables, each with its kind, note and cue, to draw nothing, and to stop. The proposal is then in the list to be read and edited ([B03], [B04]), which is the confirming step.

**[B06] Proposing again keeps what is there.** Run on a file that has shots, the assistant keeps every shot as it stands, name, kind, note and cue, and changes nothing unless asked. With rows selected, it proposes again for those shots' stretch of the script alone. A shot's name is its identity, so nothing drawn in a shot is lost by proposing again.

**[B07] The rules of thumb are in the instructions, and a video's own are in `[breakdown].about`.** The user asked whether a guidance document was needed, then whether it could be part of the file. The breakdown itself is in the file; a line on this video ("mostly to camera, inserts only for numbers") is `about`, which the prompt carries. The house rules hold across videos, so they are a part of the instructions, the same words through both connections ([F03]). They start as:

- A named thing, number or process gets a `scene`.
- Opinion, story and transitions stay on `camera`.
- A list or comparison talked through gets a `split`.
- A title or a name over the speaker gets an `overlay`.
- No cut inside a sentence, and no shot under about three seconds.

The user expects to add to them. A file of them in the library that the user edits is left until that is wanted.

**[B08] The Score folds a shot to one row.** Each shot is a row that opens to what is in it, closed at first except the selected shot's ([F05]). The ruler shows each shot's stretch with its name and kind. The user asked for Score features to keep a long file manageable, and this is the first; the plan may add to it, such as showing the selected shot alone.

**[B09] The Control Panel plays and loops one shot.** With a shot selected, Play can run from its marker to the next, and Loop repeats that stretch. This is Director's go-to and stop, as the app's playhead, and it is what makes a shot workable as if it were its own scene.

**[B10] The Stage shows the camera's cards.** The engine's cards are on in the app (format [B12]): a `camera` shot is its card, a `split` shows the card on the camera's half, and an `overlay` shows its scrim and content over the card, so a title is seen as it will sit over the speaker.

**[B11] The sound is silent across a shot that adds time.** Where a shot has a written `length`, the take stops at that point and takes up again after it, and the playback clock is the video's time, not the take's ([F06]).

**[B12] A prompt says which shot is being worked in.** With a shot selected, the prompt carries that shot's name, kind, note, span and lines, and the other shots by number, name, kind and note ([F07]). The instructions say a shot is drawn inside its own table and on its own time, that its things are placed in the half's space for a split, and that nothing is timed past the shot's end.

**[B13] Make Cast for Script… reads the shots' notes with the script.** A note often names a thing the prose never does. The cast prompt carries each shot's name, kind and note after the script, and the assistant lists what they name as it lists what the script names. So the order of the tools is treatment, script, breakdown, cast.

**[B14] The to-camera loop is said where the user will read it.** Before the shoot, the times are an estimate from the script. After it, the user rough-cuts the camera track in Final Cut, exports its audio, and gives that to Liven as the take; every cut then lands on what was said. Nothing new is built for this: it is the narration's existing take and words. `docs/liven.md`, "The app", says it in those steps.

**[B15] The app's words are Director's.** The tab is the Breakdown, a shot's marker is a Marker, and the Window menu lists the Breakdown among the window's parts. `docs/liven.md`, "The app", and `CLAUDE.md` gain their entries.

---

## Open Questions {#open-questions}

- **What the list's edits write depends on how a shot's things are written.** The format's brief leaves open whether a shot's things are nested under its table or are the file's own tables naming their shot. Adding, splitting, removing and renaming a shot ([B03]), and which shot a new thing dropped on the Stage goes into, all follow from it. This arc opens after that is settled.
- **What the Stage and the inspector do with a thing in a shot.** Every gesture edits by an address (`SceneFile`, `SceneLayout`, `Placing`). Whether a thing in a shot is picked, moved and inspected as any other, and in which space a split's things are dragged, needs a reading of those once the format has landed.
- **Splitting a drawn shot.** Splitting a shot that holds things has to say which half keeps them. The simple rule is the first; whether that is right wants a try in the app.

---

## Non-goals {#non-goals}

- **A project document or a project window.** Rejected by [B01].
- **A guidance file.** Not now, by [B07]. The rules are in the instructions and a video's own line is in the file.
- **Proposing by comments in the script.** The first sketch's idea; the breakdown is in the file.
- **Drawing the shots in one go.** Make Breakdown proposes and stops. Each shot is drawn in the ordinary way, with the assistant or by hand, one at a time.
- **Export.** Export Shots…, the shot list and the animatic are the third brief's.
- **A shot in its own file.** Not now, by the user's call.

---

## Exit {#exit}

**An arc**, `liven-breakdown-app`, opened once `liven-breakdown-format` has landed. Its first steps, in an order that leaves something usable at each:

1. The Breakdown tab, read-only: the rows and their stages from the engine's schedule, and selection that moves the playhead ([B01], [B02]).
2. The Score: a shot folds to one row, the ruler shows the shots, and a marker's drag writes a cue ([B04], [B08]).
3. Playing and looping one shot, the cards on the Stage, and the sound across added time ([B09], [B10], [B11]).
4. The list's edits ([B03]).
5. Make Breakdown for Script…, its prompt, the rules of thumb in the instructions, and proposing again ([B05], [B06], [B07]).
6. What a prompt carries of the shots, and the cast prompt's notes ([B12], [B13]).
7. The reference, `CLAUDE.md` and the tests ([B14], [B15]).

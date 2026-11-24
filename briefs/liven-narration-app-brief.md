# Liven narration: the app

**Purpose:** A script or a recorded take must be attachable to a prompt, shown as its own thing in the transcript, heard with the scene, seen against the timeline, and corrected where it was recognized wrongly. The app today takes no file on a prompt, plays no sound and shows no words.

This is the second of three briefs. It builds on `liven-narration-engine-brief.md`, whose labels are cited here as "engine [B..]"; `liven-narration-assistant-brief.md` follows it.

---

## Purpose {#purpose}

The user's words:

> These script and audio assets must be attachable to a prompt I can submit and must also be shown specially in the transcript. The text should be shown specially as well, if it was recognized from audio, and in such a way that I can make corrections.
>
> I want to freely refer to the text or the graphics to refine and hone the match-ups between script/text and the graphics.

---

## Evidence {#evidence}

**[F01] The prompt entry takes names, not files.** Underling's entry draws a known name after a trigger character as a chip (`Sources/Underling/Completion.swift`, `EntryView.swift`), and Liven registers `!`, `@` and `&`. Nothing in the entry or the sidebar registers for a dragged or pasted file. **(verified, by search)**

**[F02] A turn holds a typed prompt and reply blocks only.** `Turn` in `Sources/Underling/Transcript.swift` has `prompt: String` and `blocks`, and a `Block.Kind` is `text`, `thinking` or `tool`. There is no place for something the user attached. `Turn` is `Codable` and is what `TranscriptStore` keeps under `~/Library/Application Support/Liven/Transcripts/`. **(verified, read from code)**

**[F03] The app has no audio.** Playback is `PlayClock`, `FrameCache` and `FrameScheduler` in `Sources/LivenAppCore/Playback.swift`, a clock over drawn frames. **(verified, read from code)**

**[F04] The timeline already has a band for named times.** The ruler carries the time, and under it a band holds the beats, the stills and the end; dragging a beat's marker writes `beats.<name>` and everything timed to it follows (`TimelineBeats`, and `docs/liven.md`, "The app"). **(verified, read from the reference)**

**[F05] The app already watches a sidecar file.** The `<scene>.data.json` beside a scene is watched and the scene re-read when it changes (`Watching`, `SceneLoad`). **(verified, from the project's layout notes)**

**[F06] Phraso has a settled way to correct words.** Its transcript is word chips, and `/u/src/phraso/briefs/phraso-transcript-editing-brief.md` records the behavior the user chose: the first click selects the whole word and a second places the caret; Return and Escape both save and drop focus; Delete on a selected word removes it and selects the next; a chip left empty is removed; a click in the gap between two chips inserts a word, which takes the pause between its neighbors or half the previous word's time; every change is one undo step. **(verified, read from the brief)**

**[F07] Every edit to a scene goes through one path.** `Editing` saves through `SceneFile`, re-applies and registers undo; a picture's rename is one undo step that also writes other files (`PictureRename`). **(verified, from the project's layout notes)**

---

## Decisions {#decisions}

**[B01] A file dropped, pasted or chosen onto the prompt entry becomes an attachment.** It stands as a chip in a row above the entry's text, with its name, its kind and a button to remove it. A text file and an audio file are the two kinds this arc handles; an audio kind is anything `AVAudioFile` or a movie's audio track reads. Underling's entry learns attachments in general ([F01]); which kinds are accepted and what sending one does is the host's.

**[B02] Sending an attached script or take makes it the scene's narration.** The file is copied beside the scene (a take into `audio/`, a script as `<scene>.script.md`), `[narration]` is written to name it, and the words file is made by the engine's `transcribe` (engine [B11]): recognized, aligned or estimated by what the scene now has. The copy, the scene's edit and the words file are one undo step ([F07]). An attachment with an empty prompt is allowed: it sets the narration and asks the model nothing.

**[B03] A scene has one narration.** A second take replaces the first's times, and by engine [B01] the scene re-times itself. A second script replaces the first's text. The older file stays in the scene's folder; removing media is the user's.

**[B04] A turn carries its attachments, and the transcript draws each as a block of its own.** `Turn` gains a list of attachments ([F02]), each a kind, a name and a path, decoded as empty from every transcript already kept. Underling draws an attachment's header and asks the host for its body, so Underling still knows nothing of Liven.

**[B05] The narration block shows the take and its words.** Its header has the take's name and length. Its body has a Play button with the take's waveform, where there is a take, and the text as word chips in reading order. A word marked `heard` (engine [B05]) is drawn in the caution tone until it is confirmed; where the times are estimated the header says so. A word that a cued beat lands on shows the beat's name.

**[B06] Words are corrected in the block, as Phraso corrects them.** The behavior is [F06]'s, unchanged, so the two apps feel the same and Phraso can take this view when it moves onto Underling. An edit or a click on a `heard` word and Return confirms it and clears its mark. The chip view lives in Underling, since nothing in it is Liven's.

**[B07] The block is a live view of the words file, never a copy.** Every narration block in a transcript, and the timeline's lane, show the file as it stands now. A correction writes the file through Underling's type, the scene is re-read as it is for `<scene>.data.json` ([F05]), and the correction is one undo step of the document ([F07]). If a correction removes a word a cue quotes, the scene is refused by engine [B03] and the app shows that message as it shows any broken scene; undo puts the word back.

**[B08] The app plays the take with the scene.** Play starts the take at the playhead's time and the scene's clock follows the audio's, so the picture cannot drift from the sound. Scrubbing moves both. A scene without a take plays as now ([F03]). Settings gains a switch to mute it.

**[B09] The timeline gains a narration lane under the ruler's band.** It draws the take's waveform and each word at its time. A cued beat's marker in the band ([F04]) is tied by a line to its word. Dragging a cued beat's marker onto another word rewrites its `cue` and `on`; dragging a plain beat onto a word makes it cued. A drag that lands on no word leaves a cued beat as it was. Where a beat's drag snaps, words are snap targets.

**[B10] Words are selectable, and the selection is the document's.** A click or a drag across words in the block or the lane selects them, and the canvas's selection is kept beside it, so a shape and a phrase can both be selected at once. A click on a word moves the playhead to it. What the selection is for, in a prompt, is the assistant brief's. Settled with the user: no new trigger character for words.

**[B11] Save As… and templates carry the narration.** The words file, the script and the take travel with a scene wherever its bindings and data do.

---

## Calls you have not seen {#unseen-calls}

- The script's copy is named `<scene>.script.md` and a take goes into `audio/` beside the scene ([B02]); say otherwise to change either.
- An attachment with an empty prompt is sent ([B02]); the alternative is to require a sentence.
- A long pasted text is not turned into an attachment by itself; a script is attached as a file, or typed into the prompt as ordinary text. Say if a paste over some length should become one.
- A second take replaces the first without asking ([B03]), since it is one undo step.
- The lane is always shown when the scene has a narration; hiding it could be a Timeline setting.
- A cued word in the block shows its beat's name ([B05]); this could be left to the lane alone.

---

## Open Questions {#open-questions}

- How the scene's clock follows the audio's during playback when frames are drawn slower than real time ([B08]). The frame cache draws ahead of the playhead; whether a late frame is skipped or the sound waits is a feel question that playing a real scene would settle.

---

## Non-goals {#non-goals}

- **Sound in an exported movie.** Settled with the user for the first cut.
- **Recording a take in the app.** Takes are recorded elsewhere and attached.
- **Editing the audio.** Cutting a flub is done before attaching; a re-cut file is a new take.
- **A fourth trigger character for words.** Settled with the user: selection and plain quoting cover it.
- **Moving a word's time by dragging it in the lane.** Times come from the take; a correction changes text, and inserting a word takes time from its neighbors ([F06]).
- **Card breaks.** Phraso's `break` mark is kept in the file and neither shown nor edited here.

---

## Exit {#exit}

An arc, after the engine brief's has landed. A shape for its first steps:

1. Attachments on Underling's entry and on `Turn`, with the host-drawn block ([B01], [B04]).
2. Sending an attachment: the copies, `[narration]` and the words file as one undo step ([B02], [B03]), with the words file watched ([B07]).
3. Underling's word chips with Phraso's editing behavior, then the narration block around them ([B05], [B06]).
4. Playing the take with the scene ([B08]).
5. The lane, cued beats tied to words, and dragging a beat onto a word ([B09]).
6. Selecting words in the block and the lane ([B10]), then Save As… and templates ([B11]).

The logic that needs no window goes in LivenAppCore and Underling with tests, as the rest of the app's does; the built app is run once at the end on the engine arc's example scene.

<!-- tug-brief: ed7f1278 -->
# Import that gets a movie started

**Purpose:** Importing is the first thing a new user does, and in ordinary cases it leaves them with half a movie and no word on what to do next. Whatever a user brings, through any door and dropped anywhere, the movie should end up with everything that file can give it with no model, and the user should be told what comes next.

---

## Purpose {#purpose}

The user imported a 13-minute take into a new movie, made a breakdown, and asked: "I imported some audio, did a breakdown. Why is there no *script*?" Then:

> This is really kind of crazy that the workflow is in such poor state now. We need to do a far better job of helping the user get started making liven movies with import from resources they have. Think through the various paths that a user might reasonably take. We need to have really, very good, sensible behavior for the things that users are likely to do.

And of dropping:

> When I create a new document, the app is very particular about where I drop the content, which is kind of crazy. If I have a new document, I should be able to drop my content just about anywhere and have it be recognized for the import experience.

---

## Evidence {#evidence}

All read from the code and from `~/Desktop/vid-knowing/knowing.liven`, the user's movie. Nothing here was measured by running the app, except [F03]'s refusal, which the user reported.

**[F01] A take leaves no script.** `Narrating.change` (`Sources/LivenAppCore/Narrating.swift`) writes a script only where a script was attached. A take alone writes `[narration].audio` and the words file. `knowing.liven` reads `narration = { audio = "audio/knowing-what-to-ask-for.m4a" }`, with 800 s of heard words beside it and no `knowing.script.md`. The Script view then shows "This movie's narration names no script." over a Start Script button (`ScriptPane`). **(verified)**

**[F02] Start Script writes one short line a phrase.** `ScriptEditing.start` joins `NarrationWords.lines()` with single newlines. A line ends at a sentence end, a pause of 0.6 s or twelve words (`Sources/LivenKit/Narration.swift`). The result has no paragraphs, and shot comments and New Shot work by paragraph. **(verified)**

**[F03] Where a drop lands decides whether it works.** The window's content view (`DropView`, `LibraryActions.swift`) registers for file drops and imports them. Views inside it that register for files take the drag first, and AppKit does not fall through when they refuse:

- The assistant panel (`SidebarView.swift`, `overStrip`) returns no operation unless the pointer is over the prompt's strip. The invitation "Drop a script, a take, a picture or a video on the window" stands in the transcript's place, where a drop is refused.
- The Cast (`LibraryPanel.swift`) takes one picture or font, and only over a part.
- The Script's text view takes a dropped file as text. I read that `UnderlingScriptTextView.performDragOperation` passes to `NSTextView`; that it types the file's path is inferred from `NSTextView`'s behavior, not run.

**(verified, but for the last clause)**

**[F04] A drop is refused for reasons unrelated to importing.** `DocumentWindowController.takesDrops` requires that the movie loads, is drawn as a `Scene`, shows no state and is not exporting. A script or a take needs none of those. An import asked while a turn runs is refused in the bar (`Importing.waiting`). **(verified)**

**[F05] A long video is copied whole.** A video with sound past three minutes is sorted as a take (`Importing.kind(ofVideo:sound:)`), and `Narrating.takeCopy` copies the take's file into `audio/`. The user's video is 50,562,814,922 bytes. **(verified)**

**[F06] A long video without sound is an error.** It stays a video, and `ReferenceReading.movie` refuses one past `longest` (180 s): "cut a shorter stretch of it to read". **(verified)**

**[F07] A folder and the usual script formats are refused.** `Importing.kind(of:)` sorts by `Attachment.Kind.guess`, which knows plain text, markdown, sound, video and images. A folder, RTF, Word or PDF has no picture and no sound, so it is `.other`: "is not something Liven imports." **(verified)**

**[F08] Two files of one talk are two takes.** `Narrating.change` takes the last take attached. A `.mov` and its `.m4a` dropped together both sort as takes; which wins is the drop's order, and nothing is said. **(verified)**

**[F09] With no connection the import ends in a note.** `importSorted` lands what goes by rule and tells the bar that no connection is set up. Nothing names a next step. **(verified)**

**[F10] The invitation shows only in an untitled window.** `Importing.invites(untitled:turns:)`. A saved movie with nothing in it gets none, though `Development.isBlank` already says when a movie is empty. **(verified)**

**[F11] A breakdown from a script with no headings has no scenes.** `BreakdownForScript.prompt` asks for `[scene.<name>]` tables only from the script's headings. `knowing.liven` has 43 shots, no `[scene.*]` table, and five section names written as TOML comments (lines 12, 28, 70, 127, 194). **(verified)**

**[F12] A movie with heard words and no script already reads those words as its script elsewhere.** `CastForScript.script(for:)` falls back to the words file's lines, which is how the breakdown was made at all. The Script view is the one reader that does not. **(verified)**

---

## Decisions {#decisions}

**[B01] A take always leaves a script.** Importing a take writes the take, its heard words and `<movie>.script.md`, named in `[narration]`, as the one undo step Set Narration already is. The user's question is the argument: a movie with words and no script is half made, and every later step (Script view, shot comments, headings, cast comments) lives in the script.

**[B02] A script made from a take is prose in paragraphs.** Sentences are joined by spaces; a new paragraph starts at a pause of about a second or after about five sentences. The exact numbers are the implementer's, tuned on `knowing.words.json`. It must align with the take's words word for word, so the words file does not change when the script is written. Start Script writes the same text ([F02]).

**[B03] An old movie gets its script the first time the Script view shows.** A movie with a take, heard words and no script has its script written when the Script view is first shown, as one undo step, with no question. The user chose this over keeping the Start Script button for such a movie. Start Script stays for a movie with no words at all, where it writes an empty script.

**[B04] A script imported later replaces one made from the take.** The take's words are aligned to it, as a script and a take together are today. Where the made script has been edited since it was written, the import asks before replacing; unedited, it does not. Undo puts the old script back either way.

**[B05] A video's sound is extracted, never copied.** A video that becomes the take has its sound written to `audio/<name>.m4a`, and `[narration].audio` names that. The video stays where it is and is never copied. The report says so. [F05] is the argument: a draft's folder under Application Support must not gain 50 GB.

**[B06] A video is read at any length, by frames sampled across the whole of it.** A video past three minutes is no longer refused. It is read across its whole length at a coarser step, so its reading holds about as many pictures as a three-minute video's does, and the reading says how it was read. The user chose this over reading the first three minutes. A long video with sound is still the take first ([B05]) and is not also read.

**[B07] The set of files is resolved before anything lands.**

- A folder is its files, to any depth, less hidden files and the files Liven writes.
- Of two files that would both be the take, an audio file wins over a video, and of two of a kind the longer wins. The report names what was left out and why.
- RTF, Word and PDF text is read as a script; its plain text is what `<movie>.script.md` holds. A caption file (SRT, VTT) is read as a script with its timings dropped.
- A file that is none of the kinds is named in the bar with what Liven does import. It never stops the rest of the set.

**[B08] One router decides what a dragged file does, by where it is and whether the movie is blank.** A blank movie is one where `Development.isBlank`.

| Dropped on | Blank movie | Movie under way |
|---|---|---|
| Stage, Score, Storyboard, inspector, toolbar | import | a cast file is placed, anything else imported |
| Assistant transcript | import | import |
| Prompt strip | attach | attach |
| Prompt text | link | link |
| Cast, on a part | import | picture, font or drawing joins the part; anything else imported |
| Breakdown tab | import | import |
| Script | import | import, never a path typed in |

The strip and the prompt's text keep their meaning because they are the two places a user aims at. Everything else is the window. No view inside the window refuses a file the window would import.

**[B09] A blank movie is one whole target.** While files are over a blank movie's window, the window shows one outline and the words "Drop to import". The invitation shows for any blank movie whose conversation has no turn, saved or not ([F10]).

**[B10] Only an export refuses a drop.** A drop is taken while a state is shown and while the movie does not load. A drop during a running turn waits and is imported when the turn ends, with the bar saying so, in the place of today's refusal.

**[B11] Every import ends on a next step.** The report of what landed is short: what the narration now is, its word count and its length. With a connection the proposed choices follow, as now. With none, the turn ends on buttons for what needs no model (Open Script) and one that opens Settings ▸ AI.

**[B12] A breakdown has scenes where the script has sections.** A script with headings gives scenes from them, as now. For a script with none and more than about twelve shots, the prompt asks for `[scene.<name>]` tables grouping the shots. The prompt says a section is never written as a comment in the movie file ([F11]).

**[B13] `knowing.liven` is repaired by hand.** Its five comments become `[scene.<name>]` tables, each `from` its first shot. Its script arrives by [B03] the next time its Script view shows.

---

## Non-goals {#non-goals}

- **No change to what the assistant proposes for a picture, a short video or a Tug transcript.** Those readings and their choices stand.
- **A caption file's timings are not used as the words' times.** A take heard by the recognizer is the one source of heard times. Captions timed against a video are not a take's times once the sound is extracted and edited.
- **A long video with sound is not also read as a reference.** It is a talk to camera in the cases seen; its pictures say little. It can be imported again as a reference by a later change if that is wanted.
- **Reading a long video by its first three minutes.** Rejected by the user for [B06].
- **Keeping Start Script as the only way to a script for an old movie.** Rejected by the user for [B03].
- **Writing headings into the script from a breakdown's scenes.** The scenes are written as tables ([B12]); the script is the user's text and is not rewritten by a breakdown.

---

## Exit {#exit}

**An arc.** The work falls into parts that can land in this order, each leaving the app better than before:

1. The script from a take: the paragraph text ([B02]), written at import ([B01]), by Start Script, and by the Script view for an old movie ([B03]); the later script's replacement and its one question ([B04]).
2. The drop router ([B08]), the blank movie's target and invitation ([B09]), and what refuses a drop ([B10]).
3. The set ([B07]): folders, two takes, the other script formats; and a video's sound extracted ([B05]).
4. A long video read across its length ([B06]).
5. The next step with no connection ([B11]) and the scenes rule in the breakdown prompt ([B12]).
6. `knowing.liven` repaired ([B13]), which is outside the repo and is done on the user's file.

`docs/liven.md`, "The app", and `CLAUDE.md` say how import works today and change with each part. No part touches the engine's drawing, so the posted Shorts' frames are not at risk; `./check-frames` still closes the arc.

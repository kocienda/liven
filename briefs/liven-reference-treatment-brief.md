<!-- tug-brief: d624f579 -->
# Reading a reference into a treatment

**Purpose:** Liven should look at an image or a movie and write down what it tells, shot by shot, so a scene can tell the same thing in Liven's own styles. What carries over is the narrative, never the art.

---

## Purpose {#purpose}

The user's words: "I want a feature where Liven can look at an image or a movie and decompose it, to produce a script that describe what that content is, in such a way that it can mimic that content, but in Liven styles. The idea *is not* about the art in the content I submit, but about the *narrative* of the content."

So a reference is a storyboard to learn from, not a picture to trace. Who is in it, what they do, in what order and at what pace are what is wanted. How it looks comes entirely from the scene's own style and cast.

---

## Evidence {#evidence}

**[F01] The prompt refuses every image, and takes a movie only for its sound.** `Attaching.attachment(for:)` in `Sources/LivenAppCore/Attaching.swift` returns nil for `.image`, and for `.audio` and `.file` returns an audio attachment when `hasSound` finds an audio track. Its refusal says the prompt takes "a script as a text file, or a take as a recording or a movie with sound". A movie attached today is therefore a take. **(verified)**

**[F02] A sent script or take becomes the scene's narration.** `Narrating` in `Sources/LivenAppCore/Narrating.swift` copies it beside the scene, names it in `[narration]` and makes its words, as one change undone as one. **(verified by its declarations and `CLAUDE.md`; the body was not read line by line)**

**[F03] Make Cast for Script… is the pattern of a prepared prompt with a stop in the middle.** `CastForScript.prompt` in `Sources/LivenAppCore/CastForScript.swift` sends one message in the scene's own conversation that asks for a list only, says "Draw nothing yet, and change nothing: answer with the list and stop", and names what happens once the user confirms. It never changes the scene file. **(verified)**

**[F04] The recognizer already hears a movie's speech as words with their times.** `Transcribing` in `Sources/LivenAppCore/Transcribing.swift` is the one way a scene's words are made from a take, a script or both, and `liven transcribe` uses it too. A take is anything with sound AVFoundation reads, a movie's audio track included ([F01]). **(verified from `CLAUDE.md` and the file's presence; not exercised on a movie in this session)**

**[F05] Nothing in the tree reads a movie's picture.** The engine writes movies (`writeMovie` in `Sources/LivenKit/Output.swift`); no code samples frames from one or finds its cuts. This is the new mechanical work. **(inferred from `CLAUDE.md`'s account of every source file, which names no such reader; a search of `Sources/` for `AVAssetImageGenerator` would confirm it)**

**[F06] Pictures already reach the assistant through both connections.** `PromptContext` in `Sources/LivenAppCore/PromptContext.swift` sends the Stage's frame as a PNG scaled to a modest longest side, and a named cast member's picture as an image through the API and as a file through Claude Code. **(verified)**

**[F07] The engine already draws a stretch of time as one labeled grid of frames.** `Drawing.strip(from:to:count:guides:)` in `Sources/LivenKit/Strip.swift` is what `still --strip` and `draw_frame`'s `through` use. It draws a scene's frames, not arbitrary pictures. **(verified by its signature; whether its grid layout can be shared with a reference's strips was not read)**

**[F08] `script` is taken.** `[narration].script` names the spoken prose a scene's words are made from, and Make Cast for Script… reads it ([F03]). **(verified)**

**[F09] The command imports two things from LivenAppCore today**, `Cast.take` and `Transcribing`, per `CLAUDE.md`. A third is a change to that sentence. **(verified from `CLAUDE.md`)**

---

## Decisions {#decisions}

**[B01] The reference is read into a treatment, a text file, and only that text reaches the scene.** This is what keeps the art out: the scene is written from words about roles, actions and timing, by an assistant that draws in the scene's manner from the cast. No pixel of the reference is traced, sampled for color or placed in the scene.

**[B02] The document is called a treatment, not a script.** `script` already means the spoken prose ([F08]), and a treatment is the film word for a narrative told before it is shot. It is plain markdown beside the scene, `<scene>.treatment.md`.

**[B03] A treatment is a logline and then one entry per shot.** Each entry holds its span (start and end), its roles (who and what is in it, named as roles, never as looks), its action (what each role does, in verbs), its words (what is said and what text is on screen), its point (what the shot is for in the story) and its casting (each role tied to a cast member's name, each action to a named move or behavior where one fits, a missing member marked as to be made).

**[B04] The engine never reads the treatment.** It is for the user and the assistant. Nothing in `LivenKit` parses it, `liven check` says nothing of it, and a scene draws the same with or without it. This keeps the format soft while it is being learned.

**[B05] The Mac does the mechanical reading, with no model.** For a movie, AVFoundation samples frames, cuts are found by frame difference, and each shot is drawn as a labeled strip of its frames with their times, since a model cannot watch a movie but can read strips ([F05], [F07]). The movie's speech goes through the recognizer that hears a take ([F04]). An image is the one-shot case, sent as it is at the modest size a Stage frame is sent at ([F06]).

**[B06] The assistant writes the treatment from a prepared prompt, in the scene's own conversation.** The prompt tells it to name roles, actions and timing and to leave the art out, and gives it the strips, the cut times, the heard words and the cast list. This is Make Cast for Script…'s shape ([F03]), through both connections: strips as images through the API and as files through Claude Code ([F06]).

**[B07] Nothing is drawn until the user confirms the treatment.** The first answer is the treatment and a stop. The user corrects it there, a role renamed or a shot cut, and only a confirmed treatment is made into a scene. A wrong reading caught in text costs a sentence; caught in a drawn scene it costs the scene.

**[B08] Everything after the confirmed treatment is machinery Liven has.** Missing cast members are made as Make Cast for Script… makes them, the spoken words become the scene's narration, and the shots become beats, shapes and acts written by the assistant as any scene is.

**[B09] Spoken words go into the treatment as heard.** The assistant does not paraphrase them unasked. They are the user's to rewrite at the stop in [B07], which is where the user decides how close to the reference's wording the scene stays.

**[B10] Timing survives through the narration where there is speech.** The scene's beats quote the narration's words, as the pacing instruction already requires, so the reference's pace comes across without times typed in. A silent reference carries its shot spans as plain beats.

**[B11] A reference is at most about three minutes in the first version.** A longer one is refused with the reason. The limit is on what a single prompt can carry as strips and still be read well; it is a number to revisit once real references have been read.

**[B12] The app's door is File ▸ Make Treatment from Reference…, beside Make Cast for Script….** It asks for the file, does the reading and sends the prepared prompt. It is hidden in a prop's window as Make Cast for Script… is.

**[B13] The command gets only the mechanical half.** One verb writes a movie's strips and cut times to a folder, and its words where it has speech. The command has no model, so it writes no treatment. The reading lives in LivenAppCore, where `Transcribing` is, and becomes the third thing the command imports from it ([F09]).

---

## Open Questions {#open-questions}

- **How a movie on the prompt is told from a take.** The sketch said the prompt takes an image or a movie as a reference. An image has no other meaning there, so it can be a reference outright. A movie with sound is a take today ([F01], [F02]), and making it the scene's narration is the opposite of reading it as a reference. Recommended: on the prompt, an image is a reference and a movie stays a take; a movie is read as a reference only through the menu item of [B12]. The user settles this, since it changes what dropping a movie on the prompt does.

- **Whether the reference's sound ever plays in the scene.** [B08] makes the spoken words the scene's narration. Recommended: the words are written as the scene's script, with `[narration]`'s rate set from the reference's measured speaking rate and the words file estimated from it, and the reference's audio is never copied beside the scene or named as its take. The user's own take then re-times every beat. The alternative, keeping the audio as a stand-in take, gives exact times and plays someone else's voice in the user's scene.

- **How many frames a shot shows, and how a cut is told from fast motion.** These are tuning numbers that only real references settle. A first pass and a handful of references of different kinds (a screen recording, a cut commercial, a slow explainer) would settle them.

- **The verb's name in [B13].** `liven shots` says what it writes. It is a small call and can be made when the verb is written.

---

## Non-goals {#non-goals}

- **Copying the reference's look.** No tracing, no palette taken from it, no likeness of its characters, no layout matched to the pixel. The feature is refused its own purpose if the art crosses over ([B01]).

- **Using the reference as a picture in the scene.** A picture for a scene is dropped on the Stage or the Cast, as today. A reference is read and left where it was.

- **Going straight from reference to scene.** Rejected for [B07]: the reading is the part most likely to be wrong, and text is the cheap place to correct it.

- **A treatment the engine reads.** Rejected for [B04]. A machine-read format would have to be right before anyone has written ten treatments.

- **Reading the reference with a model of Liven's own, or on-device vision.** The assistant the scene already talks to does the looking, through the connections that exist.

- **Long references.** Past the limit of [B11], splitting a movie into parts and stitching their treatments is not attempted.

- **The command writing a treatment.** It has no model ([B13]).

---

## Exit {#exit}

An arc. Its raw material, in the order the parts depend on one another:

- The reading: frames sampled from a movie, cuts found, each shot drawn as a labeled strip, held to the length limit, with tests over a short fixture movie whose cuts are known.
- The words of a movie's speech, through `Transcribing`, without touching the scene's `[narration]`.
- The treatment: its file beside the scene, the prepared prompt with the stop, and the second half that makes the cast, the narration and the scene from a confirmed treatment.
- The app's door: the menu item, the image as a reference on the prompt, and the strips sent through both connections.
- The command's verb.
- `docs/liven.md`, "The app", and `CLAUDE.md`'s layout, which name every file and menu item.

The two open questions the user must settle, the movie on the prompt and the reference's sound, are best answered before the treatment's second half is written, since both change what a confirmed treatment writes into the scene.

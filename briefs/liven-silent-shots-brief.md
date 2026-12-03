<!-- tug-brief: d76c1501 -->
# Silent shots

**Purpose:** A video recorded as one take often wants a silent title graphic between two spoken stretches, and Liven's Script gives no way to put one there. The shot that exists for it lands after the pause the take already holds instead of covering it.

---

## Purpose {#purpose}

The user recorded the audio and video of `knowing.liven` first and made the movie from the take. Between shot 15 (`he-knew`) and shot 16 (`segue-delphi`) they stopped speaking on purpose:

> When I did the recording, I simply ended scene 15, with the assumption that I would have some silence, and a card, or a title graphic of some sort, before I get into scene 16. Unfortunately, there is no way for me to add a card like that or a shot like that, a graphic shot, I imagine, into liven as it is now.

They asked how such a shot should be added to a script and a shot list. Shown the sketch, they accepted all of it and settled its one open call: the silent shot has a length of its own.

---

## Evidence {#evidence}

**[F01] The engine already draws a shot that adds its own time.** A shot that writes `length` in place of a `cue` adds that many seconds at the place it stands, and every later word and quoted marker moves by it (`docs/liven.md`, "Shots: a whole video in one file"; `Sources/LivenKit/Shots.swift`). On a copy of `knowing.liven` in `/tmp`, a `graphic` shot with `length = 3` between `he-knew` and `segue-delphi` read cleanly with `liven check` and `liven shots`: it runs 187.20 s to 190.20 s, `segue-delphi` starts at 190.20 s, and the video ends at 795.90 s where it ended at 792.90 s. **(verified)**

**[F02] The Shots tab can already make one, as a camera shot.** `ShotsEditing.add` (`Sources/LivenAppCore/ShotsEditing.swift`) puts a shot with `length` 3 after the selected one, of kind `camera` where the video is shot to camera and `graphic` only for a voice-over. A title graphic therefore takes Add Shot and then a change of kind. **(verified, by reading the code)**

**[F03] The Script cannot make one.** New Shot there makes a shot at the caret's word or over the selected words (`Sources/LivenAppCore/NewShot.swift`, `ScriptHeads.newShot`), and a shot comment makes a shot over the paragraph after it (`Sources/LivenAppCore/ScriptShotComments.swift`). Neither can make a shot with no words. **(verified, by reading the code)**

**[F04] The Script shows a wordless shot stacked on the next shot's head.** `ScriptHeads.heads` places a shot that has no words at the next worded shot's first word, marked `beforeNext`, with no stretch and no section of its own (`Sources/LivenAppCore/ScriptHeads.swift`). **(verified, by reading the code; how it looks on screen was not looked at)**

**[F05] The script file cannot ask for one.** A shot comment's grammar is `<!-- shot [kind] name: note -->`, with no length, so nothing in a script says a silent shot belongs at a place, and Make Shots for Script… has nothing to keep. **(verified, by reading `ScriptShotComments.swift`)**

**[F06] The take already holds a pause where the shot goes.** In `knowing.words.json`, "better." ends at 185.28 s and "So" starts at 187.20 s: 1.92 s of silence, which belongs to `he-knew`. A `length` shot stands after it, so the speaker sits silent on camera for 1.92 s before the graphic starts. **(verified, from the words file)**

**[F07] The engine cannot say "cover the pause, and run longer than it".** `liven check` notes each `length` shot on a heard take and advises a `cue` with `edge = "end"` on the last word before the pause. That form gives a shot exactly as long as the pause, 1.92 s here, and `docs/liven.md` lists a `cue` beside a `length` among the refusals. **(the note verified by running `liven check`; the refusal read in the reference, not in the code)**

**[F08] The exports and the sound already handle added time.** The take is silent across a shot that adds time on playback (`NarrationSound.swift`, `TakeMap`) and in the animatic, and Export Shots… writes the shot's video and its row (`docs/liven.md`, "The animatic"). **(read in the reference and the code's comments; not run)**

---

## Decisions {#decisions}

**[B01] A shot may write a `cue` with `edge = "end"` and a `length` together: a silent shot.** It starts when the cued word ends. Its silence is the take's pause, from that word's end to the start of the next word spoken, plus added time: it adds `length` less the pause, and nothing where the pause is the longer. The added time stands where the next word starts in the take, so the take is silent across it exactly as it is across a `length` shot's time today. For `knowing.liven`, `cue = "make it better"`, `edge = "end"`, `length = 4` runs 185.28 s to 189.28 s and adds 2.08 s. This was the user's call: the graphic covers the dead air an editor would cut anyway, and still lasts as long as it is asked to. A `length` beside a `cue` with any other `edge` stays refused, since a shot that starts on a word's start is an ordinary spoken shot.

**[B02] A silent shot ends where the next shot starts, as every shot does.** Where the next shot is cued on the next word spoken, the silent shot is as long as its `length`, or the pause where that is longer. Where the next shot is cued later, the words between are spoken in the silent shot, and `liven check` notes it rather than refusing: a head dragged in the Script must not break the movie.

**[B03] A plain `length` shot stays as it is.** It is the form for a title before the first word and an end card after the last, where no word stands before the pause or none after it. Every movie written today reads and draws the same.

**[B04] One command, New Silent Shot, makes one from each of the three editors.** In the Script, with the caret between two shots it puts the shot there; with the caret inside a shot it splits that shot at the caret's word and puts the silent shot between the halves. In the Shots tab, Add Shot becomes this command and puts it after the selected shot. In the Storyboard it puts it after the selected board. One command in three places is how New Shot already works, and a second way to do the same thing in one editor only is what made this hard to find.

**[B05] The new shot is `graphic`, 3 s, and its name takes the keys.** After a spoken word it writes the `cue`, `edge` and `length` of [B01], the cue the fewest words the narration says once, as a dropped head writes its cue today. Before the first word it writes `length` alone. A silent shot is asked for to show something, so `graphic` is the right default and `camera` the wrong one [F02].

**[B06] The Script draws a silent shot as a section of its own.** A full-width head stands between the two paragraphs with no text under it, showing the shot's kind, name and note, and its length as a field. A drag of the head onto a word moves the pause there, rewriting its cue to the word before.

**[B07] A shot comment can ask for a silent shot.** `<!-- shot graphic delphi-card +3s: The oracle at Delphi -->` on a line of its own names a silent shot at that place, taking no words; the `+3s` is its length. Make Shot and Make All Shots from Comments make it by [B05]'s rule, and Make Shots for Script… lists it as fixed with the other pending comments.

**[B08] `liven check` notes only what is still a double count.** A silent shot in [B01]'s form gets no note. A plain `length` shot that stands after a pause in a heard take keeps its note, which now says how long the pause is and names [B01]'s form as the fix.

**[B09] The words are "silent shot", never "card".** The engine's cards are the camera's stand-in frames, and a second meaning would confuse both. The reference already calls `Add Shot`'s result a silent shot.

**[B10] The reference and the instructions say it in the same arc.** `docs/liven.md`'s shots section and its account of the app, the two connections' shot instructions (`breakingDown`, `shotWorking`), `CLAUDE.md`'s layout and an example movie take the new form with the change, so the assistant writes a silent shot the way the app does.

---

## Open Questions {#open-questions}

- **The command's chord.** ⇧⌘Return beside New Shot's ⌘Return is the natural one; whether it is free in the Script and the prompt was not checked. Reading the key tables settles it.
- **A silent shot after the last word.** With no word after it, the pause is whatever the take holds past its last word. Whether [B01]'s form is allowed there or only plain `length` is a small call the arc can make from how `Shots` ends the video today.

---

## Non-goals {#non-goals}

- **Cutting time out of the take.** A silent shot shorter than the take's pause runs the whole pause. Taking time away is a different map between the take and the video, and nothing asked for it.
- **Editing the recording.** Liven still never writes the take; the editor cuts the footage to the shot list.
- **A new kind of shot.** A silent shot is any drawn kind with a start and a length; `graphic` is only its default.
- **Changing what a plain `length` shot does.** Rejected with [B03]: posted movies write it.

---

## Exit {#exit}

An arc. Its work falls in this order, the engine first since the app writes what the engine must read:

- The engine: `Shots` reads [B01]'s form, times it by [B01] and [B02], and reports its added time among `gaps`; the refusal narrows; `liven check`'s note changes by [B08]; `liven shots` says what a silent shot covers and adds. The posted Shorts' frames must not move (`./check-frames`).
- The app's edits: New Silent Shot in `ShotsEditing` and `ScriptHeads`, the split inside a shot, the Shots tab's and Storyboard's entry points, and the length field writing the new form.
- The Script: the silent shot's own section and head, and its drag.
- The shot comment's `+<n>s` and the prompt's list of fixed comments.
- The reference, the instructions, `CLAUDE.md` and an example, by [B10].

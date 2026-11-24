# Liven narration: fixups from the audit

**Purpose:** The audit of the three narration arcs found five defects: corrections lost on a new take, a markdown script read as spoken words, hyphenated words that do not match their spoken form, two places that name the take, and no progress shown while a take is heard in the app. None is structural; each is fixed here.

---

## Purpose {#purpose}

The user asked for an audit of the narration work as built, then: "write the fixup brief!"

The audit read the engine, Underling's speech code, the app's narration logic and the assistant's changes, ran the build, the tests and the frame gate (all green), and probed the command on a scratch scene. Its verdict was that the architecture is right and five defects want fixing before moving on. This brief is those five.

---

## Evidence {#evidence}

**[F01] A new take overwrites the words file with fresh recognition.** `liven transcribe` ends in `made.narration.write(to: out)` (`Sources/liven/main.swift`), and `Narrating.change` (`Sources/LivenAppCore/Narrating.swift`) writes whatever `Transcribing.make` returns. `Transcribing.make` (`Sources/LivenAppCore/Transcribing.swift`) never reads the words file already there. With a take and no script, every word the user corrected and every `break` is replaced, and a cue quoting a corrected word is then refused. **(verified, read from code)**

**[F02] A script is split at whitespace and nothing else.** `Narration.words(ofScript:)` (`Sources/Underling/Alignment.swift`) makes a word of every token that has a letter or digit. A scratch script holding a heading and a table gave, from `liven words`, the single line `Charts| Time| Line||---|---|| 0.48| Tug draws charts on-device, *right* in the transcript.|`. The app copies an attached script to `<scene>.script.md`, and the scripts in `vids` are markdown with headings and tables. **(verified, reproduced)**

**[F03] A hyphenated word compares as one word.** `comparable` drops everything but letters and digits, so `on-device` is `ondevice`. On the same scratch scene, `liven check` refused the cue `"on device"` as not spoken, while `liven words --find "on-device"` found it. Alignment pairs word against word by the same rule, so a take heard as "on device" against a script's `on-device` gives one mispair and one word marked heard-but-not-in-the-script. **(the cue refusal verified, reproduced; the alignment outcome read from code, not run on a take)**

**[F04] The comparison rule is written twice with nothing holding the copies equal.** `NarrationWords.comparable` in `Sources/LivenKit/Narration.swift` and `Narration.comparable` in `Sources/Underling/Alignment.swift` are the same lines, because LivenKit does not import Underling. No test in `Tests/LivenAppTests`, the one target that imports both, compares them. **(verified, by search)**

**[F05] The take is found two ways.** `NarrationBlock.read` (`Sources/LivenAppCore/NarrationBlock.swift`) takes the take to be the words file's `source` joined to the scene's folder; the lane and playback use the block's. The commands and `Narrating.change` use `[narration].audio`. Phraso writes `source` as an absolute path (`url.path` in its `Transcriber`), which joined to the scene's folder names nothing, so a words file saved by Phraso would leave the take unplayed and its waveform undrawn. **(the two paths verified, read from code; the Phraso case is inference from both, not run)**

**[F06] The app passes the recognizer no status.** `Transcribing.recognizer` is `{ url in try await Recognizer.recognize(url) }`, and `Hear` is `(URL) async throws -> Narration` with no way to report. The command passes `status:` and prints it. `Recognizer` reports "downloading the speech model" and "extracting the audio" through it, so in the app a first download of the speech model shows only a running turn. **(verified, read from code)**

---

## Decisions {#decisions}

**[B01] With no script, a new take is paired with the words already there.** `Transcribing.make` takes the words file's present narration, where there is one. With a take and no script, the newly heard words are aligned with it as a script is: a word the user confirmed or corrected keeps its text and loses no mark, a word still marked `heard` takes the new take's text and stays `heard`, and a paired word keeps its `break`. A word of the old file the new take does not say is dropped and reported; a word only the new take says is kept, marked `heard`. The take is the truth about what was said, which is why an old word is dropped here where a script's word is kept. Both `liven transcribe` and an attached take go this way, since both go through `Transcribing.make`.

**[B02] With a script, a paired word keeps its `break` from the words already there.** The script's text still wins, as engine [B08] of `liven-narration-engine-brief.md` decided. Only the card breaks are carried, matched by aligning the old words with the new.

**[B03] A script is spoken prose, and what is plainly not prose is left out.** `Narration.words(ofScript:)` leaves out a heading line, a table row, a rule, a fenced code block and an HTML comment, and drops emphasis marks from a word's ends, so `*so*` is the word `so`. What the first line of the report says gains a count of the lines left out. A script that has no word left after that is refused, saying it holds no spoken text. The copy keeps the name `<scene>.script.md`, since emphasis is markdown and `vids` writes it as a cue for the voice.

**[B04] A hyphen or a dash inside a word divides it for comparing, and for nothing else.** `on-device` stays one word in the words file, as the script writes it, and compares as the two words `on` and `device`. A cue's quote and `liven words --find` match it either way, `on = "device"` lands on it, and alignment pairs one written word with the several heard for it, giving it the span from the first's start to the last's end, and the reverse. An apostrophe still divides nothing.

**[B05] One test holds the two comparison rules equal.** A test in `Tests/LivenAppTests` runs LivenKit's and Underling's rules over the same words, the fixtures' and a list of hard cases, and fails where they differ. The duplication stays, because the engine does not import Underling ([F04]).

**[B06] `[narration].audio` is the one name for the take.** The block, the lane and playback read it from the scene, not from the words file's `source`. `source` is kept as the file's record of where its times came from and is never used as a path. The take plays and draws where `audio` names a file that is there and the words are not estimated.

**[B07] Hearing a take reports what it is doing.** `Transcribing.Hear` gains a status callback, and the recognizer's lines reach the turn that is running in the app, as they reach the terminal from the command.

---

## Calls you have not seen {#unseen-calls}

- With a script, a correction typed into a chip that differs from the script is overwritten by the next take, because the script wins ([B02]); to keep such a correction, change the script. Say if a chip's correction should be written back into the script instead.
- A table row is left out whole ([B03]), so the spoken lines of a `vids` script table are not read from its Line column; a script for Liven is the spoken text alone.
- The recognizer's status is shown as the running turn's text in the transcript ([B07]); the bar under the canvas is the other place it could go.
- A slash inside a word does not divide it for comparing ([B04]), only hyphens and dashes.

---

## Non-goals {#non-goals}

- **An offset for the take.** The take starts at the scene's time zero. A graphic for the middle of a long narration needs a way to say where it begins, and that is a feature with its own questions, not a fixup.
- **A locale other than `en-US`.** `[narration]` gains no locale key here.
- **Numbers spoken as words.** A script's `28` against a heard "twenty eight" still mispairs.
- **Alignment's memory for very long takes.** It grows with the script's length times the take's; fine for a Short.
- **One model of the narration on the document.** The words file is still read by the engine, the block, the lane and the prompt's context separately.
- **Redo of a set narration after the dropped file has gone.** Undo still deletes the take's copy and redo still needs the original.
- **Reading the Line column of a `vids` script.** Rejected in [B03]'s call above.

---

## Exit {#exit}

An arc. A shape for its first steps:

1. The comparison rule divided at hyphens and dashes in both modules, with the test that holds them equal ([B04], [B05]), then cue matching and `find` over it.
2. Alignment pairing one written word with several heard, and the reverse ([B04]).
3. A script read as spoken prose ([B03]).
4. `Transcribing.make` given the words already there: corrections and breaks kept ([B01], [B02]), with tests through an injected recognizer.
5. The take found by `[narration].audio` in the block, the lane and playback ([B06]).
6. The status callback through `Hear` to the running turn ([B07]).
7. `docs/liven.md`'s "Narration" section brought up to date, `./check-frames`, and one run of the built app on `Examples/narration.liven`: attach a take, correct a word, attach the take again, and see the correction still there.

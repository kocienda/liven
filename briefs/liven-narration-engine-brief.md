# Liven narration: the engine

**Purpose:** A scene's graphics should be paced to words that are spoken over it, from a script, from a recorded take, or from both. Today every time in a scene is a number somebody typed, so matching a take means re-typing them, and matching the next take means doing it again.

This is the first of three briefs. `liven-narration-app-brief.md` and `liven-narration-assistant-brief.md` build on what this one lands.

---

## Purpose {#purpose}

The user's words:

> The next major feature for Liven will be the ability to take a transcript meant to be spoken by voice and pace out and time the graphics to match the words. This feature should also work if I provide an audio file for the same task, in which case, you may need to do speech-to-text to determine the text (note that the Phraso app already does this, so no need to reinvent the wheel: /u/src/phraso).

And on where the speech code goes:

> We should port this code to *Underling*. That way, in the near-future, we could port Phraso onto Underling and it would pick up the support from there, and retire its built-in implementation.

This brief covers what needs no window: the words and their times, how a scene's times follow them, and the commands.

---

## Evidence {#evidence}

**[F01] `vids` times graphics to narration by hand.** A video's `script.md` holds a table with a row per beat: a time, the spoken line, and what is on screen (`/u/vids/videos/short-charts/script.md`). Its header says "Times are the narration's word times". Step 6 of the road in `/u/vids/docs/pipeline.md`, "Re-time", is "the driver's beats moved to the narration's word times", done by the model after each take. **(verified, read from the files)**

**[F02] Phraso recognizes speech in about 130 lines.** `Transcriber` in `/u/src/phraso/Sources/PhrasoKit/Transcript.swift` runs the Speech framework's `SpeechTranscriber` and `SpeechAnalyzer` (macOS 26) with `.audioTimeRange`, downloads the locale's model when it is missing, splits a run of several words by sharing its time span in proportion to their lengths, and always converts the audio to the analyzer's format first. Its comments record three failures it works round: a ProRes movie's audio read directly, a movie opened by `AVAudioFile`, and a read past the end of a file on macOS 26. **(verified, read from code)**

**[F03] The words file is a small published format.** `Transcript` there is `source`, `duration`, `locale` and `words`; a `Word` is `text`, `start`, `end` and `break`, the last written only when true. It is decoded with a keyed container, so a key it does not know is ignored on reading; it is encoded with only its own keys, so Phraso writing a file back drops any key it did not know. `phraso make --words` reads the same file. **(verified, read from code)**

**[F04] `vids` already made its own copy of the recognizer.** `/u/vids/tools/transcribe/main.swift` is the same code as a standalone tool, writing the same JSON without `break`. **(verified, read from code)**

**[F05] Liven has no audio and no words anywhere.** A search of `Sources/` and `docs/liven.md` for audio finds only `NSSound.beep()`. **(verified, by search)**

**[F06] Every time in a scene already goes through one reader.** `Scene.seconds` (`Sources/LivenKit/Scene.swift:309`) reads a time as digits, a beat's name, or a beat with a `+` or `-` offset. A scene's `end` is read by the same rule. `[beats]` today takes only numbers: each key is read with `b.number(k)` (`Scene.swift:383`). **(verified, read from code)**

**[F07] Sidecar files beside a scene have a pattern.** `FolderExport.bindingsFile` and `FolderExport.dataFile` name `<scene>.bind.json` and `<scene>.data.json`, and the command takes `--data <name>=<file>` to hand data in. **(verified, read from code)**

**[F08] Underling imports AppKit, Foundation, Core Graphics and QuartzCore, and nothing of Liven's.** LivenKit does not import Underling; `liven` depends on LivenKit and LivenAppCore, and LivenAppCore on Underling and LivenKit (`Package.swift`). The package's floor is macOS 13. `vids` takes LivenKit alone. **(verified, read from code)**

---

## Decisions {#decisions}

**[B01] A scene's times follow words through its beats.** A beat may quote the narration instead of giving a number, and it is worked out to that word's time when the scene is read. Acts keep naming beats as they do now ([F06]), so nothing about acts changes. A new take, a corrected word or a re-cut changes the words file, and every act hanging off a cued beat moves with it. This replaces the hand re-time of [F01].

**[B02] A cue is a quote, never a word number.** `picture = { cue = "comes back as a picture", on = "picture" }` lands on the start of the word `picture` inside that quote. A number would go stale the moment a word is inserted or removed in a correction. The quote is matched as whole consecutive words, ignoring case and punctuation. `on` names the word of the quote the beat lands on, the quote's first word when absent. `edge = "end"` lands on the word's end instead of its start. An offset is written where the beat is used, as now (`"picture-0.1"`).

**[B03] A quote must match exactly once.** `liven check` refuses a cue that matches nothing, naming the nearest lines of the narration, and one that matches several places, listing each with its time. `nth = 2` picks among several. A scene with a cued beat and no words is refused the same way. A silent wrong match would put a graphic on the wrong word with nothing to say so.

**[B04] The words are `<scene>.words.json` beside the scene, in Phraso's format.** It follows the sidecar pattern of [F07], with `FolderExport.wordsFile(for:)` and a `--words <file>` argument on the commands that read a scene. The format is [F03]'s, unchanged in what Phraso reads, so a file corrected in either app opens in the other. A scene with no cued beat never reads it.

**[B05] The format gains two optional marks.** A word may carry `"heard": true`: it came from the recognizer and neither a script nor the user has confirmed it. The file may carry `"estimated": true`: its times came from a speaking rate, not a take. Both are written only when true, as `break` is. Phraso ignores both on reading ([F03]) and drops them on writing, which is accepted until Phraso moves onto Underling.

**[B06] The speech code goes into Underling, not LivenKit.** The user's call. Underling gains the words type with its file reading and writing, the recognizer ported from [F02] with its three workarounds kept, the alignment of [B08] and the estimate of [B09]. None of it knows of Liven. Underling begins importing `Speech` and `AVFoundation`, both Apple's, so nothing is fetched to build. The recognizer sits behind a macOS 26 availability check as Phraso's does, and the package's floor stays at macOS 13 ([F08]).

**[B07] LivenKit reads the words file itself and does not import Underling.** The engine needs only each word's text, start and end to resolve a cue. `vids` takes LivenKit alone ([F08]), and the engine stays free of the app framework. The engine never writes the file; everything that writes it goes through Underling's type, so `break` and the marks of [B05] survive.

**[B08] With a script and a take, the script's text wins and the take's times are kept.** The take is recognized, then its words are paired with the script's by aligning the two sequences. A script word paired with a heard word takes its times. A script word with no partner takes a share of the gap between its neighbors and stays marked `heard`-free but is reported. A heard word with no partner in the script is kept, marked `heard`, and reported, because the speaker may have departed from the script. Most corrections never need making this way.

**[B09] With a script alone, times are estimated.** Each word's time comes from a speaking rate with pauses at punctuation, and the file is marked `estimated`. `liven check` notes an estimated narration in its summary, as a note that fails nothing. When a take arrives, [B08] replaces the times and the scene follows by [B01].

**[B10] The scene names its take and its script in `[narration]`.** `audio` and `script` are paths from the scene's folder; `rate` is the words per minute an estimate uses. The engine checks the table's keys and otherwise does not need it to draw: it is what the commands and the app read to find the take. A scene without `[narration]` and without a cued beat is read exactly as before.

**[B11] Two new commands.** `liven transcribe <scene>` makes or remakes the words file from the scene's `[narration]`: recognize, align or estimate, by what the scene has. It reports what [B08] could not pair. `liven words <scene>` prints the narration as lines with their times, and `--find "<phrase>"` prints where a phrase is spoken, each match with its time, by the matching of [B02]. `transcribe` reaches Underling; `words` needs only LivenKit.

**[B12] The posted Shorts' frames do not move.** No posted scene has `[narration]` or a table in `[beats]`, so `./check-frames` must still print `1149 frames, 0 differ`.

---

## Calls you have not seen {#unseen-calls}

- The cue's keys are `cue`, `on`, `edge` and `nth`; rename any of them in [B02] and [B03].
- The marks are named `heard` and `estimated` ([B05]); a different name is a change to the format before anything has written it.
- Alignment and the estimate live in Underling beside the recognizer ([B06]), since neither knows of Liven and Phraso could use both; move them to LivenAppCore if Underling should hold only the recognizer.
- The default speaking rate for an estimate is 150 words per minute, with 0.25 s at a comma and 0.45 s at a sentence's end; `[narration] rate` overrides the first, and the pauses are fixed.
- A word of the script that found no partner in the take is not marked in the file, only reported by `liven transcribe` ([B08]); add a third mark if it should show in the app.
- `docs/liven.md` gains a "Narration" section, and `CLAUDE.md`'s layout is updated in the same arc.

---

## Open Questions {#open-questions}

- Whether the recognizer's word times are tight enough to land a graphic on a word. [F02] splits a multi-word run by letter count, which is an approximation; `vids` has used these times for seven Shorts by hand. Reading a real take's words against its waveform in the app brief's lane would settle it, and a tighter split could follow.

---

## Non-goals {#non-goals}

- **Depending on PhrasoKit.** It brings Phraso's presets, fonts and a macOS 26 floor. The port goes the other way: Underling holds the code and Phraso moves onto it later.
- **Moving Phraso onto Underling.** Named by the user as near-future work; this arc changes nothing in `/u/src/phraso`.
- **Sound in an exported movie.** Settled with the user: `vids` and Final Cut lay the take in themselves.
- **Cueing a beat by word number.** Rejected in [B02].
- **Anything with a window.** Playing the take, the timeline's lane, attaching a file and correcting a word are the app brief's.

---

## Exit {#exit}

An arc. A shape for its first steps, in the order they depend on each other:

1. Underling's words type, reading and writing [F03]'s format with the marks of [B05], with round-trip tests over Phraso's `Samples/example.words.json` and a `vids` words file.
2. The recognizer ported into Underling ([B06]), checked on a real take.
3. Alignment and the estimate ([B08], [B09]), as pure functions with tests.
4. LivenKit's reader of the words file, `[narration]`, and cued beats with their refusals ([B02], [B03], [B04], [B07], [B10]).
5. `liven transcribe` and `liven words` ([B11]).
6. An example scene under `Examples/` with a short script and its words file, the reference's new section, and `./check-frames` ([B12]).

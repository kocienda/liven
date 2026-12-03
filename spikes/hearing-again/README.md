# Hearing a stretch again with hints

Can Liven check a correction against the audio? The question: cut the few seconds around a corrected word from the take, recognize them again with the typed word given as a hint, and see whether the recognizer now hears it. If it did, a correction could be confirmed silently and take the recognizer's own times. Nothing ships from this folder, and nothing in the tree reads it.

`hear.swift` is the tool. It cuts a stretch from a take, converts it as Underling's `Recognizer` does, and recognizes it four ways: `SpeechTranscriber` (the module Underling uses) and `DictationTranscriber`, each plain and with the hints set as `AnalysisContext.contextualStrings[.general]` through `SpeechAnalyzer.setContext`. It prints each run's words with their starts in the take's time.

```
swift spikes/hearing-again/hear.swift <take> <start> <end> [--module speech|dictation] [hint ...]
```

## What was heard

Run on macOS 26 with the en-US model, on two takes read and never written: `Tests/UnderlingTests/Fixtures/example.wav`, and the user's own 13-minute take for `knowing`, whose words file holds two words the user corrected by hand.

| Audio | Said | Speech, plain | Speech, hinted | Dictation, plain | Dictation, hinted |
|---|---|---|---|---|---|
| `knowing`, 118.4–121.4 s | "about the bowing" | Boeing | Boeing (`bowing`) | Boeing | **bowing** (`bowing`) |
| `knowing`, 305.5–307.5 s | "and so Croesus thought" | Creesus | Creesus (`Croesus`) | creases | creases (`Croesus`, and `so Croesus thought`) |
| `knowing`, 300.0–308.0 s | the same, with more before it | | | | the word dropped (`Croesus`) |
| `example.wav`, 0.9–3.4 s | "sample audio to give an example" | as said | as said (`sample audio`) | as said | as said (`sample audio`) |

Two lures were given as hints, to see whether a hint is simply echoed back: `towing` over "bowing" still gave Boeing, and `simple` over "sample" still gave Sample. So a hint is a bias toward a word the audio supports, not an override.

## The answer

- **`SpeechTranscriber` accepts contextual strings and ignores them.** `setContext` raises no error, and not one word of any run changed. This is the module Underling's recognizer uses, so hearing a stretch again through it can only ever repeat what was first heard.
- **`DictationTranscriber` honors them, sometimes.** It turned Boeing into bowing when told to and refused a lure, which is the behavior a check wants. But it did not take Croesus, even as a phrase hint or with eight seconds around it; a rare proper name is beyond what the hint reaches. One correction of two came back.
- **Its times are not the transcriber's.** The dictation runs put words up to about 0.2 s from where `SpeechTranscriber` put the same words, so taking a re-heard word's times would move it against its heard neighbors.

## What a later arc could build on it

A quiet confirmation of a one-word correction: on a correction in a heard script, cut the second or two around the word, run `DictationTranscriber` with the corrected word as a hint, and where it comes back as typed, mark the word confirmed by the audio. Where it does not come back, nothing is said: Croesus shows that a miss proves nothing, so a miss can never be a warning. The correction keeps the times it already has under the rule that a one-for-one fix is a correction; the recognizer's own times are not worth taking, since they come from a different module. Until that is built, the checks remain the ones the Script has: the orange underline on words rewritten after the take, and playing the stretch.

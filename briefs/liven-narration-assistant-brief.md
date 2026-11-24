# Liven narration: the assistant

**Purpose:** The assistant has to pace a scene to its narration when asked, and understand a sentence that points at words, at graphics, or at both. Today it is told nothing of any words, and it would time a landing by typing a number.

This is the third of three briefs. It builds on `liven-narration-engine-brief.md` and `liven-narration-app-brief.md`, whose labels are cited here as "engine [B..]" and "app [B..]".

---

## Purpose {#purpose}

The user's words:

> I want to freely refer to the text or the graphics to refine and hone the match-ups between script/text and the graphics.

And the task the feature exists for:

> take a transcript meant to be spoken by voice and pace out and time the graphics to match the words

---

## Evidence {#evidence}

**[F01] Each prompt carries what the user is looking at.** `PromptContext` (`Sources/LivenAppCore/PromptContext.swift`) sends the playhead's time, the canvas's selection by address with the line that "this" means it, a frame of the canvas, the cast, and a line for each `@`, `!` and `&` name. Both connections send the same lines; only how a picture travels differs. **(verified, read from code)**

**[F02] The assistant reads numbers through allowed commands and tools.** Claude Code's allowlist names `liven check`, `still`, `shapes`, `bingo`, `trace`, `curves`, `moves`, `behaviors`, `fonts`, `style` and `take`; the API connection answers the same through tools such as `evaluate_formula`, `trace_values` and `list_fonts` (`ClaudeCode.swift`, `AnthropicAPI.swift`). **(verified, read from code)**

**[F03] Its instructions are short named texts.** `ClaudeCode` holds `naming`, `casting`, `lettering` and `reading`, the last saying a landing is checked by reading a number, and they end with the reference's part on writing a scene (`Reference.writing`). **(verified, read from code)**

**[F04] The rules for pacing to a voice were learned in `vids`.** Its `CLAUDE.md` and scripts record them: something moves from the first second and is never timed to a line that comes later; one thing moves at a time; a graphic is paced to be read, about one arrival every quarter second; and a thing lands on or just after its word, as in "a horizontal bar chart draws itself under it (7.7 s, just after 'picture')" (`/u/vids/videos/short-charts/script.md`). **(verified, read from the files)**

**[F05] A Short's narration is small.** That script is 28.3 s and about 70 words in seven lines. A long video's is many times that. **(verified for the Short; the long video's size is an estimate)**

---

## Decisions {#decisions}

**[B01] Each prompt carries the narration as lines with times.** Where the scene has a narration, the context ([F01]) gains its lines, each with its start time, as `liven words` prints them (engine [B11]), with a sentence saying whether the times are from a take or estimated. It is read again for each prompt, as the cast is, since corrections change it. Past a length it is sent as the lines' first words and times alone, with a sentence saying `liven words` has the rest, as the cast is cut down past 100 members ([F05]).

**[B02] Selected words go with the prompt as the canvas's selection does.** The context says which words are selected (app [B10]), as their text and their time span, and that "this", "here" or "these words" may mean them. With a shape and words both selected, "make this land on this" means that shape and those words, and the line says so.

**[B03] A phrase quoted in a sentence means the narration's words.** The model has the lines by [B01], so a quoted phrase needs no selection and no trigger character, as settled with the user. Where a phrase is spoken more than once, it asks `liven words --find` and names which one it took.

**[B04] The assistant reads the narration through `liven words`.** The command joins Claude Code's allowlist and the API connection gains a `read_narration` tool that answers as it does, whole or for one phrase ([F02]).

**[B05] A landing on a word is written as a cue, never as a typed number.** A new instruction beside `reading` ([F03]) says: to put something on a word, give the scene a beat cued to that word (engine [B02]) and time the act to the beat with an offset; never write the word's time as digits, because the next take would leave it behind. It says a refused cue (engine [B03]) is fixed by quoting more of the line or by `nth`, and that the words file is corrected by the user in the app, never rewritten by the model to make a cue match.

**[B06] The instruction carries the pacing rules of `vids`.** Stated as defaults the user may overrule: the first act starts at 0 s whatever the first word's time; one thing arrives at a time; a thing lands on its word or just after it, and a thing that must be read stands at least as long as its line is spoken; the scene's `end` is a beat cued to the last word's end plus a tail ([F04]).

**[B07] Asked to pace a scene to its narration, the assistant works in one pass and then checks.** It reads the lines, gives each idea a beat cued to its key word, times the existing things' acts to those beats, runs `liven check`, and reads the landings back with `liven words --find` and `liven trace` rather than by eye. Its reply says which beat stands on which word, so the user can answer by selecting either.

**[B08] The assistant does not transcribe.** `liven transcribe` is not on the allowlist. Making the words file is the act of attaching (app [B02]), and remaking it is the user's.

---

## Calls you have not seen {#unseen-calls}

- The narration is cut down to first words and times past 60 lines ([B01]); change the number there.
- The API tool is named `read_narration` ([B04]).
- The tail after the last word defaults to 0.5 s ([B06]).
- The assistant may not rewrite the words file ([B05]) or run `liven transcribe` ([B08]); loosen either if it should correct a misheard word when asked to in a sentence.

---

## Open Questions {#open-questions}

- Whether the model should hear nothing but times. It is sent the words and their times, never the audio; emphasis and pace reach it only as gaps between words. Whether that is enough to place things well is a question the first real scenes will answer, and nothing in this brief depends on it.

---

## Non-goals {#non-goals}

- **A trigger character for words.** Settled with the user.
- **Sending the audio to the model.** The words file is what the scene's times follow; the take stays on the Mac.
- **Writing the script.** The script is the user's; the assistant paces to it.
- **A change to how `vids` makes a Short.** Its road keeps its step 6 until a Short is drawn this way by choice.

---

## Exit {#exit}

An arc, after the app brief's has landed. A shape for its first steps:

1. The narration's lines and the selected words in `PromptContext`, with the cut-down past a length ([B01], [B02]), tested as the cast's lines are.
2. `liven words` on the allowlist and `read_narration` on the API connection ([B04]).
3. The instruction for cues and pacing ([B05], [B06], [B07]), with `Reference.writing` taking in the reference's new "Narration" section.
4. One run in the built app on the engine arc's example scene: attach the script, ask for the scene to be paced to it, and read the beats back against the words.

<!-- tug-brief: 4c8d3bf9 -->
# Script and Shots refinements: corrections, names, notes, and one vocabulary

**Purpose:** The Script and the Breakdown truncate a shot's name and note, use words that blur together (`full`, scene, shot, Breakdown), and treat a fixed mistranscription as a rewrite that wants the take recorded again. This brief settles how each is put right, in the order the work is to be done.

---

## Purpose {#purpose}

The user's notes on the Script view and "the similar UI we show in the breakdown":

- "We need to change the shot name from full to something else. Full is simply too unclear and ambiguous."
- "The title of each shot is too small. The input area for it is too small, and it truncates far too often. This is true in both the script and in the breakdown."
- "The description for Shots in the script view and the breakdown is similarly too short. It needs to run to 2 lines, if necessary. The areas should expand to 2 lines if needed."
- "We now have this ambiguous use of terminology between *scenes* and *shots* in the script and breakdown. Which is it?"
- "Might we consider changing the name of *Breakdown* to *Shots* or *Shot List*? One less possibly ambiguous term."
- "When I change a word in the script, I get an orange underline now. OK. But in this example, I changed a *mistranscription* of the word *Boeing* to *bowing*. I'm talking about violin playing here, not airplanes. Is there any way that changes like this can be retimed or checked against the audio, or something? Can we or should we get AI assistance to try and work this out?"

And on scenes, after the first answer: "We should have a much more clear treatment, maybe in the gutter, to show scenes in the script."

---

## Evidence {#evidence}

**[F01] An editable field has no width of its own, so a name gets its minimum and no more.** In `Sources/LivenApp/ScriptHeadView.swift` the name is an editable `NSTextField` in a stack with `name.widthAnchor >= 80`; the note, with hugging priority 1, takes every spare point. The screenshot shows `delphi-visi…` cut at about 88 pt with half the bar empty. `Sources/LivenApp/BreakdownPanel.swift` says the same in its own comment ("A field that takes typing has no width of its own") and gives the name what is left of line 1 after the number, the kind's popup, the stage chip and a 60 pt length. **(verified by reading the code and the user's screenshots)**

**[F02] Both notes are single-line fields.** Each is made by a `field(_:)` helper that sets `usesSingleLineMode` and `.byTruncatingTail`. The Script head's bar is a fixed `titleHeight` of 30 pt inside a fixed band `height` of 60; the Breakdown's `rowHeight` is a fixed 62. A band's height is per band (`UnderlingScriptBand.height`) and a section's bar height is per head (`UnderlingScriptBlockStyle.title`), so heads of different heights are within what the Script already draws. **(verified)**

**[F03] The kinds are `camera`, `full`, `split`, `overlay`, `pip`, `footage`, and `full` is spelled `scene` in the code.** `Breakdown.Kind` in `Sources/LivenKit/Breakdown.swift` is `case camera, scene = "full", split, overlay, pip, footage`. `Sources/LivenKit/Upgrade.swift` already carries one value row for this key, `ValueRename(key: "kind", old: "scene", new: "full", tables: [[.key("shot"), .anyKey]])`. Both popups list `Breakdown.Kind.allCases.map(\.rawValue)`, so the file's word is the word on screen. About 28 files spell `"full"` across `Sources`, `Tests`, `Examples` and `docs`, not all of them the shot kind (a cast member's form is also "full"). **(verified)**

**[F04] A scene is a real second level, and the Script alone does not show it.** `[scene.<name>]` tables group shots (`Breakdown.Scene`); the Breakdown tab draws a head row per scene (`BreakdownList.SceneRow`) and counts "N shots in M scenes"; the Storyboard draws a band per scene; the prompt's `#` completion has a "Scenes" section. `Sources/LivenApp/ScriptPane.swift` and `Sources/LivenAppCore/ScriptHeads.swift` draw nothing for a scene. **(verified)**

**[F05] "Breakdown" is said to the user in a handful of places and written in the file and the command.** On screen: the sidebar tab (`Sidebar.swift`), the Window menu item (`WindowParts.swift`), "Make Breakdown for Script…" (`BreakdownForScript.title`) and the refusal "A shot is named in the Breakdown". In the format: the `[breakdown]` table. In the command: `liven breakdown`. The command `liven shots` exists already and means something else: it writes a reference's reading into a folder. **(verified)**

**[F06] Every change to a script with a heard take is timed as a rewrite.** `ScriptEditing` calls `Narration.revised(present:before:after:)` (`Sources/Underling/Alignment.swift`) whenever the words file is not an estimate. For each changed stretch it drops the old words, heard or not, and spreads the new words from the end of the heard word before to the start of the heard word after, in proportion to their lengths, each marked `estimated`. A one-word swap therefore loses the start and end the word was heard at, is underlined in orange, and puts its shot's stage in the caution tone with "Rewritten after the take: record it again" (`BreakdownList.wantsTake`). **(verified)**

**[F07] The narration block already has the right rule for one word.** `NarrationEdit.text` in `Sources/Underling/NarrationEditing.swift` sets a word's text, keeps its times and clears `heard`: "Setting a word's text confirms it, since a person has now read it." The Script does not reach it. **(verified)**

**[F08] The recognizer is `SpeechTranscriber` under `SpeechAnalyzer`, over a whole file, with no hints.** `Sources/Underling/Recognizer.swift` builds one transcriber and analyzes the take from start to end. Whether this transcriber takes contextual strings, and whether it will then hear "bowing" for "Boeing", is **not verified**: I believe the framework has an analysis context that carries such strings, and have not confirmed it applies to this module. Part 5 exists to find out.

**[F09] The assistant cannot hear a take.** Both connections send text and pictures. What it can do is read a script made from a take and judge, from sense, which words the recognizer likely got wrong ("Boeing" in a violin lesson; "channel. The god. In order"). **(verified for what the connections send; the quality of its guesses is untested)**

---

## Decisions {#decisions}

The work is five parts, done in this order. Each stands alone and leaves the tree green.

### Part 1: corrections

**[B01] A change that swaps words one for one is a correction by default.** Where a changed stretch has the same number of words before and after, and every old word of it has a heard time, each new word takes the start and end of the word it replaces, is not marked `estimated`, and has `heard` cleared, as `NarrationEdit.text` does [F07]. No orange underline, and the shot's stage is left alone. A stretch that adds or cuts words is a rewrite, timed as today [F06]. The user approved this default; the rule lives in `Narration.revised` so the app and anything else that revises a script get it alike.

**[B02] The user can overrule the guess in either direction, from the word's context menu in the Script.** A corrected word offers Mark as Rewritten, which marks the stretch `estimated` (its times stay, since they are the best there are). An orange stretch offers The Take Says This, which clears `estimated` on its words and keeps the times they have. Each is one undo step. The rule in [B01] is wrong when a word is swapped on purpose after the take ("tempo" for "speed"), and this is the remedy.

**[B03] Play This Stretch plays the take across the words under the pointer or the selection.** It sits in the same menu and is the check a person can make without any machine help. It uses the window's Play held inside the stretch's times, as Play Shot Only holds it inside a shot.

### Part 2: names and notes

**[B04] A shot's name is as wide as its text.** In the Script head the name is measured and held at that width, growing as it is typed, up to all the room its first line has left; the note stands on a line of its own under it, as in the Shots row (revised 2026-12-03 after the arc joined: the note beside the name was too cramped). In the Shots row the name has a line to itself with only the number before it and the length after it.

**[B05] A note runs to two lines where it needs them, and its container grows to hold it.** In the Script head the note wraps under the first line, the bar grows by the second line, and the band's height follows; a head with a one-line note is unchanged, and the heights are worked out again when the Script's width changes. A note past two lines ends in an ellipsis with the whole note as its tooltip, as today. In both places Return keeps what was typed and Escape puts back what the field held, each ending the edit, as in any Mac field.

**[B06] The Shots row is three parts, its height following its note.** Line 1: number, name, length. Line 2: the kind's popup, the kind's own fields, and the stage chip at the trailing edge. Then the note, on one line or two. This undoes none of the last change: the row still quotes no script words.

### Part 3: one vocabulary

**[B07] The kind `full` is renamed `graphic`, in the file, on screen and in the code.** Approved. The kinds read `camera`, `graphic`, `split`, `overlay`, `pip`, `footage`: each says what fills the frame. `Upgrade` gains `full` to `graphic` beside its `scene` row, and the two must chain so a file still written `scene` arrives at `graphic`. The Swift case `Breakdown.Kind.scene` is renamed with it, since that spelling is the confusion [F03]. A cast member's "full form" is another thing and keeps its word. Rejected: `fullscreen` (the same vagueness), `animation`, `drawn`.

**[B08] The Breakdown is renamed Shots wherever the user reads it.** Approved. The sidebar tab, the Window menu item, "Make Shots for Script…", the refusals and tooltips that say Breakdown, `docs/liven.md` and the assistant's instructions.

**[B09] The file's `[breakdown]` table becomes `[shots]` and `liven breakdown` becomes `liven shots`.** The user asked for this on top of [B08] ("and also do this"). `Upgrade` gains the table's rename, so an old file opens and is rewritten on Save or by `liven upgrade`. Today's `liven shots`, the reference reading [F05], is renamed `liven reference` to free the word; nothing but the command's own name changes there. `[shots]` stands beside `[shot.<name>]` as two keys, which TOML allows.

**[B10] "Scene" means only the named run of shots, and the Script shows it in the gutter and over its first shot.** Following the user's direction: beside the line numbers, each scene has a bracket running the whole height of its shots, with the scene's name set at its top; and over the scene's first shot stands a band with the scene's name and note, as the Breakdown's head row and the Storyboard's band have. The selected shot's bar, which the gutter draws today, stays and sits inside the bracket. Shots before the first scene have no bracket. The band is read-only in this work.

**[B13] The rename is complete: nothing in the tree goes on saying "breakdown" for the shots.** The user's instruction: "Do a complete job on this rename." Every Swift type, member, file, test, example, comment, doc and prompt follows the word on screen. The measure, from a search of `Sources`, `Tests`, `Examples` and `docs`: 1,413 uses of `breakdown` and some 600 of `Breakdown…` identifiers, all to go. The names:

| Today | Becomes |
|---|---|
| `Breakdown` (the engine's type, `Sources/LivenKit/Breakdown.swift`), with `Breakdown.Shot`, `.Kind`, `.Scene`, `.Board` and the rest | `Shots`, in `Shots.swift`, its members unchanged under it |
| `Env.breakdown`, `Drawing.breakdown`, `hasBreakdown`, `breakdownKeys` | `Env.shots`, `Drawing.shots`, `hasShots`, `shotsKeys` |
| `BreakdownEditing` | `ShotsEditing` |
| `BreakdownList` (the tab's rows) | `ShotRows`, since `ShotList` is taken twice, by the export's shot list and the prompt's |
| `BreakdownForScript`, `makeBreakdownForScript` | `ShotsForScript`, `makeShotsForScript` |
| `BreakdownPanel`, `breakdownPanel`, `showBreakdown` | `ShotsPanel`, `shotsPanel`, `showShots` |
| `WindowPart.breakdown`, the sidebar's tab case | `.shots` |
| `BreakdownTests`, `BreakdownEditingTests`, `BreakdownListTests`, `BreakdownForScriptTests` and every test name that says Breakdown | the same names with the new word |
| `Examples/breakdown.liven`, `breakdown.txt`, `breakdown.words.json` | `Examples/shots.liven`, `shots.txt`, `shots.words.json` |

In prose, "a breakdown" becomes "a movie with shots" or "the shots", whichever the sentence means, in `docs/liven.md`, `CLAUDE.md`, the code's comments and the assistant's instructions. A value the app has kept under the old word (the sidebar's chosen tab, the window's parts) is read once under the old key and kept under the new, so no user loses a setting. `Upgrade.swift` stays the one place that spells the old words, as it is for every old name. The only other survivors are the four earlier briefs named `liven-breakdown-…`, which are the record of work done and are not rewritten.

### Part 4: Check Transcription…

**[B11] A command asks the assistant to find likely mistranscriptions in a script made from a take.** It is a prepared prompt in the movie's own conversation, like Make Cast for Script…: the assistant reads the script, proposes each fix with the words around it and why, changes nothing until the list is confirmed, then makes each as an edit of the script. Each accepted one-for-one fix is a correction under [B01], so its timing is kept. It is offered only where the words were heard from a take.

### Part 5: hearing a stretch again

**[B12] A spike decides whether Liven can check a correction against the audio.** The question from [F08]: cut the few seconds around a corrected stretch from the take, recognize them again with the typed words given as hints, and see whether the recognizer now returns them. If it does, a later arc can confirm a correction silently and take the recognizer's own times; if it does not, the answer is recorded and [B02] and [B03] remain the checks. Nothing ships from the spike itself.

---

## Open Questions {#open-questions}

- **Does `SpeechTranscriber` take contextual strings, and do they change what it hears?** Not answerable by reading this tree; Part 5 answers it on the user's own take.
- **Can `Upgrade` rename a top-level table, and chain two value rows on one key?** It renames a key and a value today. I have not read whether a root table's key and a second hop on `kind` work as written or want a small addition. Reading `Upgrade.swift` at the start of Part 3 settles it.
- **How the scene's bracket and band look.** [B10] says what they are; their weight, tint and type want settling by eye in the running app, as the sections were.

---

## Non-goals {#non-goals}

- **Leaving any of the rename for later.** Keeping the Swift types under the old word was proposed and refused; [B13] is the whole rename, done in Part 3.
- **Guessing a correction by how words sound.** A sound-alike test would need a pronunciation source Liven does not carry. The count rule [B01] with the override [B02] is simpler and says what it did.
- **The assistant checking a word against the take.** It cannot hear audio [F09].
- **Editing a scene from the Script.** Naming, moving and removing scenes stay where they are.
- **A third line for a note.** Two is what was asked for; past it the tooltip carries the rest.
- **Putting script words back in the Shots row.** Settled in the last change.

---

## Exit {#exit}

**An arc**, walked in the five parts above, in order:

1. Corrections: the one-for-one rule in `Narration.revised` with its tests, then the Script's context menu items and Play This Stretch.
2. Names and notes: the Script head's measured name and wrapping note with a band height that follows; the Shots row's three parts and variable row height.
3. Vocabulary: `graphic` and the `Upgrade` rows; Shots on screen; `[shots]` and the commands; the whole rename of [B13] through the code, the tests, the examples, `docs/liven.md`, the assistant's instructions and `CLAUDE.md`, ending with a search that finds the old word only in `Upgrade.swift` and the earlier briefs; then the scene bracket and band in the Script.
4. Check Transcription…: the prompt, its menu item, and its rule for when it is offered.
5. The spike on recognizing a stretch again with hints, ending in a written answer.

Parts 1 to 3 change no engine drawing, but Part 3 touches `LivenKit`'s reader, so `./check-frames` is run after it and must print `1149 frames, 0 differ`. Part 5 may be opened as a spike of its own if the first four are wanted landed first.

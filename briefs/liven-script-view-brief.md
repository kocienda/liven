<!-- tug-brief: 21a7e6e4 -->
# The Script: a breakdown's script written in Liven, with its shots drawn into it

**Purpose:** Breaking a script down is a loop: read the shots, see another one wanted, change the words, look again. Today the script is edited in another app, Liven does not notice it change, and a note written in it means nothing to Liven. The user wants the whole of it in one place: the script edited in Liven, its shots made and moved where the words are, and the same place kept between the script and the Score.

---

## Purpose {#purpose}

With a first breakdown of a real script on disk (`videos/vhome/vhome.liven` in the `vids` checkout, 14 shots over about twelve minutes), the user asked: "how do I turn this into an iterative workflow? The first look at this breakdown, I see other little shots or scenes I might want to add. How do I modify the script and then circle back into Liven?"

A first answer kept the script in an outside editor and gave a note in it a form Liven would read. The user turned that round: "It would be great if I could edit the script in Liven... I think I want my experience to be in one place. I don't want to hop between apps. If the script were in Liven it could be smarter about the annotations I add."

On how the text behaves: "we do the same plain+text/markdown/light-styling *trick* we do in Tug." On where it sits, in the Stage's place and switched with a key: "mine too." And: "A nice feature would be to sync the script and the score time, so if I bounce back and forth later in the process, the place I'm at in both these views is the same."

---

## Evidence {#evidence}

**[F01] The window does not watch the script.** A scene's window watches the scene file, the files its last good drawing was made from, the files it refers to, and `SceneLoad`'s `watched`, which is `[bindings, data, words]` (`Sources/LivenAppCore/SceneLoad.swift:111`; `Reload.watched` in `Watching.swift:110`; `Document.swift:289`). The engine reads the words file and never the script, so the script is not among a drawing's sources. **(verified, read from the code)**

**[F02] The words are estimated again only at three moments.** `Document.estimateWords(at:)` is called when the scene file changes outside the app and when a prompt ends (`Sources/LivenApp/Document.swift:323`, `:1020`), over `Narrating.estimate(scene:)`, which writes a `FileWrite` where `[narration]` names a script and no take and the words file is missing or out of step, and never replaces words heard from a take. So a script saved in another editor leaves the words stale. **(verified)**

**[F03] Proposing again does not promise a shot for a new note.** Run on a scene with shots and no rows selected, `BreakdownForScript.prompt` asks to "Propose shots only for a stretch of the script no shot covers as it should" (`Sources/LivenAppCore/BreakdownForScript.swift`). Shots tile the whole script, so a comment the user added is only text the assistant may or may not act on. **(verified)**

**[F04] A cue whose words were rewritten is refused, and the scene does not load.** A quoted marker the narration does not say is refused by `liven check`, naming the nearest lines (`docs/liven.md`, "Narration"), and a shot's `cue` is read by the same rules ("Breakdown: a whole video as shots"). **(verified, from the reference)**

**[F05] Tug's markdown trick is already in Underling.** `Sources/Underling/EntryGrammar.swift` is "a line reader" of Tug's rule that "markdown is styled and never stops being text. Every `#`, `*`, `` ` ``, `>`, `~~` and fence stays on screen, in a marker tone, and nothing is hidden": headings, fences, rules, quotes, list items, code spans, links, emphasis, strong and strikethrough. `EntryEditing.swift` carries lists and quotes on Return, Tab and Shift-Tab, and `EntryView.swift` is an `NSTextView` subclass in a scroll view with completion on trigger characters and known names drawn as chips. **(verified)**

**[F06] It was made for a prompt.** The grammar's own note says it is "made for a prompt" and that "inline marks do not reach across lines". It has been used on a few lines at a time, never on a document of 1,500 words. **(verified that it says so; how it behaves at that size is not measured)**

**[F07] The script reader says what is spoken, but not where.** `Underling.Script.spoken(script:)` returns `SpokenScript`, which holds `words: [String]` and `linesLeftOut: Int` (`Sources/Underling/Script.swift:9`). `Script.comments(script:)` gives each comment with the line it starts on. Nothing gives a spoken word's place in the script's text, or the ranges left out. **(verified)**

**[F08] The edits a script view needs already exist for the Score and the list.** `TimelineShots.cue(_:onto:lane:in:)` writes a shot's `cue` for a word as the fewest words the narration says once; `BreakdownEditing` has `split(_:atWord:lane:in:)`, `rename`, `setKind`, `setNote`, `setSide`, `setLength`, `add`, `remove` and `move`, each returning one `Edit` (`Sources/LivenAppCore/TimelineShots.swift`, `BreakdownEditing.swift`). **(verified)**

**[F09] A word and the playhead are already tied one way.** `WordSelection.playhead(onWord:of:in:map:)` puts the playhead on a word's start, through `TakeMap`, which keeps the take's time and the video's apart where a shot adds time (`Sources/LivenAppCore/WordSelection.swift:52`). **(verified)**

**[F10] A change to a second file can be one undo step.** `FileWrite` (`Sources/LivenAppCore/Cast.swift:275`) is one file's text before and after, with `apply` and `reversed`; a picture's rename is carried through the scene's paths and "undone as one" (`PictureRename`). **(verified, the second from `CLAUDE.md`)**

**[F11] The cast annotations are checked only when the command is sent.** `CastForScript.annotations` reads a script's `cast:` comments and finds every problem with its line, and Make Cast for Script… sends nothing where there is one. The prompt entry already completes the cast's names on `@` (`CastCompletion`). **(verified, from `CLAUDE.md` and `briefs/liven-script-cast-annotations-brief.md`)**

**[F12] The window's parts have Director's names.** `WindowPart` (`Sources/LivenAppCore/WindowParts.swift`) lists Stage (⌘1), Control Panel (⌘2), Cast (⌘3), Score (⌘4), Breakdown, Property Inspector and Library Palette. Director had a Script window. **(verified; the last is the user's and the writer's memory of Director)**

**[F13] The prompt completes names on three characters, and carries a selection of the narration.** The entry offers the scene's moves and the curves on `!`, the cast's names on `@` and the fonts on `&`, each a provider with its own rule for which characters a name holds, a known name drawn as a chip (`Completion` in Underling; `MotionCompletion`, `CastCompletion`, `FontCompletion`). A prompt carries the words selected in the narration with their text and span, the narration's lines cut to their starts past 60 lines, and a breakdown's shots with the selected one named (`PromptContext`, `NarrationList`, `ShotList`). It does not carry the script's text, and nothing in a prompt names a part of the script. `#` is free: the entry's grammar reads it as a heading only at a line's start with a space after it. **(verified, from `CLAUDE.md` and `EntryGrammar.swift`)**

---

## Decisions {#decisions}

**[B01] The script is written in Liven, in the Stage's place.** The Script is a part of the window that takes the Stage's place and is switched with it by a key and from the Window menu, under the name Script ([F12]). The user and the writer both chose this over a wider tab beside the Stage: early in a breakdown there is nothing on the Stage to look at, and prose needs the width. The sidebar, the Score and the inspector stay where they are, so the Breakdown tab's list and the Score's shots stand beside the script.

**[B02] The file stays the plain markdown it is, and it is styled as typed.** This is Tug's trick, by the user's word: every mark stays on screen in a marker tone and nothing is hidden, so what is seen is what is on disk ([F05]). The Script is a separate editor, by the user's call: a text view of its own in Underling, made for a document, and not the prompt entry's view grown to hold one ([F06]). What the two share is the rule and the line reader that says what each run of text is, so a heading or a code span looks the same in both. Underling still knows nothing of Liven; the shots and the tones below are laid on by the app.

**[B03] It is held to plain text.** No formatting commands, no rich text, no styles of its own. The writer's worry was that a text editor grows; the answer is that this one edits a text file and decorates it, and anything more is refused here.

**[B04] What is not spoken is shown as not spoken.** Headings, rules, fenced blocks, table rows and comments are in a quieter tone than the prose, so a line that will be spoken by mistake is seen before it costs anything. The tone comes from the script reader's own scan and not from a second reading of the same rules, since the two must agree; the scan therefore has to say where each spoken word and each part left out is in the text, which it does not today ([F07]).

**[B05] A shot's head is drawn into the script at the shot's first word, and is never a character in the file.** A head shows the shot's number, kind, name, note and length, read from the scene file, which stays the only place that says where the cuts are. Its name, kind, note, side and length are edited in place, by the edits the Breakdown tab already makes ([F08]). A shot that adds time and has no words shows its head between the shots it stands between.

**[B06] A shot is made at the caret.** New Shot Here starts a shot on the word at the caret, with a `cue` of the fewest words said once, of the kind of the shot it divides, as Split at Playhead does ([F08]). This is the one way a shot is asked for in the script, and it needs no model.

**[B07] A cut is moved by dragging its head to another word.** It writes the same `cue` a Marker dropped on a word of the Sound channel writes ([F08]).

**[B08] A cut stays attached through an edit made here.** Liven sees each edit, so it knows which word a shot starts on before and after it. Where an edit changes a shot's opening words, or makes its quote said twice, Liven rewrites the `cue` so the shot still starts on that word. The broken cut of [F04] then cannot come from the Script.

**[B09] An edit to the script and what it moves in the scene are one undo step.** The script's text and the scene's `cue`s change together and are undone together, in the document's own undo ([F10]).

**[B10] The words are made again as the script is typed.** Where the words are an estimate, every edit re-estimates them, and each head's length and the video's length follow. The Score and the Breakdown tab's list follow too, being read from the same words.

**[B11] The Script and the Score are at the same place.** This is the user's ask. The playhead and the caret are one position, the word spoken at that time:

- moving the playhead, by the Score, the list or playing, marks that word in the script and brings it into view;
- putting the caret in the script puts the playhead on the word at the caret ([F09]);
- switching between the Stage and the Script keeps the place, so coming back to either is coming back to where the other was;
- the shot selected in the Breakdown tab, on the Score and in the script is the same shot.

A caret in text that is not spoken stands for the next spoken word. A playhead inside a shot that adds time marks that shot's head, since no word is spoken there.

**[B12] The window watches the script on disk.** The script is still a file, and it may be changed elsewhere, by the user or by the assistant when asked. A change on disk is read into the Script and re-estimates the words, as an edit made here does ([F01], [F02]).

**[B13] A cut broken from outside is shown on its shot, with its fix, and the rest of the video still draws.** Liven cannot follow an edit it did not see ([F04]). The shot's head and its row say its words are gone, and the fix is the ordinary one: drag the head, or put the caret on a word and re-cue the shot there. The user agreed to this; how the load carries it is the open question below.

**[B14] The cast annotations are checked as they are typed.** A `cast:` comment completes names from the Cast, and a problem `CastForScript.annotations` would report is shown on its line as soon as it is there, where today it is found only when Make Cast for Script… refuses to send ([F11]). This is what the user meant by Liven being smarter about annotations.

**[B15] Prose can be selected and proposed for.** With a stretch of the script selected, Make Breakdown for Script… proposes again for the shots that stretch covers, which is the selected-rows path it already has ([F03]).

**[B16] There is no shot note in the script.** A form of comment that asks for a shot, the first answer's idea, is dropped: with [B06] there is one way to make a shot. A comment such as `<!-- shot wallaby: … -->` is an ordinary comment, shown as not spoken, and read by nothing.

**Reversed 2026-12-02** by [B15] of `briefs/liven-script-shots-brief.md`: Liven now reads a shot comment as a pending shot, since the script is edited here.

**[B17] A scene with no script is offered one.** The Script on a scene whose `[narration]` names no script offers to start `<scene>.script.md` beside it and name it there, which is where the treatment flow already writes a script. Any scene with a script may show it; the heads are a breakdown's.

**[B18] It is documented.** `docs/liven.md`, "The app", says how the Script is used and that the loop of a breakdown is now in one window; `CLAUDE.md` gains its entries.

**[B19] The prompt names the script and its parts with `#`.** The user asked for "a way to refer/link to the script in the prompt? Something like `#script`", with line numbers or a quoted stretch. `#` is the entry's fourth trigger ([F13]), and each of these is a chip:

| Typed | Names | The prompt carries |
|---|---|---|
| `#script` | the whole script | its text, comments and all |
| `#<shot>` | a shot, by its name | its kind, note, span and words |
| `#script:12` or `#script:12-18` | lines of the script | those lines, with their numbers |
| `#script:some words of it#` | a stretch, quoted | the stretch, with its lines and its span of time |

A quoted stretch is found as a cue is: whole words in order, case and punctuation ignored. One the script does not say, or says more than once, is said before the prompt is sent, and nothing is sent, as a wrong cast annotation is. So that line numbers can be read off, the Script shows them in its margin.

**[B20] What is selected in the Script goes with a prompt, and can be put into it as a chip.** A stretch selected in the Script is carried as the narration's selected words are today ([F13]), so "this" in a request means it with nothing typed. Mention Selection puts the selection into the prompt as a `#script:` chip of its lines, which is how one prompt names several stretches.

**[B21] An edit that removes every word of a shot asks first where the shot holds sprites, and otherwise removes the shot.** It is what Remove Shot does. The user agreed.

**[B22] Once the words are heard from a take, a rewritten stretch is estimated between its heard neighbors and marked as wanting the take again.** The script stays free to change late in the work, which is when the user will be going back and forth; the mark is on the stretch in the Script, on its shot's row, and in `liven check`'s note. The user agreed.

**[B23] The Script scrolls by itself while the video plays.** It keeps the spoken word in view. The user's answer was "yes!".

**[B24] `script` is a reserved word: no shot may be named it.** `#script` names the script ([B19]), so a shot of that name would be unreachable from the prompt. The engine refuses the name where it reads the shots, as it refuses `cut`, and the app's rename and its fresh names refuse it too. The user's call.

---

## Open Questions {#open-questions}

- **How a scene with a broken cut stays open.** [B13] is settled as what the user sees, but the engine refuses the scene ([F04]). `loadDrawing` has a `lenient` argument; whether a refused `cue` can be carried as a note under it, and where the broken shot is then taken to start, needs a reading of the load.
- **How heard and estimated words stand in one words file.** [B22] puts an estimated stretch between heard words. The file has one `estimated` mark for the whole of it and a `heard` mark a word ([F02]); what marks a stretch as estimated, in a file Phraso also opens, is to be settled from `Narration` and `Transcribing`.

---

## Non-goals {#non-goals}

- **A shot note read from the script.** Rejected by [B16]: it was a way round the script being edited elsewhere. Since reversed: see [B16].
- **The script beside the Stage.** Rejected by [B01] for the Stage's place.
- **Hidden marks, a preview, or rich text.** Rejected by [B02] and [B03].
- **The cuts kept in the script.** The scene file is the only place a cut is written ([B05]); a head is drawn, never saved as text.
- **Recording or hearing a take from the Script.** The take is still the audio of the camera's rough cut, given to Liven as it is today.
- **A script editor in Underling for its own sake.** Underling gains only what the Script needs of its text view and its script reader.

---

## Exit {#exit}

**An arc**, `liven-script-view`. Its first steps, in the order they must land:

1. The script's editor in Underling: a text view for a document, styled as typed by the entry's line reader, tried on the `vhome` script at full length ([B02], [B03]).
2. The script reader gives each spoken word's place and each part left out ([B04]).
3. The Script as a part of the window in the Stage's place, the file read and saved, with the spoken and unspoken tones, and the script watched on disk ([B01], [B04], [B12]).
4. The place kept between the Script, the Score and the list ([B11]).
5. The heads, drawn and edited in place, New Shot Here, and a head's drag ([B05], [B06], [B07]).
6. Cuts that follow an edit, the words made again as typed, and one undo step across the two files ([B08], [B09], [B10]).
7. A cut broken from outside, the cast annotations checked as typed, and proposing for a selection ([B13], [B14], [B15]).
8. The prompt's `#`: the script, a shot, lines and a quoted stretch, the Script's selection carried and mentioned, and `script` reserved ([B19], [B20], [B24]).
9. A rewrite after a take ([B22]).
10. A scene with no script, the reference, `CLAUDE.md` and the tests ([B17], [B18]).

When step 4 lands the user can already write the script in Liven and keep their place; when step 6 lands the loop they asked for is whole.

<!-- tug-brief: 82ada66d -->
# Script cast annotations: a script says its own cast, and Make Cast for Script reads it

**Purpose:** A markdown script has no way to say which things in it are cast members, what each is called, or which to leave out. Make Cast for Script… leaves all of that to the assistant's reading. The script's author wants to say it in the script, and wants a script the treatment flow writes to say it too.

---

## Purpose {#purpose}

The user asked: "I need some way to annotate a markdown script that can be interpreted when I choose *Make Cast for Script* in Liven."

Two ways were offered: tell the assistant about a convention in the prepared prompt, or have the app read the annotations itself and hand the assistant a fixed list. The user chose the second ("option 2") and added: "tie this all up so Make Treatment flow writes `<scene>.script.md`", so a script made from a reference comes annotated and the two commands meet in one file.

---

## Evidence {#evidence}

**[F01] Narration never reads an HTML comment.** `Underling.Script.spoken(script:)` (`Sources/Underling/Script.swift`) takes comments out of every line through `removingComments(_:inComment:)`, inside a line or across several, before the words are split. A line that held only a comment is counted as left out. So a comment reaches no word, no alignment and no rate estimate. **(verified, read from the code)**

**[F02] A comment inside a fenced code block is not a comment.** The same loop skips a fence's lines before it looks for `<!--`, and does not open a fence while inside a comment. An annotation reader that disagreed with this would read as cast what the narration reads as code. **(verified)**

**[F03] The comment scanner is not public and gives no positions.** `removingComments` is internal to Underling and returns the line less its comments. Nothing gives a script's comments with the lines they are on. **(verified)**

**[F04] Make Cast for Script… sends the script whole and leaves the list to the assistant.** `CastForScript.prompt(_:)` (`Sources/LivenAppCore/CastForScript.swift:68`) puts the script's trimmed text at the end of one prepared prompt that asks for a list of what the script names, each marked in the cast or missing, then a stop. Comments in the text already reach the assistant, with no meaning given to them. **(verified)**

**[F05] The script has three sources, and only two can carry comments.** `CastForScript.script(for:)` reads the file `[narration].script` names, else the lines of `<scene>.words.json`; `script(chosen:)` reads a file picked for the job. The words file holds spoken words only, so a script read from it has no comments. **(verified)**

**[F06] The command already reports an error before sending.** `DocumentWindowController.makeCastForScript(_:)` (`Sources/LivenApp/DocumentWindowController.swift:1907`) catches what `CastForScript` throws and shows it with `say`, and sends nothing. **(verified)**

**[F07] The cast's three parts are already listed by name in app logic.** `CastList` (`Sources/LivenAppCore/PromptContext.swift:187`) holds one entry a member with its `name`, `kind` and `part` (Internal, External or Built-In Cast), and is what goes with every prompt. **(verified)**

**[F08] The treatment flow writes `<scene>.script.md` only for a reference with spoken words, and writes it plain.** `Treatment.prompt` (`Sources/LivenAppCore/Treatment.swift`) says, once the treatment is confirmed: first the cast, each member the treatment marks as to be made; then, where words were heard, the script from the treatment's spoken words, named in `[narration]`; then the scene. A silent reference gets markers at shot times and no script. The treatment's own `casting` entry ties each role to a member by name or marks it to be made. **(verified)**

**[F09] How the script is written is said in three places.** `ClaudeCode.treating(treatment:script:)` (`Sources/LivenAppCore/ClaudeCode.swift:443`), the same words through both connections; the `write_script` tool's description and its `text` field, "the words to be spoken, as prose" (`Sources/LivenAppCore/AnthropicAPI.swift:200`); and the narration sentence of `Treatment.prompt`. `write_script` answers with the words the app estimates, which go through `Script.spoken`. **(verified)**

**[F10] Both prompts are held by tests.** `Tests/LivenAppTests/CastForScriptTests.swift` and `TreatmentTests.swift` assert on the prompts' text, and `MannerInstructionsTests.swift` on the instructions. `docs/liven.md`, "The app" (near line 4748), describes both commands. **(verified)**

---

## Decisions {#decisions}

**[B01] An annotation is an HTML comment whose text begins `cast`.** It is invisible when the script is rendered, and by [F01] it cannot touch the narration, so nothing in the engine or in Underling's reading of spoken words changes. A comment that does not begin `cast:`, `not cast:` or `cast only` is an ordinary comment and is left alone, so a script's other notes keep working.

**[B02] The grammar is five forms.**

| Written | Means |
|---|---|
| `<!-- cast: crow, fence-post -->` | These are members, named exactly as written |
| `<!-- cast: red-bicycle = a child's bike with a basket -->` | A note on how to draw it |
| `<!-- cast: maya as woman-2 -->` | Use the member the cast already has; nothing is drawn |
| `<!-- not cast: sun, hills -->` | Leave these out though the script names them |
| `<!-- cast only -->` | The list is the annotations alone; nothing is inferred |

Items are separated by commas. A note runs from its `=` to the end of the comment, commas and all, so a noted member is the last item of its comment or stands alone in one. A name is a member's name as the cast spells one: lowercase words joined by hyphens. A name may be annotated on any number of lines; the annotation sits on or beside the line the thing appears in, which is where the assistant sees it in the script. `cast only` may stand anywhere, once or more.

**[B03] The app reads the annotations; the assistant is handed the result.** This is the user's choice. `CastForScript` parses the script before the prompt is made, checks every name against the cast's three parts by name ([F07]), and puts a fixed list in the prompt: each annotated member, named as written, marked in the cast with its part or missing, with its note; each `as` with the member it uses; each name left out. The assistant is told to carry that list into its answer unchanged, to add what else it finds in the script, and under `cast only` to add nothing. A name the author wrote is then never dropped, renamed or matched to a near name by the assistant. A part is looked up in the order Internal, External, Built-In, and the first that has the name is the one said.

**[B04] A script with a wrong annotation sends nothing.** Every problem is found in one pass and reported together, each with its line, through the path [F06] already has. The problems: a comment that begins `cast` and fits no form; a name that is not lowercase words joined by hyphens; an `as` that names a member none of the three parts has; a name both `cast` and `not cast`; one name with two different notes or two different `as` members. The name is refused and not respelled, because exact names are what the annotation promises.

**[B05] A script with no annotations sends today's prompt, unchanged.** The words file's lines ([F05]) are such a script, and so is any script written before this. Nothing is said of annotations in that prompt, so the command's present behavior and its tests' present assertions stand.

**[B06] The annotated script is still sent whole.** The fixed list says what the annotations mean; the script's text, comments in place, shows the assistant where each thing appears and what it does there, which a note alone does not.

**[B07] Underling gives a script's comments; Liven reads the grammar.** Underling gains a public reading of a script's comments, each with its text and the line it starts on, by the same rules as `Script.spoken` ([F02]), so the two cannot disagree about what a comment is. It knows nothing of `cast`. The grammar, the cast lookup and the prompt are `CastForScript`'s in LivenAppCore.

**[B08] The treatment flow writes the script annotated from the treatment's casting.** When a confirmed treatment becomes a scene and the script is written ([F08]), each role the treatment's casting names goes into the script as an annotation beside the line that first speaks of it: a role cast as an existing member as `cast: <role> as <member>`, and a role made for the scene as `cast: <member>` with a note. The script ends with `cast only` where the treatment's casting covers every role. The three places of [F09] say so in the same words: the instruction, the tool's description and its `text` field (spoken prose, with cast annotations in comments), and the prompt's narration sentence. A note says what the thing is in the story and never how the reference drew it, as the treatment's own rule has it.

**[B09] The flow's order does not change.** The cast is still made from the confirmed treatment before the script is written. The annotations are the casting's record in the script, so Make Cast for Script… run later, after the script is edited or a member is lost, lists the same members by the same names and finds those already made.

---

## Open Questions {#open-questions}

- **Does a silent reference get a script?** Today a reference with no spoken words writes no `<scene>.script.md` ([F08]), so its casting is recorded only in the treatment. A script of annotations alone would give Make Cast for Script… something to read, but `[narration].script` would then name a file with no words. The lean is no: leave the silent flow as it is. The user's "tie this all up" may have meant otherwise, and one word from them settles it.

---

## Non-goals {#non-goals}

- **Telling the assistant the grammar and letting it read the comments.** Offered as the cheap way and passed over: the assistant would still be the one deciding what the author's names are.
- **An inline mark in the spoken text, such as `@crow`.** It would be read as a word by the narration, and changes how a script reads aloud.
- **Respelling a name the author wrote.** `Red Bicycle` is refused with its line, not turned into `red-bicycle` ([B04]).
- **Annotations for anything but the cast.** No moves, markers, shots or styles are annotated here; the comment's first word is what leaves room for another kind later.
- **A command-line reading.** `liven` gains no verb for a script's annotations; the command has no model and Make Cast for Script… is the app's.
- **Changing the scene file.** Make Cast for Script… still writes members beside the scene and never the scene, as today.
- **Reading annotations in the treatment flow's cast step.** That step is the assistant's, from the treatment ([B09]); only Make Cast for Script… parses.

---

## Exit {#exit}

**An arc.** Its first steps, in the order they lean on one another:

1. Underling: a script's comments with their lines, by `Script.spoken`'s rules, tested in `Tests/UnderlingTests/` beside the spoken-script tests, with a fence and a comment across lines among the cases ([B07]).
2. `CastForScript`: the parser of [B02], the problems of [B04] found together, and the lookup against a `CastList` ([B03]), tested in `CastForScriptTests.swift` with no window.
3. The prompt: the fixed list and the `cast only` rule when the script has annotations, today's text when it has none ([B05], [B06]); `makeCastForScript` hands in the cast list it already sends.
4. The treatment flow's three places ([B08]), with `TreatmentTests.swift` and `MannerInstructionsTests.swift` moved to the new words.
5. `docs/liven.md`, "The app", for both commands, and `CLAUDE.md`'s lines for `Script.swift`, `CastForScript` and `Treatment`.

The engine is not touched, so the posted Shorts' frames cannot move; `./check-frames` is run once at the end all the same.

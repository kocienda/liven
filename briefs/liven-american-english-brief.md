<!-- brief-skeleton v1 -->

# American English throughout Liven

**Purpose:** Liven's prose, comments and messages are spelled the British way in many places, and the user's rule is American English everywhere. Respell all of it in one change.

---

## Purpose {#purpose}

The user, on 2026-11-23: "We must use *American English* spellings everywhere, so: behaviors, colors, etc." The behaviors arc was held to that rule for what it wrote and was told not to respell the rest. This is the rest.

---

## Evidence {#evidence}

**[F01] No keyword of the scene format is British.** A scene writes `color`, `center` and `gray`: `FontFields.aligns` is `["left", "center", "right"]`, a pivot's default is `"center"`, and the built-in palette names `gray`. A search of `Sources/` for a quoted `centre`, `colour` or `grey` finds one, in [F03]. So no scene, style, prop, move or behavior file changes meaning. **(verified, by grep)**

**[F02] The British spellings are prose, comments, messages and local names.** In `Sources/`: `colour` 154 times, `centre` 99, `greyed` 34, `colours` 27, `centred` 24, `grey` 12, `neighbour` 9, and a few more. About 100 of those lines are outside comments. They are of three kinds:

- local names, such as `centre` in `Placing.swift` and `PropSaving.swift`, `colours` in `Sharing.swift`, and `neighbours` in `PointEditing.swift` and `Handwriting.swift`;
- refusals the user reads, such as "a colour, not a gradient" in `Scene.swift` line 456;
- the assistant's instructions in `ClaudeCode.swift` and `AnthropicAPI.swift`.

`docs/liven.md` has 75 such lines, and 144 files hold at least one across `Sources`, `Tests`, `briefs`, `docs`, `Examples`, `Presets` and `App`. **(verified, by grep)**

**[F03] One British word is not prose.** `"grey": "#808080"` in `Sources/LivenKit/SVGImport.swift` line 652 is a color name of CSS, which an imported SVG may use. **(verified)**

**[F04] An empty folder is left from a misspelled arc.** `.tug/arcs/liven-bingo-behaviours/` holds nothing and has no branch or worktree. **(verified, by `ls -la`)**

**[F05] The frame gate does not read prose.** `./check-frames` compares drawn frames, and nothing in [F02] is drawn. A test may assert on a refusal's words. **(the first verified from `CLAUDE.md`; the second not checked file by file)**

---

## Decisions {#decisions}

**[B01] Everything Liven's own is respelled.** Comments, local names, refusals and other messages, menu and inspector words, the assistant's instructions, `docs/liven.md`, `CLAUDE.md`, the notes in `Examples/` and `Presets/`, the tests' names and comments, and every brief in `briefs/`, the landed ones among them. The words are whatever British spelling is found, not a fixed list: color, center, gray, neighbor, behavior, favor, catalog, license, and their forms.

**[B02] What is not Liven's own is left as it is.** CSS's `grey` and any other name a standard gives [F03]; the fixtures under `Tests/LivenKitTests/Fixtures/`, which `CLAUDE.md` says are never edited; quoted text of a person or another program.

**[B03] No file format changes.** No key, value, command, option or file name is renamed, since none needs it [F01]. If the work finds one that is British after all, it stops and says so instead of renaming it.

**[B04] A test that asserts on a respelled message moves with the message.** It asserts the same refusal in its new spelling [F05]. Nothing else about a test changes.

**[B05] The empty arc folder is removed.** `.tug/arcs/liven-bingo-behaviours/` [F04].

**[B06] It is one mechanical change, done after `liven-bingo-fixups`.** Kept apart so the fixes are not lost in a diff of 144 files, and done second so it does not collide with them. `swift test` passes and `./check-frames` prints `1149 frames, 0 differ`.

---

## Calls you have not seen {#unseen-calls}

- **[B01] respells the landed briefs too.** They are history; you agreed to it for the past brief's prose and I took that to cover all of them. To leave old briefs alone, say so.
- **[B01] includes `license` for `licence`.** `CLAUDE.md` writes "licence gate". To hold the change to the words you named, say so.

---

## Non-goals {#non-goals}

- **Rewording.** A sentence is respelled, not rewritten.
- **The `vids` repo.** Its scenes and docs are its own.
- **A check that keeps British spellings out.** The rule is in the assistant's memory and in the behaviors brief's [B11]; a lint is more than this needs.

---

## Exit {#exit}

**An arc**, opened after `liven-bingo-fixups` has landed. Its work: find every British spelling across the folders of [F02], respell it under [B01] and [B02], move the tests of [B04], remove the folder of [B05], then run `swift test` and `./check-frames`.

<!-- brief-skeleton v1 -->

# Liven speaks Director: Stage, Score, Cast and sprites

**Purpose:** The app has leaned toward Macromedia Director in how it works, but not in what it calls things. The user wants to go all in: the app's words become Director's wherever Liven has the same idea.

---

## Purpose {#purpose}

The user wrote on 2026-11-26:

> I really think we should go *all-in* on Macromedia-style terminology in the app: cast members, stage, score, what else?

`briefs/liven-score-brief.md` already rebuilt the timeline after Director's Score, and `briefs/liven-film-loops-brief.md` gave Liven Director's film loop as a feature. Both took the ideas and left the words behind. This brief brings the words: the Stage is where the scene plays, the Score is its time, the Cast is what it is made from, and a sprite is one thing placed in it. Liven keeps its own word only where Director had nothing like the idea.

---

## Evidence {#evidence}

**[F01] Some of the vocabulary is already Director's.** The sidebar's second tab is **Cast**, with parts called This Scene, Shared and Built In (`LibraryPanel`, `Cast` in `Sources/LivenAppCore`). **Behaviors** (`Behaviors.swift`) and **Onion Skin** (`OnionSkin`) use Director's own words, Insert is a Director menu, and **Bingo** is named after Lingo. **(verified)**, read from the sources.

**[F02] None of the new words appear in the app yet.** A search of the user-facing strings in `Sources/LivenApp` and `Sources/LivenAppCore` for channel, sprite, stage, score, marker and film loop finds nothing. Today's words are Canvas, Timeline, Inspector, Library, Beats, Stills, Prop and Acts. **(verified)**, by grep.

**[F03] Liven has the same ideas Director named.**
- A prop file and its use match Director's member and sprite.
- This Scene and Shared match an internal cast and a linked external cast.
- A beat on the ruler matches a marker.
- The narration lane matches a sound channel.
- A clocked group on `loop` matches a film loop.
- The scene's rate matches the tempo.

**(verified)** against the code named in `CLAUDE.md`. That these match Director is from memory of Director, not checked against its manuals.

**[F04] The assistant learns its words from the docs.** The assistant's instructions include `docs/liven.md` from "The three layers" to "The app" (`Reference.writing`) and the manner's `manner.md` (`Reference.manner`). Whatever words those docs use are the words the assistant uses. **(verified)**, from `CLAUDE.md`'s account of `ClaudeCode`.

**[F05] The file keys are read outside the app.** `vids` draws the posted Shorts with this package, and their frames must not move (`./check-frames`, 1149 frames). Their scene files use `[[shape]]`, `use`, `[beats]` and `props/`. **(verified)**, from `CLAUDE.md`'s Rules.

---

## Decisions {#decisions}

**[B01] The app's words become Director's, by this table.**

| Today | Becomes |
|---|---|
| Canvas | **Stage** (Canvas Size… becomes Stage Size…) |
| Timeline | **Score** |
| a timeline row | **channel** |
| Beats on the ruler | **Markers** |
| Narration lane | **Sound channel** |
| Prop (the file) | **cast member** |
| a thing on the Stage | **sprite** (see [B02]) |
| Cast ▸ This Scene | **Internal Cast** |
| Cast ▸ Shared | **External Cast** |
| Cast ▸ Built In | **Built-In Cast** |
| Inspector | **Property Inspector** |
| the library's behaviors | **Library Palette** |
| a group or prop use on a `loop` clock | **film loop** |
| the scene's frame rate | **Tempo** |
| Play, step and loop in the toolbar | **Control Panel** |
| Arrange's menu items | under a **Modify** menu |

The Window menu lists the windows by these names: Stage, Score, Cast, Property Inspector, Library Palette and Control Panel. Behaviors, Insert and Onion Skin keep their names, since Director already used them. The reason for the rule: these are the same ideas under Director's names ([F03]), and the user asked for all in, not a few touches.
 Liven holds all six in one window, so each Window menu item shows its part there and brings the window forward: Stage (⌘1) puts the keyboard on the Stage, Control Panel (⌘2) shows the toolbar, Cast (⌘3) the sidebar's Cast tab, Score (⌘4) expands the timeline, Property Inspector shows the inspector, and Library Palette shows the inspector's Format pane, where a sprite's behaviors are listed and the library's added. The toolbar's Play became the Control Panel, one group of Back One Frame, Play, Forward One Frame and Loop, keeping Play's toolbar identifier so a saved arrangement shows it. The Timeline menu became the Score menu, with Add Marker at Playhead.

**[B02] Every thing with a Score channel is a sprite, and a shape's sprite has no member.** In Director every sprite came from a cast member. In Liven a `rect` or a `text` is written straight into the scene, so it has no member. Calling all of them sprites gives the user one word for "a thing on the Stage", and "sprite" becomes a little looser than Director's meaning. The user agreed to this on 2026-11-26.

**[B03] The document stays a scene.** Export Movie… already writes a real movie, and the app also saves stills, so calling the document a "movie" would give the word two meanings. "Scene" is film language that still sounds Director-ish. The user decided this. **Reversed by `briefs/liven-movie-words-brief.md` [B01] and [B02], 2026-12-02:** the document is a movie, and what Export Video… writes is a video, so neither word has two meanings.

**[B04] The assistant sidebar stays the Assistant.** Director's Message window was a Lingo command line, which is closer to `liven bingo --eval` than to a conversation. If Liven ever gets a Bingo command line, it gets the name "Message window". The user agreed.

**[B05] Liven keeps its own words where Director had none.** These stay: acts (fly, appear, draw, exit, accent), moves, stills, styles and grounds, states, data, templates, groups and Bingo. A group is called a film loop only when it is clocked on `loop`. Renaming these would make them vaguer and gain nothing.

**[B06] The words change in the app, the docs and the assistant's instructions, all in the same work.**
- In the app: menus, panes, the toolbar, Settings and alert text.
- In the docs: `docs/liven.md`, including "The app", and the prose of the three manner docs, with their `manner.md` copies kept equal as the tests already require.
- In the assistant's instructions: in `ClaudeCode` and `AnthropicAPI`, and in each tool call's words (`ToolPresenting`).

The assistant says "cast member" and "sprite" to the user and understands either word when the user types it. The docs and the instructions have to change together because of [F04]: if the docs keep the old words, the assistant keeps them too.

A scene's instructions name every older word beside the new one (`ClaudeCode.olderWords`). A cast member's window is told only the three it can be spoken of in, prop, canvas and inspector (`ClaudeCode.olderMemberWords`), because its instructions are held to saying nothing of a scene's narration, markers or library cast. The cast list, `liven take`'s answers and the `@` completion say "cast member" for a prop's kind (`CastMember.Kind.word`) and the new part names; the kind's raw value `prop` stays, as [B08] keeps code names.

**[B07] The file format does not change.** `[[shape]]`, `use`, `[beats]`, `props/` and every other key keep their names, so old scenes keep loading and `vids` keeps working ([F05]). The docs give each new word once beside its key ("a sprite of a cast member, written as a `use`") and use only the new word after that. **Reversed for `prop` by `briefs/liven-file-names-brief.md` [B01], 2026-11-30:** the key is `cast-member`, and a file that writes `prop` is still read and offered for upgrade.

**[B08] Code names do not change in this work.** `TimelineView`, `Cast`, `Inspector…` and the rest keep their names. Renaming types costs churn the user never sees, and it can be its own arc if wanted. Command output that the user reads, such as `liven check`'s lines and its `rig:` line, follows [B06] where it names one of the table's ideas.

---

## Open Questions {#open-questions}

- **Which Director words in `liven`'s command help and output are worth changing?** [B08] keeps the command's verbs (`take`, `import`). The help text and summary lines that say "prop" are open. Settle this by reading `liven --help` and `liven check`'s output when the work starts. The rule from [B06] is to change only the words that name one of the table's ideas.
  - **Settled.** `liven check`'s summary says `markers:` for the line of `[beats]`, `(sprite of phone)` for a group a cast member made (was `(prop phone)`), "sprites drawn in a smaller form" in its rig note and "the cued markers" in its narration note. The `rig:` line and its part and slot notes name no idea of the table and stay. The command's own help and errors say `<member.toml>` and `<built-in member>` for a cast member's file, and "a cast member" where they said "a prop". The flags (`--props`, `--size`, `--with`, `--state`), the verbs and the JSON report line stay, as [B08] keeps names a script or `vid scene` reads. The engine's refusals, which open "prop `x`:" and quote the file's keys (`[beats]`, `prop`, `props/`), also stay: they address a file and its keys, which [B07] keeps, and the assistant reads them beside that file. The source comments at the head of `Sources/liven/main.swift` are code and stay with [B08].

---

## Non-goals {#non-goals}

- **Renaming the document to "movie".** Rejected in [B03]. **Reversed by `briefs/liven-movie-words-brief.md` [B01] and [B02], 2026-12-02:** the document is a movie and the export a video.
- **Calling the Assistant the Message window.** Rejected in [B04]. The name is kept for a Bingo command line.
- **Renaming file keys, or accepting new aliases for them.** Rejected in [B07]. An alias such as `sprite` for `use` would give every scene two spellings for one thing.
- **Renaming Swift types.** Deferred by [B08].
- **New Director features.** This brief changes words only. A Message window, Director's inks, a Paint window and a Publish command are separate work, if they ever happen.

---

## Exit {#exit}

**An arc.** Its first steps, in order:

1. Change the app's user-facing words by [B01], menus and Window menu first, then panes, toolbar, Settings and alerts. Update the tests in `Tests/LivenAppTests/` that assert those strings.
2. Rewrite `docs/liven.md`'s prose and "The app" in the new words, with each word's file key given once ([B07]). Do the same for the manner docs and copy them to their `manner.md` files.
3. Rewrite the assistant's instructions and tool-call words ([B06]) so both connections speak the new words and understand the old ones.
4. Settle the open question about `liven`'s output and change what it decides.

`./check-frames` must still print `1149 frames, 0 differ`. Only words change, so no frame should move.

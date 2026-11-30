<!-- tug-brief: 24ffe4f7 -->
# The file's names become the app's names

**Purpose:** A scene file still says `prop` for what the app calls a cast member, and the code says it too. The names should be right everywhere, with old files converted in one place rather than tolerated throughout.

---

## Purpose {#purpose}

Asked how to point an existing scene at the new `data-cable` cast member, the answer was to edit `prop = "cable"` in the file's text. The user's reply, on 2026-11-30:

> `prop = `cast-member-name`. What else could that prop equal? Is this now just a misnomer now?

and, on being told the old key was kept on purpose for old files and for `vids`:

> I want to completely reverse this decision. Old files, don't matter when it comes to deciding on the correct names for things. We can update old files dynamically, when we open them, so that the conversion is one time and in one place, and we do not need to maintain the alias throughout the whole code base.

A first sketch left the Swift type names out. The user refused that: "Fix it right everywhere!"

---

## Evidence {#evidence}

**[F01] The old names were kept by a recorded decision.** `briefs/liven-director-words-brief.md`, [B07], "The file format does not change", kept `[[shape]]`, `use`, `[beats]` and `props/`, and its Non-goals rejected "Renaming file keys, or accepting new aliases for them", because an alias would give every scene two spellings for one thing. **(verified)**, read from the brief.

**[F02] `prop` can name nothing but a cast member.** A `[[shape]]`'s `prop` is looked up in `props/` beside the scene, then the scene's style folder's cast, then the built-in cast. **(verified)**, from `Props.expand` as `CLAUDE.md` describes it and from the `data-cable` work of this session.

**[F03] The key `prop` is read in seventeen Swift files**, five in the engine (`Prop.swift`, `PropDrawing.swift`, `BingoValues.swift`, `Refer.swift`, `Table.swift`) and twelve in the app and its core. The word is far wider than the key: type and file names (`PropFile`, `Props`, `BuiltInProps`, `PropDocument`, `PropSaving`, `NewProp`), the command's `--props`, the API tool `draw_prop`, and 92 lines of `docs/liven.md`. **(verified)**, by `grep`.

**[F04] No posted Short's scene uses `prop`.** The nine files of `Tests/LivenKitTests/Fixtures/vids/` hold no `prop = ` line, and none has a `[[go]]` with `use`. They do use `[[shape]]` and `[beats]`. **(verified)**, by `grep` over the fixtures; the live `vids` checkout was not read.

**[F05] The engine can already rename a key without disturbing a file.** `SceneFile` is the lossless face of the TOML reader: `rename` renames a key in place and `renameEverywhere` a group's key through every header and dotted key under it, and a save touches nothing an edit did not name. **(verified)**, from `CLAUDE.md`'s account of `SceneFile.swift`; the two functions were not exercised here.

**[F06] Some fixtures are never edited by rule.** `Fixtures/vids/`, `Fixtures/values/`, `Fixtures/chirp-flat.toml` and the three fireworks fixtures are kept as they were. **(verified)**, from `CLAUDE.md`.

**[F07] The posted Shorts' frames must not move.** `vids` draws them with this package, and `./check-frames` must print `1149 frames, 0 differ`. **(verified)**, from `CLAUDE.md`'s Rules.

---

## Decisions {#decisions}

**[B01] [B07] of the Director's-words brief is reversed.** Old files do not decide the correct names. The file says what the app says, and the code says what the file says. The user decided this on 2026-11-30. `briefs/liven-director-words-brief.md` is to be marked as reversed on this point by the arc that lands the first rename.

**[B02] `prop` becomes `cast-member`, with the hyphen.** A sprite of a cast member is written `cast-member = "data-cable"`. The user chose this over `member` and `cast`. In Swift, where a hyphen cannot stand, the word is `CastMember`.

**[B03] `[[shape]]` stays.** The user kept it: a `[[shape]]` holding `kind = "rect"` reads rightly, and `[[sprite]]` over it would not.

**[B04] The rename is made everywhere, with no carve-out.** The old word survives in exactly one place, the upgrade step's table of old names ([B05]). Everywhere else takes the new word in the same work:

- the file format: keys, table headers and folders;
- the Swift code: type, function, property and file names, their comments, and the tests and their names;
- the command: its flags, its help, its errors and what `liven check` prints;
- the API connection's tool names and both connections' instructions, which stop giving the older word beside the new;
- the carried cast and style folders, `Presets/`, `Examples/`, the fixtures that may be edited, `docs/liven.md`, the three manner docs with their `manner.md` copies, and `CLAUDE.md`.

The user refused leaving the Swift names out, so "the code's words are not the file's" is not a reason to keep one.

**[B05] Old files are converted by one upgrade step in the engine.** It is a function from a file's text to the same text in today's names, built on `SceneFile`'s lossless rename ([F05]), so notes and layout survive. Every scene, cast member, template and referred file passes through it before any reader sees the text, and a file with no old key passes through untouched. No reader past it accepts an old key. This is what makes [B04] affordable: the alias lives in one table.

**[B06] The engine and the command upgrade in memory and never write.** `liven render`, `still`, `check` and the rest, and `vids` through the package, draw an old file as it stands on disk. The posted Shorts' frames therefore cannot move ([F07]), and their scene files need no edit to keep working.

**[B07] The app never rewrites a file silently.** When it opens a file the upgrade step changed, it offers a save dialog whose message says what was renamed, and the user chooses. The user asked for this so that they stay in control of their files.

**[B08] `liven upgrade <file | folder>` writes the upgrade in bulk.** It is the same step, saved, for a folder of scenes such as `vids` or a library, and it prints what it renamed in each file.

**[B09] A file that mixes an old key and its new name for the same thing is refused**, with both named. Choosing one silently would hide a mistake.

**[B10] The never-edited fixtures stay old and become the upgrade step's tests** ([F06]). Each must load through the step and draw as it did; the frame comparisons that already read them are the proof.

---

## Open Questions {#open-questions}

Each of these is a name or a behavior the user has not confirmed. The recommendation is given, and none is to be taken as decided.

- **Does the folder `props/` become `cast/`, and `--props` `--cast`?** Recommended yes: the Cast is what the app calls the collection. It is the one rename that moves files on disk, beside a scene and in a library, so the app's dialog ([B07]) and `liven upgrade` would do it, and the engine would look in an old `props/` only through the upgrade step.
- **What does a `[[go]]`'s `use` become, and "use" in code and docs?** With `[[shape]]` kept ([B03]), the file's word for a thing on the Stage is shape while the app's is sprite. Recommended: `use` becomes `sprite`, since a `[[go]]` names a placed cast member, which is a sprite in every sense. This needs the user's word because it sets whether the file ever says "sprite".
- **Does `[beats]` become `[markers]`?** Recommended yes; the app says Markers. Every posted Short's scene has `[beats]` ([F04]), so this leans on [B06].
- **Does `fps` become `tempo`?** Recommended no: `fps` states its own unit, and Tempo is the app's label for it, not a better name for the number.
- **Do the app's code names follow** (`TimelineView` to Score, `InspectorView` to Property Inspector, `CanvasSizes` to Stage)? [B04] says nothing keeps an old word, which argues yes; they are listed here because the user's words were about `prop` and the file.
- **What does declining the dialog do?** The app saves every edit at once, so a document opened upgraded in memory would write the new names on its first edit. Recommended: the dialog says so, and offers Save, Save As… and Cancel, where Cancel closes the document untouched.

---

## Non-goals {#non-goals}

- **An alias accepted throughout the code.** Rejected by the user: the old key is read in one place, the upgrade step, and nowhere else.
- **`[[sprite]]` in place of `[[shape]]`.** Rejected in [B03].
- **`member` or `cast` as the key.** Rejected in [B02]; `cast` is the collection.
- **Editing the never-edited fixtures.** They stay old on purpose ([B10]).
- **Rewriting the `vids` checkout's scenes as part of this work.** [B06] keeps them drawing as they are; `liven upgrade` is there for when the user wants them converted.
- **Renaming the words that are already the app's.** Acts, moves, stills, styles, states, data, templates, groups and Bingo have no older word to replace.

---

## Exit {#exit}

**Arcs, one word at a time.** One name changed everywhere is too much to verify in a single arc, so each arc renames one word in the file, the code, the command and the docs together, and the first also builds the step the rest lean on:

1. The upgrade step, the app's dialog on open, `liven upgrade`, and `prop` to `cast-member` with every code name that follows from it. No posted Short's scene uses `prop` ([F04]), so this arc proves the mechanism where the frames are least at risk. It also marks [B07] of the Director's-words brief as reversed.
2. Each open question the user answers yes to, as an arc of its own: the folder, `use`, `[beats]`, the app's code names. Those touching keys in the posted Shorts' scenes run `./check-frames` as their verdict.

The open questions want the user's answers before the second group is opened; the first arc depends on none of them.

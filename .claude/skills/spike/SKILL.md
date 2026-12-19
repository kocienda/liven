---
name: spike
description: Start or run a Liven spike, a question about how something should look answered by drawing it in rounds under spikes/<name>/ and looking at each round's index sheet. Reach for it when asked to spike, try out or sketch how a look, a cast member, a manner or a movie should be drawn, to draw a spike's next round, or to close a spike.
argument-hint: "[the question, or the name of a spike to continue]"
---

## What this is

A spike asks one question about how something should look and answers it by drawing it and looking. What it shows the user is always a **folio**, the Leonardo-style sheet of `docs/folios.md` (cream paper, drawings in putty windows, engraved navy names, gray statements, sepia notes, a title block), never a movie's own grid of drawings on its style's ground. This skill is the procedure. The rules are in `spikes/README.md`: read it before starting, and follow it where this file is silent. The folder's shape, the keys of `spike.toml`, rounds, references, Faked and the two exits are all stated there and not repeated here.

The command that draws a spike is `liven spike`. Run it from the working tree's own build, so a round is never drawn by a stale engine or a stale cast:

```bash
swift build --product liven
.build/debug/liven spike --list
```

## Starting a spike

1. **State the question.** One sentence: how something should look, read or move. If the request holds two questions, it is two spikes; start the one asked for first and name the other. A question that is really about what the engine must do is an arc, not a spike.

2. **Name it.** A short kebab-case name for the folder, `spikes/<name>/`. Check `liven spike --list` and the folder: the name must be free.

3. **Write the folder.** `spike.toml` with the question, today's date as `opened`, `state = "open"` and `round = 1`. Then `notes.md` with these sections:

   - **The question**, the sentence again, and what would answer it.
   - **References**, each picture in `reference/` described: what it is, where it came from, and what is taken from it. Write "none" when there are none.
   - **Round 1**, filled in after the round is drawn (step 7).
   - **Faked**, each thing drawn by hand that the engine cannot do, with what the engine would have to do in its place.

4. **Draw the round.** Movies at the folder's top level, cast members in `props/` and styles in `styles/`, where the spike needs its own. Give a movie named stills (`[stills]`) at the moments that matter, so its sheet shows them by name; a movie without stills is drawn as a strip of eight frames across its length. Write movies, cast members and styles only, never engine code. Where the engine cannot draw what the question needs, fake it by hand and list the fake under Faked.

5. **Lay the round out as folios.** Read `docs/folios.md` and the nearest folio of its kind in `notebooks/materials/`. Write one or more `folio-<nn>-<name>.liven` at the spike's top level, each referring to `../../notebooks/folio.liven` first and to the spike's movies or castings after, giving its own `[data] sheet` so its title block names the spike (`spikes/README.md`, "What is reviewed"). One folio asks or answers one thing; its windows hold the round's drawings, each with its name and one sentence, and its column says what was tried and seen.

6. **Draw it and look.** Run `.build/debug/liven spike <name>`. It writes one sheet per movie and `index.png` into `out/r1/`, and prints the index's path last. A movie that fails to load is reported as broken and the command exits 1; fix it and draw again. Check each folio with `.build/debug/liven still <folio> --folio` and mend every `folio:` warning. The index is only the working view: open each folio's sheet, `out/r<n>/folio-<nn>-<name>.png`, with Read, look at it at full size, and check it for basic wrongness before showing it.

7. **Write what was found.** Under the round's section in `notes.md`: what each movie tries, what the sheet shows, what works and what does not, the answer so far, and the questions for the user. Add any new fake to Faked.

8. **Stop for review.** Say where the round's folios are, give the round's findings in a few sentences, and ask the questions the round raised. Do not draw a second round before the user has seen the first.

## Continuing a spike

On the user's answers, one of three things happens.

- **Another round.** Run `.build/debug/liven spike <name> --round`, which writes the next round into `spike.toml` and leaves the last round's pictures where they are. Change the movies, cast members and styles to the answers, add a section for the round in `notes.md`, and go on from step 5, adding a folio for what the round asks or a dated note on an open one, and leaving a settled folio as it was. Drawing again without `--round` redraws the current round in place, which is right for fixing a mistake and wrong for answering a review.
- **Graduating.** Move what the spike settled where it belongs: drawings into a style folder's cast, rules into a manner document, engine needs (the Faked list) into a brief. Then mark `spike.toml` `state = "closed"` with `findings` saying where each went. The folder stays as reference. Moving the drawings and rules is ordinary work in the tree, done as its own change, usually an arc.
- **Deleting.** If the answer is no or the question no longer matters, remove the folder whole.

A closed spike draws no more rounds.

## Rules that bind a spike

- **Commits are the user's.** Make the folder and its files and leave them in the working tree. Say which files changed.
- **Other people's pictures go in `reference/` only.** Git ignores it whole, and each picture is described in the notes. Never copy a reference picture into a movie, a cast member or anywhere else in the tree.
- **Nothing reads a spike.** No test, example or build step may point into `spikes/`.
- **The repository's rules hold.** AppKit and Core Graphics only, no Python, and American spelling (color, gray, center) in everything written.

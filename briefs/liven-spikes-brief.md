<!-- tug-brief: 12747266 -->
# Spikes in Liven

**Purpose:** Liven has no way to run a spike: nothing says what one is, draws it together, lists it or says how it ends. The work in `notes/liven-method.md` begins every sub-project with one, so the way of running them is wanted first.

---

## Purpose {#purpose}

`notes/liven-method.md` sets out nine sub-projects for making Liven carry story, and puts this one ahead of the rest as sub-project -1. In the user's words: "we need a step -1 here ... which is a way to run spikes in the Liven project. We have this facility in Tug, but we don't in Liven."

A spike here is a question about how something should look or be drawn, answered by drawing it and looking. The next one, target frames, asks how Neomod must grow to carry a likeness and a room, with four stills drawn by hand. Each later sub-project opens the same way. Today that would be done as the five earlier spikes were: by hand, each in a shape of its own.

---

## Evidence {#evidence}

**[F01] The five spikes share no shape.** `spikes/` holds `cast-making`, `drawing-manner`, `hearing-again`, `prop-rig` and `rigged-cast`. Three have a `notes.md`, `hearing-again` has a `README.md` and a Swift file and no movie, and `drawing-manner` is 280 files in 16 sub-folders of 12 MB. Read with `find` on 2026-12-04. **(verified)**

**[F02] No round's pictures are kept in an orderly way.** `.gitignore` ignores `*.png`, so a spike's pictures are untracked. `spikes/drawing-manner/neomod/notes.md` says the first round's pictures were kept beside the second's in `out/` under hand-given names, `neomod-r1.png` and three more. **(verified)**

**[F03] Other people's pictures have been kept out of the repository.** The same notes say of the mood board: "Eleven images, kept out of the repository since they are other people's work, and described here instead." **(verified)**

**[F04] Nothing lists the spikes or says whether one is finished.** No file in `spikes/` states a spike's question or its state, and `liven` has no command that reads the folder. `CLAUDE.md` names two of the manner spikes as "reference ... which nothing reads", which is the only record that they ended. **(verified)**

**[F05] The engine can already draw what a spike's sheet needs.** A movie's `[stills]` names moments of it (`docs/liven.md`). `Drawing.strip` and `StripSheet` (`Sources/LivenKit/Strip.swift`) draw a stretch of time as one labeled grid. `CastSheet` and `StoryboardSheet` are engine types that lay many pictures out as one, each printed by a command. **(verified)**

**[F06] `liven sheet` reads the carried styles from the working tree.** It points them at `Sources/LivenKit/Styles/` through `StyleFolder.rootVariable` "so a sheet is never of a stale cast" (`CLAUDE.md`). **(verified, from `CLAUDE.md`; the code was not read)**

**[F07] The command is one source file.** `Sources/liven/` holds `main.swift` alone, and each command's logic lives in the engine or in LivenAppCore. **(verified)**

**[F08] The repository has no `.claude/` folder.** A project skill would be the first thing in it. **(verified)**

**[F09] Tug's rule for a spike.** Tug's `spike-card` skill scaffolds a spike, states its question, keeps it visible, and gives it two exits, graduate or delete, with "neither is leave it there". On graduating, Tug deletes the spike's file. Read from `/u/src/tug/.claude/skills/spike-card/SKILL.md`. **(verified)**

---

## Decisions {#decisions}

**[B01] A spike is a folder `spikes/<name>/` of one fixed shape.** It holds `spike.toml`, `notes.md`, its movies, `props/` and `styles/` where it needs its own, `reference/` and `out/`. One shape is what lets a command draw any spike and a list show them all [F01] [F04].

**[B02] `spike.toml` states the spike.** It carries the question in one sentence, the date it opened, its state (open or closed), its current round and, once closed, where its findings went. A file apart from the notes, in TOML, is what the engine can read for a list without parsing prose.

**[B03] A spike states one question.** A second question is a second spike. This is what keeps a spike from growing as `drawing-manner` did into sixteen sub-folders [F01].

**[B04] `liven spike <name>` draws a spike as sheets.** It draws every movie of the spike: one sheet per movie, of its named stills where it has them and otherwise a strip across its length, and one index sheet of the whole round. The index is the picture the user judges and the one the assistant looks at. The user chose a command over a window in the app. It builds on what the engine draws today [F05].

**[B05] The walk and the sheet live in the engine, tested there.** The command prints what the engine did, as `sheet`, `storyboard` and `export` do, because the command is one file that holds no logic [F07].

**[B06] A spike is drawn in rounds, each kept in its own folder.** A round's pictures go to `out/r<n>/`. Drawing again redraws the current round, and `--round` starts the next, leaving the last one's pictures alone. Pictures stay untracked and `.gitignore` does not change for them; the history of a spike's source files is git's. The user chose this over tracking a sheet per round and over keeping the latest only [F02].

**[B07] `liven spike --list` lists every spike.** One line each, with its question, state and round, read from `spike.toml` [F04].

**[B08] The command reads the carried styles from the working tree.** As `liven sheet` does, so a spike is never drawn from a stale cast [F06].

**[B09] Reference pictures live in the spike's `reference/` folder, ignored by git whole.** Each one is described in the spike's notes, so the notes stand without the pictures. This keeps the rule the earlier spikes followed [F03] and gives the pictures one known place on the user's disk. The user chose it over tracking them and over a folder outside the repository.

**[B10] A project skill `/spike` starts and runs a spike.** It lives in `.claude/skills/spike/` [F08]. It names the spike, writes the folder with its `spike.toml` and notes, draws the first round, runs the command, looks at the index sheet, writes what it found and what it faked, and stops for review. On the user's answers it starts the next round or closes the spike. The user chose a skill over a scaffolding command and over a written contract alone.

**[B11] `spikes/README.md` holds the rules, and the skill is the procedure.** The same split Tug makes [F09]: the rule is read by anyone, with or without the skill.

**[B12] Nothing in the tree reads a spike.** No test, no example and no build step. A spike can then be changed or removed without anything else moving.

**[B13] A spike holds movies, cast members and styles only.** Engine code is an arc, not a spike. A spike asks how something should look; what the engine must do to draw it is what the spike hands on.

**[B14] A spike fakes by hand what the engine cannot do, and lists each fake.** A camera is a group scaled and moved; a canted wall is drawn already narrowed. The notes carry a section, Faked, naming each one with what the engine would have to do in its place. That list is the material of the engine brief that follows the spike.

**[B15] A spike ends, by one of two exits.** Graduating moves its drawings into a style folder's cast, its rules into a manner document and its engine needs into a brief, and marks it closed with where each went. Deleting removes the folder.

**[B16] A graduated spike is kept, closed, as reference.** This differs from Tug, which deletes on graduating [F09]. Liven already keeps the manner sheets as reference that nothing reads [F04], and a drawing's earlier rounds are worth going back to.

**[B17] The five existing spikes are left as they are and marked closed.** Each gets a `spike.toml` so the list shows it, and nothing in them is moved, renamed or redrawn. Their shapes differ too much to bring into line for no gain [F01].

---

## Open Questions {#open-questions}

- **What the command does with a folder that holds no movie.** `hearing-again` has none [F01]. The likely answer is that the list shows it and drawing it says there is nothing to draw, but it is to be settled against the five folders when they are marked.
- **What a per-movie sheet shows for a movie with shots.** Its stills, a strip, or its storyboard sheet, which the engine already draws. Target frames are stills, so the first spike does not need the answer.

---

## Non-goals {#non-goals}

- **A window in Liven.app for spikes.** Considered: a spike folder opened as a board of its movies, watched and redrawn, as the Audition is. The user chose the command. It could follow later.
- **Comparing two rounds side by side.** With each round in its own folder, two sheets can be opened together. An option for it can come once it is missed.
- **Tracking pictures in git.** Neither a round's sheets nor the references [B06] [B09].
- **Bringing the five existing spikes into the new shape.** They are marked closed and no more [B17].
- **Engine prototypes inside a spike.** [B13].
- **The target frames spike itself.** It is the next sub-project of `notes/liven-method.md`, opened with this facility once it lands. Moving the two reference pictures from `notes/assets/` into its `reference/` folder, and the paths `notes/liven-method.md` names them by, belongs to it.

---

## Exit {#exit}

An arc. Its parts, in the order they depend on one another:

- the folder's shape and `spike.toml`, read by the engine;
- the engine's walk of a spike and its sheets, per movie and the round's index, with tests;
- the `liven spike` command, with `--round` and `--list`;
- `reference/` under `spikes/` ignored in `.gitignore`;
- `spikes/README.md`, the rules;
- the `/spike` skill;
- a `spike.toml` in each of the five existing spikes, marking it closed;
- `CLAUDE.md` and `docs/liven.md` saying the command and the folder.

It is done when `liven spike --list` shows the five closed spikes, and a new spike made by the skill draws a round's index sheet.

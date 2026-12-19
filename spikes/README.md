# Spikes

A spike asks a question about how something should look, and answers it by drawing it and looking. These are the rules every spike keeps, whether it is run by hand or by the `/spike` skill (`.claude/skills/spike/`), which is the procedure built on them.

## One question

A spike states one question, in one sentence: how a canted wall should read, whether a face carries at 48 px, what a camera move across a room looks like. A second question is a second spike. A spike that grows a question at a time grows a folder at a time, and stops being one thing anybody can close.

## The folder

A spike is a folder `spikes/<name>/` of one shape:

| Path | What it holds |
|---|---|
| `spike.toml` | The spike stated: its question, when it opened, its state, its round, and where its findings went. A folder without one is not a spike. |
| `notes.md` | What each round tried, what was seen, what was faked, and the answers. |
| `*.liven`, `*.toml`, `*.json` | Its movies, at the folder's top level. Each is drawn every round. |
| `props/` | Cast members of its own, where it needs them. |
| `styles/` | Styles of its own, where it needs them; its movies read them before the carried ones. |
| `reference/` | Other people's pictures it is working from. Never tracked. |
| `out/r<n>/` | Each round's sheets. Never tracked. |

## `spike.toml`

Five keys and no others:

```toml
question = "How should a canted wall read in Neomod?"
opened = "2026-12-04"        # the day it opened, YYYY-MM-DD
state = "open"               # "open" or "closed"
round = 1                    # the round being drawn, from 1
findings = "docs/neomod.md"  # where the findings went; a closed spike must say
```

A file with a key missing, a key it does not know, or a value of the wrong kind is refused, with the file and the key named. `liven spike --list` lists every spike on one line each, from these files alone.

## Rounds

A spike is drawn in rounds. `liven spike <name>` draws every movie of the spike into `out/r<n>/`, where `n` is the spike's round: one sheet per movie, of its named stills where it has them and otherwise a strip of eight frames across its length, and `index.png`, every movie of the round on one sheet under the spike's question. The index is the working view, for a quick look while the movies are written; what is judged is the round's folios ("What is reviewed", below).

Drawing again redraws the current round, replacing its folder. `liven spike <name> --round` starts the next round, writing `round` one higher in `spike.toml`, and leaves the last round's pictures where they are, so two rounds can be opened side by side. Pictures are never tracked; the history of a spike's movies and notes is git's.

## What is reviewed

A round is shown to the user as **folios**, the Leonardo-style sheets of `docs/folios.md`, never as a movie's own grid of drawings on its style's ground. Each folio is a movie at the spike's top level named `folio-<nn>-<name>.liven`, which refers to `../../notebooks/folio.liven` first and to the spike's own movies or castings after, and lays the round's drawings in windows with their names and sentences, the column saying what the round tried and saw, and the title block giving the round's state. It writes its own place in the spike as data, so the title block names the spike and not the specimen:

```toml
refer = ["../../notebooks/folio.liven", "people-castings.liven"]
end = 1

[data]
sheet = [{ book = "turning-views", mark = "T", sheet = "01", of = "02" }]
```

`liven spike` draws a folio as it draws any movie, so `out/r<n>/folio-<nn>-<name>.png` is the sheet to open and to hand over; check it with `liven still <folio> --folio` for words that collide or a drawing that spills from its window. The spike's other movies stay as they are, the drawings themselves on their own look, and are what the folios place.

## Reference pictures

Pictures made by other people go in the spike's `reference/` folder, which git ignores whole. Each one is described in the notes, what it is, where it came from and what is taken from it, so the notes stand without the pictures and anybody reading them later knows what the spike was looking at.

## What a spike holds

Movies, cast members and styles, and nothing else. A spike asks how something should look; what the engine must do to draw it is what the spike hands on. Engine code is an arc, not a spike.

## Faked

Where the engine cannot draw what the spike needs, the spike fakes it by hand: a camera is a group scaled and moved, a canted wall is drawn already narrowed. `notes.md` keeps a section, **Faked**, naming each fake and what the engine would have to do in its place. That list is the material of the engine brief that follows the spike.

## Ending a spike

A spike ends by one of two exits.

- **Graduating.** Its drawings move into a style folder's cast, its rules into a manner document and its engine needs into a brief. `spike.toml` is marked `state = "closed"` with `findings` saying where each went. The folder is then kept, closed, as reference: a drawing's earlier rounds are worth going back to.
- **Deleting.** A spike whose answer is no, or that nobody needs, is removed whole.

A closed spike draws no more rounds; `--round` refuses it.

## Nothing reads a spike

No test, no example and no build step reads anything under `spikes/`, and nothing ever should. A spike can be changed or removed without anything else moving.

The five spikes here before these rules (`cast-making`, `drawing-manner`, `hearing-again`, `prop-rig` and `rigged-cast`) are kept in the shapes they were made in, each marked closed by a `spike.toml` so the list shows it.

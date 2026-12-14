---
name: quest
description: Start or continue a Liven quest, work judged by looking (a part of a face, a surface, a manner, a build step of notes/skin-run.md) that is found by trial rounds on the real subject until its picture meets a goal the user set. Reach for it when asked to quest, to run trials or rounds toward a look, to do a build step of the skin's run sheet, or to pick a quest up from its readings. Never open an arc for such work.
argument-hint: "[the goal, a step such as B2, or the name of a quest to continue]"
---

## What this is

A quest makes something whose result is judged by looking, by trying one idea at a time on the real subject and keeping what the picture shows works. This skill is the procedure. The rules are in `docs/quests.md`: read it before starting, every time, and follow it where this file is silent. The goal, the judge sheet, what a round is, the diagnosis rule, when a quest stops, what is handed to the user and what happens at its end are all stated there and not repeated here.

A quest is never run on an arc, and this skill opens none. It works in the main checkout's working tree, uncommitted. The `liven` that draws is the working tree's own, built as `./check-looks` builds it, so a round is never drawn by a stale engine:

```bash
swift build -c debug --scratch-path .build/incremental -Xswiftc -O --product liven
```

## Starting a quest

1. **Read what the work rests on.** `docs/quests.md`; for a step of the skin's run sheet, `notes/skin-run.md` with the step's bar, the part's rule sheet under `notes/skin/` and the readings of the parts before it; and the memory notes on pictures and trials.

2. **Name it.** A short kebab-case name: `brow`, `cast-fair`. Its rounds go in `scratch/<name>/` in the main checkout, its readings in a tracked note beside the work's other notes (`notes/skin/<part>-readings.md` for a part of the skin).

3. **Propose the goal and the judge sheet, and stop for the user's word.** This is the one stop before the rounds.
   - *The goal*: one sentence that says what the picture shows when the work is right, then the few things that must be true of it, in the user's words where they have used them. For a run-sheet step, the goal covers the step's bar.
   - *The judge sheet*: which subject, which views, at what size, beside what. The real subject, never a stand-in.
   - Draw the judge sheet as things stand now and look at it, so the proposal comes with the picture the quest starts from and a plain reading of what is wrong in it.

   Do not start a round until the user has agreed to the goal. Write the goal and how the judge sheet is drawn at the head of the readings.

4. **Write the judge script.** One script in `scratch/<name>/` that draws the judge sheet for a named round into `scratch/<name>/out/`, the same way every time. Where it counts or measures, it prints the numbers beside the picture's path.

5. **Write the measure file**, where the work is a surface: `scratch/<name>/<name>.measure.toml`, naming the surface, what lies under it and what it meets, the judge sheet's views as `from`, and every setting the goal must hold in (`docs/quests.md`, "The table before the sheet"; `docs/liven.md`, "A member's surfaces as numbers"). Run it on the tree as it stands and keep its table with the starting picture.

## A round

Follow `docs/quests.md`, "A round", in this order every time:

1. Say the round's one idea in a sentence, and name it: `c1`, `c2`, and so on, by a letter of the quest's own.
2. Make the change. Keep the round's files under its name, and never overwrite an earlier round's.
3. Run the measure file, where the quest has one: `liven measure scratch/<name>/<name>.measure.toml`. Set its table beside the last kept round's. A fault it did not have (a crossing, a sharper fold, a place through the bone, a new island) is mended or the round is taken out before anything is drawn; a table with nothing new earns the drawing and passes nothing. Sweep a number with `--sweep` before choosing the value to draw.
4. Draw the judge sheet.
5. **Read the picture with the Read tool and look at it before anything else.** Ask first whether anything is wrong in the most basic way. Then set it beside the last kept round's sheet.
6. Give the verdict by the picture: *kept*, or *failed, taken out*. Take a failed round's change out.
7. Write the round's entry in the readings: the idea, what was seen, the verdict, the pictures by path and the table's line.
8. Go on to the next round. Do not stop to report or to ask whether to continue.

**Two failed guesses at one fault, and the next round is a diagnosis**: the fault drawn with one thing switched off or changed each time, until the picture says which thing causes it.

**Say nothing about a failed picture that could be read as a pass.** A status line written between rounds is about the picture: what it shows and what is still wrong in it.

**Keep the context small.** The readings are the quest's memory. Crop and shrink pictures to what is being judged, keep command output short, and when the conversation has grown long, bring the readings current and say that a fresh session can pick the quest up from them.

## Reopening an earlier result

Follow `docs/quests.md`, "Earlier results stay open". When the present picture cannot meet its goal because of something an earlier round, part or step fixed:

1. Show it: a diagnosis round, or a measure of the earlier result beside its reference. A belief is not enough.
2. Change it where the cause lives. Never bend the present part to hide it, and do not stop to ask whether a passed result may be touched.
3. Draw the earlier result's own judge sheet again, the way it was drawn when it passed, and hold it to its own goal.
4. Draw again every later result that rests on it, and look at each.
5. Record it in this quest's readings as rounds, and mark the earlier result's readings and its run-sheet row *reopened*: the date, this quest, why, and how it passed again.

If the reopening grows into a search of its own, say so in the readings and run it as a quest of its own first.

Before the first round of any quest, read the "what it assumes" lines at the end of the readings of every result this one builds on.

## Continuing a quest

Read `docs/quests.md` and the quest's readings from the top: the goal, the judge sheet, and every round's verdict. Draw the judge sheet as the tree stands and look at it, since the readings may be behind the tree. Then go on from the last round.

## Stopping

Only for the three reasons in `docs/quests.md`, "Keep going". When stopping:

- **The first sentence says whether the goal is met.** A picture that fails is called failed.
- **Look at:** the judge sheet of the latest kept round, by path, and the sheet to compare it with. No more than four pictures, each one already looked at.
- **Against the goal:** each thing the goal says must be true, met or not, in a few words.
- **Yours to answer:** only what is truly the user's to decide.

## The end

On the user's word that the goal is met, and not before, do what `docs/quests.md`, "The end of a quest", lists: clean up what worked, write tests from it, bring the documents to it, run `./check-tests` and `./check-looks`, and leave the commit to the user. For a step of the skin's run sheet, mark the step in `notes/skin-run.md` as that file says.

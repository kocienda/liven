---
name: quest
description: Start or continue a Liven quest, work judged by looking (a part of a face, a surface, a manner, a step of the run in docs/creatures.md) that is found by trial rounds on the real subject until its picture meets the card the user approved. Reach for it when asked to quest, to run trials or rounds toward a look, or to pick a quest up from its card and readings. Not for a part of a creature that has a baton in parts/ or that a map there names: that is the part skill's (/part). Never open an arc for such work.
argument-hint: "[a part or step such as nose or B3, or the name of a quest to continue]"
---

## What this is

**The point, before any procedure.** This work is sculpture: a model is shaped a step at a time, by math and procedure within what the engine can do, until it looks real. One question measures every step: shown cold, with no caption, does it look like the real thing? Large forms first, at a real subject's proportions; detail only on a whole that already looks right. A round that improves a number while that answer is still "no" has not moved the work. Where the engine or the model as it stands is what makes the answer "no", that is changed, not worked round. Everything below serves this, and when a rule here seems to pull against it, this wins.

A quest makes something whose result is judged by looking, by trying one idea at a time on the real subject and keeping what the picture shows works. This skill is the procedure. The rules are in `docs/quests.md`, and for work on creatures the charter, the agreement with the user and the playbook are in `docs/creatures.md`: read both before starting, every time, and follow them where this file is silent.

A quest is never run on an arc, and this skill opens none. It works in the main checkout's working tree, uncommitted. The `liven` that draws is the working tree's own, built as `./check-looks` builds it, so a round is never drawn by a stale engine:

```bash
swift build -c debug --scratch-path .build/incremental -Xswiftc -O --product liven
```

## Find where the quest stands

**First, is it a part?** If `parts/<part>.md` exists, or `grep -l '<part>' parts/*.map.md` finds a map that names it, this is not a quest: run nothing, say the part is worked by the parts chain (`parts/README.md`), and give the command, `/part <part>`.

Read `docs/creatures.md` and the part's row in its run. Then list everything on record for the part, and read it whole, not by its headings: `ls notes/skin/<part>*` (the rule sheet, the card, the readings and every study and readings note beside them), `ls notebooks/<part>/`, and `ls -d scratch/<part>*` with what each folder holds. A part has usually been studied before, across several sessions, and none of that is in this session's memory. Read the "what it assumes" lines at the end of the readings of every result this one builds on. Then take up the step the quest is at:

| What exists | The step |
|---|---|
| no rule sheet, or a card marked superseded, or a stock ("On record" in the readings) that is absent or shows a gap | the study |
| a rule sheet and no approved card | the card |
| an approved card and no proof in the readings | the proof |
| a proof that passed | rounds |
| the user's faults after a review | rounds, with the faults added to the card |
| the user's "approved" | the close |

**Say where it stands, first.** The first line of the first reply after this skill is invoked is one sentence in this form, before any work: "Quest `<name>`: at the `<step>`. I stop next at `<the card | the review | one of the five ways back>`." It is how the user knows the process is the one running. A reply that opens any other way has not taken up the quest.

## The study

Follow `docs/quests.md`, "The study". Do it in this session, never with background agents. **Take the stock first:** write "On record" into the readings, one row for each thing the study owes, saying where it is already met or that it is a gap, from the notes, folios and scratch folders read above. Search, fetch and measure only for a gap that table names; choose pair photographs and carry proportions from what is on hand before anything new is sought. A prompt or a note that says a thing is missing is checked against the stock before it is believed. Then, for the gaps only: write the rule sheet to its template, build the reference board into `scratch/<quest>/board/` from photographs kept in `scratch/<quest>/photos/` under the photograph rule of `docs/creatures.md`, choose one pair photograph for each view of the judge sheet into `scratch/<quest>/pairs/`, rule the proportions and the other numbers off the photographs, and close every gap by a measurement, a source read in full or a best guess recorded as one. Draw nothing of ours. A study ends by going straight on to the card.

## The card

Write `notes/skin/<part>-card.md` in the shape `docs/quests.md` gives, from the rule sheet and the playbook. Look at the reference board yourself first: a board that does not show the thing plainly at the judge sheet's views is mended before the card is offered.

**Then stop for the user's word. This is the one stop before the review.** Give the user the card's path, the board's path and nothing else to judge. Do not draw the model as it stands and do not show it: at the start of a part it is wrong, and it is not what is being approved. Mark the row in `docs/creatures.md` as `card`.

## Setting up, on the user's go

1. **The judge script.** One script in `scratch/<quest>/` that draws the card's judge sheet for a named round into `scratch/<quest>/out/`, the same way every time: every view of the card, each with its pair photograph beside it at the same crop and size, as one picture. It takes no list of views. It prints the proportions read on the model beside their ranges, and the picture's path.
2. **The measure file**, where the work is a surface: `scratch/<quest>/<quest>.measure.toml`, naming the surface, what lies under it and what it meets, the judge sheet's views as `from`, and every setting the card must hold in.
3. **The standing check**, run once and kept: `just skin` for the skin.
4. **The readings' head**: a pointer to the card, how the judge sheet is drawn, and the tools.

## The proof

Follow `docs/quests.md`, "Whole before detail" and "The proof". Build the card's block-in, the whole part in its few large forms with no detail, at the proportions ruled on the photographs. Each try is a round and is given the cold look. **The proof passes on the cold look's "yes" and the proportions in range, and never on your own look.** If a diagnosis shows the construction cannot make the block-in, take it out and try one other. If two have failed, stop: return to the user with the diagnosis of each and a changed card, and no picture to approve.

## The cold look

Once a round, after the sheet is drawn and you have read it yourself, start one fresh agent with this prompt and nothing added:

> Read the picture at `<the judge sheet's path>`. It is a sheet of pairs: in each pair, one picture is a flat-toned 3D model of `<the part>` built on a bare skull, and the other is a photograph of a real one from the same view. The parts around the `<part>` may not be built yet; judge only the `<part>`. Shown cold, with no caption, does the model's `<part>` look like a naturalistic `<part>`? Answer "yes" or "no" on the first line. Then list what is wrong with the model's `<part>`, the most basic thing first, naming the view each is seen in. Do not be kind.

Never tell it the round, the history, a number, the acceptance list, what changed, or what you think. Copy its answer into the round's entry as given. Do not argue with it. While its answer is "no", claim no item of the acceptance list, and keep a round only if the first fault it named got smaller or went.

## A round

Follow `docs/quests.md`, "A round", in this order every time:

1. Say the round's one idea in a sentence, with the line of the card's construction it carries out and its stage (block-in, forms within, openings and joins, cleanliness), and name it: `c1`, `c2`, and so on, by a letter of the quest's own. Do not run an idea that fits no line of the card, and do not run a later stage's round while the cold look still names an earlier stage's fault.
2. Make the change. Keep the round's files under its name, and never overwrite an earlier round's.
3. Read the proportions on the model and set them beside their ranges. Run the measure file, where the quest has one. Set its table beside the last kept round's. A fault it did not have is mended or the round is taken out before anything is drawn. Sweep a number with `--sweep` before choosing the value to draw.
4. Draw the judge sheet, whole. Never a chosen few views, and never a crop for a verdict.
5. **Read the whole sheet with the Read tool and look at it before anything else,** each view beside its photograph. Ask first whether anything is wrong in the most basic way, and mend that before going on. Then take the cold look.
6. Give the verdict by the cold look's answer: *kept*, or *failed, taken out*. "Better than the last round" is not a verdict. Take a failed round's change out.
7. Write the round's entry in the readings: the idea and its line of the card, the cold look's answer as given, the proportions, the verdict, and the acceptance items it moved.
8. Go on to the next round.

**Never stop between rounds.** Not to report, not to show a picture, not to ask whether to go on, not to list what is still wrong. A question that is not truly the user's takes the card's default, or is looked up or measured, or takes the more naturalistic and more flexible answer; write one line under "Parked" in the readings and go on. Reopen an earlier result by `docs/quests.md`, "Earlier results stay open", without asking.

**Two failed guesses at one fault, and the next round is a diagnosis.**

**The ground check** (`docs/quests.md`). The moment you are about to bend, swap or drop an idea because the engine cannot express it or an earlier part is in the way, stop that round. Show the gap on a small member, apart from the part. Then: mend a small engine gap in the tree; reopen an earlier result; or, where it is a capability or a recasting too large for the quest, return to the user with the showing, the proposal, its cost and a drafted brief. Never write a workaround, and never park one. Ask the same question in every diagnosis, and when the cold look names one fault three rounds running.

**Count the rounds that move nothing.** Thirty in a row that move no item of the acceptance list, with the diagnoses run, is the means exhausted: stop and say so plainly, with what was learned.

**Keep the context small.** The card and the readings are the quest's memory. Crop and shrink pictures to what is being judged and keep command output short. When the conversation is compacted, read the card and the readings again and go on; do not stop to hand over.

## The gate

When the cold look says "yes" and names no fault, and your own look says every item of the acceptance list is met:

1. Run the measure table and the standing check, and read each numbered item of the list on the drawn surface.
2. Start one fresh agent as the blind critic. Its prompt holds only: what the picture is meant to be, in the card's goal sentence; the judge sheet's path; the reference board's path; the acceptance list, verbatim; and the instruction to read both pictures, to list everything wrong with the judge sheet as a stranger would see it, beginning with whether it reads as the thing at all, and to say met or not met for each item. Give it none of the readings, none of the rounds and no opinion of yours.
3. Write its verdict into the readings. Any fault it names sends the quest back to rounds, until a round removes it or a diagnosis shows it is not in the picture. Run the critic again, fresh, on the next candidate.

## The review

Only after the gate passes. The hand-over is `docs/quests.md`, "What is handed to the user": the first sentence says the gate passed; the judge sheet and the board by path; the acceptance list, every item met; the parked questions with the defaults taken. Mark the row `review`.

On the user's faults: add each to the card's acceptance list in the same turn and go back to rounds.

## The close

On the user's "approved", and not before, do everything `docs/quests.md`, "The close", lists, without being asked: clean up, write the tests, add the surface to the standing gate, bring the documents to the code, run `./check-tests` and `./check-looks`, update the step's row and the playbook in `docs/creatures.md`, delete the quest's photographs, draft the next part's card where its study is done, and say which files changed. The commit is the user's.

---
name: part
description: Run one step of the chain a part of a creature is made by (parts/README.md) — Gather, Look, Measure, Visualize, Design, Block, Refine, Vary, Close — for a named part such as nose, eye or mouth, or say where every part stands. Reach for it, and not for the quest skill, when asked to work on, continue, start or check a part of a creature that has a baton in parts/ or that a map there names, or to take the user's approval or faults at one of a part's stops. Never open an arc or a quest for such work.
---

## What this is

A part of a creature is made by nine steps joined by one file, its baton, `parts/<part>.md`. The chain is held by commands, `just parts …` (`parts/tools.md`, "The commands"): they say what to do next, and they refuse what the chain forbids. This skill finds the step and runs that one step. It adds no rule of its own, and neither do you: where a command refuses, do what its message says, and never work round it.

## Read the arguments

**No argument.** For every `parts/*.map.md`, the region, its state (`just parts state <region>.map`) and its parts in order; then every other baton; each with `just parts state <part>`. For a state that ends "for the user", the path of what waits. Last, who holds the model file (`scratch/building.txt`). Run nothing.

**A region and `map`**, or a region's name alone: `parts/steps/map.md`, as it says, to its stop. The map is the subject `<region>.map`: `just parts next <region>.map` and `just parts state <region>.map pass`. A region's name alone runs the next step of its first part that is not done and not waiting on the user, or the skeleton look or the whole look where one is due.

**A part's name alone** (`/part nose`). Run `just parts next <part>` and do what it says.
- No baton, and a map names the part or it sits on something built: the step is Gather, which starts the baton.
- No baton, no map and nothing to sit on: run nothing; say it wants `/part <region> map`.
- Waiting on the user: run nothing; say what waits, by path, that `just parts show <part>` prints it for them, and that the answer is `/part <part> approved` or `/part <part> faults: …`.

**A part and `raw: <words>`, `approved` or `faults: …`,** or a region's `map approved` or `map faults: …`. This is the user's word, and their prompt's hook has already recorded it in the ledger and moved the state; the context says so, or the prompt was refused and they saw why. Never record it yourself: the session's commands for it refuse. Then:
- `raw`: go on with the step, steering by what they said; `just parts next <part>` prints their words back.
- `approved`: write the date in the step's section. Run nothing more; say the next command is `/part <part>`.
- `faults`: write the faults in the user's words into the step's section, and carry the step out again to its stop.

**A part and `<step>: <why>`.** `just parts state <part> back <step> "<why, in the user's words>"`, then run that step.

## Run the step

1. Read the step's page, `parts/steps/<step>.md`, whole: it is one screen. Read what it names under "You read", and of the baton only that. If the baton's charter differs from `parts/TEMPLATE.md`'s, replace it.
2. Say the step's first line, as its page gives it.
3. **Loop:** `just parts next <part>`; do the one thing it says; again. Where it says STOP, stop.
4. **After a compaction, before anything else:** `just parts next <part>` and the step's page again. Never go on from memory of where you were.
5. **End with the gate:** `just parts state <part> pass`. If it refuses, the step is not finished: mend what it names, or send the baton back with `just parts state <part> back <step> "<why>"`. Never report a step as done that its gate refused, and never edit the state line yourself.
6. One step a session. Say which files changed, the state, and the next command. The commit is the user's.

A baton older than the template catches up as `parts/README.md`, "The baton", says: each earlier step adds only the tables it lacks and passes its gate in turn.

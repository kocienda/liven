---
name: part
description: Run one step of the chain a part of a creature is made by (parts/README.md) — Gather, Look, Measure, Visualize, Design, Block, Refine, Vary, Close — for a named part such as nose, eye or mouth, or say where every part stands. Reach for it, and not for the quest skill, when asked to work on, continue, start or check a part of a creature that has a baton in parts/ or that a map there names, or to take the user's approval or faults at one of a part's stops. Never open an arc or a quest for such work.
argument-hint: "[part or region] [map | approved | faults: … | <step>: <why it goes back>]"
---

## What this is

A part of a creature is made by a chain of nine steps, each one session with one question, joined by one file, the part's baton, `parts/<part>.md`. A region with nothing built starts with a map, `parts/<region>.map.md`, which lists its parts inside out. The rules are `parts/README.md`. This skill only finds the step to run and runs that one step. It adds no rule of its own.

## Read the arguments

**No argument.** For every `parts/*.map.md`, print the region, its state, and under it its parts in the map's order, each with its baton's "State" line or "not started". Then every other baton (`parts/*.md` but `README.md`, `TEMPLATE.md`, `MAP-TEMPLATE.md` and `tools.md`) the same way. For a state that ends "for the user", the path of what waits for their look (the map, the folio's picture, the baton's section 5, a sheet). Last, who holds the model file, if `scratch/building.txt` exists. Run nothing.

**A region and `map`** (`/part upper-body map`). Carry out `parts/steps/map.md` for the region, to its stop.

**A region's name alone** (a name with a `parts/<name>.map.md`). Read the map and its parts' batons, and take the first that applies:
- The map's state ends "for the user": run nothing; say what waits, by path.
- Every bone part has passed Block and the map has no approved skeleton look: carry out the skeleton look of `parts/steps/map.md`, "After approval", to its stop for the user.
- Every part has passed Vary and the map has no approved whole look: carry out the whole look, to its stop.
- Otherwise: list the parts in order with their states, and run the next step of the first part that is not done and not waiting on the user, exactly as `/part <that part>` would. Say which part and step were chosen before any work.

**A region and `approved` or `faults: …`.** As for a part, at the map's own stops: the map, the skeleton look, the whole look.

**A part's name alone** (`/part nose`). Read `parts/<part>.md`.
- No such file, and a map names the part or it sits on something built: the step is Gather, which starts the baton.
- No such file, no map names it, and it has nothing built to sit on: run nothing. Say it wants a map first, and give the command, `/part <region> map`.
- State is a step's name: that is the step.
- State is `<step>, for the user`: run nothing. Say what waits for the user's look, by path, and that the answer is `/part <part> approved` or `/part <part> faults: …`.
- State is `done`: say so.

**A part and `approved`.** Only where the state is `<step>, for the user`. Do what that step's page says under "Stop, for the user" for an approval: write the date in the step's section and set the state to the next step. Run nothing more; say the next command is `/part <part>`.

**A part and `faults: …`.** Only where the state is `<step>, for the user`. Write the faults, in the user's words, into the step's section, and carry that step out again from its page, to its stop.

**A part and `<step>: <why>`.** The user is sending the baton back. Write one dated line under "Sent back": from the state's step to the named one, and why, in the user's words. Set the state to the named step and run it.

## Before the step runs

1. Read `parts/README.md`, "The method" and "The baton", then `parts/steps/<step>.md` and the sections of `parts/tools.md` it names, then of the baton only what the step's page names under "You read": its head, those sections and "Sent back". Do not read the baton whole.
2. **The charter.** If the baton's charter paragraph differs from `parts/TEMPLATE.md`'s, replace it with the template's.
3. **Catching up.** Set the sections before this step beside the template, by their bold table titles and header rows alone (`grep -n '^\*\*\|^| ' parts/<part>.md`). Where the template has a table a filled section lacks, do not run the step asked for: write one line under "Sent back" ("catching up with the template: <the tables missing>"), set the state to the earliest step that fills one, and run that step instead. A step run on a section already filled adds only what the template has and the section lacks, redoes nothing that is there, and sets the state to the step after it. **A catch-up runs through in this one session:** go on to each next step that has something to add, the same way, until the state is back at the step first asked for. Then stop without running it, and say the next command.
4. Say the step's first line, as its page gives it, before any work.

## Run the step

Carry out the step's page, in its order, to its "Stop", and no further. One step a session: never go on into the next step, whatever the state then says; a catch-up, above, is the one exception. End by saying which files changed, the baton's new state, and the next command to type.

The commit is the user's.

# Parts

How a part of a creature is made: a chain of nine small steps, and one file, the part's **baton**, that carries what each step learned to the next. Agreed with the user on 2026-12-15. It is being tried on the nose. Until it has carried the nose through Block, `docs/creatures.md`, `docs/quests.md` and the quest skill stand beside it unchanged; a part that has a baton is worked by this chain and not by a quest.

## The baton

`parts/<part>.md`, written to `parts/TEMPLATE.md`. Two pages at most. The charter at its head, then one section a step in a fixed form.

- **It is all a step must read**, with its own page, `parts/tools.md` and the batons of the parts beneath this one. Studies, readings and scratch folders are appendices the baton points to. No step depends on anyone having read them.
- **A step distills.** It turns what it learned into its section, short enough to read in a minute, and puts the rest in an appendix.
- **A step does not start** while the section before it is empty or its check is not met, and it does not run on into the next step. The baton's "State" line says which step is next: a step's name, `<step>, for the user` while the user's word is waited on, or `done`.
- **Any step may send the baton back** to an earlier step, with one line under "Sent back" saying why: the folio cannot be built as drawn, the engine lacks something, an earlier part is in the way.
- **One baton holds the person and the creatures.** A dog's nose is the nose's model at other settings, so it rides in the nose's baton from the first step: photographs in Gather, a row in Look and in Measure, a panel of the folio, a line of the design. The person leads through Block and Refine; each creature is set in Vary, on its own skull and frame, and waits there on any that is not built.

## The chain

| # | Step | Its one question | Writes | Checked by |
|---|---|---|---|---|
| 1 | Gather | What do we have to work from? | The photographs, by view, end of the range and creature, with their sources; what the part is made of, looked up; the list of everything already on record | Every row has photographs to choose from; every fact has its source |
| 2 | Look | What is the real thing, seen plainly? | The reference set, one photograph chosen a row, and the large forms named in plain words | Every row has its photograph; each form can be pointed to in two |
| 3 | Measure | What numbers say its shape? | Ten proportions at most with their ranges, at least one a view | Each read on three photographs or more, or its row sent back to Gather |
| 4 | Visualize | What exactly are we aiming to make? | The aim folio, `notebooks/<part>/` | A cold look, then **the user** |
| 5 | Design | How is it made with our engine, on what is already built? | What failed before; the construction, large form first; each engine capability it leans on, tried on a small member; anything earlier that must change | Each thing leaned on shown working, then **the user** |
| 6 | Block | Does the whole read as the thing? | The whole part in large forms and nothing finer, on one sheet, a row a view: the model, the folio, the photograph | Proportions in range and a cold look, then **the user** |
| 7 | Refine | What is the next fault a stranger would see? | One fault removed a pass, forms before openings and edges before cleanliness | The numbers and a cold look each pass |
| 8 | Vary | Does it hold across its range, moving, on each creature? | The measures, their limits, the rig, and each creature set by its measures | A cold look on the range sheet, then **the user** |
| 9 | Close | What did this teach? | Tests, the standing gate, and one lesson placed in the step it belongs to | The tests pass |

The user is asked at four places: the folio, the design, the block-in and the finished part.

**A cold look** is a fresh agent shown only the picture and asked whether it reads as the real thing, yes or no, and what is wrong. How one is run is in `parts/tools.md`. No sheet a cold look refused is shown to the user.

## The aim folio

A flat drawing in the notebooks' manner (`docs/folios.md`) of what the part is to be once modeled, parameterized and rigged, made from the photographs and to Measure's numbers, never from the model as it stands. One sheet where every window still reads, else two. The same windows for every part:

- **The views:** front, three-quarter, profile and from below, drawn to Measure's proportions, the large forms outlined and named.
- **The sections:** a few cuts through it, where a view cannot show what the surface does.
- **The range:** the ends of two or three main measures, drawn small.
- **The creatures:** each drawn small beside the person, with the measures that take one to the other marked.
- **The motion:** what moves, and about what.
- **The seat:** how it meets its neighbors, and what is under it.
- **The measures:** each named measure with an arrow on the drawing showing what it changes.

## The steps' instructions

One screen each, with `parts/tools.md`, the facts they share: where things go, the model, how it is drawn and measured, how a cold look is run, photographs and the web. To run a step: "Read `parts/steps/<step>.md` and carry it out for the part `<part>`." A lesson learned is placed in the instruction of the step that uses it; each instruction has a size limit, so adding one means merging or removing another.

| Step | Instruction |
|---|---|
| The baton's template | `parts/TEMPLATE.md` |
| What the steps share | `parts/tools.md` |
| Gather | `parts/steps/gather.md` |
| Look | `parts/steps/look.md` |
| Measure | `parts/steps/measure.md` |
| Visualize | `parts/steps/visualize.md` |
| Design | `parts/steps/design.md` |
| Block | `parts/steps/block.md` |
| Refine | `parts/steps/refine.md` |
| Vary | `parts/steps/vary.md` |
| Close | `parts/steps/close.md` |

Where a part stands is said in one place only, the "State" line of its baton.

# Parts

How a part of a creature is made. This is the one page to work from: what the method is, the steps, the command for each, and where you are asked. Agreed with the user on 2026-12-15, inside-out added on 2026-12-16. It is being tried on the nose. Until it has carried the nose through Block, `docs/creatures.md` and `docs/quests.md` stand beside it; a part that has a baton here, or that a map here names, is worked by this chain and never by a quest, and `CLAUDE.md` and the quest skill both say so.

## The commands

| To | Type |
|---|---|
| see where every part stands | `/part` |
| run the next step of a part | `/part nose` |
| start a part that has no baton | `/part mouth` |
| start a whole new region | `/part upper-body map` |
| see a region's parts in order, and run its next one | `/part upper-body` |
| answer where a step stopped for you | `/part nose approved`, or `/part nose faults: <what is wrong>` |
| answer a region's map or one of its looks | `/part upper-body map approved`, or `/part upper-body map faults: <what is wrong>` |
| give your raw look at a first form | `/part nose raw: <what you see>` |
| send a part back to an earlier step | `/part nose gather: <what is missing>` |

One command runs one step, in a session of its own, and stops; the one exception is a baton catching up with the template, below. The step that runs is the one the baton's "State" line names; you never have to say which. Without the skill, the same thing is: "Read `parts/steps/<step>.md` and carry it out for the part `<part>`."

## The method, in four sentences

1. **One model a component.** A person, a dog and a named individual are each a setting of it, so one baton holds the person and the creatures.
2. **Inside out.** A part is a stack: bone, then cartilage and muscle, then skin. Skin is never laid over a piece that is not there, and a fault is mended in the layer it starts in.
3. **Muscles move it.** Each motion has one mover: a muscle with a fixed end, pulling on a part that turns or slides and carries its skin with it. A form that will move is built as a part of its own from the start.
4. **A caricature, not an anatomy.** An inner piece is there only if it makes a form seen on the surface or drives a motion: the least that looks and moves as the real thing does. The one test of every step: shown cold, with no caption, does the picture look like the real thing?

## Held by commands

The chain failed three times as pages: a rule written as a sentence was read once, lost at the next compaction, and checked by the one who broke it. So a rule that matters is a command that fails (`parts/tools.md`, "The commands"; `Tools/parts/`):

- **`just parts next <part>`** says the one next thing to do, from what is on disk. A step starts with it and returns to it, and a step's page is one screen: its question, what it reads and writes, its ladder, its gate.
- **`just parts state <part> pass`** is each step's gate. The state moves only through it.
- **`just parts check <part>`** holds a maquette to the contours that were traced, and **`just parts look <part>`** runs the looks itself: a fresh agent it starts, the words given whole, the answer it records, the user's raw look first and no third mend of one construction. **`just parts sheet`** draws every picture a looker or you are shown, and **`just parts pass`** keeps or drops a building step's pass by the paired look it runs.
- **Your word is yours.** `approved`, `faults` and your raw look are recorded only from your own `/part` prompt, by a hook; the session cannot type them.
- **One ledger a subject,** `parts/<part>.ledger`, tracked beside the baton: every move, check, look, pass and word, written by the tool alone. The baton's state line is a copy of its last move; a hook refuses a hand edit of the ledger, and every command refuses while the state line disagrees with it.

A gate holds what has been shown to need holding. Where a page still says "not yet held by a command", that is a debt, paid at Close by the part that shows what the check is.

## A new region starts with a map

A region with nothing built (the upper body, an arm, a wing) is not a part: it has no skeleton to sit on and is too much for one baton. It starts with **Map** (`parts/steps/map.md`), run once, which writes `parts/<region>.map.md`. The map is a subject of its own, `<region>.map`, with its own ledger and three stops, Map, Skeleton look and Whole look, moved by `just parts state <region>.map pass` and your word:

- **The parts, inside out, in the order they are made:** the bones first, each a part of its own, then the muscles and cartilages, then the skin. Twelve at most. This is where the caricature is decided for the region: a structure that makes no form a stranger sees and drives no motion is left out here, once.
- **Each part's charge,** its row: what it sits on, the forms it must give, the joints and motions it owns, what is on record. A part's Gather starts from its charge.
- **The joints and the motions,** each with one owner, so that a motion crossing several parts is designed once.

You approve the map before any part starts. Each part then runs the nine steps by `/part <part>`. The region is looked at whole twice, and you are asked both times: the **skeleton look**, when every bone part is blocked in, before any muscle is; and the **whole look**, at rest and in motion, when every part is finished. The head was built before maps and has none.

## The chain

| # | Step | Its one question | What it adds to the baton | Inside out, at this step | Its gate holds |
|---|---|---|---|---|---|
| 1 | Gather | What do we have to work from? | Photographs by view, end of the range, motion and creature; everything already on record | **The layers**, looked up: what each makes on the surface. **The movers**: each motion, its muscle, from where to what, what the surface does | Each folder of photographs section 1 names holds one |
| 2 | Look | What is the real thing, seen plainly? | One photograph chosen a row; the large forms in plain words | Each form names the layer that makes it; each motion is looked at, rest beside full | A chosen photograph for each view the spec declares |
| 3 | Measure | What numbers say its shape? | Ten proportions at most, with ranges; each view's contours, traced as points | How far each motion goes | A traced contour for each view |
| 4 | Visualize | What exactly are we aiming to make? | A maquette, a sketch in depth generated from Measure's contours, and the aim folio that shows it, `notebooks/<part>/` | A layers window, bone to skin, and each mover driving the maquette, drawn as an arrow | `just parts check`, **your raw look**, a cold look with a list that says yes to every statement, then **you** |
| 5 | Design | How is it made with our engine, on what is built? | What failed before; the construction; what it leans on, tried small | **The stack**, one row a piece with why it is there; the construction in the stack's order; **the movers** table: muscle, what it carries, its param | A trial member under `small/`, then **you** |
| 6 | Block | Does the whole read as the thing? | The large forms and nothing finer, on one sheet beside the folio and the photographs | Inner pieces first, then skin over them; every part that will move is its own part, at rest; a second picture with the skin off | **Your raw look**, a pass kept by its paired look and the model changed, then **you** |
| 7 | Refine | What is the next fault a stranger would see? | One fault removed a pass | The fault is traced to its layer and mended there; the numbers hold with each mover at full | A pass kept by its paired look, and the captionless look of the last kept pass reading it as real |
| 8 | Vary | Does it hold across its range, moving, on each creature? | The measures and limits; each creature set by measures | Each motion driven by its mover alone, judged beside photographs of the real motion | A pass kept by its paired look, and the captionless look of the last kept pass reading it as real, then **you** |
| 9 | Close | What did this teach? | Tests, the standing gate, one lesson placed in a step's page | The gate holds each mover at full; shared muscles are handed to the neighbors | A test or measure file named for the standing gate; `./check-tests`, `./check-looks` and `just skin` pass; then **you** |

**You are asked at five places a part:** the maquette and its folio (4), the design (5), the block-in (6), the finished part (8) and the close (9), where the audit at your word lists what changed in the tool and its gate scripts since Close began; **and three a region:** the map, the skeleton look and the whole look. At Visualize and Vary the step's gate passes to you only on a last look that says yes. **And you are shown the first form raw, twice:** the maquette's first stills (4) and the first skin sheet (6), before any other look, with what the worker sees wrong, for a steer and not for approval.

**A cold look** is a fresh agent shown only the picture and asked whether it reads as the real thing, yes or no, and what is wrong. A pass is kept or taken out by **a paired look**: a fresh agent shown the sheet before and the sheet after, unlabeled and in random order, and asked which is closer to the photograph, and where it picks the sheet after, a second fresh agent shown the two changed over, the pass kept only where both pick it. Last, **a captionless look**, the charter's own test: the model's picture alone, and "what is this?"; Refine and Vary end on one that reads the model as real. How each is run is in `parts/tools.md`.

**One building step at a time.** Block, Refine, Vary and Close change the model's file and undo a pass by putting the whole file back, so only one of them runs on a model file at once (`scratch/building.txt`). The five steps before them change no model file and run beside anything.

## The baton

`parts/<part>.md`, written to `parts/TEMPLATE.md`. The charter at its head, then one section a step in a fixed form, each section one screen at most.

- **It is all a step must read**, with its own page, `parts/tools.md` and the batons of the parts beneath this one; and a step reads only its head, the sections its page names and "Sent back", never the whole. Only Close reads it whole. Studies, readings and scratch folders are appendices the baton points to.
- **A step distills.** It turns what it learned into its section, short enough to read in a minute, and puts the rest in an appendix.
- **A step does not start** while the section before it is empty or its check is not met, and it does not run on into the next step. The "State" line says which step is next: a step's name, `<step>, for the user` while your word is waited on, or `done`. It is a copy of the last move in the part's ledger, `parts/<part>.ledger`, moved only by `just parts state`, which runs the step's gate, and by your word; a hand edit of it is caught by the ledger, since every command refuses while the two disagree, and a hook refuses an edit of the ledger.
- **Any step may send the baton back** to an earlier step, with one line under "Sent back" saying why.
- **A baton older than the template catches up.** Where the template has a table an earlier section lacks (the layers, the movers, the motions), the baton goes back to the earliest step that fills one, and each step from there adds only what is missing, redoing nothing, and passes the state on in order. A catch-up is the one thing that runs several steps in one session: it goes on through each step that has something to add and stops when the state is back where it was, without running that step.
- **One baton holds the person and the creatures.** A dog's nose is the nose's model at other settings, so it rides in the nose's baton from the first step. The person leads through Block and Refine; each creature is set in Vary, on its own skull and frame, and waits there on any that is not built.
- **Parts sit on parts.** A muscle that moves two parts is one piece, in the part that sits lower; the part above names it under "Sits on" and leans on it.

## The aim folio

The aim is a quick look you can say yes or no to before anything is designed. It is a **maquette**: a rough model of the part in depth, made in Visualize from Measure's contours and numbers, its measures params under the model's own names. One object seen through four cameras, so its views agree; the range, the motions and the creatures are settings of it. It is not the model, is never drawn from the part as the model has it, and is thrown away when the part is built (`parts/tools.md`, "The maquette").

The folio (`docs/folios.md`) shows it. One sheet where every window still reads, else two. The same windows for every part:

- **The views:** the maquette from the front, three-quarter, profile and below, the large forms named.
- **The range and the creatures:** the maquette at the ends of its main measures and at each creature's.
- **The motion:** the maquette at rest and with each mover at full, the mover an arrow from its fixed end to what it pulls.
- **The layers, the sections, the seat and the measures:** flat diagrams over a still: the part built up inside out, only the pieces we mean to build; a few cuts; how it meets its neighbors; each named measure with an arrow showing what it changes. These are held to being correct, not to looking real.

The views are judged beside the photographs, against a short list of yes-or-no statements, two views first and then all four.

## The pages

| Page | What it is |
|---|---|
| `parts/TEMPLATE.md` | The baton's form |
| `parts/MAP-TEMPLATE.md`, `parts/steps/map.md` | A region's map, and the step that writes it and keeps it |
| `parts/tools.md` | What the steps share: where things go, the model and its layers, drawing, the commands, the maquette's files, measuring, the cold, paired and captionless looks, and fetching photographs with `collage` |
| `Tools/parts/` | The commands, `just parts …`, and their tests, `just test-parts` |
| `parts/steps/gather.md` … `close.md` | One screen a step: its question, what it reads and writes, what to do in order, its check, where it stops |
| `.claude/skills/part/SKILL.md` | The `/part` command |

A lesson learned becomes a command in `Tools/parts` where it can be one; only what no command can hold is placed in the page of the step that uses it, and each page is one screen, so adding a line means merging or removing another.

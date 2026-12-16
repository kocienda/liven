# Quests

A quest is how work is done here when its result is judged by looking: a part of a face, a surface, a manner, a move. Nobody knows in advance what will make such a thing look right, so it cannot be written as steps and walked. It is found by trying one thing at a time on the real subject, looking at each try, and keeping what works. These are the rules every quest keeps, whether it is run by hand or by the `/quest` skill (`.claude/skills/quest/`), which is the procedure built on them.

A quest is not an arc, and is not run on one. An arc suits work whose answer is known and only the building is left. A quest's answer is not known until it is drawn, and steps written before then are guesses that get ticked off in place of the goal. Where a quest's result needs engine work, tests or documents, those come at its end, written from what worked.

**What a quest is for.** The work is sculpture: a model is shaped a step at a time, by math and procedure within what the engine can do, until it looks real. Every rule below serves that one end, and one question measures every step: shown cold, with no caption, does it look like the real thing? A step that makes a number better and leaves that answer "no" has not moved the work.

For the work on creatures, `docs/creatures.md` holds the charter every quest serves, the agreement between the user and the worker, and the playbook a card is written from. This file is the mechanics.

## The seven steps

1. **Study.** The stock of what is already on record first, then research and photographs for the gaps it names, drawing nothing.
2. **Card.** One page the user approves.
3. **Proof.** The whole part, blocked in, passing the cold look.
4. **Rounds.** One idea each, unattended, whole before detail, each given the cold look.
5. **Gate.** Numbers, then a blind critic.
6. **Review.** The user's look at a sheet that passed.
7. **Close.** Cleanup, tests, documents.

The user is asked for something at steps 2 and 6, and nowhere else.

## The study

A quest starts from knowing what the thing is. The study looks it up and looks at it, in the session where it can be seen, never by background agents.

**The stock comes first, and nothing is fetched before it.** By the time a part is built, most of what its study needs is usually on record already: earlier studies, measures ruled off photographs, the photographs themselves, folios, the readings of the parts under it. A session that does not read them does the work again, worse, and builds on less than the project knows. So before any search, any fetch and any new measurement:

1. **Find everything on record for the part.** Every note whose name starts with the part's (`ls notes/skin/<part>*`), read whole and not by its headings; the part's folios (`notebooks/<part>/`); every scratch folder whose name starts with the part's (`ls -d scratch/<part>*`), with the photographs, manifests, boards and tools in each; the readings of every part this one sits on; and the part's rows in `docs/creatures.md`.
2. **Write the stock into the readings**, under "On record": one row for each thing the study owes (each section of the rule sheet, the board, a pair photograph for each view, each proportion, each number), saying where it is already met, by file and section or by folder, or that it is a gap.
3. **Only a gap named in that table is researched, fetched or measured**, and the table's row is changed when it is closed. A photograph is fetched only for a view or a kind that the photographs on hand were looked at and found not to show. A measure already ruled is carried under its name and never taken again.

A study, a card or a hand-over that says something is "missing" or "owed" says so from the stock, never from memory. The list below is what a study owes in the end; the stock says how much of it is new work.

- **The rule sheet.** What the part is and where it ends, what it anchors to, its forms, its creases and lines, its measures with their ranges, what it does on each creature, how each measure is read off a photograph, and how what is under it moves it. For a part of the skin, the template is `notes/skin/README.md`.
- **The reference board.** Exemplary photographs of real subjects, at the views the judge sheet will use, tiled into one picture in `scratch/<quest>/board/`. A plain example of the thing, and the ends of its range. By the photograph rule of `docs/creatures.md`: any photograph may be fetched to measure and is deleted at the close, and a site whose terms bar that is not used.
- **The pair photographs.** For each view of the judge sheet, one photograph of a plain example at that view, cropped to the part and kept in `scratch/<quest>/pairs/`. The judge script sets each beside the model's own view. A view with no photograph is not a view of the judge sheet.
- **The proportions.** A handful of ratios that say the part's whole shape, ruled on several photographs with the range they span: its width against a neighbor's, its length against its width, how far it stands out, how much of an opening shows from each view. They become the first numbered items of the card's acceptance list, and they are read on the model the same way before each look.
- **The numbers.** The other distances ruled on the photographs, which become items of the card's acceptance list.
- **Its gaps, closed.** What the study did not find is closed by a measurement, a source read in full, or a best guess recorded as one.

A study draws nothing of ours, so the study of a later part may run in a second session while an earlier part is built.

## The card

One page, `<part>-card.md` beside the part's rule sheet, in this shape:

1. **The goal.** One sentence, in the words of the person who will look at the picture, saying what it shows when the work is right.
2. **The charter's four questions** (`docs/creatures.md`), each answered in a line for this part.
3. **The reference board**, by path, with what each row of it shows.
4. **The construction.** How the thing is made, from the playbook, and what is ruled out, as numbered lines a round can name. First among them the block-in: the few large forms the whole part is made of, which the proof is run on. Last, what it leans on: each engine capability and each earlier result the construction needs, each tried on a small member before the card is offered ("The ground check").
5. **The judge sheet.** Which subject, which views, at what size, and the pair photograph beside each view.
6. **The acceptance list.** Numbered, each item either met or not. Item 1 is always the cold look: shown cold, it reads as the real thing. Then what a stranger would check by looking ("two open nostrils seen from below"), then the proportions, then the other numbers, then what must not move. The list is the whole of "done": nothing outside it is owed, and nothing in it may be missed.
7. **Defaults.** The questions that can be foreseen, each with the answer that will be taken without asking.
8. **Out of scope**, and which later step holds each thing.

The user approves the card by reading it and looking at the reference board. The model as it stands is not shown for approval: at the start of a part it is always wrong, and a wrong picture offered for a decision reads as a request to pass it. A second goal is a second card.

A decision that changes the card is written into the card in the same turn. The card and the readings are what a later session reads; the prompt for it is `/quest <part>` and nothing more.

## The judge sheet

A quest has one judge sheet: fixed views of the real subject, drawn the same way in every round by one script, so any round can be set beside any other.

- **The real subject.** The skull, the cast member, the movie the work is for. A stand-in shape that is easier to draw is never the judge. It may be drawn beside the judge sheet to isolate a fault, and it proves nothing by passing.
- **Each view beside its photograph.** The script lays every view of the model next to the pair photograph of the real thing at the same view, the same crop and the same size, so the model is never looked at alone. What else it is compared with, skin beside the bare bone or the new manner beside the old, is a further row.
- **Whole.** A verdict is given on the whole sheet, read whole. A crop or a single view may be drawn to find a fault; it never passes a round.
- **Large enough to judge**, and from every view the goal names.
- **Fixed.** A change to the judge sheet is said in the readings with its reason, and the rounds before it are no longer compared with the rounds after.

## The table before the sheet

Where the work is a surface, a quest also has a measure file: `<quest>.measure.toml` beside its judge script, naming the surface, what lies under it, what it meets, the judge sheet's views as `from`, and the settings it must hold in, the same every round as the judge sheet is. `liven measure` runs it in seconds and paints nothing ("A member's surfaces as numbers" in `docs/liven.md`). Each round's table is run before its sheet is drawn, and a round whose table shows a fault the last kept round's did not (a crossing, a sharper fold, a place through the bone, a new island) is not drawn: the table says where, and the round is mended or taken out. A table with nothing new earns the drawing; it never passes a round. A number is swept with `--sweep` before a value is chosen to draw.

## The cold look

The question that decides a round is absolute, never relative: **shown cold, with no caption, is this a naturalistic example of the real thing? Yes or no, and what is wrong with it.** "Better than the last round" is not a verdict. On a wrong shape nearly every round is better than the last, and twenty-three rounds of the nose's skin were kept that way on a muzzle (2026-12-15).

The worker cannot ask this of its own work in the middle of the work: it carries every earlier round and the belief that it is getting somewhere. So the cold look is taken by a fresh agent, once a round, after the sheet is drawn:

- **It is given** the whole judge sheet, by path, and three sentences: how the pictures are drawn (flat tones, a model on a bare skull, a photograph beside each view), which part is under judgment, and that the parts around it may not be built yet.
- **It is asked** the question above, about the model and not the photographs, and then to list what is wrong, the most basic thing first, with the view each is seen in.
- **It is given nothing else**: no round's name, no history, no numbers, no acceptance list, no word of what changed or what the worker thinks.

Its answer is copied into the round's entry as it was given. The worker does not argue with it, weigh it or explain it away. A fault it names is real until a round removes it or a diagnosis shows it is not in the picture.

**While the answer is "no", no item of the acceptance list is met**, whatever the picture seems to show of it, and a round is kept only if the cold look's first fault got smaller or went. After a "yes", a round that brings back a "no" has failed and is taken out.

## Whole before detail

A part is sculpted as anything is: the large forms first, at their true proportions, then the forms within them, then the surface. A detail laid on a wrong whole is lost work, and it hides the wrong whole behind something that looks finished.

1. **The block-in.** The few large forms of the whole part, plain, with no detail, at the proportions ruled on the photographs.
2. **The forms within.** Each lobe, hollow and ridge, one a round, the largest first.
3. **Openings, edges and joins.**
4. **Cleanliness**: folds, crossings, tone islands and depths.

A round at a later stage is not run while an earlier stage's fault stands. When the cold look names a fault of proportion in the middle of detail work, the work goes back to the block-in.

## The proof

Before anything else is worked, the block-in is proven: the whole part, coarse, drawn on the real subject on the whole judge sheet. **The proof passes when the cold look says "yes"** from the front and from three-quarters, and the proportions are inside their ranges. The worker's own look passes nothing here.

A proof may take several rounds of one construction; each is given the cold look. A construction is failed when a diagnosis shows it cannot make the block-in, and a second is tried. **When two have failed, the quest goes back to the card:** the worker returns with a diagnosis of why each failed and a changed construction, and no picture is offered for approval. Rounds cannot rescue a wrong construction, and thirty rounds spent on one are thirty rounds lost.

## A round

A round is one idea, tried.

1. **One idea, from the card.** A round changes one thing and says what it is in a sentence, with the line of the card's construction it carries out and the stage it belongs to. Two ideas are two rounds, or neither can be judged. An idea that fits no line of the construction is not run: either it is the wrong idea, or the card is wrong, which is the fourth way back to the user. An idea bent to step round the engine or an earlier part is not run either: it is the ground check.
2. **Its own files.** Each round's files are kept under its name (`c1`, `c2`, ...) and are never overwritten by a later round, so a round can be drawn again and gone back to.
3. **Measured.** The proportions are read on the model and set beside their ranges. Where the quest has a measure file, its table is run, and the round is drawn only if the table shows nothing the last kept round's did not.
4. **Drawn on the judge sheet**, whole, every view beside its photograph.
5. **Looked at, then given the cold look.** The worker reads the whole sheet first and asks whether anything is wrong in the most basic way: a part through another, an edge in the air, an inside showing, a shape that does not read as what it is. A sheet with such a fault is mended before it is sent on. Then the cold look is taken ("The cold look").
6. **A verdict by the picture.** *Kept*, or *failed, taken out*, by the cold look's answer and the faults it named. A failed round's change is removed, not left in place under the next one. Numbers (a count of pixels, a distance, a time) back the picture up and never stand in for it: a round whose numbers pass and whose picture fails has failed.
7. **Recorded.** One short entry in the readings: the idea and its line of the card, the cold look's answer as given, the verdict, the sheet by path, the proportions and the table's line, and which items of the acceptance list it moved.

## Diagnose before a third guess

When two rounds have guessed at the same fault and failed, the next round is not a third guess. It is a diagnosis: the fault drawn again and again with one thing switched off or changed each time, until the picture says which thing causes it. Only then is a mend tried.

A cause that is believed and has not been shown is written in the readings as a belief. It is never used as the reason to set a fault aside.

## The ground check

A part is sculpted with two things it did not make: the engine, and the model as earlier parts left it. Either can be what stands in the way. A fault is then not in the round's idea at all, and no number of rounds will mend it. The ground check asks: **is this hard because of the idea, because the engine cannot say what is wanted, or because what the part sits on is wrong for it?**

It is asked at fixed moments, never left to occur to the worker:

1. **At the card.** The construction lists what it leans on: each engine capability and each earlier result, with the assumption it makes of it. Each is tried on a small member before the card is offered, so a gap is found before the build.
2. **Before any workaround.** The moment a round's idea is bent, swapped or dropped because the engine could not express it or an earlier part was in the way, the round stops being that round and becomes the ground check.
3. **In every diagnosis.** A diagnosis ("Diagnose before a third guess") answers for all three causes, and shows which by drawing.
4. **When the cold look names the same fault three rounds running.**

What it finds is shown, never believed: the gap is drawn on a small member, apart from the part, with what the engine does now beside what is wanted; or the earlier result is drawn changed and the fault with it. Then one of three things happens:

- **A small engine gap is mended** in the working tree, on the small member first, with `./check-looks` run after, and the quest goes on.
- **An earlier result is reopened** by "Earlier results stay open", and the quest goes on.
- **A large one goes back to the user**, as the fifth way back below: a new engine capability that is a piece of work of its own, or a recasting of the model that would reopen much of what has passed. The worker brings the showing, what the change would make possible that rounds cannot, what it would cost and reopen, and a drafted brief for engine work. The quest waits on it.

**A workaround is never a default and is never parked.** "The engine could not do it, so it was done another way" is the ground check's finding and is treated as one. Building the part a worse way to step round a gap spends the rounds twice: once now, and again when the gap is mended and the part is done properly.

The worker leans toward the hatch, not away from it. A week spent giving the engine a capability the next ten parts will use is the work going well.

## Earlier results stay open

Every result this work has reached is an experiment that has held so far: a round that was kept, a part that passed, a step marked done, a measure, a border or a rule another part was built on. None of them is closed. When later work shows that an earlier result rests on an assumption that was wrong, the result is reopened and recast, however long ago it passed and whoever passed it. A pass is a record of what was known when it was given. It is never a fence.

1. **Reopen when an earlier result blocks the goal.** The reason to reopen is that the present picture cannot meet its goal while the earlier result stands as it is: a more complex or more joined result needs something the earlier one did not foresee. A result is not reopened for taste, or to tidy it.
2. **Shown, not believed.** The block is shown by a diagnosis: the present fault drawn with the earlier result changed, or a measure of the earlier result set beside its reference. The readings say what the earlier result assumed and what showed the assumption wrong.
3. **Mended at the root.** The change is made where the cause lives. A later part is never bent to hide an earlier part's fault: a higher brow ridge does not stand in for an eye set too shallow in the bone. If the root is the bone, the bone is changed.
4. **No stop to ask.** Reopening is part of the work. A quest does not stop to ask whether a passed result may be touched.
5. **The reopened result passes again.** It is held to its own goal on its own judge sheet, drawn again the way it was drawn when it passed, and it must pass again as honestly as it did the first time. A reopening that leaves the earlier part worse than it was has failed.
6. **Everything built on it is drawn again.** Each later result that rests on the reopened one has its judge sheet drawn again and looked at. What moved is mended or named; nothing is assumed to have carried.
7. **The least that removes the block.** What is right in the earlier result is kept and its files are reused; only what is wrong is changed. A reopening small enough is rounds of the present quest. One that grows into a search of its own is run as a quest of its own first, whose goal is the earlier goal with the new demand added, and the present quest waits on it.
8. **Written in both places.** The present quest's readings record the reopening as rounds. The earlier result's readings, and its row in the run of `docs/creatures.md`, are marked *reopened*, with the date, the quest that reopened it, why, and how it passed again.
9. **Results are made to look forward.** When a result is passed, its readings end with what it assumes about work not yet done: the parts it will join, the measures it expects to stay put, the range of settings it was drawn at. A later quest reads those lines first, and they are where a reopening is most likely to begin.
10. **Age raises the evidence wanted, and closes nothing.** The longer a result has stood and the more has been built on it, the more a reopening must show before it is made, and the more there is to draw again after it. That is a cost to weigh, never a bar.

## Keep going

Between the card and the review a quest runs round after round and asks the user nothing.

- **A question takes its default.** The card's defaults answer what was foreseen. For anything else that is not truly the user's, the worker looks it up, measures it, or takes the more naturalistic and more flexible answer, and writes one line under "Parked" in the readings. Parked lines are listed at the review.
- **The readings are kept current** as the rounds go, so a fresh session can pick the quest up from them, the user can look in at any time, and a long quest is carried across sessions.
- **Thirty rounds that move nothing end the run.** When thirty rounds in a row have moved no item of the acceptance list, and the diagnoses have been run, the means are exhausted.

A run comes back to the user in five ways only:

1. **The gate has passed.**
2. **The proof failed twice**: two constructions could not make the block-in pass the cold look. A diagnosis and a changed card.
3. **The means are exhausted**: said plainly, with what was learned.
4. **The card is wrong**: the goal cannot be met as written, or meeting it would break the charter.
5. **The ground is in the way**: the ground check has shown that the engine lacks a capability too large to mend in passing, or that the model as it stands cannot take the part without a recasting that reopens much of what has passed. The showing, the proposal and its cost.

A report of progress, a picture that fails, a request to continue and a list of known issues are not among them.

## The gate

When the cold look says "yes" and names no fault, and the worker's own look says the picture meets every item of the acceptance list, the picture goes through the gate before the user sees it.

1. **The numbers.** The measure table is clean; each numbered item of the acceptance list is read on the drawn surface and met; and the standing check for the work (`just skin` for the skin) is green.
2. **The blind critic.** A fresh agent that has seen none of the quest is given three things and no others: the judge sheet, the reference board and the acceptance list. It is told what the picture is meant to be, asked to look at it beside the board as a stranger would, and asked to list everything that is wrong with it, starting with whether it reads as the thing at all, and to say for each item of the list whether the picture meets it. It is not shown the readings, the rounds or the worker's opinion.
3. **Any fault goes back to rounds.** A fault the critic names is real until a round has removed it or a diagnosis has shown it is not in the picture. Its verdict is written into the readings either way.

The critic is there because the worker's own look is lenient toward its own work. It differs from the cold look in one thing: it is given the acceptance list and answers for each item. The cold look and the critic are the only agents a quest uses, and each is started fresh every time.

## What is handed to the user

- **The first sentence says the gate passed.**
- **Few pictures.** The judge sheet of the latest kept round and the reference board, by path.
- **The acceptance list, every item met.** An item that is not met means the work is not handed over.
- **The parked questions**, each with the default taken.
- **Never** a draft, a start, progress, a blemish or a known issue.

The user's answer is "approved", or faults. Faults are added to the card's acceptance list, and the rounds resume in the same session. **The user's eye is the last word**: a quest is done on the user's word and no one else's.

## Where things live

| What | Where |
|---|---|
| Each round's files and pictures, the reference board and the photographs | `scratch/<quest>/`, in the main checkout. Ignored by git, and never `/tmp`. An earlier study of the same part may have left its own folders, `scratch/<part>-*`: the stock finds them |
| The rule sheet, the card and the readings | tracked notes beside the work's other notes, such as `notes/skin/<part>.md`, `<part>-card.md` and `<part>-readings.md` |
| The work itself | the working tree of the main checkout, uncommitted while the quest runs |

The readings open with a pointer to the card and how the judge sheet is drawn, then hold the stock under "On record", the proof, one entry a round in order with the cold look's answer in each, the parked questions and the critic's verdicts, and end with what the quest found and what its result assumes about work not yet done.

## The close

When the user has said "approved":

1. **What worked is cleaned up**: trial switches, prints and dead ends are taken out of the code.
2. **Tests are written from what worked**, each holding something the quest showed matters, by picture where the fault was seen by picture. A surface joins the standing gate with its measure file and bounds.
3. **Documents are brought to what the code does.**
4. **`./check-tests` and `./check-looks` are run.**
5. **The run and the playbook are updated** in `docs/creatures.md`: the step's row, and each thing the quest taught that the next part should start from.
6. **The quest's photographs are deleted.**
7. **The next part's card is drafted**, where its study is done.
8. **The commit is the user's.**

None of this is done before the user's word, and all of it is done on that word without being asked. A test written for a method that is still being found holds the method in place, and a commit made to keep a tree green makes a failed picture look like a finished piece of work.

## A quest and a spike

A spike (`spikes/README.md`) asks how something should look and answers by drawing, round by round, for the user to review each round; it may fake what it draws, and nothing in the tree reads it. A quest makes the real thing, in the tree, and runs on without review until its picture has passed the gate. A spike's answer can be the goal a quest then builds.

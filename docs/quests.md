# Quests

A quest is how work is done here when its result is judged by looking: a part of a face, a surface, a manner, a move. Nobody knows in advance what will make such a thing look right, so it cannot be written as steps and walked. It is found by trying one thing at a time on the real subject, looking at each try, and keeping what works. These are the rules every quest keeps, whether it is run by hand or by the `/quest` skill (`.claude/skills/quest/`), which is the procedure built on them.

A quest is not an arc, and is not run on one. An arc suits work whose answer is known and only the building is left. A quest's answer is not known until it is drawn, and steps written before then are guesses that get ticked off in place of the goal. Where a quest's result needs engine work, tests or documents, those come at its end, written from what worked.

## The goal

A quest has one goal, and it is a picture. It is stated in one sentence, in the words of the person who will look at it, with the few things that must be true of the picture when they do:

> A sheet of skin on the plain person's forehead, brow and temple that reads as skin over bone, beside the same bone bare, from the front, three-quarter and profile. No bone or muscle shows through it, it has no fold, tear or loose patch of shade, and its edges lie on the head.

The goal is the user's. It is agreed before the first round and written at the head of the quest's readings. A second goal is a second quest.

**The goal is the only measure of success.** A quest is not finished because a list was worked through, a test went green or a number came in under a bound. It is finished when the picture meets the goal, to the eye of the person it was written for.

## The judge sheet

A quest has one judge sheet: fixed views of the real subject, drawn the same way in every round by one script, so any round can be set beside any other.

- **The real subject.** The skull, the cast member, the movie the work is for. A stand-in shape that is easier to draw is never the judge. It may be drawn beside the judge sheet to isolate a fault, and it proves nothing by passing.
- **Beside what it is compared with.** Skin beside the bare bone, a person beside the photograph, the new manner beside the old.
- **Large enough to judge**, and from every view the goal names.
- **Fixed.** A change to the judge sheet is said in the readings with its reason, and the rounds before it are no longer compared with the rounds after.

## A round

A round is one idea, tried.

1. **One idea.** A round changes one thing and says what it is in a sentence. Two ideas are two rounds, or neither can be judged.
2. **Its own files.** Each round's files are kept under its name (`c1`, `c2`, ...) and are never overwritten by a later round, so a round can be drawn again and gone back to.
3. **Drawn on the judge sheet.**
4. **Looked at first.** Before any number is read or anything else is done, the picture is looked at as a viewer would look at it, and asked whether anything is wrong in the most basic way: a part through another, an edge in the air, an inside showing, a shape that does not read as what it is.
5. **A verdict by the picture.** *Kept*, or *failed, taken out*. A failed round's change is removed, not left in place under the next one. Numbers (a count of pixels, a distance, a time) back the picture up and never stand in for it: a round whose numbers pass and whose picture fails has failed.
6. **Recorded.** One short entry in the readings: the idea, what was seen, the verdict, the pictures by path.

## Diagnose before a third guess

When two rounds have guessed at the same fault and failed, the next round is not a third guess. It is a diagnosis: the fault drawn again and again with one thing switched off or changed each time, until the picture says which thing causes it. Only then is a mend tried.

A cause that is believed and has not been shown is written in the readings as a belief. It is never used as the reason to set a fault aside.

## Keep going

A quest runs round after round without stopping to report or to ask whether to go on. It stops for three things only:

- **The goal is met**, by the worker's own honest look.
- **A decision that is truly the user's**: a change to the goal, to what the thing should look like, or to a standing rule of the project.
- **The means are exhausted**: the diagnoses have been run and nothing left to try follows from them. This is said plainly, with what was learned.

The readings are kept current as the rounds go, so a fresh session can pick the quest up from them, and a long quest is carried across sessions rather than held in one.

## What is handed to the user

- **Only a picture the worker would pass.** Each picture is looked at by the worker before it is shown. A picture with a plain fault is not offered for judgment; the fault is fixed or it is the headline.
- **The first sentence says whether the goal is met.** A picture that fails is called failed, never a draft, progress or a start.
- **Few pictures.** The judge sheet of the latest kept round, and beside it the sheet it should be compared with.
- **The user's eye is the last word.** A quest is done on the user's word and no one else's.

## Where things live

| What | Where |
|---|---|
| Each round's files and pictures | `scratch/<quest>/`, in the main checkout. Ignored by git, and never `/tmp` |
| The readings | a tracked note beside the work's other notes, such as `notes/skin/<part>-readings.md` |
| The work itself | the working tree of the main checkout, uncommitted while the quest runs |

The readings open with the goal and how the judge sheet is drawn, then hold one entry a round in order, and end with what the quest found.

## The end of a quest

When the user has said the goal is met:

1. **What worked is cleaned up**: trial switches, prints and dead ends are taken out of the code.
2. **Tests are written from what worked**, each holding something the quest showed matters, by picture where the fault was seen by picture.
3. **Documents are brought to what the code does.**
4. **`./check-tests` and `./check-looks` are run.**
5. **The commit is the user's.**

None of this is done before the goal is met. A test written for a method that is still being found holds the method in place, and a commit made to keep a tree green makes a failed picture look like a finished piece of work.

## A quest and a spike

A spike (`spikes/README.md`) asks how something should look and answers by drawing, round by round, for the user to review each round; it may fake what it draws, and nothing in the tree reads it. A quest makes the real thing, in the tree, and runs on without review until its goal is met. A spike's answer can be the goal a quest then builds.

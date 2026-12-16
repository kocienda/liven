# Step 6: Block

**The question:** does the whole read as the thing?

**You read:** this page, `parts/<part>.md`, the aim folio's picture and `parts/tools.md`.

**You write:** the part's large forms in the working tree, uncommitted; a judge script, its sheets and each pass's record in `scratch/<part>/`; section 6 of the baton. Then you stop for the user.

**First line of your reply:** "Block, `<part>`. I stop when the block-in has passed a cold look, for your look."

**Do not start** unless section 5 carries the user's approval, with its date.

## Before the first pass

1. **Make what section 5 says must change first:** an engine change with its tests (`./check-tests`, `./check-looks`), or an earlier part mended and its own gate green. If that proves larger than section 5 said, stop and say so.
2. **Run the standing gate** (`just skin`) and keep its output, so that what this step breaks can be told from what was broken.
3. **Cut the folio's views out** of its picture, one file a view, into `scratch/<part>/aim/`.
4. **Write the judge script,** `scratch/<part>/judge.sh <pass>`. It draws one sheet, always the same: a row a view, every view of section 2, and in each row the model, the folio's drawing and the photograph from `scratch/<part>/pairs/`, at one size and crop. It takes no list of views and cannot draw fewer. The model is drawn on what it sits on, with its neighbors showing. It writes `scratch/<part>/out/<pass>/judge.png`.
5. **Write the reading of the proportions:** each row of section 3 read on the model's stills as it was read on the photographs, printed beside its range. By formula from the model's own points where the file gives them, else by the grid.

## A pass

1. Say in one sentence what the pass does. The first builds line 1 of the construction, alone. Later passes add the other large forms, one each. No opening, no edge, no crease, no join: those are Refine's. The person only.
2. Copy the model's file to `scratch/<part>/passes/<pass>.before.toml`, then make the change.
3. Draw the sheet and read it yourself, whole. Read the proportions. A proportion out of its range is mended before anything else is done.
4. **Give it a cold look:** "Read the picture at `<path>`. Each row is one view: a flat-toned 3D model of a `<part>`, a drawing of the aim, and a photograph of a real one. The model is blocked in: it has no fine detail and no openings yet, and the parts around it may not be built. Judge only its large shape. Shown cold, does the model's `<part>` have the shape of a real `<part>` in every row? Answer yes or no on the first line, then list what is wrong, the most basic thing first, naming the row."
5. A pass is kept only if the first fault of the look before it shrank or went. Otherwise it is taken out. Write one line for the pass in section 6: what it did, the look's first fault, kept or taken out.
6. Go on to the next pass. Do not stop to report, and do not start on detail.

**After three passes that do not move the first fault,** stop guessing: find the cause by measuring, and write it down. If the cause is the construction, send the baton back to Design.

## The check

- Every line of the construction that makes a large form is built.
- A cold look says yes on the whole sheet.
- Every proportion lies in its range.
- `./check-looks` is unchanged with the part's switch at its default.

## Stop, for the user

Fill section 6 and its closing lines, and set the state to `Block, for the user`. Give the sheet's path and one sentence. Never show a sheet a cold look refused. On faults: write them in section 6 and go back to passes. On approval: write the date and set the state to `Refine`.

## Cannot do it

If the construction cannot give the shape, write one line under "Sent back" to Design, with what was measured, and stop. The user is told why, not shown the picture to approve.
